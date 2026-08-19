import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/project.dart';

class ProjectRepository {
  static const _subfolders = ['thumbnails', 'waveforms', 'proxies', 'metadata'];

  Future<Directory> _projectsRoot() async {
    final docs = await getApplicationDocumentsDirectory();
    final root = Directory('${docs.path}/ClipForge/projects');
    await root.create(recursive: true);
    return root;
  }

  Future<ClipForgeProject> createProject({
    required String name,
    CanvasConfig? canvas,
  }) async {
    final root = await _projectsRoot();

    final safe = name.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
    final base = safe.isEmpty ? 'Untitled' : safe;

    var dirName = '$base.clipforge';
    var counter = 2;
    while (await Directory('${root.path}/$dirName').exists()) {
      dirName = '$base $counter.clipforge';
      counter++;
    }

    final dir = Directory('${root.path}/$dirName');
    await dir.create(recursive: true);
    for (final sub in _subfolders) {
      await Directory('${dir.path}/$sub').create();
    }

    final now = DateTime.now();
    final project = ClipForgeProject(
      version: 1,
      projectId: 'cf_${now.microsecondsSinceEpoch}',
      name: name,
      canvas: canvas ?? const CanvasConfig(),
      assets: [],
      timeline: Timeline(),
      createdAt: now,
      updatedAt: now,
      projectPath: dir.path,
    );

    await save(project);
    return project;
  }

  Future<void> save(ClipForgeProject project) async {
    project.updatedAt = DateTime.now();
    final file = File('${project.projectPath}/project.json');
    await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(project.toJson()));
  }

  Future<List<ClipForgeProject>> listProjects() async {
    final root = await _projectsRoot();
    final projects = <ClipForgeProject>[];

    await for (final entity in root.list()) {
      if (entity is Directory && entity.path.endsWith('.clipforge')) {
        final file = File('${entity.path}/project.json');
        if (await file.exists()) {
          try {
            final json =
                jsonDecode(await file.readAsString()) as Map<String, dynamic>;
            projects
                .add(ClipForgeProject.fromJson(json, projectPath: entity.path));
          } catch (_) {
            // Corrupted projects are skipped (Project Health handles later)
          }
        }
      }
    }

    projects.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return projects;
  }
}
