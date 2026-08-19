import 'package:flutter/material.dart';

/// Defines standard project presets for resolution and aspect ratio
class ProjectPreset {
  final String id;
  final String name;
  final int width;
  final int height;
  final double? fps;
  final String category;
  final IconData icon;

  const ProjectPreset({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    this.fps,
    required this.category,
    required this.icon,
  });

  static const List<ProjectPreset> presets = [
    // Social Media
    ProjectPreset(
      id: 'tiktok_9_16',
      name: 'TikTok / Reels / Shorts',
      width: 1080,
      height: 1920,
      fps: 30,
      category: 'Social Media',
      icon: Icons.smartphone,
    ),
    ProjectPreset(
      id: 'youtube_16_9',
      name: 'YouTube Standard',
      width: 1920,
      height: 1080,
      fps: 30,
      category: 'Social Media',
      icon: Icons.video_library,
    ),
    ProjectPreset(
      id: 'youtube_4k',
      name: 'YouTube 4K',
      width: 3840,
      height: 2160,
      fps: 60,
      category: 'Social Media',
      icon: Icons.hd,
    ),
    ProjectPreset(
      id: 'instagram_square',
      name: 'Instagram Square',
      width: 1080,
      height: 1080,
      fps: 30,
      category: 'Social Media',
      icon: Icons.photo_camera,
    ),
    ProjectPreset(
      id: 'instagram_story',
      name: 'Instagram Story',
      width: 1080,
      height: 1920,
      fps: 30,
      category: 'Social Media',
      icon: Icons.story,
    ),
    
    // Cinema & Film
    ProjectPreset(
      id: 'cinema_4k_dci',
      name: 'Cinema 4K (DCI)',
      width: 4096,
      height: 2160,
      fps: 24,
      category: 'Cinema',
      icon: Icons.movie,
    ),
    ProjectPreset(
      id: 'full_hd_1080p',
      name: 'Full HD (1080p)',
      width: 1920,
      height: 1080,
      fps: 24,
      category: 'Cinema',
      icon: Icons.high_definition,
    ),
    ProjectPreset(
      id: 'hd_720p',
      name: '720p HD',
      width: 1280,
      height: 720,
      fps: 30,
      category: 'Cinema',
      icon: Icons.sd_storage,
    ),
    ProjectPreset(
      id: 'cinema_21_9',
      name: 'Cinema 21:9 Ultrawide',
      width: 2560,
      height: 1080,
      fps: 24,
      category: 'Cinema',
      icon: Icons.movie_filter,
    ),
    
    // Custom
    ProjectPreset(
      id: 'custom_vertical_9_16',
      name: 'Custom Vertical (9:16)',
      width: 1080,
      height: 1920,
      fps: 30,
      category: 'Custom',
      icon: Icons.crop_portrait,
    ),
    ProjectPreset(
      id: 'custom_horizontal_16_9',
      name: 'Custom Horizontal (16:9)',
      width: 1920,
      height: 1080,
      fps: 30,
      category: 'Custom',
      icon: Icons.crop_landscape,
    ),
    ProjectPreset(
      id: 'custom_square_1_1',
      name: 'Custom Square (1:1)',
      width: 1080,
      height: 1080,
      fps: 30,
      category: 'Custom',
      icon: Icons.crop_square,
    ),
    ProjectPreset(
      id: 'custom',
      name: 'Custom Resolution',
      width: 1920,
      height: 1080,
      fps: null,
      category: 'Custom',
      icon: Icons.aspect_ratio,
    ),
  ];

  String get resolution => '${width}x$height';
  String get aspectRatio => '${width.toDouble() / height.toDouble()}';
}

/// Represents a recent project in the welcome screen
class RecentProject {
  final String id;
  final String name;
  final String? thumbnailPath; // Path to generated thumbnail
  final DateTime lastModified;
  final ProjectPreset preset;
  final Duration duration;

  RecentProject({
    required this.id,
    required this.name,
    this.thumbnailPath,
    required this.lastModified,
    required this.preset,
    this.duration = Duration.zero,
  });
}
