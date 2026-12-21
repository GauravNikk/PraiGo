class AppMedia {
  AppMedia._();

  // Shared across splash precache, onboarding, login, and register so
  // `precacheImage` always hits the exact same ImageCache key.
  static const onboardingCampus =
      'https://images.unsplash.com/photo-1522202176988-66273c2fd55f?auto=format&fit=crop&w=800&q=75';
  static const onboardingHost =
      'https://images.unsplash.com/photo-1521017432531-fbd92d768814?auto=format&fit=crop&w=800&q=75';
  static const onboardingJoin =
      'https://images.unsplash.com/photo-1511632765486-a01980e01a18?auto=format&fit=crop&w=800&q=75';
  static const loginBanner =
      'https://images.unsplash.com/photo-1529156069898-49953e39b3ac?auto=format&fit=crop&w=800&q=75';

  static const allPrecacheUrls = [
    onboardingCampus,
    onboardingHost,
    onboardingJoin,
    loginBanner,
  ];
}
