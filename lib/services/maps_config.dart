import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether this build has a real Google Maps API key.
///
/// Without one, Google Maps renders an empty grey box. Screens use this to
/// show a clear "map unavailable" placeholder instead, while GPS pinning and
/// address lookup keep working.
class MapsConfig {
  const MapsConfig._();

  static const MethodChannel _channel = MethodChannel('quick_med/maps_config');
  static Future<bool>? _cached;

  static Future<bool> isApiKeyConfigured() => _cached ??= _check();

  static Future<bool> _check() async {
    // Only Android reports this; elsewhere assume the key is set up.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      final configured =
          await _channel.invokeMethod<bool>('isMapsApiKeyConfigured') ?? true;
      if (!configured) {
        debugPrint(
          'Google Maps API key is not configured. Add google.maps.apiKey to '
          'android/local.properties (Maps SDK for Android enabled, key '
          'restricted to com.example.quick_med + your SHA-1), then rebuild.',
        );
      }
      return configured;
    } catch (_) {
      // Never hide a working map because the check itself failed.
      return true;
    }
  }
}
