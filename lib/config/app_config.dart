import 'package:flutter/foundation.dart';

abstract final class AppConfig {
  static String get defaultBaseUrl =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:5080'
      : 'http://127.0.0.1:5080';

  static Uri parseBaseUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException(
        'Enter a server URL such as http://127.0.0.1:5080.',
      );
    }
    return uri;
  }
}
