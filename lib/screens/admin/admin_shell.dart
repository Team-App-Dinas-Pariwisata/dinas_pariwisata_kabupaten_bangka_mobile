import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../core/session_controller.dart';
import '../common/notifications_sheet.dart';
import '../common/ui_helpers.dart';

class AdminShell extends StatefulWidget {
  final SessionController session;
  const AdminShell({super.key, required this.session});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int index = 0;
  int unreadNotifs = 0;
  Timer? _notifTimer;

  static const _labels = [
    'Kelola Petugas',
    'Pengaturan Portal',
    'Arsip Notifikasi',
    // 'Status WhatsApp',
  ];

  @override
  void initState() {
    super.initState();
    _refreshUnreadNotifs();
    _notifTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _refreshUnreadNotifs(),
    );
  }

  @override
  void dispose() {
    _notifTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshUnreadNotifs() async {
    try {
      final res = await ApiClient.instance.get('/api/notifications');
      final count = int.tryParse('${res['unreadCount'] ?? 0}') ?? 0;
      if (mounted && count != unreadNotifs) {
        setState(() => unreadNotifs = count);
      }
    } catch (_) {}
  }

  void _openNotifications() {
    NotificationsSheet.show(
      context,
      onNotificationHandled: _refreshUnreadNotifs,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const AdminUsersScreen(),
      const AdminFeatureSettingsScreen(),
      const AdminNotificationsScreen(),
      const AdminWhatsAppScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_labels[index]),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Notifikasi',
            onPressed: _openNotifications,
            icon: Badge(
              isLabelVisible: unreadNotifs > 0,
              label: Text('$unreadNotifs'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Keluar',
            onPressed: () => widget.session.logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Image.asset('assets/images/logo.png', height: 42),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'ADMINISTRATOR\nSI PARIK BANGKA',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  itemCount: _labels.length,
                  itemBuilder: (_, i) => ListTile(
                    selected: index == i,
                    leading: Icon(_icon(i)),
                    title: Text(_labels[i]),
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => index = i);
                    },
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.danger),
                title: const Text('Keluar'),
                onTap: () async {
                  Navigator.pop(context);
                  await widget.session.logout();
                },
              ),
            ],
          ),
        ),
      ),
      body: IndexedStack(index: index, children: pages),
    );
  }

  IconData _icon(int i) => [
    Icons.manage_accounts_outlined,
    Icons.tune_outlined,
    Icons.mark_email_unread_outlined,
    Icons.chat_outlined,
  ][i];
}

// ==========================================
// 1. KELOLA PETUGAS (AdminUsersScreen)
// ==========================================
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  bool loading = true;
  String? error;
  List<dynamic> items = [];
  String search = '';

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
      final response = await ApiClient.instance.get('/api/admin/users');
      if (mounted) setState(() => items = response['data'] as List? ?? []);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> open([Map<String, dynamic>? item]) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _UserForm(initial: item),
    );
    if (changed == true) load();
  }

  Future<void> remove(Map<String, dynamic> item) async {
    final ok =
        await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Hapus pengguna?'),
            content: Text(
              '${item['name']} tidak dapat login lagi setelah data dihapus.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    try {
      final response = await ApiClient.instance.delete(
        '/api/admin/users',
        data: {'id': item['id']},
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${response['message']}')));
      }
      load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = items.where((x) {
      final item = Map<String, dynamic>.from(x as Map);
      final q = search.toLowerCase();
      return q.isEmpty ||
          '${item['name']} ${item['email']} ${item['phone'] ?? ''}'
              .toLowerCase()
              .contains(q);
    }).toList();

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            children: [
              const SectionTitle(
                eyebrow: 'ADMINISTRATOR',
                title: 'Akun petugas operasional',
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (v) => setState(() => search = v),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Cari nama, email, atau telepon',
                ),
              ),
              const SizedBox(height: 12),
              if (loading)
                loadingView()
              else if (error != null)
                errorView(error!, retry: load)
              else if (filtered.isEmpty)
                const EmptyState(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Belum ada pengguna',
                  message: 'Buat akun petugas untuk mengelola portal.',
                )
              else
                ...filtered.map((x) {
                  final item = Map<String, dynamic>.from(x as Map);
                  final rawName = '${item['name'] ?? '?'}';
                  final initial = rawName.isEmpty
                      ? '?'
                      : rawName.substring(0, 1).toUpperCase();
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text(initial)),
                      title: Text(
                        '${item['name'] ?? '-'}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${item['email'] ?? ''}\n${item['phone'] ?? '-'} • ${item['status'] == 'active' ? 'Aktif' : 'Nonaktif'}',
                      ),
                      isThreeLine: true,
                      onTap: () => open(item),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'edit') open(item);
                          if (value == 'delete') remove(item);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Hapus')),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton.extended(
            onPressed: () => open(),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Tambah Petugas'),
          ),
        ),
      ],
    );
  }
}

