import 'package:flutter/material.dart';
import 'dart:math' as math;

/// CapCut-style Sticker System
class StickerPanel extends StatefulWidget {
  final Function(String stickerId, String type, Map<String, dynamic> data)? onStickerAdded;
  final Function(String stickerId)? onStickerSelected;

  const StickerPanel({
    super.key,
    this.onStickerAdded,
    this.onStickerSelected,
  });

  @override
  State<StickerPanel> createState() => _StickerPanelState();
}

class _StickerPanelState extends State<StickerPanel> {
  String _selectedCategory = 'trending';
  final TextEditingController _searchController = TextEditingController();

  final List<Map<String, dynamic>> _stickerCategories = [
    {'id': 'trending', 'name': 'Trending', 'icon': Icons.local_fire_department},
    {'id': 'emojis', 'name': 'Emojis', 'icon': Icons.emoji_emotions},
    {'id': 'arrows', 'name': 'Arrows', 'icon': Icons.arrow_right_alt},
    {'id': 'shapes', 'name': 'Shapes', 'icon': Icons.circle},
    {'id': 'social', 'name': 'Social', 'icon': Icons.share},
    {'id': 'effects', 'name': 'Effects', 'icon': Icons.auto_awesome},
    {'id': 'animals', 'name': 'Animals', 'icon': Icons.pets},
    {'id': 'food', 'name': 'Food', 'icon': Icons.fastfood},
  ];

