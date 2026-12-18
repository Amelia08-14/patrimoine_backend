import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  static Future<int> unreadCount() async {
    try {
      final res = await Api.instance.dio.get('/notifications/unread-count');
      return (res.data['count'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Api.instance.dio.get('/notifications');
      items = (res.data as List).cast<Map>();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  IconData _icon(String? type) {
    switch (type) {
      case 'ANNOUNCE_VALIDATED':
        return Icons.check_circle_rounded;
      case 'ANNOUNCE_REJECTED':
        return Icons.cancel_rounded;
      case 'MESSAGE':
        return Icons.chat_bubble_rounded;
      case 'RESEARCH_MATCH':
        return Icons.travel_explore_rounded;
      case 'POINTS_EXPIRING':
        return Icons.stars_rounded;
    }
    return Icons.notifications_rounded;
  }

  Color _color(String? type) {
    switch (type) {
      case 'ANNOUNCE_VALIDATED':
        return const Color(0xFF22C55E);
      case 'ANNOUNCE_REJECTED':
        return AppColors.danger;
      case 'POINTS_EXPIRING':
        return const Color(0xFFF59E0B);
    }
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (items.any((n) => n['isRead'] != true))
            TextButton(
              onPressed: () async {
                try {
                  await Api.instance.dio.post('/notifications/read-all');
                } catch (_) {
                  return;
                }
                setState(() {
                  for (final n in items) {
                    n['isRead'] = true;
                  }
                });
              },
              child: const Text('Tout lire'),
            ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : items.isEmpty
              ? const EmptyState(icon: Icons.notifications_off_outlined, title: 'Aucune notification')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final n = items[i];
                      final unread = n['isRead'] != true;
                      final date = DateTime.tryParse(n['createdAt']?.toString() ?? '');
                      return GestureDetector(
                        onTap: () {
                          if (unread) {
                            Api.instance.dio.patch('/notifications/${n['id']}/read').ignore();
                            setState(() => n['isRead'] = true);
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: unread ? Colors.white : Colors.white.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: unread ? AppColors.primary.withValues(alpha: 0.4) : AppColors.border),
                          ),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: _color(n['type']).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(_icon(n['type']), color: _color(n['type'])),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text((n['title'] ?? '').toString(),
                                    style: TextStyle(
                                        fontWeight: unread ? FontWeight.w700 : FontWeight.w600, color: AppColors.secondary)),
                                if ((n['body'] ?? '').toString().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(n['body'].toString(), style: const TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.35)),
                                ],
                                if (date != null) ...[
                                  const SizedBox(height: 6),
                                  Text(DateFormat('d MMM y, HH:mm', 'fr').format(date.toLocal()),
                                      style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                                ],
                              ]),
                            ),
                            if (unread)
                              Container(
                                width: 9,
                                height: 9,
                                margin: const EdgeInsets.only(top: 4),
                                decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                              ),
                          ]),
                        ),
                      ).animate().fadeIn(delay: (40 * (i % 10)).ms).slideX(begin: 0.06);
                    },
                  ),
                ),
    );
  }
}
