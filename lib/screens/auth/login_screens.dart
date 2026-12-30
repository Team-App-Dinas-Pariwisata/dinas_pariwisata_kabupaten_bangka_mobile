import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/session_controller.dart';

class StaffLoginScreen extends StatefulWidget {
  final SessionController session;
  const StaffLoginScreen({super.key, required this.session});
  @override
  State<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends State<StaffLoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  String role = 'petugas';
  bool obscure = true;

  @override
  void dispose() { email.dispose(); password.dispose(); super.dispose(); }

  Future<void> login() async {
    final ok = await widget.session.loginStaff(email.text, password.text, role);
    if (ok && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Masuk Portal Petugas')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        const SizedBox(height: 18),
        Center(child: Image.asset('assets/images/logo.png', width: 100, height: 100, fit: BoxFit.contain)),
        const SizedBox(height: 18),
        const Text('SI PARIK BANGKA', textAlign: TextAlign.center, style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: AppColors.ink)),
        const Text('Portal Dinas Pariwisata Kabupaten Bangka', textAlign: TextAlign.center, style: TextStyle(color: AppColors.inkSoft)),
        const SizedBox(height: 24),
        SegmentedButton<String>(segments: const [
          ButtonSegment(value:'petugas', label:Text('Petugas'), icon:Icon(Icons.badge_outlined)),
          ButtonSegment(value:'admin', label:Text('Admin'), icon:Icon(Icons.admin_panel_settings_outlined)),
        ], selected:{role}, onSelectionChanged:(v)=>setState(()=>role=v.first)),
        const SizedBox(height: 18),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText:'Email', prefixIcon:Icon(Icons.email_outlined))),
        const SizedBox(height: 12),
        TextField(controller: password, obscureText: obscure, decoration: InputDecoration(labelText:'Kata sandi', prefixIcon:const Icon(Icons.lock_outline), suffixIcon:IconButton(onPressed:()=>setState(()=>obscure=!obscure),icon:Icon(obscure?Icons.visibility_outlined:Icons.visibility_off_outlined)))),
        if (widget.session.error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.roseSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.rose.withValues(alpha: 0.35)),
            ),
            child: Text(widget.session.error!, style: const TextStyle(color: AppColors.rose, fontWeight: FontWeight.w600)),
          ),
        ],
        const SizedBox(height: 20),
        ElevatedButton(onPressed: widget.session.busy ? null : login, child: widget.session.busy ? const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Text('Masuk')),
      ]),
    ),
  );
}

class ApplicantLoginScreen extends StatelessWidget {
  final SessionController session;
  const ApplicantLoginScreen({super.key, required this.session});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Akun Pengaju')),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        const SizedBox(height: 24),
        Center(child: Image.asset('assets/images/logo.png', width: 110, height: 110)),
        const SizedBox(height: 18),
        const Text('Masuk dengan Google', textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.ink)),
        const SizedBox(height: 8),
        const Text('Akun masyarakat digunakan untuk mengirim, mengedit, dan memantau pengajuan Pelaku Ekraf, SDM Pariwisata, serta Komunitas/Asosiasi/Lembaga.', textAlign: TextAlign.center, style: TextStyle(height:1.55,color:AppColors.inkSoft)),
        const SizedBox(height: 26),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize:const Size.fromHeight(52), side:const BorderSide(color:AppColors.portalBorder), backgroundColor:Colors.white),
          onPressed: session.busy ? null : () async {
            final ok=await session.loginGoogle();
            if(ok && context.mounted) Navigator.of(context).popUntil((r)=>r.isFirst);
          },
          icon: session.busy ? const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.g_mobiledata_rounded,size:30),
          label: Text(session.busy?'Menghubungkan Google…':'Lanjutkan dengan Google'),
        ),
        if(session.error!=null)...[
          const SizedBox(height:14),
          Container(
            padding:const EdgeInsets.all(12),
            decoration:BoxDecoration(
              color:AppColors.roseSoft,
              borderRadius:BorderRadius.circular(12),
              border:Border.all(color:AppColors.rose.withValues(alpha:0.35)),
            ),
            child:Text(session.error!,style:const TextStyle(color:AppColors.rose, fontWeight: FontWeight.w600)),
          ),
        ],
        const SizedBox(height:18),
        const Text('Catatan: Google OAuth mobile memakai Client ID yang sama sebagai server client ID. Konfigurasi lengkap tersedia di README ZIP.', style: TextStyle(fontSize:12,color:AppColors.inkSoft,height:1.45)),
      ])),
    ),
  );
}
