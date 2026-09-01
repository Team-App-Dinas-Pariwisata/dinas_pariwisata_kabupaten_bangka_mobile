import 'package:flutter/material.dart';
import '../../core/resilient_network_image.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';
import 'directory_detail_screen.dart';
import 'public_shell.dart' show absoluteUrl;

class SubsectorListScreen extends StatefulWidget {
  const SubsectorListScreen({super.key});
  @override
  State<SubsectorListScreen> createState() => _SubsectorListScreenState();
}

class _SubsectorListScreenState extends State<SubsectorListScreen> {
  bool loading = true;
  String? error;
  List<dynamic> items = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final r = await ApiClient.instance.get('/api/public/subsektor');
      if (mounted) setState(() => items = r['data'] as List? ?? []);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('17 Subsektor Ekraf')),
        body: RefreshIndicator(
          onRefresh: load,
          child: loading
              ? loadingView()
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const SectionTitle(eyebrow: 'EKONOMI KREATIF', title: 'Temukan ruang kreatif di Kabupaten Bangka.'),
                    const SizedBox(height: 12),
                    if (error != null) errorView(error!, retry: load)
                    else if (items.isEmpty) const EmptyState(icon: Icons.grid_view_outlined, title: 'Belum ada subsektor', message: 'Master subsektor belum tersedia.')
                    else ...items.asMap().entries.map((entry) {
                      final m = Map<String, dynamic>.from(entry.value as Map);
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(backgroundColor: AppColors.paperBlue, child: Text('${entry.key + 1}'.padLeft(2, '0'), style: const TextStyle(color: AppColors.tealDark, fontWeight: FontWeight.w800))),
                          title: Text('${m['nama_subsektor'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text('${m['pelaku_count'] ?? 0} pelaku terverifikasi'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SubsectorDetailScreen(id: int.parse('${m['id']}'), initial: m))),
                        ),
                      );
                    }),
                  ],
                ),
        ),
      );
}

class SubsectorDetailScreen extends StatefulWidget {
  final int id;
  final Map<String, dynamic>? initial;
  const SubsectorDetailScreen({super.key, required this.id, this.initial});
  @override
  State<SubsectorDetailScreen> createState() => _SubsectorDetailScreenState();
}

class _SubsectorDetailScreenState extends State<SubsectorDetailScreen> {
  bool loading = true;
  String? error;
  Map<String, dynamic>? subsector;
  List<dynamic> items = [];
  int page = 1;
  int totalPages = 1;

  @override
  void initState() { super.initState(); subsector = widget.initial; load(); }

  Future<void> load({int? target}) async {
    final p = target ?? page;
    setState(() { loading = true; error = null; });
    try {
      final r = await ApiClient.instance.get('/api/mobile/public/subsector', query: {'id': widget.id, 'page': p, 'pageSize': 9});
      final d = Map<String, dynamic>.from(r['data'] as Map);
      if (!mounted) return;
      setState(() {
        subsector = Map<String, dynamic>.from(d['subsector'] as Map);
        items = d['items'] as List? ?? [];
        page = int.tryParse('${d['page']}') ?? 1;
        totalPages = int.tryParse('${d['totalPages']}') ?? 1;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = '${subsector?['nama_subsektor'] ?? 'Subsektor'}';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('SUBSEKTOR EKONOMI KREATIF', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.tealDark, fontWeight: FontWeight.w800)),
            Text(title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
            if ('${subsector?['deskripsi'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 7), child: Text('${subsector!['deskripsi']}', style: const TextStyle(color: AppColors.inkSoft, height: 1.5))),
            const SizedBox(height: 8),
            Text('${subsector?['pelaku_count'] ?? items.length} pelaku terverifikasi', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.tealDark)),
            const SizedBox(height: 16),
            if (loading && items.isEmpty) loadingView()
            else if (error != null && items.isEmpty) errorView(error!, retry: load)
            else if (items.isEmpty) const EmptyState(icon: Icons.storefront_outlined, title: 'Belum ada pelaku', message: 'Data akan muncul setelah pengajuan disetujui petugas.')
            else ...items.map((x) => _EkrafCard(item: Map<String, dynamic>.from(x as Map))),
            if (totalPages > 1) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(onPressed: page > 1 ? () => load(target: page - 1) : null, icon: const Icon(Icons.chevron_left)),
              Text('Halaman $page / $totalPages'),
              IconButton(onPressed: page < totalPages ? () => load(target: page + 1) : null, icon: const Icon(Icons.chevron_right)),
            ]),
          ],
        ),
      ),
    );
  }
}

class _EkrafCard extends StatelessWidget {
  final Map<String, dynamic> item;
  const _EkrafCard({required this.item});
  @override
  Widget build(BuildContext context) {
    final image = absoluteUrl('${item['image'] ?? ''}');
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 11),
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DirectoryDetailScreen(type: 'ekraf', id: int.parse('${item['id']}'), fallback: {...item, 'type': 'ekraf'}))),
        child: Row(children: [
          SizedBox(width: 105, height: 120, child: image.isEmpty ? Container(color: AppColors.paperBlue, child: const Icon(Icons.storefront_outlined)) : ResilientNetworkImage(image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: AppColors.paperBlue, child: const Icon(Icons.storefront_outlined)))),
          const SizedBox(width: 12),
          Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ('${item['unggulan'] ?? 0}' == '1') const Text('★ UNGGULAN', style: TextStyle(fontSize: 10, color: AppColors.tealDark, fontWeight: FontWeight.w900)),
            Text('${item['title'] ?? '-'}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            if ('${item['subtitle'] ?? ''}'.isNotEmpty) Text('${item['subtitle']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
            if ('${item['location'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Text('${item['location']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.inkSoft))),
            const SizedBox(height: 4),
            const Text('Lihat profil →', style: TextStyle(fontSize: 12, color: AppColors.tealDark, fontWeight: FontWeight.w800)),
          ]))),
          const SizedBox(width: 8),
        ]),
      ),
    );
  }
}
