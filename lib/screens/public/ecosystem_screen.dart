import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';

class EkrafStatisticsScreen extends StatefulWidget {
  const EkrafStatisticsScreen({super.key});
  @override
  State<EkrafStatisticsScreen> createState() => _EkrafStatisticsScreenState();
}

class _EkrafStatisticsScreenState extends State<EkrafStatisticsScreen> {
  bool loading = true;
  String? error;
  Map<String, dynamic> data = {};

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final r = await ApiClient.instance.get('/api/public/statistik-ekraf');
      if (mounted) setState(() => data = Map<String, dynamic>.from(r as Map));
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget ranking(String title, List<dynamic> items) => Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            const SizedBox(height: 10),
            if (items.isEmpty) const Text('Belum ada data.', style: TextStyle(color: AppColors.inkSoft))
            else ...items.take(17).toList().asMap().entries.map((entry) {
              final m = Map<String, dynamic>.from(entry.value as Map);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  SizedBox(width: 28, child: Text('${entry.key + 1}.', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.tealDark))),
                  Expanded(child: Text('${m['label'] ?? '-'}')),
                  Text('${m['total'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w900)),
                ]),
              );
            }),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Statistik Ekraf')),
        body: loading
            ? loadingView()
            : RefreshIndicator(
                onRefresh: load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const SectionTitle(eyebrow: 'DATA TERVERIFIKASI', title: 'Statistik Pelaku Ekraf Kabupaten Bangka'),
                    const SizedBox(height: 12),
                    if (error != null)
                      errorView(error!, retry: load)
                    else ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: AppColors.portalNavy, borderRadius: BorderRadius.circular(22)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('TOTAL PELAKU EKRAF DISETUJUI', style: TextStyle(color: AppColors.aqua, fontSize: 11, fontWeight: FontWeight.w800)),
                          Text('${data['total'] ?? 0}', style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.w900)),
                          const Text('Data dihitung langsung dari pengajuan berstatus Disetujui.', style: TextStyle(color: Colors.white70)),
                        ]),
                      ),
                      const SizedBox(height: 12),
                      ranking('Sebaran per Kecamatan', data['kecamatan'] as List? ?? []),
                      ranking('Sebaran per Subsektor', data['subsektor'] as List? ?? []),
                    ],
                  ],
                ),
              ),
      );
}

class PublicContactScreen extends StatelessWidget {
  const PublicContactScreen({super.key});

  Future<void> open(BuildContext context, String raw) async {
    final uri = Uri.parse(raw);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tautan tidak dapat dibuka.')));
    }
  }

  Widget contact(BuildContext context, IconData icon, String label, String value, String? uri) => Card(
        child: ListTile(
          leading: CircleAvatar(backgroundColor: AppColors.paperBlue, child: Icon(icon, color: AppColors.tealDark)),
          title: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.inkSoft)),
          subtitle: Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          trailing: uri == null ? null : const Icon(Icons.open_in_new, size: 18),
          onTap: uri == null ? null : () => open(context, uri),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Kontak Kami')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SectionTitle(eyebrow: 'DINAS PARIWISATA DAN KEBUDAYAAN', title: 'Hubungi Kami'),
            const SizedBox(height: 10),
            contact(context, Icons.schedule, 'Jadwal Kerja', 'Senin–Jumat, 08.00–16.00 WIB', null),
            contact(context, Icons.location_on_outlined, 'Alamat', 'Jl. A. Yani (Jalur Dua), Sungailiat, Bangka 33215', 'https://www.google.com/maps/search/?api=1&query=Dinas+Pariwisata+dan+Kebudayaan+Kabupaten+Bangka'),
            contact(context, Icons.email_outlined, 'Email', 'parbudaya2021@bangka.go.id', 'mailto:parbudaya2021@bangka.go.id'),
            contact(context, Icons.phone_outlined, 'Telepon', '(0717) 92496', 'tel:+6271792496'),
          ],
        ),
      );
}
