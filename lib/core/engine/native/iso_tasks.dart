import 'dart:isolate';

import 'native_bridge.dart';
import 'native_bridge_raw.dart';

RawThumb isoThumb(List<Object> a) => NativeBridge()
    .thumbnailPixels(a[0] as String, a[1] as int, a[2] as int);

List<double> isoWave(List<Object> a) =>
    NativeBridge().waveformPixels(a[0] as String, a[1] as int);

Future<RawThumb> thumbAsync(String path, int timeUs, int width) =>
    Isolate.run(() => isoThumb([path, timeUs, width]));

Future<List<double>> waveAsync(String path, int buckets) =>
    Isolate.run(() => isoWave([path, buckets]));
