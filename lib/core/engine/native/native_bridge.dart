import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';

import '../media_metadata.dart';

typedef CfEngineVersionC = Pointer<Utf8> Function();
typedef CfEngineVersionDart = Pointer<Utf8> Function();
typedef CfFreeStringC = Void Function(Pointer<Utf8>);
typedef CfFreeStringDart = void Function(Pointer<Utf8>);

typedef CfMediaProbeC = Int32 Function(Pointer<Utf8>, Pointer<CFMediaMetadata>);
typedef CfMediaProbeDart = int Function(Pointer<Utf8>, Pointer<CFMediaMetadata>);
typedef CfFreeMetadataC = Void Function(Pointer<CFMediaMetadata>);
typedef CfFreeMetadataDart = void Function(Pointer<CFMediaMetadata>);

typedef CfThumbnailC = Int32 Function(
    Pointer<Utf8>, Int64, Int32, Pointer<CFImageBuffer>);
typedef CfThumbnailDart = int Function(
    Pointer<Utf8>, int, int, Pointer<CFImageBuffer>);
typedef CfFreeImageC = Void Function(Pointer<CFImageBuffer>);
typedef CfFreeImageDart = void Function(Pointer<CFImageBuffer>);

typedef CfDecoderOpenC = Pointer<CFDecoderSession> Function(Pointer<Utf8>, Int32);
typedef CfDecoderOpenDart = Pointer<CFDecoderSession> Function(Pointer<Utf8>, int);
typedef CfDecoderCloseC = Void Function(Pointer<CFDecoderSession>);
typedef CfDecoderCloseDart = void Function(Pointer<CFDecoderSession>);
typedef CfDecoderDurationC = Int64 Function(Pointer<CFDecoderSession>);
typedef CfDecoderDurationDart = int Function(Pointer<CFDecoderSession>);
typedef CfDecoderFrameAtC = Int32 Function(
    Pointer<CFDecoderSession>, Int64, Pointer<CFImageBuffer>);
typedef CfDecoderFrameAtDart = int Function(
    Pointer<CFDecoderSession>, int, Pointer<CFImageBuffer>);

typedef CfPlaybackOpenC = Pointer<CFPlaybackSession> Function(Pointer<Utf8>);
typedef CfPlaybackOpenDart = Pointer<CFPlaybackSession> Function(Pointer<Utf8>);
typedef CfPlaybackCloseC = Void Function(Pointer<CFPlaybackSession>);
typedef CfPlaybackCloseDart = void Function(Pointer<CFPlaybackSession>);
typedef CfPlaybackStartC = Int32 Function(Pointer<CFPlaybackSession>);
typedef CfPlaybackStartDart = int Function(Pointer<CFPlaybackSession>);
typedef CfPlaybackPauseC = Void Function(Pointer<CFPlaybackSession>);
typedef CfPlaybackPauseDart = void Function(Pointer<CFPlaybackSession>);
typedef CfPlaybackSeekC = Void Function(Pointer<CFPlaybackSession>, Int64);
typedef CfPlaybackSeekDart = void Function(Pointer<CFPlaybackSession>, int);
typedef CfPlaybackPosC = Int64 Function(Pointer<CFPlaybackSession>);
typedef CfPlaybackPosDart = int Function(Pointer<CFPlaybackSession>);

final class CFMediaMetadata extends Struct {
  @Int64() external int durationUs;
  @Int64() external int fileSize;
  @Int32() external int width;
  @Int32() external int height;
  @Double() external double fps;
  @Int32() external int hasVideo;
  @Int32() external int hasAudio;
  external Pointer<Utf8> formatName;
  external Pointer<Utf8> videoCodec;
  external Pointer<Utf8> audioCodec;
}

final class CFImageBuffer extends Struct {
  external Pointer<Uint8> pixels;
  @Int32() external int width;
  @Int32() external int height;
}

final class CFDecoderSession extends Opaque {}

final class CFPlaybackSession extends Opaque {}

class ClipForgeEngineException implements Exception {
  final int code;
  final String message;
  const ClipForgeEngineException(this.code, this.message);

  @override
  String toString() => 'ClipForgeEngineException($code): $message';
}

