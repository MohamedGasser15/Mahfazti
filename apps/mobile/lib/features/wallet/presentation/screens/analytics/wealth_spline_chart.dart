import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

/// Production-grade executive spline chart powered by `fl_chart`.
/// Features native Bezier curve interpolation, automatic data tweening,
/// interactive friction-free scrubbing with haptics, and zero-snap tab transitions.
class WealthSplineChart extends StatefulWidget {
  final List<double> points;
  final Color lineColor;
  final Color glowColor;
  final bool isDark;
  final double height;
  final double? minY;
  final double? maxY;
  final double? currentValue;
  /// Limits dense ranges to representative recorded points for display only.
  /// The original series is still used for the Y bounds and scrub indices.
  final int? maxDisplayPoints;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final ValueChanged<int>? onPointSelected;
  final void Function(double fraction, double value)? onScrubContinuous;
  final void Function(int index, double value)? onScrubUpdate;
  final VoidCallback? onScrubEnd;
  final String Function(double value, int index)? tooltipFormatter;

  const WealthSplineChart({
    super.key,
    required this.points,
    this.lineColor = Colors.white,
    this.glowColor = Colors.white,
    required this.isDark,
    this.height = 200.0,
    this.minY,
    this.maxY,
    this.currentValue,
    this.maxDisplayPoints,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.onPointSelected,
    this.onScrubContinuous,
    this.onScrubUpdate,
    this.onScrubEnd,
    this.tooltipFormatter,
  });

  @override
  State<WealthSplineChart> createState() => _WealthSplineChartState();
}

class _WealthSplineChartState extends State<WealthSplineChart> {
  int _lastHapticIndex = -1;

