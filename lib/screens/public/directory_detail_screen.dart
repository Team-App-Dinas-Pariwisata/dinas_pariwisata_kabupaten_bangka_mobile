import 'package:flutter/material.dart';
import '../../core/resilient_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';
import 'public_shell.dart' show absoluteUrl;

class DirectoryDetailScreen extends StatefulWidget {
  final String type;
  final int id;
  final Map<String, dynamic>? fallback;
  const DirectoryDetailScreen({super.key, required this.type, required this.id, this.fallback});

  @override
  State<DirectoryDetailScreen> createState() => _DirectoryDetailScreenState();
}

class _DirectoryDetailScreenState extends State<DirectoryDetailScreen> {
  bool loading = true;
  String? error;
  Map<String, dynamic>? item;
  List<dynamic> related = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final r = await ApiClient.instance.get('/api/mobile/public/directory', query: {'type': widget.type, 'id': widget.id});
      final d = Map<String, dynamic>.from(r['data'] as Map);
      if (!mounted) return;
      setState(() {
        item = Map<String, dynamic>.from(d['item'] as Map);
        related = d['related'] as List? ?? [];
      });
    } catch (e) {
      if (widget.fallback != null) item = widget.fallback;
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> openUrl(String value) async {
    var raw = value.trim();
    if (raw.isEmpty) return;
    if (!raw.startsWith('http://') && !raw.startsWith('https://')) raw = 'https://$raw';
    final uri = Uri.tryParse(raw);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tautan tidak dapat dibuka.')));
    }
  }

  Widget info(String label, dynamic value, {IconData icon = Icons.info_outline}) {
    if (value == null || '$value'.trim().isEmpty || '$value' == 'null') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 19, color: AppColors.tealDark),
        const SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.inkSoft, fontWeight: FontWeight.w700)),
          Text('$value', style: const TextStyle(height: 1.4)),
        ])),
      ]),
    );
  }

  Widget textSection(String title, dynamic value) {
    if (value == null || '$value'.trim().isEmpty || '$value' == 'null') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        Text('$value', style: const TextStyle(height: 1.55, color: AppColors.inkSoft)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading && item == null) return Scaffold(appBar: AppBar(), body: loadingView());
    if (item == null) return Scaffold(appBar: AppBar(), body: Padding(padding: const EdgeInsets.all(16), child: errorView(error ?? 'Profil tidak ditemukan.', retry: load)));
    final d = item!;
    final image = absoluteUrl('${d['image'] ?? ''}');
    return Scaffold(
      appBar: AppBar(title: const Text('Profil Terverifikasi')),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(children: [
          if (image.isNotEmpty)
            ResilientNetworkImage(image, height: 240, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(height: 180, color: AppColors.paperBlue, child: const Icon(Icons.storefront_outlined, size: 50))),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Sebagian detail server belum dapat dimuat.', style: TextStyle(color: Colors.orange.shade800, fontSize: 12))),
              Wrap(spacing: 7, runSpacing: 7, children: [
                const Chip(avatar: Icon(Icons.verified, size: 17, color: AppColors.tealDark), label: Text('Disetujui dan terverifikasi')),
                if ('${d['unggulan'] ?? 0}' == '1') const Chip(avatar: Icon(Icons.star, size: 17), label: Text('Unggulan')),
              ]),
              const SizedBox(height: 7),
              Text('${d['title'] ?? '-'}', style: const TextStyle(fontSize: 29, height: 1.08, fontWeight: FontWeight.w900)),
              if ('${d['subtitle'] ?? ''}'.isNotEmpty) Text('${d['subtitle']}', style: const TextStyle(fontSize: 15, color: AppColors.inkSoft)),
              if ('${d['category'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Text('${d['category']}', style: const TextStyle(color: AppColors.tealDark, fontWeight: FontWeight.w800))),
              const SizedBox(height: 18),
              info('Nomor registrasi', d['registration_number'], icon: Icons.confirmation_number_outlined),
              info('Lokasi', d['location'], icon: Icons.location_on_outlined),
              info('Alamat', d['address'], icon: Icons.map_outlined),
              if (d['year_started'] != null) info('Mulai usaha', d['year_started'], icon: Icons.calendar_month_outlined),
              if (d['employee_count'] != null) info('Jumlah tenaga kerja', d['employee_count'], icon: Icons.groups_outlined),
              if (d['role'] != null) info('Jabatan / posisi', d['role'], icon: Icons.badge_outlined),
              if (d['workplace'] != null) info('Tempat bertugas', d['workplace'], icon: Icons.business_outlined),
              if (d['start_month'] != null || d['start_year'] != null) info('Mulai bertugas', '${d['start_month'] ?? '-'} / ${d['start_year'] ?? '-'}', icon: Icons.calendar_month_outlined),
              if (d['organization_kind'] != null) info('Kategori organisasi', d['organization_kind'], icon: Icons.groups_2_outlined),
              if (d['legal_status'] != null) info('Status badan hukum', d['legal_status'], icon: Icons.gavel_outlined),
              if (d['legal_number'] != null) info('Nomor akta', d['legal_number'], icon: Icons.description_outlined),
              if (d['chairman'] != null) info('Ketua', d['chairman'], icon: Icons.person_outline),
              textSection('Tentang', d['description']),
              textSection('Produk / Jasa', d['products_services']),
              textSection('Visi', d['vision']),
              textSection('Misi', d['mission']),
              textSection('Prestasi', d['achievements']),
              textSection('Pelatihan', d['trainings']),
              textSection('Pameran / Kegiatan', d['exhibitions']),
              textSection('Visi & Misi Organisasi', d['vision_mission']),
              if ('${d['social_media'] ?? ''}'.isNotEmpty || '${d['website'] ?? ''}'.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text('Tautan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                const SizedBox(height: 7),
                if ('${d['social_media'] ?? ''}'.isNotEmpty) OutlinedButton.icon(onPressed: () => openUrl('${d['social_media']}'), icon: const Icon(Icons.alternate_email), label: const Text('Media Sosial')),
                if ('${d['website'] ?? ''}'.isNotEmpty) OutlinedButton.icon(onPressed: () => openUrl('${d['website']}'), icon: const Icon(Icons.language), label: const Text('Website')),
              ],
              if (related.isNotEmpty) ...[
                const SizedBox(height: 26),
                const SectionTitle(eyebrow: 'PROFIL LAINNYA', title: 'Direktori terkait'),
                const SizedBox(height: 9),
                ...related.map((x) {
                  final r = Map<String, dynamic>.from(x as Map);
                  return Card(
                    child: ListTile(
                      title: Text('${r['title'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('${r['category'] ?? r['subtitle'] ?? ''}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DirectoryDetailScreen(type: '${r['type'] ?? widget.type}', id: int.parse('${r['id']}'), fallback: r))),
                    ),
                  );
                }),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
