Glow43 AI backend — setup required, not yet deployed

1. In the owner's Cloudflare account, authorize Wrangler and deploy this Worker.
   It uses a SQLite Durable Object to serialize quota reservations.
2. Store OPENAI_API_KEY and RC_SECRET_KEY using `wrangler secret put`.
   Never add them to source or the mobile app. No static APP_TOKEN is supported.
3. Configure the App Store monthly subscription and RevenueCat entitlement `pro`.
   PRODUCT_ID must match the actual product. The client uses RevenueCat's anonymous ID.
4. Choose and approve a generation spending allowance. MAX_DAILY_GENERATIONS defaults
   to 0; the backend cannot invoke the paid provider until configured.
5. Verify real sandbox purchase, cancellation, expiry, renewal, restore and quota behavior.
6. Add the HTTPS URL and public RevenueCat iOS key to secure CI configuration as public
   Dart build definitions. These are not Apple signing secrets.
7. Verify provider supported territories, retention, content moderation, and privacy forms.

Tests: node --test worker/test.js
The source includes no real API key or preauthorized paid service. The preview hides AI.

The retired gpt-image-1 model from the shared example is not used. The default is
gpt-image-2.6-flare (Images edits API, 1024x1024, low quality). Verify actual
input/output charges and current availability before enabling the service.