  @override
  Widget build(BuildContext context) {
    final rawPoints = widget.points;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final mutedColor = (widget.isDark ? Colors.white : Colors.black)
        .withValues(alpha: 0.45);

    if (widget.isLoading && rawPoints.length < 2) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Theme.of(context).platform == TargetPlatform.iOS
                  ? CupertinoActivityIndicator(radius: 11, color: mutedColor)
                  : SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: widget.lineColor.withValues(alpha: 0.75),
                      ),
                    ),
              const SizedBox(height: 10),
              Text(
                isAr ? 'جارٍ تحميل سجل الثروة...' : 'Loading wealth history...',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (widget.errorMessage != null && rawPoints.length < 2) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 32,
                color: (widget.isDark ? Colors.white : Colors.black)
                    .withValues(alpha: 0.28),
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? 'تعذّر جلب السجل التاريخي للثروة'
                    : 'Failed to load wealth history',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
              if (widget.onRetry != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: widget.onRetry,
                  child: Text(
                    isAr ? 'إعادة المحاولة' : 'Retry',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: widget.lineColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (rawPoints.length == 1 ||
        (rawPoints.isEmpty &&
            widget.currentValue != null &&
            widget.currentValue != 0)) {
      final currentVal = rawPoints.length == 1
          ? rawPoints.first
          : widget.currentValue!;
      final pad = currentVal == 0 ? 1.0 : currentVal.abs() * 0.25;
      return SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            LineChart(
              LineChartData(
                minX: 0,
                maxX: 1,
                minY: widget.minY ?? (currentVal - pad),
                maxY: widget.maxY ?? (currentVal + pad),
                gridData: const FlGridData(show: false),
                titlesData: const FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                lineTouchData: const LineTouchData(enabled: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      FlSpot(0, currentVal),
                      FlSpot(1, currentVal),
                    ],
                    isCurved: false,
                    color: widget.lineColor.withValues(alpha: 0.78),
                    barWidth: 2.4,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, _) => spot.x == 1,
                      getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                        radius: 4,
                        color: widget.lineColor,
                        strokeWidth: 2,
                        strokeColor: widget.isDark
                            ? const Color(0xFF141418)
                            : Colors.white,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          widget.glowColor.withValues(alpha: 0.14),
                          widget.glowColor.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Center(
                child: Text(
                  isAr
                      ? 'القيمة الحالية فقط — لا يوجد تغير تاريخي متاح'
                      : 'Current value only — no historical trend yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: mutedColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (rawPoints.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.ssid_chart_rounded,
                size: 36,
                color: (widget.isDark ? Colors.white : Colors.black)
                    .withValues(alpha: 0.20),
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? 'لا توجد بيانات تاريخية كافية بعد'
                    : 'No historical trend data yet',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: (widget.isDark ? Colors.white : Colors.black)
                      .withValues(alpha: 0.40),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final displayIndices = <int>[];
    final limit = widget.maxDisplayPoints;
    if (limit != null && limit >= 2 && rawPoints.length > limit) {
      for (var i = 0; i < limit; i++) {
        displayIndices.add((i * (rawPoints.length - 1) / (limit - 1)).round());
      }
    } else {
      for (var i = 0; i < rawPoints.length; i++) {
        displayIndices.add(i);
      }
    }
    final isCondensed = displayIndices.length < rawPoints.length;

    final spots = <FlSpot>[];
    for (final index in displayIndices) {
      spots.add(FlSpot(index.toDouble(), rawPoints[index]));
    }

    final dataMin = rawPoints.reduce(math.min);
    final dataMax = rawPoints.reduce(math.max);
    double effectiveMinY = widget.minY ?? dataMin;
    double effectiveMaxY = widget.maxY ?? dataMax;
    if (effectiveMaxY <= effectiveMinY) {
      final pad = math.max(effectiveMinY.abs() * 0.15, 50.0);
      effectiveMinY = effectiveMinY - pad;
      effectiveMaxY = effectiveMaxY + pad;
    }

    final range = effectiveMaxY - effectiveMinY;
    final chartMinY = widget.minY != null ? effectiveMinY : (effectiveMinY - range * 0.08);
    final chartMaxY = widget.maxY != null ? effectiveMaxY : (effectiveMaxY + range * 0.08);

    final barData = LineChartBarData(
      spots: spots,
      isCurved: !isCondensed,
      curveSmoothness: 0.35,
      preventCurveOverShooting: true,
      barWidth: isCondensed ? 2.6 : 3.2,
      isStrokeCapRound: true,
      color: widget.lineColor,
      shadow: const Shadow(color: Colors.transparent),
      belowBarData: BarAreaData(
        show: !isCondensed,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            widget.lineColor.withValues(alpha: widget.isDark ? 0.22 : 0.12),
            widget.lineColor.withValues(alpha: widget.isDark ? 0.05 : 0.02),
            widget.lineColor.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.60, 1.0],
        ),
      ),
      dotData: FlDotData(
        show: true,
        checkToShowDot: (spot, barData) => spot.x == barData.spots.last.x,
        getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
          radius: 5.5,
          color: widget.lineColor,
          strokeWidth: 3.0,
          strokeColor: widget.isDark ? const Color(0xFF09090C) : Colors.white,
        ),
      ),
    );

    final touchData = LineTouchData(
      enabled: true,
      handleBuiltInTouches: true,
      touchCallback: (FlTouchEvent event, LineTouchResponse? touchResponse) {
        if (event is FlPanEndEvent ||
            event is FlTapUpEvent ||
            event is FlPanCancelEvent ||
            !event.isInterestedForInteractions) {
          _lastHapticIndex = -1;
          widget.onScrubEnd?.call();
          return;
        }

        if (touchResponse != null &&
            touchResponse.lineBarSpots != null &&
            touchResponse.lineBarSpots!.isNotEmpty) {
          final spot = touchResponse.lineBarSpots!.first;
          final index = displayIndices[spot.spotIndex];
          final value = spot.y;

          if (_lastHapticIndex != index) {
            HapticFeedback.selectionClick();
            _lastHapticIndex = index;
          }

          widget.onPointSelected?.call(index);
          widget.onScrubUpdate?.call(index, value);
          final total = rawPoints.length;
          if (total > 1) {
            final fraction = (spot.x / (total - 1)).clamp(0.0, 1.0);
            widget.onScrubContinuous?.call(fraction, value);
          }
        }
      },
      getTouchedSpotIndicator:
          (LineChartBarData barData, List<int> spotIndexes) {
            return spotIndexes.map((index) {
              return TouchedSpotIndicatorData(
                FlLine(
                  color: widget.lineColor.withValues(
                    alpha: widget.isDark ? 0.35 : 0.25,
                  ),
                  strokeWidth: 1.5,
                  dashArray: [4, 4],
                ),
                FlDotData(
                  show: true,
                  getDotPainter: (spot, percent, barData, index) =>
                      FlDotCirclePainter(
                        radius: 6.5,
                        color: widget.lineColor,
                        strokeWidth: 3.2,
                        strokeColor: widget.isDark
                            ? const Color(0xFF09090C)
                            : Colors.white,
                      ),
                ),
              );
            }).toList();
          },
      touchTooltipData: LineTouchTooltipData(
        getTooltipColor: (_) => Colors.transparent,
        getTooltipItems: (touchedSpots) =>
            touchedSpots.map((_) => null).toList(),
      ),
    );

    final totalSpots = rawPoints.length;
    final maxX = (totalSpots - 1).toDouble();

    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: widget.height,
        child: LineChart(
        LineChartData(
          minY: chartMinY,
          maxY: chartMaxY,
          minX: 0.0,
          maxX: maxX,
          clipData: const FlClipData.none(),
          lineTouchData: touchData,
          extraLinesData: (chartMinY < 0.0 && chartMaxY > 0.0)
              ? ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: 0.0,
                      color: (widget.isDark ? Colors.white : Colors.black)
                          .withValues(alpha: 0.16),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ],
                )
              : null,
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineBarsData: [barData],
        ),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOutCubic,
      ),
      ),
    );
  }
}
