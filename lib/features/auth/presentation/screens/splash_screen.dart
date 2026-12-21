import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_media.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../providers/auth_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1750),
  );

  late final AnimationController _pulseCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  bool _didStartBoot = false;
  static const _wordmark = 'PRAiGO';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didStartBoot) {
      _didStartBoot = true;
      _introCtrl.forward();
      _boot();
    }
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final precacheFutures = AppMedia.allPrecacheUrls.map(
      (url) => precacheImage(NetworkImage(url), context)
          .catchError((Object _) {}),
    );

    final results = await Future.wait<Object?>([
      ref.read(authControllerProvider.future),
      Future<void>.delayed(const Duration(milliseconds: 2100)),
      Future.wait(precacheFutures).timeout(
        const Duration(milliseconds: 2800),
        onTimeout: () => const [],
      ),
    ]);
    if (!mounted) return;

    context.goNamed(
      results.first != null ? AppRoutes.feed : AppRoutes.onboarding,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentLetter = isDark ? c.accentVolt : c.accentPrimary;

    return Scaffold(
      backgroundColor: c.bgCanvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.55, -0.35),
                  radius: 0.95,
                  colors: [
                    c.accentPrimary.withValues(alpha: isDark ? 0.28 : 0.14),
                    c.accentPrimary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          RepaintBoundary(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.65, 0.45),
                  radius: 0.85,
                  colors: [
                    c.accentVolt.withValues(alpha: isDark ? 0.16 : 0.24),
                    c.accentVolt.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Center(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _introCtrl,
                builder: (_, _) {
                  final v = _introCtrl.value;
                  final barReveal = Curves.easeOutExpo.transform(
                    ((v - 0.1) / 0.35).clamp(0.0, 1.0),
                  );
                  final taglineT = Curves.easeOutCubic.transform(
                    ((v - 0.56) / 0.28).clamp(0.0, 1.0),
                  );
                  final chipT = Curves.easeOutBack.transform(
                    ((v - 0.42) / 0.28).clamp(0.0, 1.0),
                  );

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.translate(
                        offset: Offset(0, 14 * (1 - chipT.clamp(0.0, 1.0))),
                        child: Opacity(
                          opacity: chipT.clamp(0.0, 1.0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentVolt,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _PulsingDot(
                                  animation: _pulseCtrl,
                                  color: c.accentPrimary,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  'CAMPUS LIVE',
                                  style: AppTypography.mono(
                                    c.accentVoltInk,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < _wordmark.length; i++)
                            _buildKineticLetter(
                              c,
                              _wordmark[i],
                              i,
                              v,
                              accentLetter,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: 148,
                        height: 3,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: 148 * barReveal,
                            height: 3,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: LinearGradient(
                                colors: [c.accentPrimary, c.accentVolt],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Transform.translate(
                        offset: Offset(0, 12 * (1 - taglineT)),
                        child: Opacity(
                          opacity: taglineT,
                          child: Text(
                            AppConstants.appTagline,
                            style: AppTypography.body(c, fontSize: 15.5)
                                .copyWith(letterSpacing: 0.3),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          Positioned(
            left: 36,
            right: 36,
            bottom: 42,
            child: SafeArea(
              child: AnimatedBuilder(
                animation: _introCtrl,
                builder: (_, _) {
                  final p = Curves.easeInOutCubic.transform(_introCtrl.value);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 3,
                      width: double.infinity,
                      child: Stack(
                        children: [
                          Container(color: c.borderSubtle),
                          FractionallySizedBox(
                            widthFactor: p,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [c.accentPrimary, c.accentVolt],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKineticLetter(
    AppColors c,
    String char,
    int index,
    double t,
    Color accentLetter,
  ) {
    final start = 0.08 + index * 0.065;
    final local = Curves.easeOutCubic.transform(
      ((t - start) / 0.34).clamp(0.0, 1.0),
    );
    return ClipRect(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: Transform.translate(
          offset: Offset(0, 56 * (1 - local)),
          child: Opacity(
            opacity: (local * 1.15).clamp(0.0, 1.0),
            child: Text(
              char,
              style: AppTypography.display(c, fontSize: 54).copyWith(
                color: char == 'i' ? accentLetter : c.textPrimary,
                letterSpacing: -1.8,
                height: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PulsingDot extends StatelessWidget {
  const _PulsingDot({required this.animation, required this.color});
  final Animation<double> animation;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, _) {
        final s = 0.85 + 0.25 * (0.5 + 0.5 * math.sin(animation.value * math.pi));
        return Transform.scale(
          scale: s,
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        );
      },
    );
  }
}
