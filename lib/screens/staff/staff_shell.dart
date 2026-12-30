import 'dart:async';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../core/session_controller.dart';
import '../../data/resource_configs.dart';
import '../../models/form_models.dart';
import '../common/notifications_sheet.dart';
import '../common/resource_form_screen.dart';
import '../common/ui_helpers.dart';
import 'submission_manager_screen.dart';
import 'staff_chat_screen.dart';
import 'detection_monitoring_screen.dart';

class StaffShell extends StatefulWidget {
  final SessionController session;
  const StaffShell({super.key, required this.session});

  @override
  State<StaffShell> createState() => _StaffShellState();
}

class _StaffShellState extends State<StaffShell> {
  int index = 0;
  int unreadNotifs = 0;
  Timer? _notifTimer;

  final labels = [
    'Dashboard',
    'Pengajuan',
    'Berita',
    'Acara',
    'Tempat Wisata',
    'Hotel',
    'Kuliner',
    'Satwa Endemik',
    'Monitoring Deteksi',
    'Laporan',
    'Pengaturan',
    'Chat'
  ];

  @override
  void initState() {
    super.initState();
    _refreshUnreadNotifs();
    _notifTimer = Timer.periodic(
        const Duration(seconds: 15), (_) => _refreshUnreadNotifs());
  }

