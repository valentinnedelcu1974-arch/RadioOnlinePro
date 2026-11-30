# Glaw Photo Creator X — replacement for the unreleased Radio 43 app

Flutter iPhone photo editor. Apple app ID `6830363430` and bundle ID
`com.radioonlinepro.player` are retained deliberately, to reuse the owner's
existing provisioning profile, distribution certificate and App Store Connect integration.
No radio streaming code is used by the new app.

## Implemented
- Creator, Small shop and Profile presets (9:16, 1:1 and 4:5).
- Fourteen local looks with intensity, original/edited comparison and 1080 px exports.
- Local style recipes, photo picker, camera, Photos save and system share sheet.
- English UI with Romanian localization; other device languages fall back to English.
- Optional paid AI: per-upload consent, five fixed styles, RevenueCat purchase verification,
  atomic 20-per-subscription-period quota and global daily generation cap.
- No app-added advertising, no forced login, no claim of TikTok affiliation.

## Current release state
This is a replacement implementation, not an approved or production-complete AI service.
The preview workflow intentionally builds only the free, local editor. AI and purchases
are absent from that build because no service URL/public RevenueCat key is injected.
Do not submit a preview as a fully monetized AI release.

`flutter pub get && flutter analyze && flutter test`
`node --test worker/test.js`

Codemagic uses the existing `Mercury Power Twin Cloud` integration and references
`radio43_codemagic_appstore` and `mercury_power_twin_reused_distribution`.
No signing private key or Apple API key belongs in this public repository.

## Before a monetized release
1. Configure the owner's Cloudflare and OpenAI accounts, approved generation budget,
   RevenueCat project and monthly App Store product. See `MONETIZATION.md`.
2. Deploy and test the Worker using real sandbox purchases; no static app token is used.
3. Publish the final privacy page; declare optional photo uploads and purchase/customer data
   accurately in App Store Connect. Review the vendors' current data retention terms.
4. Update the store name, icon, category, screenshots, rating and review notes to describe
   the complete replacement transparently. Confirm differentiation from the owner's
   existing Mercury AI Viral Studio app before submission (Apple guideline 4.3).
5. Test import/export, consent, purchases, restore and AI failures on a real iPhone.
6. Check country availability for both the AI provider and App Store. No claim that
   AI service can legally be sold in every App Store territory is made.

Revenue or TikTok virality is not guaranteed. No advertisements or posts have been sent.

## Beauty and Pro Studio
- On-device Apple Vision face landmarks and person segmentation; no server calls.
- Lip, eyelid, cheek and foundation color previews with custom RGB and intensity.
- Face alignment offsets for imperfect detections; no makeup is rendered when no face is found.
- Cosmetic preview, not a prediction of physical makeup appearance or skin color measurement.
- 24 light atmospheres, arbitrary RGB lights, all eight planet-inspired palettes.
- 11 adjustments: exposure, brightness, contrast, saturation, warmth, tint, shadows,
  highlights, gamma, sharpness and vignette; rotation and mirror.
- Pinch zoom up to 6x for inspection. Full photo composition exported at 1080 px width.
- Before/after, Photos save, share and return to editor for local motion GIFs.
- Original illustrated studio/travel/city/space backgrounds plus user gallery photos.
- Person selection is automatic and can have artifacts around hair/glass; no manual mask editor.
- Native camera/face/background tests on physical devices remain required after TestFlight.
