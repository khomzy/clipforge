import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerSignalEvent, PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../editor/editor_bus.dart';
import 'node_model.dart';

const double _nodeW = 150;
const double _nodeH = 64;

class NodeGraphPanel extends StatefulWidget {
  final String? selectedClipId;
  final VoidCallback? onSelectionChanged;

  const NodeGraphPanel({
    super.key, 
    this.selectedClipId,
    this.onSelectionChanged,
  });

  @override
  State<NodeGraphPanel> createState() => _NodeGraphPanelState();
}

class _NodeGraphPanelState extends State<NodeGraphPanel> {
  String? _pendingFrom;
  Offset? _cursor;
  bool _wireDrag = false;
  bool _panning = false;
  double _zoom = 1.0;
  Offset _pan = Offset.zero;

  NodeGraph get _graph => GraphStore.graph;

  void _apply() {
    EditorBus.publishFilters(buildFilterDesc(_graph));
    setState(() {});
  }

  Offset _outPort(EffectNode n) => n.kind == NodeKind.merge
      ? Offset(n.x * _zoom + _pan.dx + _nodeW / 2,
          n.y * _zoom + _pan.dy + _nodeH)
      : Offset(n.x * _zoom + _pan.dx + _nodeW,
          n.y * _zoom + _pan.dy + _nodeH / 2);

  List<Offset> _inPorts(EffectNode n) {
    if (n.kind == NodeKind.source) return [];
    final left =
        Offset(n.x * _zoom + _pan.dx, n.y * _zoom + _pan.dy + _nodeH / 2);
    if (n.kind == NodeKind.merge) {
      return [
        left,
        Offset(n.x * _zoom + _pan.dx + _nodeW,
            n.y * _zoom + _pan.dy + _nodeH / 2),
        Offset(n.x * _zoom + _pan.dx + _nodeW / 2, n.y * _zoom + _pan.dy),
      ];
    }
    return [left];
  }

  Offset _nearestIn(EffectNode n, Offset from) {
    final ps = _inPorts(n);
    if (ps.isEmpty) return Offset.zero;
    Offset best = ps.first;
    double bd = double.infinity;
    for (final p in ps) {
      final d = (p - from).distance;
      if (d < bd) {
        bd = d;
        best = p;
      }
    }
    return best;
  }

  double _cubic(double a, double b, double c, double d, double t) {
    final u = 1 - t;
    return u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d;
  }

  EffectEdge? _edgeAt(Offset p) {
    for (final e in _graph.edges) {
      final a = _graph.nodeById(e.from);
      final b = _graph.nodeById(e.to);
      if (a == null || b == null) continue;
      final p1 = _outPort(a);
      final p2 = _nearestIn(b, p1);
      final dx = math.max(40, (p2.dx - p1.dx).abs() / 2);
      for (int i = 0; i <= 20; i++) {
        final t = i / 20;
        final pt = Offset(
            _cubic(p1.dx, p1.dx + dx, p2.dx - dx, p2.dx, t),
            _cubic(p1.dy, p1.dy, p2.dy, p2.dy, t));
        if ((pt - p).distance < 12) return e;
      }
    }
    return null;
  }

  void _dropWire(Offset p) {
    if (_pendingFrom == null) return;
    for (final n in _graph.nodes) {
      if (n.id == _pendingFrom) continue;
      final center = Offset(n.x * _zoom + _pan.dx + _nodeW / 2,
          n.y * _zoom + _pan.dy + _nodeH / 2);
      final nearPort = _inPorts(n).any((ip) => (ip - p).distance < 60);
      if (nearPort || (center - p).distance < 70) {
        setState(() {
          _graph.edges.removeWhere(
              (e) => e.to == n.id || e.from == _pendingFrom);
          _graph.edges.add(EffectEdge(_pendingFrom!, n.id));
        });
        _apply();
        return;
      }
    }
    setState(() {});
  }

