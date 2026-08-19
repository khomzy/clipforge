import 'dart:io';

import 'project.dart';

class ProjectHealth {
  final bool mediaAvailable;
  final bool audioAvailable;
  final bool fontsAvailable;
  final bool saved;
  final bool synced;

  const ProjectHealth({
    required this.mediaAvailable,
    required this.audioAvailable,
    required this.fontsAvailable,
    required this.saved,
    required this.synced,
  });

  bool get allGood =>
      mediaAvailable && audioAvailable && fontsAvailable && saved && synced;

  String get label => allGood
      ? 'Healthy'
      : (mediaAvailable ? 'Needs Attention' : 'Missing Media');

  static Future<ProjectHealth> evaluate(ClipForgeProject project) async {
    bool media = true;
    bool audio = true;

    for (final asset in project.assets) {
      final exists = await File(asset.originalPath).exists();
      if (!exists) {
        media = false;
        if (asset.metadata.hasAudio) audio = false;
      }
    }

    return ProjectHealth(
      mediaAvailable: media,
      audioAvailable: audio,
      fontsAvailable: true, // font probing lands with the text tooling milestone
      saved: true, // repository autosaves on every mutation
      synced: true, // local-only for now; cloud sync later
    );
  }
}
