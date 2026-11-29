# Glow43 privacy — draft pending service configuration

Controller/contact: Iulian Valentin Nedelcu, valentin.nedelcu@icloud.com.

The free local editor reads only photographs you choose or capture. Filters, previews and
export rendering run on your device. The app temporarily stores selected/exported images in
its app cache. Exported images are written to Photos only on request; sharing occurs through
the iOS share sheet you invoke. The app stores onboarding preference and an optional edit
recipe locally. Settings can delete the recipe. Uninstalling removes the app sandbox; images
you saved in Photos remain under your control.

The local preview does not initialize purchase services or send images to a server. It has
no advertising or tracking SDK and does not require an account.

Optional paid AI release (not enabled in the preview): each upload requires explicit consent
naming Cloudflare and OpenAI. Only the selected image and fixed style are sent for processing.
A RevenueCat anonymous customer identifier is used to verify the Apple subscription. The
backend stores a hashed customer identifier and period usage counters, without storing photo
contents in its own database. Providers process connections, purchase and image information
under their applicable terms, including any applicable retention. Their current settings and
retention must be confirmed before release. App Store purchases are managed by Apple;
RevenueCat processes subscription receipts/customer status. This data is not sold for ads.

Contact the controller to exercise data rights or request help. Do not upload other people's
photographs without their permission. Declining AI upload leaves local tools available.

Before publication: replace this draft with verified controller/vendor retention details and
publish at https://valentinnedelcu1974-arch.github.io/glow43/privacy.html . The app must not
be submitted to App Review with an unavailable privacy URL or inaccurate privacy answers.
