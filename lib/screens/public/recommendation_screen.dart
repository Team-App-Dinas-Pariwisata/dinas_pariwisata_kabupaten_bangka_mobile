import 'package:flutter/material.dart';
import '../../core/resilient_network_image.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';
import 'public_shell.dart' show absoluteUrl;
import 'tourism_screen.dart';

class RecommendationScreen extends StatefulWidget {
  final Map<String, String>? initial;
  const RecommendationScreen({super.key, this.initial});

  @override
  State<RecommendationScreen> createState() => _RecommendationScreenState();
}

class _RecommendationScreenState extends State<RecommendationScreen> {
  final keyword = TextEditingController();
  final latitude = TextEditingController();
  final longitude = TextEditingController();
  final maxDistance = TextEditingController(text: '50');
  final maxBudget = TextEditingController();

  String category = 'tempat-wisata';
  String halalMode = 'semua';
  bool parking = false;
  bool prayerRoom = false;
  bool childFriendly = false;
  bool familyFriendly = false;
  bool seniorFriendly = false;
  bool deliveryOnly = false;
  bool observationOnly = false;
  bool educationalLocationOnly = false;
  double minStars = 0;

  bool loadingCriteria = true;
  bool searching = false;
  bool locating = false;
  String? error;
  String? locationMessage;
  List<dynamic> criteria = [];
  final Map<String, double> priorities = {};
  List<dynamic> results = [];
  Map<String, dynamic>? meta;
  bool hasSearched = false;

  // Filter dimulai dalam keadaan terbuka. Setelah rekomendasi berhasil
  // ditemukan, panel akan menutup otomatis agar hasil langsung terlihat.
  bool filtersExpanded = true;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _filterPanelKey = GlobalKey();

  final categories = const {
    'tempat-wisata': 'Tempat Wisata',
    'kuliner': 'Kuliner',
    'hotel': 'Hotel',
    'satwa-endemik': 'Satwa Endemik',
  };

  @override
  void initState() {
    super.initState();
    _applyInitial();
    loadCriteria(autoSearch: widget.initial?['auto'] == '1');
  }

  @override
  void dispose() {
    keyword.dispose();
    latitude.dispose();
    longitude.dispose();
    maxDistance.dispose();
    maxBudget.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _applyInitial() {
    final p = widget.initial;
    if (p == null) return;
    if (categories.containsKey(p['category'])) category = p['category']!;
    keyword.text = p['keyword'] ?? '';
    latitude.text = p['latitude'] ?? '';
    longitude.text = p['longitude'] ?? '';
    if (p.containsKey('maxDistanceKm')) maxDistance.text = p['maxDistanceKm'] ?? '';
    final incomingBudget = p['maxBudget'] ?? '';
    final inferredBudget = incomingBudget.isNotEmpty ? _budgetFromText(p['aiMessage'] ?? '') : null;
    maxBudget.text = inferredBudget != null ? inferredBudget.round().toString() : incomingBudget;
    parking = p['parking'] == '1';
    prayerRoom = p['prayerRoom'] == '1';
    childFriendly = p['childFriendly'] == '1';
    familyFriendly = p['familyFriendly'] == '1';
    seniorFriendly = p['seniorFriendly'] == '1';
    deliveryOnly = p['deliveryOnly'] == '1';
    observationOnly = p['observationOnly'] == '1';
    educationalLocationOnly = p['educationalLocationOnly'] == '1';
    if (['halal', 'bersertifikat'].contains(p['halalMode'])) halalMode = p['halalMode']!;
    minStars = (double.tryParse(p['minStars'] ?? '') ?? 0).clamp(0.0, 5.0).toDouble();
  }

  Map<String, double> _initialPriorityOverrides() {
    final out = <String, double>{};
    final raw = widget.initial?['priorities'] ?? '';
    for (final token in raw.split(',')) {
      final parts = token.split(':');
      if (parts.length != 2) continue;
      final v = double.tryParse(parts[1]);
      if (parts[0].trim().isNotEmpty && v != null) out[parts[0].trim()] = v.clamp(1.0, 5.0).toDouble();
    }
    return out;
  }

  Future<void> loadCriteria({bool autoSearch = false}) async {
    setState(() {
      loadingCriteria = true;
      error = null;
      results = [];
      meta = null;
      hasSearched = false;
      filtersExpanded = true;
    });
    try {
      final response = await ApiClient.instance.get('/api/public/rekomendasi', query: {'category': category});
      final list = ((response['data'] as Map?)?['criteria'] as List?) ?? [];
      final overrides = _initialPriorityOverrides();
      if (!mounted) return;
      setState(() {
        criteria = list;
        priorities
          ..clear()
          ..addEntries(list.map((x) {
            final m = Map<String, dynamic>.from(x as Map);
            final code = '${m['code'] ?? ''}';
            return MapEntry(code, overrides[code] ?? 3);
          }));
      });
      if (autoSearch) await runSearch();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loadingCriteria = false);
    }
  }