  final Map<String, List<Map<String, dynamic>>> _stickerData = {
    'trending': [
      {'id': 'trend_1', 'type': 'emoji', 'data': {'emoji': '🔥', 'scale': 1.5}},
      {'id': 'trend_2', 'type': 'emoji', 'data': {'emoji': '❤️', 'scale': 1.5}},
      {'id': 'trend_3', 'type': 'emoji', 'data': {'emoji': '✨', 'scale': 1.5}},
      {'id': 'trend_4', 'type': 'badge', 'data': {'text': 'NEW', 'color': Colors.red}},
      {'id': 'trend_5', 'type': 'badge', 'data': {'text': 'SALE', 'color': Colors.orange}},
      {'id': 'trend_6', 'type': 'effect', 'data': {'type': 'sparkle'}},
    ],
    'emojis': [
      {'id': 'emoji_1', 'type': 'emoji', 'data': {'emoji': '😀', 'scale': 1.0}},
      {'id': 'emoji_2', 'type': 'emoji', 'data': {'emoji': '😎', 'scale': 1.0}},
      {'id': 'emoji_3', 'type': 'emoji', 'data': {'emoji': '😍', 'scale': 1.0}},
      {'id': 'emoji_4', 'type': 'emoji', 'data': {'emoji': '🤔', 'scale': 1.0}},
      {'id': 'emoji_5', 'type': 'emoji', 'data': {'emoji': '😂', 'scale': 1.0}},
      {'id': 'emoji_6', 'type': 'emoji', 'data': {'emoji': '👍', 'scale': 1.0}},
      {'id': 'emoji_7', 'type': 'emoji', 'data': {'emoji': '🎉', 'scale': 1.0}},
      {'id': 'emoji_8', 'type': 'emoji', 'data': {'emoji': '💯', 'scale': 1.0}},
    ],
    'arrows': [
      {'id': 'arrow_1', 'type': 'shape', 'data': {'shape': 'arrow_right', 'color': Colors.white}},
      {'id': 'arrow_2', 'type': 'shape', 'data': {'shape': 'arrow_down', 'color': Colors.white}},
      {'id': 'arrow_3', 'type': 'shape', 'data': {'shape': 'arrow_up', 'color': Colors.yellow}},
      {'id': 'arrow_4', 'type': 'shape', 'data': {'shape': 'arrow_left', 'color': Colors.white}},
      {'id': 'arrow_5', 'type': 'shape', 'data': {'shape': 'arrow_curve', 'color': Colors.green}},
      {'id': 'arrow_6', 'type': 'shape', 'data': {'shape': 'arrow_double', 'color': Colors.blue}},
    ],
    'shapes': [
      {'id': 'shape_1', 'type': 'shape', 'data': {'shape': 'circle', 'color': Colors.red}},
      {'id': 'shape_2', 'type': 'shape', 'data': {'shape': 'square', 'color': Colors.blue}},
      {'id': 'shape_3', 'type': 'shape', 'data': {'shape': 'triangle', 'color': Colors.green}},
      {'id': 'shape_4', 'type': 'shape', 'data': {'shape': 'star', 'color': Colors.yellow}},
      {'id': 'shape_5', 'type': 'shape', 'data': {'shape': 'heart', 'color': Colors.pink}},
      {'id': 'shape_6', 'type': 'shape', 'data': {'shape': 'hexagon', 'color': Colors.purple}},
    ],
    'social': [
      {'id': 'social_1', 'type': 'icon', 'data': {'icon': 'youtube', 'color': Colors.red}},
      {'id': 'social_2', 'type': 'icon', 'data': {'icon': 'instagram', 'color': Colors.purple}},
      {'id': 'social_3', 'type': 'icon', 'data': {'icon': 'tiktok', 'color': Colors.black}},
      {'id': 'social_4', 'type': 'icon', 'data': {'icon': 'twitter', 'color': Colors.blue}},
      {'id': 'social_5', 'type': 'icon', 'data': {'icon': 'facebook', 'color': Colors.blue}},
      {'id': 'social_6', 'type': 'icon', 'data': {'icon': 'snapchat', 'color': Colors.yellow}},
    ],
    'effects': [
      {'id': 'effect_1', 'type': 'effect', 'data': {'type': 'glow'}},
      {'id': 'effect_2', 'type': 'effect', 'data': {'type': 'blur_circle'}},
      {'id': 'effect_3', 'type': 'effect', 'data': {'type': 'vignette'}},
      {'id': 'effect_4', 'type': 'effect', 'data': {'type': 'light_leak'}},
      {'id': 'effect_5', 'type': 'effect', 'data': {'type': 'bokeh'}},
      {'id': 'effect_6', 'type': 'effect', 'data': {'type': 'scanlines'}},
    ],
    'animals': [
      {'id': 'animal_1', 'type': 'emoji', 'data': {'emoji': '🐶', 'scale': 1.0}},
      {'id': 'animal_2', 'type': 'emoji', 'data': {'emoji': '🐱', 'scale': 1.0}},
      {'id': 'animal_3', 'type': 'emoji', 'data': {'emoji': '🦁', 'scale': 1.0}},
      {'id': 'animal_4', 'type': 'emoji', 'data': {'emoji': '🐼', 'scale': 1.0}},
      {'id': 'animal_5', 'type': 'emoji', 'data': {'emoji': '🦊', 'scale': 1.0}},
      {'id': 'animal_6', 'type': 'emoji', 'data': {'emoji': '🐸', 'scale': 1.0}},
    ],
    'food': [
      {'id': 'food_1', 'type': 'emoji', 'data': {'emoji': '🍕', 'scale': 1.0}},
      {'id': 'food_2', 'type': 'emoji', 'data': {'emoji': '🍔', 'scale': 1.0}},
      {'id': 'food_3', 'type': 'emoji', 'data': {'emoji': '🍟', 'scale': 1.0}},
      {'id': 'food_4', 'type': 'emoji', 'data': {'emoji': '🌮', 'scale': 1.0}},
      {'id': 'food_5', 'type': 'emoji', 'data': {'emoji': '🍩', 'scale': 1.0}},
      {'id': 'food_6', 'type': 'emoji', 'data': {'emoji': '🍦', 'scale': 1.0}},
    ],
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1E1E1E),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Stickers',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search stickers...',
                    hintStyle: TextStyle(color: Colors.grey[400]),
                    prefixIcon: Icon(Icons.search, color: Colors.grey[400]),
                    filled: true,
                    fillColor: const Color(0xFF2A2A2A),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onChanged: (value) {
                    setState(() {});
                  },
                ),
              ],
            ),
          ),

          // Category Tabs
          SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _stickerCategories.length,
              itemBuilder: (context, index) {
                final category = _stickerCategories[index];
                final isSelected = _selectedCategory == category['id'];
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Material(
                    color: isSelected ? const Color(0xFF3B82F6) : const Color(0xFF2A2A2A),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      onTap: () => setState(() => _selectedCategory = category['id']),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              category['icon'] as IconData,
                              size: 18,
                              color: isSelected ? Colors.white : Colors.grey[400],
                            ),
                            if (MediaQuery.of(context).size.width > 400) ...[
                              const SizedBox(width: 6),
                              Text(
                                category['name'] as String,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : Colors.grey[400],
                                  fontSize: 13,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // Sticker Grid
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1,
              ),
              itemCount: (_stickerData[_selectedCategory] ?? []).length,
              itemBuilder: (context, index) {
                final stickers = _stickerData[_selectedCategory] ?? [];
                if (index >= stickers.length) return const SizedBox.shrink();
                
                final sticker = stickers[index];
                return _StickerItem(
                  sticker: sticker,
                  onTap: () {
                    widget.onStickerAdded?.call(
                      sticker['id'],
                      sticker['type'],
                      sticker['data'],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StickerItem extends StatelessWidget {
  final Map<String, dynamic> sticker;
  final VoidCallback onTap;

  const _StickerItem({required this.sticker, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF2A2A2A),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF2A2A2A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF3A3A3A)),
          ),
          child: Center(
            child: _buildStickerPreview(),
          ),
        ),
      ),
    );
  }

  Widget _buildStickerPreview() {
    final type = sticker['type'] as String;
    final data = sticker['data'] as Map<String, dynamic>;

    switch (type) {
      case 'emoji':
        return Text(
          data['emoji'] as String,
          style: TextStyle(fontSize: 32 * (data['scale'] as double? ?? 1.0)),
        );
      case 'shape':
        return _buildShape(data);
      case 'icon':
        return _buildSocialIcon(data);
      case 'badge':
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: data['color'] as Color,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            data['text'] as String,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
          ),
        );
      case 'effect':
        return _buildEffect(data);
      default:
        return const Icon(Icons.image, color: Colors.grey);
    }
  }

  Widget _buildShape(Map<String, dynamic> data) {
    final shape = data['shape'] as String;
    final color = data['color'] as Color;

    switch (shape) {
      case 'circle':
        return Container(width: 32, height: 32, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
      case 'square':
        return Container(width: 32, height: 32, decoration: BoxDecoration(color: color));
      case 'triangle':
        return CustomPaint(painter: TrianglePainter(color: color), size: const Size(32, 32));
      case 'star':
        return CustomPaint(painter: StarPainter(color: color), size: const Size(32, 32));
      case 'heart':
        return CustomPaint(painter: HeartPainter(color: color), size: const Size(32, 32));
      case 'hexagon':
        return CustomPaint(painter: HexagonPainter(color: color), size: const Size(32, 32));
      default:
        return Container(width: 32, height: 32, decoration: BoxDecoration(color: color));
    }
  }

  Widget _buildSocialIcon(Map<String, dynamic> data) {
    final icon = data['icon'] as String;
    final color = data['color'] as Color;

    IconData socialIcon;
    switch (icon) {
      case 'youtube':
        socialIcon = Icons.play_circle_filled;
        break;
      case 'instagram':
        socialIcon = Icons.camera_alt;
        break;
      case 'tiktok':
        socialIcon = Icons.music_note;
        break;
      case 'twitter':
        socialIcon = Icons.chat_bubble;
        break;
      case 'facebook':
        socialIcon = Icons.thumb_up;
        break;
      case 'snapchat':
        socialIcon = Icons.ghost;
        break;
      default:
        socialIcon = Icons.star;
    }

    return Icon(socialIcon, color: color, size: 32);
  }

  Widget _buildEffect(Map<String, dynamic> data) {
    final effectType = data['type'] as String;
    
    switch (effectType) {
      case 'glow':
        return Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Colors.yellow.withOpacity(0.6), blurRadius: 8)],
          ),
        );
      case 'blur_circle':
        return Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [Colors.white.withOpacity(0.3), Colors.transparent]),
          ),
        );
      case 'sparkle':
        return const Icon(Icons.auto_awesome, color: Colors.yellow, size: 28);
      default:
        return const Icon(Icons.blur_on, color: Colors.grey, size: 28);
    }
  }
}

