import 'dart:math' as math;
import 'package:flutter/gestures.dart' show PointerSignalEvent, PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../editor/editor_bus.dart';
import 'node_model.dart';
import 'professional_nodes.dart';

const double _nodeW = 180;
const double _nodeH = 80;
const double _portSize = 14;

class ProfessionalNodeGraphPanel extends StatefulWidget {
  final VoidCallback? onSelectionChanged;

  const ProfessionalNodeGraphPanel({super.key, this.onSelectionChanged});

  @override
  State<ProfessionalNodeGraphPanel> createState() => _ProfessionalNodeGraphPanelState();
}

class _ProfessionalNodeGraphPanelState extends State<ProfessionalNodeGraphPanel> {
  String? _pendingFrom;
  Offset? _cursor;
  bool _wireDrag = false;
  bool _panning = false;
  double _zoom = 1.0;
  Offset _pan = Offset.zero;
  String? _hoverNodeId;
  
  NodeGraph get _graph => GraphStore.graph;

  void _apply() {
    EditorBus.publishFilters(buildFilterDesc(_graph));
    setState(() {});
  }

  Offset _outPort(EffectNode n) {
    final style = n is ProfessionalNode ? n.style : NodeStyle.forKind(n.kind);
    return Offset(
      n.x * _zoom + _pan.dx + _nodeW,
      n.y * _zoom + _pan.dy + style.headerHeight / 2 + 10,
    );
  }

