import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Custom painter matching the prototype shoe SVG icon.
class ShoeMarkIcon extends StatelessWidget {
  const ShoeMarkIcon({super.key, this.size = 24, this.color = Colors.white});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _ShoePainter(color));
  }
}

class _ShoePainter extends CustomPainter {
  _ShoePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(4, 15)
      ..cubicTo(6.7, 15, 8.6, 14.3, 10, 12.7)
      ..lineTo(12.1, 10.3)
      ..lineTo(14.3, 12.4)
      ..cubicTo(15.7, 13.7, 17.2, 14.4, 19, 14.9)
      ..cubicTo(20.5, 15.3, 21, 16.3, 21, 17.5)
      ..lineTo(21, 19)
      ..lineTo(3, 19)
      ..lineTo(3, 17)
      ..cubicTo(3, 15.9, 3.2, 15, 3.9, 15)
      ..close();
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShoePainter oldDelegate) =>
      oldDelegate.color != color;
}

class StrideLogo extends StatelessWidget {
  const StrideLogo({super.key, this.light = false, this.compact = false});

  final bool light;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final boxSize = compact ? 38.0 : 54.0;
    final radius = compact ? 12.0 : 17.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.rotate(
          angle: -0.07,
          child: Container(
            width: boxSize,
            height: boxSize,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(radius),
              boxShadow: compact
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.primaryDeep.withValues(alpha: 0.24),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
            ),
            child: Center(
              child: ShoeMarkIcon(size: compact ? 22 : 32, color: Colors.white),
            ),
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 12),
          Text(
            'StrideWise',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
              color: light ? Colors.white : context.colors.ink,
            ),
          ),
        ],
      ],
    );
  }
}

enum StrideButtonVariant { primary, outline, danger }

class StrideButton extends StatefulWidget {
  const StrideButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.variant = StrideButtonVariant.primary,
    this.height = 56,
    this.pulseShadow = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final StrideButtonVariant variant;
  final double height;
  final bool pulseShadow;

  @override
  State<StrideButton> createState() => _StrideButtonState();
}

class _StrideButtonState extends State<StrideButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bg = switch (widget.variant) {
      StrideButtonVariant.primary => AppColors.primary,
      StrideButtonVariant.outline => colors.surface,
      StrideButtonVariant.danger => colors.surface,
    };
    final fg = switch (widget.variant) {
      StrideButtonVariant.primary => Colors.white,
      StrideButtonVariant.outline => colors.ink,
      StrideButtonVariant.danger => AppColors.danger,
    };
    final border = switch (widget.variant) {
      StrideButtonVariant.primary => null,
      StrideButtonVariant.outline =>
        Border.all(color: colors.border, width: 1.5),
      StrideButtonVariant.danger =>
        Border.all(color: colors.softDangerBorder, width: 1.5),
    };

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: Container(
          width: double.infinity,
          height: widget.height,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: border,
            boxShadow: widget.variant == StrideButtonVariant.primary
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(
                        alpha: widget.pulseShadow ? 0.28 : 0.20,
                      ),
                      blurRadius: widget.pulseShadow ? 22 : 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: DefaultTextStyle(
            style: TextStyle(
              color: fg,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            child: IconTheme(
              data: IconThemeData(color: fg, size: 20),
              child: Center(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

class StrideToggle extends StatelessWidget {
  const StrideToggle({super.key, required this.value, required this.onChanged});

  final bool value;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onChanged,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 44,
        height: 26,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? AppColors.primary : AppColors.slate300,
          borderRadius: BorderRadius.circular(15),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.16),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StrideSegmented<T> extends StatelessWidget {
  const StrideSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.labelBuilder,
    required this.onChanged,
  });

  final List<T> options;
  final T value;
  final String Function(T) labelBuilder;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.segmentedBg,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: options.map((option) {
          final active = option == value;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(option),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 36,
                decoration: BoxDecoration(
                  color: active ? colors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: active && !colors.isDark
                      ? [
                          BoxShadow(
                            color: AppColors.navy.withValues(alpha: 0.08),
                            blurRadius: 9,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  labelBuilder(option),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: active ? colors.ink : colors.inkMuted,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class StrideChipGroup<T> extends StatelessWidget {
  const StrideChipGroup({
    super.key,
    required this.options,
    required this.value,
    required this.labelBuilder,
    required this.onChanged,
  });

  final List<T> options;
  final T value;
  final String Function(T) labelBuilder;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final activeTextColor =
        colors.isDark ? AppColors.primaryLight : AppColors.primaryDeep;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final active = option == value;
        return GestureDetector(
          onTap: () => onChanged(option),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: active ? colors.softPrimary : colors.surface,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: active ? AppColors.primary : colors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active) ...[
                  Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: activeTextColor,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  labelBuilder(option),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: active ? activeTextColor : colors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class EyebrowText extends StatelessWidget {
  const EyebrowText(
    this.text, {
    super.key,
    this.light = false,
    this.icon,
    this.centered = false,
  });

  final String text;
  final bool light;
  final IconData? icon;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final color = light
        ? Colors.white.withValues(alpha: 0.72)
        : AppColors.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: centered
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
        ],
        Text(
          text,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 10.5,
            letterSpacing: 1.4,
          ),
        ),
      ],
    );
  }
}

class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final btn = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: colors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: colors.border),
        ),
        child: Icon(icon, size: 20, color: colors.ink),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}

class StrideBackButton extends StatelessWidget {
  const StrideBackButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: colors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: colors.border),
        ),
        child: Icon(
          Icons.chevron_left_rounded,
          size: 26,
          color: colors.ink,
        ),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.tone,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.borderSoft),
        boxShadow: colors.isDark
            ? null
            : [
                BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.03),
                  blurRadius: 15,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: colors.isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: tone),
          ),
          const SizedBox(height: 9),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: colors.ink,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: colors.inkSubtle,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.progress,
    required this.completed,
    required this.total,
  });

  final double progress;
  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      width: 74,
      height: 74,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size.square(74),
            painter: _RingPainter(
              progress.clamp(0.0, 1.0),
              trackColor: colors.border,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '$completed',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                      ),
                    ),
                    TextSpan(
                      text: '/$total',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.inkSubtle,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'sessions',
                style: TextStyle(
                  fontSize: 9,
                  color: colors.inkSubtle,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, {required this.trackColor});
  final double progress;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 5;

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5;
    canvas.drawCircle(center, radius, track);

    final fill = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.trackColor != trackColor;
}

