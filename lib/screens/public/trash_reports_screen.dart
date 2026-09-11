import 'dart:convert';

import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../core/resilient_network_image.dart';
import '../common/ui_helpers.dart';

class TrashReportsScreen extends StatefulWidget {
  const TrashReportsScreen({super.key});

  @override
  State<TrashReportsScreen> createState() => _TrashReportsScreenState();
}

class _TrashReportsScreenState extends State<TrashReportsScreen> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> reports = [];

  @override
  void initState() {
    super.initState();
    loadReports();
  }

  Future<void> loadReports() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final response = await ApiClient.instance.get('/api/mobile/detections');
      final raw = response['data'];
      final source = raw is Map
          ? (raw['items'] as List? ?? raw['detections'] as List? ?? const [])
          : (raw is List ? raw : const []);
      final rows = source
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (mounted) setState(() => reports = rows);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ---- field helpers ----

  String _getJenis(Map<String, dynamic> item) {
    final utama = '${item['deteksi_utama'] ?? ''}'.trim();
    if (utama.isNotEmpty) return utama;
    return '-';
  }

  String _getLokasi(Map<String, dynamic> item) {
    return '${item['lokasi_nama'] ?? item['location_name'] ?? item['location'] ?? '-'}'.trim();
  }

  String _getLokasiJenis(Map<String, dynamic> item) {
    final type = '${item['lokasi_jenis'] ?? ''}'.trim();
    return switch (type) {
      'tempat-wisata' => 'Tempat Wisata',
      'kuliner' => 'Kuliner',
      'hotel' => 'Hotel',
      'satwa-endemik' => 'Satwa Endemik',
      _ => type.isEmpty ? '-' : type,
    };
  }

  String _getCatatan(Map<String, dynamic> item) {
    final value = '${item['catatan'] ?? item['note'] ?? ''}'.trim();
    return value.isEmpty ? '-' : value;
  }

  String _getImageUrl(Map<String, dynamic> item) {
    final raw = '${item['image_url'] ?? item['image'] ?? item['foto'] ?? item['gambar'] ?? ''}'.trim();
    if (raw.isEmpty || raw == 'null') return '';
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    final base = AppConfig.apiBaseUrl.endsWith('/')
        ? AppConfig.apiBaseUrl.substring(0, AppConfig.apiBaseUrl.length - 1)
        : AppConfig.apiBaseUrl;
    return raw.startsWith('/') ? '$base$raw' : '$base/$raw';
  }

  String _getNama(Map<String, dynamic> item) {
    return '${item['nama_pelapor'] ?? item['name'] ?? '-'}'.trim();
  }

  String _getKoordinat(Map<String, dynamic> item) {
    final lat = item['latitude'];
    final lon = item['longitude'];
    if (lat == null && lon == null) return '-';
    return '${lat ?? '-'}, ${lon ?? '-'}';
  }

  int _getJumlahObjek(Map<String, dynamic> item) {
    final n = int.tryParse('${item['jumlah_objek'] ?? ''}');
    if (n != null) return n;
    return _parseDetections(item).length;
  }

  List<Map<String, dynamic>> _parseDetections(Map<String, dynamic> item) {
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
    }
    if (result.isEmpty && _getJenis(item) != '-') {
      result.add({
        'label': _getJenis(item),
        'confidence': double.tryParse('${item['confidence'] ?? 0}') ?? 0,
      });
    }
    return result;
  }

  String _getConfidenceText(dynamic value) {
    final n = double.tryParse('${value ?? ''}');
    return n == null ? '-' : '${(n * 100).toStringAsFixed(1)}%';
  }

  // ---- UI ----

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Deteksi Sampah'),
        actions: [
          IconButton(onPressed: loadReports, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: loadReports,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (loading) return const Center(child: CircularProgressIndicator());

    if (error != null) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
          const Icon(Icons.cloud_off_outlined, size: 56, color: AppColors.inkSoft),
          const SizedBox(height: 16),
          Text(
            error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.inkSoft),
          ),
          const SizedBox(height: 16),
          Center(
            child: FilledButton.icon(
              onPressed: loadReports,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ),
        ],
      );
    }

    if (reports.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 80),
          EmptyState(
            icon: Icons.inbox_outlined,
            title: 'Belum ada laporan',
            message: 'Laporan deteksi sampah yang sudah dikirim akan tampil di sini.',
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
      itemCount: reports.length,
      itemBuilder: (context, index) => _reportCard(reports[index]),
    );
  }

  Widget _reportCard(Map<String, dynamic> item) {
    final image = _getImageUrl(item);
    final jenis = _getJenis(item);
    final lokasi = _getLokasi(item);
    final nama = _getNama(item);
    final jumlah = _getJumlahObjek(item);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showDetail(item),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail
            SizedBox(
              width: 110,
              height: 140,
              child: image.isEmpty
                  ? Container(
                      color: AppColors.paperBlue,
                      child: const Icon(Icons.image_outlined, size: 36, color: AppColors.portalAccent),
                    )
                  : ResilientNetworkImage(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: AppColors.paperBlue,
                        child: const Icon(Icons.broken_image_outlined, size: 36),
                      ),
                    ),
            ),
            // Info
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Jenis sampah badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.portalAccentSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        jenis,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.portalNavy),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      lokasi,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pelapor: $nama',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$jumlah objek terdeteksi',
                      style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      displayDate(item['created_at']),
                      style: const TextStyle(fontSize: 11, color: AppColors.inkSoft),
                    ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 14, right: 8),
              child: Icon(Icons.chevron_right, color: AppColors.inkSoft),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Detail Bottom Sheet ----

  Future<void> _showDetail(Map<String, dynamic> item) async {
    final image = _getImageUrl(item);
    final detections = _parseDetections(item);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .85,
        maxChildSize: .96,
        minChildSize: .45,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 46,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.portalBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'Detail Laporan Deteksi',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),

            // Gambar hasil deteksi
            if (image.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ResilientNetworkImage(
                  image,
                  height: 260,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Container(
                    height: 260,
                    decoration: BoxDecoration(
                      color: AppColors.paperBlue,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.broken_image_outlined, size: 48, color: AppColors.inkSoft),
                          SizedBox(height: 8),
                          Text('Gambar tidak dapat dimuat', style: TextStyle(color: AppColors.inkSoft)),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else
              Container(
                height: 180,
                decoration: BoxDecoration(
                  color: AppColors.paperBlue,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.image_not_supported_outlined, size: 48, color: AppColors.inkSoft),
                      SizedBox(height: 8),
                      Text('Tidak ada gambar', style: TextStyle(color: AppColors.inkSoft)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),

            // Detail rows - semua field
            _detailRow('Pelapor', _getNama(item)),
            _detailRow('Jenis Sampah Utama', _getJenis(item)),
            _detailRow('Lokasi', _getLokasi(item)),
            _detailRow('Kategori Lokasi', _getLokasiJenis(item)),
            _detailRow('Koordinat', _getKoordinat(item)),
            _detailRow('Jumlah Objek', '${_getJumlahObjek(item)}'),

            // Semua deteksi
            if (detections.isNotEmpty) ...[
              const Text(
                'SEMUA HASIL DETEKSI',
                style: TextStyle(fontSize: 10.5, letterSpacing: .8, fontWeight: FontWeight.w800, color: AppColors.inkSoft),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: detections.map((d) {
                  final label = '${d['label'] ?? '-'}';
                  final confidence = _getConfidenceText(d['confidence']);
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.portalAccentSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$label \u2022 $confidence',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.portalNavy),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],

            _detailRow('Catatan', _getCatatan(item)),
            _detailRow('Waktu Laporan', '${item['created_at'] ?? '-'}'),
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
          Text(
            label.toUpperCase(),
            style: const TextStyle(fontSize: 10.5, letterSpacing: .8, fontWeight: FontWeight.w800, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 14.5, height: 1.4, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
