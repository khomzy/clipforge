import '../engine/media_metadata.dart';

class CanvasConfig {
  final int width;
  final int height;
  final double fps;

  const CanvasConfig({this.width = 1920, this.height = 1080, this.fps = 30});

  Map<String, dynamic> toJson() =>
      {'width': width, 'height': height, 'fps': fps};

  factory CanvasConfig.fromJson(Map<String, dynamic> json) => CanvasConfig(
        width: (json['width'] as int?) ?? 1920,
        height: (json['height'] as int?) ?? 1080,
        fps: (json['fps'] as num?)?.toDouble() ?? 30,
      );
}

class MediaAsset {
  final String id;
  final String originalPath;
  final MediaMetadata metadata;
  final DateTime importedAt;

  const MediaAsset({
    required this.id,
    required this.originalPath,
    required this.metadata,
    required this.importedAt,
  });

  String get displayName => originalPath.split('/').last;

  Map<String, dynamic> toJson() => {
        'id': id,
        'original_path': originalPath,
        'imported_at': importedAt.toIso8601String(),
        'metadata': metadata.toJson(),
      };

  factory MediaAsset.fromJson(Map<String, dynamic> json) => MediaAsset(
        id: json['id'] as String,
        originalPath: json['original_path'] as String,
        importedAt: DateTime.parse(json['imported_at'] as String),
        metadata:
            MediaMetadata.fromJson(json['metadata'] as Map<String, dynamic>),
      );
}

class TimelineClip {
  final String id;
  final String assetId;
  int startUs;
  int durationUs;
  int inUs;
  Map<String, dynamic> effects;

  TimelineClip({
    required this.id,
    required this.assetId,
    required this.startUs,
    required this.durationUs,
    this.inUs = 0,
    Map<String, dynamic>? effects,
  }) : effects = effects ?? {};

  int get endUs => startUs + durationUs;

  Map<String, dynamic> toJson() => {
        'id': id,
        'asset_id': assetId,
        'start_us': startUs,
        'duration_us': durationUs,
        'in_us': inUs,
        'effects': effects,
      };

  factory TimelineClip.fromJson(Map<String, dynamic> json) => TimelineClip(
        id: json['id'] as String,
        assetId: json['asset_id'] as String,
        startUs: (json['start_us'] as int?) ?? 0,
        durationUs: (json['duration_us'] as int?) ?? 0,
        inUs: (json['in_us'] as int?) ?? 0,
        effects: (json['effects'] as Map<String, dynamic>?) ?? {},
      );
}

class TimelineTrack {
  final String id;
  final String type; // 'video' | 'audio' | 'text'
  final String name;
  final List<TimelineClip> clips;

  TimelineTrack({
    required this.id,
    required this.type,
    required this.name,
    List<TimelineClip>? clips,
  }) : clips = clips ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'name': name,
        'clips': clips.map((c) => c.toJson()).toList(),
      };

  factory TimelineTrack.fromJson(Map<String, dynamic> json) => TimelineTrack(
        id: json['id'] as String,
        type: (json['type'] as String?) ?? 'video',
        name: (json['name'] as String?) ?? json['id'] as String,
        clips: ((json['clips'] as List<dynamic>?) ?? [])
            .map((c) => TimelineClip.fromJson(c as Map<String, dynamic>))
            .toList(),
      );
}

class Timeline {
  final List<TimelineTrack> tracks;

  Timeline({List<TimelineTrack>? tracks}) : tracks = tracks ?? [];

  int get durationUs {
    int end = 0;
    for (final t in tracks) {
      for (final c in t.clips) {
        if (c.endUs > end) end = c.endUs;
      }
    }
    return end;
  }

  Map<String, dynamic> toJson() =>
      {'tracks': tracks.map((t) => t.toJson()).toList()};

  factory Timeline.fromJson(Map<String, dynamic>? json) => Timeline(
        tracks: ((json?['tracks'] as List<dynamic>?) ?? [])
            .map((t) => TimelineTrack.fromJson(t as Map<String, dynamic>))
            .toList(),
      );
}

class ClipForgeProject {
  final int version;
  final String projectId;
  final String name;
  final CanvasConfig canvas;
  final List<MediaAsset> assets;
  Timeline timeline;
  final DateTime createdAt;
  DateTime updatedAt;
  final String projectPath;

  ClipForgeProject({
    required this.version,
    required this.projectId,
    required this.name,
    required this.canvas,
    required this.assets,
    required this.timeline,
    required this.createdAt,
    required this.updatedAt,
    required this.projectPath,
  });

  MediaAsset? assetById(String id) =>
      assets.where((a) => a.id == id).isEmpty
          ? null
          : assets.firstWhere((a) => a.id == id);

  Map<String, dynamic> toJson() => {
        'version': version,
        'projectId': projectId,
        'name': name,
        'canvas': canvas.toJson(),
        'assets': assets.map((a) => a.toJson()).toList(),
        'timeline': timeline.toJson(),
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory ClipForgeProject.fromJson(
    Map<String, dynamic> json, {
    required String projectPath,
  }) =>
      ClipForgeProject(
        version: (json['version'] as int?) ?? 1,
        projectId: json['projectId'] as String,
        name: json['name'] as String,
        canvas: CanvasConfig.fromJson(json['canvas'] as Map<String, dynamic>),
        assets: (json['assets'] as List<dynamic>? ?? [])
            .map((a) => MediaAsset.fromJson(a as Map<String, dynamic>))
            .toList(),
        timeline: Timeline.fromJson(json['timeline'] as Map<String, dynamic>?),
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
        projectPath: projectPath,
      );
}
