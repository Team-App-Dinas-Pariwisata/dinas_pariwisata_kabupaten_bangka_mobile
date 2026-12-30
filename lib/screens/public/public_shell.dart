import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/resilient_network_image.dart';
import '../../core/api_client.dart';
import '../../core/app_config.dart';
import '../../core/app_theme.dart';
import '../../core/session_controller.dart';
import '../auth/login_screens.dart';
import '../common/ui_helpers.dart';
import 'tourism_screen.dart';
import 'directory_screen.dart';
import 'content_screen.dart';
import 'support_screen.dart';

class PublicShell extends StatefulWidget {
  final SessionController session;
  const PublicShell({super.key, required this.session});
  @override
  State<PublicShell> createState() => _PublicShellState();
}

class _PublicShellState extends State<PublicShell> {
  int index = 0;
  int unreadChatCount = 0;
  bool _chatPollInFlight = false;
  Timer? _chatPollTimer;
  final _chatStorage = const FlutterSecureStorage();

  @override
  void initState() {
    super.initState();
    _refreshUnreadChat();
    _chatPollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _refreshUnreadChat(),
    );
  }

  @override
  void dispose() {
    _chatPollTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshUnreadChat() async {
    if (_chatPollInFlight) return;
    _chatPollInFlight = true;
    try {
      final guestId = await _chatStorage.read(key: 'guest_chat_id');
      if (guestId == null ||
          !RegExp(r'^[a-zA-Z0-9_-]{20,80}$').hasMatch(guestId)) {
        if (mounted && unreadChatCount != 0) {
          setState(() => unreadChatCount = 0);
        }
        return;
      }

      final response = await ApiClient.instance.get(
        '/api/chat/guest',
        query: {'guest_id': guestId},
      );
      final messages = (response['data'] as Map?)?['messages'] as List? ?? [];
      final seenText = await _chatStorage.read(key: 'guest_chat_last_seen_id');
      final lastSeenId = int.tryParse(seenText ?? '') ?? 0;

      final unread = messages.where((raw) {
        final message = Map<String, dynamic>.from(raw as Map);
        final id = int.tryParse('${message['id'] ?? 0}') ?? 0;
        return '${message['sender_type']}' == 'staff' && id > lastSeenId;
      }).length;

      if (mounted && unread != unreadChatCount) {
        setState(() => unreadChatCount = unread);
      }
    } catch (_) {
      // Counter tidak boleh mengganggu halaman utama jika jaringan sedang bermasalah.
    } finally {
      _chatPollInFlight = false;
    }
  }

  Future<void> _openSupport() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SupportScreen()),
    );
    await _refreshUnreadChat();
  }

  Widget _chatIconWithBadge() {
    final icon = const Icon(Icons.chat_bubble_outline);
    if (unreadChatCount <= 0) return icon;
    return Badge(
      label: Text(unreadChatCount > 99 ? '99+' : '$unreadChatCount'),
      child: icon,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePublicScreen(session: widget.session, onExplore: () => setState(() => index = 1)),
      const TourismHubScreen(),
      const DirectoryScreen(),
      const PublicInfoHubScreen(),
      PublicAccountScreen(session: widget.session, unreadChatCount: unreadChatCount, onOpenSupport: _openSupport),
    ];
    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (v) => setState(() => index = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.travel_explore_outlined), selectedIcon: Icon(Icons.travel_explore), label: 'Jelajah'),
          NavigationDestination(icon: Icon(Icons.verified_outlined), selectedIcon: Icon(Icons.verified), label: 'Direktori'),
          NavigationDestination(icon: Icon(Icons.newspaper_outlined), selectedIcon: Icon(Icons.newspaper), label: 'Informasi'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Akun'),
        ],
      ),
      floatingActionButton: index == 4 ? null : FloatingActionButton.small(
        heroTag: 'support-public',
        onPressed: _openSupport,
        child: _chatIconWithBadge(),
      ),
    );
  }
}

class HomePublicScreen extends StatefulWidget {
  final SessionController session;
  final VoidCallback onExplore;
  const HomePublicScreen({super.key, required this.session, required this.onExplore});
  @override
  State<HomePublicScreen> createState() => _HomePublicScreenState();
}

