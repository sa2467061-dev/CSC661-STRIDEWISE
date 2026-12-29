import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _pulseController;
  int _slide = 0;

  static const _slides = [
    (
      eyebrow: 'TRACK EVERY STEP',
      title: 'Record your first session',
      text:
          'Accurate GPS tracking brings your route, pace and progress to life.',
      icon: Icons.route_rounded,
    ),
    (
      eyebrow: 'MADE FOR YOU',
      title: 'Get a plan that fits you',
      text: 'A flexible training plan that grows with your fitness and your schedule.',
      icon: Icons.calendar_today_rounded,
    ),
    (
      eyebrow: 'STAY IN THE ZONE',
      title: 'Coached by voice and vibration',
      text: 'Timely cues keep you moving without needing to check your phone.',
      icon: Icons.volume_up_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  void _onSlideChanged(int idx) {
    setState(() => _slide = idx);
    if (idx == 2) {
      _pulseController.repeat(reverse: true);
    } else {
      _pulseController.stop();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _next() {
    if (_slide < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onComplete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _slides[_slide];
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const StrideLogo(compact: true),
                  TextButton(
                    onPressed: widget.onComplete,
                    child: Text(
                      'Skip',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: colors.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: _onSlideChanged,
                  itemBuilder: (context, index) {
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final artHeight = (constraints.maxHeight * 0.58).clamp(
                          180.0,
                          310.0,
                        );
                        return SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  height: artHeight,
                                  width: double.infinity,
                                  child: FittedBox(
                                    fit: BoxFit.contain,
                                    child: SizedBox(
                                      width: 340,
                                      height: 300,
                                      child: _buildArt(index),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                EyebrowText(
                                  _slides[index].eyebrow,
                                  icon: _slides[index].icon,
                                  centered: true,
                                ),
                                const SizedBox(height: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 320,
                                  ),
                                  child: Text(
                                    _slides[index].title,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -1.0,
                                      height: 1.12,
                                      color: colors.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 320,
                                  ),
                                  child: Text(
                                    _slides[index].text,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.5,
                                      color: colors.inkMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = i == _slide;
                  return GestureDetector(
                    onTap: () => _pageController.animateToPage(
                      i,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOut,
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3.5),
                      width: active ? 25 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: active ? AppColors.primary : AppColors.slate300,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              StrideButton(
                onPressed: _next,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(data == _slides.last ? 'Get Started' : 'Next'),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right_rounded, size: 22),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildArt(int index) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Transform.rotate(
          angle: -0.14,
          child: Container(
            width: 265,
            height: 265,
            decoration: BoxDecoration(
              color: AppColors.primaryMint,
              borderRadius: BorderRadius.circular(96),
            ),
          ),
        ),
        if (index == 0) ...[
          Transform.rotate(
            angle: 0.05,
            child: Container(
              width: 218,
              height: 245,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: AppColors.navy, width: 7),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.navy.withValues(alpha: 0.15),
                    blurRadius: 30,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  color: AppColors.surfaceMuted,
                  child: CustomPaint(painter: _MiniPhoneMapPainter()),
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            bottom: 28,
            child: _FloatingCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: const [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LIVE PACE',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: AppColors.slate500,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '6\'18"',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(width: 3),
                  Text(
                    '/km',
                    style: TextStyle(fontSize: 11, color: AppColors.slate500),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (index == 1) ...[
          Transform.rotate(
            angle: -0.035,
            child: Container(
              width: 266,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.navy.withValues(alpha: 0.13),
                    blurRadius: 32,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'YOUR WEEK',
                        style: TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.0,
                          color: AppColors.slate500,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '3 sessions',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(7, (i) {
                      const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                      final filled = i == 1 || i == 3 || i == 5;
                      return Column(
                        children: [
                          Text(
                            days[i],
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.slate400,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: filled
                                  ? AppColors.primary
                                  : AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: filled
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ],
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 30,
            child: _FloatingCard(
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.orangeSoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: AppColors.orange,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Plan adapted',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      Text(
                        'Right on track',
                        style: TextStyle(
                          fontSize: 9.5,
                          color: AppColors.slate500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        if (index == 2) ...[
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, _) {
              final scale = 1.0 + (_pulseController.value * 0.05);
              return Transform.scale(
                scale: scale,
                child: SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      _ring(220, 0.55),
                      _ring(168, 0.72),
                      _ring(120, 0.90),
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.30),
                              blurRadius: 32,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.volume_up_rounded,
                          color: Colors.white,
                          size: 46,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          Positioned(
            left: 22,
            right: 22,
            bottom: 20,
            child: _FloatingCard(
              child: Row(
                children: const [
                  Text(
                    '▮▮▮▮▮',
                    style: TextStyle(
                      color: AppColors.primary,
                      letterSpacing: 2,
                      fontSize: 13,
                    ),
                  ),
                  SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NEXT CUE',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: AppColors.slate500,
                        ),
                      ),
                      SizedBox(height: 1),
                      Text(
                        'Pick up the pace',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _ring(double size, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.primaryBorder.withValues(alpha: opacity),
          width: 2,
        ),
      ),
    );
  }
}

class _FloatingCard extends StatelessWidget {
  const _FloatingCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.14),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MiniPhoneMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 250.0;
    final sy = size.height / 250.0;
    canvas.save();
    canvas.scale(sx, sy);

    final road = Paint()
      ..color = AppColors.slate300
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;

    canvas.drawPath(
      Path()
        ..moveTo(22, 72)
        ..cubicTo(69, 70, 83, 94, 121, 82)
        ..cubicTo(159, 70, 172, 37, 229, 54),
      road,
    );
    canvas.drawPath(
      Path()
        ..moveTo(46, 218)
        ..cubicTo(39, 170, 64, 142, 89, 118)
        ..cubicTo(114, 94, 111, 67, 97, 35),
      road,
    );
    canvas.drawPath(
      Path()
        ..moveTo(154, 237)
        ..cubicTo(140, 192, 166, 167, 191, 141)
        ..cubicTo(216, 115, 212, 91, 237, 74),
      road,
    );

    final route = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(55, 192)
        ..cubicTo(76, 170, 61, 138, 90, 128)
        ..cubicTo(119, 118, 131, 147, 154, 133)
        ..cubicTo(177, 119, 168, 87, 200, 74),
      route,
    );

    canvas.drawCircle(const Offset(55, 192), 8, Paint()..color = Colors.white);
    canvas.drawCircle(
      const Offset(55, 192),
      8,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    canvas.drawCircle(
      const Offset(200, 74),
      10,
      Paint()..color = AppColors.primary,
    );
    canvas.drawCircle(
      const Offset(200, 74),
      10,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