// Custom Painters for Shapes
class TrianglePainter extends CustomPainter {
  final Color color;
  TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class StarPainter extends CustomPainter {
  final Color color;
  StarPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path();
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width / 2;
    final innerRadius = outerRadius * 0.4;

    for (int i = 0; i < 5; i++) {
      final angle = (i * 72 - 90) * (math.pi / 180);
      final x = center.dx + outerRadius * math.cos(angle);
      final y = center.dy + outerRadius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      
      final innerAngle = ((i * 72) + 36 - 90) * (math.pi / 180);
      final ix = center.dx + innerRadius * math.cos(innerAngle);
      final iy = center.dy + innerRadius * math.sin(innerAngle);
      path.lineTo(ix, iy);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class HeartPainter extends CustomPainter {
  final Color color;
  HeartPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path();
    final center = Offset(size.width / 2, size.height / 2);
    final scale = size.width / 2;

    path.moveTo(center.dx, center.dy + scale * 0.3);
    path.cubicTo(
      center.dx - scale * 0.5, center.dy - scale * 0.5,
      center.dx - scale * 0.5, center.dy - scale * 0.8,
      center.dx, center.dy - scale * 0.5
    );
    path.cubicTo(
      center.dx + scale * 0.5, center.dy - scale * 0.8,
      center.dx + scale * 0.5, center.dy - scale * 0.5,
      center.dx, center.dy + scale * 0.3
    );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class HexagonPainter extends CustomPainter {
  final Color color;
  HexagonPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path();
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    for (int i = 0; i < 6; i++) {
      final angle = (i * 60 - 30) * (math.pi / 180);
      final x = center.dx + radius * math.cos(angle);
      final y = center.dy + radius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
