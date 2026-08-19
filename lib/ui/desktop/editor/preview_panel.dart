import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/engine/clipforge_engine.dart';
import '../../../core/engine/native/native_bridge.dart';
import '../../../core/engine/native/native_bridge_raw.dart';
import '../../../core/engine/playback_session.dart';
import '../../../core/engine/preview_session.dart';
import '../../../core/models/project.dart';
import '../../../features/editor/editor_bus.dart';
import '../../../features/effects/clip_effects.dart';
import '../../../features/effects/node_model.dart';

class PreviewPanel extends StatefulWidget {
  final ClipForgeEngine engine;
  final ClipForgeProject project;

  const PreviewPanel({super.key, required this.engine, required this.project});

  @override
  State<PreviewPanel> createState() => _PreviewPanelState();
}

class _FrameRequest {
  final String path;
  final int srcUs;
  final String desc;
  _FrameRequest(this.path, this.srcUs, this.desc);
}

class _MergeConfig {
  final String overlayPath;
  final int mode;
  _MergeConfig(this.overlayPath, this.mode);
}

class _PreviewPanelState extends State<PreviewPanel> {
  final Map<String, PreviewSession> _sessions = {};
  final Map<String, PlaybackSession> _playbacks = {};
  ui.Image? _frame;
  bool _gap = false;
  List<String> _gapTexts = [];
  int _posUs = 0;
  int _durationUs = 0;
  bool _playing = false;
  bool _decoding = false;
  _FrameRequest? _pending;
  String _lastDesc = '__init__';
  double _quality = 1.0;
  Timer? _playTimer;

  @override
  void initState() {
    super.initState();
    EditorBus.seekRequest.addListener(_onSeekRequested);
    EditorBus.mediaVersion.addListener(_onMediaChanged);
    EditorBus.filtersVersion.addListener(_onFiltersChanged);
    _durationUs = widget.project.timeline.durationUs;
    _openPlaybacks();
    _requestAt(0);
  }

  @override
  void dispose() {
    EditorBus.seekRequest.removeListener(_onSeekRequested);
    EditorBus.mediaVersion.removeListener(_onMediaChanged);
    EditorBus.filtersVersion.removeListener(_onFiltersChanged);
    _playTimer?.cancel();
    for (final p in _playbacks.values) {
      p.close();
    }
    for (final s in _sessions.values) {
      s.close();
    }
    super.dispose();
  }

  TimelineClip? _clipAt(int t, String type) {
    for (final tr in widget.project.timeline.tracks) {
      if (tr.type != type) continue;
      for (final c in tr.clips) {
        if (t >= c.startUs && t < c.endUs) return c;
      }
    }
    return null;
  }

  List<TimelineClip> _textsAt(int t) {
    final out = <TimelineClip>[];
    for (final tr in widget.project.timeline.tracks) {
      if (tr.type != 'text') continue;
      for (final c in tr.clips) {
        if (t >= c.startUs && t < c.endUs) out.add(c);
      }
    }
    return out;
  }

  _MergeConfig? _mergeConfig() {
    for (final n in GraphStore.graph.nodes) {
      if (n.kind != NodeKind.merge) continue;
      final id = n.params['overlayAsset'] as String? ?? '';
      if (id.isEmpty) continue;
      final asset = widget.project.assetById(id);
      if (asset == null) continue;
      return _MergeConfig(
          asset.originalPath, (n.params['mode'] as num?)?.toInt() ?? 0);
    }
    return null;
  }

  String _descAt(int t, TimelineClip clip) {
    final parts = <String>[];
    final fx = clipFilterDesc(
      clip.effects,
      inSec: clip.inUs / 1000000,
      durSec: clip.durationUs / 1000000,
    );
    if (fx.isNotEmpty) parts.add(fx);
    final cg = buildFilterDesc(GraphStore.graphFor(clip.id));
    if (cg.isNotEmpty) parts.add(cg);
    final gd = buildFilterDesc(GraphStore.graph);
    if (gd.isNotEmpty) parts.add(gd);
    for (final tc in _textsAt(t)) {
      final td = textOverlayDesc(tc.effects);
      if (td.isNotEmpty) parts.add(td);
    }
    if (EditorBus.filterDesc.isNotEmpty) parts.add(EditorBus.filterDesc);
    return parts.join(',');
  }

  Future<void> _openPlaybacks() async {
    for (final tr in widget.project.timeline.tracks) {
      if (tr.type != 'audio') continue;
      for (final c in tr.clips) {
        final asset = widget.project.assetById(c.assetId);
        if (asset == null || _playbacks.containsKey(asset.originalPath)) {
          continue;
        }
        try {
          _playbacks[asset.originalPath] =
              await widget.engine.openPlayback(asset.originalPath);
        } catch (_) {}
      }
    }
  }

