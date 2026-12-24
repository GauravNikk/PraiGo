import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shimmer_ui/shimmer_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../hangouts/presentation/providers/hangout_providers.dart';
import '../../../hangouts/presentation/widgets/empty_state_view.dart';
import '../../data/datasources/device_login_log_service.dart';
import '../../domain/entities/login_device_log.dart';
import '../providers/auth_providers.dart';

enum _LogViewMode { timeline, grouped }

class _UserLogGroup {
  const _UserLogGroup({
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.logs,
    required this.loginCount,
    required this.logoutCount,
    required this.deviceCount,
    required this.lastSeenAt,
  });

  final String userId;
  final String userName;
  final String userEmail;
  final List<LoginDeviceLog> logs;
  final int loginCount;
  final int logoutCount;
  final int deviceCount;
  final DateTime lastSeenAt;
}

class AdminDeviceLogsScreen extends ConsumerStatefulWidget {
  const AdminDeviceLogsScreen({super.key});

  @override
  ConsumerState<AdminDeviceLogsScreen> createState() =>
      _AdminDeviceLogsScreenState();
}

class _AdminDeviceLogsScreenState extends ConsumerState<AdminDeviceLogsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  _LogViewMode _viewMode = _LogViewMode.grouped;
  final Set<String> _deletedIds = {};
  final Set<String> _expandedUserIds = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(_deletedIds.clear);
    ref.invalidate(loginDeviceLogsProvider);
    await ref.read(loginDeviceLogsProvider.future);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _deleteSingleLog(
    LoginDeviceLog log, {
    required bool fromServer,
  }) async {
    // Update tree synchronously so Dismissible never remains mounted after dismiss.
    setState(() => _deletedIds.add(log.id));
    unawaited(HapticFeedback.lightImpact());

    final ok = await ref
        .read(deviceLoginLogServiceProvider)
        .deleteLog(log.id, fromServer: fromServer);
    if (!mounted) return;
    if (!ok) {
      setState(() => _deletedIds.remove(log.id));
      _toast('Could not delete from server. Re-run updated schema.sql.');
    } else {
      _toast('Removed ${log.isLogout ? 'logout' : 'login'} record');
    }
  }

  Future<bool> _confirmDeleteGroup(_UserLogGroup group) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete user logs?'),
        content: Text(
          'Delete all ${group.logs.length} login/logout record(s) for ${group.userName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.colors.statusError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _deleteUserGroup(
    _UserLogGroup group, {
    required bool fromServer,
  }) async {
    final ids = group.logs.map((e) => e.id).toSet();
    setState(() => _deletedIds.addAll(ids));
    unawaited(HapticFeedback.mediumImpact());

    final ok = await ref
        .read(deviceLoginLogServiceProvider)
        .deleteLogsForUser(group.userId, fromServer: fromServer);
    if (!mounted) return;
    if (!ok) {
      setState(() => _deletedIds.removeAll(ids));
      _toast('Could not delete from server. Re-run updated schema.sql.');
    } else {
      _toast('Deleted ${ids.length} log(s) for ${group.userName}');
    }
  }

  List<_UserLogGroup> _buildGroups(List<LoginDeviceLog> logs) {
    final byUser = <String, List<LoginDeviceLog>>{};
    for (final log in logs) {
      final key = log.userId.isNotEmpty ? log.userId : log.userEmail;
      byUser.putIfAbsent(key, () => []).add(log);
    }

    final groups = <_UserLogGroup>[];
    for (final entry in byUser.entries) {
      final userLogs = entry.value
        ..sort((a, b) => b.loginAt.compareTo(a.loginAt));
      final latest = userLogs.first;
      final logins = userLogs.where((l) => !l.isLogout).length;
      final logouts = userLogs.where((l) => l.isLogout).length;
      final devices = userLogs
          .map((l) => '${_cleanDeviceName(l)}|${l.deviceModel}')
          .toSet()
          .length;

      groups.add(
        _UserLogGroup(
          userId: latest.userId,
          userName: latest.userName,
          userEmail: latest.userEmail,
          logs: userLogs,
          loginCount: logins,
          logoutCount: logouts,
          deviceCount: devices,
          lastSeenAt: latest.loginAt,
        ),
      );
    }

    groups.sort((a, b) => b.lastSeenAt.compareTo(a.lastSeenAt));
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMainAdmin = ref.watch(isMainAdminProvider);

    if (!isMainAdmin) {
      return Scaffold(
        backgroundColor: c.bgCanvas,
        appBar: AppBar(title: const Text('Restricted')),
        body: EmptyStateView(
          icon: Icons.lock_outline_rounded,
          title: 'Admin access only',
          subtitle: 'This screen is restricted to main admin accounts.',
          actionLabel: 'Back to feed',
          onAction: () => context.goNamed(AppRoutes.feed),
        ),
      );
    }

    final logsAsync = ref.watch(loginDeviceLogsProvider);
    final sourceLabel = logsAsync.valueOrNull == null
        ? null
        : (logsAsync.valueOrNull!.fromServer ? 'Live DB' : 'Local');

    return Scaffold(
      backgroundColor: c.bgCanvas,
      appBar: AppBar(
        backgroundColor: c.bgCanvas,
        surfaceTintColor: Colors.transparent,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: c.accentVolt,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'ADMIN',
                style: AppTypography.mono(
                  c.accentVoltInk,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Device logs',
              style: AppTypography.cardTitle(c, fontSize: 17),
            ),
          ],
        ),
        actions: [
          if (sourceLabel != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.bgSurfaceAlt,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.borderSubtle),
                  ),
                  child: Text(
                    sourceLabel,
                    style: AppTypography.mono(c.textSecondary, fontSize: 10.5),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppConstants.maxContentWidth,
            ),
            child: RefreshIndicator(
              color: c.accentPrimary,
              backgroundColor: c.bgSurface,
              onRefresh: _refresh,
              child: logsAsync.when(
                loading: () => _LoadingSkeleton(c: c),
                error: (_, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: 420,
                      child: EmptyStateView(
                        icon: Icons.devices_other_rounded,
                        title: 'Could not load login logs',
                        subtitle: 'Pull down or tap retry to load again.',
                        actionLabel: 'Retry',
                        onAction: _refresh,
                      ),
                    ),
                  ],
                ),
                data: (result) => _buildContent(c, result),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(AppColors c, DeviceLogsResult result) {
    final visibleLogs = result.logs
        .where((l) => !_deletedIds.contains(l.id))
        .toList(growable: false);

    final cleanQuery = _query.trim().toLowerCase();
    final filtered = cleanQuery.isEmpty
        ? visibleLogs
        : visibleLogs
              .where(
                (log) =>
                    log.deviceName.toLowerCase().contains(cleanQuery) ||
                    log.deviceModel.toLowerCase().contains(cleanQuery) ||
                    log.userName.toLowerCase().contains(cleanQuery) ||
                    log.userEmail.toLowerCase().contains(cleanQuery) ||
                    log.platform.toLowerCase().contains(cleanQuery) ||
                    log.eventType.toLowerCase().contains(cleanQuery),
              )
              .toList(growable: false);

    final totalLogins = visibleLogs.where((l) => !l.isLogout).length;
    final totalLogouts = visibleLogs.where((l) => l.isLogout).length;
    final totalUsers = visibleLogs
        .map((l) => l.userId.isNotEmpty ? l.userId : l.userEmail)
        .toSet()
        .length;
    final groups = _buildGroups(filtered);

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        c: c,
                        label: 'LOGINS',
                        value: '$totalLogins',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        c: c,
                        label: 'LOGOUTS',
                        value: '$totalLogouts',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        c: c,
                        label: 'USERS',
                        value: '$totalUsers',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search user, device, model, or login/logout...',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: c.textSecondary,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _ModePill(
                      c: c,
                      label: 'By user',
                      icon: Icons.people_outline_rounded,
                      selected: _viewMode == _LogViewMode.grouped,
                      onTap: () =>
                          setState(() => _viewMode = _LogViewMode.grouped),
                    ),
                    const SizedBox(width: 8),
                    _ModePill(
                      c: c,
                      label: 'Timeline',
                      icon: Icons.format_list_bulleted_rounded,
                      selected: _viewMode == _LogViewMode.timeline,
                      onTap: () =>
                          setState(() => _viewMode = _LogViewMode.timeline),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Swipe any card left or right to delete',
                  style: AppTypography.mono(c.textSecondary, fontSize: 10.5),
                ),
                if (!result.fromServer) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.statusLow.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: c.statusLow.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      'Showing on-device logs. Run updated supabase/schema.sql to sync all logins & logouts.',
                      style: AppTypography.body(c, fontSize: 12)
                          .copyWith(color: c.textPrimary),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyStateView(
              icon: Icons.devices_rounded,
              title: cleanQuery.isEmpty
                  ? 'No login records yet'
                  : 'No matching records',
              subtitle: cleanQuery.isEmpty
                  ? 'Device names, models, and login/logout times appear here.'
                  : 'Try another user, device name, or model.',
            ),
          )
        else if (_viewMode == _LogViewMode.grouped)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            sliver: SliverList.separated(
              itemCount: groups.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final group = groups[i];
                final keyId = group.userId.isNotEmpty
                    ? group.userId
                    : group.userEmail;
                final expanded = _expandedUserIds.contains(keyId);
                return Dismissible(
                  key: ValueKey('group_$keyId'),
                  direction: DismissDirection.horizontal,
                  background: _SwipeDeleteBackground(
                    c: c,
                    alignment: Alignment.centerLeft,
                    label: 'Delete all',
                  ),
                  secondaryBackground: _SwipeDeleteBackground(
                    c: c,
                    alignment: Alignment.centerRight,
                    label: 'Delete all',
                  ),
                  confirmDismiss: (_) => _confirmDeleteGroup(group),
                  onDismissed: (_) => _deleteUserGroup(
                    group,
                    fromServer: result.fromServer,
                  ),
                  child: _UserGroupCard(
                    c: c,
                    group: group,
                    expanded: expanded,
                    onToggleExpand: () {
                      setState(() {
                        if (expanded) {
                          _expandedUserIds.remove(keyId);
                        } else {
                          _expandedUserIds.add(keyId);
                        }
                      });
                    },
                    onDeleteLog: (log) => _deleteSingleLog(
                      log,
                      fromServer: result.fromServer,
                    ),
                  ),
                );
              },
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            sliver: SliverList.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final log = filtered[i];
                return Dismissible(
                  key: ValueKey('log_${log.id}'),
                  direction: DismissDirection.horizontal,
                  background: _SwipeDeleteBackground(
                    c: c,
                    alignment: Alignment.centerLeft,
                  ),
                  secondaryBackground: _SwipeDeleteBackground(
                    c: c,
                    alignment: Alignment.centerRight,
                  ),
                  onDismissed: (_) => _deleteSingleLog(
                    log,
                    fromServer: result.fromServer,
                  ),
                  child: _DeviceLogCard(c: c, log: log),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.c,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final AppColors c;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.textPrimary : c.bgSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? c.textPrimary : c.borderSubtle,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? c.bgCanvas : c.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.label(c, fontSize: 13).copyWith(
                color: selected ? c.bgCanvas : c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwipeDeleteBackground extends StatelessWidget {
  const _SwipeDeleteBackground({
    required this.c,
    required this.alignment,
    this.label = 'Delete',
  });

  final AppColors c;
  final Alignment alignment;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isLeft = alignment == Alignment.centerLeft;
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: c.statusError,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isLeft) ...[
            Text(
              label,
              style: AppTypography.label(c, fontSize: 13)
                  .copyWith(color: Colors.white),
            ),
            const SizedBox(width: 8),
          ],
          const Icon(Icons.delete_outline_rounded, color: Colors.white),
          if (isLeft) ...[
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTypography.label(c, fontSize: 13)
                  .copyWith(color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }
}

class _UserGroupCard extends StatelessWidget {
  const _UserGroupCard({
    required this.c,
    required this.group,
    required this.expanded,
    required this.onToggleExpand,
    required this.onDeleteLog,
  });

  final AppColors c;
  final _UserLogGroup group;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final ValueChanged<LoginDeviceLog> onDeleteLog;

  static final _fmt = DateFormat('dd MMM · h:mm a');

  @override
  Widget build(BuildContext context) {
    final initial = group.userName.isNotEmpty
        ? group.userName[0].toUpperCase()
        : '?';

    return Container(
      decoration: BoxDecoration(
        color: c.bgSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onToggleExpand,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: c.accentVolt,
                        child: Text(
                          initial,
                          style: AppTypography.label(c, fontSize: 15)
                              .copyWith(color: c.accentVoltInk),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.label(c, fontSize: 15),
                            ),
                            if (group.userEmail.isNotEmpty)
                              Text(
                                group.userEmail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.body(c, fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        expanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: c.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _CountChip(
                        c: c,
                        text: '${group.loginCount} login${group.loginCount == 1 ? '' : 's'}',
                        tint: c.statusOpen,
                      ),
                      _CountChip(
                        c: c,
                        text: '${group.logoutCount} logout${group.logoutCount == 1 ? '' : 's'}',
                        tint: c.statusLow,
                      ),
                      _TagChip(
                        c: c,
                        text: '${group.deviceCount} device${group.deviceCount == 1 ? '' : 's'}',
                      ),
                      _TagChip(
                        c: c,
                        text: 'Last ${_fmt.format(group.lastSeenAt.toLocal())}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: c.borderSubtle),
            for (var i = 0; i < group.logs.length; i++) ...[
              Dismissible(
                key: ValueKey('group_item_${group.logs[i].id}'),
                direction: DismissDirection.horizontal,
                background: _SwipeDeleteBackground(
                  c: c,
                  alignment: Alignment.centerLeft,
                ),
                secondaryBackground: _SwipeDeleteBackground(
                  c: c,
                  alignment: Alignment.centerRight,
                ),
                onDismissed: (_) => onDeleteLog(group.logs[i]),
                child: _CompactLogRow(c: c, log: group.logs[i]),
              ),
              if (i != group.logs.length - 1)
                Divider(height: 1, indent: 16, color: c.borderSubtle),
            ],
          ],
        ],
      ),
    );
  }
}

class _CompactLogRow extends StatelessWidget {
  const _CompactLogRow({required this.c, required this.log});

  final AppColors c;
  final LoginDeviceLog log;

  static final _fmt = DateFormat('dd MMM yyyy · h:mm:ss a');

  @override
  Widget build(BuildContext context) {
    final badgeTint = log.isLogout ? c.statusLow : c.statusOpen;
    return Container(
      color: c.bgSurface,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          _EventBadge(c: c, isLogout: log.isLogout, tint: badgeTint),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _cleanDeviceName(log),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label(c, fontSize: 13),
                ),
                Text(
                  '${log.deviceModel} · ${log.platform}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(c.textSecondary, fontSize: 10.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _fmt.format(log.loginAt.toLocal()),
            style: AppTypography.mono(c.textSecondary, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.c,
    required this.label,
    required this.value,
  });

  final AppColors c;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: c.bgSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.mono(c.textSecondary, fontSize: 9.5),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.cardTitle(c, fontSize: 18),
          ),
        ],
      ),
    );
  }
}

