import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'native_bridge.dart';

final class CFExportSession extends Opaque {}

typedef _StartC = Pointer<CFExportSession> Function(
    Pointer<Utf8>, Pointer<Utf8>, Int32, Int32, Int32, Int32);
typedef _StartDart = Pointer<CFExportSession> Function(
    Pointer<Utf8>, Pointer<Utf8>, int, int, int, int);
typedef _ProgressC = Float Function(Pointer<CFExportSession>);
typedef _ProgressDart = double Function(Pointer<CFExportSession>);
typedef _StatusC = Int32 Function(Pointer<CFExportSession>);
typedef _StatusDart = int Function(Pointer<CFExportSession>);
typedef _CancelC = Void Function(Pointer<CFExportSession>);
typedef _CancelDart = void Function(Pointer<CFExportSession>);
typedef _FreeC = Void Function(Pointer<CFExportSession>);
typedef _FreeDart = void Function(Pointer<CFExportSession>);

extension NativeBridgeExport on NativeBridge {
  static late final _StartDart startFn =
      NativeBridge().lib.lookupFunction<_StartC, _StartDart>('cf_export_start');
  static late final _ProgressDart progressFn =
      NativeBridge().lib.lookupFunction<_ProgressC, _ProgressDart>('cf_export_progress');
  static late final _StatusDart statusFn =
      NativeBridge().lib.lookupFunction<_StatusC, _StatusDart>('cf_export_status');
  static late final _CancelDart cancelFn =
      NativeBridge().lib.lookupFunction<_CancelC, _CancelDart>('cf_export_cancel');
  static late final _FreeDart freeFn =
      NativeBridge().lib.lookupFunction<_FreeC, _FreeDart>('cf_export_free');

  Pointer<CFExportSession> exportStart(
    String plan,
    String outPath,
    int width,
    int height,
    int fps,
    int videoBitrateKbps,
  ) {
    final planPtr = plan.toNativeUtf8();
    final outPtr = outPath.toNativeUtf8();
    try {
      final h = startFn(planPtr, outPtr, width, height, fps, videoBitrateKbps);
      if (h == nullptr) {
        throw ClipForgeEngineException(-2, 'Export failed to start');
      }
      return h;
    } finally {
      calloc.free(planPtr);
      calloc.free(outPtr);
    }
  }

  double exportProgress(Pointer<CFExportSession> h) => progressFn(h);

  int exportStatus(Pointer<CFExportSession> h) => statusFn(h);

  void exportCancel(Pointer<CFExportSession> h) => cancelFn(h);

  void exportFree(Pointer<CFExportSession> h) => freeFn(h);
}
