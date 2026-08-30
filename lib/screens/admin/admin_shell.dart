import 'package:flutter/material.dart';
import '../../core/firebase_data_service.dart';
import '../../core/session_controller.dart';
import '../common/ui_helpers.dart';

class AdminShell extends StatelessWidget {
  final SessionController session;
  const AdminShell({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Pengguna'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            onPressed: () => session.logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: const AdminUsersScreen(),
    );
  }
}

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
      final response = await FirebaseDataService.instance.adminUsers();
      if (mounted) setState(() => items = response);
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
    final ok = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Nonaktifkan pengguna?'),
            content: Text('${item['name']} akan dinonaktifkan dan tidak dapat memakai akses petugas.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Nonaktifkan'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    try {
      final response = await FirebaseDataService.instance.disableStaffProfile(item);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${response['message']}')),
        );
      }
      load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = items.where((x) {
      final item = Map<String, dynamic>.from(x as Map);
      final q = search.toLowerCase();
      return q.isEmpty ||
          '${item['name']} ${item['email']} ${item['phone'] ?? ''}'.toLowerCase().contains(q);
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
                  final initial = rawName.isEmpty ? '?' : rawName.substring(0, 1).toUpperCase();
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
                          PopupMenuItem(value: 'delete', child: Text('Nonaktifkan')),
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
          ? await FirebaseDataService.instance.updateStaffProfile(
              widget.initial!,
              name: name.text.trim(),
              email: email.text.trim(),
              phone: phone.text.trim(),
              status: status,
              password: password.text,
            )
          : await FirebaseDataService.instance.createStaffUser(
              name: name.text.trim(),
              email: email.text.trim(),
              phone: phone.text.trim(),
              password: password.text,
              status: status,
            );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${response['message']}')),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.viewInsetsOf(context).bottom),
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
              validator: (v) => v == null || v.trim().isEmpty ? 'Nama wajib diisi.' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: email,
              enabled: !editing,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (v) => v == null || !v.contains('@') ? 'Email tidak valid.' : null,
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
              enabled: !editing,
              decoration: InputDecoration(
                labelText: editing ? 'Kata sandi dikelola di Firebase Auth' : 'Kata sandi',
              ),
              validator: (v) {
                if (!editing && (v ?? '').length < 8) return 'Minimal 8 karakter.';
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