class _DeviceLogCard extends StatelessWidget {
  const _DeviceLogCard({required this.c, required this.log});

  final AppColors c;
  final LoginDeviceLog log;

  static final _fmt = DateFormat('dd MMM yyyy · h:mm:ss a');

  IconData _platformIcon(String platform) {
    final p = platform.toLowerCase();
    if (p.contains('android')) return Icons.phone_android_rounded;
    if (p.contains('ios') || p.contains('iphone') || p.contains('ipad')) {
      return Icons.phone_iphone_rounded;
    }
    if (p.contains('mac') || p.contains('windows') || p.contains('linux')) {
      return Icons.laptop_mac_rounded;
    }
    if (p.contains('web')) return Icons.language_rounded;
    return Icons.devices_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final badgeTint = log.isLogout ? c.statusLow : c.statusOpen;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.bgSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: badgeTint.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _platformIcon(log.platform),
              color: badgeTint,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _cleanDeviceName(log),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label(c, fontSize: 14.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _EventBadge(c: c, isLogout: log.isLogout, tint: badgeTint),
                  ],
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _TagChip(c: c, text: 'Model: ${log.deviceModel}'),
                    _TagChip(c: c, text: log.platform),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  log.userEmail.isNotEmpty
                      ? '${log.userName} · ${log.userEmail}'
                      : log.userName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body(c, fontSize: 12.5),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 13,
                      color: c.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _fmt.format(log.loginAt.toLocal()),
                      style: AppTypography.mono(c.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EventBadge extends StatelessWidget {
  const _EventBadge({
    required this.c,
    required this.isLogout,
    required this.tint,
  });

  final AppColors c;
  final bool isLogout;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isLogout ? 'LOGOUT' : 'LOGIN',
        style: AppTypography.mono(
          tint,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.c,
    required this.text,
    required this.tint,
  });

  final AppColors c;
  final String text;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppTypography.mono(
          tint,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.c, required this.text});

  final AppColors c;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.bgSurfaceAlt,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppTypography.mono(c.textSecondary, fontSize: 10.5),
      ),
    );
  }
}

