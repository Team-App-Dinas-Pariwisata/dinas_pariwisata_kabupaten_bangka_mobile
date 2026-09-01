import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';

class SubmissionManagerScreen extends StatefulWidget {
  const SubmissionManagerScreen({super.key});

  @override
  State<SubmissionManagerScreen> createState() => _SubmissionManagerScreenState();
}

class _SubmissionManagerScreenState extends State<SubmissionManagerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TabBar(
          controller: tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Pelaku Ekraf'),
            Tab(text: 'SDM Pariwisata'),
            Tab(text: 'Komunitas'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: tabs,
            children: const [
              _SubmissionList(type: 'ekraf'),
              _SubmissionList(type: 'sdm'),
              _SubmissionList(type: 'komunitas'),
            ],
          ),
        ),
      ],
    );
  }
}

class _SubmissionList extends StatefulWidget {
  final String type;
  const _SubmissionList({required this.type});

  @override
  State<_SubmissionList> createState() => _SubmissionListState();
}

class _SubmissionListState extends State<_SubmissionList> {
  bool loading = true;
  String? error;
  String search = '';
  List<dynamic> all = [];
  dynamic deletingId;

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
      final response = await ApiClient.instance.get(
        '/api/submissions',
        query: {'type': widget.type},
      );
      if (mounted) setState(() => all = response['data'] as List? ?? []);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String title(Map<String, dynamic> item) {
    if (widget.type == 'ekraf') {
      return '${item['nama_usaha'] ?? item['nama_lengkap'] ?? '-'}';
    }
    if (widget.type == 'sdm') return '${item['nama_lengkap'] ?? '-'}';
    return '${item['nama_organisasi'] ?? '-'}';
  }

  String detail(Map<String, dynamic> item) {
    if (widget.type == 'ekraf') {
      return '${item['nama_lengkap'] ?? ''} • ${item['subsektor_label'] ?? ''}';
    }
    if (widget.type == 'sdm') {
      return '${item['jabatan'] ?? ''} • ${item['tempat_bertugas'] ?? ''}';
    }
    return '${item['kategori'] ?? ''} • ${item['kecamatan_label'] ?? ''}';
  }

  Future<void> action(Map<String, dynamic> item, String action) async {
    String note = '';
    if (action == 'reject') {
      note = await _noteDialog() ?? '';
      if (note.isEmpty) return;
    }
    try {
      final response = await ApiClient.instance.patch(
        '/api/submissions',
        data: {
          'type': widget.type,
          'id': item['id'],
          'action': action,
          'note': note,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${response['message']}')),
        );
      }
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> removeSubmission(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus pengajuan?'),
        content: Text('Pengajuan "${title(item)}" akan dihapus permanen dari database MySQL. Foto/dokumen yang dikelola backend juga ikut dibersihkan bila tersedia.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => deletingId = item['id']);
    try {
      final response = await ApiClient.instance.delete(
        '/api/mobile/submissions',
        data: {'type': widget.type, 'id': item['id']},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${response['message'] ?? 'Pengajuan berhasil dihapus.'}')),
        );
      }
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => deletingId = null);
    }
  }

  Future<String?> _noteDialog() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Alasan penolakan'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Tuliskan alasan yang jelas untuk pengaju',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Tolak Pengajuan'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> feature(Map<String, dynamic> item) async {
    final next = '${item['unggulan'] ?? 0}' == '1' ? 0 : 1;
    try {
      await ApiClient.instance.patch(
        '/api/submissions',
        data: {
          'type': 'ekraf',
          'id': item['id'],
          'action': 'feature',
          'unggulan': next,
        },
      );
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  String _pretty(String value) {
    return value
        .split('_')
        .map((part) => part.isEmpty ? '' : '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }

  void detailSheet(Map<String, dynamic> item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .88,
        minChildSize: .55,
        maxChildSize: .96,
        builder: (context, scrollController) {
          final visibleEntries = item.entries
              .where(
                (entry) =>
                    entry.value != null &&
                    '${entry.value}'.trim().isNotEmpty &&
                    entry.key != 'password',
              )
              .take(60);
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(18),
            children: [
              Text(
                title(item),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  StatusPill('${item['status_label'] ?? 'Menunggu'}'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${item['no_registrasi'] ?? '-'}',
                      style: const TextStyle(color: AppColors.inkSoft),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...visibleEntries.map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _pretty(entry.key),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.inkSoft,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text('${entry.value}', style: const TextStyle(height: 1.35)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = all.where((x) {
      final item = Map<String, dynamic>.from(x as Map);
      final query = search.toLowerCase();
      return query.isEmpty ||
          title(item).toLowerCase().contains(query) ||
          detail(item).toLowerCase().contains(query) ||
          '${item['no_registrasi'] ?? ''}'.toLowerCase().contains(query);
    }).toList();

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            onChanged: (v) => setState(() => search = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Cari pengajuan…',
            ),
          ),
          const SizedBox(height: 12),
          if (loading)
            loadingView()
          else if (error != null)
            errorView(error!, retry: load)
          else if (items.isEmpty)
            const EmptyState(
              icon: Icons.fact_check_outlined,
              title: 'Belum ada pengajuan',
              message: 'Pengajuan masyarakat akan tampil di sini.',
            )
          else
            ...items.map((x) {
              final item = Map<String, dynamic>.from(x as Map);
              final status = '${item['status_label'] ?? 'Menunggu'}';
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title(item),
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                            ),
                          ),
                          StatusPill(status),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(detail(item), style: const TextStyle(color: AppColors.inkSoft)),
                      Text(
                        '${item['no_registrasi'] ?? '-'} • ${displayDate(item['created_at'])}',
                        style: const TextStyle(fontSize: 11, color: AppColors.inkSoft),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => detailSheet(item),
                            icon: const Icon(Icons.visibility_outlined, size: 17),
                            label: const Text('Detail'),
                          ),
                          if (status != 'Disetujui')
                            FilledButton.icon(
                              onPressed: () => action(item, 'approve'),
                              icon: const Icon(Icons.check, size: 17),
                              label: const Text('Setujui'),
                            ),
                          if (status != 'Ditolak')
                            OutlinedButton.icon(
                              onPressed: () => action(item, 'reject'),
                              icon: const Icon(Icons.close, size: 17),
                              label: const Text('Tolak'),
                            ),
                          if (widget.type == 'ekraf' && status == 'Disetujui')
                            IconButton.filledTonal(
                              onPressed: () => feature(item),
                              tooltip: 'Ubah unggulan',
                              icon: Icon(
                                '${item['unggulan'] ?? 0}' == '1' ? Icons.star : Icons.star_border,
                              ),
                            ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red.shade700,
                              side: BorderSide(color: Colors.red.shade200),
                            ),
                            onPressed: deletingId == item['id'] ? null : () => removeSubmission(item),
                            icon: deletingId == item['id']
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.delete_outline, size: 17),
                            label: Text(deletingId == item['id'] ? 'Menghapus…' : 'Hapus'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
