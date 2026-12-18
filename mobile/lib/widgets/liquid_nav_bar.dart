import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

class LiquidNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const LiquidNavItem(this.icon, this.activeIcon, this.label);
}

/// Barre de navigation « liquide » : une bulle turquoise glisse vers l'onglet choisi
/// et la barre se creuse sous elle, comme dans la vidéo de référence.
class LiquidNavBar extends StatefulWidget {
  final List<LiquidNavItem> items;
  final int index;
  final ValueChanged<int> onTap;
  const LiquidNavBar({super.key, required this.items, required this.index, required this.onTap});

  @override
  State<LiquidNavBar> createState() => _LiquidNavBarState();
}

class _LiquidNavBarState extends State<LiquidNavBar> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late double _from = widget.index.toDouble();
  late double _to = widget.index.toDouble();

  @override
  void didUpdateWidget(covariant LiquidNavBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _from = _current;
      _to = widget.index.toDouble();
      _c.forward(from: 0);
    }
  }

  double get _current {
    final t = Curves.easeInOutCubic.transform(_c.value);
    return _from + (_to - _from) * t;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const double _barHeight = 68;
  static const double _bubble = 54;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return SizedBox(
      height: _barHeight + bottom + _bubble / 2,
      child: LayoutBuilder(builder: (context, constraints) {
        final w = constraints.maxWidth;
        final slot = w / widget.items.length;
        return AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final pos = _current;
            final cx = slot * pos + slot / 2;
            // Pendant le trajet, la bulle se soulève et le creux s'aplatit, puis tout se reforme.
            final travel = math.sin(math.pi * _c.value);
            final lift = travel * 18;
            final depth = 1 - travel * 0.85;
            final top = _bubble / 2;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  top: top,
                  child: CustomPaint(
                    painter: _BarPainter(cx: cx, depth: depth, radius: _bubble / 2 + 7),
                  ),
                ),
                // Icônes de la barre
                Positioned(
                  left: 0,
                  right: 0,
                  top: top,
                  height: _barHeight,
                  child: Row(
                    children: List.generate(widget.items.length, (i) {
                      final distance = (pos - i).abs().clamp(0.0, 1.0);
                      final item = widget.items[i];
                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onTap(i);
                          },
                          child: Opacity(
                            opacity: distance,
                            child: Transform.translate(
                              offset: Offset(0, (1 - distance) * 14),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(item.icon, color: AppColors.secondary.withValues(alpha: 0.75), size: 24),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.label,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.secondary.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                // Bulle
                Positioned(
                  left: cx - _bubble / 2,
                  top: 2 - lift + (1 - depth) * 6,
                  child: GestureDetector(
                    onTap: () => widget.onTap(widget.index),
                    child: Container(
                      width: _bubble,
                      height: _bubble,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.primaryGradient,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.45),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                        child: Icon(
                          widget.items[_c.value > 0.5 || !_c.isAnimating ? widget.index : _from.round()].activeIcon,
                          key: ValueKey(_c.value > 0.5 || !_c.isAnimating ? widget.index : _from.round()),
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      }),
    );
  }
}

class _BarPainter extends CustomPainter {
  final double cx;
  final double depth; // 0 = barre plate, 1 = creux complet
  final double radius;
  _BarPainter({required this.cx, required this.depth, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    const corner = 26.0;
    final d = radius * 0.95 * depth; // profondeur du creux
    final spread = radius * 1.55;
    final path = Path()
      ..moveTo(0, corner)
      ..quadraticBezierTo(0, 0, corner, 0)
      ..lineTo(math.max(corner, cx - spread - 10), 0)
      ..cubicTo(cx - radius * 0.95, 0, cx - radius * 1.0, d, cx, d)
      ..cubicTo(cx + radius * 1.0, d, cx + radius * 0.95, 0, math.min(size.width - corner, cx + spread + 10), 0)
      ..lineTo(size.width - corner, 0)
      ..quadraticBezierTo(size.width, 0, size.width, corner)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawShadow(path, const Color(0x55003B4A), 12, false);
    canvas.drawPath(path, Paint()..color = AppColors.surface);
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => old.cx != cx || old.depth != depth;
}
