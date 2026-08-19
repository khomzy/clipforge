import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../../core/services/logger_service.dart';
import '../../../storage/preferences_storage.dart';

/// Professional Settings Screen with Light/Dark Theme Support
/// Matches Adobe Premiere / DaVinci Resolve settings dialogs
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  TabController? _tabController;
  bool _isDarkMode = true;
  String _language = 'English';
  String _interfaceScale = '100%';
  String _timelineHeight = 'Medium';
  bool _showWaveforms = true;
  bool _snapToPlayhead = true;
  bool _autoSave = true;
  int _autoSaveInterval = 5;
  String _cacheLocation = '/tmp/clipforge_cache';
  int _maxCacheSize = 10; // GB
  String _defaultFormat = 'mp4';
  String _defaultCodec = 'h264';
  String _defaultResolution = '1080p';
  String _defaultFPS = '30';
  bool _hardwareAcceleration = true;
  bool _enableNotifications = true;
  bool _checkForUpdates = true;
  String _playbackResolution = 'Full';
  bool _dropFramesOnPlayback = false;
  
  final List<String> _languages = ['English', 'Español', 'Français', 'Deutsch', '中文', '日本語'];
  final List<String> _interfaceScales = ['75%', '100%', '125%', '150%', '200%'];
  final List<String> _timelineHeights = ['Small', 'Medium', 'Large', 'Extra Large'];
  final List<String> _resolutions = ['4K', '1440p', '1080p', '720p', '480p'];
  final List<String> _fpsOptions = ['24', '25', '30', '50', '60'];
  final List<String> _formats = ['MP4', 'MOV', 'WebM', 'AVI'];
  final List<String> _codecs = ['H.264', 'H.265', 'ProRes', 'DNxHD', 'VP9'];
  final List<String> _playbackResolutions = ['Full', 'Half', 'Quarter', 'Eighth'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _loadSettings();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await PreferencesStorage.getInstance();
    setState(() {
      _isDarkMode = prefs.getBool('dark_mode') ?? true;
      _language = prefs.getString('language') ?? 'English';
      _interfaceScale = prefs.getString('interface_scale') ?? '100%';
      _timelineHeight = prefs.getString('timeline_height') ?? 'Medium';
      _showWaveforms = prefs.getBool('show_waveforms') ?? true;
      _snapToPlayhead = prefs.getBool('snap_to_playhead') ?? true;
      _autoSave = prefs.getBool('auto_save') ?? true;
      _autoSaveInterval = prefs.getInt('auto_save_interval') ?? 5;
      _cacheLocation = prefs.getString('cache_location') ?? '/tmp/clipforge_cache';
      _maxCacheSize = prefs.getInt('max_cache_size_gb') ?? 10;
      _defaultFormat = prefs.getString('default_format') ?? 'mp4';
      _defaultCodec = prefs.getString('default_codec') ?? 'h264';
      _defaultResolution = prefs.getString('default_resolution') ?? '1080p';
      _defaultFPS = prefs.getString('default_fps') ?? '30';
      _hardwareAcceleration = prefs.getBool('hardware_acceleration') ?? true;
      _enableNotifications = prefs.getBool('enable_notifications') ?? true;
      _checkForUpdates = prefs.getBool('check_for_updates') ?? true;
      _playbackResolution = prefs.getString('playback_resolution') ?? 'Full';
      _dropFramesOnPlayback = prefs.getBool('drop_frames_on_playback') ?? false;
    });
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    final prefs = await PreferencesStorage.getInstance();
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else if (value is String) {
      await prefs.setString(key, value);
    }
    
    // Trigger theme change immediately
    if (key == 'dark_mode') {
      setState(() => _isDarkMode = value);
      SchedulerBinding.instance.addPostFrameCallback((_) {
        // Notify app to rebuild with new theme
        LoggerService().info('Theme changed to ${value ? 'Dark' : 'Light'} mode');
      });
    }
  }

  Widget _buildSettingTile({
    required String title,
    String? subtitle,
    required Widget trailing,
    IconData? icon,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (_isDarkMode ? const Color(0xFF15202F) : Colors.white),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _isDarkMode ? const Color(0xFF1F3A5F) : Colors.grey.shade300,
        ),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: _isDarkMode ? const Color(0xFF147BFF) : Colors.blue),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _isDarkMode ? Colors.white : Colors.black87,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: _isDarkMode ? Colors.white54 : Colors.black54,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: _isDarkMode ? const Color(0xFF147BFF) : Colors.blue,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _isDarkMode ? const Color(0xFF0A0F16) : Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Icon(Icons.settings_outlined, color: _isDarkMode ? const Color(0xFF147BFF) : Colors.blue),
            const SizedBox(width: 12),
            Text(
              'Settings',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: _isDarkMode ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: const Color(0xFF147BFF),
          labelColor: _isDarkMode ? Colors.white : Colors.black87,
          unselectedLabelColor: _isDarkMode ? Colors.white54 : Colors.black54,
          tabs: const [
            Tab(icon: Icon(Icons.palette_outlined), text: 'Appearance'),
            Tab(icon: Icon(Icons.edit_outlined), text: 'Editing'),
            Tab(icon: Icon(Icons.save_outlined), text: 'Auto-Save'),
            Tab(icon: Icon(Icons.folder_outlined), text: 'Media & Cache'),
            Tab(icon: Icon(Icons.file_upload_outlined), text: 'Export'),
            Tab(icon: Icon(Icons.performance_outlined), text: 'Performance'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Appearance Tab
          _buildAppearanceTab(),
          // Editing Tab
          _buildEditingTab(),
          // Auto-Save Tab
          _buildAutoSaveTab(),
          // Media & Cache Tab
          _buildMediaCacheTab(),
          // Export Tab
          _buildExportTab(),
          // Performance Tab
          _buildPerformanceTab(),
        ],
      ),
    );
  }

  Widget _buildAppearanceTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Theme'),
          _buildSettingTile(
            title: 'Dark Mode',
            subtitle: _isDarkMode ? 'Currently using dark theme' : 'Currently using light theme',
            icon: Icons.brightness_4_outlined,
            trailing: Switch(
              value: _isDarkMode,
              activeColor: const Color(0xFF147BFF),
              onChanged: (val) => _saveSetting('dark_mode', val),
            ),
          ),
          
          _buildSectionTitle('Interface'),
          _buildSettingTile(
            title: 'Language',
            icon: Icons.language_outlined,
            trailing: DropdownButton<String>(
              value: _language,
              dropdownColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
              underline: const SizedBox(),
              items: _languages.map((lang) => DropdownMenuItem(
                value: lang,
                child: Text(lang, style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87)),
              )).toList(),
              onChanged: (val) => _saveSetting('language', val),
            ),
          ),
          _buildSettingTile(
            title: 'Interface Scale',
            icon: Icons.zoom_out_map_outlined,
            trailing: DropdownButton<String>(
              value: _interfaceScale,
              dropdownColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
              underline: const SizedBox(),
              items: _interfaceScales.map((scale) => DropdownMenuItem(
                value: scale,
                child: Text(scale, style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87)),
              )).toList(),
              onChanged: (val) => _saveSetting('interface_scale', val),
            ),
          ),
          
          _buildSectionTitle('Timeline'),
          _buildSettingTile(
            title: 'Track Height',
            icon: Icons.height_outlined,
            trailing: DropdownButton<String>(
              value: _timelineHeight,
              dropdownColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
              underline: const SizedBox(),
              items: _timelineHeights.map((height) => DropdownMenuItem(
                value: height,
                child: Text(height, style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87)),
              )).toList(),
              onChanged: (val) => _saveSetting('timeline_height', val),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditingTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Timeline Editing'),
          _buildSettingTile(
            title: 'Show Audio Waveforms',
            subtitle: 'Display waveform visualization on audio clips',
            icon: Icons.graphic_eq_outlined,
            trailing: Switch(
              value: _showWaveforms,
              activeColor: const Color(0xFF147BFF),
              onChanged: (val) => _saveSetting('show_waveforms', val),
            ),
          ),
          _buildSettingTile(
            title: 'Snap to Playhead',
            subtitle: 'Automatically snap clips to playhead position',
            icon: Icons.magnet_outlined,
            trailing: Switch(
              value: _snapToPlayhead,
              activeColor: const Color(0xFF147BFF),
              onChanged: (val) => _saveSetting('snap_to_playhead', val),
            ),
          ),
          
          _buildSectionTitle('Playback'),
          _buildSettingTile(
            title: 'Playback Resolution',
            icon: Icons.hd_outlined,
            trailing: DropdownButton<String>(
              value: _playbackResolution,
              dropdownColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
              underline: const SizedBox(),
              items: _playbackResolutions.map((res) => DropdownMenuItem(
                value: res,
                child: Text(res, style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87)),
              )).toList(),
              onChanged: (val) => _saveSetting('playback_resolution', val),
            ),
          ),
          _buildSettingTile(
            title: 'Drop Frames on Playback Stutter',
            subtitle: 'Maintain smooth playback by dropping frames when needed',
            icon: Icons.frame_person_outlined,
            trailing: Switch(
              value: _dropFramesOnPlayback,
              activeColor: const Color(0xFF147BFF),
              onChanged: (val) => _saveSetting('drop_frames_on_playback', val),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAutoSaveTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Auto-Save Settings'),
          _buildSettingTile(
            title: 'Enable Auto-Save',
            subtitle: 'Automatically save project at regular intervals',
            icon: Icons.auto_fix_high_outlined,
            trailing: Switch(
              value: _autoSave,
              activeColor: const Color(0xFF147BFF),
              onChanged: (val) => _saveSetting('auto_save', val),
            ),
          ),
          if (_autoSave) ...[
            _buildSettingTile(
              title: 'Auto-Save Interval',
              subtitle: 'Save every $_autoSaveInterval minutes',
              icon: Icons.timer_outlined,
              trailing: DropdownButton<int>(
                value: _autoSaveInterval,
                dropdownColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
                underline: const SizedBox(),
                items: [1, 2, 3, 5, 10, 15, 30].map((min) => DropdownMenuItem(
                  value: min,
                  child: Text('$min min', style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87)),
                )).toList(),
                onChanged: (val) => _saveSetting('auto_save_interval', val),
              ),
            ),
          ],
          
          _buildSectionTitle('Version History'),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isDarkMode ? const Color(0xFF15202F) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _isDarkMode ? const Color(0xFF1F3A5F) : Colors.grey.shade300,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Project Versions',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _isDarkMode ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Keep auto-saved versions for recovery',
                  style: TextStyle(
                    fontSize: 11,
                    color: _isDarkMode ? Colors.white54 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.folder_open, size: 16),
                        label: const Text('Open Versions Folder'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _isDarkMode ? const Color(0xFF147BFF) : Colors.blue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Clear Old Versions'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaCacheTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Cache Location'),
          _buildSettingTile(
            title: 'Media Cache Files',
            subtitle: _cacheLocation,
            icon: Icons.folder_outlined,
            trailing: IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () {
                // Open folder picker
              },
            ),
          ),
          _buildSettingTile(
            title: 'Maximum Cache Size',
            subtitle: '$_maxCacheSize GB',
            icon: Icons.storage_outlined,
            trailing: Slider(
              value: _maxCacheSize.toDouble(),
              min: 1,
              max: 100,
              divisions: 20,
              activeColor: const Color(0xFF147BFF),
              onChanged: (val) => _saveSetting('max_cache_size_gb', val.round()),
            ),
          ),
          
          _buildSectionTitle('Cache Management'),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isDarkMode ? const Color(0xFF15202F) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _isDarkMode ? const Color(0xFF1F3A5F) : Colors.grey.shade300,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: _isDarkMode ? Colors.white54 : Colors.black54),
                    const SizedBox(width: 8),
                    Text(
                      'Current cache usage: 2.3 GB',
                      style: TextStyle(
                        fontSize: 12,
                        color: _isDarkMode ? Colors.white70 : Colors.black87,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.cleaning_services_outlined),
                        label: const Text('Clean Cache'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF147BFF),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.delete_sweep_outlined),
                      label: const Text('Delete All Cache'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Default Export Settings'),
          _buildSettingTile(
            title: 'Default Format',
            icon: Icons.video_file_outlined,
            trailing: DropdownButton<String>(
              value: _defaultFormat,
              dropdownColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
              underline: const SizedBox(),
              items: _formats.map((fmt) => DropdownMenuItem(
                value: fmt.toLowerCase(),
                child: Text(fmt, style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87)),
              )).toList(),
              onChanged: (val) => _saveSetting('default_format', val),
            ),
          ),
          _buildSettingTile(
            title: 'Default Codec',
            icon: Icons.memory_outlined,
            trailing: DropdownButton<String>(
              value: _defaultCodec,
              dropdownColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
              underline: const SizedBox(),
              items: _codecs.map((codec) => DropdownMenuItem(
                value: codec.toLowerCase(),
                child: Text(codec, style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87)),
              )).toList(),
              onChanged: (val) => _saveSetting('default_codec', val),
            ),
          ),
          _buildSettingTile(
            title: 'Default Resolution',
            icon: Icons.aspect_ratio_outlined,
            trailing: DropdownButton<String>(
              value: _defaultResolution,
              dropdownColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
              underline: const SizedBox(),
              items: _resolutions.map((res) => DropdownMenuItem(
                value: res.toLowerCase(),
                child: Text(res, style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87)),
              )).toList(),
              onChanged: (val) => _saveSetting('default_resolution', val),
            ),
          ),
          _buildSettingTile(
            title: 'Default Frame Rate',
            icon: Icons.slow_motion_video_outlined,
            trailing: DropdownButton<String>(
              value: _defaultFPS,
              dropdownColor: _isDarkMode ? const Color(0xFF0D141F) : Colors.white,
              underline: const SizedBox(),
              items: _fpsOptions.map((fps) => DropdownMenuItem(
                value: fps,
                child: Text('$fps fps', style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87)),
              )).toList(),
              onChanged: (val) => _saveSetting('default_fps', val),
            ),
          ),
          
          _buildSectionTitle('Hardware Acceleration'),
          _buildSettingTile(
            title: 'Use Hardware Encoding',
            subtitle: 'GPU-accelerated encoding for faster exports',
            icon: Icons.memory_outlined,
            trailing: Switch(
              value: _hardwareAcceleration,
              activeColor: const Color(0xFF147BFF),
              onChanged: (val) => _saveSetting('hardware_acceleration', val),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('System Performance'),
          _buildSettingTile(
            title: 'Enable Notifications',
            subtitle: 'Show notifications for render completion and errors',
            icon: Icons.notifications_outlined,
            trailing: Switch(
              value: _enableNotifications,
              activeColor: const Color(0xFF147BFF),
              onChanged: (val) => _saveSetting('enable_notifications', val),
            ),
          ),
          _buildSettingTile(
            title: 'Check for Updates',
            subtitle: 'Automatically check for new versions',
            icon: Icons.system_update_outlined,
            trailing: Switch(
              value: _checkForUpdates,
              activeColor: const Color(0xFF147BFF),
              onChanged: (val) => _saveSetting('check_for_updates', val),
            ),
          ),
          
          _buildSectionTitle('About ClipForge'),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isDarkMode ? const Color(0xFF15202F) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _isDarkMode ? const Color(0xFF1F3A5F) : Colors.grey.shade300,
              ),
            ),
            child: Column(
              children: [
                Icon(Icons.movie_filter, size: 48, color: _isDarkMode ? const Color(0xFF147BFF) : Colors.blue),
                const SizedBox(height: 12),
                Text(
                  'ClipForge',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: _isDarkMode ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Version 1.0.0 MVP',
                  style: TextStyle(
                    fontSize: 12,
                    color: _isDarkMode ? Colors.white54 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Professional node-based video editing\nwith AI-powered enhancement',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: _isDarkMode ? Colors.white54 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () {},
                      child: Text(
                        'Documentation',
                        style: TextStyle(color: _isDarkMode ? const Color(0xFF147BFF) : Colors.blue),
                      ),
                    ),
                    const SizedBox(width: 16),
                    TextButton(
                      onPressed: () {},
                      child: Text(
                        'Report Issue',
                        style: TextStyle(color: _isDarkMode ? const Color(0xFF147BFF) : Colors.blue),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
