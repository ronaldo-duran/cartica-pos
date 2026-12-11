/// Configuracion de compilacion de la app.
///
/// La URL de la nube se pasa al compilar con
/// `--dart-define=API_BASE_URL=https://...`. Sin ella apunta al servidor de
/// desarrollo local.
class AppConfig {
  const AppConfig({required this.apiBaseUrl, required this.appVersion});

  factory AppConfig.fromEnvironment() => const AppConfig(
    apiBaseUrl: String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://10.0.2.2:8000',
    ),
    appVersion: String.fromEnvironment('APP_VERSION', defaultValue: '0.1.0'),
  );

  final String apiBaseUrl;
  final String appVersion;
}