  @override
  void dispose() {
    _notifTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshUnreadNotifs() async {
    try {
      final res = await ApiClient.instance.get('/api/notifications');
      final count = int.tryParse('${res['unreadCount'] ?? 0}') ?? 0;
      if (mounted && count != unreadNotifs) {
        setState(() => unreadNotifs = count);
      }
    } catch (_) {}
  }

  void _openNotifications() {
    NotificationsSheet.show(
      context,
      onNotificationHandled: _refreshUnreadNotifs,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const StaffDashboardScreen(),
      const SubmissionManagerScreen(),
      ResourceManagerScreen(config: resourceConfigs['berita']!),
      ResourceManagerScreen(config: resourceConfigs['acara']!),
      ResourceManagerScreen(config: resourceConfigs['tempat-wisata']!),
      ResourceManagerScreen(config: resourceConfigs['hotel']!),
      ResourceManagerScreen(config: resourceConfigs['kuliner']!),
      ResourceManagerScreen(config: resourceConfigs['satwa-endemik']!),
      const DetectionMonitoringScreen(),
      const ReportScreen(),
      AccountSettingsScreen(session: widget.session),
      const StaffChatScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.portalNavy,
        foregroundColor: Colors.white,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
        title: Text(labels[index]),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Notifikasi',
            onPressed: _openNotifications,
            icon: Badge(
              isLabelVisible: unreadNotifs > 0,
              label: Text('$unreadNotifs'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: Colors.white,
        child: Column(
          children: [
            RoleDrawerHeader(
              roleLabel: 'Petugas Operasional',
              title: 'SI PARIK BANGKA',
              subtitle: widget.session.user?.email ?? 'Panel Verifikasi & Konten',
              gradientColors: const [
                AppColors.portalNavy2,
                AppColors.portalNavy,
                AppColors.ocean,
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: labels.length,
                itemBuilder: (_, i) {
                  final selected = index == i;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 3),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.oceanSoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      selected: selected,
                      selectedColor: AppColors.ocean,
                      leading: Icon(
                        _icon(i),
                        color: selected ? AppColors.ocean : AppColors.inkSoft,
                      ),
                      title: Text(
                        labels[i],
                        style: TextStyle(
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected ? AppColors.portalNavy : AppColors.ink,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        setState(() => index = i);
                      },
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: ListTile(
                leading: const Icon(Icons.logout, color: AppColors.danger),
                title: const Text(
                  'Keluar',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(context);
                  await widget.session.logout();
                },
              ),
            ),
          ],
        ),
      ),
      body: IndexedStack(index: index, children: pages),
    );
  }

  IconData _icon(int i) => [
        Icons.dashboard_outlined,
        Icons.fact_check_outlined,
        Icons.newspaper_outlined,
        Icons.event_outlined,
        Icons.beach_access_outlined,
        Icons.hotel_outlined,
        Icons.restaurant_outlined,
        Icons.pets_outlined,
        Icons.monitor_heart_outlined,
        Icons.analytics_outlined,
        Icons.settings_outlined,
        Icons.chat_bubble_outline
      ][i];
}

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key});

  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  bool loading = true;
  String? error;
  Map<String, dynamic> data = {};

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
      final response = await ApiClient.instance.get('/api/dashboard/summary');
      if (mounted) {
        setState(() => data = Map<String, dynamic>.from(response['data'] as Map));
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Color _statusAccent(String status) {
    final s = status.toLowerCase();
    if (s.contains('disetujui')) return AppColors.emerald;
    if (s.contains('ditolak')) return AppColors.rose;
    if (s.contains('perbaikan')) return AppColors.amber;
    return AppColors.ocean;
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return loadingView();
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (error != null)
            errorView(error!, retry: load)
          else ...[
            const RoleHeroBanner(
              badge: 'Dashboard Petugas',
              title: 'Aktivitas SI PARIK BANGKA',
              subtitle:
                  'Pantau progres verifikasi pengajuan, publikasi berita, dan agenda pariwisata.',
              icon: Icons.dashboard_rounded,
              gradientColors: [
                AppColors.portalNavy2,
                AppColors.portalNavy,
                AppColors.ocean,
              ],
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.38,
              children: [
                VividStatCard(
                  label: 'Total Pengajuan',
                  value: '${data['total'] ?? 0}',
                  icon: Icons.inbox_outlined,
                  color: AppColors.ocean,
                  softColor: AppColors.oceanSoft,
                ),
                VividStatCard(
                  label: 'Dalam Proses',
                  value: '${data['menunggu'] ?? 0}',
                  icon: Icons.hourglass_top,
                  color: AppColors.amber,
                  softColor: AppColors.amberSoft,
                ),
                VividStatCard(
                  label: 'Disetujui',
                  value: '${data['disetujui'] ?? 0}',
                  icon: Icons.verified_outlined,
                  color: AppColors.emerald,
                  softColor: AppColors.emeraldSoft,
                ),
                VividStatCard(
                  label: 'Ditolak',
                  value: '${data['ditolak'] ?? 0}',
                  icon: Icons.cancel_outlined,
                  color: AppColors.rose,
                  softColor: AppColors.roseSoft,
                ),
                VividStatCard(
                  label: 'Berita',
                  value: '${data['berita'] ?? 0}',
                  icon: Icons.newspaper,
                  color: AppColors.indigo,
                  softColor: AppColors.indigoSoft,
                ),
                VividStatCard(
                  label: 'Acara',
                  value: '${data['acara'] ?? 0}',
                  icon: Icons.event,
                  color: AppColors.coral,
                  softColor: AppColors.coralSoft,
                ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionTitle(eyebrow: 'TERBARU', title: 'Pengajuan terbaru'),
            const SizedBox(height: 8),
            ...(data['recent'] as List? ?? []).map((x) {
              final item = Map<String, dynamic>.from(x as Map);
              final status = '${item['status'] ?? 'Menunggu'}';
              final accent = _statusAccent(status);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.25),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.09),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Container(width: 5, color: accent),
                        Expanded(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            title: Text(
                              '${item['nama'] ?? '-'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '${item['jenis'] ?? ''} • ${item['detail'] ?? ''}\n${item['no_registrasi'] ?? '-'}',
                                style: const TextStyle(
                                  color: AppColors.inkSoft,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            isThreeLine: true,
                            trailing: StatusPill(status),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 100),
        ],
      ),
    );
  }
}

class ResourceManagerScreen extends StatefulWidget {
  final ResourceConfig config;
  const ResourceManagerScreen({super.key, required this.config});

  @override
  State<ResourceManagerScreen> createState() => _ResourceManagerScreenState();
}

class _ResourceManagerScreenState extends State<ResourceManagerScreen> {
  bool loading = true;
  String? error;
  List<dynamic> all = [];
  Map<String, List<FieldOption>> lookups = {};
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
      final r = await Future.wait([
        ApiClient.instance.get('/api/crud', query: {'resource': widget.config.key}),
        ApiClient.instance.get('/api/lookups'),
      ]);
      final lookupData = Map<String, dynamic>.from(r[1]['data'] as Map);
      if (!mounted) return;
      setState(() {
        all = r[0]['data'] as List? ?? [];
        lookups = lookupData.map(
          (k, v) => MapEntry(
            k,
            (v as List? ?? [])
                .map((x) => FieldOption.fromJson(Map<String, dynamic>.from(x as Map)))
                .toList(),
          ),
        );
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String title(Map<String, dynamic> m) {
    for (final k in widget.config.titleKeys) {
      if ('${m[k] ?? ''}'.isNotEmpty) return '${m[k]}';
    }
    return '${widget.config.label} #${m['id'] ?? ''}';
  }

  Future<void> open([Map<String, dynamic>? item]) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResourceFormScreen(
          config: widget.config,
          initial: item,
          lookups: lookups,
        ),
      ),
    );
    if (result != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$result')),
        );
      }
      await load();
    }
  }

  Future<void> remove(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Hapus data?'),
            content: Text('Data “${title(item)}” akan dihapus.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;

    try {
      final r = await ApiClient.instance.delete(
        '/api/crud',
        data: {'resource': widget.config.key, 'id': item['id']},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${r['message']}')),
        );
      }
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = search.toLowerCase();
    final items = all.where((x) {
      final m = Map<String, dynamic>.from(x as Map);
      return q.isEmpty ||
          title(m).toLowerCase().contains(q) ||
          m.values.any((v) => '$v'.toLowerCase().contains(q));
    }).toList();

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            children: [
              TextField(
                onChanged: (v) => setState(() => search = v),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Cari data…',
                ),
              ),
              const SizedBox(height: 12),
              if (loading)
                loadingView()
              else if (error != null)
                errorView(error!, retry: load)
              else if (items.isEmpty)
                EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Belum ada ${widget.config.label}',
                  message: 'Tekan tombol tambah untuk membuat data.',
                )
              else
                ...items.map((x) {
                  final m = Map<String, dynamic>.from(x as Map);
                  final isActive = m['aktif'] != 0;
                  final accent = isActive ? AppColors.ocean : AppColors.rose;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: accent.withValues(alpha: 0.24),
                          width: 1.1,
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              '#${m['id'] ?? ''}',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          title(m),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? AppColors.emeraldSoft
                                      : AppColors.roseSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  isActive ? 'Aktif' : 'Tidak aktif',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: isActive
                                        ? AppColors.emerald
                                        : AppColors.rose,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        onTap: () => open(m),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'edit') open(m);
                            if (v == 'delete') remove(m);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(value: 'delete', child: Text('Hapus')),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            heroTag: 'add-${widget.config.key}',
            onPressed: loading ? null : () => open(),
            icon: const Icon(Icons.add),
            label: const Text('Tambah'),
          ),
        ),
      ],
    );
  }
}

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  bool loading = true;
  bool printing = false;
  String? error;
  Map<String, dynamic> data = {};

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
      final response = await ApiClient.instance.get('/api/dashboard/summary');
      if (mounted) {
        setState(() => data = Map<String, dynamic>.from(response['data'] as Map));
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  int number(String key) => int.tryParse('${data[key] ?? 0}') ?? 0;
  int get approval => number('total') == 0 ? 0 : ((number('disetujui') / number('total')) * 100).round();

  Future<void> printReport() async {
    setState(() => printing = true);
    try {
      final doc = pw.Document();
      final rows = <List<String>>[
        ['Total Pengajuan', '${number('total')}'],
        ['Menunggu / Dalam Proses', '${number('menunggu')}'],
        ['Disetujui', '${number('disetujui')}'],
        ['Ditolak', '${number('ditolak')}'],
        ['Tingkat Persetujuan', '$approval%'],
        ['Pengajuan Pelaku Ekraf', '${number('ekraf')}'],
        ['Pengajuan SDM Pariwisata', '${number('sdm')}'],
        ['Komunitas / Asosiasi / Lembaga', '${number('komunitas')}'],
        ['Berita', '${number('berita')}'],
        ['Acara', '${number('acara')}'],
      ];
      doc.addPage(
        pw.MultiPage(
          build: (_) => [
            pw.Text('SI PARIK BANGKA', style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.Text('Laporan Ringkas'),
            pw.SizedBox(height: 18),
            pw.Table(
              border: pw.TableBorder.all(),
              children: [
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Indikator', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Jumlah / Nilai', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                  ],
                ),
                ...rows.map(
                  (row) => pw.TableRow(
                    children: row
                        .map((value) => pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text(value)))
                        .toList(),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 18),
            pw.Text('Data dihitung langsung dari database SI PARIK BANGKA pada saat laporan dibuat.'),
          ],
        ),
      );
      await Printing.layoutPdf(onLayout: (_) => doc.save(), name: 'laporan-si-parik-bangka.pdf');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Laporan gagal dicetak: $e')));
      }
    } finally {
      if (mounted) setState(() => printing = false);
    }
  }

  Widget reportCard(
    String label,
    dynamic value,
    String description,
    IconData icon, {
    required Color color,
    required Color softColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, softColor],
        ),
        border: Border.all(color: color.withValues(alpha: 0.28), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(width: 6, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.32),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Icon(icon, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                            Text(
                              '$value',
                              style: const TextStyle(
                                fontSize: 27,
                                fontWeight: FontWeight.w900,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              description,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.inkSoft,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return loadingView();
    if (error != null) return Padding(padding: const EdgeInsets.all(16), child: errorView(error!, retry: load));
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
        children: [
          RoleHeroBanner(
            badge: 'Dashboard / Laporan',
            title: 'Laporan Ringkas',
            subtitle: 'Rekapitulasi data pengajuan, persetujuan, dan konten portal secara real-time.',
            icon: Icons.analytics_outlined,
            gradientColors: const [
              AppColors.portalNavy2,
              AppColors.portalNavy,
              AppColors.tealRich,
            ],
            bottom: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.portalNavy,
                ),
                onPressed: printing ? null : printReport,
                icon: printing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print_outlined),
                label: const Text('Cetak PDF'),
              ),
            ),
          ),
          const SizedBox(height: 16),
          reportCard(
            'Total Pengajuan',
            number('total'),
            '${number('menunggu')} menunggu • ${number('disetujui')} disetujui • ${number('ditolak')} ditolak',
            Icons.inbox_outlined,
            color: AppColors.ocean,
            softColor: AppColors.oceanSoft,
          ),
          reportCard(
            'Tingkat Persetujuan',
            '$approval%',
            'Dari seluruh pengajuan yang telah masuk.',
            Icons.verified_outlined,
            color: AppColors.emerald,
            softColor: AppColors.emeraldSoft,
          ),
          reportCard(
            'Pengajuan Pelaku Ekraf',
            number('ekraf'),
            'Data dari tabel pengajuan_ekraf.',
            Icons.storefront_outlined,
            color: AppColors.tealRich,
            softColor: AppColors.tealRichSoft,
          ),
          reportCard(
            'Pengajuan SDM Pariwisata',
            number('sdm'),
            'Data dari tabel pengajuan_sdm_pariwisata.',
            Icons.badge_outlined,
            color: AppColors.indigo,
            softColor: AppColors.indigoSoft,
          ),
          reportCard(
            'Komunitas / Asosiasi / Lembaga',
            number('komunitas'),
            'Data dari tabel pengajuan_komunitas_asosiasi.',
            Icons.groups_outlined,
            color: AppColors.plum,
            softColor: AppColors.plumSoft,
          ),
          reportCard(
            'Berita',
            number('berita'),
            'Konten berita yang dikelola petugas.',
            Icons.newspaper_outlined,
            color: AppColors.coral,
            softColor: AppColors.coralSoft,
          ),
          reportCard(
            'Acara',
            number('acara'),
            'Agenda dan kegiatan pada tabel acara.',
            Icons.event_outlined,
            color: AppColors.amber,
            softColor: AppColors.amberSoft,
          ),
        ],
      ),
    );
  }
}

