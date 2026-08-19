import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/engine/clipforge_engine.dart';
import '../../../core/engine/native/native_bridge.dart';
import '../../../core/models/project.dart';
import '../../../core/projects/project_repository.dart';
import 'editor_screen.dart';

class ProjectLabScreen extends StatefulWidget {
  const ProjectLabScreen({super.key});

  @override
  State<ProjectLabScreen> createState() => _ProjectLabScreenState();
}

class _ProjectLabScreenState extends State<ProjectLabScreen> {
  late final ProjectRepository _repository;
  late final ClipForgeEngine _engine;
  late final TextEditingController _pathController;

  String _versionStatus = 'Initializing...';
  ClipForgeProject? _project;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _repository = ProjectRepository();
    _engine = ClipForgeEngineImpl(NativeBridge(), _repository);
    final home = Platform.environment['HOME'] ?? '';
    _pathController = TextEditingController(text: '$home/test_video.mp4');
    _init();
  }

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final version = await _engine.getVersion();
      final projects = await _engine.listProjects();
      setState(() {
        _versionStatus = '✅ Connected: $version';
        _project = projects.isNotEmpty ? projects.first : null;
      });
    } catch (e) {
      setState(() => _versionStatus = '❌ Engine Error: $e');
    }
  }

  Future<void> _newProject() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final project = await _engine.createProject(name: 'My First Project');
      setState(() => _project = project);
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _importVideo() async {
    if (_project == null) return;
    final path = _pathController.text.trim();
    if (path.isEmpty) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _engine.importMedia(_project!, path);
      setState(() {});
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ClipForge — Project Lab')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(_versionStatus, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 24),
          if (_project == null)
            FilledButton.icon(
              onPressed: _busy ? null : _newProject,
              icon: const Icon(Icons.create_new_folder_outlined),
              label: const Text('New Project'),
            )
          else ...[
            Card(
              color: const Color(0xFF0D141F),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_project!.name,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(_project!.projectPath,
                        style: const TextStyle(
                            color: Colors.white38, fontSize: 12)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _pathController,
              decoration: const InputDecoration(
                labelText: 'Video file path',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _importVideo,
                    icon: const Icon(Icons.video_file_outlined),
                    label: const Text('Import Video'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _project == null
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => DesktopEditorScreen(
                                engine: _engine,
                                project: _project!,
                              ),
                            )),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open Desktop Editor'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text('Assets (${_project!.assets.length})',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text('❌ $_error', style: const TextStyle(color: Colors.redAccent)),
          ],
        ],
      ),
    );
  }
}
