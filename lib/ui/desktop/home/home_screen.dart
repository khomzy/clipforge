import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/engine/clipforge_engine.dart';
import '../../../core/models/project.dart';
import '../../../core/models/project_health.dart';
import '../editor/editor_screen.dart';
import '../editor/project_lab_screen.dart';
import 'native_bridge_thumb.dart';

class DesktopHomeScreen extends StatefulWidget {
  final ClipForgeEngine engine;

  const DesktopHomeScreen({super.key, required this.engine});

  @override
  State<DesktopHomeScreen> createState() => _DesktopHomeScreenState();
}

class _DesktopHomeScreenState extends State<DesktopHomeScreen> {
  List<ClipForgeProject> _projects = [];
  ProjectHealth? _heroHealth;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final projects = await widget.engine.listProjects();
      ProjectHealth? health;
      if (projects.isNotEmpty) {
        health = await ProjectHealth.evaluate(projects.first);
      }
      if (!mounted) return;
      setState(() {
        _projects = projects;
        _heroHealth = health;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openEditor(ClipForgeProject project) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          DesktopEditorScreen(engine: widget.engine, project: project),
    ));
  }

  Future<void> _newProject() async {
    try {
      final project =
          await widget.engine.createProject(name: 'Untitled Project');
      await _load();
      if (mounted) _openEditor(project);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0F16),
      body: Column(
        children: [
          const _TopBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _GreetingRow(onNewProject: _newProject),
                  const SizedBox(height: 22),
                  _HeroRow(
                    project: _projects.isEmpty ? null : _projects.first,
                    health: _heroHealth,
                    onOpen: _openEditor,
                  ),
                  const SizedBox(height: 30),
                  const _SectionTitle('Recent Projects'),
                  const SizedBox(height: 14),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_projects.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No projects yet. Create your first!',
                          style: TextStyle(color: Colors.white38)),
                    )
                  else
                    _RecentGrid(
                      engine: widget.engine,
                      projects: _projects,
                      onOpen: _openEditor,
                    ),
                  const SizedBox(height: 30),
                  const _SectionTitle('Quick Actions'),
                  const SizedBox(height: 14),
                  _QuickActions(
                    onNewProject: _newProject,
                    onImport: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const ProjectLabScreen())),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ================= TOP BAR =================
class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Color(0xFF070C13),
        border: Border(bottom: BorderSide(color: Color(0xFF17202D))),
      ),
      child: Row(
        children: [
          const Icon(Icons.movie_filter_outlined,
              color: Color(0xFF147BFF), size: 26),
          const SizedBox(width: 10),
          const Text('ClipForge',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(width: 24),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: TextField(
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon:
                      const Icon(Icons.search, size: 18, color: Colors.white38),
                  hintText: 'Search projects, templates, or media...',
                  hintStyle:
                      const TextStyle(fontSize: 13, color: Colors.white30),
                  filled: true,
                  fillColor: const Color(0xFF101722),
                  suffixIcon: Container(
                    margin: const EdgeInsets.all(8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B2532),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('Ctrl K',
                        style: TextStyle(fontSize: 10, color: Colors.white38)),
                  ),
                  border: const OutlineInputBorder(
                      borderSide: BorderSide.none,
                      borderRadius: BorderRadius.all(Radius.circular(10))),
                ),
              ),
            ),
          ),
          const Spacer(),
          Stack(
            children: [
              const IconButton(
                  tooltip: 'Notifications',
                  onPressed: null,
                  icon: Icon(Icons.notifications_none_rounded,
                      color: Colors.white70)),
              Positioned(
                right: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                      color: Color(0xFFD3392F), shape: BoxShape.circle),
                  child: const Text('3',
                      style: TextStyle(fontSize: 8, color: Colors.white)),
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF0D141F),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_done_rounded,
                    size: 15, color: Color(0xFF39C46C)),
                SizedBox(width: 6),
                Text('Synced', style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          const CircleAvatar(
              radius: 16,
              backgroundColor: Color(0xFF172235),
              child: Icon(Icons.person_outline, size: 18)),
          const SizedBox(width: 8),
          const Text('ClipForge User', style: TextStyle(fontSize: 13)),
          const Icon(Icons.expand_more, size: 16, color: Colors.white38),
        ],
      ),
    );
  }
}

