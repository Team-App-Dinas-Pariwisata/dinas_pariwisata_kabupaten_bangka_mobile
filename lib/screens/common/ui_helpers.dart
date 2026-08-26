import 'package:flutter/material.dart';
import '../../core/app_theme.dart';

class SectionTitle extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const SectionTitle({super.key, required this.eyebrow, required this.title, this.subtitle, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(eyebrow.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: AppColors.tealDark)),
            const SizedBox(height: 5),
            Text(title, style: const TextStyle(fontSize: 23, height: 1.15, fontWeight: FontWeight.w800, color: AppColors.ink)),
            if (subtitle != null) ...[const SizedBox(height: 6), Text(subtitle!, style: const TextStyle(color: AppColors.inkSoft, height: 1.45))],
          ])),
          if (trailing != null) trailing!,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  const EmptyState({super.key, required this.icon, required this.title, required this.message});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 44, color: AppColors.tealDark),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.inkSoft)),
          ]),
        ),
      );
}

Widget loadingView([String text = 'Memuat data…']) => Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 14),
          Text(text, style: const TextStyle(color: AppColors.inkSoft)),
        ]),
      ),
    );

Widget errorView(String message, {required VoidCallback retry}) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.danger),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: retry, icon: const Icon(Icons.refresh), label: const Text('Coba lagi')),
        ]),
      ),
    );

String displayDate(dynamic raw) {
  if (raw == null || '$raw'.isEmpty) return '—';
  final date = DateTime.tryParse('$raw'.replaceFirst(' ', 'T'));
  if (date == null) return '$raw';
  const months = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];
  return '${date.day.toString().padLeft(2,'0')} ${months[date.month - 1]} ${date.year}';
}

String rupiah(dynamic raw) {
  final n = num.tryParse('${raw ?? ''}');
  if (n == null) return '—';
  final digits = n.round().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return 'Rp$out';
}

class StatusPill extends StatelessWidget {
  final String status;
  const StatusPill(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final color = s.contains('disetujui') ? AppColors.success : s.contains('ditolak') ? AppColors.danger : s.contains('perbaikan') ? AppColors.warning : AppColors.tealDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(999), border: Border.all(color: color.withValues(alpha: .25))),
      child: Text(status, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
    );
  }
}
