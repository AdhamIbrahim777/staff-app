/// Build-time configuration.
///
/// The server address is supplied when the app is built:
///
///   flutter run   --dart-define=API_BASE_URL=http://10.0.2.2:3000
///   flutter build appbundle --release --dart-define=API_BASE_URL=https://your-server.example
///
/// No secret is ever stored inside the app.
class AppConfig {
  const AppConfig._();

  /// Optional default baked in at build time.
  static const String _raw = String.fromEnvironment('API_BASE_URL');

  /// Address typed in the app (saved on the phone). It wins over the build-time default,
  /// so the server can change (e.g. a new Cloudflare tunnel address) without a rebuild.
  static String _override = '';

  static void setServer(String url) => _override = url;

  /// Server address without a trailing slash.
  static String get apiBaseUrl {
    final v = _override.isNotEmpty ? _override : _raw;
    return v.endsWith('/') ? v.substring(0, v.length - 1) : v;
  }

  /// False until an address was built in or typed in the app.
  static bool get isConfigured => apiBaseUrl.startsWith('http');

  /// Cleans what the person typed. Returns null when it cannot be a server address.
  /// Adds https:// when missing. Plain http is accepted in debug builds only.
  static String? normalizeServer(String input, {bool allowHttp = false}) {
    var v = input.trim();
    if (v.isEmpty) return null;
    if (!v.contains('://')) v = 'https://$v';
    final uri = Uri.tryParse(v);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'https' && !(allowHttp && uri.scheme == 'http')) {
      return null;
    }
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    return v;
  }

  static const Duration requestTimeout = Duration(seconds: 20);
  static const Duration pollInterval = Duration(seconds: 60);
  static const Duration syncInterval = Duration(seconds: 30);
  static const Duration lockAfter = Duration(seconds: 30);

  /// Server-side limits.
  static const int messageMax = 1000;
  static const int subjectMax = 100;
  static const int maxPhotoChars = 650000;
  static const int maxThumbChars = 15000;
}
