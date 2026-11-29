import test from 'node:test';
import assert from 'node:assert/strict';
import worker,{QuotaLedger} from './index.js';
import {webcrypto} from 'node:crypto';
if(!globalThis.crypto) globalThis.crypto=webcrypto;
function ledger() {
 const values=new Map();let tail=Promise.resolve();
 const storage={get:async k=>values.get(k),put:async(k,v)=>values.set(k,v),delete:async k=>values.delete(k),transaction:fn=>{
  const result=tail.then(()=>fn(storage));tail=result.catch(()=>{});return result;
 }};
 return new QuotaLedger({storage});
}
const reserve=(l,overrides={})=>l.fetch(new Request('https://quota/reserve',{method:'POST',body:JSON.stringify({customer:'a',period:'2026-11',day:'2026-11-29',cap:100,...overrides})}));
test('missing configuration prevents provider calls',async()=>{
 const r=await worker.fetch(new Request('https://test/generate',{method:'POST'}),{});assert.equal(r.status,503);
});
test('caller-chosen device id cannot grant generations',async()=>{
 const r=await worker.fetch(new Request('https://test/generate',{method:'POST',headers:{'x-customer-id':'my-device'}}),{OPENAI_API_KEY:'test',RC_SECRET_KEY:'test',MAX_DAILY_GENERATIONS:'10'});assert.equal(r.status,401);
});
test('concurrent reservations respect monthly quota atomically',async()=>{
 const l=ledger(),r=await Promise.all(Array.from({length:40},()=>reserve(l)));
 assert.equal(r.filter(x=>x.status===200).length,20);assert.equal(r.filter(x=>x.status===429).length,20);
});
test('global daily allowance spans customers',async()=>{
 const l=ledger();assert.equal((await reserve(l,{cap:1})).status,200);assert.equal((await reserve(l,{cap:1,customer:'b'})).status,429);
});
test('failure refunds customer allowance exactly once but not provider budget',async()=>{
 const l=ledger(),r=await reserve(l),{token}=await r.json();
 const finish=()=>l.fetch(new Request('https://quota/finish',{method:'POST',body:JSON.stringify({token,success:false})}));
 await finish();await finish();
 const results=await Promise.all(Array.from({length:21},()=>reserve(l)));
 assert.equal(results.filter(x=>x.status===200).length,20);
});
test('unknown endpoints cannot trigger generation',async()=>{
 const r=await worker.fetch(new Request('https://test/'),{});assert.equal(r.status,404);
});