// ================= GREETING =================
class _GreetingRow extends StatelessWidget {
  final VoidCallback onNewProject;
  const _GreetingRow({required this.onNewProject});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Good morning 👋',
                style: TextStyle(fontSize: 14, color: Colors.white54)),
            SizedBox(height: 6),
            Text("Let's create something amazing today.",
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          ],
        ),
        const Spacer(),
        FilledButton.icon(
          onPressed: onNewProject,
          icon: const Icon(Icons.add),
          label: const Text('New Project'),
          style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14)),
        ),
      ],
    );
  }
}

// ================= HERO + HEALTH =================
class _HeroRow extends StatelessWidget {
  final ClipForgeProject? project;
  final ProjectHealth? health;
  final void Function(ClipForgeProject) onOpen;

  const _HeroRow(
      {required this.project, required this.health, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: project == null
              ? Container(
                  height: 240,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D141F),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Text('No projects yet',
                        style: TextStyle(color: Colors.white38)),
                  ),
                )
              : Container(
                  height: 240,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF13233D), Color(0xFF080D15)],
                    ),
                    border: Border.all(color: const Color(0xFF17345E)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Continue Editing',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF428DFF),
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 10),
                              Text(project!.name,
                                  style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  _Chip(
                                      '${project!.canvas.width}x${project!.canvas.height}'),
                                  const SizedBox(width: 8),
                                  _Chip(
                                      '${project!.canvas.fps.toStringAsFixed(0)}fps'),
                                  const SizedBox(width: 8),
                                  _Chip('${project!.assets.length} assets'),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text('Last edited ${_ago(project!.updatedAt)}',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.white54)),
                              const Spacer(),
                              Row(
                                children: [
                                  FilledButton.icon(
                                    onPressed: () => onOpen(project!),
                                    icon: const Icon(Icons.play_arrow_rounded),
                                    label: const Text('Resume Project'),
                                  ),
                                  const SizedBox(width: 10),
                                  OutlinedButton(
                                    onPressed: () => onOpen(project!),
                                    child: const Text('Open Project'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 5,
                        child: ClipRRect(
                          borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(16)),
                          child: project!.assets.isEmpty
                              ? const Center(
                                  child: Icon(Icons.movie_outlined,
                                      size: 64, color: Colors.white12))
                              : _Thumb(
                                  path: project!.assets.first.originalPath,
                                  targetWidth: 640),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        const SizedBox(width: 18),
        Expanded(
          flex: 1,
          child: SizedBox(
            height: 240,
            child: _HealthPanel(health: health, hasProject: project != null),
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  const _Chip(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2532),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text,
          style: const TextStyle(fontSize: 11, color: Colors.white70)),
    );
  }
}

class _HealthPanel extends StatelessWidget {
  final ProjectHealth? health;
  final bool hasProject;
  const _HealthPanel({required this.health, required this.hasProject});

  @override
  Widget build(BuildContext context) {
    final h = health;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0D141F),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Project Health',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: (h?.allGood ?? false)
                      ? const Color(0xFF0E2A1B)
                      : const Color(0xFF2A1B0E),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  hasProject ? (h?.label ?? '—') : '—',
                  style: TextStyle(
                      fontSize: 11,
                      color: (h?.allGood ?? false)
                          ? const Color(0xFF39C46C)
                          : const Color(0xFFE8A33C)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _HealthRow('All media available', h?.mediaAvailable ?? false),
          _HealthRow('Fonts available', h?.fontsAvailable ?? false),
          _HealthRow('Audio available', h?.audioAvailable ?? false),
          _HealthRow('Project saved', h?.saved ?? false),
          _HealthRow('Project synced', h?.synced ?? false),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {},
              child: const Text('View Details'),
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthRow extends StatelessWidget {
  final String label;
  final bool ok;
  const _HealthRow(this.label, this.ok);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
              size: 15,
              color: ok ? const Color(0xFF39C46C) : const Color(0xFFE8A33C)),
          const SizedBox(width: 8),
          Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ],
      ),
    );
  }
}

