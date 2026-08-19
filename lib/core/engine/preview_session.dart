import 'dart:ffi';
import 'dart:ui' as ui;

import 'native/native_bridge.dart';
import 'native/native_bridge_filters.dart';
import 'native/native_bridge_raw.dart';

class PreviewSession {
  final NativeBridge _bridge;
  final Pointer<CFDecoderSession> _ptr;
  final Duration duration;

  PreviewSession._(this._bridge, this._ptr, this.duration);

  static PreviewSession open(
    NativeBridge bridge,
    String path, {
    int targetWidth = 960,
  }) {
    final ptr = bridge.openDecoder(path, targetWidth);
    final duration = Duration(microseconds: bridge.decoderDurationUs(ptr));
    return PreviewSession._(bridge, ptr, duration);
  }

  Future<ui.Image> frameAt(Duration time) =>
      _bridge.decoderFrameAt(_ptr, time.inMicroseconds);

  RawThumb framePixelsAt(Duration time) =>
      _bridge.framePixels(_ptr, time.inMicroseconds);

  int setFilters(String filterDesc) =>
      _bridge.decoderSetFilters(_ptr, filterDesc);

  void close() => _bridge.closeDecoder(_ptr);
}