/// Vector street map + live or completed route overlay matching prototype RouteMap.
class RouteMap extends StatelessWidget {
  const RouteMap({
    super.key,
    this.height = 220,
    this.borderRadius = 18,
    this.progress = 1.0,
    this.label = 'Riverside Loop',
    this.variant = 0,
  });

  final double height;
  final double borderRadius;
  final double progress;
  final String label;
  final int variant;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        height: height,
        width: double.infinity,
        color: colors.mapBg,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _RouteMapPainter(
                  progress: progress.clamp(0.05, 1.0),
                  variant: variant,
                  streetColor: colors.isDark
                      ? const Color(0xFF233249)
                      : Colors.white,
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.route_rounded,
                      size: 14,
                      color: colors.inkMuted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: colors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RouteMapPainter extends CustomPainter {
  _RouteMapPainter({
    required this.progress,
    required this.variant,
    required this.streetColor,
  });

  final double progress;
  final int variant;
  final Color streetColor;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 340.0;
    final sy = size.height / 180.0;
    canvas.save();
    canvas.scale(sx, sy);

    final streetThick = Paint()
      ..color = streetColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round;

    final streetThin = Paint()
      ..color = streetColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final s1 = Path()
      ..moveTo(-10, 45)
      ..cubicTo(55, 58, 71, 21, 127, 34)
      ..cubicTo(175, 45, 200, 90, 255, 72)
      ..cubicTo(295, 60, 325, 67, 360, 85);
    final s2 = Path()
      ..moveTo(22, 190)
      ..cubicTo(24, 141, 62, 133, 89, 101)
      ..cubicTo(105, 75, 110, 30, 137, -7);
    final s3 = Path()
      ..moveTo(196, 190)
      ..cubicTo(189, 156, 189, 134, 215, 111)
      ..cubicTo(245, 85, 274, 87, 283, 46)
      ..cubicTo(292, 14, 310, 9, 339, -1);
    final s4 = Path()
      ..moveTo(-5, 135)
      ..cubicTo(38, 119, 69, 130, 95, 157)
      ..cubicTo(125, 185, 153, 183, 181, 169)
      ..cubicTo(215, 152, 247, 138, 350, 145);

    canvas.drawPath(s1, streetThick);
    canvas.drawPath(s2, streetThick);
    canvas.drawPath(s3, streetThick);
    canvas.drawPath(s4, streetThick);

    final t1 = Path()
      ..moveTo(-5, 93)
      ..cubicTo(47, 94, 68, 74, 97, 72)
      ..cubicTo(125, 70, 142, 82, 165, 80)
      ..cubicTo(192, 77, 209, 66, 226, 44);
    final t2 = Path()
      ..moveTo(152, 192)
      ..cubicTo(146, 157, 130, 143, 110, 124)
      ..cubicTo(92, 106, 83, 88, 91, 47);

    canvas.drawPath(t1, streetThin);
    canvas.drawPath(t2, streetThin);

    final route = _buildRoutePath(variant);
    final metrics = route.computeMetrics().toList();
    if (metrics.isNotEmpty) {
      final metric = metrics.first;
      final subPath = metric.extractPath(0, metric.length * progress);

      final shadowPaint = Paint()
        ..color = AppColors.primaryDeep.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final routePaint = Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(subPath, shadowPaint);
      canvas.drawPath(subPath, routePaint);

      final startPos =
          metric.getTangentForOffset(0)?.position ?? const Offset(61, 151);
      final endPos =
          metric.getTangentForOffset(metric.length * progress)?.position ??
          const Offset(281, 137);

      // Start dot
      canvas.drawCircle(startPos, 6.5, Paint()..color = Colors.white);
      canvas.drawCircle(
        startPos,
        6.5,
        Paint()
          ..color = AppColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5,
      );

      // Current location pulse + dot
      canvas.drawCircle(
        endPos,
        11,
        Paint()..color = AppColors.primary.withValues(alpha: 0.22),
      );
      canvas.drawCircle(endPos, 5.5, Paint()..color = AppColors.primary);
      canvas.drawCircle(
        endPos,
        5.5,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    canvas.restore();
  }

  Path _buildRoutePath(int v) {
    if (v == 1) {
      return Path()
        ..moveTo(52, 142)
        ..cubicTo(85, 118, 95, 76, 135, 65)
        ..cubicTo(175, 55, 200, 105, 238, 92)
        ..cubicTo(265, 82, 275, 52, 294, 48);
    }
    if (v == 2) {
      return Path()
        ..moveTo(58, 135)
        ..cubicTo(70, 92, 112, 42, 158, 52)
        ..cubicTo(205, 62, 192, 128, 240, 134)
        ..cubicTo(270, 138, 286, 108, 292, 82);
    }
    return Path()
      ..moveTo(61, 151)
      ..cubicTo(78, 126, 88, 104, 82, 86)
      ..cubicTo(76, 68, 88, 53, 109, 51)
      ..cubicTo(134, 48, 148, 67, 172, 73)
      ..cubicTo(196, 79, 217, 68, 230, 82)
      ..cubicTo(246, 99, 228, 117, 238, 134)
      ..cubicTo(245, 146, 264, 147, 281, 137);
  }

  @override
  bool shouldRepaint(covariant _RouteMapPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.variant != variant ||
      oldDelegate.streetColor != streetColor;
}

class MiniRouteThumb extends StatelessWidget {
  const MiniRouteThumb({
    super.key,
    this.width = 70,
    this.height = 60,
    this.variant = 0,
  });

  final double width;
  final double height;
  final int variant;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.colors.softPrimary,
        borderRadius: BorderRadius.circular(11),
      ),
      child: CustomPaint(painter: _MiniRoutePainter(variant)),
    );
  }
}

class _MiniRoutePainter extends CustomPainter {
  _MiniRoutePainter(this.variant);
  final int variant;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 90.0;
    final sy = size.height / 70.0;
    canvas.save();
    canvas.scale(sx, sy);

