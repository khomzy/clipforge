import 'dart:async';
import 'dart:ffi';

import 'package:flutter/material.dart';

import '../../core/engine/native/native_bridge.dart';
import '../../core/engine/native/native_bridge_export.dart';
import '../../core/models/project.dart';
import 'export_service.dart';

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

  String get _outPath => '${widget.project.projectPath}/Export.mp4';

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
        widget.project.canvas.width,
        widget.project.canvas.height,
        widget.project.canvas.fps.round(),
        8000,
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF0D141F),
      title: const Text('Export Project',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Output: $_outPath\n'
              '${widget.project.canvas.width}x${widget.project.canvas.height} '
              '@ ${widget.project.canvas.fps.toStringAsFixed(0)}fps • H.264/AAC',
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: _progress,
              backgroundColor: const Color(0xFF1B2737),
            ),
            const SizedBox(height: 10),
            Text(_msg,
                style: const TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
      ),
      actions: [
        if (_running)
          TextButton(onPressed: _cancel, child: const Text('Cancel'))
        else
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close')),
        if (!_running)
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.upload_rounded),
            label: Text(_finished ? 'Export Again' : 'Export'),
          ),
      ],
    );
  }
}
