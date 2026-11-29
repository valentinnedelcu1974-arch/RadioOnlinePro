// No API keys or shared application token are shipped in the mobile binary.
// Paid AI only: RevenueCat verifies an opaque anonymous customer identifier;
// a single Durable Object atomically reserves monthly and global daily quotas.
export const STYLES = {
  anime: 'Restyle this photo as a vibrant anime illustration. Preserve the subject and pose.',
  cartoon: 'Restyle this photo as an original 3D cartoon illustration. Preserve the subject and pose.',
  cyberpunk: 'Restyle this photo as a neon cyberpunk illustration. Preserve the subject and pose.',
  comic: 'Restyle this photo as a comic illustration with ink outlines. Preserve the subject and pose.',
  young_adult: 'For an adult subject, create a natural-looking younger adult portrait, never younger than 21. Preserve identity, pose and skin tone. Do not modify children or teenagers. This is a fictional cosmetic visualization, not an age assessment.',
  space_hero: 'Reimagine this subject as an original animated space-adventure hero. Preserve identity and pose. Use an original costume and no existing franchise logos or characters.',
  fairytale: 'Reimagine this subject as an original hand-drawn fairytale hero in a magical storybook setting. Preserve identity and pose; no existing franchise characters or logos.',
  oil: 'Restyle this photo as an oil painting. Preserve the subject and pose.'
};
const reply = (body, status=200) => new Response(body,{status,headers:{'Cache-Control':'no-store'}});
export default {
 async fetch(req, env) {
  const url=new URL(req.url);
  if(url.pathname==='/health' && req.method==='GET') return reply('Glow43');
  if(url.pathname!=='/generate' || req.method!=='POST') return reply('not found',404);
  // Deployment fails closed until the owner configures a daily spending allowance.
  const cap=Number(env.MAX_DAILY_GENERATIONS);
  if(!env.OPENAI_API_KEY || !env.RC_SECRET_KEY || !Number.isSafeInteger(cap) || cap<=0) return reply('service unavailable',503);
  const customer=req.headers.get('x-customer-id')||'';
  // Never use a user-supplied device ID as proof of a purchase. Only RevenueCat's
  // cryptographically random anonymous IDs are supported by this release.
  if(!/^\$RCAnonymousID:[a-f0-9]{32}$/i.test(customer)) return reply('invalid customer',401);
  const length=Number(req.headers.get('content-length'));
  if(length>5*1024*1024) return reply('too large',413);
  let form;
  try {form=await req.formData();} catch {return reply('invalid upload',400);}
  const image=form.get('image'),style=form.get('style');
  if(!image || typeof image==='string' || !Object.hasOwn(STYLES,style)) return reply('invalid image or style',400);
  if(image.size===0 || image.size>4*1024*1024) return reply('invalid size',413);
  if(!['image/jpeg','image/png','image/webp'].includes(image.type)) return reply('unsupported type',415);
  let rc;
  try {rc=await fetch(`https://api.revenuecat.com/v1/subscribers/${encodeURIComponent(customer)}`,{
    headers:{Authorization:`Bearer ${env.RC_SECRET_KEY}`},signal:AbortSignal.timeout(15000)});} catch {return reply('purchase verification unavailable',503);}
  if(!rc.ok) return reply('purchase verification unavailable',503);
  let data;
  try {data=await rc.json();} catch {return reply('invalid purchase response',503);}
  const entitlement=data.subscriber?.entitlements?.pro;
  const expiry=Date.parse(entitlement?.expires_date),start=Date.parse(entitlement?.purchase_date);
  // Only the specifically configured, paid monthly product is eligible. No daily free AI.
  if(!env.PRODUCT_ID || entitlement?.product_identifier!==env.PRODUCT_ID || !Number.isFinite(expiry) || expiry<=Date.now() || !Number.isFinite(start) || start>Date.now()) return reply('Pro required',402);
  const digest=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(customer));
  const customerHash=Array.from(new Uint8Array(digest),b=>b.toString(16).padStart(2,'0')).join('');
  const ledger=env.QUOTA.get(env.QUOTA.idFromName('global'));
  const reservation=await ledger.fetch('https://quota/reserve',{method:'POST',body:JSON.stringify({
    customer:customerHash,period:new Date(start).toISOString(),expires:expiry,day:new Date().toISOString().slice(0,10),cap})});
  if(!reservation.ok) return reply('limit reached',429);
  const {token}=await reservation.json();
  const out=new FormData();
  out.append('model',env.IMAGE_MODEL||'gpt-image-2.6-flare');
  out.append('image',image,image.type==='image/png'?'photo.png':'photo.jpg');
  out.append('prompt',STYLES[style]);out.append('size','1024x1024');out.append('quality','low');
  let upstream;
  try {upstream=await fetch('https://api.openai.com/v1/images/edits',{method:'POST',headers:{Authorization:`Bearer ${env.OPENAI_API_KEY}`},body:out,signal:AbortSignal.timeout(100000)});}
  catch {await ledger.fetch('https://quota/finish',{method:'POST',body:JSON.stringify({token,success:false})});return reply('generation timeout',504);}
  let result;
  try {result=await upstream.json();} catch {result=null;}
  const success=upstream.ok && typeof result?.data?.[0]?.b64_json==='string';
  await ledger.fetch('https://quota/finish',{method:'POST',body:JSON.stringify({token,success})});
  if(!success) return reply('generation unavailable',502);
  return Response.json({image:result.data[0].b64_json},{headers:{'Cache-Control':'no-store'}});
 }
};
export class QuotaLedger {
 constructor(state) {this.state=state;}
 async fetch(req) {
  const body=await req.json();
  if(new URL(req.url).pathname==='/reserve') {
   return this.state.storage.transaction(async storage=>{
    const dayKey=`day:${body.day}`,userKey=`user:${body.customer}:${body.period}`;
    const day=await storage.get(dayKey)||0,user=await storage.get(userKey)||0;
    if(day>=body.cap || user>=20) return reply('limit',429);
    const token=crypto.randomUUID();
    await storage.put(dayKey,day+1);await storage.put(userKey,user+1);
    await storage.put(`pending:${token}`,{userKey});
    return Response.json({token});
   });
  }
  if(new URL(req.url).pathname==='/finish') {
   return this.state.storage.transaction(async storage=>{
    const key=`pending:${body.token}`,reservation=await storage.get(key);
    if(reservation) {
     // Keep global allowance reserved even on errors to bound provider calls.
     // Failed generations restore only the customer's quota.
     if(!body.success) await storage.put(reservation.userKey,Math.max(0,(await storage.get(reservation.userKey)||0)-1));
     await storage.delete(key);
    }
    return reply('ok');
   });
  }
  return reply('not found',404);
 }
}
