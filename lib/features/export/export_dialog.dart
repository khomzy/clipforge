import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/engine/native/native_bridge.dart';
import '../../core/engine/native/native_bridge_export.dart';
import '../../core/models/project.dart';
import 'export_service.dart';

/// Professional Export Dialog with quality, FPS, format, and codec options
/// Matches DaVinci Resolve / Adobe Premiere export dialogs
class ExportDialog extends StatefulWidget {
  final ClipForgeProject project;

  const ExportDialog({super.key, required this.project});

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  Pointer<CFExportSession>? _handle;
  double _progress = 0;
  String _msg = 'Ready to export.';
  bool _running = false;
  bool _finished = false;
  Timer? _timer;

  // Export settings
  String _format = 'mp4';
  String _preset = 'high';
  int _resolutionIndex = 0;
  int _fpsIndex = 0;
  int _qualityIndex = 2;
  int _bitrateIndex = 2;
  String _codec = 'h264';
  bool _useHardwareEncoding = true;
  bool _exportAudio = true;
  int _audioBitrateIndex = 1;
  String _colorSpace = 'rec709';
  
  // Resolution presets
  final List<Map<String, dynamic>> _resolutions = [
    {'label': 'Same as Project', 'width': null, 'height': null},
    {'label': '4K UHD (3840x2160)', 'width': 3840, 'height': 2160},
    {'label': '1440p (2560x1440)', 'width': 2560, 'height': 1440},
    {'label': '1080p Full HD (1920x1080)', 'width': 1920, 'height': 1080},
    {'label': '720p HD (1280x720)', 'width': 1280, 'height': 720},
    {'label': '480p SD (854x480)', 'width': 854, 'height': 480},
  ];

  // FPS options
  final List<Map<String, dynamic>> _fpsOptions = [
    {'label': 'Same as Project', 'value': null},
    {'label': '60 fps', 'value': 60},
    {'label': '50 fps', 'value': 50},
    {'label': '30 fps', 'value': 30},
    {'label': '25 fps', 'value': 25},
    {'label': '24 fps', 'value': 24},
  ];

  // Quality presets
  final List<Map<String, String>> _qualityPresets = [
    {'label': 'Low (Fast)', 'crf': '28', 'preset': 'fast'},
    {'label': 'Medium', 'crf': '23', 'preset': 'medium'},
    {'label': 'High', 'crf': '18', 'preset': 'slow'},
    {'label': 'Maximum (ProRes)', 'crf': '0', 'preset': 'veryslow'},
  ];

  // Bitrate options (Mbps)
  final List<Map<String, String>> _bitrateOptions = [
    {'label': 'Low (3 Mbps)', 'value': '3000k'},
    {'label': 'Medium (8 Mbps)', 'value': '8000k'},
    {'label': 'High (15 Mbps)', 'value': '15000k'},
    {'label': 'Very High (25 Mbps)', 'value': '25000k'},
    {'label': 'Maximum (50 Mbps)', 'value': '50000k'},
  ];

  // Audio bitrate options
  final List<Map<String, String>> _audioBitrateOptions = [
    {'label': '64 kbps', 'value': '64k'},
    {'label': '128 kbps', 'value': '128k'},
    {'label': '192 kbps', 'value': '192k'},
    {'label': '256 kbps', 'value': '256k'},
    {'label': '320 kbps', 'value': '320k'},
  ];

  // Format options
  final List<Map<String, String>> _formats = [
    {'label': 'MP4 (H.264)', 'value': 'mp4', 'codec': 'h264'},
    {'label': 'MP4 (H.265/HEVC)', 'value': 'mp4', 'codec': 'h265'},
    {'label': 'MOV (ProRes)', 'value': 'mov', 'codec': 'prores'},
    {'label': 'MOV (DNxHD)', 'value': 'mov', 'codec': 'dnxhd'},
    {'label': 'WebM (VP9)', 'value': 'webm', 'codec': 'vp9'},
    {'label': 'AVI (Uncompressed)', 'value': 'avi', 'codec': 'raw'},
  ];

  // Color space options
  final List<Map<String, String>> _colorSpaces = [
    {'label': 'Rec. 709 (HD)', 'value': 'rec709'},
    {'label': 'Rec. 2020 (UHD/HDR)', 'value': 'rec2020'},
    {'label': 'DCI-P3 (Digital Cinema)', 'value': 'dcip3'},
    {'label': 'sRGB (Web)', 'value': 'srgb'},
  ];

  String get _outPath {
    final ext = _format == 'mov' ? 'mov' : _format == 'webm' ? 'webm' : _format == 'avi' ? 'avi' : 'mp4';
    return '${widget.project.projectPath}/Export_${DateTime.now().millisecondsSinceEpoch}.$ext';
  }

