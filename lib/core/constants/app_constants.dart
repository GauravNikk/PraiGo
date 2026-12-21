class AppConstants {
  AppConstants._();

  static const appName = 'PRAiGO';
  static const appTagline = 'Campus, right now';

  static const mockCurrentUserId = 'me_gaurav';
  static const mockCurrentUserName = 'Gaurav';
  static const hangoutsStorageKey = 'praigo_hangouts_v1';

  static const minTitleLength = 3;
  static const maxTitleLength = 60;
  static const minPlaceLength = 2;
  static const maxPlaceLength = 60;
  static const minPeople = 2;
  static const maxPeople = 20;
  static const defaultMaxPeople = 4;

  static const upcomingWindow = Duration(hours: 6);
  // Keep recently started hangouts on the feed briefly for late joiners.
  static const startedGraceBuffer = Duration(minutes: 15);
  static const minLeadTime = Duration(minutes: 5);
  static const maxLeadTime = Duration(hours: 24);
  static const nextHourWindow = Duration(hours: 1);

  static const mockFetchDelay = Duration(milliseconds: 300);
  static const feedPageSize = 15;

  static const double designWidth = 390;
  static const double designHeight = 844;
  static const double maxContentWidth = 520;
  static const double minTouchTarget = 48;

  static const fastAnimation = Duration(milliseconds: 180);
  static const standardAnimation = Duration(milliseconds: 260);
}
