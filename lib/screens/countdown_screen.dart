import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class CountdownScreen extends StatefulWidget {
  const CountdownScreen({
    super.key,
    required this.onFinished,
    required this.onCancel,
  });

  final VoidCallback onFinished;
  final VoidCallback onCancel;

  @override
  State<CountdownScreen> createState() => _CountdownScreenState();
}

class _CountdownScreenState extends State<CountdownScreen> {
  int _count = 3;
  Timer? _timer;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _triggerHaptic();
    _timer = Timer.periodic(const Duration(milliseconds: 850), (timer) {
      if (!mounted) return;
      if (_count <= 0) {
        timer.cancel();
        _complete();
      } else {
        setState(() => _count -= 1);
        _triggerHaptic();
      }
    });
  }

  void _triggerHaptic() {
    if (context.read<StrideState>().setupVibration) {
      HapticFeedback.mediumImpact();
    }
  }

  void _complete() {
    if (_completed || !mounted) return;
    _completed = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = _count > 0 ? '$_count' : 'GO!';
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(height: 4, color: AppColors.navyMid),
            ),
            Center(
              child: Column(
                children: [
                  const SizedBox(height: 36),
                  Transform.scale(
                    scale: 0.8,
                    child: const StrideLogo(light: true),
                  ),
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Text(
                      label,
                      key: ValueKey(_count),
                      style: TextStyle(
                        fontSize: _count > 0 ? 150 : 112,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -6,
                        color: _count > 0
                            ? Colors.white
                            : AppColors.primaryLight,
                        height: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _count > 0 ? 'Get ready' : 'Let’s move',
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.slate400,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(flex: 2),
                ],
              ),
            ),
            Positioned(
              bottom: 34,
              left: 0,
              right: 0,
              child: Center(
                child: TextButton(
                  onPressed: widget.onCancel,
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.slate300,
                      fontWeight: FontWeight.w600,
                    ),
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
