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
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Image.asset('assets/images/logo.png', height: 42),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'SI PARIK\nBANGKA',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          height: 1.05,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  itemCount: labels.length,
                  itemBuilder: (_, i) => ListTile(
                    selected: index == i,
                    leading: Icon(_icon(i)),
                    title: Text(labels[i]),
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => index = i);
                    },
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.danger),
                title: const Text('Keluar'),
                onTap: () async {
                  Navigator.pop(context);
                  await widget.session.logout();
                },
              ),
            ],
          ),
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

  Widget stat(String label, dynamic value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.tealDark),
            const Spacer(),
            Text(
              '${value ?? 0}',
              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
          ],
        ),
      ),
    );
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
            const SectionTitle(
              eyebrow: 'RINGKASAN',
              title: 'Aktivitas SI PARIK BANGKA',
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.45,
              children: [
                stat('Total Pengajuan', data['total'], Icons.inbox_outlined),
                stat('Dalam Proses', data['menunggu'], Icons.hourglass_top),
                stat('Disetujui', data['disetujui'], Icons.verified_outlined),
                stat('Ditolak', data['ditolak'], Icons.cancel_outlined),
                stat('Berita', data['berita'], Icons.newspaper),
                stat('Acara', data['acara'], Icons.event),
              ],
            ),
            const SizedBox(height: 24),
            const SectionTitle(eyebrow: 'TERBARU', title: 'Pengajuan terbaru'),
            const SizedBox(height: 10),
            ...(data['recent'] as List? ?? []).map((x) {
              final item = Map<String, dynamic>.from(x as Map);
              return Card(
                child: ListTile(
                  title: Text(
                    '${item['nama'] ?? '-'}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${item['jenis'] ?? ''} • ${item['detail'] ?? ''}\n${item['no_registrasi'] ?? '-'}',
                  ),
                  isThreeLine: true,
                  trailing: StatusPill('${item['status'] ?? 'Menunggu'}'),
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
                  return Card(
                    child: ListTile(
                      title: Text(
                        title(m),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'ID ${m['id']} • ${m['aktif'] == 0 ? 'Tidak aktif' : 'Aktif'}',
                        maxLines: 1,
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

  Widget reportCard(String label, dynamic value, String description, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: AppColors.paperBlue, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: AppColors.tealDark),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 12, color: AppColors.inkSoft)),
                  Text('$value', style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900)),
                  Text(description, style: const TextStyle(fontSize: 12, color: AppColors.inkSoft, height: 1.35)),
                ],
              ),
            ),
          ],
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
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          SectionTitle(
            eyebrow: 'DASHBOARD / LAPORAN',
            title: 'Laporan Ringkas',
            trailing: FilledButton.icon(
              onPressed: printing ? null : printReport,
              icon: printing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.print_outlined),
              label: const Text('Cetak'),
            ),
          ),
          const SizedBox(height: 12),
          reportCard('Total Pengajuan', number('total'), '${number('menunggu')} menunggu • ${number('disetujui')} disetujui • ${number('ditolak')} ditolak', Icons.inbox_outlined),
          reportCard('Tingkat Persetujuan', '$approval%', 'Dari seluruh pengajuan yang telah masuk.', Icons.verified_outlined),
          reportCard('Pengajuan Pelaku Ekraf', number('ekraf'), 'Data dari tabel pengajuan_ekraf.', Icons.storefront_outlined),
          reportCard('Pengajuan SDM Pariwisata', number('sdm'), 'Data dari tabel pengajuan_sdm_pariwisata.', Icons.badge_outlined),
          reportCard('Komunitas / Asosiasi / Lembaga', number('komunitas'), 'Data dari tabel pengajuan_komunitas_asosiasi.', Icons.groups_outlined),
          reportCard('Berita', number('berita'), 'Konten berita yang dikelola petugas.', Icons.newspaper_outlined),
          reportCard('Acara', number('acara'), 'Agenda dan kegiatan pada tabel acara.', Icons.event_outlined),
        ],
      ),
    );
  }
}

class AccountSettingsScreen extends StatefulWidget{final SessionController session;const AccountSettingsScreen({super.key,required this.session});@override State<AccountSettingsScreen>createState()=>_AccountSettingsScreenState();}
class _AccountSettingsScreenState extends State<AccountSettingsScreen>{final name=TextEditingController(),phone=TextEditingController(),current=TextEditingController(),password=TextEditingController();bool loading=true,saving=false;String email='';@override void initState(){super.initState();load();}@override void dispose(){for(final c in[name,phone,current,password])c.dispose();super.dispose();}
 Future<void>load()async{try{final r=await ApiClient.instance.get('/api/account');final d=Map<String,dynamic>.from(r['data']as Map);name.text='${d['name']??''}';phone.text='${d['phone']??''}';email='${d['email']??''}';}finally{if(mounted)setState(()=>loading=false);}}
 Future<void>save()async{setState(()=>saving=true);try{final r=await ApiClient.instance.patch('/api/account',data:{'name':name.text.trim(),'phone':phone.text.trim(),'currentPassword':current.text,'newPassword':password.text});if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('${r['message']}')));current.clear();password.clear();}}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>saving=false);}}
 @override Widget build(BuildContext context)=>loading?loadingView():ListView(padding:const EdgeInsets.all(16),children:[TextField(controller:name,decoration:const InputDecoration(labelText:'Nama')),const SizedBox(height:12),TextFormField(initialValue:email,enabled:false,decoration:const InputDecoration(labelText:'Email')),const SizedBox(height:12),TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Nomor telepon')),const SizedBox(height:20),const Text('Ganti kata sandi',style:TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:8),TextField(controller:current,obscureText:true,decoration:const InputDecoration(labelText:'Kata sandi saat ini')),const SizedBox(height:12),TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Kata sandi baru (minimal 8 karakter)')),const SizedBox(height:16),ElevatedButton.icon(onPressed:saving?null:save,icon:const Icon(Icons.save_outlined),label:Text(saving?'Menyimpan…':'Simpan Pengaturan')),const SizedBox(height:10),OutlinedButton.icon(onPressed:()=>widget.session.logout(),icon:const Icon(Icons.logout),label:const Text('Keluar'))]);}
