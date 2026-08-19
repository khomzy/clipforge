import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/engine/native/native_bridge.dart';
import '../../../core/engine/native/iso_tasks.dart';
import '../../../core/engine/native/native_bridge_waveform.dart';
import '../../../core/models/project.dart';
import '../../../features/editor/editor_bus.dart';

const double _waveRes = 100.0;

class TimelinePanel extends StatefulWidget {
  final ClipForgeProject project;
  final String? selectedClipId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onSplit;
  final VoidCallback onDelete;
  final Map<String, dynamic> Function() snapshot;
  final void Function(String, Map<String, dynamic>) commit;
  final VoidCallback onChanged;
  final VoidCallback onAddText;
  final VoidCallback onAddTrack;

  const TimelinePanel({
    super.key,
    required this.project,
    required this.selectedClipId,
    required this.onSelect,
    required this.onSplit,
    required this.onDelete,
    required this.snapshot,
    required this.commit,
    required this.onChanged,
    required this.onAddText,
    required this.onAddTrack,
  });

  @override
  State<TimelinePanel> createState() => _TimelinePanelState();
}

class _TimelinePanelState extends State<TimelinePanel> {
  double _pps = 60.0;
  bool _fitted = false;

  int get _totalUs => widget.project.timeline.durationUs;

  void _fitZoom() {
    if (_fitted || _totalUs <= 0) return;
    _fitted = true;
    final secs = _totalUs / 1000000.0;
    _pps = (1100.0 / secs).clamp(2.0, 300.0);
  }

  void _seekFromX(double x) {
    if (_totalUs <= 0) return;
    final us = (x / _pps * 1000000).round().clamp(0, _totalUs);
    EditorBus.requestSeek(us);
  }

