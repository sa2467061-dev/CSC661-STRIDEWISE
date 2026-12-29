import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class AuthScreen extends StatelessWidget {
  const AuthScreen({
    super.key,
    required this.onSignedIn,
    required this.onSkip,
  });

  final VoidCallback onSignedIn;
  final VoidCallback onSkip;

  Future<void> _handleGoogleSignIn(
    BuildContext context,
    StrideState state,
  ) async {
    final success = await state.signInWithGoogle();
    if (success && context.mounted) {
      onSignedIn();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StrideState>();
    final colors = context.colors;
    final busy = state.isAuthBusy;
    final error = state.authError;

    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 42,
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const StrideLogo(compact: true),
                        TextButton(
                          key: const ValueKey('skip-auth-button'),
                          onPressed: busy
                              ? null
                              : () {
                                  state.clearAuthError();
                                  onSkip();
                                },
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
                    const SizedBox(height: 28),
                    const EyebrowText(
                      'ACCOUNT & SYNC',
                      icon: Icons.verified_user_outlined,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign in to save your stride',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.0,
                        height: 1.12,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Connect your Google account to keep your profile, weekly goals, and workout history tied to you.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: colors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 26),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: colors.borderSoft),
                        boxShadow: colors.isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: AppColors.navy.withValues(alpha: 0.04),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                      ),
                      child: Column(
                        children: [
                          _AuthBenefitRow(
                            icon: Icons.cloud_done_outlined,
                            color: AppColors.primary,
                            softColor: colors.softPrimary,
                            title: 'One-tap Google access',
                            subtitle: 'No extra passwords to remember.',
                          ),
                          const SizedBox(height: 16),
                          _AuthBenefitRow(
                            icon: Icons.person_pin_outlined,
                            color: AppColors.blue,
                            softColor: colors.softBlue,
                            title: 'Personalised profile',
                            subtitle:
                                'Syncs your name and account across sessions.',
                          ),
                          const SizedBox(height: 16),
                          _AuthBenefitRow(
                            icon: Icons.lock_outline_rounded,
                            color: AppColors.orange,
                            softColor: colors.softOrange,
                            title: 'Private by default',
                            subtitle: 'Sign out or switch anytime in Settings.',
                          ),
                        ],
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: colors.softDanger,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: colors.softDangerBorder),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.danger,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                error,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.4,
                                  color: colors.isDark
                                      ? const Color(0xFFFCA5A5)
                                      : const Color(0xFF991B1B),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Spacer(),
                    const SizedBox(height: 24),
                    StrideButton(
                      key: const ValueKey('google-sign-in-button'),
                      variant: StrideButtonVariant.outline,
                      onPressed: busy
                          ? null
                          : () => _handleGoogleSignIn(context, state),
                      child: busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                valueColor:
                                    AlwaysStoppedAnimation(AppColors.primary),
                              ),
                            )
                          : const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _GoogleLogoMark(size: 20),
                                SizedBox(width: 12),
                                Text('Continue with Google'),
                              ],
                            ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: busy
                            ? null
                            : () {
                                state.clearAuthError();
                                onSkip();
                              },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          foregroundColor: colors.inkMuted,
                        ),
                        child: const Text(
                          'Continue without account',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthBenefitRow extends StatelessWidget {
  const _AuthBenefitRow({
    required this.icon,
    required this.color,
    required this.softColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final Color softColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: softColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: colors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GoogleLogoMark extends StatelessWidget {
  const _GoogleLogoMark({this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleLogoPainter(),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.42;
    final stroke = size.width * 0.18;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final rect = Rect.fromCircle(center: center, radius: radius);

    // Red top-left arc
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.85, false, paint);

    // Yellow left arc
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.40, false, paint);

    // Green bottom arc
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.65, false, paint);

    // Blue right arc + horizontal bar
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.05, 0.80, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx - stroke * 0.1,
        center.dy - stroke * 0.5,
        radius + stroke * 0.55,
        stroke,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
