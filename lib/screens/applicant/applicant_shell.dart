import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../core/session_controller.dart';
import '../../data/submission_configs.dart';
import '../../models/form_models.dart';
import '../common/ui_helpers.dart';
import '../public/trash_detection_screen.dart';

import 'dart:async';
import '../common/notifications_sheet.dart';

class ApplicantShell extends StatefulWidget {
  final SessionController session;

  const ApplicantShell({super.key, required this.session});

  @override
  State<ApplicantShell> createState() => _ApplicantShellState();
}

class _ApplicantShellState extends State<ApplicantShell> {
  int index = 0;
  int unreadNotifs = 0;
  Timer? _notifTimer;

  static const _titles = ['Dashboard Pengaju', 'Deteksi Sampah', 'Akun Saya'];

  @override
  void initState() {
    super.initState();
    _refreshUnreadNotifs();
    _notifTimer = Timer.periodic(const Duration(seconds: 15), (_) => _refreshUnreadNotifs());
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
      onOpenSubmission: (type, id) async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ApplicantSubmissionForm(
              type: type,
              submissionId: id,
              accountEmail: widget.session.user?.email ?? '',
            ),
          ),
        );
        _refreshUnreadNotifs();
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.portalNavy,
          foregroundColor: Colors.white,
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
          title: Text(_titles[index]),
          actions: [
            IconButton(
              tooltip: 'Notifikasi',
              icon: unreadNotifs > 0
                  ? Badge(
                      label: Text(unreadNotifs > 99 ? '99+' : '$unreadNotifs'),
                      child: const Icon(Icons.notifications_outlined),
                    )
                  : const Icon(Icons.notifications_outlined),
              onPressed: _openNotifications,
            ),
          ],
        ),
        body: IndexedStack(
          index: index,
          children: [
            ApplicantDashboardScreen(session: widget.session),
            TrashDetectionScreen(session: widget.session),
            ApplicantProfileScreen(session: widget.session),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (v) => setState(() => index = v),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.center_focus_strong_outlined),
              selectedIcon: Icon(Icons.center_focus_strong),
              label: 'Deteksi',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Akun',
            ),
          ],
        ),
      );
}

class ApplicantDashboardScreen extends StatefulWidget {
  final SessionController session;

  const ApplicantDashboardScreen({super.key, required this.session});

  @override
  State<ApplicantDashboardScreen> createState() =>
      _ApplicantDashboardScreenState();
}

