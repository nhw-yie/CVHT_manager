import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/foundation.dart';
import 'dart:io' show Platform;

/// Configuration class to manage environment variables from .env file
class EnvConfig {
  // Private constructor to prevent instantiation
  EnvConfig._();

  /// Initialize environment variables from .env file
  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
      if (kDebugMode) {
        print('✅ Environment variables loaded successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        print('⚠️ Failed to load .env file: $e');
        print('⚠️ Using default values or compile-time defines');
      }
    }
  }

  /// Get API base URL based on platform
  static String get apiBaseUrl {
    // Allow compile-time override via --dart-define
    const env = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (env.isNotEmpty) return env;

    // Get from .env based on platform
    if (kIsWeb) {
      return dotenv.get('API_BASE_URL_WEB', fallback: 'http://localhost:8000/api');
    } else {
      try {
        if (Platform.isAndroid) {
          return dotenv.get('API_BASE_URL_ANDROID', fallback: 'http://10.0.2.2:8000/api');
        } else {
          return dotenv.get('API_BASE_URL_IOS', fallback: 'http://localhost:8000/api');
        }
      } catch (e) {
        return dotenv.get('API_BASE_URL_IOS', fallback: 'http://localhost:8000/api');
      }
    }
  }

  /// Get WebSocket URL based on platform
  /// Supports both localhost (for testing) and public URLs
  static String get websocketUrl {
    // Allow compile-time override via --dart-define
    const env = String.fromEnvironment('WEBSOCKET_URL', defaultValue: '');
    if (env.isNotEmpty) return env;

    if (kIsWeb) {
      // Check if using localhost mode
      final useLocalhost = dotenv.get('WEBSOCKET_USE_LOCALHOST', fallback: 'false').toLowerCase() == 'true';
      if (useLocalhost) {
        return dotenv.get('WEBSOCKET_URL_WEB_LOCAL', fallback: 'ws://localhost:8080');
      }
      return dotenv.get('WEBSOCKET_URL_WEB', fallback: 'ws://localhost:8080');
    } else {
      try {
        if (Platform.isAndroid) {
          // Check if using localhost mode
          final useLocalhost = dotenv.get('WEBSOCKET_USE_LOCALHOST', fallback: 'false').toLowerCase() == 'true';
          if (useLocalhost) {
            return dotenv.get('WEBSOCKET_URL_ANDROID_LOCAL', fallback: 'ws://10.0.2.2:8080');
          }
          return dotenv.get('WEBSOCKET_URL_ANDROID', fallback: 'ws://localhost:8080');
        } else {
          // Check if using localhost mode
          final useLocalhost = dotenv.get('WEBSOCKET_USE_LOCALHOST', fallback: 'false').toLowerCase() == 'true';
          if (useLocalhost) {
            return dotenv.get('WEBSOCKET_URL_IOS_LOCAL', fallback: 'ws://localhost:8080');
          }
          return dotenv.get('WEBSOCKET_URL_IOS', fallback: 'ws://localhost:8080');
        }
      } catch (e) {
        // Fallback to iOS config
        final useLocalhost = dotenv.get('WEBSOCKET_USE_LOCALHOST', fallback: 'false').toLowerCase() == 'true';
        if (useLocalhost) {
          return dotenv.get('WEBSOCKET_URL_IOS_LOCAL', fallback: 'ws://localhost:8080');
        }
        return dotenv.get('WEBSOCKET_URL_IOS', fallback: 'ws://localhost:8080');
      }
    }
  }

  /// Get WebSocket app key
  static String get websocketAppKey {
    return dotenv.get('WEBSOCKET_APP_KEY', fallback: 'kxj8v9w2m3n4p5q6');
  }

  /// Get storage base URL for file downloads
  static String get storageBaseUrl {
    return apiBaseUrl.replaceAll('/api', '');
  }

  /// Get message service base URL (legacy support)
  static String get messageServiceBaseUrl {
    return dotenv.get('MESSAGE_SERVICE_BASE_URL', fallback: 'http://localhost:8000/api');
  }

  /// Get environment variable with fallback
  static String get(String key, {String fallback = ''}) {
    return dotenv.get(key, fallback: fallback);
  }

  /// Check if environment variable exists
  static bool has(String key) {
    return dotenv.env.containsKey(key);
  }
}

