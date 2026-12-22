import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class TrafficSparkline extends StatelessWidget {
  final List<int> downloadSamples;
  final List<int> uploadSamples;
  final double height;

  const TrafficSparkline({
    super.key,
    required this.downloadSamples,
    required this.uploadSamples,
    this.height = 54,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(
          downloadSamples: downloadSamples,
          uploadSamples: uploadSamples,
          gridColor: Theme.of(context).dividerColor.withValues(alpha: 0.15),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<int> downloadSamples;
  final List<int> uploadSamples;
  final Color gridColor;

  _SparklinePainter({
    required this.downloadSamples,
    required this.uploadSamples,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 1; i <= 2; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final maxVal = [
      ...downloadSamples,
      ...uploadSamples,
      1024, // minimum scale 1 KB/s
    ].reduce(max).toDouble();

    _drawSeries(
      canvas,
      size,
      downloadSamples,
      maxVal,
      AppTheme.connectedEmerald,
      fillAlpha: 0.18,
    );
    _drawSeries(
      canvas,
      size,
      uploadSamples,
      maxVal,
      AppTheme.primaryIndigo,
      fillAlpha: 0.10,
    );
  }

  void _drawSeries(
    Canvas canvas,
    Size size,
    List<int> samples,
    double maxVal,
    Color color, {
    required double fillAlpha,
  }) {
    if (samples.length < 2) return;
    final path = Path();
    final fillPath = Path();
    final stepX = size.width / (samples.length - 1);

    for (var i = 0; i < samples.length; i++) {
      final x = i * stepX;
      final normalized = (samples[i] / maxVal).clamp(0.0, 1.0);
      final y = size.height - (normalized * (size.height - 6)) - 3;
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..color = color.withValues(alpha: fillAlpha)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.downloadSamples != downloadSamples ||
        oldDelegate.uploadSamples != uploadSamples;
  }
}