class _HomePublicScreenState extends State<HomePublicScreen> {
  bool loading = true;
  String? error;
  List<dynamic> news = [];
  List<dynamic> events = [];
  List<dynamic> approved = [];

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final results = await Future.wait([
        ApiClient.instance.get('/api/public/berita'),
        ApiClient.instance.get('/api/public/acara'),
        ApiClient.instance.get('/api/public/direktori', query: {'limit':'2000'}),
      ]);
      if (!mounted) return;
      setState(() {
        news = (results[0]['data'] as List? ?? []);
        events = (results[1]['data'] as List? ?? []);
        approved = (results[2]['data'] as List? ?? []);
      });
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [Image.asset('assets/images/logo.png', height: 34, fit: BoxFit.contain), const SizedBox(width: 10), const Expanded(child: Text('SI PARIK BANGKA', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)))]),
        actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
      ),
      body: RefreshIndicator(onRefresh: load, child: loading ? loadingView() : ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          _Hero(onExplore: widget.onExplore),
          if (error != null) ...[const SizedBox(height: 12), errorView(error!, retry: load)],
          const SizedBox(height: 22),
          const SectionTitle(eyebrow: 'LAYANAN PUBLIK', title: 'Jelajahi Bangka dari satu aplikasi.'),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.5,
            children: [
              _Quick(icon: Icons.beach_access_outlined, label: 'Tempat Wisata', color: AppColors.ocean, softColor: AppColors.oceanSoft, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TourismListScreen(kind:'tempat-wisata', title:'Tempat Wisata')))),
              _Quick(icon: Icons.restaurant_outlined, label: 'Kuliner', color: AppColors.coral, softColor: AppColors.coralSoft, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TourismListScreen(kind:'kuliner', title:'Kuliner')))),
              _Quick(icon: Icons.hotel_outlined, label: 'Hotel', color: AppColors.indigo, softColor: AppColors.indigoSoft, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TourismListScreen(kind:'hotel', title:'Hotel')))),
              _Quick(icon: Icons.pets_outlined, label: 'Satwa Endemik', color: AppColors.emerald, softColor: AppColors.emeraldSoft, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TourismListScreen(kind:'satwa-endemik', title:'Satwa Endemik')))),
            ],
          ),
          const SizedBox(height: 24),
          SectionTitle(eyebrow: 'PENGAJU DISETUJUI', title: 'Direktori terverifikasi', trailing: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DirectoryScreen(standalone:true))), child: const Text('Buka direktori'))),
          const SizedBox(height: 10),
          if (approved.isEmpty) const EmptyState(icon: Icons.verified_outlined, title:'Belum ada pengajuan disetujui', message:'Pelaku Ekraf, SDM Pariwisata, dan Komunitas akan tampil setelah disetujui petugas dan memenuhi syarat publikasi.')
          else SizedBox(height: 188, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: approved.length, separatorBuilder: (_,__) => const SizedBox(width:10), itemBuilder: (_,i) => _FeatureCard(item: Map<String,dynamic>.from(approved[i] as Map)))),
          const SizedBox(height: 24),
          SectionTitle(eyebrow:'BERITA TERBARU', title:'Informasi dari Kabupaten Bangka', trailing: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContentListScreen(type:'news'))), child: const Text('Lihat semua'))),
          const SizedBox(height: 10),
          ...news.take(3).map((x) => _NewsRow(item: Map<String,dynamic>.from(x as Map))),
          const SizedBox(height: 24),
          SectionTitle(eyebrow:'AGENDA', title:'Acara yang dapat Anda ikuti', trailing: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContentListScreen(type:'event'))), child: const Text('Lihat semua'))),
          const SizedBox(height: 10),
          ...events.take(3).map((x) => _EventRow(item: Map<String,dynamic>.from(x as Map))),
        ],
      )),
    );
  }
}

