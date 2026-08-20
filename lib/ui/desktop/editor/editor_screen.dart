import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/engine/clipforge_engine.dart';
import '../../../core/models/project.dart';
import '../../../core/projects/project_repository.dart';
import '../../../features/editor/command_history.dart';
import '../../../features/editor/editor_bus.dart';
import '../../../features/effects/node_graph_panel.dart';
import '../../../features/stickers/sticker_panel.dart';
import '../../../features/audio/audio_panel.dart';
import 'preview_panel.dart';
import 'timeline_panel.dart';
import '../../../features/export/export_dialog.dart';
import '../../../features/effects/node_model.dart';
import '../../../features/effects/professional_node_inspector.dart';

class _UndoIntent extends Intent {}

class _RedoIntent extends Intent {}

class _SplitIntent extends Intent {}

class _DeleteIntent extends Intent {}

class DesktopEditorScreen extends StatefulWidget {
  final ClipForgeEngine engine;
  final ClipForgeProject project;

  const DesktopEditorScreen({
    super.key,
    required this.engine,
    required this.project,
  });

  @override
  State<DesktopEditorScreen> createState() => _DesktopEditorScreenState();
}

class _DesktopEditorScreenState extends State<DesktopEditorScreen> {
  String _leftTab = 'media';
  bool _importing = false;
  final CommandHistory _history = CommandHistory();
  String? _selectedClipId;

  @override
  void initState() {
    super.initState();
    widget.engine.ensureTimeline(widget.project).then((_) {
      if (mounted) setState(() {});
    });
  }

  // ---------- timeline mutation + history ----------
  Map<String, dynamic> _snapshot() => widget.project.timeline.toJson();

  void _commit(String label, Map<String, dynamic> before) {
    final after = _snapshot();
    _history.execute(
        TimelineEditCommand(label, widget.project, before, after));
    ProjectRepository().save(widget.project);
    setState(() {});
  }

  void _mutate(String label, void Function() change) {
    final before = _snapshot();
    change();
    _commit(label, before);
  }

  void _undo() {
    _history.undo();
    ProjectRepository().save(widget.project);
    setState(() {});
  }

  void _redo() {
    _history.redo();
    ProjectRepository().save(widget.project);
    setState(() {});
  }

  void _splitSelected() {
    final pos = EditorBus.positionUs.value;
    for (final t in widget.project.timeline.tracks) {
      final i = t.clips.indexWhere((c) => c.id == _selectedClipId);
      if (i < 0) continue;
      final c = t.clips[i];
      if (pos <= c.startUs + 100000 || pos >= c.endUs - 100000) return;
      _mutate('Split', () {
        final first = TimelineClip(
            id: c.id,
            assetId: c.assetId,
            startUs: c.startUs,
            durationUs: pos - c.startUs,
            inUs: c.inUs);
        final second = TimelineClip(
            id: '${c.id}_s${DateTime.now().microsecondsSinceEpoch}',
            assetId: c.assetId,
            startUs: pos,
            durationUs: c.endUs - pos,
            inUs: c.inUs + (pos - c.startUs));
        t.clips.removeAt(i);
        t.clips.insertAll(i, [first, second]);
        _selectedClipId = second.id;
      });
      return;
    }
  }

  void _deleteSelected() {
    if (_selectedClipId == null) return;
    _mutate('Delete', () {
      for (final t in widget.project.timeline.tracks) {
        t.clips.removeWhere((c) => c.id == _selectedClipId);
      }
      _selectedClipId = null;
    });
  }