  int get _targetWidth {
    if (_resolutionIndex == 0) return widget.project.canvas.width.round();
    return _resolutions[_resolutionIndex]['width'] ?? widget.project.canvas.width.round();
  }

  int get _targetHeight {
    if (_resolutionIndex == 0) return widget.project.canvas.height.round();
    return _resolutions[_resolutionIndex]['height'] ?? widget.project.canvas.height.round();
  }

  int get _targetFps {
    if (_fpsIndex == 0) return widget.project.canvas.fps.round();
    return _fpsOptions[_fpsIndex]['value'] ?? widget.project.canvas.fps.round();
  }

  int get _targetBitrate {
    final bitrateStr = _bitrateOptions[_bitrateIndex]['value'] ?? '8000k';
    return int.parse(bitrateStr.replaceAll('k', ''));
  }

  @override
  void dispose() {
    _timer?.cancel();
    final h = _handle;
    if (h != null) {
      if (_running) NativeBridge().exportCancel(h);
      NativeBridge().exportFree(h);
    }
    super.dispose();
  }

  void _start() {
    final plan = ExportPlan.build(widget.project);
    if (plan.isEmpty) {
      setState(() => _msg = 'Nothing to export yet.');
      return;
    }
    setState(() {
      _running = true;
      _finished = false;
      _progress = 0;
      _msg = 'Rendering...';
    });

    try {
      final h = NativeBridge().exportStart(
        plan,
        _outPath,
        _targetWidth,
        _targetHeight,
        _targetFps,
        _targetBitrate,
      );
      _handle = h;
    } catch (e) {
      setState(() {
        _running = false;
        _msg = 'Export failed to start: $e';
      });
      return;
    }

    _timer = Timer.periodic(const Duration(milliseconds: 300), (_) {
      final h = _handle;
      if (h == null) return;
      final status = NativeBridge().exportStatus(h);
      final prog = NativeBridge().exportProgress(h);
      if (status == 1) {
        _timer?.cancel();
        setState(() {
          _running = false;
          _finished = true;
          _progress = 1;
          _msg = 'Export complete:\n$_outPath';
        });
      } else if (status < 0) {
        _timer?.cancel();
        setState(() {
          _running = false;
          _msg = 'Export failed (encoder error).';
        });
      } else {
        setState(() => _progress = prog);
      }
    });
  }

  void _cancel() {
    final h = _handle;
    if (h != null) NativeBridge().exportCancel(h);
    _timer?.cancel();
    setState(() {
      _running = false;
      _msg = 'Export cancelled.';
    });
  }