class _LoadingSkeleton extends StatelessWidget {
  const _LoadingSkeleton({required this.c});

  final AppColors c;

  @override
  Widget build(BuildContext context) {
    return AutoShimmerScope(
      isLoading: true,
      direction: AutoShimmerDirection.diagonal,
      baseColor: c.bgSurfaceAlt,
      highlightColor: c.bgSurface,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              Expanded(child: _StatCard(c: c, label: 'LOGINS', value: '00')),
              const SizedBox(width: 10),
              Expanded(child: _StatCard(c: c, label: 'LOGOUTS', value: '00')),
              const SizedBox(width: 10),
              Expanded(child: _StatCard(c: c, label: 'USERS', value: '00')),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < 4; i++) ...[
            _DeviceLogCard(
              c: c,
              log: LoginDeviceLog(
                id: 'sk_$i',
                userId: 'u',
                userName: 'Loading User',
                userEmail: 'user@test.in',
                deviceName: 'Pixel 8 Pro Device',
                deviceModel: 'GC3VE',
                platform: 'Android 14',
                loginAt: DateTime(2026, 12, 24, 16, 0),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

String _cleanDeviceName(LoginDeviceLog log) {
  final raw = log.deviceName.trim();
  final parts = raw.split(RegExp(r'\s+'));
  if (parts.length == 2 && parts[0].toLowerCase() == parts[1].toLowerCase()) {
    return parts[0];
  }
  return raw;
}
