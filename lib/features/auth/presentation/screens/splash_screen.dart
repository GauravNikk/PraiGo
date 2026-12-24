import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  bool _didStartBoot = false;
  static const _wordmark = 'PRAiGO';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didStartBoot) {
      _didStartBoot = true;
      _intro.forward();
      _boot();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final precache = AppMedia.allPrecacheUrls.map(
          (url) => precacheImage(NetworkImage(url), context).catchError((_) {}),
    );

    final results = await Future.wait<Object?>([
      ref.read(authControllerProvider.future),
      Future<void>.delayed(const Duration(milliseconds: 1900)),
      Future.wait(precache).timeout(
        const Duration(milliseconds: 2400),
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
      body: Center(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _intro,
            builder: (context, _) {
              final t = _intro.value;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < _wordmark.length; i++)
                    _KineticLetter(
                      char: _wordmark[i],
                      index: i,
                      t: t,
                      color: _wordmark[i] == 'i'
                          ? accentLetter
                          : c.textPrimary,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _KineticLetter extends StatelessWidget {
  const _KineticLetter({
    required this.char,
    required this.index,
    required this.t,
    required this.color,
  });

  final String char;
  final int index;
  final double t;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final start = 0.06 + index * 0.07;
    final local = Curves.easeOutCubic.transform(
      ((t - start) / 0.36).clamp(0.0, 1.0),
    );

    return ClipRect(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: Transform.translate(
          offset: Offset(0, 48 * (1 - local)),
          child: Opacity(
            opacity: (local * 1.2).clamp(0.0, 1.0),
            child: Text(
              char,
              style: AppTypography.display(c, fontSize: 56).copyWith(
                color: color,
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