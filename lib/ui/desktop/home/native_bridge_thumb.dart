import 'dart:ui' as ui;

import '../../../core/engine/native/native_bridge.dart';

class NativeBridgeThumb {
  static Future<ui.Image> load(String path, int targetWidth) {
    return NativeBridge().generateThumbnail(path, targetWidth: targetWidth);
  }
}
