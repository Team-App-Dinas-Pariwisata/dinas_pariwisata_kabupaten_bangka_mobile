import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';

class StaffChatScreen extends StatefulWidget {
  const StaffChatScreen({super.key});

  @override
  State<StaffChatScreen> createState() => _StaffChatScreenState();
}

class _StaffChatScreenState extends State<StaffChatScreen> {
  bool loading = true;
  String? error;
  List<dynamic> items = [];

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
      final response = await ApiClient.instance.get('/api/chat/staff');
      if (mounted) setState(() => items = response['data'] as List? ?? []);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return loadingView();
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (error != null)
            errorView(error!, retry: load)
          else if (items.isEmpty)
            const EmptyState(
              icon: Icons.mark_chat_unread_outlined,
              title: 'Belum ada percakapan',
              message: 'Pesan dari pengunjung portal akan tampil di sini.',
            )
          else
            ...items.map((x) {
              final item = Map<String, dynamic>.from(x as Map);
              final unread = int.tryParse('${item['unread_count'] ?? 0}') ?? 0;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('#${item['id']}')),
                  title: Text(
                    'Pengunjung #${item['id']}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${item['last_message'] ?? 'Belum ada pesan'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: unread > 0
                      ? Badge(
                          label: Text('$unread'),
                          child: const Icon(Icons.chat_bubble_outline),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StaffConversationScreen(
                          id: int.parse('${item['id']}'),
                        ),
                      ),
                    );
                    load();
                  },
                ),
              );
            }),
        ],
      ),
    );
  }
}

class StaffConversationScreen extends StatefulWidget {
  final int id;
  const StaffConversationScreen({super.key, required this.id});

  @override
  State<StaffConversationScreen> createState() => _StaffConversationScreenState();
}

class _StaffConversationScreenState extends State<StaffConversationScreen> {
  final input = TextEditingController();
  bool loading = true;
  bool sending = false;
  List<dynamic> messages = [];
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final response = await ApiClient.instance.get(
        '/api/chat/staff',
        query: {'conversation_id': widget.id},
      );
      final list = (response['data'] as Map?)?['messages'] as List? ?? [];
      if (mounted) setState(() => messages = list);
      if (list.isNotEmpty) {
        final last = Map<String, dynamic>.from(list.last as Map);
        await ApiClient.instance.patch(
          '/api/chat/staff',
          data: {
            'conversation_id': widget.id,
            'last_read_message_id': last['id'],
          },
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    setState(() => sending = true);
    try {
      await ApiClient.instance.post(
        '/api/chat/staff',
        data: {'conversation_id': widget.id, 'message': text},
      );
      input.clear();
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Percakapan #${widget.id}'),
        actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
      ),
      body: Column(
        children: [
          Expanded(
            child: loading
                ? loadingView()
                : error != null
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: errorView(error!, retry: load),
                      )
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(14),
                        itemCount: messages.length,
                        itemBuilder: (_, i) {
                          final message = Map<String, dynamic>.from(
                            messages[messages.length - 1 - i] as Map,
                          );
                          final mine = '${message['sender_type']}' == 'staff';
                          return Align(
                            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 320),
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: mine ? AppColors.portalNavy : Colors.white,
                                borderRadius: BorderRadius.circular(15),
                                border: mine ? null : Border.all(color: AppColors.portalBorder),
                              ),
                              child: Text(
                                '${message['message'] ?? ''}',
                                style: TextStyle(
                                  color: mine ? Colors.white : AppColors.ink,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: input,
                      maxLines: 4,
                      minLines: 1,
                      decoration: const InputDecoration(hintText: 'Tulis balasan…'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: sending ? null : send,
                    icon: sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
