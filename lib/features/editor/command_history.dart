import '../../core/models/project.dart';

abstract class EditorCommand {
  String get label;
  void execute();
  void undo();
}

/// Snapshot-based timeline command: bulletproof undo/redo for MVP.
class TimelineEditCommand implements EditorCommand {
  @override
  final String label;
  final ClipForgeProject project;
  final Map<String, dynamic> before;
  final Map<String, dynamic> after;

  TimelineEditCommand(this.label, this.project, this.before, this.after);

  @override
  void execute() {
    project.timeline = Timeline.fromJson(after);
  }

  @override
  void undo() {
    project.timeline = Timeline.fromJson(before);
  }
}

class CommandHistory {
  final List<EditorCommand> _undoStack = [];
  final List<EditorCommand> _redoStack = [];

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  void execute(EditorCommand command) {
    command.execute();
    _undoStack.add(command);
    _redoStack.clear();
  }

  void undo() {
    if (!canUndo) return;
    final c = _undoStack.removeLast();
    c.undo();
    _redoStack.add(c);
  }

  void redo() {
    if (!canRedo) return;
    final c = _redoStack.removeLast();
    c.execute();
    _undoStack.add(c);
  }
}