class _ApplicantDashboardScreenState extends State<ApplicantDashboardScreen> {
  bool loading = true;
  String? error;
  Map<String, dynamic> data = {};

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final r = await ApiClient.instance.get('/api/mobile/applicant/summary');
      if (mounted) {
        setState(() => data = Map<String, dynamic>.from(r['data'] as Map));
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String get _accountEmail => widget.session.user?.email.trim() ?? '';

  Future<void> newSubmission(String type) async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ApplicantSubmissionForm(
          type: type,
          accountEmail: _accountEmail,
        ),
      ),
    );
    if (done == true) await load();
  }

  Future<void> edit(Map<String, dynamic> m) async {
    final id = int.tryParse('${m['id']}');
    if (id == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ID pengajuan tidak valid.')),
        );
      }
      return;
    }

    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ApplicantSubmissionForm(
          type: '${m['type']}',
          submissionId: id,
          accountEmail: _accountEmail,
        ),
      ),
    );
    if (done == true) await load();
  }

  Color _statusAccent(String status) {
    final s = status.toLowerCase();
    if (s.contains('disetujui')) return AppColors.emerald;
    if (s.contains('ditolak')) return AppColors.rose;
    if (s.contains('perbaikan')) return AppColors.amber;
    return AppColors.ocean;
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: load,
        child: loading
            ? loadingView()
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                children: [
                  if (error != null)
                    errorView(error!, retry: load)
                  else ...[
                    RoleHeroBanner(
                      badge: 'Portal Pengaju',
                      title:
                          'Halo, ${widget.session.user?.name.split(' ').first ?? 'Pengaju'}!',
                      subtitle:
                          'Kelola pengajuan dan pantau proses verifikasi dari satu akun.',
                      icon: Icons.verified_user_outlined,
                      gradientColors: const [
                        AppColors.portalNavy2,
                        AppColors.portalNavy,
                        AppColors.tealRich,
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _stat(
                            'Total',
                            data['total'],
                            Icons.folder_copy_outlined,
                            AppColors.ocean,
                            AppColors.oceanSoft,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _stat(
                            'Diproses',
                            data['pending'],
                            Icons.hourglass_top_rounded,
                            AppColors.amber,
                            AppColors.amberSoft,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _stat(
                            'Disetujui',
                            data['approved'],
                            Icons.verified_outlined,
                            AppColors.emerald,
                            AppColors.emeraldSoft,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const SectionTitle(
                      eyebrow: 'PENGAJUAN BARU',
                      title: 'Pilih kategori data',
                    ),
                    const SizedBox(height: 8),
                    AccentActionCard(
                      title: 'Pelaku Ekraf',
                      subtitle: 'Profil usaha, subsektor, aktivitas, dan dokumen.',
                      icon: Icons.storefront_outlined,
                      color: AppColors.tealRich,
                      softColor: AppColors.tealRichSoft,
                      onTap: () => newSubmission('ekraf'),
                    ),
                    AccentActionCard(
                      title: 'SDM Pariwisata',
                      subtitle: 'Identitas, pekerjaan, tempat bertugas, dan sertifikat.',
                      icon: Icons.badge_outlined,
                      color: AppColors.indigo,
                      softColor: AppColors.indigoSoft,
                      onTap: () => newSubmission('sdm'),
                    ),
                    AccentActionCard(
                      title: 'Komunitas / Asosiasi / Lembaga',
                      subtitle: 'Profil organisasi, kepengurusan, lokasi, dan legalitas.',
                      icon: Icons.groups_outlined,
                      color: AppColors.plum,
                      softColor: AppColors.plumSoft,
                      onTap: () => newSubmission('komunitas'),
                    ),
                    const SizedBox(height: 20),
                    const SectionTitle(
                      eyebrow: 'RIWAYAT',
                      title: 'Pengajuan saya',
                    ),
                    const SizedBox(height: 8),
                    if ((data['items'] as List? ?? []).isEmpty)
                      const EmptyState(
                        icon: Icons.inbox_outlined,
                        title: 'Belum ada pengajuan',
                        message:
                            'Pilih salah satu kategori di atas untuk memulai.',
                      )
                    else
                      ...(data['items'] as List).map((x) {
                        final m = Map<String, dynamic>.from(x as Map);
                        final status = '${m['status'] ?? 'Menunggu'}';
                        final accent = _statusAccent(status);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 11),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.28),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.10),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(18),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => edit(m),
                              child: IntrinsicHeight(
                                child: Row(
                                  children: [
                                    Container(width: 5, color: accent),
                                    Expanded(
                                      child: ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        title: Text(
                                          '${m['title'] ?? '-'}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                        subtitle: Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Text(
                                            '${m['typeLabel'] ?? ''}\n${m['noRegistrasi'] ?? '-'} • ${displayDate(m['createdAt'])}',
                                            style: const TextStyle(
                                              color: AppColors.inkSoft,
                                              height: 1.35,
                                            ),
                                          ),
                                        ),
                                        isThreeLine: true,
                                        trailing: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            StatusPill(status),
                                            if (m['canEdit'] == true) ...[
                                              const SizedBox(height: 5),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.oceanSoft,
                                                  borderRadius:
                                                      BorderRadius.circular(999),
                                                ),
                                                child: const Text(
                                                  'Bisa diedit',
                                                  style: TextStyle(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppColors.ocean,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                ],
              ),
      );

  Widget _stat(
    String label,
    dynamic value,
    IconData icon,
    Color color,
    Color softColor,
  ) =>
      Container(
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
              color: color.withValues(alpha: 0.13),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            const SizedBox(height: 8),
            Text(
              '${value ?? 0}',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.inkSoft,
              ),
            ),
          ],
        ),
      );
}

class ApplicantProfileScreen extends StatelessWidget {
  final SessionController session;

  const ApplicantProfileScreen({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final u = session.user;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.portalNavy2,
                AppColors.portalNavy,
                AppColors.tealRich,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.portalNavy.withValues(alpha: 0.30),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.65),
                    width: 2.5,
                  ),
                ),
                child: CircleAvatar(
                  radius: 42,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  backgroundImage:
                      u?.avatarUrl != null && u!.avatarUrl!.isNotEmpty
                          ? NetworkImage(u.avatarUrl!)
                          : null,
                  child: u?.avatarUrl == null
                      ? const Icon(Icons.person, size: 42, color: Colors.white)
                      : null,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                u?.name ?? '-',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                u?.email ?? '-',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.28)),
                ),
                child: const Text(
                  'AKUN PENGAJU TERVERIFIKASI',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const AccentActionCard(
          title: 'Akun Pengaju Google',
          subtitle: 'Pengajuan Anda terhubung aman ke akun Google ini.',
          icon: Icons.verified_user_outlined,
          color: AppColors.emerald,
          softColor: AppColors.emeraldSoft,
          trailing: SizedBox.shrink(),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            side: BorderSide(color: AppColors.danger.withValues(alpha: 0.4)),
            minimumSize: const Size(44, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: () => session.logout(),
          icon: const Icon(Icons.logout),
          label: const Text(
            'Keluar dari Akun',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class ApplicantSubmissionForm extends StatefulWidget {
  final String type;
  final int? submissionId;
  final String accountEmail;

  const ApplicantSubmissionForm({
    super.key,
    required this.type,
    required this.accountEmail,
    this.submissionId,
  });

  @override
  State<ApplicantSubmissionForm> createState() =>
      _ApplicantSubmissionFormState();
}

class _ApplicantSubmissionFormState extends State<ApplicantSubmissionForm> {
  late final SubmissionConfig config;

  final formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> text = {};
  final Map<String, String?> selects = {};
  final Map<String, bool> checks = {};
  final Map<String, PlatformFile?> files = {};
  final Map<String, String> existingFiles = {};

  Map<String, List<FieldOption>> lookups = {};
  int step = 0;
  bool loading = true;
  bool saving = false;
  String? error;
  bool canEdit = true;

  String get accountEmail => widget.accountEmail.trim().toLowerCase();

  @override
  void initState() {
    super.initState();
    config = submissionConfigs[widget.type]!;
    init();
  }

  @override
  void dispose() {
    for (final c in text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> init() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      if (accountEmail.isEmpty) {
        throw ApiException(
          'Email akun Google tidak ditemukan. Silakan keluar lalu masuk kembali menggunakan Google.',
        );
      }

      final lr = await ApiClient.instance.get('/api/public/lookups');
      final raw = Map<String, dynamic>.from(lr['data'] as Map);
      lookups = raw.map(
        (k, v) => MapEntry(
          k,
          (v as List? ?? []).map((x) {
            final m = Map<String, dynamic>.from(x as Map);
            return FieldOption(
              '${m['label'] ?? ''}',
              m['value'],
              parentValue: m['parentValue'] ?? m['kecamatan_id'],
            );
          }).toList(),
        ),
      );

      Map<String, dynamic>? initial;
      if (widget.submissionId != null) {
        final r = await ApiClient.instance.get(
          '/api/akun/submissions',
          query: {'type': widget.type, 'id': widget.submissionId},
        );
        initial = Map<String, dynamic>.from(r['data'] as Map);
        canEdit = initial['can_edit'] == true;
      }

      for (final s in config.steps) {
        for (final f in s.fields) {
          final rawVal = initial?[f.key];

          if (f.type == 'checkbox') {
            checks[f.key] = rawVal == true || rawVal == 1 || rawVal == '1';
          } else if (f.type == 'select') {
            selects[f.key] =
                rawVal == null || '$rawVal'.isEmpty ? null : '$rawVal';
          } else if (f.type == 'file') {
            if (rawVal != null && '$rawVal'.isNotEmpty) {
              existingFiles[f.key] = '$rawVal';
            }
          } else {
            final value = f.key == 'email'
                ? accountEmail
                : (rawVal == null ? '' : '$rawVal');
            text[f.key] = TextEditingController(text: value);
          }
        }
      }
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  List<FieldOption> options(FormFieldConfig f) {
    final source = f.options.isNotEmpty
        ? f.options
        : (lookups[f.lookup] ?? const <FieldOption>[]);
    if (f.dependsOn != null) {
      final parent = selects[f.dependsOn!];
      return source
          .where((o) => '${o.parentValue ?? ''}' == '${parent ?? ''}')
          .toList();
    }
    return source;
  }

  Widget requiredLabel(FormFieldConfig f, {TextStyle? style}) {
    if (!f.required) return Text(f.label, style: style);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: f.label, style: style),
          TextSpan(
            text: ' *',
            style: (style ?? const TextStyle()).copyWith(
              color: Colors.red.shade700,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> pick(FormFieldConfig f) async {
  final chosen = await FilePicker.pickFiles(
    type: f.fileKind == 'image' ? FileType.image : FileType.custom,
    allowedExtensions:
        f.fileKind == 'image' ? null : ['pdf', 'jpg', 'jpeg', 'png'],
    allowMultiple: false,
  );

  if (chosen.isEmpty) return;

  final file = chosen.first;

  final path = file.path;
  if (path != null) {
    final size = File(path).lengthSync();

    if (size > 5 * 1024 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ukuran file maksimal 5 MB.'),
          ),
        );
      }
      return;
    }
  }

  if (mounted) {
    setState(() => files[f.key] = file);
  }
}

  String? validationMessage(FormFieldConfig f) {
    if (f.required) {
      if (f.type == 'checkbox' && checks[f.key] != true) {
        return '${f.label} wajib disetujui.';
      }
      if (f.type == 'file' &&
          files[f.key] == null &&
          !existingFiles.containsKey(f.key)) {
        return '${f.label} wajib diunggah.';
      }
      if (f.type == 'select' &&
          (selects[f.key] == null || selects[f.key]!.trim().isEmpty)) {
        return '${f.label} wajib diisi.';
      }
      if (!['checkbox', 'file', 'select'].contains(f.type) &&
          (text[f.key]?.text.trim().isEmpty ?? true)) {
        return '${f.label} wajib diisi.';
      }
    }

    if (f.key == 'email') {
      if (accountEmail.isEmpty) {
        return 'Email akun Google tidak ditemukan.';
      }
      final value = text[f.key]?.text.trim().toLowerCase() ?? '';
      if (value != accountEmail) {
        return 'Email pengajuan harus sama dengan email akun Google yang sedang login.';
      }
    }

    if (f.type == 'email') {
      final value = text[f.key]?.text.trim() ?? '';
      if (value.isNotEmpty &&
          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
        return 'Format ${f.label.toLowerCase()} tidak valid.';
      }
    }

    if (f.key == 'nik' && widget.type != 'komunitas') {
      final nik = text[f.key]?.text.replaceAll(RegExp(r'\D'), '') ?? '';
      if (nik.isNotEmpty && nik.length != 16) {
        return 'NIK wajib terdiri dari 16 digit.';
      }
    }

    return null;
  }

  bool validateStep(int stepIndex, {bool showMessage = true}) {
    final fields = config.steps[stepIndex].fields;
    for (final f in fields) {
      final message = validationMessage(f);
      if (message != null) {
        if (showMessage) _snack(message);
        return false;
      }
    }
    return true;
  }

  bool validateCurrent() => validateStep(step);

  bool validateAll() {
    for (var i = 0; i < config.steps.length; i++) {
      final fields = config.steps[i].fields;
      for (final f in fields) {
        final message = validationMessage(f);
        if (message != null) {
          if (mounted) setState(() => step = i);
          _snack(message);
          return false;
        }
      }
    }
    return true;
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<FormData> buildForm() async {
    final map = <String, dynamic>{'type': widget.type};
    if (widget.submissionId != null) map['id'] = '${widget.submissionId}';

    for (final s in config.steps) {
      for (final f in s.fields) {
        if (f.type == 'checkbox') {
          map[f.key] = (checks[f.key] ?? false) ? '1' : '0';
        } else if (f.type == 'select') {
          map[f.key] = selects[f.key] ?? '';
        } else if (f.type == 'file') {
          final pf = files[f.key];
          if (pf != null) {
            final path = pf.path;
            if (path != null && File(path).existsSync()) {
              map[f.key] = await MultipartFile.fromFile(
                path,
                filename: pf.name,
              );
            }
          }
        } else if (f.key == 'email') {
          // Email selalu berasal dari sesi Google OAuth, bukan input manual.
          map[f.key] = accountEmail;
        } else {
          map[f.key] = text[f.key]?.text.trim() ?? '';
        }
      }
    }
    return FormData.fromMap(map);
  }

  Future<void> submit() async {
    if (!canEdit || saving) return;
    if (!validateAll()) return;

    if (widget.type != 'komunitas') {
      final nik = text['nik']?.text.replaceAll(RegExp(r'\D'), '') ?? '';
      if (nik.length != 16) {
        if (mounted) setState(() => step = 0);
        _snack('NIK wajib terdiri dari 16 digit.');
        return;
      }
    }

    if (mounted) setState(() => saving = true);
    try {
      final fd = await buildForm();
      final r = await ApiClient.instance.multipart(
        '/api/akun/submissions',
        fd,
        patchMethod: widget.submissionId != null,
      );
      if (!mounted) return;
      _snack('${r['message']}');
      Navigator.pop(context, true);
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget field(FormFieldConfig f) {
    if (f.type == 'checkbox') {
      return FormField<bool>(
        initialValue: checks[f.key] ?? false,
        validator: (_) => validationMessage(f),
        builder: (state) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: checks[f.key] ?? false,
              onChanged: canEdit && !saving
                  ? (v) {
                      setState(() => checks[f.key] = v ?? false);
                      state.didChange(v ?? false);
                    }
                  : null,
              title: requiredLabel(
                f,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            if (state.hasError)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 2),
                child: Text(
                  state.errorText!,
                  style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                ),
              ),
          ],
        ),
      );
    }

    if (f.type == 'select') {
      final opts = options(f);
      final val = selects[f.key];
      final valid = opts.any((o) => '${o.value}' == val) ? val : null;
      return DropdownButtonFormField<String>(
        initialValue: valid,
        isExpanded: true,
        decoration: InputDecoration(label: requiredLabel(f)),
        items: opts
            .map(
              (o) => DropdownMenuItem(
                value: '${o.value}',
                child: Text(o.label, overflow: TextOverflow.ellipsis),
              ),
            )
            .toList(),
        onChanged: canEdit && !saving
            ? (v) => setState(() {
                  selects[f.key] = v;
                  for (final s in config.steps) {
                    for (final child
                        in s.fields.where((x) => x.dependsOn == f.key)) {
                      selects[child.key] = null;
                    }
                  }
                })
            : null,
        validator: (_) => validationMessage(f),
      );
    }

    if (f.type == 'file') {
      final current = files[f.key];
      final hasOld = existingFiles.containsKey(f.key);
      return FormField<PlatformFile>(
        validator: (_) => validationMessage(f),
        builder: (state) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: canEdit && !saving
                  ? () async {
                      await pick(f);
                      state.didChange(files[f.key]);
                    }
                  : null,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.paperBlue,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: state.hasError
                        ? Colors.red.shade400
                        : AppColors.portalBorder,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      f.fileKind == 'image'
                          ? Icons.image_outlined
                          : Icons.attach_file,
                      color: AppColors.tealDark,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          requiredLabel(
                            f,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            current?.name ??
                                (hasOld
                                    ? 'File saat ini tersedia. Ketuk untuk mengganti.'
                                    : 'Ketuk untuk memilih file maksimal 5 MB.'),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.inkSoft,
                            ),
                          ),
                          if (f.help != null)
                            Text(
                              f.help!,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.inkSoft,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (state.hasError)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 6),
                child: Text(
                  state.errorText!,
                  style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                ),
              ),
          ],
        ),
      );
    }

    final c = text.putIfAbsent(f.key, () => TextEditingController());
    final isDate = f.type == 'date';
    final isAccountEmail = f.key == 'email';

    if (isAccountEmail && c.text.trim().toLowerCase() != accountEmail) {
      c.text = accountEmail;
    }

    return TextFormField(
      controller: c,
      enabled: canEdit && !saving,
      minLines: f.type == 'textarea' ? 4 : 1,
      maxLines: f.type == 'textarea' ? 7 : 1,
      keyboardType: ['number', 'year'].contains(f.type)
          ? TextInputType.number
          : f.type == 'email'
              ? TextInputType.emailAddress
              : f.type == 'tel'
                  ? TextInputType.phone
                  : TextInputType.text,
      readOnly: isDate || isAccountEmail,
      onTap: isDate && canEdit && !saving
          ? () async {
              final d = await showDatePicker(
                context: context,
                firstDate: DateTime(1900),
                lastDate: DateTime.now(),
                initialDate: DateTime.tryParse(c.text) ?? DateTime(1990),
              );
              if (d != null) {
                c.text =
                    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
              }
            }
          : null,
      decoration: InputDecoration(
        label: requiredLabel(f),
        hintText: f.placeholder,
        helperText: isAccountEmail
            ? 'Otomatis menggunakan email akun Google yang sedang login.'
            : f.help,
        suffixIcon:
            isAccountEmail ? const Icon(Icons.lock_outline, size: 19) : null,
      ),
      validator: (_) => validationMessage(f),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        appBar: AppBar(title: Text(config.title)),
        body: loadingView(),
      );
    }

    if (error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(config.title)),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: errorView(error!, retry: init),
        ),
      );
    }

    final current = config.steps[step];
    return Scaffold(
      appBar: AppBar(title: Text(config.title)),
      body: Form(
        key: formKey,
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (step + 1) / config.steps.length,
              minHeight: 3,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: List.generate(
                  config.steps.length,
                  (i) => Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      height: 5,
                      decoration: BoxDecoration(
                        color:
                            i <= step ? AppColors.teal : AppColors.portalBorder,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                children: [
                  Text(
                    'Tahap ${step + 1} dari ${config.steps.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.tealDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    current.title,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    current.description,
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '* ',
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const TextSpan(
                          text: 'wajib diisi sebelum pengajuan dapat dikirim.',
                        ),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  if (!canEdit)
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.paperBlue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Pengajuan sudah disetujui. Data tetap dapat dilihat tetapi tidak dapat diubah.',
                      ),
                    ),
                  ...current.fields.expand<Widget>(
                    (f) => [
                      const SizedBox(height: 12),
                      field(f),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (step > 0)
                        Expanded(
                          child: OutlinedButton(
                            onPressed:
                                saving ? null : () => setState(() => step--),
                            child: const Text('Kembali'),
                          ),
                        ),
                      if (step > 0) const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: saving || !canEdit
                              ? null
                              : () {
                                  if (!validateCurrent()) {
                                    formKey.currentState?.validate();
                                    return;
                                  }
                                  if (step < config.steps.length - 1) {
                                    setState(() => step++);
                                  } else {
                                    submit();
                                  }
                                },
                          child: Text(
                            saving
                                ? 'Menyimpan…'
                                : step < config.steps.length - 1
                                    ? 'Lanjut'
                                    : 'Kirim Pengajuan',
                          ),
                        ),
                      ),
                    ],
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