  void changeCategory(String value) {
    setState(() {
      category = value;
      halalMode = 'semua';
      parking = prayerRoom = childFriendly = familyFriendly = seniorFriendly = false;
      deliveryOnly = observationOnly = educationalLocationOnly = false;
      minStars = 0;
      maxBudget.clear();
      filtersExpanded = true;
    });
    loadCriteria();
  }

  Future<void> detectLocation() async {
    setState(() {
      locating = true;
      locationMessage = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Layanan lokasi belum aktif. Aktifkan GPS atau isi koordinat secara manual.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Izin lokasi belum diberikan. Isi latitude dan longitude secara manual bila diperlukan.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      latitude.text = position.latitude.toStringAsFixed(7);
      longitude.text = position.longitude.toStringAsFixed(7);
      if (mounted) setState(() => locationMessage = 'Lokasi berhasil digunakan dengan akurasi ±${position.accuracy.round()} meter.');
    } catch (e) {
      if (mounted) setState(() => locationMessage = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  double? n(TextEditingController c) => c.text.trim().isEmpty ? null : double.tryParse(c.text.trim().replaceAll(',', '.'));

  double? _budgetFromText(String text) {
    final normalized = text.toLowerCase();

    final rupiah = RegExp(r'\brp\s*(\d{1,3}(?:\.\d{3})+|\d+)(?:,(\d+))?').firstMatch(normalized);
    if (rupiah != null) {
      final integer = rupiah.group(1)!.replaceAll('.', '');
      final amount = double.tryParse(rupiah.group(2) != null ? '$integer.${rupiah.group(2)}' : integer);
      if (amount != null) return amount;
    }

    final compact = RegExp(r'(\d+(?:[.,]\d+)?)\s*(ribu|rb|k|juta|jt)\b').firstMatch(normalized);
    if (compact != null) {
      final rawNumber = compact.group(1)!.replaceAll(',', '.');
      final number = double.tryParse(rawNumber);
      if (number == null) return null;
      final unit = compact.group(2)!;
      final multiplier = (unit == 'juta' || unit == 'jt') ? 1000000.0 : 1000.0;
      return number * multiplier;
    }

    final contextual = RegExp(r'(?:harga|tiket|budget|biaya)[^0-9]{0,40}(\d{1,3}(?:\.\d{3})+)').firstMatch(normalized);
    if (contextual != null) return double.tryParse(contextual.group(1)!.replaceAll('.', ''));

    return null;
  }

  double? budgetN(TextEditingController c) {
    final raw = c.text.trim().toLowerCase();
    if (raw.isEmpty) return null;

    final fromWords = _budgetFromText(raw);
    if (fromWords != null) return fromWords;

    // Format Indonesia: titik lazim dipakai sebagai pemisah ribuan, mis. 20.000.
    // Untuk nominal Rupiah kita hilangkan titik pemisah ribuan dan gunakan koma sebagai desimal.
    final cleaned = raw.replaceAll(RegExp(r'[^0-9,.-]'), '');
    if (cleaned.isEmpty) return null;
    final normalized = cleaned.replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  Future<void> runSearch() async {
    if (criteria.isEmpty) return;
    setState(() {
      searching = true;
      error = null;
      hasSearched = true;
    });
    try {
      final response = await ApiClient.instance.post('/api/public/rekomendasi', data: {
        'category': category,
        'keyword': keyword.text.trim(),
        'latitude': n(latitude),
        'longitude': n(longitude),
        'maxDistanceKm': n(maxDistance),
        'maxBudget': budgetN(maxBudget),
        'priorities': priorities.map((k, v) => MapEntry(k, v.round())),
        'requirements': {
          'parking': parking,
          'prayerRoom': prayerRoom,
          'childFriendly': childFriendly,
          'familyFriendly': familyFriendly,
          'seniorFriendly': seniorFriendly,
          'halalMode': halalMode,
          'deliveryOnly': deliveryOnly,
          'minStars': minStars.round(),
          'observationOnly': observationOnly,
          'educationalLocationOnly': educationalLocationOnly,
        },
        'limit': 12,
      });
      final data = Map<String, dynamic>.from(response['data'] as Map);
      final items = data['items'] as List? ?? [];
      if (!mounted) return;
      setState(() {
        results = items;
        meta = data;
        if (items.isNotEmpty) filtersExpanded = false;
      });

      if (items.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCollapsedFilter());
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  Widget check(String label, bool value, ValueChanged<bool?> onChanged) => CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: value,
        onChanged: onChanged,
      );

  Widget requirementsSection() {
    final widgets = <Widget>[];
    if (category == 'tempat-wisata') {
      widgets.addAll([
        check('Parkir tersedia', parking, (v) => setState(() => parking = v ?? false)),
        check('Mushola / ruang ibadah', prayerRoom, (v) => setState(() => prayerRoom = v ?? false)),
        check('Cocok untuk anak', childFriendly, (v) => setState(() => childFriendly = v ?? false)),
        check('Cocok untuk keluarga', familyFriendly, (v) => setState(() => familyFriendly = v ?? false)),
        check('Ramah lansia', seniorFriendly, (v) => setState(() => seniorFriendly = v ?? false)),
      ]);
    } else if (category == 'kuliner') {
      widgets.addAll([
        DropdownButtonFormField<String>(
          initialValue: halalMode,
          decoration: const InputDecoration(labelText: 'Status halal'),
          items: const [
            DropdownMenuItem(value: 'semua', child: Text('Semua')),
            DropdownMenuItem(value: 'halal', child: Text('Halal')),
            DropdownMenuItem(value: 'bersertifikat', child: Text('Halal bersertifikat')),
          ],
          onChanged: (v) => setState(() => halalMode = v ?? 'semua'),
        ),
        check('Harus tersedia delivery', deliveryOnly, (v) => setState(() => deliveryOnly = v ?? false)),
      ]);
    } else if (category == 'hotel') {
      widgets.addAll([
        Text('Minimal bintang: ${minStars.round()}'),
        Slider(value: minStars, min: 0, max: 5, divisions: 5, label: '${minStars.round()}', onChanged: (v) => setState(() => minStars = v)),
      ]);
    } else {
      widgets.addAll([
        check('Memiliki lokasi pengamatan', observationOnly, (v) => setState(() => observationOnly = v ?? false)),
        check('Memiliki lokasi edukasi', educationalLocationOnly, (v) => setState(() => educationalLocationOnly = v ?? false)),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
  }

  Future<void> _scrollToCollapsedFilter() async {
    // Tunggu animasi minimize selesai, lalu posisikan panel ringkas di bagian
    // atas viewport. Dengan begitu tombol Buka tetap terlihat dan hasil
    // rekomendasi langsung berada tepat di bawahnya.
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted) return;
    final targetContext = _filterPanelKey.currentContext;
    if (targetContext == null) return;
    await Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      alignment: 0.0,
    );
  }

  void _toggleFilters() {
    setState(() => filtersExpanded = !filtersExpanded);
  }

  String _filterSummary() {
    final parts = <String>[categories[category] ?? category];
    if (keyword.text.trim().isNotEmpty) parts.add('“${keyword.text.trim()}”');
    final distance = maxDistance.text.trim();
    if (distance.isNotEmpty) parts.add('maks. $distance km');
    final budget = maxBudget.text.trim();
    if (budget.isNotEmpty) parts.add('budget Rp$budget');
    return parts.join(' • ');
  }

  Widget _filterForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          initialValue: category,
          decoration: const InputDecoration(labelText: 'Kategori'),
          items: categories.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
          onChanged: searching ? null : (v) { if (v != null && v != category) changeCategory(v); },
        ),
        const SizedBox(height: 10),
        TextField(controller: keyword, decoration: const InputDecoration(labelText: 'Kata kunci', hintText: 'Contoh: pantai, seafood, keluarga')),
        const SizedBox(height: 16),
        const Text('Lokasi dan batas pencarian', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: latitude, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Latitude'))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: longitude, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Longitude'))),
        ]),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: locating ? null : detectLocation,
          icon: locating ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.my_location),
          label: const Text('Gunakan Lokasi Saya'),
        ),
        if (locationMessage != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(locationMessage!, style: const TextStyle(fontSize: 12, color: AppColors.inkSoft))),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: maxDistance, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jarak maks. (km)'))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: maxBudget, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Budget maks. (Rp)'))),
        ]),
        const SizedBox(height: 18),
        const Text('Kebutuhan khusus', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        requirementsSection(),
        const SizedBox(height: 18),
        const Text('Prioritas penilaian', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        if (loadingCriteria)
          loadingView()
        else
          ...criteria.map((x) {
            final c = Map<String, dynamic>.from(x as Map);
            final code = '${c['code']}';
            final value = priorities[code] ?? 3;
            return Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${c['label'] ?? code}', style: const TextStyle(fontWeight: FontWeight.w800))),
                    Text('${value.round()}/5', style: const TextStyle(color: AppColors.tealDark, fontWeight: FontWeight.w800)),
                  ]),
                  Text(c['type'] == 'cost' ? 'Cost, nilai lebih kecil lebih baik' : 'Benefit, nilai lebih besar lebih baik', style: const TextStyle(fontSize: 11, color: AppColors.inkSoft)),
                  Slider(value: value, min: 1, max: 5, divisions: 4, onChanged: (v) => setState(() => priorities[code] = v)),
                  if ('${c['description'] ?? ''}'.isNotEmpty) Text('${c['description']}', style: const TextStyle(fontSize: 12, color: AppColors.inkSoft)),
                ]),
              ),
            );
          }),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: errorView(error!, retry: loadCriteria)),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: searching || loadingCriteria || criteria.isEmpty ? null : runSearch,
            icon: searching ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_awesome),
            label: Text(searching ? 'Menyusun rekomendasi…' : 'Cari Rekomendasi Terbaik'),
          ),
        ),
      ],
    );
  }

  Widget _filterPanel() {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: _toggleFilters,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.tune, color: AppColors.tealDark),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          filtersExpanded ? 'Filter rekomendasi' : 'Filter diminimalkan',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          filtersExpanded
                              ? 'Atur kebutuhan, lokasi, dan prioritas pencarian.'
                              : _filterSummary(),
                          maxLines: filtersExpanded ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: _toggleFilters,
                    icon: Icon(filtersExpanded ? Icons.expand_less : Icons.expand_more),
                    label: Text(filtersExpanded ? 'Tutup' : 'Buka'),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 280),
            firstCurve: Curves.easeOutCubic,
            secondCurve: Curves.easeOutCubic,
            sizeCurve: Curves.easeOutCubic,
            crossFadeState: filtersExpanded ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
              child: _filterForm(),
            ),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  results.isNotEmpty
                      ? '${results.length} hasil siap dilihat di bawah. Tekan “Buka” untuk mengubah filter.'
                      : 'Tekan “Buka” untuk menampilkan kembali filter.',
                  style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pencarian Rekomendasi')),
      body: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          const SectionTitle(
            eyebrow: 'PENCARIAN CERDAS',
            title: 'Temukan rekomendasi berdasarkan kebutuhan Anda.',
          ),
          const SizedBox(height: 14),
          KeyedSubtree(key: _filterPanelKey, child: _filterPanel()),
          const SizedBox(height: 20),
          const SectionTitle(
              eyebrow: 'HASIL REKOMENDASI',
            title: 'Ranking berdasarkan preferensi Anda',
          ),
          if (meta != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                '${meta!['totalMatched'] ?? results.length} dari ${meta!['totalCandidates'] ?? results.length} alternatif lolos filter.',
                style: const TextStyle(color: AppColors.inkSoft),
              ),
            ),
          const SizedBox(height: 10),
          if (!hasSearched)
            const EmptyState(
              icon: Icons.star_outline,
              title: 'Belum ada hasil',
              message: 'Lengkapi kebutuhan Anda lalu jalankan pencarian.',
            )
          else if (searching)
            loadingView()
          else if (results.isEmpty && error == null)
            const EmptyState(
              icon: Icons.search_off,
              title: 'Belum ada alternatif yang cocok',
              message: 'Naikkan batas budget atau jarak, atau kurangi kebutuhan wajib.',
            )
          else
            ...results.map((x) => _RecommendationCard(category: category, item: Map<String, dynamic>.from(x as Map))),
        ],
      ),
    );
  }

}

