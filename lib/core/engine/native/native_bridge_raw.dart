import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'native_bridge.dart';
import 'native_bridge_waveform.dart';

class RawThumb {
  final Uint8List pixels;
  final int width;
  final int height;
  RawThumb(this.pixels, this.width, this.height);
}

typedef _ThumbC = Int32 Function(
    Pointer<Utf8>, Int64, Int32, Pointer<CFImageBuffer>);
typedef _ThumbD = int Function(
    Pointer<Utf8>, int, int, Pointer<CFImageBuffer>);
typedef _FreeImgC = Void Function(Pointer<CFImageBuffer>);
typedef _FreeImgD = void Function(Pointer<CFImageBuffer>);
typedef _WaveC = Int32 Function(Pointer<Utf8>, Int32, Pointer<CFWaveformBuffer>);
typedef _WaveD = int Function(Pointer<Utf8>, int, Pointer<CFWaveformBuffer>);
typedef _FreeWaveC = Void Function(Pointer<CFWaveformBuffer>);
typedef _FreeWaveD = void Function(Pointer<CFWaveformBuffer>);

extension NativeBridgeRaw on NativeBridge {
  static late final _ThumbD thumbFn =
      NativeBridge().lib.lookupFunction<_ThumbC, _ThumbD>('cf_thumbnail_generate');
  static late final _FreeImgD freeImgFn =
      NativeBridge().lib.lookupFunction<_FreeImgC, _FreeImgD>('cf_free_image');
  static late final _WaveD waveFn =
      NativeBridge().lib.lookupFunction<_WaveC, _WaveD>('cf_waveform_generate');
  static late final _FreeWaveD freeWaveFn =
      NativeBridge().lib.lookupFunction<_FreeWaveC, _FreeWaveD>('cf_free_waveform');

  RawThumb thumbnailPixels(String path, int timeUs, int width) {
    final p = path.toNativeUtf8();
    final b = calloc<CFImageBuffer>();
    try {
      final code = thumbFn(p, timeUs, width, b);
      if (code != 0) throw Exception('thumb failed');
      final buf = b.ref;
      final px = Uint8List.fromList(
          buf.pixels.asTypedList(buf.width * buf.height * 4));
      return RawThumb(px, buf.width, buf.height);
    } finally {
      NativeBridgeRaw.freeImgFn(b);
      calloc.free(b);
      calloc.free(p);
    }
  }

  List<double> waveformPixels(String path, int buckets) {
    final p = path.toNativeUtf8();
    final b = calloc<CFWaveformBuffer>();
    try {
      final code = waveFn(p, buckets, b);
      if (code != 0) throw Exception('wave failed');
      return List<double>.from(b.ref.peaks.asTypedList(b.ref.count));
    } finally {
      freeWaveFn(b);
      calloc.free(b);
      calloc.free(p);
    }
  }
}

typedef _FrameAtC = Int32 Function(
    Pointer<CFDecoderSession>, Int64, Pointer<CFImageBuffer>);
typedef _FrameAtD = int Function(
    Pointer<CFDecoderSession>, int, Pointer<CFImageBuffer>);

extension NativeBridgeRaw2 on NativeBridge {
  static late final _FrameAtD frameAtFn =
      NativeBridge().lib.lookupFunction<_FrameAtC, _FrameAtD>('cf_decoder_frame_at');

  RawThumb framePixels(Pointer<CFDecoderSession> s, int timeUs) {
    final b = calloc<CFImageBuffer>();
    try {
      final code = frameAtFn(s, timeUs, b);
      if (code != 0) throw Exception('frame failed');
      final buf = b.ref;
      final px = Uint8List.fromList(
          buf.pixels.asTypedList(buf.width * buf.height * 4));
      return RawThumb(px, buf.width, buf.height);
    } finally {
      NativeBridgeRaw.freeImgFn(b);
      calloc.free(b);
    }
  }
}