class NativeBridge {
  late final DynamicLibrary lib;
  late final CfEngineVersionDart _cfEngineVersion;
  late final CfFreeStringDart _cfFreeString;
  late final CfMediaProbeDart _cfMediaProbe;
  late final CfFreeMetadataDart _cfFreeMetadata;
  late final CfThumbnailDart _cfThumbnail;
  late final CfFreeImageDart _cfFreeImage;
  late final CfDecoderOpenDart _cfDecoderOpen;
  late final CfDecoderCloseDart _cfDecoderClose;
  late final CfDecoderDurationDart _cfDecoderDuration;
  late final CfDecoderFrameAtDart _cfDecoderFrameAt;
  late final CfPlaybackOpenDart _cfPlaybackOpen;
  late final CfPlaybackCloseDart _cfPlaybackClose;
  late final CfPlaybackStartDart _cfPlaybackStart;
  late final CfPlaybackPauseDart _cfPlaybackPause;
  late final CfPlaybackSeekDart _cfPlaybackSeek;
  late final CfPlaybackPosDart _cfPlaybackPos;

  static final NativeBridge _instance = NativeBridge._internal();
  factory NativeBridge() => _instance;

  NativeBridge._internal() {
    lib = _loadLibrary();
    _cfEngineVersion = lib.lookupFunction<CfEngineVersionC, CfEngineVersionDart>('cf_engine_version');
    _cfFreeString = lib.lookupFunction<CfFreeStringC, CfFreeStringDart>('cf_free_string');
    _cfMediaProbe = lib.lookupFunction<CfMediaProbeC, CfMediaProbeDart>('cf_media_probe');
    _cfFreeMetadata = lib.lookupFunction<CfFreeMetadataC, CfFreeMetadataDart>('cf_free_metadata');
    _cfThumbnail = lib.lookupFunction<CfThumbnailC, CfThumbnailDart>('cf_thumbnail_generate');
    _cfFreeImage = lib.lookupFunction<CfFreeImageC, CfFreeImageDart>('cf_free_image');
    _cfDecoderOpen = lib.lookupFunction<CfDecoderOpenC, CfDecoderOpenDart>('cf_decoder_open');
    _cfDecoderClose = lib.lookupFunction<CfDecoderCloseC, CfDecoderCloseDart>('cf_decoder_close');
    _cfDecoderDuration = lib.lookupFunction<CfDecoderDurationC, CfDecoderDurationDart>('cf_decoder_duration_us');
    _cfDecoderFrameAt = lib.lookupFunction<CfDecoderFrameAtC, CfDecoderFrameAtDart>('cf_decoder_frame_at');
    _cfPlaybackOpen = lib.lookupFunction<CfPlaybackOpenC, CfPlaybackOpenDart>('cf_playback_open');
    _cfPlaybackClose = lib.lookupFunction<CfPlaybackCloseC, CfPlaybackCloseDart>('cf_playback_close');
    _cfPlaybackStart = lib.lookupFunction<CfPlaybackStartC, CfPlaybackStartDart>('cf_playback_start');
    _cfPlaybackPause = lib.lookupFunction<CfPlaybackPauseC, CfPlaybackPauseDart>('cf_playback_pause');
    _cfPlaybackSeek = lib.lookupFunction<CfPlaybackSeekC, CfPlaybackSeekDart>('cf_playback_seek');
    _cfPlaybackPos = lib.lookupFunction<CfPlaybackPosC, CfPlaybackPosDart>('cf_playback_position_us');
  }

  DynamicLibrary _loadLibrary() {
    if (Platform.isLinux) return DynamicLibrary.open('libclipforge_engine.so');
    if (Platform.isMacOS) return DynamicLibrary.open('libclipforge_engine.dylib');
    if (Platform.isWindows) return DynamicLibrary.open('clipforge_engine.dll');
    if (Platform.isAndroid) return DynamicLibrary.open('libclipforge_engine.so');
    throw UnsupportedError('Platform not supported by ClipForge Engine');
  }

  String getEngineVersion() {
    final ptr = _cfEngineVersion();
    final version = ptr.toDartString();
    _cfFreeString(ptr);
    return version;
  }

