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
  String statusFilter = 'Semua';
  bool massDeleteEnabled = false;
  final Set<int> selectedIds = {};
  bool isBatchDeleting = false;
  List<dynamic> all = [];
  dynamic deletingId;
  String? processingAction;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final response = await ApiClient.instance.get(
        '/api/submissions',
        query: {'type': widget.type},
      );
      if (mounted) {
        setState(() {
          all = response['data'] as List? ?? [];
          if (response['massDeleteEnabled'] is bool) {
            massDeleteEnabled = response['massDeleteEnabled'] as bool;
          }
          selectedIds.removeWhere((id) => !all.any((x) => (x as Map)['id'] == id));
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> executeBatchDelete() async {
    if (selectedIds.isEmpty || isBatchDeleting) return;

    final count = selectedIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus $count pengajuan terpilih?'),
        content: Text(
          'Tindakan ini akan menghapus permanen $count data pengajuan terpilih dari database beserta seluruh berkas terkait.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.delete_sweep_outlined),
            label: Text('Hapus ($count)'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => isBatchDeleting = true);
    try {
      final response = await ApiClient.instance.delete(
        '/api/submissions',
        data: {
          'type': widget.type,
          'ids': selectedIds.toList(),
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${response['message'] ?? 'Berhasil menghapus $count pengajuan.'}',
            ),
          ),
        );
      selectedIds.clear();
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => isBatchDeleting = false);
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

  String _actionKey(Map<String, dynamic> item, String action) =>
      '${item['id']}:$action';

  bool _isProcessing(Map<String, dynamic> item, String action) =>
      processingAction == _actionKey(item, action);

  bool get _hasProcessingAction => processingAction != null;

  Future<void> action(Map<String, dynamic> item, String action) async {
    if (_hasProcessingAction) return;

    String note = '';
    if (action == 'reject') {
      final result = await _noteDialog();
      if (!mounted || result == null) return;
      note = result.trim();
      if (note.isEmpty) return;
    }

    if (!mounted) return;
    setState(() => processingAction = _actionKey(item, action));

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

      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${response['message'] ?? (action == 'reject' ? 'Pengajuan berhasil ditolak.' : 'Pengajuan berhasil disetujui.')}',
            ),
          ),
        );

      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => processingAction = null);
    }
  }

  Future<void> removeSubmission(Map<String, dynamic> item) async {
    if (_hasProcessingAction || deletingId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus pengajuan?'),
        content: Text(
          'Pengajuan "${title(item)}" akan dihapus permanen dari database MySQL. Foto/dokumen yang dikelola backend juga ikut dibersihkan bila tersedia.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => deletingId = item['id']);
    try {
      final response = await ApiClient.instance.delete(
        '/api/mobile/submissions',
        data: {'type': widget.type, 'id': item['id']},
      );
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${response['message'] ?? 'Pengajuan berhasil dihapus.'}',
            ),
          ),
        );
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => deletingId = null);
    }
  }

  Future<String?> _noteDialog() {
    // Controller dikelola oleh state dialog sendiri. Ini mencegah controller
    // di-dispose ketika route dialog masih menjalankan animasi penutupan,
    // yang dapat memicu assertion framework/dependents pada debug build.
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _RejectReasonDialog(),
    );
  }

  Future<void> feature(Map<String, dynamic> item) async {
    if (_hasProcessingAction) return;
    final next = '${item['unggulan'] ?? 0}' == '1' ? 0 : 1;
    if (mounted) setState(() => processingAction = _actionKey(item, 'feature'));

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
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => processingAction = null);
    }
  }

  String _pretty(String value) {
    return value
        .split('_')
        .map(
          (part) => part.isEmpty
              ? ''
              : '${part[0].toUpperCase()}${part.substring(1)}',
        )
        .join(' ');
  }

  Future<void> detailSheet(Map<String, dynamic> item) async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .88,
        minChildSize: .55,
        maxChildSize: .96,
        builder: (sheetContext, scrollController) {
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
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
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
                      Text(
                        '${entry.value}',
                        style: const TextStyle(height: 1.35),
                      ),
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
    final filtered = all.where((x) {
      final item = Map<String, dynamic>.from(x as Map);
      final query = search.toLowerCase();
      final status = '${item['status_label'] ?? 'Menunggu'}';
      final matchesQuery = query.isEmpty ||
          title(item).toLowerCase().contains(query) ||
          detail(item).toLowerCase().contains(query) ||
          '${item['no_registrasi'] ?? ''}'.toLowerCase().contains(query);
      final matchesStatus = statusFilter == 'Semua' || status == statusFilter;
      return matchesQuery && matchesStatus;
    }).toList();

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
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
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final s in [
                        'Semua',
                        'Menunggu',
                        'Perlu Perbaikan',
                        'Disetujui',
                        'Ditolak'
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              s == 'Semua'
                                  ? 'Semua (${all.length})'
                                  : s == 'Menunggu'
                                      ? 'Menunggu (${all.where((x) => x is Map && (x['status_label'] == 'Menunggu' || x['status_label'] == null)).length})'
                                      : '$s (${all.where((x) => x is Map && x['status_label'] == s).length})',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: statusFilter == s
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            selected: statusFilter == s,
                            onSelected: (selected) {
                              if (selected) setState(() => statusFilter = s);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (massDeleteEnabled)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(Icons.shield_outlined, size: 14, color: Colors.blue.shade700),
                        const SizedBox(width: 4),
                        Text(
                          'Hapus massal aktif • ${filtered.length} data',
                          style: TextStyle(fontSize: 12, color: Colors.blue.shade800),
                        ),
                      ],
                    ),
                  ),
                if (loading)
                  loadingView()
                else if (error != null)
                  errorView(error!, retry: load)
                else if (filtered.isEmpty)
                  const EmptyState(
                    icon: Icons.fact_check_outlined,
                    title: 'Belum ada pengajuan',
                    message: 'Pengajuan masyarakat akan tampil di sini.',
                  )
                else
                  ...filtered.map((x) {
                    final item = Map<String, dynamic>.from(x as Map);
                    final status = '${item['status_label'] ?? 'Menunggu'}';
                    final approving = _isProcessing(item, 'approve');
                    final rejecting = _isProcessing(item, 'reject');
                    final featuring = _isProcessing(item, 'feature');
                    final deleting = deletingId == item['id'];
                    final disabled =
                        _hasProcessingAction || deletingId != null || isBatchDeleting;
                    final itemId = item['id'] is int
                        ? item['id'] as int
                        : int.tryParse('${item['id']}') ?? 0;
                    final isSelected = selectedIds.contains(itemId);

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (massDeleteEnabled) ...[
                                  SizedBox(
                                    height: 24,
                                    width: 24,
                                    child: Checkbox(
                                      value: isSelected,
                                      onChanged: disabled
                                          ? null
                                          : (checked) {
                                              setState(() {
                                                if (checked == true) {
                                                  selectedIds.add(itemId);
                                                } else {
                                                  selectedIds.remove(itemId);
                                                }
                                              });
                                            },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    title(item),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                StatusPill(status),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              detail(item),
                              style: const TextStyle(color: AppColors.inkSoft),
                            ),
                            Text(
                              '${item['no_registrasi'] ?? '-'} • ${displayDate(item['created_at'])}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.inkSoft,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                OutlinedButton.icon(
                                  onPressed:
                                      disabled ? null : () => detailSheet(item),
                                  icon: const Icon(Icons.visibility_outlined,
                                      size: 17),
                                  label: const Text('Detail'),
                                ),
                                if (status != 'Disetujui')
                                  FilledButton.icon(
                                    onPressed: disabled
                                        ? null
                                        : () => action(item, 'approve'),
                                    icon: approving
                                        ? const SizedBox(
                                            width: 17,
                                            height: 17,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.check, size: 17),
                                    label: Text(
                                        approving ? 'Memproses…' : 'Setujui'),
                                  ),
                                if (status != 'Ditolak')
                                  OutlinedButton.icon(
                                    onPressed: disabled
                                        ? null
                                        : () => action(item, 'reject'),
                                    icon: rejecting
                                        ? const SizedBox(
                                            width: 17,
                                            height: 17,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.close, size: 17),
                                    label: Text(
                                        rejecting ? 'Memproses…' : 'Tolak'),
                                  ),
                                if (widget.type == 'ekraf' &&
                                    status == 'Disetujui')
                                  IconButton.filledTonal(
                                    onPressed:
                                        disabled ? null : () => feature(item),
                                    tooltip: 'Ubah unggulan',
                                    icon: featuring
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Icon(
                                            '${item['unggulan'] ?? 0}' == '1'
                                                ? Icons.star
                                                : Icons.star_border,
                                          ),
                                  ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red.shade700,
                                    side: BorderSide(color: Colors.red.shade200),
                                  ),
                                  onPressed: disabled
                                      ? null
                                      : () => removeSubmission(item),
                                  icon: deleting
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.delete_outline,
                                          size: 17),
                                  label:
                                      Text(deleting ? 'Menghapus…' : 'Hapus'),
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
          ),
        ),
        if (massDeleteEnabled && selectedIds.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.tealDark,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${selectedIds.length}',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'terpilih',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        if (selectedIds.length >= filtered.length) {
                          selectedIds.clear();
                        } else {
                          for (final item in filtered) {
                            final id = (item as Map)['id'];
                            final p = id is int ? id : int.tryParse('$id');
                            if (p != null) selectedIds.add(p);
                          }
                        }
                      });
                    },
                    child: Text(selectedIds.length >= filtered.length
                        ? 'Batalkan'
                        : 'Pilih Semua'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.red.shade700),
                    onPressed: isBatchDeleting ? null : executeBatchDelete,
                    icon: isBatchDeleting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.delete_sweep_outlined, size: 18),
                    label: Text(isBatchDeleting
                        ? 'Menghapus…'
                        : 'Hapus (${selectedIds.length})'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog();

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Alasan penolakan'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          minLines: 3,
          maxLines: 5,
          textInputAction: TextInputAction.newline,
          decoration: const InputDecoration(
            labelText: 'Alasan penolakan *',
            hintText: 'Tuliskan alasan yang jelas untuk pengaju',
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Alasan penolakan wajib diisi.';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Tolak Pengajuan'),
        ),
      ],
    );
  }
}
