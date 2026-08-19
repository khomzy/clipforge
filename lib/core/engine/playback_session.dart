import 'dart:ffi';

import 'native/native_bridge.dart';

class PlaybackSession {
  final NativeBridge _bridge;
  final Pointer<CFPlaybackSession> _ptr;

  PlaybackSession._(this._bridge, this._ptr);

  static PlaybackSession open(NativeBridge bridge, String path) {
    return PlaybackSession._(bridge, bridge.openPlayback(path));
  }

  void start() => _bridge.playbackStart(_ptr);

  void pause() => _bridge.playbackPause(_ptr);

  void seek(int timeUs) => _bridge.playbackSeek(_ptr, timeUs);

  int get positionUs => _bridge.playbackPositionUs(_ptr);

  void close() => _bridge.playbackClose(_ptr);
}
