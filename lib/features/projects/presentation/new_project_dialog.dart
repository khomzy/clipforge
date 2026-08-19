import 'package:flutter/material.dart';
import 'package:clipforge/core/theme/app_colors.dart';
import 'package:clipforge/core/models/project_preset_model.dart';

class NewProjectDialog extends StatefulWidget {
  const NewProjectDialog({super.key});

  @override
  State<NewProjectDialog> createState() => _NewProjectDialogState();
}

class _NewProjectDialogState extends State<NewProjectDialog> {
  final _nameController = TextEditingController();
  String _selectedPresetId = 'youtube_16_9';
  String _selectedEngine = 'clipforge_native'; // Default to ClipForge Native Engine
  
  // Render Engine Options
  final List<Map<String, dynamic>> _renderEngines = [
    {
      'id': 'clipforge_native',
      'name': 'ClipForge Engine (Native C++)',
      'desc': 'High-performance hybrid engine with GPU acceleration',
      'icon': Icons.speed,
      'color': Colors.blue,
    },
    {
      'id': 'software_fallback',
      'name': 'Software Renderer (Fallback)',
      'desc': 'CPU-only rendering for maximum compatibility',
      'icon': Icons.memory,
      'color': Colors.orange,
    },
  ];

  ProjectPreset _getSelectedPreset() {
    return ProjectPreset.presets.firstWhere(
      (p) => p.id == _selectedPresetId,
      orElse: () => ProjectPreset.custom,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preset = _getSelectedPreset();

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 800,
        constraints: const BoxConstraints(maxHeight: 650),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.movie_creation, color: AppColors.primary, size: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Create New Project',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.onSurface,
                        ),
                      ),
                      Text(
                        'Configure project settings and render engine',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.onSurface.withOpacity(0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Project Name
            TextField(
              controller: _nameController,
              autofocus: true,
              style: TextStyle(color: AppColors.onSurface),
              decoration: InputDecoration(
                labelText: 'Project Name',
                prefixIcon: Icon(Icons.edit, color: AppColors.primary),
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.primary, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Render Engine Selection
            Text(
              'Render Engine',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
              ),
              child: Column(
                children: _renderEngines.map((engine) {
                  final isSelected = _selectedEngine == engine['id'];
                  return InkWell(
                    onTap: () => setState(() => _selectedEngine = engine['id']),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSelected 
                            ? AppColors.primary.withOpacity(0.1) 
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: isSelected
                            ? Border.all(color: AppColors.primary, width: 2)
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            engine['icon'] as IconData,
                            color: isSelected ? AppColors.primary : AppColors.onSurface.withOpacity(0.5),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  engine['name'] as String,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: isSelected ? AppColors.primary : AppColors.onSurface,
                                  ),
                                ),
                                Text(
                                  engine['desc'] as String,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.onSurface.withOpacity(0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            Icon(Icons.check_circle, color: AppColors.primary),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 24),

            // Format Presets Grid
            Text(
              'Format & Resolution',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 160,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: ProjectPreset.presets.length,
                itemBuilder: (context, index) {
                  final p = ProjectPreset.presets[index];
                  final isSelected = _selectedPresetId == p.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: InkWell(
                      onTap: () => setState(() => _selectedPresetId = p.id),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 150,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? AppColors.primary : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _getIconForPreset(p.id),
                              size: 36,
                              color: isSelected ? AppColors.primary : AppColors.onSurface.withOpacity(0.5),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              p.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.onSurface,
                                fontSize: 13,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            Text(
                              '${p.width}×${p.height}',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.onSurface.withOpacity(0.5),
                              ),
                            ),
                            if (p.fps != null)
                              Text(
                                '${p.fps} fps',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.onSurface.withOpacity(0.4),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),

            // Footer Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel', style: TextStyle(color: AppColors.onSurface)),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () {
                    // TODO: Create project with _selectedEngine and preset
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('Create Project'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForPreset(String id) {
    switch (id) {
      case 'tiktok_9_16': return Icons.smartphone;
      case 'youtube_16_9': return Icons.live_tv;
      case 'instagram_square': return Icons.photo_camera;
      case 'instagram_story': return Icons.story;
      case 'cinema_21_9': return Icons.movie;
      case 'custom': return Icons.aspect_ratio;
      default: return Icons.hd;
    }
  }
}
