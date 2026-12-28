import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/gps_sample.dart';
import '../theme/app_theme.dart';

/// Projects nearby GPS coordinates onto a local,
/// north-up canvas while preserving route segments.
///
/// This is a route trace, not a geographical
/// street map or navigation service.
List<List<Offset>> projectGpsSegments(
  List<List<GpsSample>> segments,
  Size size, {
  double padding = 12,
}) {
  if (!size.width.isFinite ||
      !size.height.isFinite ||
      size.width <= 0 ||
      size.height <= 0) {
    return const [];
  }

  final validSegments = segments
      .where(
        (segment) =>
            segment.isNotEmpty && segment.every((sample) => sample.isValid),
      )
      .toList();

  if (validSegments.isEmpty) {
    return const [];
  }

  const metresPerDegree = 111195.0;

  final reference = validSegments.first.first;

  final longitudeScale = math.max(
    0.000001,
    math.cos(reference.latitude * math.pi / 180),
  );

  double longitudeDelta(double longitude) {
    // Handle coordinates near the international
    // date line without wrapping across the globe.
    return ((longitude - reference.longitude + 540) % 360) - 180;
  }

  final projected = validSegments.map((segment) {
    return segment.map((sample) {
      return Offset(
        longitudeDelta(sample.longitude) * metresPerDegree * longitudeScale,
        -(sample.latitude - reference.latitude) * metresPerDegree,
      );
    }).toList();
  }).toList();

  final allPoints = projected.expand((segment) => segment).toList();

  var minX = allPoints.first.dx;
  var maxX = minX;
  var minY = allPoints.first.dy;
  var maxY = minY;

  for (final point in allPoints) {
    minX = math.min(minX, point.dx);
    maxX = math.max(maxX, point.dx);
    minY = math.min(minY, point.dy);
    maxY = math.max(maxY, point.dy);
  }

  final routeWidth = math.max(1.0, maxX - minX);
  final routeHeight = math.max(1.0, maxY - minY);

  final availableWidth = math.max(0.0, size.width - padding * 2);

  final availableHeight = math.max(0.0, size.height - padding * 2);

  // Use the same scale for both axes.
  // This prevents distortion of the route shape.
  final scale = math.min(
    availableWidth / routeWidth,
    availableHeight / routeHeight,
  );

  final centreX = (minX + maxX) / 2;
  final centreY = (minY + maxY) / 2;

  return projected.map((segment) {
    return segment.map((point) {
      return Offset(
        size.width / 2 + (point.dx - centreX) * scale,
        size.height / 2 + (point.dy - centreY) * scale,
      );
    }).toList();
  }).toList();
}

class RecordedRoute extends StatelessWidget {
  const RecordedRoute({
    super.key,
    required this.segments,
    this.height = 220,
    this.width = double.infinity,
    this.borderRadius = 18,
    this.compact = false,
    this.live = false,
  });

  final List<List<GpsSample>> segments;

  final double height;
  final double width;
  final double borderRadius;

  final bool compact;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final hasPoints = segments.any(
      (segment) =>
          segment.isNotEmpty && segment.every((sample) => sample.isValid),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: width,
        height: height,
        color: AppColors.mapBg,
        child: !hasPoints
            ? Center(
                child: compact
                    ? const Icon(
                        Icons.route_rounded,
                        color: AppColors.slate400,
                        size: 22,
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.gps_not_fixed_rounded,
                            color: AppColors.slate500,
                            size: 28,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            live
                                ? 'Waiting for GPS route'
                                : 'No recorded route available',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.slate600,
                            ),
                          ),
                        ],
                      ),
              )
            : Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: compact
                          ? EdgeInsets.zero
                          : const EdgeInsets.fromLTRB(12, 34, 12, 16),
                      child: CustomPaint(
                        painter: RecordedRoutePainter(
                          segments: segments,
                          compact: compact,
                          live: live,
                        ),
                      ),
                    ),
                  ),

                  if (!compact)
                    Positioned(
                      top: 10,
                      left: 12,
                      right: 12,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.route_rounded,
                            size: 15,
                            color: AppColors.slate600,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              live ? 'Live GPS route' : 'Recorded GPS route',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate600,
                              ),
                            ),
                          ),
                          const Text(
                            'N',
                            style: TextStyle(
                              color: AppColors.slate600,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Icon(
                            Icons.arrow_upward_rounded,
                            size: 14,
                            color: AppColors.slate600,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class RecordedRoutePainter extends CustomPainter {
  RecordedRoutePainter({
    required this.segments,
    this.compact = false,
    this.live = false,
  });

  final List<List<GpsSample>> segments;
  final bool compact;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    final paths = projectGpsSegments(segments, size, padding: compact ? 8 : 12);

    if (paths.isEmpty) return;

    final routePaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = compact ? 2.5 : 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final pointPaint = Paint()..color = AppColors.primary;

    // Draw every segment independently.
    // No line is drawn between different segments.
    for (final segment in paths) {
      if (segment.length == 1) {
        canvas.drawCircle(segment.first, compact ? 2 : 3, pointPaint);

        continue;
      }

      final path = Path()..moveTo(segment.first.dx, segment.first.dy);

      for (final point in segment.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }

      canvas.drawPath(path, routePaint);
    }

    if (compact) return;

    final start = paths.first.first;

    final end = paths.last.last;

    final markerPaint = Paint()..color = Colors.white;

    canvas.drawCircle(start, 7, markerPaint);

    canvas.drawCircle(start, 5, Paint()..color = AppColors.primary);

    if (paths.expand((segment) => segment).length > 1) {
      canvas.drawCircle(end, 7, markerPaint);

      canvas.drawCircle(
        end,
        5,
        Paint()..color = live ? AppColors.blue : Colors.red,
      );
    }
  }

  @override
  bool shouldRepaint(covariant RecordedRoutePainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.compact != compact ||
        oldDelegate.live != live;
  }
}
