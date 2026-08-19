import 'package:flutter/material.dart';

import 'core/engine/clipforge_engine.dart';
import 'core/engine/native/native_bridge.dart';
import 'core/projects/project_repository.dart';
import 'ui/desktop/home/home_screen.dart';

void main() {
  runApp(const ClipForgeApp());
}

class ClipForgeApp extends StatelessWidget {
  const ClipForgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = ProjectRepository();
    final engine = ClipForgeEngineImpl(NativeBridge(), repository);

    return MaterialApp(
      title: 'ClipForge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF070C13),
        colorScheme: const ColorScheme.dark(primary: Color(0xFF147BFF)),
      ),
      home: DesktopHomeScreen(engine: engine),
    );
  }
}