  void _tryAutoConnect(EffectNode dragged) {
    final c = Offset(dragged.x * _zoom + _pan.dx + _nodeW / 2,
        dragged.y * _zoom + _pan.dy + _nodeH / 2);
    for (final e in List.of(_graph.edges)) {
      final a = _graph.nodeById(e.from);
      final b = _graph.nodeById(e.to);
      if (a == null || b == null || a.id == dragged.id || b.id == dragged.id) {
        continue;
      }
      final p1 = _outPort(a);
      final p2 = _nearestIn(b, p1);
      final dx = math.max(40, (p2.dx - p1.dx).abs() / 2);
      for (int i = 1; i < 20; i++) {
        final t = i / 20;
        final pt = Offset(
            _cubic(p1.dx, p1.dx + dx, p2.dx - dx, p2.dx, t),
            _cubic(p1.dy, p1.dy, p2.dy, p2.dy, t));
        if ((pt - c).distance < 30) {
          setState(() {
            _graph.edges.remove(e);
            _graph.edges.removeWhere(
                (e2) => e2.to == dragged.id || e2.from == dragged.id);
            _graph.edges.add(EffectEdge(e.from, dragged.id));
            _graph.edges.add(EffectEdge(dragged.id, e.to));
          });
          _apply();
          return;
        }
      }
    }
    for (final n in _graph.nodes) {
      if (n.id == dragged.id) continue;
      if ((_outPort(n) - c).distance < 60) {
        setState(() {
          _graph.edges.removeWhere((e2) => e2.to == dragged.id);
          _graph.edges.add(EffectEdge(n.id, dragged.id));
        });
        _apply();
        return;
      }
      if (_inPorts(n).any((ip) => (ip - c).distance < 60)) {
        setState(() {
          _graph.edges.removeWhere((e2) => e2.from == dragged.id);
          _graph.edges.add(EffectEdge(dragged.id, n.id));
        });
        _apply();
        return;
      }
    }
  }

