import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/app_theme.dart';
import '../../core/firebase_data_service.dart';
import '../common/ui_helpers.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Chat Petugas')),
        body: const GuestChatScreen(),
      );
}

class GuestChatScreen extends StatefulWidget {
  const GuestChatScreen({super.key});
  @override
  State<GuestChatScreen> createState() => _GuestChatScreenState();
}

class _GuestChatScreenState extends State<GuestChatScreen> {
  final input = TextEditingController();
  final firebase = FirebaseDataService.instance;
  String? guestId;
  bool loading = true;
  bool sending = false;
  String? error;
  List<dynamic> messages = [];

  @override
  void initState() {
    super.initState();
    init();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> init() async {
    await firebase.ensureAnonymousSession();
    guestId = FirebaseAuth.instance.currentUser?.uid;
    await load();
  }

  Future<void> load() async {
    if (guestId == null) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await firebase.guestMessages(guestId!);
      if (mounted) setState(() => messages = data);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty || guestId == null) return;
    setState(() => sending = true);
    try {
      await firebase.sendGuestMessage(guestId!, text);
      input.clear();
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Expanded(
            child: loading
                ? loadingView()
                : error != null
                    ? Padding(padding: const EdgeInsets.all(16), child: errorView(error!, retry: load))
                    : messages.isEmpty
                        ? const EmptyState(
                            icon: Icons.support_agent,
                            title: 'Mulai percakapan',
                            message: 'Kirim pertanyaan kepada petugas SI PARIK BANGKA.',
                          )
                        : RefreshIndicator(
                            onRefresh: load,
                            child: ListView.builder(
                              reverse: true,
                              padding: const EdgeInsets.all(14),
                              itemCount: messages.length,
                              itemBuilder: (_, i) {
                                final m = Map<String, dynamic>.from(messages[messages.length - 1 - i] as Map);
                                final mine = '${m['sender_type']}' == 'guest';
                                return Align(
                                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    constraints: const BoxConstraints(maxWidth: 320),
                                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: mine ? AppColors.portalNavy : Colors.white,
                                      borderRadius: BorderRadius.circular(15),
                                      border: mine ? null : Border.all(color: AppColors.portalBorder),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (!mine)
                                          Text(
                                            '${m['sender_name_snapshot'] ?? 'Petugas'}',
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.portalAccent),
                                          ),
                                        Text('${m['message'] ?? ''}', style: TextStyle(color: mine ? Colors.white : AppColors.ink, height: 1.35)),
                                        Text(displayDate(m['created_at']), style: TextStyle(fontSize: 9, color: mine ? Colors.white60 : AppColors.inkSoft)),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
          _Composer(controller: input, sending: sending, onSend: send),
        ],
      );
}

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  const _Composer({required this.controller, required this.sending, required this.onSend});

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.portalBorder))),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  maxLines: 4,
                  minLines: 1,
                  onSubmitted: (_) => onSend(),
                  decoration: const InputDecoration(hintText: 'Tulis pesan ke petugas…', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: sending ? null : onSend,
                icon: sending
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send),
              ),
            ],
          ),
        ),
      );
}
