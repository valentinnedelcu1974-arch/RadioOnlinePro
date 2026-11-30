// Public configuration only. Secrets belong in the server's secret store.
const appName = 'Glaw Photo Creator X';
const backendUrl = String.fromEnvironment('AI_BACKEND_URL');
const revenueCatKey = String.fromEnvironment('REVENUECAT_PUBLIC_KEY');
const privacyUrl = 'https://valentinnedelcu1974-arch.github.io/glow43/privacy.html';
const termsUrl = 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';
const supportEmail = 'valentin.nedelcu@icloud.com';
bool get cloudEnabled => Uri.tryParse(backendUrl)?.scheme == 'https' && revenueCatKey.startsWith('appl_');
bool get purchasesEnabled => revenueCatKey.startsWith('appl_');
String tr(String en, String ro) =>
    _languageCode == 'ro' ? ro : en;
String _languageCode = 'en';
void setAppLanguage(String code) => _languageCode = code;
