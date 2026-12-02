import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Custom curved-wave header for Pocket Operator matching the exact reference
/// SVG proportions (360x144 wave zone below the status bar).
class PocketOperatorHeader extends StatelessWidget {
  const PocketOperatorHeader({
    super.key,
    this.title = 'Pocket Operator',
    this.subtitle = 'AI-Powered Meal Assistant',
    this.showBackButton = false,
    this.onBackTap,
    this.onHistoryTap,
    this.onRefreshTap,
  });

  final String title;
  final String subtitle;
  final bool showBackButton;
  final VoidCallback? onBackTap;
  final VoidCallback? onHistoryTap;
  final VoidCallback? onRefreshTap;

  static const Color navyStart = Color(0xFF005B66);
  static const Color navyEnd = Color(0xFF007B88);
  static const Color darkTeal = Color(0xFF009AA8);
  static const Color mediumTeal = Color(0xFF2CC8D4);
  static const Color lightTeal = Color(0xFFAEE9F0);
  static const Color chatBackground = Color(0xFFEFF6FC);
  static const Color secondaryText = Color(0xFFE0F4F7);

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final screenWidth = MediaQuery.sizeOf(context).width;
    // Preserve the exact 360:144 aspect ratio of the reference SVG wave zone,
    // clamped so it stays compact on tablets/wide screens.
    final double waveZoneHeight = (screenWidth * (108.0 / 360.0)).clamp(
      96.0,
      114.0,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: SizedBox(
        width: double.infinity,
        height: topInset + waveZoneHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: HeaderWavePainter(topInset: topInset),
            ),
            SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 6, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (showBackButton) ...[
                        IconButton(
                          tooltip: 'Back',
                          onPressed: onBackTap ?? () => Navigator.maybePop(context),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ] else ...[
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF22D4C7), Color(0xFF008780)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          alignment: Alignment.center,
                          child: const SizedBox(
                            width: 24,
                            height: 24,
                            child: CustomPaint(painter: _ChefHatPainter()),
                          ),
                        ),
                        const SizedBox(width: 11),
                      ],
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.2,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: secondaryText,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w400,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (onRefreshTap != null)
                        IconButton(
                          tooltip: 'Refresh orders',
                          onPressed: onRefreshTap,
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      if (onHistoryTap != null)
                        IconButton(
                          key: const Key('nav_history_button'),
                          tooltip: 'Order history',
                          onPressed: onHistoryTap,
                          icon: const Icon(
                            Icons.history_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws the exact SVG wave layers from the reference (viewBox 0 0 360 144)
/// scaled proportionally to the canvas width and height below [topInset].
class HeaderWavePainter extends CustomPainter {
  HeaderWavePainter({required this.topInset});

  final double topInset;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final zoneH = (h - topInset).clamp(1.0, h);

    double sx(double x) => w * (x / 360.0);
    double sy(double y) => topInset + zoneH * (y / 144.0);

    // Chat background base (#EFF6FC).
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = PocketOperatorHeader.chatBackground,
    );

    // 1. Light teal wave (#9DE1DF):
    // M0 0 H360 V126 C320 151 287 109 255 96 C190 70 90 88 0 110 Z
    final lightTealPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, sy(126))
      ..cubicTo(sx(320), sy(151), sx(287), sy(109), sx(255), sy(96))
      ..cubicTo(sx(190), sy(70), sx(90), sy(88), 0, sy(110))
      ..close();
    canvas.drawPath(
      lightTealPath,
      Paint()..color = PocketOperatorHeader.lightTeal,
    );

    // 2. Medium teal wave (#35B8B8):
    // M0 0 H360 V108 C318 130 290 95 254 90 C180 72 70 83 0 108 Z
    final mediumTealPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, sy(108))
      ..cubicTo(sx(318), sy(130), sx(290), sy(95), sx(254), sy(90))
      ..cubicTo(sx(180), sy(72), sx(70), sy(83), 0, sy(108))
      ..close();
    canvas.drawPath(
      mediumTealPath,
      Paint()..color = PocketOperatorHeader.mediumTeal,
    );

    // 3. Dark teal wave (#087F89):
    // M0 0 H360 V88 C318 70 301 112 250 91 C220 76 199 80 160 80 H78 C40 80 18 88 0 103 Z
    final darkTealPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, sy(88))
      ..cubicTo(sx(318), sy(70), sx(301), sy(112), sx(250), sy(91))
      ..cubicTo(sx(220), sy(76), sx(199), sy(80), sx(160), sy(80))
      ..lineTo(sx(78), sy(80))
      ..cubicTo(sx(40), sy(80), sx(18), sy(88), 0, sy(103))
      ..close();
    canvas.drawPath(
      darkTealPath,
      Paint()..color = PocketOperatorHeader.darkTeal,
    );

    // 4. Navy gradient (#0D2942 -> #10344A):
    // M0 0 H360 V79 C321 67 302 101 260 84 C244 78 226 78 207 78 H80 C43 78 19 86 0 101 Z
    final navyPath = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, sy(79))
      ..cubicTo(sx(321), sy(67), sx(302), sy(101), sx(260), sy(84))
      ..cubicTo(sx(244), sy(78), sx(226), sy(78), sx(207), sy(78))
      ..lineTo(sx(80), sy(78))
      ..cubicTo(sx(43), sy(78), sx(19), sy(86), 0, sy(101))
      ..close();

    final navyPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          PocketOperatorHeader.navyStart,
          PocketOperatorHeader.navyEnd,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Offset.zero & size);

    canvas.drawPath(navyPath, navyPaint);
  }

  @override
  bool shouldRepaint(covariant HeaderWavePainter oldDelegate) =>
      oldDelegate.topInset != topInset;
}

/// Draws the white chef-hat emblem matching the reference SVG logo.
class _ChefHatPainter extends CustomPainter {
  const _ChefHatPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    // Reference SVG logo box is 42x42 at (16,16), with chef hat shapes inside:
    // cx=28->12, cy=32->16, r=7; cx=37->21, cy=28->12, r=9; cx=46->30, cy=32->16, r=7
    // rect (29->13, 32->16, w=16, h=12), rect (28->12, 47->31, w=18, h=3)
    double s(double v) => v * (size.width / 42.0);

    canvas.drawCircle(Offset(s(12), s(16)), s(7), paint);
    canvas.drawCircle(Offset(s(21), s(12)), s(9), paint);
    canvas.drawCircle(Offset(s(30), s(16)), s(7), paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s(13), s(16), s(16), s(12)),
        Radius.circular(s(2)),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s(12), s(31), s(18), s(3)),
        Radius.circular(s(1)),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