  Widget _buildLeftPanel() {
    switch (_leftTab) {
      case 'effects':
        return NodeGraphPanel(
          selectedClipId: _selectedClipId,
          onSelectionChanged: () => setState(() {}),
        );
      case 'audio':
        return AudioPanel(
          onAudioAdded: (clipId, type) {
            // Handle audio addition from library
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Adding $type audio: $clipId')),
            );
          },
        );
      case 'stickers':
        return StickerPanel(
          onStickerAdded: (stickerId, type, data) {
            // Handle sticker addition to timeline
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Added sticker: $stickerId ($type)')),
            );
          },
        );
      case 'transitions':
      case 'elements':
        return _ClipToolsPanel(
          mode: _leftTab,
          project: widget.project,
          selectedClipId: _selectedClipId,
          snapshot: _snapshot,
          commit: _commit,
          onChanged: () {
            EditorBus.filtersVersion.value++;
            setState(() {});
          },
        );
      case 'ai':
        return _AiPanel(
          project: widget.project,
          selectedClipId: _selectedClipId,
          onRemoveSilence: _removeSilence,
        );
      default:
        return _MediaPanel(
          engine: widget.engine,
          project: widget.project,
          onImport: _importMedia,
          importing: _importing,
        );
    }
  }

  void _addAudioAtPlayhead(String assetId) {
    final pos = EditorBus.positionUs.value;
    final asset = widget.project.assetById(assetId);
    if (asset == null) return;
    _mutate('Add Audio', () {
      TimelineTrack? t;
      for (final tr in widget.project.timeline.tracks) {
        if (tr.id == 'A1') t = tr;
      }
      if (t == null) {
        t = TimelineTrack(id: 'A1', type: 'audio', name: 'A1');
        widget.project.timeline.tracks.add(t);
      }
      t.clips.add(TimelineClip(
        id: 'clip_a_${asset.id}_${DateTime.now().microsecondsSinceEpoch}',
        assetId: assetId,
        startUs: pos,
        durationUs: asset.metadata.duration.inMicroseconds,
      ));
    });
    EditorBus.publishMedia();
  }

  void _addText() {
    final pos = EditorBus.positionUs.value;
    _mutate('Add Text', () {
      TimelineTrack? t;
      for (final tr in widget.project.timeline.tracks) {
        if (tr.id == 'T1') t = tr;
      }
      if (t == null) {
        t = TimelineTrack(id: 'T1', type: 'text', name: 'T1');
        widget.project.timeline.tracks.add(t);
      }
      final clip = TimelineClip(
        id: 'text_${DateTime.now().microsecondsSinceEpoch}',
        assetId: '',
        startUs: pos,
        durationUs: 5000000,
      );
      clip.effects['text'] = 'ClipForge';
      clip.effects['size'] = 48;
      t.clips.add(clip);
      _selectedClipId = clip.id;
    });
  }

  TimelineClip? _selectedAudioClip() {
    for (final t in widget.project.timeline.tracks) {
      if (t.type != 'audio') continue;
      for (final c in t.clips) {
        if (c.id == _selectedClipId) return c;
      }
    }
    return null;
  }

  Future<void> _removeSilence() async {
    final clip = _selectedAudioClip();
    if (clip == null) return;
    final asset = widget.project.assetById(clip.assetId);
    if (asset == null) return;
    final peaks =
        await WaveformCache.load(asset.originalPath, clip.durationUs / 1e6);
    const thresh = 0.06;
    const minSil = 0.8;
    final keep = <List<int>>[];
    int segStart = 0;
    bool inSilence = false;
    int silStart = 0;
    for (int i = 0; i <= peaks.length; i++) {
      final silent = i < peaks.length && peaks[i] < thresh;
      if (silent && !inSilence) {
        inSilence = true;
        silStart = i;
      }
      if (!silent && inSilence) {
        inSilence = false;
        if ((i - silStart) / 100 >= minSil) {
          keep.add([segStart, silStart]);
          segStart = i;
        }
      }
    }
    keep.add([segStart, peaks.length]);
    if (keep.length <= 1) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No long silence detected.'),
            duration: Duration(seconds: 1)));
      }
      return;
    }
    _mutate('Remove Silence', () {
      TimelineTrack? track;
      for (final t in widget.project.timeline.tracks) {
        if (t.clips.contains(clip)) track = t;
      }
      if (track == null) return;
      final start = clip.startUs;
      track.clips.remove(clip);
      int cursor = start;
      for (final r in keep) {
        final sUs = (r[0] / 100 * 1e6).round();
        final eUs = (r[1] / 100 * 1e6).round();
        if (eUs - sUs < 200000) continue;
        track.clips.add(TimelineClip(
          id: 'clip_rs_${DateTime.now().microsecondsSinceEpoch}_${r[0]}',
          assetId: clip.assetId,
          startUs: cursor,
          durationUs: eUs - sUs,
          inUs: clip.inUs + sUs,
        ));
        cursor += eUs - sUs;
      }
    });
  }

  void _addTrackMenu() {
    showMenu<String>(
      context: context,
      position: const RelativeRect.fromLTRB(80, 120, 0, 0),
      items: const [
        PopupMenuItem(value: 'video', child: Text('Add Video Track')),
        PopupMenuItem(value: 'audio', child: Text('Add Audio Track')),
      ],
    ).then((type) {
      if (type == null) return;
      _mutate('Add Track', () {
        final same = widget.project.timeline.tracks
            .where((t) => t.type == type)
            .toList();
        int maxN = 0;
        for (final t in same) {
          final n = int.tryParse(t.id.substring(1)) ?? 1;
          if (n > maxN) maxN = n;
        }
        final id = '${type == 'video' ? 'V' : 'A'}${maxN + 1}';
        widget.project.timeline.tracks
            .add(TimelineTrack(id: id, type: type, name: id));
      });
    });
  }

  void _openExport() {
    showDialog(
      context: context,
      builder: (_) => ExportDialog(project: widget.project),
    );
  }

  // ---------- import ----------
  Future<void> _importMedia() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final result = await Process.run('zenity', [
        '--file-selection',
        '--multiple',
        '--separator=|',
        '--title=Import media (video / audio)',
      ]);
      if (result.exitCode != 0) return;
      final out = (result.stdout as String).trim();
      if (out.isEmpty) return;

      for (final path in out.split('|').where((p) => p.isNotEmpty)) {
        try {
          await widget.engine.importMedia(widget.project, path);
        } catch (_) {}
      }
      await widget.engine.ensureTimeline(widget.project);
      EditorBus.publishMedia();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('File dialog unavailable (zenity missing).')));
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            _UndoIntent(),
        const SingleActivator(LogicalKeyboardKey.keyZ,
            control: true, shift: true): _RedoIntent(),
        const SingleActivator(LogicalKeyboardKey.keyB): _SplitIntent(),
        const SingleActivator(LogicalKeyboardKey.delete): _DeleteIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _UndoIntent: CallbackAction(onInvoke: (_) => _undo()),
          _RedoIntent: CallbackAction(onInvoke: (_) => _redo()),
          _SplitIntent: CallbackAction(onInvoke: (_) => _splitSelected()),
          _DeleteIntent: CallbackAction(onInvoke: (_) => _deleteSelected()),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: const Color(0xFF0A0F16),
            body: Column(
              children: [
                _TopBar(
                  project: widget.project,
                  canUndo: _history.canUndo,
                  canRedo: _history.canRedo,
                  onUndo: _undo,
                  onRedo: _redo,
                  onExport: _openExport,
                ),
                Expanded(
                  child: Row(
                    children: [
                      _LeftToolRail(
                        tab: _leftTab,
                        onTab: (t) => setState(() => _leftTab = t),
                        onText: _addText,
                      ),
                      _buildLeftPanel(),
                      Expanded(
                          child: PreviewPanel(
                              engine: widget.engine,
                              project: widget.project)),
                      _InspectorPanel(
                  project: widget.project,
                  selectedClipId: _selectedClipId,
                  snapshot: _snapshot,
                  commit: _commit,
                  onChanged: () {
                    EditorBus.filtersVersion.value++;
                    setState(() {});
                  },
                ),
                    ],
                  ),
                ),
                TimelinePanel(
                  project: widget.project,
                  selectedClipId: _selectedClipId,
                  onSelect: (id) => setState(() => _selectedClipId = id),
                  onSplit: _splitSelected,
                  onDelete: _deleteSelected,
                  snapshot: _snapshot,
                  commit: _commit,
                  onChanged: () => setState(() {}),
                  onAddText: _addText,
                  onAddTrack: _addTrackMenu,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final ClipForgeProject project;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onExport;

  const _TopBar({
    required this.project,
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
    required this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Color(0xFF070C13),
        border: Border(bottom: BorderSide(color: Color(0xFF17202D))),
      ),
      child: Row(
        children: [
          const Icon(Icons.movie_filter_outlined, color: Color(0xFF147BFF)),
          const SizedBox(width: 8),
          const Text('ClipForge',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(width: 24),
          Text(project.name,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(width: 16),
          const Text('Autosaved',
              style: TextStyle(color: Colors.white38, fontSize: 12)),
          const Spacer(),
          IconButton(
              tooltip: 'Undo (Ctrl+Z)',
              onPressed: canUndo ? onUndo : null,
              icon: const Icon(Icons.undo)),
          IconButton(
              tooltip: 'Redo (Ctrl+Shift+Z)',
              onPressed: canRedo ? onRedo : null,
              icon: const Icon(Icons.redo)),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: onExport,
            icon: const Icon(Icons.upload_rounded),
            label: const Text('Export'),
          ),
        ],
      ),
    );
  }
}

class _LeftToolRail extends StatelessWidget {
  final String tab;
  final ValueChanged<String> onTab;
  final VoidCallback onText;

  const _LeftToolRail({
    required this.tab,
    required this.onTab,
    required this.onText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      color: const Color(0xFF070C13),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _RailItem(icon: Icons.video_library_outlined, label: 'Video Lab',
                    selected: tab == 'media', onTap: () => onTab('media')),
                _RailItem(icon: Icons.text_fields, label: 'Text', onTap: onText),
                _RailItem(icon: Icons.music_note_outlined, label: 'Audio',
                    selected: tab == 'audio', onTap: () => onTab('audio')),
                _RailItem(icon: Icons.account_tree_outlined, label: 'Comp',
                    selected: tab == 'effects', onTap: () => onTab('effects')),
                _RailItem(icon: Icons.compare_outlined, label: 'Transitions',
                    selected: tab == 'transitions',
                    onTap: () => onTab('transitions')),
                _RailItem(icon: Icons.emoji_emotions_outlined, label: 'Stickers',
                    selected: tab == 'elements', onTap: () => onTab('elements')),
                _RailItem(icon: Icons.category_outlined, label: 'Elements',
                    selected: tab == 'elements', onTap: () => onTab('elements')),
                _RailItem(icon: Icons.smart_toy_outlined, label: 'AI Tools',
                    selected: tab == 'ai', onTap: () => onTab('ai')),
              ],
            ),
          ),
          const _RailItem(icon: Icons.folder_outlined, label: 'Projects'),
          const _RailItem(icon: Icons.dashboard_outlined, label: 'Templates'),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _RailItem(
      {required this.icon,
      required this.label,
      this.selected = false,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF102442) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20,
                  color: selected ? const Color(0xFF2584FF) : Colors.white54),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 10,
                      color: selected ? Colors.white : Colors.white54)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MediaPanel extends StatelessWidget {
  final ClipForgeEngine engine;
  final ClipForgeProject project;
  final VoidCallback onImport;
  final bool importing;

  const _MediaPanel({
    required this.engine,
    required this.project,
    required this.onImport,
    required this.importing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      color: const Color(0xFF0B1119),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 8),
            child: Row(
              children: [
                const Text('Video Lab',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                importing
                    ? const Padding(
                        padding: EdgeInsets.all(6),
                        child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : IconButton(
                        tooltip: 'Import video / audio',
                        onPressed: onImport,
                        icon: const Icon(Icons.add_circle_outline,
                            color: Color(0xFF2584FF)),
                      ),
              ],
            ),
          ),
          Expanded(
            child: project.assets.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No media yet.\nHit + to import video or audio.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white38),
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.85,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: project.assets.length,
                    itemBuilder: (context, i) =>
                        _AssetTile(engine: engine, asset: project.assets[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class _AssetTile extends StatefulWidget {
  final ClipForgeEngine engine;
  final MediaAsset asset;

  const _AssetTile({required this.engine, required this.asset});

  @override
  State<_AssetTile> createState() => _AssetTileState();
}

class _AssetTileState extends State<_AssetTile> {
  ui.Image? _image;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.asset.metadata.hasVideo) _load();
  }

  Future<void> _load() async {
    try {
      final dur = widget.asset.metadata.duration.inMicroseconds;
      final image = await widget.engine.getThumbnail(
        widget.asset.originalPath,
        timeUs: (dur * 0.1).round(),
        targetWidth: 280,
      );
      if (mounted) setState(() => _image = image);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAudio = !widget.asset.metadata.hasVideo;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (isAudio)
            Container(
              color: const Color(0xFF12203A),
              child: const Center(
                child: Icon(Icons.music_note_rounded,
                    size: 40, color: Color(0xFF478FFF)),
              ),
            )
          else if (_image != null)
            RawImage(image: _image, fit: BoxFit.cover)
          else
            Container(
              color: const Color(0xFF131E2D),
              child: Center(
                child: _failed
                    ? const Icon(Icons.broken_image_outlined,
                        color: Colors.white24)
                    : const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(6),
              color: Colors.black54,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.asset.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600)),
                  Text(widget.asset.metadata.formattedDuration,
                      style: const TextStyle(
                          fontSize: 10, color: Colors.white70)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InspectorPanel extends StatefulWidget {
  final ClipForgeProject project;
  final String? selectedClipId;
  final Map<String, dynamic> Function() snapshot;
  final void Function(String, Map<String, dynamic>) commit;
  final VoidCallback onChanged;

  const _InspectorPanel({
    required this.project,
    required this.selectedClipId,
    required this.snapshot,
    required this.commit,
    required this.onChanged,
  });

  @override
  State<_InspectorPanel> createState() => _InspectorPanelState();
}

class _InspectorPanelState extends State<_InspectorPanel> {
  Map<String, dynamic>? _before;
  String? _tcFor;
  TextEditingController? _tc;

  TimelineClip? get _clip {
    for (final t in widget.project.timeline.tracks) {
      for (final c in t.clips) {
        if (c.id == widget.selectedClipId) return c;
      }
    }
    return null;
  }

  void _start() {
    _before ??= widget.snapshot();
  }

  void _end(String label) {
    if (_before != null) {
      widget.commit(label, _before!);
      _before = null;
    }
  }

  void _set(String key, double v) {
    final c = _clip;
    if (c == null) return;
    c.effects[key] = v;
    widget.onChanged();
  }

  Widget _row(String label, String key, double min, double max, double def) {
    final c = _clip;
    final v = ((c?.effects[key] as num?)?.toDouble() ?? def).clamp(min, max);
    return Row(
      children: [
        SizedBox(
            width: 70,
            child: Text(label,
                style: const TextStyle(fontSize: 11, color: Colors.white60))),
        Expanded(
          child: Slider(
            value: v,
            min: min,
            max: max,
            onChangeStart: (_) => _start(),
            onChanged: (val) => _set(key, val),
            onChangeEnd: (_) => _end(label),
          ),
        ),
      ],
    );
  }

  void _nodeSet(EffectNode n, String k, double v) {
    n.params[k] = v;
    EditorBus.publishFilters(buildFilterDesc(GraphStore.current));
  }

  Widget _assetPicker(String label, EffectNode node, String key) {
    final current = (node.params[key] as String? ?? '');
    final name = current.isEmpty
        ? 'none'
        : (widget.project.assetById(current)?.displayName ?? 'none');
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontSize: 11)),
      subtitle: Text(name, style: const TextStyle(fontSize: 11)),
      trailing: const Icon(Icons.arrow_drop_down, color: Colors.white54),
      onTap: () {
        showMenu<String>(
          context: context,
          position: const RelativeRect.fromLTRB(300, 300, 0, 0),
          items: [
            const PopupMenuItem(value: '', child: Text('none')),
            for (final a in widget.project.assets)
              PopupMenuItem(value: a.id, child: Text(a.displayName)),
          ],
        ).then((v) {
          if (v == null) return;
          node.params[key] = v;
          EditorBus.publishFilters(buildFilterDesc(GraphStore.current));
          setState(() {});
        });
      },
    );
  }

  Widget _nrow(EffectNode n, String label, String key, double min, double max,
      double def) {
    final v = ((n.params[key] as num?)?.toDouble() ?? def).clamp(min, max);
    return Row(
      children: [
        SizedBox(
            width: 70,
            child: Text(label,
                style: const TextStyle(fontSize: 11, color: Colors.white60))),
        Expanded(
          child: Slider(
            value: v,
            min: min,
            max: max,
            onChanged: (val) => _nodeSet(n, key, val),
          ),
        ),
      ],
    );
  }

  Widget _nodeEditor(EffectNode node) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text('Node — ${node.title}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        if (node.kind == NodeKind.text) ...[
          TextField(
            key: ValueKey(node.id),
            decoration: const InputDecoration(labelText: 'Text', isDense: true),
            onChanged: (v) {
              node.params['text'] = v;
              EditorBus.publishFilters(buildFilterDesc(GraphStore.current));
            },
          ),
          _nrow(node, 'Size', 'size', 12, 200, 48),
          _nrow(node, 'Color', 'color', 0, 5, 0),
          _nrow(node, 'Position', 'pos', 0, 4, 0),
          _nrow(node, 'Alpha', 'alpha', 0.05, 1, 1),
          _nrow(node, 'Outline', 'outline', 0, 1, 0),
        ],
        if (node.kind == NodeKind.transform) ...[
          _nrow(node, 'Zoom', 'zoom', 0.2, 3, 1),
          _nrow(node, 'Rotate', 'rotate', -180, 180, 0),
        ],
        if (node.kind == NodeKind.resize) ...[
          _nrow(node, 'Width', 'w', 64, 3840, 640),
          _nrow(node, 'Height', 'h', 64, 2160, 360),
        ],
        if (node.kind == NodeKind.crop || node.kind == NodeKind.roto) ...[
          _nrow(node, 'Mask W', 'w', 16, 1920, 320),
          _nrow(node, 'Mask H', 'h', 16, 1080, 240),
          _nrow(node, 'X', 'x', 0, 3840, 0),
          _nrow(node, 'Y', 'y', 0, 2160, 0),
        ],
        if (node.kind == NodeKind.color) ...[
          _nrow(node, 'Bright', 'brightness', -1, 1, 0),
          _nrow(node, 'Contrast', 'contrast', 0, 2, 1),
          _nrow(node, 'Saturation', 'saturation', 0, 3, 1),
        ],
        if (node.kind == NodeKind.contrast)
          _nrow(node, 'Contrast', 'contrast', 0, 2, 1),
        if (node.kind == NodeKind.blur) _nrow(node, 'Sigma', 'sigma', 0, 20, 4),
        if (node.kind == NodeKind.mirror) _nrow(node, 'Vertical', 'v', 0, 1, 0),
        if (node.kind == NodeKind.rain || node.kind == NodeKind.snow) ...[
          _nrow(node, 'Density', 'density', 2, 24, 10),
          _nrow(node, 'Speed', 'speed', 30, 900,
              node.kind == NodeKind.rain ? 500 : 90),
        ],
        if (node.kind == NodeKind.flare) ...[
          _nrow(node, 'Size', 'size', 40, 400, 140),
          _nrow(node, 'X %', 'x', 0, 100, 70),
          _nrow(node, 'Y %', 'y', 0, 100, 25),
        ],
        if (node.kind == NodeKind.merge) ...[
          _nrow(node, 'Mode (0 Alpha,1 PiP,2 Screen,3 Diff)', 'mode', 0, 3, 0),
          _assetPicker('Right input (overlay)', node, 'overlayAsset'),
          _assetPicker('Top input', node, 'topAsset'),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final nodeId = GraphStore.selectedId;
    final node = nodeId == null ? null : GraphStore.current.nodeById(nodeId);
    if (node != null) {
      return Container(
        width: 240,
        color: const Color(0xFF0B1119),
        child: _nodeEditor(node),
      );
    }
    final clip = _clip;
    return Container(
      width: 240,
      color: const Color(0xFF0B1119),
      child: clip == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Select a clip to edit its effects.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white30, fontSize: 12),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Text('Inspector — ${clip.id.startsWith('text_') ? 'Text' : 'Clip'}',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                if (clip.id.startsWith('text_') ||
                    clip.effects.containsKey('text')) ...[
                  Builder(builder: (_) {
                    if (_tcFor != clip.id) {
                      _tcFor = clip.id;
                      _tc = TextEditingController(
                          text: clip.effects['text'] as String? ?? 'ClipForge');
                    }
                    return TextField(
                      controller: _tc,
                      style: const TextStyle(fontSize: 13),
                      decoration: const InputDecoration(
                          labelText: 'Text', isDense: true),
                      onChanged: (v) {
                        _start();
                        clip.effects['text'] = v;
                        widget.onChanged();
                      },
                      onEditingComplete: () => _end('Text'),
                    );
                  }),
                  _row('Size', 'size', 12, 200, 48),
                  const Divider(height: 24),
                ],
                const Text('Transform',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                _row('Zoom', 'zoom', 0.2, 3, 1),
                _row('Rotate', 'rotate', -180, 180, 0),
                const SizedBox(height: 10),
                const Text('Cropping',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                _row('Crop W', 'cropW', 0, 1920, 0),
                _row('Crop H', 'cropH', 0, 1080, 0),
                _row('Crop X', 'cropX', 0, 3840, 0),
                _row('Crop Y', 'cropY', 0, 2160, 0),
                const SizedBox(height: 10),
                const Text('Color',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                _row('Bright', 'brightness', -1, 1, 0),
                _row('Contrast', 'contrast', 0, 2, 1),
                _row('Saturation', 'saturation', 0, 3, 1),
                const SizedBox(height: 10),
                const Text('Blur',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                _row('Sigma', 'blur', 0, 20, 0),
              ],
            ),
    );
  }
}

// ================= AUDIO PANEL =================
class _AudioPanel extends StatelessWidget {
  final ClipForgeProject project;
  final void Function(String) onAdd;

  const _AudioPanel({required this.project, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final audio =
        project.assets.where((a) => a.metadata.hasAudio).toList();
    return Container(
      width: 260,
      color: const Color(0xFF0B1119),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text('Audio',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Text('Tap + to place at the playhead.',
                style: TextStyle(fontSize: 11, color: Colors.white38)),
          ),
          Expanded(
            child: audio.isEmpty
                ? const Center(
                    child: Text('No audio imported.',
                        style: TextStyle(color: Colors.white38)))
                : ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      for (final a in audio)
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.music_note_rounded,
                              color: Color(0xFF478FFF)),
                          title: Text(a.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12)),
                          subtitle: Text(a.metadata.formattedDuration,
                              style: const TextStyle(fontSize: 10)),
                          trailing: IconButton(
                            tooltip: 'Add at playhead',
                            icon: const Icon(Icons.add_circle_outline,
                                color: Color(0xFF2584FF)),
                            onPressed: () => onAdd(a.id),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// ================= TRANSITIONS / ELEMENTS PANEL =================
class _ClipToolsPanel extends StatefulWidget {
  final String mode; // 'transitions' | 'elements'
  final ClipForgeProject project;
  final String? selectedClipId;
  final Map<String, dynamic> Function() snapshot;
  final void Function(String, Map<String, dynamic>) commit;
  final VoidCallback onChanged;

  const _ClipToolsPanel({
    required this.mode,
    required this.project,
    required this.selectedClipId,
    required this.snapshot,
    required this.commit,
    required this.onChanged,
  });

  @override
  State<_ClipToolsPanel> createState() => _ClipToolsPanelState();
}

class _ClipToolsPanelState extends State<_ClipToolsPanel> {
  Map<String, dynamic>? _before;

  TimelineClip? get _clip {
    for (final t in widget.project.timeline.tracks) {
      for (final c in t.clips) {
        if (c.id == widget.selectedClipId) return c;
      }
    }
    return null;
  }

  void _start() {
    _before ??= widget.snapshot();
  }

  void _end(String label) {
    if (_before != null) {
      widget.commit(label, _before!);
      _before = null;
    }
  }

  Widget _fadeRow(String label, String key) {
    final c = _clip;
    final v = ((c?.effects[key] as num?)?.toDouble() ?? 0).clamp(0.0, 3.0);
    return Row(
      children: [
        SizedBox(
            width: 70,
            child: Text(label,
                style: const TextStyle(fontSize: 11, color: Colors.white60))),
        Expanded(
          child: Slider(
            value: v,
            min: 0,
            max: 3,
            onChangeStart: (_) => _start(),
            onChanged: (val) {
              final cc = _clip;
              if (cc == null) return;
              cc.effects[key] = val;
              widget.onChanged();
            },
            onChangeEnd: (_) => _end(label),
          ),
        ),
      ],
    );
  }

  Widget _toggle(String label, String key) {
    final c = _clip;
    final on = ((c?.effects[key] as num?) ?? 0) > 0;
    return SwitchListTile(
      dense: true,
      value: on,
      title: Text(label, style: const TextStyle(fontSize: 12)),
      onChanged: (v) {
        final cc = _clip;
        if (cc == null) return;
        _start();
        cc.effects[key] = v ? 1 : 0;
        widget.onChanged();
        _end(label);
      },
    );
  }

  void _nodeSet(EffectNode n, String k, double v) {
    n.params[k] = v;
    EditorBus.publishFilters(buildFilterDesc(GraphStore.current));
  }

  Widget _assetPicker(String label, EffectNode node, String key) {
    final current = (node.params[key] as String? ?? '');
    final name = current.isEmpty
        ? 'none'
        : (widget.project.assetById(current)?.displayName ?? 'none');
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontSize: 11)),
      subtitle: Text(name, style: const TextStyle(fontSize: 11)),
      trailing: const Icon(Icons.arrow_drop_down, color: Colors.white54),
      onTap: () {
        showMenu<String>(
          context: context,
          position: const RelativeRect.fromLTRB(300, 300, 0, 0),
          items: [
            const PopupMenuItem(value: '', child: Text('none')),
            for (final a in widget.project.assets)
              PopupMenuItem(value: a.id, child: Text(a.displayName)),
          ],
        ).then((v) {
          if (v == null) return;
          node.params[key] = v;
          EditorBus.publishFilters(buildFilterDesc(GraphStore.current));
          setState(() {});
        });
      },
    );
  }

  Widget _nrow(EffectNode n, String label, String key, double min, double max,
      double def) {
    final v = ((n.params[key] as num?)?.toDouble() ?? def).clamp(min, max);
    return Row(
      children: [
        SizedBox(
            width: 70,
            child: Text(label,
                style: const TextStyle(fontSize: 11, color: Colors.white60))),
        Expanded(
          child: Slider(
            value: v,
            min: min,
            max: max,
            onChanged: (val) => _nodeSet(n, key, val),
          ),
        ),
      ],
    );
  }

  Widget _nodeEditor(EffectNode node) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text('Node — ${node.title}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        if (node.kind == NodeKind.text) ...[
          TextField(
            key: ValueKey(node.id),
            decoration: const InputDecoration(labelText: 'Text', isDense: true),
            onChanged: (v) {
              node.params['text'] = v;
              EditorBus.publishFilters(buildFilterDesc(GraphStore.current));
            },
          ),
          _nrow(node, 'Size', 'size', 12, 200, 48),
        ],
        if (node.kind == NodeKind.transform) ...[
          _nrow(node, 'Zoom', 'zoom', 0.2, 3, 1),
          _nrow(node, 'Rotate', 'rotate', -180, 180, 0),
        ],
        if (node.kind == NodeKind.resize) ...[
          _nrow(node, 'Width', 'w', 64, 3840, 640),
          _nrow(node, 'Height', 'h', 64, 2160, 360),
        ],
        if (node.kind == NodeKind.crop || node.kind == NodeKind.roto) ...[
          _nrow(node, 'Mask W', 'w', 16, 1920, 320),
          _nrow(node, 'Mask H', 'h', 16, 1080, 240),
          _nrow(node, 'X', 'x', 0, 1920, 0),
          _nrow(node, 'Y', 'y', 0, 1080, 0),
        ],
        if (node.kind == NodeKind.color) ...[
          _nrow(node, 'Bright', 'brightness', -1, 1, 0),
          _nrow(node, 'Contrast', 'contrast', 0, 2, 1),
          _nrow(node, 'Saturation', 'saturation', 0, 3, 1),
        ],
        if (node.kind == NodeKind.contrast)
          _nrow(node, 'Contrast', 'contrast', 0, 2, 1),
        if (node.kind == NodeKind.blur) _nrow(node, 'Sigma', 'sigma', 0, 20, 4),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final nodeId = GraphStore.selectedId;
    final node = nodeId == null ? null : GraphStore.current.nodeById(nodeId);
    if (node != null) {
      return Container(
        width: 240,
        color: const Color(0xFF0B1119),
        child: _nodeEditor(node),
      );
    }
    final clip = _clip;
    return Container(
      width: 260,
      color: const Color(0xFF0B1119),
      child: clip == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Select a clip first.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white30, fontSize: 12)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Text(widget.mode == 'transitions' ? 'Transitions' : 'Elements',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                if (widget.mode == 'transitions') ...[
                  const Text('Fade In / Fade Out (seconds)',
                      style: TextStyle(fontSize: 11, color: Colors.white54)),
                  _fadeRow('Fade In', 'fadeIn'),
                  _fadeRow('Fade Out', 'fadeOut'),
                ] else ...[
                  _toggle('Vignette', 'vignette'),
                  _toggle('Border', 'border'),
                  _toggle('Watermark', 'watermark'),
                ],
              ],
            ),
    );
  }
}

// ================= AI PANEL =================
class _AiPanel extends StatelessWidget {
  final ClipForgeProject project;
  final String? selectedClipId;
  final VoidCallback onRemoveSilence;

  const _AiPanel({
    required this.project,
    required this.selectedClipId,
    required this.onRemoveSilence,
  });

  void _showEnhanceQuality(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF0B1119),
        title: const Text('✨ AI Quality Boost',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Transform your video quality with AI',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 16),
            _QualityOption(
              icon: Icons.hd_outlined,
              title: 'LQ → HQ Upscale',
              subtitle: '480p/720p to 1080p/4K using RealESRGAN',
              onTap: () => Navigator.pop(context),
            ),
            _QualityOption(
              icon: Icons.grain,
              title: 'AI Denoise',
              subtitle: 'Remove grain from low-light footage',
              onTap: () => Navigator.pop(context),
            ),
            _QualityOption(
              icon: Icons.palette_outlined,
              title: 'Color Enhancement',
              subtitle: 'Auto color correction and grading',
              onTap: () => Navigator.pop(context),
            ),
            _QualityOption(
              icon: Icons.video_stable,
              title: 'Stabilization',
              subtitle: 'Fix shaky handheld footage',
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );
  }

  void _showAudioEnhancement(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF0B1119),
        title: const Text('🎵 Audio Enhancement',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Professional audio processing',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 16),
            _AudioOption(
              icon: Icons.auto_awesome,
              title: 'One-Click Fix',
              subtitle: 'Normalize + Compress + Noise Reduction',
              onTap: () => Navigator.pop(context),
            ),
            _AudioOption(
              icon: Icons.mic,
              title: 'Voice Enhancement',
              subtitle: 'Optimized for dialogue and podcasts',
              onTap: () => Navigator.pop(context),
            ),
            _AudioOption(
              icon: Icons.music_note,
              title: 'Music Mastering',
              subtitle: 'Professional EQ and compression',
              onTap: () => Navigator.pop(context),
            ),
            _AudioOption(
              icon: Icons.volume_down,
              title: 'Audio Ducking',
              subtitle: 'Auto-lower background music',
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isAudioSel = false;
    bool isVideoSel = false;
    for (final t in project.timeline.tracks) {
      for (final c in t.clips) {
        if (c.id == selectedClipId) {
          if (t.type == 'audio') isAudioSel = true;
          if (t.type == 'video') isVideoSel = true;
        }
      }
    }
    return Container(
      width: 260,
      color: const Color(0xFF0B1119),
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text('AI Tools',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('Professional AI-powered enhancement tools',
              style: TextStyle(fontSize: 10, color: Colors.white38)),
          const SizedBox(height: 16),
          
          // Video Enhancement Section
          const Text('🎬 VIDEO ENHANCEMENT',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.white54)),
          const SizedBox(height: 8),
          ListTile(
            dense: true,
            leading: const Icon(Icons.auto_awesome, color: Color(0xFF478FFF)),
            title: const Text('Quality Boost (LQ→HQ)', 
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            subtitle: Text(isVideoSel ? 'Upscale, denoise, enhance' : 'Select a video clip first',
                style: const TextStyle(fontSize: 10)),
            trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Color(0xFF2584FF)),
            enabled: isVideoSel,
            onTap: () => _showEnhanceQuality(context),
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.grain_outlined, color: Colors.white54),
            title: const Text('AI Denoise', style: TextStyle(fontSize: 12)),
            subtitle: const Text('Remove grain & noise', style: TextStyle(fontSize: 10)),
            trailing: const Text('soon', style: TextStyle(fontSize: 9, color: Colors.white30)),
            enabled: isVideoSel,
            onTap: isVideoSel ? () => _showEnhanceQuality(context) : null,
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.color_lens_outlined, color: Colors.white54),
            title: const Text('Color Correction', style: TextStyle(fontSize: 12)),
            subtitle: const Text('Auto color & exposure', style: TextStyle(fontSize: 10)),
            trailing: const Text('soon', style: TextStyle(fontSize: 9, color: Colors.white30)),
            enabled: isVideoSel,
            onTap: isVideoSel ? () => _showEnhanceQuality(context) : null,
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.video_stable, color: Colors.white54),
            title: const Text('Stabilization', style: TextStyle(fontSize: 12)),
            subtitle: const Text('Fix shaky footage', style: TextStyle(fontSize: 10)),
            trailing: const Text('soon', style: TextStyle(fontSize: 9, color: Colors.white30)),
            enabled: isVideoSel,
            onTap: isVideoSel ? () => _showEnhanceQuality(context) : null,
          ),
          
          const SizedBox(height: 16),
          
          // Audio Enhancement Section
          const Text('🎵 AUDIO ENHANCEMENT',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.white54)),
          const SizedBox(height: 8),
          ListTile(
            dense: true,
            leading: const Icon(Icons.auto_fix_high, color: Color(0xFF478FFF)),
            title: const Text('One-Click Audio Fix', 
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            subtitle: Text(isAudioSel ? 'Normalize + compress + denoise' : 'Select an audio clip first',
                style: const TextStyle(fontSize: 10)),
            trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Color(0xFF2584FF)),
            enabled: isAudioSel,
            onTap: () => _showAudioEnhancement(context),
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.mic_outlined, color: Colors.white54),
            title: const Text('Voice Enhancement', style: TextStyle(fontSize: 12)),
            subtitle: const Text('Podcast/radio presets', style: TextStyle(fontSize: 10)),
            trailing: const Text('soon', style: TextStyle(fontSize: 9, color: Colors.white30)),
            enabled: isAudioSel,
            onTap: isAudioSel ? () => _showAudioEnhancement(context) : null,
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.mic_off_outlined, color: Color(0xFF478FFF)),
            title: const Text('Remove Silence', style: TextStyle(fontSize: 12)),
            subtitle: Text(isAudioSel ? 'Trim quiet parts' : 'Select an audio clip first',
                style: const TextStyle(fontSize: 10)),
            trailing: const Icon(Icons.play_arrow, color: Color(0xFF2584FF)),
            enabled: isAudioSel,
            onTap: onRemoveSilence,
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.subtitles_outlined, color: Colors.white54),
            title: const Text('Auto Captions', style: TextStyle(fontSize: 12)),
            subtitle: const Text('Speech-to-text', style: TextStyle(fontSize: 10)),
            trailing: const Text('soon', style: TextStyle(fontSize: 9, color: Colors.white30)),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Auto Captions — coming soon'),
                duration: Duration(seconds: 1))),
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.person_outline, color: Colors.white54),
            title: const Text('Remove Background', style: TextStyle(fontSize: 12)),
            subtitle: const Text('AI rotoscoping', style: TextStyle(fontSize: 10)),
            trailing: const Text('soon', style: TextStyle(fontSize: 9, color: Colors.white30)),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Background Removal — coming soon'),
                duration: Duration(seconds: 1))),
          ),
        ],
      ),
    );
  }
}

class _QualityOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QualityOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF102442),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, size: 18, color: const Color(0xFF2584FF)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
                  Text(subtitle,
                      style: const TextStyle(fontSize: 10, color: Colors.white54)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.white38),
          ],
        ),
      ),
    );
  }
}

class _AudioOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _AudioOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF102442),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, size: 18, color: const Color(0xFF2584FF)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
                  Text(subtitle,
                      style: const TextStyle(fontSize: 10, color: Colors.white54)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.white38),
          ],
        ),
      ),
    );
  }
}
