import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import '../../core/resilient_network_image.dart';

import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../core/api_client.dart';
import '../common/ui_helpers.dart';

class DetectionMonitoringScreen extends StatefulWidget {
  const DetectionMonitoringScreen({super.key});

  @override
  State<DetectionMonitoringScreen> createState() => _DetectionMonitoringScreenState();
}

class _DetectionMonitoringScreenState extends State<DetectionMonitoringScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> items = [];
  String search = '';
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
      final response = await ApiClient.instance.get('/api/mobile/detections', query: {'limit': 1000});
      final raw = response['data'];
      final source = raw is Map ? (raw['items'] as List? ?? const []) : (raw as List? ?? const []);
      final rows = source
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (mounted) setState(() => items = rows);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  List<Map<String, dynamic>> _detections(Map<String, dynamic> item) {
    final value = item['detections'];
    final result = <Map<String, dynamic>>[];
    dynamic normalized = value;
    if (value is String && value.trim().isNotEmpty) {
      try { normalized = jsonDecode(value); } catch (_) {}
    }
    if (normalized is List) {
      for (final row in normalized) {
        if (row is Map) result.add(Map<String, dynamic>.from(row));
      }
    } else if (normalized is Map) {
      for (final row in normalized.values) {
        if (row is Map) result.add(Map<String, dynamic>.from(row));
      }
    }
    if (result.isEmpty && '${item['deteksi_utama'] ?? ''}'.trim().isNotEmpty) {
      result.add({
        'label': '${item['deteksi_utama']}',
        'confidence': double.tryParse('${item['confidence'] ?? 0}') ?? 0,
      });
    }
    return result;
  }

  Map<String, Map<String, dynamic>> _groupedDetections(Map<String, dynamic> item) {
    final grouped = <String, Map<String, dynamic>>{};
    for (final detection in _detections(item)) {
      final label = '${detection['label'] ?? ''}'.trim();
      if (label.isEmpty) continue;
      final score = double.tryParse('${detection['confidence'] ?? 0}') ?? 0;
      final current = grouped[label] ?? {'count': 0, 'maxConfidence': 0.0};
      current['count'] = (current['count'] as int) + 1;
      current['maxConfidence'] = max(current['maxConfidence'] as double, score);
      grouped[label] = current;
    }
    return grouped;
  }

  Map<String, int> _countBy(String key) {
    final counts = <String, int>{};
    for (final item in items) {
      final value = '${item[key] ?? ''}'.trim();
      if (value.isEmpty) continue;
      counts[value] = (counts[value] ?? 0) + 1;
    }
    return counts;
  }

  Map<String, int> _countAllDetections() {
    final counts = <String, int>{};
    for (final item in items) {
      for (final detection in _detections(item)) {
        final label = '${detection['label'] ?? ''}'.trim();
        if (label.isEmpty) continue;
        counts[label] = (counts[label] ?? 0) + 1;
      }
    }
    return counts;
  }

  List<MapEntry<String, int>> _top(Map<String, int> source, [int limit = 6]) {
    final rows = source.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value) != 0 ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    return rows.take(limit).toList();
  }

  int get _todayCount {
    final now = DateTime.now();
    return items.where((item) {
      final date = DateTime.tryParse('${item['created_at'] ?? ''}'.replaceFirst(' ', 'T'));
      return date != null && date.year == now.year && date.month == now.month && date.day == now.day;
    }).length;
  }

  int get _weekCount {
    final threshold = DateTime.now().subtract(const Duration(days: 7));
    return items.where((item) {
      final date = DateTime.tryParse('${item['created_at'] ?? ''}'.replaceFirst(' ', 'T'));
      return date != null && date.isAfter(threshold);
    }).length;
  }

  List<MapEntry<String, int>> get _dailyTrend {
    final now = DateTime.now();
    final result = <MapEntry<String, int>>[];
    for (var offset = 6; offset >= 0; offset--) {
      final date = DateTime(now.year, now.month, now.day).subtract(Duration(days: offset));
      var count = 0;
      for (final item in items) {
        final parsed = DateTime.tryParse('${item['created_at'] ?? ''}'.replaceFirst(' ', 'T'));
        if (parsed != null && parsed.year == date.year && parsed.month == date.month && parsed.day == date.day) count++;
      }
      result.add(MapEntry('${date.day}/${date.month}', count));
    }
    return result;
  }

  Future<void> _deleteReport(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus laporan deteksi?'),
        content: const Text(
          'Record laporan di database MySQL dan foto hasil deteksi yang dikelola backend akan dihapus permanen.',
        ),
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
      final response = await ApiClient.instance.delete('/api/mobile/detections', data: {'id': item['id']});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${response['message'] ?? 'Laporan deteksi berhasil dihapus.'}')),
        );
      }
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => deletingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return loadingView('Memuat monitoring deteksi…');
    if (error != null) return Padding(padding: const EdgeInsets.all(16), child: errorView(error!, retry: load));

    final locationTop = _top(_countBy('lokasi_nama'));
    final reporterTop = _top(_countBy('nama_pelapor'));
    final detectionTop = _top(_countAllDetections());
    final q = search.trim().toLowerCase();
    final filtered = items.where((item) {
      if (q.isEmpty) return true;
      final detectionText = _groupedDetections(item).keys.join(' ');
      return [
        item['nama_pelapor'],
        item['lokasi_nama'],
        item['lokasi_jenis'],
        item['catatan'],
        detectionText,
      ].any((value) => '${value ?? ''}'.toLowerCase().contains(q));
    }).toList();

    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
        children: [
          const SectionTitle(
            eyebrow: 'MONITORING DETEKSI',
            title: 'Laporan dari lapangan',
            subtitle: 'Foto yang ditampilkan adalah foto hasil deteksi dengan bounding box. Statistik jenis sampah menghitung seluruh objek yang terdeteksi.',
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.35,
            children: [
              _statCard('Total laporan', items.length, Icons.assignment_outlined),
              _statCard('Hari ini', _todayCount, Icons.today_outlined),
              _statCard('7 hari terakhir', _weekCount, Icons.date_range_outlined),
              _statCard('Lokasi tercatat', _countBy('lokasi_nama').length, Icons.place_outlined),
            ],
          ),
          const SizedBox(height: 20),
          _panel(
            title: 'Grafik laporan 7 hari terakhir',
            subtitle: 'Jumlah laporan masuk per hari.',
            child: SizedBox(height: 220, child: SimpleBarChart(data: _dailyTrend)),
          ),
          const SizedBox(height: 12),
          _panel(
            title: 'Lokasi dengan laporan terbanyak',
            subtitle: locationTop.isEmpty ? 'Belum ada data lokasi.' : 'Terbanyak: ${locationTop.first.key} (${locationTop.first.value} laporan)',
            child: _ranking(locationTop, Icons.location_on_outlined),
          ),
          const SizedBox(height: 12),
          _panel(
            title: 'Pelapor paling aktif',
            subtitle: reporterTop.isEmpty ? 'Belum ada data pelapor.' : 'Terbanyak: ${reporterTop.first.key} (${reporterTop.first.value} laporan)',
            child: _ranking(reporterTop, Icons.person_outline),
          ),
          if (detectionTop.isNotEmpty) ...[
            const SizedBox(height: 12),
            _panel(
              title: 'Jenis sampah paling sering terdeteksi',
              subtitle: 'Menghitung seluruh objek hasil deteksi, bukan hanya prediksi dengan confidence tertinggi.',
              child: _ranking(detectionTop, Icons.auto_awesome_outlined),
            ),
          ],
          const SizedBox(height: 22),
          SectionTitle(
            eyebrow: 'DAFTAR LAPORAN',
            title: 'Riwayat deteksi',
            trailing: IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
          ),
          TextField(
            onChanged: (value) => setState(() => search = value),
            decoration: const InputDecoration(
              hintText: 'Cari pelapor, lokasi, semua jenis sampah, atau catatan…',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const EmptyState(
              icon: Icons.manage_search_outlined,
              title: 'Tidak ada laporan',
              message: 'Belum ada laporan yang sesuai dengan pencarian.',
            )
          else
            ...filtered.map(_reportCard),
        ],
      ),
    );
  }

  Widget _statCard(String label, int value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: AppColors.portalAccentSoft, borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, color: AppColors.portalNavy, size: 21),
            ),
            const Spacer(),
            Text('$value', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: AppColors.ink)),
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.inkSoft)),
          ],
        ),
      ),
    );
  }

  Widget _panel({required String title, required String subtitle, required Widget child}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft, height: 1.35)),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }

  Widget _ranking(List<MapEntry<String, int>> rows, IconData icon) {
    if (rows.isEmpty) return const Text('Belum ada data.', style: TextStyle(color: AppColors.inkSoft));
    final maxValue = rows.map((e) => e.value).fold<int>(1, max);
    return Column(
      children: rows.asMap().entries.map((entry) {
        final index = entry.key;
        final row = entry.value;
        return Padding(
          padding: EdgeInsets.only(bottom: index == rows.length - 1 ? 0 : 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.portalAccentSoft,
                child: Icon(icon, size: 17, color: AppColors.portalNavy),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(row.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text('${row.value}', style: const TextStyle(fontWeight: FontWeight.w900)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: row.value / maxValue,
                        minHeight: 7,
                        backgroundColor: AppColors.portalAccentSoft,
                        color: AppColors.portalAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _detectionChips(Map<String, dynamic> item) {
    final grouped = _groupedDetections(item);
    if (grouped.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: grouped.entries.map((entry) {
        final count = entry.value['count'] as int;
        final confidence = entry.value['maxConfidence'] as double;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: AppColors.portalAccentSoft, borderRadius: BorderRadius.circular(999)),
          child: Text(
            '${entry.key} ×$count • ${(confidence * 100).toStringAsFixed(0)}%',
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.portalNavy),
          ),
        );
      }).toList(),
    );
  }

  Widget _reportCard(Map<String, dynamic> item) {
    final image = _absoluteUrl('${item['image_url'] ?? item['image'] ?? item['foto'] ?? ''}');
    final location = '${item['lokasi_nama'] ?? '-'}';
    final reporter = '${item['nama_pelapor'] ?? '-'}';
    final coords = '${item['latitude'] ?? '-'}, ${item['longitude'] ?? '-'}';
    final note = '${item['catatan'] ?? ''}'.trim();
    final isDeleting = deletingId == item['id'];

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.zero,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => _showDetail(item),
              child: SizedBox(
                width: 104,
                height: 138,
                child: image.isEmpty
                    ? Container(color: AppColors.paperBlue, child: const Icon(Icons.image_outlined, color: AppColors.portalAccent))
                    : ResilientNetworkImage(
                        image,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(color: AppColors.paperBlue, child: const Icon(Icons.broken_image_outlined)),
                      ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(location, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900))),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Hapus laporan dan foto R2',
                          onPressed: isDeleting ? null : () => _deleteReport(item),
                          color: Colors.red.shade700,
                          icon: isDeleting
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                    Text('Pelapor: $reporter', style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft)),
                    const SizedBox(height: 6),
                    _detectionChips(item),
                    const SizedBox(height: 6),
                    Text(displayDate(item['created_at']), style: const TextStyle(fontSize: 11.5, color: AppColors.inkSoft)),
                    if (note.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: AppColors.inkSoft)),
                      ),
                    const SizedBox(height: 4),
                    Text(coords, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: AppColors.inkSoft)),
                    TextButton.icon(
                      onPressed: () => _showDetail(item),
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('Lihat detail'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDetail(Map<String, dynamic> item) async {
    final image = _absoluteUrl('${item['image_url'] ?? item['image'] ?? item['foto'] ?? ''}');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .84,
        maxChildSize: .96,
        minChildSize: .45,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
          children: [
            Center(child: Container(width: 46, height: 5, decoration: BoxDecoration(color: AppColors.portalBorder, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 16),
            const Text('Detail Laporan Deteksi', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            const Text('Foto di bawah adalah foto hasil deteksi yang disimpan ke Cloudflare R2.', style: TextStyle(color: AppColors.inkSoft)),
            const SizedBox(height: 14),
            if (image.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ResilientNetworkImage(image, height: 280, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            const SizedBox(height: 16),
            _detailRow('Pelapor', '${item['nama_pelapor'] ?? '-'}'),
            _detailRow('Lokasi', '${item['lokasi_nama'] ?? '-'}'),
            _detailRow('Kategori lokasi', _locationTypeLabel('${item['lokasi_jenis'] ?? ''}')),
            _detailRow('Koordinat', '${item['latitude'] ?? '-'}, ${item['longitude'] ?? '-'}'),
            _detailRow('Jumlah objek', '${_detections(item).length}'),
            const Text('SEMUA HASIL DETEKSI', style: TextStyle(fontSize: 10.5, letterSpacing: .8, fontWeight: FontWeight.w800, color: AppColors.inkSoft)),
            const SizedBox(height: 7),
            _detectionChips(item),
            const SizedBox(height: 14),
            ..._detections(item).asMap().entries.map((entry) {
              final detection = entry.value;
              return _detailRow(
                'Objek ${entry.key + 1}',
                '${detection['label'] ?? '-'} • ${_confidenceText(detection['confidence'])}',
              );
            }),
            _detailRow('Waktu laporan', '${item['created_at'] ?? '-'}'),
            _detailRow('Catatan', '${item['catatan'] ?? '-'}'),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700, side: BorderSide(color: Colors.red.shade200)),
              onPressed: deletingId == item['id'] ? null : () async {
                Navigator.pop(context);
                await _deleteReport(item);
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus Laporan + Foto R2'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: const TextStyle(fontSize: 10.5, letterSpacing: .8, fontWeight: FontWeight.w800, color: AppColors.inkSoft)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 14.5, height: 1.4, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  String _confidenceText(dynamic value) {
    final n = double.tryParse('${value ?? ''}');
    return n == null ? '-' : '${(n * 100).toStringAsFixed(1)}%';
  }

  String _locationTypeLabel(String type) => switch (type) {
        'tempat-wisata' => 'Tempat Wisata',
        'kuliner' => 'Kuliner',
        'hotel' => 'Hotel',
        'satwa-endemik' => 'Satwa Endemik',
        _ => type.isEmpty ? '-' : type,
      };

  String _absoluteUrl(String value) {
    final raw = value.trim();
    if (raw.isEmpty || raw == 'null') return '';
    final uri = Uri.tryParse(raw);
    if (uri != null && uri.hasScheme) return raw;
    final base = Uri.parse(AppConfig.apiBaseUrl);
    return base.resolve(raw.startsWith('/') ? raw : '/$raw').toString();
  }
}

class SimpleBarChart extends StatelessWidget {
  final List<MapEntry<String, int>> data;
  const SimpleBarChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final maxValue = data.isEmpty ? 1 : max(1, data.map((e) => e.value).fold<int>(0, max));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: data.map((entry) {
        final ratio = entry.value / maxValue;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('${entry.value}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.inkSoft)),
                const SizedBox(height: 5),
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: ratio == 0 ? .02 : max(.05, ratio),
                      widthFactor: .72,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.portalAccent,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(entry.key, style: const TextStyle(fontSize: 10.5, color: AppColors.inkSoft)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
