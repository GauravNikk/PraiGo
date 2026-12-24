import 'dart:convert';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/config/app_env.dart';
import '../../domain/entities/login_device_log.dart';
import '../../domain/entities/user_profile.dart';

class DeviceSnapshot {
  const DeviceSnapshot({
    required this.deviceName,
    required this.deviceModel,
    required this.platform,
  });

  final String deviceName;
  final String deviceModel;
  final String platform;
}

class DeviceLogsResult {
  const DeviceLogsResult({
    required this.logs,
    required this.fromServer,
  });

  final List<LoginDeviceLog> logs;
  final bool fromServer;
}

class DeviceLoginLogService {
  DeviceLoginLogService({
    DeviceInfoPlugin? deviceInfo,
    SupabaseClient? supabaseClient,
    Future<SharedPreferences> Function()? prefsLoader,
  }) : _deviceInfo = deviceInfo ?? DeviceInfoPlugin(),
       _client = supabaseClient,
       _prefsLoader = prefsLoader ?? SharedPreferences.getInstance;

  static const _storageKey = 'praigo_login_device_logs_v1';
  static const _maxLocalEntries = 100;
  static const _uuid = Uuid();

  final DeviceInfoPlugin _deviceInfo;
  final SupabaseClient? _client;
  final Future<SharedPreferences> Function() _prefsLoader;

