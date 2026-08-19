class MediaMetadata {
  final Duration duration;
  final int fileSize;
  final int width;
  final int height;
  final double fps;
  final bool hasVideo;
  final bool hasAudio;
  final String formatName;
  final String videoCodec;
  final String audioCodec;

  const MediaMetadata({
    required this.duration,
    required this.fileSize,
    required this.width,
    required this.height,
    required this.fps,
    required this.hasVideo,
    required this.hasAudio,
    required this.formatName,
    required this.videoCodec,
    required this.audioCodec,
  });

  String get formattedDuration =>
      '${(duration.inMilliseconds / 1000).toStringAsFixed(2)} s';

  String get formattedSize =>
      '${(fileSize / (1024 * 1024)).toStringAsFixed(2)} MB';

  Map<String, dynamic> toJson() => {
        'duration_us': duration.inMicroseconds,
        'file_size': fileSize,
        'width': width,
        'height': height,
        'fps': fps,
        'has_video': hasVideo,
        'has_audio': hasAudio,
        'format_name': formatName,
        'video_codec': videoCodec,
        'audio_codec': audioCodec,
      };

  factory MediaMetadata.fromJson(Map<String, dynamic> json) => MediaMetadata(
        duration: Duration(microseconds: (json['duration_us'] as int?) ?? 0),
        fileSize: (json['file_size'] as int?) ?? 0,
        width: (json['width'] as int?) ?? 0,
        height: (json['height'] as int?) ?? 0,
        fps: (json['fps'] as num?)?.toDouble() ?? 0,
        hasVideo: (json['has_video'] as bool?) ?? false,
        hasAudio: (json['has_audio'] as bool?) ?? false,
        formatName: (json['format_name'] as String?) ?? '',
        videoCodec: (json['video_codec'] as String?) ?? '',
        audioCodec: (json['audio_codec'] as String?) ?? '',
      );
}