  void _manageAudio(int pos) {
    if (!_playing) {
      _pauseAllAudio();
      return;
    }
    final ac = _clipAt(pos, 'audio');
    String? activePath;
    int expected = 0;
    if (ac != null) {
      final asset = widget.project.assetById(ac.assetId);
      activePath = asset?.originalPath;
      expected = ac.inUs + (pos - ac.startUs);
    }
    _playbacks.forEach((path, pb) {
      try {
        if (path == activePath) {
          if ((pb.positionUs - expected).abs() > 150000) pb.seek(expected);
          pb.start();
        } else {
          pb.pause();
        }
      } catch (_) {}
    });
  }

  void _pauseAllAudio() {
    for (final pb in _playbacks.values) {
      try {
        pb.pause();
      } catch (_) {}
    }
  }

  void _onMediaChanged() {
    setState(() => _durationUs = widget.project.timeline.durationUs);
    _openPlaybacks();
    _requestAt(_posUs);
  }

  void _onFiltersChanged() {
    _requestAt(_posUs);
  }

  void _onSeekRequested() {
    final us = EditorBus.seekRequest.value;
    if (us >= 0) _seek(us);
  }

  Uint8List _composite(RawThumb base, RawThumb over, int mode) {
    final b = base.pixels;
    final o = over.pixels;
    final out = Uint8List(b.length);
    if (mode == 1 && over.width >= 4 && over.height >= 4) {
      // Picture-in-picture
      out.setAll(0, b);
      final w = base.width, h = base.height;
      final pw = w ~/ 4, ph = h ~/ 4;
      final ox = w - pw - 16, oy = h - ph - 16;
      for (int y = 0; y < ph; y++) {
        for (int x = 0; x < pw; x++) {
          final si = ((y * 4) * over.width + (x * 4)) * 4;
          final di = ((oy + y) * w + (ox + x)) * 4;
          if (si + 3 < o.length && di + 3 < out.length) {
            out[di] = o[si];
            out[di + 1] = o[si + 1];
            out[di + 2] = o[si + 2];
            out[di + 3] = 255;
          }
        }
      }
      return out;
    }
    final n = b.length < o.length ? b.length : o.length;
    for (int i = 0; i < n; i += 4) {
      final r1 = b[i], g1 = b[i + 1], b1 = b[i + 2];
      final r2 = o[i], g2 = o[i + 1], b2 = o[i + 2];
      if (mode == 2) {
        out[i] = (255 - ((255 - r1) * (255 - r2)) ~/ 255);
        out[i + 1] = (255 - ((255 - g1) * (255 - g2)) ~/ 255);
        out[i + 2] = (255 - ((255 - b1) * (255 - b2)) ~/ 255);
      } else if (mode == 3) {
        out[i] = (r1 - r2).abs();
        out[i + 1] = (g1 - g2).abs();
        out[i + 2] = (b1 - b2).abs();
      } else {
        out[i] = ((r1 + r2) ~/ 2);
        out[i + 1] = ((g1 + g2) ~/ 2);
        out[i + 2] = ((b1 + b2) ~/ 2);
      }
      out[i + 3] = 255;
    }
    return out;
  }

  void _requestAt(int t) {
    if (_durationUs > 0) t = t.clamp(0, _durationUs);
    final clip = _clipAt(t, 'video');
    if (clip == null) {
      final ts = _textsAt(t)
          .map((tc) => (tc.effects['text'] as String? ?? ''))
          .where((x) => x.isNotEmpty)
          .toList();
      setState(() {
        _gap = true;
        _posUs = t;
        _gapTexts = ts;
      });
      EditorBus.publishPosition(t);
      if (!_playing) _pauseAllAudio();
      return;
    }
    final asset = widget.project.assetById(clip.assetId);
    if (asset == null) return;
    int src = clip.inUs + (t - clip.startUs);
    for (final n in GraphStore.graphFor(clip.id).nodes) {
      if (n.kind != NodeKind.freeze) continue;
      final at =
          (((n.params['at'] as num?)?.toDouble() ?? 0) * 1000000).round();
      final hold =
          (((n.params['hold'] as num?)?.toDouble() ?? 1) * 1000000).round();
      final ws = clip.startUs + at;
      if (t >= ws && t < ws + hold) {
        src = clip.inUs + at;
        break;
      }
    }
    setState(() {
      _gap = false;
      _posUs = t;
    });
    EditorBus.publishPosition(t);
    _pending = _FrameRequest(asset.originalPath, src, _descAt(t, clip));
    _pump();
  }