// ================= RECENT PROJECTS =================
class _RecentGrid extends StatelessWidget {
  final ClipForgeEngine engine;
  final List<ClipForgeProject> projects;
  final void Function(ClipForgeProject) onOpen;

  const _RecentGrid(
      {required this.engine, required this.projects, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        childAspectRatio: 0.95,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: projects.length,
      itemBuilder: (context, i) =>
          _ProjectCard(engine: engine, project: projects[i], onOpen: onOpen),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  final ClipForgeEngine engine;
  final ClipForgeProject project;
  final void Function(ClipForgeProject) onOpen;

  const _ProjectCard(
      {required this.engine, required this.project, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final total = project.assets.fold<int>(
        0, (sum, a) => sum + a.metadata.duration.inSeconds);
    return GestureDetector(
      onDoubleTap: () => onOpen(project),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0D141F),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF192536)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    project.assets.isEmpty
                        ? const Center(
                            child: Icon(Icons.movie_outlined,
                                color: Colors.white12, size: 40))
                        : _Thumb(
                            path: project.assets.first.originalPath,
                            targetWidth: 400),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 3),
                        color: Colors.black87,
                        child: Text(
                          '${(total ~/ 60).toString().padLeft(2, '0')}:${(total % 60).toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text('Edited ${_ago(project.updatedAt)}',
                        style: const TextStyle(
                            fontSize: 11, color: Colors.white38)),
                    const Spacer(),
                    const Row(
                      children: [
                        SizedBox(width: 8, height: 8),
                        Icon(Icons.check_circle_rounded,
                            size: 12, color: Color(0xFF39C46C)),
                        SizedBox(width: 6),
                        Text('Healthy',
                            style: TextStyle(
                                fontSize: 10, color: Colors.white54)),
                        Spacer(),
                        Icon(Icons.more_vert,
                            size: 16, color: Colors.white38),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ================= QUICK ACTIONS =================
class _QuickActions extends StatelessWidget {
  final VoidCallback onNewProject;
  final VoidCallback onImport;

  const _QuickActions({required this.onNewProject, required this.onImport});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _QuickAction(Icons.upload_file_outlined, 'Import Media',
            'Add video, audio, images', onImport),
        const SizedBox(width: 14),
        _QuickAction(
            Icons.videocam_outlined, 'Record Screen', 'Capture your screen', null),
        const SizedBox(width: 14),
        _QuickAction(Icons.account_tree_outlined, 'Effects Graph',
            'Node-based effects', null),
        const SizedBox(width: 14),
        _QuickAction(
            Icons.subtitles_outlined, 'Auto Captions', 'Generate captions', null),
        const SizedBox(width: 14),
        _QuickAction(Icons.create_new_folder_outlined, 'New Project',
            'Start from scratch', onNewProject),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _QuickAction(this.icon, this.title, this.subtitle, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap ??
            () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('$title — coming soon'),
                duration: const Duration(seconds: 1))),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0D141F),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF192536)),
          ),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF478FFF), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    Text(subtitle,
                        style: const TextStyle(
                            fontSize: 10, color: Colors.white38)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ================= SHARED HELPERS =================
class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const Spacer(),
        TextButton(onPressed: () {}, child: const Text('View all')),
      ],
    );
  }
}

class _Thumb extends StatefulWidget {
  final String path;
  final int targetWidth;

  const _Thumb({required this.path, required this.targetWidth});

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    NativeBridgeThumb.load(widget.path, widget.targetWidth)
        .then((img) {
      if (mounted) setState(() => _image = img);
    }).catchError((_) {
      // leave placeholder on failure (missing file, corrupt media, ...)
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_image == null) {
      return Container(color: const Color(0xFF131E2D));
    }
    return RawImage(image: _image, fit: BoxFit.cover);
  }
}

String _ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}