  SupabaseClient? get _resolvedClient {
    if (_client != null) return _client;
    if (!AppEnv.hasValidSupabaseConfig) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<DeviceSnapshot> getCurrentDeviceInfo() async {
    try {
      if (kIsWeb) {
        final web = await _deviceInfo.webBrowserInfo;
        final browser = web.browserName.name;
        final platform = web.platform ?? 'Web browser';
        return DeviceSnapshot(
          deviceName: _capitalize(browser),
          deviceModel: web.userAgent?.split(' ').first ?? 'Browser',
          platform: 'Web · $platform',
        );
      }

      return switch (defaultTargetPlatform) {
        TargetPlatform.android => await _readAndroid(),
        TargetPlatform.iOS => await _readIos(),
        TargetPlatform.macOS => await _readMacOs(),
        TargetPlatform.windows => await _readWindows(),
        TargetPlatform.linux => await _readLinux(),
        TargetPlatform.fuchsia => const DeviceSnapshot(
          deviceName: 'Fuchsia device',
          deviceModel: 'Unknown',
          platform: 'Fuchsia',
        ),
      };
    } catch (_) {
      return DeviceSnapshot(
        deviceName: defaultTargetPlatform.name,
        deviceModel: 'Unavailable',
        platform: defaultTargetPlatform.name,
      );
    }
  }

  Future<DeviceSnapshot> _readAndroid() async {
    final info = await _deviceInfo.androidInfo;
    final manufacturer = _capitalize(info.manufacturer.trim());
    final brand = _capitalize(info.brand.trim());
    final label = info.name.trim().isNotEmpty
        ? info.name.trim()
        : (manufacturer.isNotEmpty ? manufacturer : brand);
    final model = info.model.trim().isNotEmpty
        ? info.model.trim()
        : info.device.trim();
    final combined = label.isEmpty
        ? (model.isEmpty ? 'Android device' : model)
        : (model.isEmpty || label.toLowerCase().contains(model.toLowerCase()))
        ? label
        : '$label $model';
    return DeviceSnapshot(
      deviceName: combined,
      deviceModel: model.isEmpty ? 'Unknown model' : model,
      platform: 'Android ${info.version.release}',
    );
  }

  Future<DeviceSnapshot> _readIos() async {
    final info = await _deviceInfo.iosInfo;
    final name = info.name.trim().isNotEmpty ? info.name.trim() : info.model;
    final machine = info.utsname.machine.trim();
    return DeviceSnapshot(
      deviceName: name.isEmpty ? 'iOS device' : name,
      deviceModel: machine.isEmpty ? info.model : machine,
      platform: '${info.systemName} ${info.systemVersion}',
    );
  }

  Future<DeviceSnapshot> _readMacOs() async {
    final info = await _deviceInfo.macOsInfo;
    return DeviceSnapshot(
      deviceName: info.computerName.trim().isNotEmpty
          ? info.computerName.trim()
          : 'Mac',
      deviceModel: info.model.trim().isNotEmpty ? info.model.trim() : 'Mac',
      platform: 'macOS ${info.osRelease}',
    );
  }

  Future<DeviceSnapshot> _readWindows() async {
    final info = await _deviceInfo.windowsInfo;
    return DeviceSnapshot(
      deviceName: info.computerName.trim().isNotEmpty
          ? info.computerName.trim()
          : 'Windows PC',
      deviceModel: info.productName.trim().isNotEmpty
          ? info.productName.trim()
          : 'PC',
      platform: 'Windows ${info.displayVersion}',
    );
  }

  Future<DeviceSnapshot> _readLinux() async {
    final info = await _deviceInfo.linuxInfo;
    return DeviceSnapshot(
      deviceName: info.name.trim().isNotEmpty ? info.name.trim() : 'Linux PC',
      deviceModel: info.prettyName.trim().isNotEmpty
          ? info.prettyName.trim()
          : 'Linux',
      platform: info.version ?? 'Linux',
    );
  }

  Future<void> recordLogin(UserProfile user, {DateTime? loginAt}) =>
      _recordEvent(user, eventType: 'login', at: loginAt);

  Future<void> recordLogout(UserProfile user, {DateTime? logoutAt}) =>
      _recordEvent(user, eventType: 'logout', at: logoutAt);

  Future<void> _recordEvent(
    UserProfile user, {
    required String eventType,
    DateTime? at,
  }) async {
    final snapshot = await getCurrentDeviceInfo();
    final entry = LoginDeviceLog(
      id: _uuid.v4(),
      userId: user.id,
      userName: user.name,
      userEmail: user.email,
      deviceName: snapshot.deviceName,
      deviceModel: snapshot.deviceModel,
      platform: snapshot.platform,
      eventType: eventType,
      loginAt: (at ?? DateTime.now()).toUtc(),
    );

    await _saveLocal(entry);

    final client = _resolvedClient;
    if (client == null) return;
    try {
      await client.from('login_device_logs').insert(entry.toInsertMap());
    } catch (_) {
      // Fall back to schema without event_type column if migration isn't run yet.
      try {
        final legacy = entry.toInsertMap()..remove('event_type');
        if (eventType == 'login') {
          await client.from('login_device_logs').insert(legacy);
        }
      } catch (_) {}
    }
  }

  /// Ensures an existing restored session has at least one recorded entry.
  Future<void> ensureSessionRecorded(
    UserProfile user, {
    DateTime? loginAt,
  }) async {
    final local = await _readLocal();
    final alreadyLogged = local.any((e) => e.userId == user.id);
    if (!alreadyLogged) {
      await recordLogin(user, loginAt: loginAt);
    }
  }

  Future<DeviceLogsResult> fetchLogs({bool forceRefresh = false}) async {
    final client = _resolvedClient;
    if (client != null) {
      try {
        List<dynamic> rows;
        try {
          rows = await client
              .from('login_device_logs')
              .select(
                'id, user_id, user_name, user_email, device_name, device_model, platform, event_type, login_at',
              )
              .order('login_at', ascending: false)
              .limit(200);
        } catch (_) {
          // Compatibility with earlier schema before event_type column was added.
          rows = await client
              .from('login_device_logs')
              .select(
                'id, user_id, user_name, user_email, device_name, device_model, platform, login_at',
              )
              .order('login_at', ascending: false)
              .limit(200);
        }
        final serverLogs = rows
            .map(
              (r) => LoginDeviceLog.fromMap(
                Map<String, dynamic>.from(r as Map<dynamic, dynamic>),
              ),
            )
            .toList(growable: false);
        if (serverLogs.isNotEmpty || forceRefresh) {
          return DeviceLogsResult(logs: serverLogs, fromServer: true);
        }
      } catch (_) {
        // Fall back to local cache when table is unavailable or offline.
      }
    }

    final local = await _readLocal();
    return DeviceLogsResult(logs: local, fromServer: false);
  }

  /// Deletes a single log entry from local cache and Supabase (when live).
  /// Returns `true` if deleted from server (or local-only mode), `false` if server delete failed.
  Future<bool> deleteLog(String logId, {bool fromServer = true}) async {
    await _deleteLocalWhere((e) => e.id == logId);

    final client = _resolvedClient;
    if (!fromServer || client == null) return true;
    try {
      await client.from('login_device_logs').delete().eq('id', logId);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Deletes all log entries for a specific user ID.
  Future<bool> deleteLogsForUser(String userId, {bool fromServer = true}) async {
    await _deleteLocalWhere((e) => e.userId == userId);

    final client = _resolvedClient;
    if (!fromServer || client == null) return true;
    try {
      await client.from('login_device_logs').delete().eq('user_id', userId);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _deleteLocalWhere(bool Function(LoginDeviceLog) test) async {
    try {
      final prefs = await _prefsLoader();
      final existing = await _readLocal();
      final remaining = existing.where((e) => !test(e)).toList();
      await prefs.setString(
        _storageKey,
        jsonEncode(remaining.map((e) => e.toLocalJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _saveLocal(LoginDeviceLog entry) async {
    try {
      final prefs = await _prefsLoader();
      final existing = await _readLocal();
      final updated = [entry, ...existing].take(_maxLocalEntries).toList();
      await prefs.setString(
        _storageKey,
        jsonEncode(updated.map((e) => e.toLocalJson()).toList()),
      );
    } catch (_) {
      // Ignore storage errors silently.
    }
  }

  Future<List<LoginDeviceLog>> _readLocal() async {
    try {
      final prefs = await _prefsLoader();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (m) => LoginDeviceLog.fromMap(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList()
        ..sort((a, b) => b.loginAt.compareTo(a.loginAt));
    } catch (_) {
      return const [];
    }
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}
