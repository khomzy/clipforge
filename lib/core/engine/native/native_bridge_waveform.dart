import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'native_bridge.dart';

final class CFWaveformBuffer extends Struct {
  external Pointer<Float> peaks;
  @Int32() external int count;
}

typedef _WaveC = Int32 Function(Pointer<Utf8>, Int32, Pointer<CFWaveformBuffer>);
typedef _WaveDart = int Function(Pointer<Utf8>, int, Pointer<CFWaveformBuffer>);
typedef _WaveFreeC = Void Function(Pointer<CFWaveformBuffer>);
typedef _WaveFreeDart = void Function(Pointer<CFWaveformBuffer>);

extension NativeBridgeWaveform on NativeBridge {
  static late final _WaveDart waveFn =
      NativeBridge().lib.lookupFunction<_WaveC, _WaveDart>('cf_waveform_generate');
  static late final _WaveFreeDart waveFreeFn =
      NativeBridge().lib.lookupFunction<_WaveFreeC, _WaveFreeDart>('cf_free_waveform');

  List<double> generateWaveform(String path, int buckets) {
    final pathPtr = path.toNativeUtf8();
    final bufPtr = calloc<CFWaveformBuffer>();
    try {
      final code = waveFn(pathPtr, buckets, bufPtr);
      if (code != 0) {
        throw ClipForgeEngineException(code, 'Waveform failed: $path');
      }
      final buf = bufPtr.ref;
      return List<double>.from(buf.peaks.asTypedList(buf.count));
    } finally {
      waveFreeFn(bufPtr);
      calloc.free(bufPtr);
      calloc.free(pathPtr);
    }
  }
}
