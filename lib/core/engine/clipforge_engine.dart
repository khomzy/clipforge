import 'dart:io';
import 'dart:ui' as ui;

import '../models/project.dart';
import '../projects/project_repository.dart';
import 'media_metadata.dart';
import 'native/native_bridge.dart';
import 'playback_session.dart';
import 'preview_session.dart';

abstract class ClipForgeEngine {
  Future<String> getVersion();
  Future<MediaMetadata> getMediaMetadata(String path);
  Future<ui.Image> getThumbnail(String path, {int timeUs, int targetWidth});
  Future<PreviewSession> openPreview(String path, {int targetWidth});
  Future<PlaybackSession> openPlayback(String path);
  Future<ClipForgeProject> createProject({required String name});
  Future<MediaAsset> importMedia(ClipForgeProject project, String path);
  Future<List<ClipForgeProject>> listProjects();
  Future<void> ensureTimeline(ClipForgeProject project);
}

class ClipForgeEngineImpl implements ClipForgeEngine {
  final NativeBridge _nativeBridge;
  final ProjectRepository _repository;

  ClipForgeEngineImpl(this._nativeBridge, this._repository);

  @override
  Future<String> getVersion() async => _nativeBridge.getEngineVersion();

  @override
  Future<MediaMetadata> getMediaMetadata(String path) async =>
      _nativeBridge.probeMedia(path);

  @override
  Future<ui.Image> getThumbnail(String path,
          {int timeUs = 1000000, int targetWidth = 320}) =>
      _nativeBridge.generateThumbnail(path,
          timeUs: timeUs, targetWidth: targetWidth);

  @override
  Future<PreviewSession> openPreview(String path,
          {int targetWidth = 960}) async =>
      PreviewSession.open(_nativeBridge, path, targetWidth: targetWidth);

  @override
  Future<PlaybackSession> openPlayback(String path) async =>
      PlaybackSession.open(_nativeBridge, path);

  @override
  Future<ClipForgeProject> createProject({required String name}) =>
      _repository.createProject(name: name);

  @override
  Future<MediaAsset> importMedia(ClipForgeProject project, String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw ClipForgeEngineException(-4, 'File not found: $path');
    }

    final metadata = _nativeBridge.probeMedia(path);

    final asset = MediaAsset(
      id: 'asset_${DateTime.now().microsecondsSinceEpoch}',
      originalPath: path,
      metadata: metadata,
      importedAt: DateTime.now(),
    );

    project.assets.add(asset);
    await _repository.save(project);
    return asset;
  }

  @override
  Future<List<ClipForgeProject>> listProjects() => _repository.listProjects();

  @override
  Future<void> ensureTimeline(ClipForgeProject project) async {
    if (project.assets.isEmpty) return;

    final referenced = <String>{};
    for (final t in project.timeline.tracks) {
      for (final c in t.clips) {
        referenced.add(c.assetId);
      }
    }
    final newAssets =
        project.assets.where((a) => !referenced.contains(a.id)).toList();
    if (newAssets.isEmpty) return;

    TimelineTrack trackOf(String id, String type) {
      for (final t in project.timeline.tracks) {
        if (t.id == id) return t;
      }
      final t = TimelineTrack(id: id, type: type, name: id);
      project.timeline.tracks.add(t);
      return t;
    }

    final v = trackOf('V1', 'video');
    final a = trackOf('A1', 'audio');

    int endOf(TimelineTrack t) =>
        t.clips.isEmpty ? 0 : t.clips.map((c) => c.endUs).reduce((x, y) => x > y ? x : y);
    int vCursor = endOf(v);
    int aCursor = endOf(a);

    for (final asset in newAssets) {
      final dur = asset.metadata.duration.inMicroseconds;
      if (asset.metadata.hasVideo) {
        v.clips.add(TimelineClip(
          id: 'clip_v_${asset.id}',
          assetId: asset.id,
          startUs: vCursor,
          durationUs: dur,
        ));
        vCursor += dur;
      }
      if (asset.metadata.hasAudio) {
        a.clips.add(TimelineClip(
          id: 'clip_a_${asset.id}',
          assetId: asset.id,
          startUs: aCursor,
          durationUs: dur,
        ));
        aCursor += dur;
      }
    }

    await _repository.save(project);
  }
}
