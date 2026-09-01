import 'package:flutter/material.dart';
import '../../core/resilient_network_image.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';
import 'public_shell.dart' show absoluteUrl;
import 'ecosystem_screen.dart';

class PublicInfoHubScreen extends StatelessWidget {
  const PublicInfoHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Informasi')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionTitle(
            eyebrow: 'INFORMASI PUBLIK',
            title: 'Berita dan agenda Kabupaten Bangka.',
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(18),
              leading: const CircleAvatar(
                backgroundColor: AppColors.paperBlue,
                child: Icon(Icons.newspaper, color: AppColors.tealDark),
              ),
              title: const Text('Berita', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Publikasi, kabar, dan informasi terbaru.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ContentListScreen(type: 'news')),
              ),
            ),
          ),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(18),
              leading: const CircleAvatar(
                backgroundColor: AppColors.paperBlue,
                child: Icon(Icons.event, color: AppColors.tealDark),
              ),
              title: const Text('Acara', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Agenda, kegiatan, dan event pariwisata.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ContentListScreen(type: 'event')),
              ),
            ),
          ),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(18),
              leading: const CircleAvatar(backgroundColor: AppColors.paperBlue, child: Icon(Icons.bar_chart, color: AppColors.tealDark)),
              title: const Text('Statistik Ekraf', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Sebaran pelaku Ekraf terverifikasi per kecamatan dan subsektor.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EkrafStatisticsScreen())),
            ),
          ),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(18),
              leading: const CircleAvatar(backgroundColor: AppColors.paperBlue, child: Icon(Icons.contact_phone_outlined, color: AppColors.tealDark)),
              title: const Text('Kontak Kami', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Alamat, jadwal kerja, email, dan telepon Dinas.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PublicContactScreen())),
            ),
          ),
        ],
      ),
    );
  }
}

class ContentListScreen extends StatefulWidget {
  final String type;
  const ContentListScreen({super.key, required this.type});

  @override
  State<ContentListScreen> createState() => _ContentListScreenState();
}

class _ContentListScreenState extends State<ContentListScreen> {
  bool loading = true;
  String? error;
  List<dynamic> items = [];
  int page = 1;
  int totalPages = 1;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({int? target}) async {
    final targetPage = target ?? page;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = await ApiClient.instance.get(
        '/api/mobile/public/content',
        query: {'type': widget.type, 'page': targetPage, 'pageSize': 12},
      );
      final data = Map<String, dynamic>.from(response['data'] as Map);
      if (!mounted) return;
      setState(() {
        items = data['items'] as List? ?? [];
        page = int.tryParse('${data['page']}') ?? 1;
        totalPages = int.tryParse('${data['totalPages']}') ?? 1;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.type == 'news' ? 'Berita' : 'Acara')),
      body: loading
          ? loadingView()
          : error != null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: errorView(error!, retry: load),
                )
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (items.isEmpty)
                        const EmptyState(
                          icon: Icons.article_outlined,
                          title: 'Belum ada publikasi',
                          message: 'Silakan periksa kembali nanti.',
                        ),
                      ...items.map(
                        (x) => _ContentCard(
                          type: widget.type,
                          item: Map<String, dynamic>.from(x as Map),
                        ),
                      ),
                      if (totalPages > 1)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              onPressed: page > 1 ? () => load(target: page - 1) : null,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text('$page / $totalPages'),
                            IconButton(
                              onPressed: page < totalPages ? () => load(target: page + 1) : null,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _ContentCard extends StatelessWidget {
  final String type;
  final Map<String, dynamic> item;
  const _ContentCard({required this.type, required this.item});

  @override
  Widget build(BuildContext context) {
    final title = '${item[type == 'news' ? 'judul' : 'nama_acara'] ?? item['title'] ?? '-'}';
    final image = absoluteUrl('${item['foto_utama'] ?? item['image'] ?? ''}');
    final summary = '${item['ringkasan'] ?? item['summary'] ?? ''}';

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ContentDetailScreen(type: type, slug: '${item['slug'] ?? ''}'),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (image.isNotEmpty)
              ResilientNetworkImage(
                image,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item['nama_kategori'] ?? item['category'] ?? ''}',
                    style: const TextStyle(
                      color: AppColors.tealDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
                  if (summary.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Text(
                        summary,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.inkSoft, height: 1.4),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      displayDate(type == 'news' ? item['tanggal_publikasi'] : item['tanggal_mulai']),
                      style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ContentDetailScreen extends StatefulWidget {
  final String type;
  final String slug;
  const ContentDetailScreen({super.key, required this.type, required this.slug});

  @override
  State<ContentDetailScreen> createState() => _ContentDetailScreenState();
}

class _ContentDetailScreenState extends State<ContentDetailScreen> {
  bool loading = true;
  String? error;
  Map<String, dynamic>? item;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final response = await ApiClient.instance.get(
        '/api/mobile/public/content',
        query: {'type': widget.type, 'slug': widget.slug},
      );
      if (mounted) setState(() => item = Map<String, dynamic>.from(response['data'] as Map));
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return Scaffold(appBar: AppBar(), body: loadingView());
    if (error != null || item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: errorView(error ?? 'Data tidak ditemukan.', retry: load),
        ),
      );
    }

    final data = item!;
    final isNews = widget.type == 'news';
    final title = '${data[isNews ? 'judul' : 'nama_acara'] ?? '-'}';
    final image = absoluteUrl('${data['foto_utama'] ?? ''}');

    return Scaffold(
      appBar: AppBar(title: Text(isNews ? 'Berita' : 'Acara')),
      body: ListView(
        children: [
          if (image.isNotEmpty)
            ResilientNetworkImage(
              image,
              height: 235,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${data['nama_kategori'] ?? ''}',
                  style: const TextStyle(color: AppColors.tealDark, fontWeight: FontWeight.w800),
                ),
                Text(title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.12)),
                const SizedBox(height: 8),
                Text(
                  isNews
                      ? displayDate(data['tanggal_publikasi'])
                      : '${displayDate(data['tanggal_mulai'])} • ${data['nama_lokasi'] ?? data['jenis_pelaksanaan'] ?? ''}',
                  style: const TextStyle(color: AppColors.inkSoft),
                ),
                if ('${data['ringkasan'] ?? ''}'.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    '${data['ringkasan']}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5),
                  ),
                ],
                const SizedBox(height: 16),
                Text('${data[isNews ? 'isi' : 'deskripsi'] ?? ''}', style: const TextStyle(height: 1.6)),
                if (!isNews && '${data['penyelenggara'] ?? ''}'.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text('Penyelenggara', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text('${data['penyelenggara']}'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