class _UserForm extends StatefulWidget {
  final Map<String, dynamic>? initial;
  const _UserForm({this.initial});

  @override
  State<_UserForm> createState() => _UserFormState();
}

class _UserFormState extends State<_UserForm> {
  final key = GlobalKey<FormState>();
  late final TextEditingController name;
  late final TextEditingController email;
  late final TextEditingController phone;
  late final TextEditingController password;
  String status = 'active';
  bool saving = false;

  bool get editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: '${widget.initial?['name'] ?? ''}');
    email = TextEditingController(text: '${widget.initial?['email'] ?? ''}');
    phone = TextEditingController(text: '${widget.initial?['phone'] ?? ''}');
    password = TextEditingController();
    status = '${widget.initial?['status'] ?? 'active'}';
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!key.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      final data = {
        'name': name.text.trim(),
        'email': email.text.trim(),
        'phone': phone.text.trim(),
        'password': password.text,
        'status': status,
      };
      final dynamic response = editing
          ? await ApiClient.instance.patch(
              '/api/admin/users',
              data: {'id': widget.initial!['id'], ...data},
            )
          : await ApiClient.instance.post('/api/admin/users', data: data);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${response['message']}')));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        18,
        18,
        18 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: key,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              editing ? 'Edit Petugas' : 'Tambah Petugas',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Nama'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Nama wajib diisi.' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) =>
                  v == null || !v.contains('@') ? 'Email tidak valid.' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Telepon'),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: password,
              obscureText: true,
              decoration: InputDecoration(
                labelText: editing
                    ? 'Kata sandi baru (opsional)'
                    : 'Kata sandi',
              ),
              validator: (v) {
                if (!editing && (v ?? '').length < 8) {
                  return 'Minimal 8 karakter.';
                }
                if (editing && (v ?? '').isNotEmpty && (v ?? '').length < 8) {
                  return 'Minimal 8 karakter.';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: const [
                DropdownMenuItem(value: 'active', child: Text('Aktif')),
                DropdownMenuItem(value: 'inactive', child: Text('Nonaktif')),
              ],
              onChanged: (v) => setState(() => status = v ?? 'active'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: saving ? null : save,
              child: Text(saving ? 'Menyimpan…' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 2. PENGATURAN PORTAL (AdminFeatureSettingsScreen)
// ==========================================
class AdminFeatureSettingsScreen extends StatefulWidget {
  const AdminFeatureSettingsScreen({super.key});

  @override
  State<AdminFeatureSettingsScreen> createState() =>
      _AdminFeatureSettingsScreenState();
}

class _AdminFeatureSettingsScreenState
    extends State<AdminFeatureSettingsScreen> {
  bool loading = true;
  String? error;
  bool savingToggle = false;
  bool savingWa = false;

  bool massDeleteEnabled = true;
  final waNumberController = TextEditingController();
  final waMessageController = TextEditingController();
  bool waEnabled = true;
  String? waPreviewUrl;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    waNumberController.dispose();
    waMessageController.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final res = await ApiClient.instance.get('/api/admin/settings');
      final d = Map<String, dynamic>.from(res['data'] as Map? ?? {});
      if (mounted) {
        setState(() {
          massDeleteEnabled =
              d['petugas_mass_delete_enabled'] == true ||
              d['petugas_mass_delete_enabled'] == 1;
          waNumberController.text = '${d['chat_whatsapp_number'] ?? ''}';
          waMessageController.text = '${d['chat_whatsapp_message'] ?? ''}';
          waEnabled =
              d['chat_whatsapp_enabled'] == true ||
              d['chat_whatsapp_enabled'] == 1;
          waPreviewUrl = d['chat_whatsapp_preview_url'] as String?;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> toggleMassDelete(bool nextValue) async {
    setState(() => savingToggle = true);
    try {
      final res = await ApiClient.instance.patch(
        '/api/admin/settings',
        data: {'petugas_mass_delete_enabled': nextValue},
      );
      if (mounted) {
        setState(() => massDeleteEnabled = nextValue);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${res['message'] ?? (nextValue ? 'Hapus massal diaktifkan.' : 'Hapus massal dinonaktifkan.')}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal mengubah setelan: $e')));
      }
    } finally {
      if (mounted) setState(() => savingToggle = false);
    }
  }

  Future<void> saveWhatsAppSettings() async {
    setState(() => savingWa = true);
    try {
      final res = await ApiClient.instance.patch(
        '/api/admin/settings',
        data: {
          'chat_whatsapp_number': waNumberController.text.trim(),
          'chat_whatsapp_message': waMessageController.text.trim(),
          'chat_whatsapp_enabled': waEnabled,
        },
      );
      if (mounted) {
        final d = Map<String, dynamic>.from(res['data'] as Map? ?? {});
        setState(() {
          waPreviewUrl = d['chat_whatsapp_preview_url'] as String?;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${res['message'] ?? 'Pengaturan WhatsApp disimpan.'}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menyimpan WhatsApp: $e')));
      }
    } finally {
      if (mounted) setState(() => savingWa = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return loadingView();
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: errorView(error!, retry: load),
      );
    }

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle(
            eyebrow: 'PORTAL CONTROL',
            title: 'Kebijakan Akses & Integrasi',
          ),
          const SizedBox(height: 14),

          // Card 1: Hapus Massal Petugas
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.delete_sweep,
                          color: Colors.red.shade700,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hapus Massal Pengajuan',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Izinkan staf petugas menghapus banyak pengajuan sekaligus.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkSoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: massDeleteEnabled,
                        onChanged: savingToggle ? null : toggleMassDelete,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: massDeleteEnabled
                          ? Colors.green.shade50
                          : Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: massDeleteEnabled
                            ? Colors.green.shade200
                            : Colors.amber.shade200,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          massDeleteEnabled
                              ? Icons.check_circle_outline
                              : Icons.warning_amber_rounded,
                          size: 18,
                          color: massDeleteEnabled
                              ? Colors.green.shade800
                              : Colors.amber.shade800,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            massDeleteEnabled
                                ? 'Status: AKTIF. Petugas dapat memilih dan menghapus pengajuan secara massal.'
                                : 'Status: NONAKTIF. Tombol hapus massal disembunyikan dan dicegah oleh backend.',
                            style: TextStyle(
                              fontSize: 12,
                              color: massDeleteEnabled
                                  ? Colors.green.shade900
                                  : Colors.amber.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Card 2: Pengaturan WhatsApp Chat Publik
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.chat_bubble_outline,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Konsultasi WhatsApp',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Nomor resmi untuk tombol konsultasi cepat di aplikasi.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.inkSoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: waEnabled,
                        onChanged: (v) => setState(() => waEnabled = v),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  TextField(
                    controller: waNumberController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor WhatsApp Hotline',
                      hintText: 'Contoh: 08123456789 atau 628123456789',
                      prefixIcon: Icon(Icons.phone_android),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: waMessageController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Pesan Pembuka Template',
                      hintText:
                          'Halo Admin SI PARIK BANGKA, saya ingin bertanya…',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: savingWa ? null : saveWhatsAppSettings,
                          icon: savingWa
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(
                            savingWa ? 'Menyimpan…' : 'Simpan WhatsApp',
                          ),
                        ),
                      ),
                      if (waPreviewUrl != null && waPreviewUrl!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final uri = Uri.parse(waPreviewUrl!);
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          },
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: const Text('Coba Link'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

// ==========================================
// 3. RIWAYAT NOTIFIKASI SISTEM (AdminNotificationsScreen)
// ==========================================
class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  bool loading = true;
  String? error;
  List<dynamic> items = [];
  Map<String, dynamic> stats = {};
  String search = '';
  String roleFilter = 'all';
  String jenisFilter = 'all';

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
      final query = <String, dynamic>{'page': 1, 'pageSize': 60};
      if (search.trim().isNotEmpty) query['search'] = search.trim();
      if (roleFilter != 'all') query['role'] = roleFilter;
      if (jenisFilter != 'all') query['jenis'] = jenisFilter;

      final res = await ApiClient.instance.get(
        '/api/admin/notifications',
        query: query,
      );
      if (mounted) {
        setState(() {
          items = res['data'] as List? ?? [];
          stats = Map<String, dynamic>.from(res['stats'] as Map? ?? {});
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget statBox(String label, dynamic value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 4),
          Text(
            '${value ?? 0}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }

  void showDetail(Map<String, dynamic> notif) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        maxChildSize: 0.85,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${notif['judul'] ?? 'Notifikasi'}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.paperBlue,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${notif['target_role'] ?? 'all'}'.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.tealDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${displayDate(notif['created_at'])} • Pengirim: ${notif['pengirim_nama'] ?? 'Sistem'}',
              style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
            const Divider(height: 24),
            Text(
              '${notif['pesan'] ?? '-'}',
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 20),
            if (notif['referensi_tipe'] != null) ...[
              const Text(
                'Referensi Pengajuan:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Tipe: ${notif['referensi_tipe']} • ID: ${notif['referensi_id']}',
                style: const TextStyle(color: AppColors.inkSoft),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle(
            eyebrow: 'AUDIT & RIWAYAT',
            title: 'Arsip Notifikasi Sistem',
          ),
          const SizedBox(height: 12),

          // Stat boxes
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            childAspectRatio: 0.95,
            children: [
              statBox(
                'Total',
                stats['total'],
                Icons.notifications_none,
                AppColors.tealDark,
              ),
              statBox(
                'Baru',
                stats['pengajuanBaru'],
                Icons.inbox,
                Colors.blue.shade700,
              ),
              statBox(
                'Perbaikan',
                stats['pengajuanDiperbaiki'],
                Icons.edit_note,
                Colors.orange.shade800,
              ),
              statBox(
                'Verifikasi',
                stats['verifikasi'],
                Icons.verified_outlined,
                Colors.green.shade700,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Search
          TextField(
            onChanged: (v) => search = v,
            onSubmitted: (_) => load(),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Cari notifikasi…',
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward),
                onPressed: load,
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Filter Role chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final r in [
                  ('all', 'Semua Role'),
                  ('admin', 'Admin'),
                  ('petugas', 'Petugas'),
                  ('pengaju', 'Pengaju'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(r.$2, style: const TextStyle(fontSize: 11)),
                      selected: roleFilter == r.$1,
                      onSelected: (sel) {
                        if (sel) {
                          setState(() => roleFilter = r.$1);
                          load();
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (loading)
            loadingView()
          else if (error != null)
            errorView(error!, retry: load)
          else if (items.isEmpty)
            const EmptyState(
              icon: Icons.notifications_off_outlined,
              title: 'Tidak ada notifikasi',
              message: 'Belum ada notifikasi yang sesuai filter.',
            )
          else
            ...items.map((x) {
              final notif = Map<String, dynamic>.from(x as Map);
              final role = '${notif['target_role'] ?? 'all'}';
              final isRead = '${notif['is_read']}' == '1';

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isRead
                        ? Colors.grey.shade200
                        : AppColors.paperBlue,
                    child: Icon(
                      Icons.notifications,
                      size: 20,
                      color: isRead ? Colors.grey : AppColors.tealDark,
                    ),
                  ),
                  title: Text(
                    '${notif['judul'] ?? 'Notifikasi'}',
                    style: TextStyle(
                      fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${notif['pesan'] ?? ''}\n${displayDate(notif['created_at'])} • Role: $role',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  onTap: () => showDetail(notif),
                ),
              );
            }),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

// ==========================================
// 4. STATUS WHATSAPP (AdminWhatsAppScreen)
// ==========================================
class AdminWhatsAppScreen extends StatefulWidget {
  const AdminWhatsAppScreen({super.key});

  @override
  State<AdminWhatsAppScreen> createState() => _AdminWhatsAppScreenState();
}

class _AdminWhatsAppScreenState extends State<AdminWhatsAppScreen> {
  bool loading = true;
  String? error;
  Map<String, dynamic> status = {};
  bool runningAction = false;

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
      final res = await ApiClient.instance.get('/api/admin/whatsapp');
      if (mounted) {
        setState(() {
          status = Map<String, dynamic>.from(res['status'] as Map? ?? {});
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> triggerAction(String action) async {
    if (action == 'reset') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Reset Sesi WhatsApp?'),
          content: const Text(
            'Sesi WhatsApp yang aktif akan dihapus permanen. Anda perlu memindai ulang kode QR untuk menghubungkan kembali layanan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ya, Reset Sesi'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => runningAction = true);
    try {
      final data = <String, dynamic>{'action': action};
      if (action == 'reset') data['confirmation'] = 'RESET';

      final res = await ApiClient.instance.post(
        '/api/admin/whatsapp',
        data: data,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${res['message'] ?? 'Aksi berhasil dikirim.'}'),
          ),
        );
        await load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menjalankan aksi: $e')));
      }
    } finally {
      if (mounted) setState(() => runningAction = false);
    }
  }

  String stateLabel(String? state) {
    switch (state) {
      case 'ready':
        return 'Terhubung (Online)';
      case 'qr':
        return 'Menunggu Pemindaian QR';
      case 'starting':
        return 'Sedang Menghubungkan';
      case 'authenticated':
        return 'QR Terverifikasi';
      case 'disconnected':
        return 'Terputus';
      case 'auth_failure':
        return 'Autentikasi Gagal';
      default:
        return state ?? 'Tidak Aktif';
    }
  }

  Color stateColor(String? state) {
    switch (state) {
      case 'ready':
        return Colors.green.shade700;
      case 'qr':
        return Colors.amber.shade800;
      case 'starting':
        return Colors.blue.shade700;
      default:
        return Colors.red.shade700;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return loadingView();
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: errorView(error!, retry: load),
      );
    }

    final state = status['state'] as String?;
    final provider = status['provider'] as String? ?? 'webjs';
    final qrData = status['qr'] as String?;

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle(
            eyebrow: 'INTEGRASI WHATSAPP',
            title: 'Status Gateway WhatsApp',
          ),
          const SizedBox(height: 14),

          // Status Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: stateColor(state).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: stateColor(state).withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: stateColor(state),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              stateLabel(state),
                              style: TextStyle(
                                color: stateColor(state),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Provider: $provider',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  if (status['phone'] != null) ...[
                    Text(
                      'Nomor Terhubung: ${status['phone']}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (status['name'] != null) ...[
                    Text('Nama Akun: ${status['name']}'),
                    const SizedBox(height: 4),
                  ],
                  if (status['error'] != null &&
                      '${status['error']}'.isNotEmpty) ...[
                    Text(
                      'Pesan: ${status['error']}',
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  // If QR Code is available
                  if (state == 'qr' && qrData != null && qrData.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Pindai QR ini melalui aplikasi WhatsApp di ponsel Anda:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: qrData.startsWith('data:image')
                          ? Image.memory(
                              base64Decode(qrData.split(',').last),
                              width: 200,
                              height: 200,
                            )
                          : Container(
                              padding: const EdgeInsets.all(12),
                              color: Colors.white,
                              child: Text(
                                qrData,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Actions
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: runningAction
                              ? null
                              : () => triggerAction('restart'),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Restart'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.red.shade700,
                          ),
                          onPressed: runningAction
                              ? null
                              : () => triggerAction('reset'),
                          icon: const Icon(Icons.delete_forever, size: 18),
                          label: const Text('Reset Sesi'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
