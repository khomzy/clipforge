import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'native_bridge.dart';

typedef _SetFiltersC = Int32 Function(Pointer<CFDecoderSession>, Pointer<Utf8>);
typedef _SetFiltersDart = int Function(Pointer<CFDecoderSession>, Pointer<Utf8>);

extension NativeBridgeFilters on NativeBridge {
  static late final _SetFiltersDart setFiltersFn =
      NativeBridge().lib.lookupFunction<_SetFiltersC, _SetFiltersDart>(
          'cf_decoder_set_filters');

  int decoderSetFilters(Pointer<CFDecoderSession> session, String desc) {
    final p = desc.toNativeUtf8();
    try {
      return setFiltersFn(session, p);
    } finally {
      calloc.free(p);
    }
  }
}