  List<Offset> _inPorts(EffectNode n) {
    if (n.kind == NodeKind.source) return [];
    final style = n is ProfessionalNode ? n.style : NodeStyle.forKind(n.kind);
    final baseY = n.y * _zoom + _pan.dy + style.headerHeight / 2 + 10;
    
    if (n.kind == NodeKind.merge) {
      return [
        Offset(n.x * _zoom + _pan.dx, baseY - 15),
        Offset(n.x * _zoom + _pan.dx, baseY + 15),
        Offset(n.x * _zoom + _pan.dx + _nodeW / 2, n.y * _zoom + _pan.dy),
      ];
    }
    return [Offset(n.x * _zoom + _pan.dx, baseY)];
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
                child: Text(
                  k.name,
                  style: const TextStyle(fontSize: 12),
                ),
              ))
          .toList(),
    ).then((name) {
      if (name == null) return;
      final kind = NodeKind.values.firstWhere((k) => k.name == name);
      setState(() {
        // Create professional node
        final id = '${kind.name}_${DateTime.now().microsecondsSinceEpoch}';
        _graph.nodes.add(ProfessionalNode(
          id,
          kind,
          graphPos.dx,
          graphPos.dy,
          NodeGraph.defaultsFor(kind),
        ));
      });
      _apply();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 600,
      color: const Color(0xFF0B1119),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                const Text('Node Graph',
                    style: TextStyle(
                        fontSize: 14, 
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.refresh, size: 16),
                  tooltip: 'Reset Graph',
                  onPressed: () {
                    setState(() {
                      _graph.nodes.clear();
                      _graph.edges.clear();
                      _graph.nodes.add(EffectNode('src', NodeKind.source, 40, 160, {}));
                      _graph.nodes.add(EffectNode('out', NodeKind.output, 520, 160, {}));
                      _graph.edges.add(EffectEdge('src', 'out'));
                      GraphStore.selectedId = null;
                    });
                    _apply();
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.zoom_in, size: 16),
                  onPressed: () => setState(() => _zoom = (_zoom * 1.2).clamp(0.5, 2.0)),
                ),
                IconButton(
                  icon: const Icon(Icons.zoom_out, size: 16),
                  onPressed: () => setState(() => _zoom = (_zoom / 1.2).clamp(0.5, 2.0)),
                ),
              ],
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _pendingFrom = null;
                _cursor = null;
                _hoverNodeId = null;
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

  Widget _portDot(Offset canvasPos, Color color, {
    VoidCallback? onTap,
    void Function(DragStartDetails)? onPanStart,
    void Function(DragUpdateDetails)? onPanUpdate,
    void Function(DragEndDetails)? onPanEnd,
    String? label,
  }) {
    return Positioned(
      left: canvasPos.dx - _portSize / 2,
      top: canvasPos.dy - _portSize / 2,
      child: GestureDetector(
        onTap: onTap,
        onPanStart: onPanStart,
        onPanUpdate: onPanUpdate,
        onPanEnd: onPanEnd,
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: _portSize,
                height: _portSize,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.5),
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              if (label != null)
                Text(
                  label,
                  style: const TextStyle(fontSize: 8, color: Colors.white54),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNode(EffectNode n) {
    final selected = n.id == GraphStore.selectedId;
    final isHovered = _hoverNodeId == n.id;
    final style = n is ProfessionalNode ? n.style : NodeStyle.forKind(n.kind);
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
        onTap: () {
          setState(() => GraphStore.selectedId = n.id);
          widget.onSelectionChanged?.call();
        },
        onSecondaryTap: () {
          _showNodeContextMenu(n);
        },
        child: MouseRegion(
          onEnter: (_) => setState(() => _hoverNodeId = n.id),
          onExit: (_) => setState(() => _hoverNodeId = null),
          cursor: SystemMouseCursors.move,
          child: Container(
            decoration: BoxDecoration(
              color: style.bodyColor,
              borderRadius: BorderRadius.circular(style.cornerRadius),
              border: Border.all(
                color: selected
                    ? style.selectedBorderColor
                    : (isHovered ? style.borderColor : style.borderColor),
                width: selected ? 2.5 : style.borderWidth,
              ),
              boxShadow: [
                if (selected || isHovered)
                  BoxShadow(
                    color: style.headerColor.withOpacity(0.3),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Header
                Positioned(
                  left: 0, right: 0, top: 0, height: style.headerHeight,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          style.headerColor,
                          style.headerColor.withOpacity(0.7),
                        ],
                      ),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(style.cornerRadius),
                      ),
                    ),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.only(left: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            n.title,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: style.textColor,
                              letterSpacing: 0.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // Preview toggle
                        if (n is ProfessionalNode)
                          IconButton(
                            icon: Icon(
                              n.showPreview 
                                ? Icons.visibility 
                                : Icons.visibility_off,
                              size: 14,
                              color: Colors.white70,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () {
                              setState(() => n.showPreview = !n.showPreview);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                // Input ports
                for (var i = 0; i < _inPorts(n).length; i++)
                  _portDot(
                    _inPorts(n)[i] - _origin(n),
                    style.portColor,
                    label: isMerge ? (i == 0 ? 'FG' : i == 1 ? 'BG' : 'M') : null,
                    onTap: () {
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
                    },
                  ),
                // Output port
                if (n.kind != NodeKind.output)
                  _portDot(
                    _outPort(n) - _origin(n),
                    _pendingFrom == n.id
                        ? const Color(0xFFFFD54F)
                        : style.portColor,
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
                // Merge node extra labels
                if (isMerge) ...[
                  Positioned(
                    left: -20,
                    top: _nodeH / 2 - 20,
                    child: Text('A',
                        style: TextStyle(
                          fontSize: 9, 
                          color: style.textColor.withOpacity(0.7),
                        )),
                  ),
                  Positioned(
                    left: -20,
                    top: _nodeH / 2 - 5,
                    child: Text('B',
                        style: TextStyle(
                          fontSize: 9, 
                          color: style.textColor.withOpacity(0.7),
                        )),
                  ),
                  Positioned(
                    left: _nodeW / 2 - 10,
                    top: -12,
                    child: Text('Mask',
                        style: TextStyle(
                          fontSize: 8, 
                          color: style.textColor.withOpacity(0.7),
                        )),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showNodeContextMenu(EffectNode n) {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromSize(
        Offset(n.x * _zoom + _pan.dx + _nodeW / 2, n.y * _zoom + _pan.dy + _nodeH / 2) & Size.zero,
        MediaQuery.of(context).size,
      ),
      items: [
        const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
        const PopupMenuItem(value: 'disable', child: Text('Disable')),
        const PopupMenuItem(value: 'color', child: Text('Change Color')),
        const PopupMenuItem(value: 'note', child: Text('Add Note')),
        const PopupMenuItem(
          value: 'delete', 
          child: Text('Delete', style: TextStyle(color: Colors.red)),
        ),
      ],
    ).then((value) {
      if (value == null) return;
      switch (value) {
        case 'delete':
          setState(() {
            _graph.nodes.remove(n);
            _graph.edges.removeWhere((e) => e.from == n.id || e.to == n.id);
            if (GraphStore.selectedId == n.id) GraphStore.selectedId = null;
          });
          _apply();
          break;
        case 'duplicate':
          setState(() {
            final newId = '${n.kind.name}_copy_${DateTime.now().millisecondsSinceEpoch}';
            _graph.nodes.add(EffectNode(newId, n.kind, n.x + 30, n.y + 30, Map.from(n.params)));
          });
          _apply();
          break;
      }
    });
  }
}

class _WirePainter extends CustomPainter {
  final _ProfessionalNodeGraphPanelState st;
  _WirePainter(this.st);

  @override
  void paint(Canvas canvas, Size size) {
    // Draw grid dots
    final dot = Paint()..color = const Color(0xFF1B2532);
    const spacing = 24.0;
    final ox = st._pan.dx % spacing;
    final oy = st._pan.dy % spacing;
    for (double x = ox; x < size.width; x += spacing) {
      for (double y = oy; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1, dot);
      }
    }
    
    // Draw wires
    final wire = Paint()
      ..color = const Color(0xFF7FB4FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    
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
      
      // Draw animated flow particles
      final particlePaint = Paint()
        ..color = Colors.white.withOpacity(0.6)
        ..strokeWidth = 1.5;
      final time = DateTime.now().millisecond / 1000.0;
      for (var i = 0; i < 3; i++) {
        final t = (time + i / 3) % 1.0;
        final px = _cubic(p1.dx, p1.dx + dx, p2.dx - dx, p2.dx, t);
        final py = _cubic(p1.dy, p1.dy, p2.dy, p2.dy, t);
        canvas.drawCircle(px, py, 2, particlePaint);
      }
    }
    
    // Draw active wire being dragged
    if (st._pendingFrom != null && st._cursor != null) {
      final a = st._graph.nodeById(st._pendingFrom);
      if (a != null) {
        final p1 = st._outPort(a);
        final dashed = Paint()
          ..color = const Color(0xFFFFD54F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round;
        final dx = math.max(40, (st._cursor!.dx - p1.dx).abs() / 2);
        final path = Path()
          ..moveTo(p1.dx, p1.dy)
          ..cubicTo(p1.dx + dx, p1.dy, st._cursor!.dx - dx, st._cursor!.dy,
              st._cursor!.dx, st._cursor!.dy);
        canvas.drawPath(path, dashed);
      }
    }
  }
  
  double _cubic(double a, double b, double c, double d, double t) {
    final u = 1 - t;
    return u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d;
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