  void _showAddMenu(Offset localPos) {
    final graphPos = (localPos - _pan) / _zoom;
    final kinds = NodeKind.values
        .where((k) => k != NodeKind.source && k != NodeKind.output)
        .toList();
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
          localPos.dx, localPos.dy, localPos.dx + 1, localPos.dy + 1),
      items: kinds
          .map((k) => PopupMenuItem(
                value: k.name,
                enabled: true,
                child: Text(
                  k.name,
                  style: const TextStyle(fontSize: 12),
                ),
              ))
          .toList(),
    ).then((name) {
      if (name == null) return;
      final kind = NodeKind.values.firstWhere((k) => k.name == name);
      setState(() => _graph.addNode(kind, graphPos.dx, graphPos.dy));
      _apply();
    });
  }

  Color _colorFor(NodeKind k) {
    switch (k) {
      case NodeKind.source:
        return const Color(0xFF2E7D32);
      case NodeKind.output:
        return const Color(0xFFB71C1C);
      case NodeKind.transform:
      case NodeKind.resize:
        return const Color(0xFFE65100);
      case NodeKind.crop:
      case NodeKind.roto:
        return const Color(0xFF8D6E63);
      case NodeKind.color:
      case NodeKind.contrast:
        return const Color(0xFF6A1B9A);
      case NodeKind.text:
        return const Color(0xFF00838F);
      case NodeKind.blur:
        return const Color(0xFF1565C0);
      case NodeKind.mirror:
        return const Color(0xFF5C6BC0);
      case NodeKind.rain:
        return const Color(0xFF1976D2);
      case NodeKind.snow:
        return const Color(0xFF90A4AE);
      case NodeKind.flare:
        return const Color(0xFFF9A825);
      case NodeKind.merge:
        return const Color(0xFF7B1FA2);
      case NodeKind.range:
      case NodeKind.chromaKey:
      case NodeKind.lumaKey:
        return const Color(0xFF00695C);
      case NodeKind.glow:
      case NodeKind.vignette:
      case NodeKind.sharpen:
        return const Color(0xFFAD1457);
      case NodeKind.timeRemap:
        return const Color(0xFF6A1B9A);
      case NodeKind.noise:
      case NodeKind.sepia:
      case NodeKind.pixelate:
        return const Color(0xFF5D4037);
      default:
        return const Color(0xFF455A64);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 520,
      color: const Color(0xFF0B1119),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                const Text('Effects — Node Graph',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton(
                    onPressed: () {
                      setState(() {
                        _graph.nodes.clear();
                        _graph.edges.clear();
                        _graph.nodes.add(
                            EffectNode('src', NodeKind.source, 40, 160, {}));
                        _graph.nodes.add(
                            EffectNode('out', NodeKind.output, 520, 160, {}));
                        _graph.edges.add(EffectEdge('src', 'out'));
                        GraphStore.selectedId = null;
                      });
                      _apply();
                    },
                    child: const Text('Reset', style: TextStyle(fontSize: 12))),
              ],
            ),
          ),
          const Text(
              'Drag wire to break & re-plug • Drag from a green out-port • Shift-drop on wire: insert • Click node: Inspector',
              style: TextStyle(fontSize: 10, color: Colors.white38)),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _pendingFrom = null;
                _cursor = null;
              }),
              onDoubleTapDown: (d) => _showAddMenu(d.localPosition),
              onPanStart: (d) {
                final e = _edgeAt(d.localPosition);
                if (e != null) {
                  setState(() {
                    _wireDrag = true;
                    _pendingFrom = e.from;
                    _cursor = d.localPosition;
                    _graph.edges.remove(e);
                  });
                  _apply();
                } else {
                  _panning = true;
                }
              },
              onPanUpdate: (d) {
                if (_wireDrag) {
                  setState(() => _cursor = d.localPosition);
                } else if (_panning) {
                  setState(() => _pan += d.delta);
                }
              },
              onPanEnd: (d) {
                if (_wireDrag) {
                  _dropWire(d.localPosition);
                  _wireDrag = false;
                  _pendingFrom = null;
                  _cursor = null;
                }
                _panning = false;
              },
              child: Listener(
                onPointerSignal: (PointerSignalEvent e) {
                  if (e is PointerScrollEvent && e.scrollDelta.dy != 0) {
                    setState(() {
                      _zoom = (_zoom * (e.scrollDelta.dy < 0 ? 1.1 : 0.9))
                          .clamp(0.5, 2.0);
                    });
                  }
                },
                child: ClipRect(
                  child: CustomPaint(
                    painter: _WirePainter(this),
                    child: SizedBox.expand(
                      child: Stack(
                        children: [
                          for (final n in _graph.nodes) _buildNode(n),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Offset _origin(EffectNode n) =>
      Offset(n.x * _zoom + _pan.dx, n.y * _zoom + _pan.dy);

  Widget _portDot(Offset canvasPos, Color color,
      {VoidCallback? onTap,
      void Function(DragStartDetails)? onPanStart,
      void Function(DragUpdateDetails)? onPanUpdate,
      void Function(DragEndDetails)? onPanEnd}) {
    return Positioned(
      left: canvasPos.dx - 8,
      top: canvasPos.dy - 8,
      child: GestureDetector(
        onTap: onTap,
        onPanStart: onPanStart,
        onPanUpdate: onPanUpdate,
        onPanEnd: onPanEnd,
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.black),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNode(EffectNode n) {
    final selected = n.id == GraphStore.selectedId;
    final isMerge = n.kind == NodeKind.merge;
    return Positioned(
      left: n.x * _zoom + _pan.dx,
      top: n.y * _zoom + _pan.dy,
      width: _nodeW,
      height: _nodeH,
      child: GestureDetector(
        onPanUpdate: (d) => setState(() {
          n.x += d.delta.dx / _zoom;
          n.y += d.delta.dy / _zoom;
        }),
        onPanEnd: (_) {
          if (HardwareKeyboard.instance.isShiftPressed) _tryAutoConnect(n);
        },
        onTap: () {
          setState(() => GraphStore.selectedId = n.id);
          widget.onSelectionChanged?.call();
        },
        onSecondaryTap: () {
          setState(() {
            _graph.nodes.remove(n);
            _graph.edges.removeWhere((e) => e.from == n.id || e.to == n.id);
            if (GraphStore.selectedId == n.id) GraphStore.selectedId = null;
          });
          _apply();
        },
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1A222E),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: selected
                    ? const Color(0xFF2584FF)
                    : const Color(0xFF2A3648),
                width: selected ? 2 : 1),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0, right: 0, top: 0, height: 24,
                child: Container(
                  decoration: BoxDecoration(
                    color: _colorFor(n.kind),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(8)),
                  ),
                  alignment: Alignment.center,
                  child: Text(n.title,
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
              // in ports
              for (final ip in _inPorts(n))
                _portDot(ip - _origin(n), const Color(0xFF9CCC65), onTap: () {
                  if (_pendingFrom != null && _pendingFrom != n.id) {
                    setState(() {
                      _graph.edges.removeWhere(
                          (e) => e.to == n.id || e.from == _pendingFrom);
                      _graph.edges.add(EffectEdge(_pendingFrom!, n.id));
                      _pendingFrom = null;
                      _cursor = null;
                    });
                    _apply();
                  }
                }),
              // out port (drag to create a wire)
              if (n.kind != NodeKind.output)
                _portDot(
                  _outPort(n) - _origin(n),
                  _pendingFrom == n.id
                      ? const Color(0xFFFFD54F)
                      : const Color(0xFF9CCC65),
                  onTap: () {
                    setState(() {
                      _pendingFrom = n.id;
                      _cursor = null;
                    });
                  },
                  onPanStart: (d) {
                    setState(() {
                      _wireDrag = true;
                      _pendingFrom = n.id;
                      _cursor = _outPort(n);
                    });
                  },
                  onPanUpdate: (d) {
                    setState(() => _cursor =
                        (_cursor ?? _outPort(n)) + d.delta);
                  },
                  onPanEnd: (d) {
                    if (_wireDrag) {
                      _dropWire(_cursor ?? _outPort(n));
                      _wireDrag = false;
                      _pendingFrom = null;
                      _cursor = null;
                    }
                  },
                ),
              if (isMerge) ...[
                Positioned(
                    left: -18,
                    top: _nodeH / 2 - 7,
                    child: const Text('A',
                        style:
                            TextStyle(fontSize: 9, color: Colors.white54))),
                Positioned(
                    right: -18,
                    top: _nodeH / 2 - 7,
                    child: const Text('B',
                        style:
                            TextStyle(fontSize: 9, color: Colors.white54))),
                Positioned(
                    left: _nodeW / 2 + 10,
                    top: -6,
                    child: const Text('Mask',
                        style:
                            TextStyle(fontSize: 9, color: Colors.white54))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WirePainter extends CustomPainter {
  final _NodeGraphPanelState st;
  _WirePainter(this.st);

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = const Color(0xFF1B2532);
    const spacing = 24.0;
    final ox = st._pan.dx % spacing;
    final oy = st._pan.dy % spacing;
    for (double x = ox; x < size.width; x += spacing) {
      for (double y = oy; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1, dot);
      }
    }
    final wire = Paint()
      ..color = const Color(0xFF7FB4FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final e in st._graph.edges) {
      final a = st._graph.nodeById(e.from);
      final b = st._graph.nodeById(e.to);
      if (a == null || b == null) continue;
      final p1 = st._outPort(a);
      final p2 = st._nearestIn(b, p1);
      final dx = math.max(40, (p2.dx - p1.dx).abs() / 2);
      final path = Path()
        ..moveTo(p1.dx, p1.dy)
        ..cubicTo(p1.dx + dx, p1.dy, p2.dx - dx, p2.dy, p2.dx, p2.dy);
      canvas.drawPath(path, wire);
    }
    if (st._pendingFrom != null && st._cursor != null) {
      final a = st._graph.nodeById(st._pendingFrom);
      if (a != null) {
        final p1 = st._outPort(a);
        final dashed = Paint()
          ..color = const Color(0xFFFFD54F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        final dx = math.max(40, (st._cursor!.dx - p1.dx).abs() / 2);
        final path = Path()
          ..moveTo(p1.dx, p1.dy)
          ..cubicTo(p1.dx + dx, p1.dy, st._cursor!.dx - dx, st._cursor!.dy,
              st._cursor!.dx, st._cursor!.dy);
        canvas.drawPath(path, dashed);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