  MediaMetadata probeMedia(String path) {
    final pathPtr = path.toNativeUtf8();
    final metaPtr = calloc<CFMediaMetadata>();
    try {
      final code = _cfMediaProbe(pathPtr, metaPtr);
      if (code != 0) {
        throw ClipForgeEngineException(code, 'Failed to probe media: $path');
      }
      final m = metaPtr.ref;
      return MediaMetadata(
        duration: Duration(microseconds: m.durationUs),
        fileSize: m.fileSize,
        width: m.width,
        height: m.height,
        fps: m.fps,
        hasVideo: m.hasVideo == 1,
        hasAudio: m.hasAudio == 1,
        formatName: m.formatName.toDartString(),
        videoCodec: m.videoCodec.toDartString(),
        audioCodec: m.audioCodec.toDartString(),
      );
    } finally {
      _cfFreeMetadata(metaPtr);
      calloc.free(metaPtr);
      calloc.free(pathPtr);
    }
  }

  Future<ui.Image> generateThumbnail(
    String path, {
    int timeUs = 1000000,
    int targetWidth = 320,
  }) {
    final pathPtr = path.toNativeUtf8();
    final bufPtr = calloc<CFImageBuffer>();
    try {
      final code = _cfThumbnail(pathPtr, timeUs, targetWidth, bufPtr);
      if (code != 0) {
        throw ClipForgeEngineException(code, 'Thumbnail failed: $path');
      }
      return _pixelsToImage(bufPtr);
    } finally {
      _cfFreeImage(bufPtr);
      calloc.free(bufPtr);
      calloc.free(pathPtr);
    }
  }

  Pointer<CFDecoderSession> openDecoder(String path, int targetWidth) {
    final pathPtr = path.toNativeUtf8();
    try {
      final ptr = _cfDecoderOpen(pathPtr, targetWidth);
      if (ptr == nullptr) {
        throw ClipForgeEngineException(-2, 'Cannot open decoder: $path');
      }
      return ptr;
    } finally {
      calloc.free(pathPtr);
    }
  }

  void closeDecoder(Pointer<CFDecoderSession> session) =>
      _cfDecoderClose(session);

  int decoderDurationUs(Pointer<CFDecoderSession> session) =>
      _cfDecoderDuration(session);

  Future<ui.Image> decoderFrameAt(Pointer<CFDecoderSession> session, int timeUs) {
    final bufPtr = calloc<CFImageBuffer>();
    try {
      final code = _cfDecoderFrameAt(session, timeUs, bufPtr);
      if (code != 0) {
        throw ClipForgeEngineException(code, 'Frame decode failed');
      }
      return _pixelsToImage(bufPtr);
    } finally {
      _cfFreeImage(bufPtr);
      calloc.free(bufPtr);
    }
  }

  Pointer<CFPlaybackSession> openPlayback(String path) {
    final pathPtr = path.toNativeUtf8();
    try {
      final ptr = _cfPlaybackOpen(pathPtr);
      if (ptr == nullptr) {
        throw ClipForgeEngineException(-2, 'Cannot open playback: $path');
      }
      return ptr;
    } finally {
      calloc.free(pathPtr);
    }
  }

  void playbackClose(Pointer<CFPlaybackSession> s) => _cfPlaybackClose(s);

  void playbackStart(Pointer<CFPlaybackSession> s) {
    final code = _cfPlaybackStart(s);
    if (code != 0) {
      throw ClipForgeEngineException(code, 'Playback start failed');
    }
  }

  void playbackPause(Pointer<CFPlaybackSession> s) => _cfPlaybackPause(s);

  void playbackSeek(Pointer<CFPlaybackSession> s, int timeUs) =>
      _cfPlaybackSeek(s, timeUs);

  int playbackPositionUs(Pointer<CFPlaybackSession> s) => _cfPlaybackPos(s);

  Future<ui.Image> _pixelsToImage(Pointer<CFImageBuffer> bufPtr) {
    final buf = bufPtr.ref;
    final pixels =
        Uint8List.fromList(buf.pixels.asTypedList(buf.width * buf.height * 4));
    final w = buf.width;
    final h = buf.height;
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels, w, h, ui.PixelFormat.rgba8888, completer.complete,
    );
    return completer.future;
  }
}
