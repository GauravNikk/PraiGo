import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../models/hangout_dto.dart';

class LocalStorageSource {
  const LocalStorageSource(this._prefs);
  final SharedPreferences _prefs;

  List<HangoutDto>? readHangouts() {
    final raw = _prefs.getString(AppConstants.hangoutsStorageKey);
    if (raw == null || raw.isEmpty) return null;

    // Return null on corrupted payloads so the repo can fall back to seed data.
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map<Object?, Object?>>()
          .map((e) => HangoutDto.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeHangouts(List<HangoutDto> hangouts) => _prefs.setString(
    AppConstants.hangoutsStorageKey,
    jsonEncode(hangouts.map((d) => d.toJson()).toList()),
  );

  Future<void> clearHangouts() =>
      _prefs.remove(AppConstants.hangoutsStorageKey);
}