  Widget _buildSettingRow(String label, Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF0D141F),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 700,
        constraints: const BoxConstraints(maxHeight: 600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E3A5F), Color(0xFF0D141F)],
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.file_upload_outlined, color: Color(0xFF147BFF), size: 28),
                  const SizedBox(width: 12),
                  const Text(
                    'Export Settings',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF147BFF).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${widget.project.canvas.width.round()}x${widget.project.canvas.height.round()} @ ${widget.project.canvas.fps.toStringAsFixed(0)}fps',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF147BFF)),
                    ),
                  ),
                ],
              ),
            ),
            
            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Format & Codec Section
                    _buildSectionTitle('Format & Codec'),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF15202F),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF1F3A5F)),
                      ),
                      child: Column(
                        children: [
                          _buildSettingRow(
                            'Format',
                            DropdownButtonFormField<String>(
                              value: _format,
                              dropdownColor: const Color(0xFF0D141F),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0A1520),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: _formats.map((f) {
                                return DropdownMenuItem(
                                  value: f['value'],
                                  child: Text(f['label']!),
                                );
                              }).toList(),
                              onChanged: (val) {
                                setState(() {
                                  _format = val!;
                                  _codec = _formats.firstWhere((f) => f['value'] == val)['codec']!;
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildSettingRow(
                            'Video Codec',
                            DropdownButtonFormField<String>(
                              value: _codec,
                              dropdownColor: const Color(0xFF0D141F),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0A1520),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: const [
                                DropdownMenuItem(value: 'h264', child: Text('H.264 (AVC)')),
                                DropdownMenuItem(value: 'h265', child: Text('H.265 (HEVC)')),
                                DropdownMenuItem(value: 'prores', child: Text('Apple ProRes')),
                                DropdownMenuItem(value: 'dnxhd', child: Text('DNxHD/DNxHR')),
                                DropdownMenuItem(value: 'vp9', child: Text('VP9 (WebM)')),
                                DropdownMenuItem(value: 'raw', child: Text('Uncompressed')),
                              ],
                              onChanged: (val) => setState(() => _codec = val!),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Resolution & Frame Rate Section
                    _buildSectionTitle('Resolution & Frame Rate'),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF15202F),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF1F3A5F)),
                      ),
                      child: Column(
                        children: [
                          _buildSettingRow(
                            'Resolution',
                            DropdownButtonFormField<int>(
                              value: _resolutionIndex,
                              dropdownColor: const Color(0xFF0D141F),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0A1520),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: _resolutions.asMap().entries.map((e) {
                                return DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value['label']),
                                );
                              }).toList(),
                              onChanged: (val) => setState(() => _resolutionIndex = val!),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildSettingRow(
                            'Frame Rate',
                            DropdownButtonFormField<int>(
                              value: _fpsIndex,
                              dropdownColor: const Color(0xFF0D141F),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0A1520),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: _fpsOptions.asMap().entries.map((e) {
                                return DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value['label']),
                                );
                              }).toList(),
                              onChanged: (val) => setState(() => _fpsIndex = val!),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Quality Settings Section
                    _buildSectionTitle('Quality Settings'),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF15202F),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF1F3A5F)),
                      ),
                      child: Column(
                        children: [
                          _buildSettingRow(
                            'Quality Preset',
                            DropdownButtonFormField<int>(
                              value: _qualityIndex,
                              dropdownColor: const Color(0xFF0D141F),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0A1520),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: _qualityPresets.asMap().entries.map((e) {
                                return DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value['label']!),
                                );
                              }).toList(),
                              onChanged: (val) => setState(() => _qualityIndex = val!),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildSettingRow(
                            'Video Bitrate',
                            DropdownButtonFormField<int>(
                              value: _bitrateIndex,
                              dropdownColor: const Color(0xFF0D141F),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0A1520),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: _bitrateOptions.asMap().entries.map((e) {
                                return DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value['label']!),
                                );
                              }).toList(),
                              onChanged: (val) => setState(() => _bitrateIndex = val!),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildSettingRow(
                            'Color Space',
                            DropdownButtonFormField<String>(
                              value: _colorSpace,
                              dropdownColor: const Color(0xFF0D141F),
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFF0A1520),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: _colorSpaces.map((c) {
                                return DropdownMenuItem(
                                  value: c['value'],
                                  child: Text(c['label']!),
                                );
                              }).toList(),
                              onChanged: (val) => setState(() => _colorSpace = val!),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            title: const Text('Use Hardware Encoding', 
                                style: TextStyle(fontSize: 12, color: Colors.white70)),
                            value: _useHardwareEncoding,
                            activeColor: const Color(0xFF147BFF),
                            onChanged: (val) => setState(() => _useHardwareEncoding = val),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Audio Settings Section
                    _buildSectionTitle('Audio Settings'),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF15202F),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF1F3A5F)),
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            title: const Text('Export Audio', 
                                style: TextStyle(fontSize: 12, color: Colors.white70)),
                            value: _exportAudio,
                            activeColor: const Color(0xFF147BFF),
                            onChanged: (val) => setState(() => _exportAudio = val),
                          ),
                          if (_exportAudio) ...[
                            const SizedBox(height: 8),
                            _buildSettingRow(
                              'Audio Bitrate',
                              DropdownButtonFormField<int>(
                                value: _audioBitrateIndex,
                                dropdownColor: const Color(0xFF0D141F),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: const Color(0xFF0A1520),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                items: _audioBitrateOptions.asMap().entries.map((e) {
                                  return DropdownMenuItem(
                                    value: e.key,
                                    child: Text(e.value['label']!),
                                  );
                                }).toList(),
                                onChanged: (val) => setState(() => _audioBitrateIndex = val!),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // Footer with estimated file size and actions
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1018),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
                border: Border(top: BorderSide(color: const Color(0xFF1F3A5F))),
              ),
              child: Row(
                children: [
                  if (_running || _finished) ...[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(
                            value: _progress,
                            backgroundColor: const Color(0xFF1B2737),
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF147BFF)),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _msg,
                            style: const TextStyle(fontSize: 11, color: Colors.white60),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    if (_running)
                      TextButton(
                        onPressed: _cancel,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                        ),
                        child: const Text('Cancel'),
                      ),
                  ] else ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Estimated Size:',
                          style: TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                        Text(
                          '~${_estimateFileSize()} MB',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF147BFF),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white70,
                      ),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _start,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF147BFF),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                      icon: const Icon(Icons.file_upload_rounded),
                      label: const Text('Export'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: Color(0xFF147BFF),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  String _estimateFileSize() {
    final durationSec = widget.project.timeline.durationUs / 1e6;
    final bitrateMbps = _targetBitrate / 1000;
    final audioBitrateMbps = _exportAudio ? (int.parse(_audioBitrateOptions[_audioBitrateIndex]['value']!.replaceAll('k', '')) / 1000) : 0;
    final totalMbps = bitrateMbps + audioBitrateMbps;
    final sizeMB = (durationSec * totalMbps) / 8;
    return sizeMB.round().toString();
  }
}
