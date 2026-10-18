import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import 'ui_helpers.dart';

class NotificationsSheet extends StatefulWidget {
  final VoidCallback? onNotificationHandled;
  final Function(String type, int id)? onOpenSubmission;

  const NotificationsSheet({
    super.key,
    this.onNotificationHandled,
    this.onOpenSubmission,
  });

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onNotificationHandled,
    Function(String type, int id)? onOpenSubmission,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NotificationsSheet(
        onNotificationHandled: onNotificationHandled,
        onOpenSubmission: onOpenSubmission,
      ),
    );
  }

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  bool loading = true;
  String? error;
  List<dynamic> items = [];
  int unreadCount = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final res = await ApiClient.instance.get('/api/notifications');
      if (mounted) {
        setState(() {
          items = res['data'] as List? ?? [];
          unreadCount = int.tryParse('${res['unreadCount'] ?? 0}') ?? 0;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await ApiClient.instance.patch('/api/notifications', data: {'all': true});
      if (mounted) {
        setState(() {
          items = items.map((x) {
            final m = Map<String, dynamic>.from(x as Map);
            m['is_read'] = 1;
            return m;
          }).toList();
          unreadCount = 0;
        });
      }
      widget.onNotificationHandled?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menandai notifikasi: $e')),
        );
      }
    }
  }

  Future<void> handleItemTap(Map<String, dynamic> item) async {
    final id = int.tryParse('${item['id'] ?? 0}') ?? 0;
    final isRead = '${item['is_read']}' == '1';

    if (!isRead && id > 0) {
      try {
        await ApiClient.instance.patch('/api/notifications', data: {'id': id});
        if (mounted) {
          setState(() {
            item['is_read'] = 1;
            unreadCount = (unreadCount - 1).clamp(0, 999);
          });
        }
        widget.onNotificationHandled?.call();
      } catch (_) {}
    }

    final refType = '${item['referensi_tipe'] ?? ''}'.trim();
    final refId = int.tryParse('${item['referensi_id'] ?? ''}');

    if (refType.isNotEmpty && refId != null && refId > 0 && widget.onOpenSubmission != null) {
      Navigator.pop(context);
      widget.onOpenSubmission!(refType, refId);
    }
  }

  IconData _iconFor(Map<String, dynamic> item) {
    final title = '${item['judul'] ?? ''}'.toLowerCase();
    if (title.contains('disetujui')) return Icons.check_circle_outline;
    if (title.contains('tolak') || title.contains('revisi')) return Icons.error_outline;
    if (title.contains('perbaiki')) return Icons.refresh;
    return Icons.notifications_none;
  }

  Color _colorFor(Map<String, dynamic> item) {
    final title = '${item['judul'] ?? ''}'.toLowerCase();
    if (title.contains('disetujui')) return AppColors.success;
    if (title.contains('tolak') || title.contains('revisi')) return AppColors.danger;
    if (title.contains('perbaiki')) return AppColors.warning;
    return AppColors.tealDark;
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (_, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
                child: Row(
                  children: [
                    const Icon(Icons.notifications_active_outlined, color: AppColors.tealDark),
                    const SizedBox(width: 8),
                    const Text(
                      'Notifikasi',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    if (unreadCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.teal,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$unreadCount baru',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (unreadCount > 0)
                      TextButton(
                        onPressed: markAllAsRead,
                        child: const Text('Tandai dibaca', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: loading
                    ? loadingView('Memuat notifikasi…')
                    : error != null
                        ? Padding(
                            padding: const EdgeInsets.all(20),
                            child: errorView(error!, retry: load),
                          )
                        : items.isEmpty
                            ? const EmptyState(
                                icon: Icons.notifications_off_outlined,
                                title: 'Belum ada notifikasi',
                                message: 'Pemberitahuan aktivitas pengajuan akan muncul di sini.',
                              )
                            : RefreshIndicator(
                                onRefresh: load,
                                child: ListView.separated(
                                  controller: scrollController,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  itemCount: items.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                                  itemBuilder: (_, i) {
                                    final item = Map<String, dynamic>.from(items[i] as Map);
                                    final isUnread = '${item['is_read']}' == '0';
                                    final icon = _iconFor(item);
                                    final iconColor = _colorFor(item);
                                    final hasRef = '${item['referensi_tipe'] ?? ''}'.isNotEmpty && item['referensi_id'] != null;

                                    return Card(
                                      color: isUnread ? const Color(0xFFF0F9FA) : Colors.white,
                                      elevation: isUnread ? 1 : 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        side: BorderSide(
                                          color: isUnread ? AppColors.aqua.withValues(alpha: 0.5) : AppColors.portalBorder,
                                        ),
                                      ),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () => handleItemTap(item),
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                width: 38,
                                                height: 38,
                                                decoration: BoxDecoration(
                                                  color: iconColor.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                child: Icon(icon, color: iconColor, size: 20),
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
                                                            '${item['judul'] ?? 'Notifikasi'}',
                                                            style: TextStyle(
                                                              fontSize: 14,
                                                              fontWeight: isUnread ? FontWeight.w800 : FontWeight.w700,
                                                              color: AppColors.ink,
                                                            ),
                                                          ),
                                                        ),
                                                        if (isUnread)
                                                          Container(
                                                            width: 8,
                                                            height: 8,
                                                            margin: const EdgeInsets.only(left: 6),
                                                            decoration: const BoxDecoration(
                                                              color: AppColors.teal,
                                                              shape: BoxShape.circle,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      '${item['pesan'] ?? ''}',
                                                      style: const TextStyle(
                                                        fontSize: 12.5,
                                                        color: AppColors.inkSoft,
                                                        height: 1.35,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Row(
                                                      children: [
                                                        Text(
                                                          displayDate(item['created_at']),
                                                          style: TextStyle(
                                                            fontSize: 11,
                                                            color: Colors.grey.shade500,
                                                          ),
                                                        ),
                                                        if (hasRef) ...[
                                                          const Spacer(),
                                                          Text(
                                                            'Buka pengajuan →',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight: FontWeight.w700,
                                                              color: AppColors.tealDark,
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
              ),
            ],
          ),
        );
      },
    );
  }
}