class AccountSettingsScreen extends StatefulWidget{final SessionController session;const AccountSettingsScreen({super.key,required this.session});@override State<AccountSettingsScreen>createState()=>_AccountSettingsScreenState();}
class _AccountSettingsScreenState extends State<AccountSettingsScreen>{final name=TextEditingController(),phone=TextEditingController(),current=TextEditingController(),password=TextEditingController();bool loading=true,saving=false;String email='';@override void initState(){super.initState();load();}@override void dispose(){for(final c in[name,phone,current,password])c.dispose();super.dispose();}
 Future<void>load()async{try{final r=await ApiClient.instance.get('/api/account');final d=Map<String,dynamic>.from(r['data']as Map);name.text='${d['name']??''}';phone.text='${d['phone']??''}';email='${d['email']??''}';}finally{if(mounted)setState(()=>loading=false);}}
 Future<void>save()async{setState(()=>saving=true);try{final r=await ApiClient.instance.patch('/api/account',data:{'name':name.text.trim(),'phone':phone.text.trim(),'currentPassword':current.text,'newPassword':password.text});if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('${r['message']}')));current.clear();password.clear();}}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>saving=false);}}
 @override Widget build(BuildContext context)=>loading?loadingView():ListView(padding:const EdgeInsets.all(16),children:[
   RoleHeroBanner(badge:'Pengaturan Akun',title:name.text.isEmpty?'Profil Petugas':name.text,subtitle:email.isEmpty?'Kelola informasi profil dan keamanan akun Anda.':email,icon:Icons.manage_accounts_outlined,gradientColors:const [AppColors.portalNavy2,AppColors.portalNavy,AppColors.ocean]),
   const SizedBox(height:16),
   Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Text('Informasi Profil',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:AppColors.portalNavy)),
     const SizedBox(height:12),
     TextField(controller:name,decoration:const InputDecoration(labelText:'Nama',prefixIcon:Icon(Icons.person_outline))),
     const SizedBox(height:12),
     TextFormField(initialValue:email,enabled:false,decoration:const InputDecoration(labelText:'Email',prefixIcon:Icon(Icons.email_outlined))),
     const SizedBox(height:12),
     TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Nomor telepon',prefixIcon:Icon(Icons.phone_outlined))),
   ]))),
   const SizedBox(height:14),
   Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Text('Keamanan & Kata Sandi',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:AppColors.portalNavy)),
     const SizedBox(height:12),
     TextField(controller:current,obscureText:true,decoration:const InputDecoration(labelText:'Kata sandi saat ini',prefixIcon:Icon(Icons.lock_outline))),
     const SizedBox(height:12),
     TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Kata sandi baru (minimal 8 karakter)',prefixIcon:Icon(Icons.vpn_key_outlined))),
   ]))),
   const SizedBox(height:18),
   ElevatedButton.icon(onPressed:saving?null:save,icon:const Icon(Icons.save_outlined),label:Text(saving?'Menyimpan…':'Simpan Pengaturan')),
   const SizedBox(height:10),
   OutlinedButton.icon(style:OutlinedButton.styleFrom(foregroundColor:AppColors.danger,side:BorderSide(color:AppColors.danger.withValues(alpha:0.4)),minimumSize:const Size(44,48),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),onPressed:()=>widget.session.logout(),icon:const Icon(Icons.logout),label:const Text('Keluar')),
   const SizedBox(height:30),
 ]);}
