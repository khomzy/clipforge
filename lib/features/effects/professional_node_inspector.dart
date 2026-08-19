import 'package:flutter/material.dart';
import 'node_model.dart';
import 'professional_nodes.dart';
import 'effect_presets.dart' as presets;

/// Professional Node Inspector Panel - Shows detailed controls for selected node
/// Matches DaVinci Resolve/Nuke/Natron inspector panels
class ProfessionalNodeInspector extends StatefulWidget {
  final EffectNode? selectedNode;
  final VoidCallback? onChanged;
  
  const ProfessionalNodeInspector({
    super.key,
    this.selectedNode,
    this.onChanged,
  });
  
  @override
  State<ProfessionalNodeInspector> createState() => _ProfessionalNodeInspectorState();
}

class _ProfessionalNodeInspectorState extends State<ProfessionalNodeInspector> 
    with SingleTickerProviderStateMixin {
  TabController? _tabController;
  bool _enabled = true;
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }
  
  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    final node = widget.selectedNode;
    
    if (node == null) {
      return Container(
        width: 320,
        color: const Color(0xFF0B1119),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.touch_app, size: 48, color: Colors.white24),
                const SizedBox(height: 16),
                Text(
                  'Select a node to edit its properties',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white38, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }
    
    final style = node is ProfessionalNode ? node.style : NodeStyle.forKind(node.kind);
    
    return Container(
      width: 320,
      color: const Color(0xFF0B1119),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [style.headerColor, style.headerColor.withOpacity(0.7)],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        node.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: style.textColor,
                        ),
                      ),
                      Text(
                        node.id,
                        style: TextStyle(
                          fontSize: 9,
                          color: style.textColor.withOpacity(0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                // Enable/Disable toggle
                Switch(
                  value: _enabled,
                  onChanged: (v) {
                    setState(() => _enabled = v);
                    widget.onChanged?.call();
                  },
                  activeColor: Colors.green,
                ),
              ],
            ),
          ),
          
          // Tabs
          TabBar(
            controller: _tabController,
            labelColor: style.headerColor,
            unselectedLabelColor: Colors.white54,
            indicatorColor: style.headerColor,
            tabs: const [
              Tab(text: 'Common', icon: Icon(Icons.settings, size: 16)),
              Tab(text: 'Color', icon: Icon(Icons.color_lens, size: 16)),
              Tab(text: 'Curves', icon: Icon(Icons.insights, size: 16)),
            ],
          ),
          
          // Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildCommonTab(node),
                _buildColorTab(node),
                _buildCurvesTab(node),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildCommonTab(EffectNode node) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Transform controls
        if (node.kind == NodeKind.transform) ...[
          _sectionTitle('Transform'),
          _sliderControl('Zoom', 'zoom', 0.1, 5.0, 1.0, decimals: 2),
          _sliderControl('Rotate', 'rotate', -180.0, 180.0, 0.0, suffix: '°'),
          _sliderControl('Position X', 'posX', -1920.0, 1920.0, 0.0),
          _sliderControl('Position Y', 'posY', -1080.0, 1080.0, 0.0),
          const Divider(height: 24),
        ],
        
        // Resize controls
        if (node.kind == NodeKind.resize) ...[
          _sectionTitle('Resize'),
          _resolutionControl(),
          _checkboxControl('Maintain Aspect Ratio', 'maintainAspect', true),
          const Divider(height: 24),
        ],
        
        // Crop/Roto controls
        if (node.kind == NodeKind.crop || node.kind == NodeKind.roto) ...[
          _sectionTitle(node.kind == NodeKind.roto ? 'Roto Shape' : 'Crop'),
          _sliderControl('Width', 'w', 16.0, 1920.0, 320.0),
          _sliderControl('Height', 'h', 16.0, 1080.0, 240.0),
          _sliderControl('X', 'x', 0.0, 3840.0, 0.0),
          _sliderControl('Y', 'y', 0.0, 2160.0, 0.0),
          if (node.kind == NodeKind.roto) ...[
            const SizedBox(height: 12),
            _buttonRow([
              ('Rectangle', Icons.rectangle),
              ('Ellipse', Icons.circle_outlined),
              ('Bezier', Icons.draw),
            ]),
          ],
          const Divider(height: 24),
        ],
        
        // Blur controls
        if (node.kind == NodeKind.blur) ...[
          _sectionTitle('Blur'),
          _sliderControl('Size', 'sigma', 0.0, 50.0, 4.0),
          _dropdownControl('Type', 'blurType', ['Gaussian', 'Box', 'Fast']),
          _checkboxControl('Directional', 'directional', false),
          if ((node.params['directional'] as bool?) ?? false) ...[
            _sliderControl('Angle', 'angle', 0.0, 360.0, 0.0, suffix: '°'),
            _sliderControl('Length', 'length', 0.0, 100.0, 10.0),
          ],
          const Divider(height: 24),
        ],
        
        // Merge controls
        if (node.kind == NodeKind.merge) ...[
          _sectionTitle('Merge'),
          _dropdownControl('Operation', 'mode', [
            'Over (Alpha)',
            'In',
            'Out',
            'Atop',
            'Xor',
            'Plus',
            'Multiply',
            'Screen',
            'Overlay',
          ]),
          _sliderControl('Opacity', 'opacity', 0.0, 1.0, 1.0),
          _sliderControl('Apply Channel', 'applyChannel', 0.0, 3.0, 0.0, 
            labels: ['RGBA', 'RGB', 'Alpha', 'Luma']),
          const Divider(height: 24),
        ],
        
        // Tracker controls
        if (node.kind == NodeKind.tracker) ...[
          _sectionTitle('Tracker'),
          _buttonRow([
            ('Track Forward', Icons.play_arrow),
            ('Track Backward', Icons.replay),
            ('Analyze', Icons.analytics),
          ]),
          const SizedBox(height: 12),
          _checkboxControl('Show Track Path', 'showPath', true),
          _checkboxControl('Stabilize', 'stabilize', false),
          _checkboxControl('Match Move', 'matchMove', false),
          const Divider(height: 24),
        ],
        
        // Generic effect controls
        _sectionTitle('Parameters'),
        ..._buildGenericControls(node),
      ],
    );
  }
  
  Widget _buildColorTab(EffectNode node) {
    if (node.kind != NodeKind.color && node.kind != NodeKind.contrast) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Color controls not available for this node type',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
        ),
      );
    }
    
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _sectionTitle('Primary Wheels'),
        ColorWheel(
          hue: (node.params['hue'] as num?)?.toDouble() ?? 0.0,
          saturation: (node.params['saturation'] as num?)?.toDouble() ?? 1.0,
          lightness: (node.params['lightness'] as num?)?.toDouble() ?? 0.5,
          onColorChanged: (color) {
            final hsl = HSLColor.fromColor(color);
            node.params['hue'] = hsl.hue;
            node.params['saturation'] = hsl.saturation;
            node.params['lightness'] = hsl.lightness;
            widget.onChanged?.call();
          },
        ),
        const SizedBox(height: 16),
        
        _sectionTitle('Offset'),
        _sliderControl('Brightness', 'brightness', -1.0, 1.0, 0.0),
        _sliderControl('Contrast', 'contrast', 0.0, 2.0, 1.0),
        _sliderControl('Saturation', 'saturation', 0.0, 3.0, 1.0),
        _sliderControl('Gamma', 'gamma', 0.1, 3.0, 1.0),
        _sliderControl('Gain', 'gain', 0.0, 2.0, 1.0),
        const Divider(height: 24),
        
        _sectionTitle('Shadow/Mid/Highlight'),
        _colorPicker('Shadows', 'shadowColor', const Color(0xFF000000)),
        _colorPicker('Midtones', 'midColor', const Color(0xFF808080)),
        _colorPicker('Highlights', 'highlightColor', const Color(0xFFFFFFFF)),
        const Divider(height: 24),
        
        _sectionTitle('Channel Selector'),
        _channelSelector(node),
      ],
    );
  }
  
  Widget _buildCurvesTab(EffectNode node) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _sectionTitle('Master Curve'),
        Center(
          child: CurvesEditor(
            points: [const Offset(0, 0), const Offset(1, 1)],
            label: 'Master',
            onChanged: (points) {
              node.params['masterCurve'] = points.map((p) => {'x': p.dx, 'y': p.dy}).toList();
              widget.onChanged?.call();
            },
          ),
        ),
        const SizedBox(height: 16),
        
        _sectionTitle('RGB Channels'),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _miniCurve('Red', Colors.red, node),
            _miniCurve('Green', Colors.green, node),
            _miniCurve('Blue', Colors.blue, node),
          ],
        ),
        const SizedBox(height: 16),
        
        _sectionTitle('Presets'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Placeholder presets - can be expanded later
            ActionChip(
              label: const Text('Film Look', style: TextStyle(fontSize: 10)),
              onPressed: () {
                node.params['lift'] = 0.1;
                node.params['gamma'] = 1.1;
                node.params['gain'] = 1.05;
                widget.onChanged?.call();
              },
            ),
            ActionChip(
              label: const Text('Vivid', style: TextStyle(fontSize: 10)),
              onPressed: () {
                node.params['saturation'] = 1.3;
                node.params['contrast'] = 1.1;
                widget.onChanged?.call();
              },
            ),
            ActionChip(
              label: const Text('Cool', style: TextStyle(fontSize: 10)),
              onPressed: () {
                node.params['temp'] = -10;
                node.params['tint'] = 5;
                widget.onChanged?.call();
              },
            ),
            ActionChip(
              label: const Text('Warm', style: TextStyle(fontSize: 10)),
              onPressed: () {
                node.params['temp'] = 15;
                node.params['tint'] = -5;
                widget.onChanged?.call();
              },
            ),
          ],
        ),
      ],
    );
  }
  
  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.white70,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
  
  Widget _sliderControl(String label, String key, double min, double max, 
      double def, {int decimals = 2, String? suffix, List<String>? labels}) {
    final value = (widget.selectedNode?.params[key] as num?)?.toDouble() ?? def;
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: const TextStyle(fontSize: 11, color: Colors.white60)),
          ),
          Expanded(
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: decimals == 0 ? null : 100,
              onChanged: (v) {
                widget.selectedNode?.params[key] = decimals == 0 ? v.round() : v;
                widget.onChanged?.call();
                setState(() {});
              },
            ),
          ),
          SizedBox(
            width: 50,
            child: Text(
              '${decimals == 0 ? value.round() : value.toStringAsFixed(decimals)}$suffix',
              style: const TextStyle(fontSize: 10, color: Colors.white54),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _checkboxControl(String label, String key, bool def) {
    final value = widget.selectedNode?.params[key] as bool? ?? def;
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.white60)),
          Checkbox(
            value: value,
            onChanged: (v) {
              widget.selectedNode?.params[key] = v ?? false;
              widget.onChanged?.call();
              setState(() {});
            },
          ),
        ],
      ),
    );
  }
  
  Widget _dropdownControl(String label, String key, List<String> options) {
    final value = (widget.selectedNode?.params[key] as num?)?.toInt() ?? 0;
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: const TextStyle(fontSize: 11, color: Colors.white60)),
          ),
          Expanded(
            child: DropdownButton<int>(
              value: value,
              isExpanded: true,
              dropdownColor: const Color(0xFF1A222E),
              style: const TextStyle(color: Colors.white, fontSize: 11),
              items: options.asMap().entries.map((e) {
                return DropdownMenuItem(
                  value: e.key,
                  child: Text(e.value),
                );
              }).toList(),
              onChanged: (v) {
                widget.selectedNode?.params[key] = v;
                widget.onChanged?.call();
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _colorPicker(String label, String key, Color def) {
    final valueInt = widget.selectedNode?.params[key] as int? ?? def.value;
    final value = Color(valueInt);
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.white60)),
          GestureDetector(
            onTap: () async {
              final color = await showDialog<Color>(
                context: context,
                builder: (ctx) => AlertDialog(
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Select Color', style: TextStyle(color: Colors.white, fontSize: 16)),
                        const SizedBox(height: 16),
                        GridView.builder(
                          shrinkWrap: true,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 6,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                          ),
                          itemCount: Colors.primaries.length,
                          itemBuilder: (ctx, i) => GestureDetector(
                            onTap: () => Navigator.pop(ctx, Colors.primaries[i]),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.primaries[i],
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: Colors.white24),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  backgroundColor: Colors.grey[900],
                ),
              );
              if (color != null) {
                widget.selectedNode?.params[key] = color.value;
                widget.onChanged?.call();
                setState(() {});
              }
            },
            child: Container(
              width: 40,
              height: 24,
              decoration: BoxDecoration(
                color: value,
                border: Border.all(color: Colors.white24),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _channelSelector(EffectNode node) {
    final channel = (node.params['channel'] as num?)?.toInt() ?? 0;
    
    return ToggleButtons(
      isSelected: [channel == 0, channel == 1, channel == 2, channel == 3],
      onPressed: (i) {
        node.params['channel'] = i;
        widget.onChanged?.call();
        setState(() {});
      },
      borderRadius: BorderRadius.circular(4),
      borderColor: Colors.white24,
      selectedBorderColor: const Color(0xFF2584FF),
      fillColor: const Color(0xFF2584FF).withOpacity(0.2),
      selectedColor: const Color(0xFF2584FF),
      color: Colors.white60,
      children: const [
        Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('RGBA')),
        Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('R')),
        Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('G')),
        Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('B')),
      ],
    );
  }
  
  Widget _buttonRow(List<(String, IconData)> buttons) {
    return Row(
      children: buttons.map((b) {
        return Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              // Handle button action
            },
            icon: Icon(b.$2, size: 16),
            label: Text(b.$1, style: const TextStyle(fontSize: 10)),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white70,
              side: const BorderSide(color: Colors.white24),
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
          ),
        );
      }).toList(),
    );
  }
  
  Widget _miniCurve(String label, Color color, EffectNode node) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 9, color: color)),
        const SizedBox(height: 4),
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white24),
            borderRadius: BorderRadius.circular(4),
          ),
          child: CustomPaint(
            painter: _MiniCurvePainter(color),
          ),
        ),
      ],
    );
  }
  
  Widget _resolutionControl() {
    final w = (widget.selectedNode?.params['w'] as num?)?.toDouble() ?? 1920.0;
    final h = (widget.selectedNode?.params['h'] as num?)?.toDouble() ?? 1080.0;
    
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Width',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
                controller: TextEditingController(text: w.round().toString()),
                onChanged: (v) {
                  widget.selectedNode?.params['w'] = double.tryParse(v) ?? w;
                  widget.onChanged?.call();
                },
              ),
            ),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 8)),
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Height',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
                controller: TextEditingController(text: h.round().toString()),
                onChanged: (v) {
                  widget.selectedNode?.params['h'] = double.tryParse(v) ?? h;
                  widget.onChanged?.call();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _resolutionPreset('HD', 1280, 720),
            _resolutionPreset('FHD', 1920, 1080),
            _resolutionPreset('UHD', 3840, 2160),
            _resolutionPreset('4K DCI', 4096, 2160),
          ],
        ),
      ],
    );
  }
  
  Widget _resolutionPreset(String label, double w, double h) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 10)),
      onPressed: () {
        widget.selectedNode?.params['w'] = w;
        widget.selectedNode?.params['h'] = h;
        widget.onChanged?.call();
        setState(() {});
      },
    );
  }
  
  List<Widget> _buildGenericControls(EffectNode node) {
    final widgets = <Widget>[];
    
    for (final entry in node.params.entries) {
      if (['hue', 'saturation', 'lightness', 'brightness', 'contrast', 
           'gamma', 'gain', 'channel', 'masterCurve'].contains(entry.key)) {
        continue;
      }
      
      if (entry.value is num) {
        widgets.add(_sliderControl(
          entry.key,
          entry.key,
          0.0,
          100.0,
          (entry.value as num).toDouble(),
        ));
      } else if (entry.value is String) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextField(
            decoration: InputDecoration(
              labelText: entry.key,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            ),
            controller: TextEditingController(text: entry.value as String),
            onChanged: (v) {
              node.params[entry.key] = v;
              widget.onChanged?.call();
            },
          ),
        ));
      }
    }
    
    return widgets;
  }
}

class _MiniCurvePainter extends CustomPainter {
  final Color color;
  
  _MiniCurvePainter(this.color);
  
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    path.moveTo(0, size.height);
    path.quadraticBezierTo(size.width / 2, size.height / 2, size.width, 0);
    
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
  }
  
  @override
  bool shouldRepaint(covariant _MiniCurvePainter oldDelegate) => false;
}
