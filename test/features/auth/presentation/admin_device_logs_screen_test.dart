import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:praigo_hangouts/core/theme/app_theme.dart';
import 'package:praigo_hangouts/features/auth/data/datasources/device_login_log_service.dart';
import 'package:praigo_hangouts/features/auth/domain/entities/login_device_log.dart';
import 'package:praigo_hangouts/features/auth/presentation/providers/auth_providers.dart';
import 'package:praigo_hangouts/features/auth/presentation/screens/admin_device_logs_screen.dart';
import 'package:praigo_hangouts/features/hangouts/presentation/providers/hangout_providers.dart';

class _MockLogService extends Mock implements DeviceLoginLogService {}

void main() {
  final sampleLogs = DeviceLogsResult(
    fromServer: true,
    logs: [
      LoginDeviceLog(
        id: 'log_1',
        userId: 'u_admin',
        userName: 'Admin User',
        userEmail: 'admin@test.in',
        deviceName: 'sdk_gphone64_x86_64 sdk_gphone64_x86_64',
        deviceModel: 'sdk_gphone64_x86_64',
        platform: 'Android 16',
        eventType: 'login',
        loginAt: DateTime(2026, 12, 24, 18, 28, 59),
      ),
      LoginDeviceLog(
        id: 'log_2',
        userId: 'u_admin',
        userName: 'Admin User',
        userEmail: 'admin@test.in',
        deviceName: 'Google Pixel 8 Pro',
        deviceModel: 'GC3VE',
        platform: 'Android 14',
        eventType: 'logout',
        loginAt: DateTime(2026, 12, 24, 18, 35, 0),
      ),
      LoginDeviceLog(
        id: 'log_3',
        userId: 'u_student',
        userName: 'Ananya Sharma',
        userEmail: 'ananya@test.in',
        deviceName: 'Ananya iPhone',
        deviceModel: 'iPhone16,1',
        platform: 'iOS 18.0',
        eventType: 'login',
        loginAt: DateTime(2026, 12, 24, 15, 45, 0),
      ),
    ],
  );

  Widget wrap({required bool isAdmin, required List<Override> overrides}) {
    return ProviderScope(
      overrides: [
        isMainAdminProvider.overrideWithValue(isAdmin),
        ...overrides,
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const AdminDeviceLogsScreen(),
      ),
    );
  }

  testWidgets('blocks non-admin users from viewing device login logs', (
    tester,
  ) async {
    var fetched = false;
    await tester.pumpWidget(
      wrap(
        isAdmin: false,
        overrides: [
          loginDeviceLogsProvider.overrideWith((ref) async {
            fetched = true;
            return sampleLogs;
          }),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Admin access only'), findsOneWidget);
    expect(find.text('Admin User'), findsNothing);
    expect(fetched, isFalse);
  });

  testWidgets('groups logs by user with login/logout counts and search', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        isAdmin: true,
        overrides: [
          loginDeviceLogsProvider.overrideWith((ref) async => sampleLogs),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // Grouped view is default: Admin has 1 login, 1 logout, 2 devices.
    expect(find.text('Admin User'), findsOneWidget);
    expect(find.text('1 login'), findsNWidgets(2));
    expect(find.text('1 logout'), findsOneWidget);
    expect(find.text('Ananya Sharma'), findsOneWidget);

    // Search filters groups by model.
    await tester.enterText(find.byType(TextField), 'iPhone16,1');
    await tester.pumpAndSettle();

    expect(find.text('Ananya Sharma'), findsOneWidget);
    expect(find.text('Admin User'), findsNothing);
  });

  testWidgets('timeline view deduplicates name and supports swipe to delete', (
    tester,
  ) async {
    final mockService = _MockLogService();
    when(
      () => mockService.deleteLog(any(), fromServer: any(named: 'fromServer')),
    ).thenAnswer((_) async => true);

    await tester.pumpWidget(
      wrap(
        isAdmin: true,
        overrides: [
          deviceLoginLogServiceProvider.overrideWithValue(mockService),
          loginDeviceLogsProvider.overrideWith((ref) async => sampleLogs),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Timeline'));
    await tester.pumpAndSettle();

    // Deduplicated emulator name renders once, not twice.
    expect(find.text('sdk_gphone64_x86_64'), findsOneWidget);
    expect(
      find.text('sdk_gphone64_x86_64 sdk_gphone64_x86_64'),
      findsNothing,
    );

    // Swipe left to delete log_2 (Google Pixel 8 Pro).
    await tester.fling(
      find.byKey(const ValueKey('log_log_2')),
      const Offset(-600, 0),
      1000,
    );
    await tester.pumpAndSettle();

    verify(() => mockService.deleteLog('log_2', fromServer: true)).called(1);
    expect(find.text('Google Pixel 8 Pro'), findsNothing);
  });
}
