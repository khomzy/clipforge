import 'package:flutter/material.dart';

/// Defines standard project presets for resolution and aspect ratio
class ProjectPreset {
  final String name;
  final int width;
  final int height;
  final double fps;
  final String category;
  final IconData icon;

  const ProjectPreset({
    required this.name,
    required this.width,
    required this.height,
    this.fps = 30.0,
    required this.category,
    required this.icon,
  });

  static const List<ProjectPreset> presets = [
    // Social Media
    ProjectPreset(
      name: 'TikTok / Reels / Shorts',
      width: 1080,
      height: 1920,
      fps: 30,
      category: 'Social Media',
      icon: Icons.smartphone,
    ),
    ProjectPreset(
      name: 'YouTube Standard',
      width: 1920,
      height: 1080,
      fps: 30,
      category: 'Social Media',
      icon: Icons.video_library,
    ),
    ProjectPreset(
      name: 'YouTube 4K',
      width: 3840,
      height: 2160,
      fps: 60,
      category: 'Social Media',
      icon: Icons.hd,
    ),
    ProjectPreset(
      name: 'Instagram Square',
      width: 1080,
      height: 1080,
      fps: 30,
      category: 'Social Media',
      icon: Icons.photo_square,
    ),
    ProjectPreset(
      name: 'Instagram Story',
      width: 1080,
      height: 1920,
      fps: 30,
      category: 'Social Media',
      icon: Icons.story,
    ),
    
    // Cinema & Film
    ProjectPreset(
      name: 'Cinema 4K (DCI)',
      width: 4096,
      height: 2160,
      fps: 24,
      category: 'Cinema',
      icon: Icons.movie,
    ),
    ProjectPreset(
      name: 'Full HD (1080p)',
      width: 1920,
      height: 1080,
      fps: 24,
      category: 'Cinema',
      icon: Icons.high_definition,
    ),
    ProjectPreset(
      name: '720p HD',
      width: 1280,
      height: 720,
      fps: 30,
      category: 'Cinema',
      icon: Icons.sd_storage,
    ),
    
    // Custom
    ProjectPreset(
      name: 'Custom Vertical (9:16)',
      width: 1080,
      height: 1920,
      fps: 30,
      category: 'Custom',
      icon: Icons.crop_portrait,
    ),
    ProjectPreset(
      name: 'Custom Horizontal (16:9)',
      width: 1920,
      height: 1080,
      fps: 30,
      category: 'Custom',
      icon: Icons.crop_landscape,
    ),
    ProjectPreset(
      name: 'Custom Square (1:1)',
      width: 1080,
      height: 1080,
      fps: 30,
      category: 'Custom',
      icon: Icons.crop_square,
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