  Future<void> _pump() async {
    if (_decoding) return;
    _decoding = true;
    while (_pending != null) {
      final req = _pending!;
      _pending = null;
      try {
        final session = _sessions[req.path] ??= PreviewSession.open(
            NativeBridge(), req.path,
            targetWidth: (960 * _quality).round());
        if (req.desc != _lastDesc) {
          session.setFilters(req.desc);
          _lastDesc = req.desc;
        }
        final merge = _mergeConfig();
        if (merge != null) {
          final base = session.framePixelsAt(Duration(microseconds: req.srcUs));
          final overSession = _sessions[merge.overlayPath] ??=
              PreviewSession.open(NativeBridge(), merge.overlayPath,
                  targetWidth: (960 * _quality).round());
          final over = overSession
              .framePixelsAt(Duration(microseconds: req.srcUs));
          final px = _composite(base, over, merge.mode);
          final c = Completer<ui.Image>();
          ui.decodeImageFromPixels(
              px, base.width, base.height, ui.PixelFormat.rgba8888, c.complete);
          final img = await c.future;
          if (mounted) setState(() => _frame = img);
        } else {
          final img =
              await session.frameAt(Duration(microseconds: req.srcUs));
          if (mounted) setState(() => _frame = img);
        }
      } catch (_) {}
    }
    _decoding = false;
  }

  void _seek(int us) {
    if (_durationUs <= 0) return;
    _requestAt(us);
    if (!_playing) _pauseAllAudio();
  }

  void _stopPlay() {
    _playTimer?.cancel();
    _pauseAllAudio();
    setState(() => _playing = false);
  }

  void _togglePlay() {
    if (_playing) {
      _stopPlay();
      return;
    }
    setState(() => _playing = true);
    _playTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      final pos = _posUs + 33000;
      if (_durationUs > 0 && pos >= _durationUs - 30000) {
        _stopPlay();
        _seek(0);
        return;
      }
      _manageAudio(pos);
      _requestAt(pos);
    });
  }

  String _timecode(int us) {
    final d = Duration(microseconds: us);
    final h = d.inHours.toString().padLeft(2, '0');
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final f =
        (d.inMilliseconds.remainder(1000) ~/ 33).toString().padLeft(2, '0');
    return '$h:$m:$s:$f';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0A0F16),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF000000),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF17202D)),
                ),
                child: _frame != null && !_gap
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: RawImage(image: _frame, fit: BoxFit.contain),
                      )
                    : Stack(
                        alignment: Alignment.center,
                        children: [
                          Center(
                            child: Text(
                              widget.project.assets.isEmpty
                                  ? 'No media imported'
                                  : (_gap ? '' : 'Preview unavailable'),
                              style: const TextStyle(color: Colors.white38),
                            ),
                          ),
                          if (_gap && _gapTexts.isNotEmpty)
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final txt in _gapTexts)
                                  Text(txt,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 26,
                                          fontWeight: FontWeight.w600)),
                              ],
                            ),
                        ],
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PopupMenuButton<double>(
                  tooltip: 'Preview quality',
                  onSelected: (v) {
                    setState(() => _quality = v);
                    for (final ss in _sessions.values) {
                      ss.close();
                    }
                    _sessions.clear();
                    _lastDesc = '__init__';
                    _requestAt(_posUs);
                  },
                  itemBuilder: (_) => [
                    for (final q in [1.0, 0.7, 0.5, 0.2, 0.1])
                      PopupMenuItem(
                          value: q, child: Text('${(q * 100).round()}%')),
                  ],
                  child: Text('${(_quality * 100).round()}%',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12)),
                ),
                const SizedBox(width: 12),
                Text(_timecode(_posUs),
                    style:
                        const TextStyle(color: Color(0xFF4B9BFF), fontSize: 13)),
                const SizedBox(width: 24),
                IconButton(
                    tooltip: 'Back 1s',
                    onPressed: () => _seek(_posUs - 1000000),
                    icon: const Icon(Icons.skip_previous, size: 20)),
                IconButton(
                    tooltip: 'Back 1 frame',
                    onPressed: () => _seek(_posUs - 33000),
                    icon: const Icon(Icons.fast_rewind, size: 20)),
                IconButton(
                    tooltip: _playing ? 'Pause' : 'Play',
                    onPressed: _durationUs > 0 ? _togglePlay : null,
                    icon: Icon(_playing ? Icons.pause : Icons.play_arrow,
                        size: 28)),
                IconButton(
                    tooltip: 'Forward 1 frame',
                    onPressed: () => _seek(_posUs + 33000),
                    icon: const Icon(Icons.fast_forward, size: 20)),
                IconButton(
                    tooltip: 'Forward 1s',
                    onPressed: () => _seek(_posUs + 1000000),
                    icon: const Icon(Icons.skip_next, size: 20)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Slider(
              value: _posUs.toDouble(),
              max: _durationUs > 0 ? _durationUs.toDouble() : 1,
              onChanged: (v) => _seek(v.toInt()),
            ),
          ),
        ],
      ),
    );
  }
}