class _Hero extends StatelessWidget {
  final VoidCallback onExplore;
  const _Hero({required this.onExplore});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10293C).withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/hero.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: [
                      Color(0xF00E2638),
                      Color(0xC017344A),
                      Color(0x5517344A),
                    ],
                    stops: [0.0, 0.6, 1.0],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.tealDark.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.aqua.withValues(alpha: 0.45)),
                    ),
                    child: const Text(
                      'KABUPATEN BANGKA',
                      style: TextStyle(
                        color: AppColors.aqua,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Pariwisata dan ekonomi kreatif dalam satu genggaman.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Temukan destinasi, kuliner, hotel, agenda, pelaku ekraf, dan layanan pengajuan.',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onExplore,
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    label: const Text('Mulai Jelajah'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.teal,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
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

class _Quick extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color softColor;
  final VoidCallback onTap;
  const _Quick({
    required this.icon,
    required this.label,
    required this.color,
    required this.softColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, softColor],
          ),
          border: Border.all(color: color.withValues(alpha: 0.28), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.14),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(icon, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _FeatureCard extends StatelessWidget {
  final Map<String, dynamic> item;
  const _FeatureCard({required this.item});

  Color _typeColor(String type) {
    if (type == 'sdm') return AppColors.ocean;
    if (type == 'komunitas') return AppColors.plum;
    return AppColors.tealRich;
  }

  @override
  Widget build(BuildContext context) {
    final image = absoluteUrl('${item['image'] ?? ''}');
    final type = '${item['type'] ?? ''}';
    final accent = _typeColor(type);
    return SizedBox(
      width: 224,
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: accent.withValues(alpha: 0.25), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 94,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  image.isEmpty
                      ? Container(
                          color: accent.withValues(alpha: 0.12),
                          child: Icon(Icons.storefront, size: 36, color: accent),
                        )
                      : ResilientNetworkImage(
                          image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: accent.withValues(alpha: 0.12),
                            child: Icon(Icons.storefront, color: accent),
                          ),
                        ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        type == 'sdm'
                            ? 'SDM'
                            : type == 'komunitas'
                                ? 'Komunitas'
                                : 'Ekraf',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item['title'] ?? '-'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _directoryTypeLabel('${item['type'] ?? ''}', '${item['category'] ?? item['subtitle'] ?? ''}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item['location'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.inkSoft),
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

String _directoryTypeLabel(String type, String detail) {
  final label = type == 'sdm'
      ? 'SDM Pariwisata'
      : type == 'komunitas'
          ? 'Komunitas / Asosiasi'
          : 'Pelaku Ekraf';
  final d = detail.trim();
  return d.isEmpty ? label : '$label • $d';
}

class _NewsRow extends StatelessWidget {
  final Map<String, dynamic> item;
  const _NewsRow({required this.item});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AppColors.ocean.withValues(alpha: 0.22)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            leading: _Thumb(url: '${item['foto_utama'] ?? ''}', icon: Icons.newspaper, accent: AppColors.ocean),
            title: Text(
              '${item['judul'] ?? '-'}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${item['nama_kategori'] ?? 'Berita'} • ${displayDate(item['tanggal_publikasi'])}',
                maxLines: 1,
                style: const TextStyle(color: AppColors.ocean, fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContentDetailScreen(type: 'news', slug: '${item['slug'] ?? ''}'))),
          ),
        ),
      );
}

class _EventRow extends StatelessWidget {
  final Map<String, dynamic> item;
  const _EventRow({required this.item});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AppColors.amber.withValues(alpha: 0.28)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            leading: _Thumb(url: '${item['foto_utama'] ?? ''}', icon: Icons.event, accent: AppColors.amber),
            title: Text(
              '${item['nama_acara'] ?? '-'}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${displayDate(item['tanggal_mulai'])} • ${item['nama_lokasi'] ?? item['jenis_pelaksanaan'] ?? ''}',
                maxLines: 1,
                style: const TextStyle(color: AppColors.amber, fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContentDetailScreen(type: 'event', slug: '${item['slug'] ?? ''}'))),
          ),
        ),
      );
}

class _Thumb extends StatelessWidget {
  final String url;
  final IconData icon;
  final Color accent;
  const _Thumb({required this.url, required this.icon, this.accent = AppColors.tealDark});
  @override
  Widget build(BuildContext context) {
    final u = absoluteUrl(url);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 62,
        height: 62,
        child: u.isEmpty
            ? Container(color: accent.withValues(alpha: 0.14), child: Icon(icon, color: accent))
            : ResilientNetworkImage(
                u,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(color: accent.withValues(alpha: 0.14), child: Icon(icon, color: accent)),
              ),
      ),
    );
  }
}

class PublicAccountScreen extends StatelessWidget {
  final SessionController session;
  final int unreadChatCount;
  final Future<void> Function() onOpenSupport;
  const PublicAccountScreen({
    super.key,
    required this.session,
    required this.unreadChatCount,
    required this.onOpenSupport,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Akun')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            RoleHeroBanner(
              badge: 'AKSES PORTAL',
              title: 'Masuk ke SI PARIK BANGKA',
              subtitle: 'Petugas mengelola data dan verifikasi. Masyarakat memakai akun Google untuk membuat serta memantau pengajuan.',
              icon: Icons.account_circle_outlined,
              gradientColors: const [AppColors.portalNavy2, AppColors.portalNavy, AppColors.ocean],
              bottom: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StaffLoginScreen(session: session))),
                      icon: const Icon(Icons.badge_outlined),
                      label: const Text('Masuk Petugas / Admin'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.portalNavy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ApplicantLoginScreen(session: session))),
                      icon: const Icon(Icons.login, color: Colors.white),
                      label: const Text('Masuk sebagai Pengaju', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.55)),
                        minimumSize: const Size(44, 48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            AccentActionCard(
              title: 'Pojok Bincang',
              subtitle: 'Chat dengan petugas atau asisten AI',
              icon: Icons.support_agent,
              color: AppColors.tealRich,
              softColor: AppColors.tealRichSoft,
              trailing: unreadChatCount > 0
                  ? Badge(
                      label: Text(unreadChatCount > 99 ? '99+' : '$unreadChatCount'),
                      child: const Icon(Icons.chevron_right, color: AppColors.tealRich),
                    )
                  : null,
              onTap: onOpenSupport,
            ),
            AccentActionCard(
              title: 'Tentang aplikasi',
              subtitle: '${AppConfig.appName} • ${AppConfig.regionName}',
              icon: Icons.info_outline,
              color: AppColors.indigo,
              softColor: AppColors.indigoSoft,
              trailing: const SizedBox.shrink(),
            ),
          ],
        ),
      );
}

String absoluteUrl(String value) {
  if (value.isEmpty) return '';
  if (value.startsWith('http://') || value.startsWith('https://')) return value;
  final base = AppConfig.apiBaseUrl.endsWith('/') ? AppConfig.apiBaseUrl.substring(0,AppConfig.apiBaseUrl.length-1) : AppConfig.apiBaseUrl;
  return value.startsWith('/') ? '$base$value' : '$base/$value';
}
