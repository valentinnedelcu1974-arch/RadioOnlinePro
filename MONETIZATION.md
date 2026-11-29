# Glow43 monetization proposal

Free: all local filters, three format presets, recipe saving, before/after export and sharing.
Pro: 20 successful AI transformations each subscription month, no rollover.
Owner-approved starting price: EUR 0.99/month, localized by Apple's pricing system. App Store Connect product 6840757800 is saved as Prepare for Submission; not on sale. Review actual provider input/output
costs, Apple commissions and taxes before enabling sales. No unlimited AI promise.

Product ID: `com.radioonlinepro.player.glow43.pro.monthly` (new monthly auto-renewable subscription).
RevenueCat entitlement `pro`; only a monthly package should be placed in the default offering.
Do not reuse unrelated app product identifiers. Restore purchases is present in the paywall.
Only Apple's localized StoreProduct price is displayed to the user.

Cloudflare Worker secrets: OPENAI_API_KEY and RC_SECRET_KEY.
Public build values: AI_BACKEND_URL, REVENUECAT_PUBLIC_KEY.
Set MAX_DAILY_GENERATIONS only after the owner has chosen a spending ceiling. The default 0
returns 503 without calling the provider. Twenty monthly generations are enforced server-side;
concurrent reservations are atomic. Failed requests consume the global provider-call allowance
but restore the customer's quota. No user-set device ID or client claim can grant Pro.

App Store Connect keys authorize Apple operations; they do not authorize paid OpenAI calls.
Do not enter API secrets into chat, source files or public CI logs; use vendor secret stores.

No monetized production workflow is enabled until these dependencies and sandbox tests pass.
