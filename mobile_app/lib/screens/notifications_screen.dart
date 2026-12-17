import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/current_user.dart';
import '../services/api_service.dart';
import '../theme/glass_theme.dart';
import '../theme/tesla_theme.dart';

/// In-app notification feed, backed by a Firestore `notifications`
/// collection. Shows personal notifications plus broadcasts targeted at all
/// users. Tapping an item marks it as read.
class NotificationsScreen extends StatefulWidget {
  final CurrentUser user;

  const NotificationsScreen({super.key, required this.user});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>>? _notifications;
  bool _loading = true;
  String? _error;

  int get _unreadCount =>
      _notifications?.where((n) => n['read'] != true).length ?? 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final notifications =
          await ApiService.getNotifications(widget.user.uid);
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _markRead(Map<String, dynamic> notification) async {
    if (notification['read'] == true) return;
    await ApiService.markNotificationRead(notification['id']);
    setState(() => notification['read'] = true);
  }

  Future<void> _markAllRead() async {
    final items = _notifications ?? const [];
    for (final n in items.where((n) => n['read'] != true)) {
      await ApiService.markNotificationRead(n['id']);
    }
    setState(() {
      for (final n in items) {
        n['read'] = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Notifications'),
        actions: [
          if (_unreadCount > 0)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: GlassBackground(
        child: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    final scheme = Theme.of(context).colorScheme;

    if (_loading) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          SkeletonBox(width: double.infinity, height: 84),
          SizedBox(height: 10),
          SkeletonBox(width: double.infinity, height: 84),
          SizedBox(height: 10),
          SkeletonBox(width: double.infinity, height: 84),
        ],
      );
    }

    if (_error != null) {
      return TeslaEmptyState(
        icon: Icons.notifications_off_outlined,
        title: 'Could not load notifications.',
        message: _error,
        action: TeslaButton(
          isSecondary: true,
          onPressed: _load,
          child: const Text('Retry'),
        ),
      );
    }

    final notifications = _notifications ?? const <Map<String, dynamic>>[];
    if (notifications.isEmpty) {
      return TeslaEmptyState(
        icon: Icons.notifications_none,
        title: 'You have no notifications yet.',
        message: 'Alerts about your attendance will show up here.',
        action: TeslaButton(
          isSecondary: true,
          onPressed: _load,
          child: const Text('Refresh'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: notifications.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final n = notifications[index];
          final isRead = n['read'] == true;
          final rawCreated = n['created_at'];
          DateTime? created;
          if (rawCreated is Timestamp) {
            created = rawCreated.toDate();
          } else if (rawCreated is DateTime) {
            created = rawCreated;
          }
          final time = _formatTime(created);
          final accent = isRead ? scheme.onSurfaceVariant : scheme.primary;
          return GlassCard(
            blur: false,
            padding: const EdgeInsets.all(14),
            onTap: () => _markRead(n),
            borderColor: isRead
                ? GlassConfig.of(context).border
                : scheme.primary.withValues(alpha: 0.45),
            child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _iconFor(n['type']),
                          color: accent,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              n['title'] ?? '',
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontWeight:
                                    isRead ? FontWeight.w500 : FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            if ((n['body'] ?? '').toString().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  n['body'].toString(),
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            if (time.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  time,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!isRead)
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: TeslaTheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
],
              ),
          );
        },
      ),
    );
  }

  IconData _iconFor(String? type) {
    switch (type) {
      case 'checkin':
        return Icons.login;
      case 'checkout':
        return Icons.logout;
      case 'late':
        return Icons.schedule;
      case 'broadcast':
        return Icons.campaign_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.year == now.year &&
        dt.month == now.month &&
        dt.day == now.day) {
      return 'Today at ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}'
        ' ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}