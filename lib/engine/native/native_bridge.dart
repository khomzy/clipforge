import 'package:flutter/services.dart';

class NativeBridge {
  static const MethodChannel _channel =
      MethodChannel('store.afrisoft.clipforge/media');

  static Future<String> engineStatus() async {
    final result = await _channel.invokeMethod<String>('engineStatus');

    return result ?? 'Native engine unavailable';
  }
}