    final paint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    final path = variant % 2 == 0
        ? (Path()
            ..moveTo(10, 55)
            ..cubicTo(30, 45, 12, 21, 32, 17)
            ..cubicTo(52, 13, 53, 39, 71, 32)
            ..cubicTo(81, 28, 77, 14, 84, 7))
        : (Path()
            ..moveTo(10, 56)
            ..cubicTo(25, 52, 25, 22, 42, 24)
            ..cubicTo(58, 26, 54, 48, 78, 30));
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MiniRoutePainter oldDelegate) =>
      oldDelegate.variant != variant;
}

class StrideBottomNav extends StatelessWidget {
  const StrideBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  static const _items = [
    (label: 'Home', icon: Icons.home_rounded),
    (label: 'Plan', icon: Icons.calendar_today_rounded),
    (label: 'Record', icon: Icons.add_rounded),
    (label: 'Progress', icon: Icons.bar_chart_rounded),
    (label: 'Settings', icon: Icons.settings_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: 80 + MediaQuery.paddingOf(context).bottom,
      padding: EdgeInsets.only(
        left: 8,
        right: 8,
        bottom: MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.96),
        border: Border(top: BorderSide(color: colors.border)),
        boxShadow: colors.isDark
            ? null
            : [
                BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.04),
                  blurRadius: 24,
                  offset: const Offset(0, -8),
                ),
              ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(_items.length, (index) {
          final item = _items[index];
          final active = currentIndex == index;
          if (index == 2) {
            return GestureDetector(
              onTap: () => onSelect(index),
              behavior: HitTestBehavior.opaque,
              child: Transform.translate(
                offset: const Offset(0, -14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.canvas, width: 5),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.28),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: active ? AppColors.primary : colors.inkSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Expanded(
            child: GestureDetector(
              onTap: () => onSelect(index),
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    item.icon,
                    size: 22,
                    color: active ? AppColors.primary : colors.inkSubtle,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                      color: active ? AppColors.primary : colors.inkSubtle,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
