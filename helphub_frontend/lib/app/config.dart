// lib/app/config.dart
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io' show Platform;

class AppConfig {
  static String baseUrl() {
    if (kIsWeb) return 'http://localhost:5050';
    if (Platform.isAndroid) return 'http://10.0.2.2:5050'; // Android emulator -> host Mac
    return 'http://127.0.0.1:5050'; // iOS simulator / macOS
  }
}