class _RecommendationCard extends StatelessWidget {
  final String category;
  final Map<String, dynamic> item;
  const _RecommendationCard({required this.category, required this.item});

  @override
  Widget build(BuildContext context) {
    final image = absoluteUrl('${item['image'] ?? ''}');
    final score = ((double.tryParse('${item['score'] ?? 0}') ?? 0) * 100).round();
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TourismDetailScreen(
              kind: category,
              slug: '${item['slug'] ?? ''}',
              fallback: item,
            ),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (image.isNotEmpty) ResilientNetworkImage(image, height: 150, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(color: AppColors.portalNavy, borderRadius: BorderRadius.circular(20)),
                  child: Text('#${item['rank'] ?? '-'}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
                const Spacer(),
                Text('$score/100', style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.tealDark)),
              ]),
              const SizedBox(height: 8),
              Text('${item['title'] ?? '-'}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              if ('${item['category'] ?? ''}'.isNotEmpty) Text('${item['category']}', style: const TextStyle(color: AppColors.inkSoft)),
              if ('${item['address'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('⌖ ${item['address']}', style: const TextStyle(fontSize: 12, color: AppColors.inkSoft))),
              if (item['distanceKm'] != null || item['priceFrom'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(spacing: 8, runSpacing: 6, children: [
                    if (item['distanceKm'] != null) Chip(label: Text('${item['distanceKm']} km')),
                    if (item['priceFrom'] != null) Chip(label: Text('Mulai Rp${item['priceFrom']}')),
                  ]),
                ),
              if (item['reasons'] is List && (item['reasons'] as List).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(spacing: 6, runSpacing: 5, children: (item['reasons'] as List).map((x) => Chip(label: Text('$x'))).toList()),
                ),
              if (item['criteria'] is List && (item['criteria'] as List).isNotEmpty)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Alasan penilaian', style: TextStyle(fontWeight: FontWeight.w700)),
                  children: (item['criteria'] as List).map((x) {
                    final c = Map<String, dynamic>.from(x as Map);
                    final match = ((double.tryParse('${c['normalizedValue'] ?? 0}') ?? 0) * 100).round();
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${c['label'] ?? ''}'),
                      subtitle: Text('${c['valueLabel'] ?? ''}'),
                      trailing: Text('$match%'),
                    );
                  }).toList(),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