  String _tc(int us) {
    final d = Duration(microseconds: us);
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '00:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    _fitZoom();
    final tracks = widget.project.timeline.tracks;
    final width = (_totalUs / 1000000.0) * _pps + 240;

    return Container(
      height: 250,
      decoration: const BoxDecoration(
        color: Color(0xFF0B1119),
        border: Border(top: BorderSide(color: Color(0xFF17202D))),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              IconButton(
                  tooltip: 'Select',
                  onPressed: () {},
                  icon: const Icon(Icons.near_me, size: 16,
                      color: Color(0xFF2584FF))),
              IconButton(
                  tooltip: 'Split at playhead (B)',
                  onPressed: widget.selectedClipId == null
                      ? null
                      : widget.onSplit,
                  icon: const Icon(Icons.content_cut, size: 16)),
              IconButton(
                  tooltip: 'Delete selected (Del)',
                  onPressed: widget.selectedClipId == null
                      ? null
                      : widget.onDelete,
                  icon: const Icon(Icons.delete_outline, size: 16)),
              IconButton(
                  tooltip: 'Add text at playhead',
                  onPressed: widget.onAddText,
                  icon: const Icon(Icons.text_fields, size: 16)),
              IconButton(
                  tooltip: 'Add video/audio track',
                  onPressed: widget.onAddTrack,
                  icon: const Icon(Icons.playlist_add, size: 16)),
              const Spacer(),
              const Icon(Icons.remove, size: 14, color: Colors.white38),
              SizedBox(
                width: 140,
                child: Slider(
                  value: _pps,
                  min: 2,
                  max: 300,
                  onChanged: (v) => setState(() => _pps = v),
                ),
              ),
              const Icon(Icons.add, size: 14, color: Colors.white38),
              const SizedBox(width: 12),
            ],
          ),
          Expanded(
            child: tracks.isEmpty
                ? const Center(
                    child: Text('Timeline is empty — import media with +',
                        style:
                            TextStyle(color: Colors.white30, fontSize: 12)),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 110,
                        child: Column(
                          children: [
                            const SizedBox(height: 24),
                            for (final t in tracks) _TrackHeader(track: t),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: width,
                            child: GestureDetector(
                              onTapDown: (d) => _seekFromX(d.localPosition.dx),
                              child: Stack(
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        height: 24,
                                        child: CustomPaint(
                                            size: Size(width, 24),
                                            painter: _RulerPainter(_pps)),
                                      ),
                                      for (final t in tracks)
                                        _TrackLane(
                                          track: t,
                                          pps: _pps,
                                          project: widget.project,
                                          selectedClipId:
                                              widget.selectedClipId,
                                          onSelect: widget.onSelect,
                                          snapshot: widget.snapshot,
                                          commit: widget.commit,
                                          onChanged: widget.onChanged,
                                        ),
                                    ],
                                  ),
                                  ValueListenableBuilder<int>(
                                    valueListenable: EditorBus.positionUs,
                                    builder: (context, pos, _) => Positioned(
                                      left: (pos / 1000000.0) * _pps - 5,
                                      top: 0,
                                      bottom: 0,
                                      child: SizedBox(
                                        width: 12,
                                        child: Column(
                                          children: [
                                            const Icon(Icons.arrow_drop_down,
                                                size: 16,
                                                color: Color(0xFF2584FF)),
                                            Expanded(
                                              child: Container(
                                                  width: 2,
                                                  color: const Color(
                                                      0xFF2584FF)),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                Text('Project Duration: ${_tc(_totalUs)}',
                    style:
                        const TextStyle(fontSize: 11, color: Colors.white38)),
                const Spacer(),
                const Text(
                    'Click: select • B: split • Del: delete • drag clip edges: trim',
                    style: TextStyle(fontSize: 10, color: Colors.white24)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackHeader extends StatelessWidget {
  final TimelineTrack track;
  const _TrackHeader({required this.track});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          const SizedBox(width: 10),
          Icon(
            track.type == 'audio'
                ? Icons.music_note_outlined
                : track.type == 'text'
                    ? Icons.text_fields
                    : Icons.videocam_outlined,
            size: 14,
            color: Colors.white54,
          ),
          const SizedBox(width: 8),
          Text(track.name,
              style: const TextStyle(fontSize: 11, color: Colors.white70)),
          const Spacer(),
          const Icon(Icons.lock_open, size: 12, color: Colors.white24),
          const SizedBox(width: 6),
          const Icon(Icons.visibility_outlined, size: 12, color: Colors.white24),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _TrackLane extends StatelessWidget {
  final TimelineTrack track;
  final double pps;
  final ClipForgeProject project;
  final String? selectedClipId;
  final ValueChanged<String?> onSelect;
  final Map<String, dynamic> Function() snapshot;
  final void Function(String, Map<String, dynamic>) commit;
  final VoidCallback onChanged;

  const _TrackLane({
    required this.track,
    required this.pps,
    required this.project,
    required this.selectedClipId,
    required this.onSelect,
    required this.snapshot,
    required this.commit,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Stack(
        children: [
          for (final clip in track.clips)
            Positioned(
              left: (clip.startUs / 1000000.0) * pps,
              width: (clip.durationUs / 1000000.0) * pps,
              top: 4,
              bottom: 4,
              child: _ClipShell(
                clip: clip,
                track: track,
                project: project,
                asset: project.assetById(clip.assetId),
                pps: pps,
                selected: clip.id == selectedClipId,
                onSelect: () => onSelect(clip.id),
                snapshot: snapshot,
                commit: commit,
                onChanged: onChanged,
                content: track.type == 'audio'
                    ? _AudioClip(
                        asset: project.assetById(clip.assetId),
                        durationUs: clip.durationUs)
                    : track.type == 'text'
                        ? _TextClip(clip: clip)
                        : _VideoClip(
                            asset: project.assetById(clip.assetId),
                            durationUs: clip.durationUs,
                            widthPx: (clip.durationUs / 1000000.0) * pps),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------- CLIP SHELL: selection + trim handles ----------
class _ClipShell extends StatefulWidget {
  final TimelineClip clip;
  final TimelineTrack track;
  final ClipForgeProject project;
  final MediaAsset? asset;
  final double pps;
  final bool selected;
  final VoidCallback onSelect;
  final Map<String, dynamic> Function() snapshot;
  final void Function(String, Map<String, dynamic>) commit;
  final VoidCallback onChanged;
  final Widget content;

  const _ClipShell({
    required this.clip,
    required this.track,
    required this.project,
    required this.asset,
    required this.pps,
    required this.selected,
    required this.onSelect,
    required this.snapshot,
    required this.commit,
    required this.onChanged,
    required this.content,
  });

  @override
  State<_ClipShell> createState() => _ClipShellState();
}

class _ClipShellState extends State<_ClipShell> {
  Map<String, dynamic>? _before;
  double _accDy = 0;

  static const int _minDur = 100000;

  int get _assetDur =>
      widget.asset?.metadata.duration.inMicroseconds ?? widget.clip.durationUs;

  void _dragRight(double dx) {
    final delta = (dx / widget.pps * 1000000).round();
    final c = widget.clip;
    final maxDur = (_assetDur - c.inUs).clamp(_minDur, _assetDur);
    c.durationUs = (c.durationUs + delta).clamp(_minDur, maxDur);
  }

  void _dragLeft(double dx) {
    final delta = (dx / widget.pps * 1000000).round();
    final c = widget.clip;
    var d = delta;
    if (c.durationUs - d < _minDur) d = c.durationUs - _minDur;
    if (c.inUs + d < 0) d = -c.inUs;
    if (c.startUs + d < 0) d = -c.startUs;
    c.startUs += d;
    c.inUs += d;
    c.durationUs -= d;
  }

  Widget _handle(bool right) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        onPanStart: (_) => _before ??= widget.snapshot(),
        onPanUpdate: (d) {
          setState(() => right ? _dragRight(d.delta.dx) : _dragLeft(d.delta.dx));
          widget.onChanged();
        },
        onPanEnd: (_) {
          if (_before != null) {
            widget.commit('Trim', _before!);
            _before = null;
          }
        },
        child: Container(width: 8, color: Colors.white.withOpacity(0.15)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onSelect,
      onPanStart: (_) {
        _before ??= widget.snapshot();
        _accDy = 0;
      },
      onPanUpdate: (d) {
        final c = widget.clip;
        final dUs = (d.delta.dx / widget.pps * 1000000).round();
        c.startUs = math.max(0, c.startUs + dUs);
        _accDy += d.delta.dy;
        widget.onChanged();
      },
      onPanEnd: (_) {
        final shift = (_accDy / 56).round();
        if (shift != 0) {
          final same = widget.project.timeline.tracks
              .where((t) => t.type == widget.track.type)
              .toList();
          final idx = same.indexWhere((t) => t.id == widget.track.id);
          final ni = (idx + shift).clamp(0, same.length - 1);
          if (ni != idx) {
            same[idx].clips.remove(widget.clip);
            same[ni].clips.add(widget.clip);
          }
        }
        if (_before != null) {
          widget.commit('Move', _before!);
          _before = null;
        }
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: widget.selected ? const Color(0xFFFFD54F) : Colors.transparent,
            width: 2,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: widget.content),
            Positioned(left: 0, top: 0, bottom: 0, child: _handle(false)),
            Positioned(right: 0, top: 0, bottom: 0, child: _handle(true)),
          ],
        ),
      ),
    );
  }
}

// ---------- VIDEO FILMSTRIP ----------
class _VideoClip extends StatefulWidget {
  final MediaAsset? asset;
  final int durationUs;
  final double widthPx;

  const _VideoClip(
      {required this.asset, required this.durationUs, required this.widthPx});

  @override
  State<_VideoClip> createState() => _VideoClipState();
}

class _VideoClipState extends State<_VideoClip> {
  final List<ui.Image?> _frames = [];
  int _loadedFor = -1;

  @override
  void initState() {
    super.initState();
    _maybeLoad();
  }

  @override
  void didUpdateWidget(covariant _VideoClip old) {
    super.didUpdateWidget(old);
    if (old.widthPx != widget.widthPx) _maybeLoad();
  }

  void _maybeLoad() {
    final tiles = (widget.widthPx / 120).ceil().clamp(1, 8);
    if (tiles == _loadedFor || widget.asset == null) return;
    _loadedFor = tiles;
    _frames.clear();
    for (int i = 0; i < tiles; i++) {
      _frames.add(null);
    }
    final dur = widget.durationUs;
    for (int i = 0; i < tiles; i++) {
      final t = (dur * (i + 0.5) / tiles).round();
      final idx = i;
      thumbAsync(widget.asset!.originalPath, t, 120).then((rt) {
        final c = Completer<ui.Image>();
        ui.decodeImageFromPixels(rt.pixels, rt.width, rt.height,
            ui.PixelFormat.rgba8888, c.complete);
        c.future.then((img) {
          if (mounted && idx < _frames.length) {
            setState(() => _frames[idx] = img);
          }
        });
      }).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1F6FEB).withOpacity(0.30),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF1F6FEB).withOpacity(0.8)),
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                for (final f in _frames)
                  Expanded(
                    child: f == null
                        ? Container(color: const Color(0xFF131E2D))
                        : RawImage(image: f, fit: BoxFit.cover),
                  ),
              ],
            ),
          ),
          if (widget.asset != null)
            Positioned(
              left: 10,
              bottom: 4,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                color: Colors.black54,
                child: Text(
                  widget.asset!.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------- AUDIO WAVEFORM ----------
class _AudioClip extends StatefulWidget {
  final MediaAsset? asset;
  final int durationUs;

  const _AudioClip({required this.asset, required this.durationUs});

  @override
  State<_AudioClip> createState() => _AudioClipState();
}

class _AudioClipState extends State<_AudioClip> {
  List<double>? _peaks;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final path = widget.asset?.originalPath;
    if (path == null) return;
    try {
      final peaks = await WaveformCache.load(path, widget.durationUs / 1000000.0);
      if (mounted) setState(() => _peaks = peaks);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1F8F4E).withOpacity(0.25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF1F8F4E).withOpacity(0.8)),
      ),
      child: _peaks == null
          ? const Center(
              child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2)))
          : LayoutBuilder(
              builder: (context, c) => CustomPaint(
                size: Size(c.maxWidth, c.maxHeight),
                painter: _WaveformPainter(_peaks!, c.maxWidth,
                    widget.durationUs / 1000000.0),
              ),
            ),
    );
  }
}

class WaveformCache {
  static final Map<String, List<double>> _cache = {};

  static Future<List<double>> load(String path, double seconds) async {
    final hit = _cache[path];
    if (hit != null) return hit;
    final buckets = (seconds * _waveRes).round().clamp(200, 300000);
    final peaks = await waveAsync(path, buckets);
    _cache[path] = peaks;
    return peaks;
  }
}

class _WaveformPainter extends CustomPainter {
  final List<double> peaks;
  final double widthPx;
  final double seconds;
  _WaveformPainter(this.peaks, this.widthPx, this.seconds);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF5BD48C);
    final mid = size.height / 2;
    final n = peaks.length;
    if (n == 0 || seconds <= 0) return;
    for (double x = 0; x < size.width; x += 1) {
      final t = (x / size.width) * seconds;
      int idx = (t * _waveRes).floor();
      if (idx < 0) idx = 0;
      if (idx >= n) idx = n - 1;
      final h = (peaks[idx] * mid * 0.92).clamp(1.0, mid);
      canvas.drawRect(Rect.fromLTWH(x, mid - h, 1, h * 2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _RulerPainter extends CustomPainter {
  final double pps;
  _RulerPainter(this.pps);

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xFF2A3648)
      ..strokeWidth = 1;
    final step =
        pps >= 80 ? 1 : pps >= 40 ? 2 : pps >= 16 ? 5 : pps >= 6 ? 10 : 30;

    for (int t = 0;; t += step) {
      final x = t * pps;
      if (x > size.width) break;
      canvas.drawLine(Offset(x, 14), Offset(x, 24), line);
      final tp = TextPainter(
        text: TextSpan(
          text:
              '${(t ~/ 60).toString().padLeft(2, '0')}:${(t % 60).toString().padLeft(2, '0')}',
          style: const TextStyle(color: Color(0xFF7A8AA0), fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 3, 2));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ---------- TEXT CLIP ----------
class _TextClip extends StatelessWidget {
  final TimelineClip clip;
  const _TextClip({required this.clip});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF6C4BD3).withOpacity(0.35),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF6C4BD3).withOpacity(0.9)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 6),
          const Icon(Icons.text_fields, size: 12, color: Colors.white70),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              (clip.effects['text'] as String? ?? 'Text'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
