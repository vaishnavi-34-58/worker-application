abstract final class AppConfig {
  static const String appName = 'SevaNest Worker';
  static const String appVersion = '1.0.2';
  static const String appBuildNumber = '3';

  // Base URL provided from environment or fallback to production backend url
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://sevanest-backend.onrender.com',
  );

  /// Explicit flag to allow Demo OTP banner when explicitly opted in via
  /// `--dart-define=ENABLE_DEMO_OTP=true`. Disabled by default across all builds.
  static const bool enableDemoOtp = bool.fromEnvironment(
    'ENABLE_DEMO_OTP',
    defaultValue: false,
  );

  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
  static const Duration uploadTimeout = Duration(seconds: 60);
}
