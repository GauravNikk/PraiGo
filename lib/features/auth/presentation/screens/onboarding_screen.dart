import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_media.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;

  static const _slides = [
    (
      icon: Icons.groups_rounded,
      tint: Color(0xFFFF5733),
      imageUrl: AppMedia.onboardingCampus,
      tag: 'RIGHT NOW',
      title: 'See who’s free\non campus.',
      subtitle:
          'Spontaneous chai runs, pickup games, and study sprints happening in the next few hours.',
    ),
    (
      icon: Icons.bolt_rounded,
      tint: Color(0xFFD7F94D),
      imageUrl: AppMedia.onboardingHost,
      tag: 'FAST HOSTING',
      title: 'Host a plan\nin ten seconds.',
      subtitle:
          'Pick a campus spot, drop a time, cap the group size — you’re live instantly.',
    ),
    (
      icon: Icons.check_circle_rounded,
      tint: Color(0xFF22C55E),
      imageUrl: AppMedia.onboardingJoin,
      tag: 'LIVE SPOTS',
      title: 'Tap once.\nShow up.',
      subtitle:
          'Spots update live across campus — no awkward group chats or dead threads.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    HapticFeedback.lightImpact();
    if (_index < _slides.length - 1) {
      _pages.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutQuart,
      );
    } else {
      context.goNamed(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_index];
    final isLast = _index == _slides.length - 1;
    const obsidian = Color(0xFF0D0E12);
    const coral = Color(0xFFFF5733);
    const volt = Color(0xFFD7F94D);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: obsidian,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Isolated RepaintBoundary parallax layer driven directly by PageController
            // (zero full-tree setState per scroll pixel).
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _pages,
                builder: (_, _) {
                  final offset = _pages.hasClients
                      ? (_pages.page ?? _index.toDouble())
                      : _index.toDouble();
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        _ParallaxSlidePhoto(
                          slide: _slides[i],
                          delta: (i - offset).clamp(-1.0, 1.0),
                        ),
                    ],
                  );
                },
              ),
            ),

            // Static bottom fade scrim (GPU cached)
            const IgnorePointer(
              child: RepaintBoundary(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.22, 0.50, 0.78, 1.0],
                      colors: [
                        Color(0x730D0E12),
                        Colors.transparent,
                        Color(0x330D0E12),
                        Color(0xE00D0E12),
                        obsidian,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Subtle ambient tint glow matching active slide
            IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.7, 0.55),
                    radius: 0.95,
                    colors: [
                      slide.tint.withValues(alpha: 0.18),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            // Full-screen swipe gesture layer
            PageView.builder(
              controller: _pages,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, _) => const SizedBox.expand(),
            ),

            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppConstants.maxContentWidth,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            for (var i = 0; i < _slides.length; i++) ...[
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    height: 3,
                                    color: Colors.white.withValues(alpha: 0.22),
                                    alignment: Alignment.centerLeft,
                                    child: AnimatedFractionallySizedBox(
                                      duration: const Duration(
                                        milliseconds: 320,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      widthFactor: i <= _index ? 1.0 : 0.0,
                                      child: Container(
                                        color: i == _index ? volt : Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (i != _slides.length - 1)
                                const SizedBox(width: 6),
                            ],
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: volt,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                AppConstants.appName,
                                style: AppTypography.mono(
                                  AppColors.light.accentVoltInk,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Spacer(),
                            RepaintBoundary(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(
                                    sigmaX: 10,
                                    sigmaY: 10,
                                  ),
                                  child: InkWell(
                                    onTap: () =>
                                        context.goNamed(AppRoutes.login),
                                    borderRadius: BorderRadius.circular(999),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 7,
                                      ),
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                      child: Text(
                                        'Skip',
                                        style: AppTypography.label(
                                          AppColors.dark,
                                          fontSize: 13,
                                        ).copyWith(color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        IgnorePointer(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.1),
                                  end: Offset.zero,
                                ).animate(anim),
                                child: child,
                              ),
                            ),
                            child: Column(
                              key: ValueKey(_index),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: slide.tint,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        slide.icon,
                                        size: 16,
                                        color: slide.tint == volt
                                            ? AppColors.light.accentVoltInk
                                            : Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      slide.tag,
                                      style: AppTypography.mono(
                                        volt,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  slide.title,
                                  style: AppTypography.display(
                                    AppColors.dark,
                                    fontSize: 38,
                                  ).copyWith(
                                    color: Colors.white,
                                    letterSpacing: -1.2,
                                    height: 1.06,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  slide.subtitle,
                                  style: AppTypography.body(
                                    AppColors.dark,
                                    fontSize: 15.5,
                                  ).copyWith(
                                    color: Colors.white.withValues(alpha: 0.78),
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: FilledButton(
                            onPressed: _next,
                            style: FilledButton.styleFrom(
                              backgroundColor: coral,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  isLast ? 'Get started' : 'Continue',
                                  style: AppTypography.label(
                                    AppColors.dark,
                                    fontSize: 16,
                                  ).copyWith(color: Colors.white),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 19,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: TextButton(
                            onPressed: () =>
                                context.goNamed(AppRoutes.register),
                            child: Text(
                              'New here? Create an account',
                              style: AppTypography.label(
                                AppColors.dark,
                                fontSize: 13.5,
                              ).copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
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
          ],
        ),
      ),
    );
  }
}

class _ParallaxSlidePhoto extends StatelessWidget {
  const _ParallaxSlidePhoto({required this.slide, required this.delta});

  final ({
    IconData icon,
    Color tint,
    String imageUrl,
    String tag,
    String title,
    String subtitle,
  }) slide;
  final double delta;

  @override
  Widget build(BuildContext context) {
    final opacity = (1.0 - delta.abs()).clamp(0.0, 1.0);
    if (opacity == 0) return const SizedBox.shrink();

    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(delta * 32, 0),
        child: Transform.scale(
          scale: 1.04,
          child: Image.network(
            slide.imageUrl,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => Container(
              color: const Color(0xFF14161D),
              alignment: Alignment.center,
              child: Icon(
                slide.icon,
                size: 96,
                color: slide.tint.withValues(alpha: 0.45),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
