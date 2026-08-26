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

class ApplicantShell extends StatefulWidget{final SessionController session;const ApplicantShell({super.key,required this.session});@override State<ApplicantShell>createState()=>_ApplicantShellState();}
class _ApplicantShellState extends State<ApplicantShell>{int index=0;@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(index==0?'Dashboard Pengaju':'Akun Saya')),body:IndexedStack(index:index,children:[ApplicantDashboardScreen(session:widget.session),ApplicantProfileScreen(session:widget.session)]),bottomNavigationBar:NavigationBar(selectedIndex:index,onDestinationSelected:(v)=>setState(()=>index=v),destinations:const[NavigationDestination(icon:Icon(Icons.dashboard_outlined),selectedIcon:Icon(Icons.dashboard),label:'Dashboard'),NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Akun')]));}

class ApplicantDashboardScreen extends StatefulWidget{final SessionController session;const ApplicantDashboardScreen({super.key,required this.session});@override State<ApplicantDashboardScreen>createState()=>_ApplicantDashboardScreenState();}
class _ApplicantDashboardScreenState extends State<ApplicantDashboardScreen>{bool loading=true;String?error;Map<String,dynamic>data={};@override void initState(){super.initState();load();}Future<void>load()async{setState((){loading=true;error=null;});try{final r=await ApiClient.instance.get('/api/mobile/applicant/summary');if(mounted)setState(()=>data=Map<String,dynamic>.from(r['data']as Map));}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>loading=false);}}
 Future<void>newSubmission(String type)async{final done=await Navigator.push(context,MaterialPageRoute(builder:(_)=>ApplicantSubmissionForm(type:type)));if(done==true)load();}
 Future<void>edit(Map<String,dynamic>m)async{final done=await Navigator.push(context,MaterialPageRoute(builder:(_)=>ApplicantSubmissionForm(type:'${m['type']}',submissionId:int.parse('${m['id']}'))));if(done==true)load();}
 @override Widget build(BuildContext context)=>RefreshIndicator(onRefresh:load,child:loading?loadingView():ListView(padding:const EdgeInsets.fromLTRB(16,12,16,100),children:[if(error!=null)errorView(error!,retry:load)else ...[Text('Halo, ${widget.session.user?.name.split(' ').first??'Pengaju'}.',style:const TextStyle(fontSize:26,fontWeight:FontWeight.w900)),const Text('Kelola pengajuan dan pantau proses verifikasi dari satu akun.',style:TextStyle(color:AppColors.inkSoft)),const SizedBox(height:16),Row(children:[Expanded(child:_stat('Total',data['total'])),const SizedBox(width:8),Expanded(child:_stat('Dalam Proses',data['pending'])),const SizedBox(width:8),Expanded(child:_stat('Disetujui',data['approved']))]),const SizedBox(height:24),const SectionTitle(eyebrow:'PENGAJUAN BARU',title:'Pilih kategori data'),const SizedBox(height:10),_service('Pelaku Ekraf','Profil usaha, subsektor, aktivitas, dan dokumen.',Icons.storefront_outlined,()=>newSubmission('ekraf')),_service('SDM Pariwisata','Identitas, pekerjaan, tempat bertugas, dan sertifikat.',Icons.badge_outlined,()=>newSubmission('sdm')),_service('Komunitas / Asosiasi / Lembaga','Profil organisasi, kepengurusan, lokasi, dan legalitas.',Icons.groups_outlined,()=>newSubmission('komunitas')),const SizedBox(height:24),const SectionTitle(eyebrow:'RIWAYAT',title:'Pengajuan saya'),const SizedBox(height:10),if((data['items']as List? ??[]).isEmpty)const EmptyState(icon:Icons.inbox_outlined,title:'Belum ada pengajuan',message:'Pilih salah satu kategori di atas untuk memulai.')else ...(data['items']as List).map((x){final m=Map<String,dynamic>.from(x as Map);return Card(child:ListTile(title:Text('${m['title']??'-'}',style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text('${m['typeLabel']??''}\n${m['noRegistrasi']??'-'} • ${displayDate(m['createdAt'])}'),isThreeLine:true,trailing:Column(mainAxisAlignment:MainAxisAlignment.center,children:[StatusPill('${m['status']??'Menunggu'}'),if(m['canEdit']==true)const Text('Bisa diedit',style:TextStyle(fontSize:9,color:AppColors.tealDark))]),onTap:()=>edit(m)));})]]));
 Widget _stat(String l,dynamic v)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[Text('${v??0}',style:const TextStyle(fontSize:23,fontWeight:FontWeight.w900)),Text(l,textAlign:TextAlign.center,style:const TextStyle(fontSize:10,color:AppColors.inkSoft))])));
 Widget _service(String title,String sub,IconData icon,VoidCallback onTap)=>Card(child:ListTile(contentPadding:const EdgeInsets.all(14),leading:CircleAvatar(backgroundColor:AppColors.paperBlue,child:Icon(icon,color:AppColors.tealDark)),title:Text(title,style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(sub),trailing:const Icon(Icons.chevron_right),onTap:onTap));}

class ApplicantProfileScreen extends StatelessWidget{final SessionController session;const ApplicantProfileScreen({super.key,required this.session});@override Widget build(BuildContext context){final u=session.user;return ListView(padding:const EdgeInsets.all(18),children:[CircleAvatar(radius:44,backgroundImage:u?.avatarUrl!=null&&u!.avatarUrl!.isNotEmpty?NetworkImage(u.avatarUrl!):null,child:u?.avatarUrl==null?const Icon(Icons.person,size:42):null),const SizedBox(height:14),Text(u?.name??'-',textAlign:TextAlign.center,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900)),Text(u?.email??'-',textAlign:TextAlign.center,style:const TextStyle(color:AppColors.inkSoft)),const SizedBox(height:22),Card(child:ListTile(leading:const Icon(Icons.verified_user_outlined),title:const Text('Akun Pengaju Google'),subtitle:const Text('Pengajuan Anda terhubung ke akun Google ini.'))),const SizedBox(height:14),OutlinedButton.icon(onPressed:()=>session.logout(),icon:const Icon(Icons.logout),label:const Text('Keluar dari Akun'))]);}}

class ApplicantSubmissionForm extends StatefulWidget{final String type;final int?submissionId;const ApplicantSubmissionForm({super.key,required this.type,this.submissionId});@override State<ApplicantSubmissionForm>createState()=>_ApplicantSubmissionFormState();}
class _ApplicantSubmissionFormState extends State<ApplicantSubmissionForm>{
 late final SubmissionConfig config;final formKey=GlobalKey<FormState>();final Map<String,TextEditingController>text={};final Map<String,String?>selects={};final Map<String,bool>checks={};final Map<String,PlatformFile?>files={};final Map<String,String>existingFiles={};Map<String,List<FieldOption>>lookups={};int step=0;bool loading=true,saving=false;String?error;bool canEdit=true;
 @override void initState(){super.initState();config=submissionConfigs[widget.type]!;init();}
 @override void dispose(){for(final c in text.values)c.dispose();super.dispose();}
 Future<void>init()async{try{final lr=await ApiClient.instance.get('/api/public/lookups');final raw=Map<String,dynamic>.from(lr['data']as Map);lookups=raw.map((k,v)=>MapEntry(k,(v as List? ??[]).map((x){final m=Map<String,dynamic>.from(x as Map);return FieldOption('${m['label']??''}',m['value'],parentValue:m['parentValue']??m['kecamatan_id']);}).toList()));Map<String,dynamic>?initial;if(widget.submissionId!=null){final r=await ApiClient.instance.get('/api/akun/submissions',query:{'type':widget.type,'id':widget.submissionId});initial=Map<String,dynamic>.from(r['data']as Map);canEdit=initial['can_edit']==true;}for(final s in config.steps){for(final f in s.fields){final rawVal=initial?[f.key];if(f.type=='checkbox')checks[f.key]=rawVal==true||rawVal==1||rawVal=='1';else if(f.type=='select')selects[f.key]=rawVal==null||'$rawVal'.isEmpty?null:'$rawVal';else if(f.type=='file'){if(rawVal!=null&&'$rawVal'.isNotEmpty)existingFiles[f.key]='$rawVal';}else{text[f.key]=TextEditingController(text:rawVal==null?'':'$rawVal');}}}}catch(e){error=e.toString();}finally{if(mounted)setState(()=>loading=false);}}
 List<FieldOption>options(FormFieldConfig f){final source=f.options.isNotEmpty?f.options:(lookups[f.lookup]??const[]);if(f.dependsOn!=null){final parent=selects[f.dependsOn!];return source.where((o)=>'${o.parentValue??''}'=='${parent??''}').toList();}return source;}
 Future<void>pick(FormFieldConfig f)async{final chosen=await FilePicker.pickFiles(type:f.fileKind=='image'?FileType.image:FileType.custom,allowedExtensions:f.fileKind=='image'?null:['pdf','jpg','jpeg','png'],allowMultiple:false);if(chosen.isEmpty)return;final file=chosen.first;final size=await file.length();if(size>5*1024*1024){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Ukuran file maksimal 5 MB.')));return;}setState(()=>files[f.key]=file);}
 bool validateCurrent(){final fields=config.steps[step].fields;for(final f in fields){if(!f.required)continue;if(f.type=='checkbox'&&checks[f.key]!=true){_snack('${f.label} wajib disetujui.');return false;}if(f.type=='file'&&files[f.key]==null&&!existingFiles.containsKey(f.key)){_snack('${f.label} wajib diunggah.');return false;}if(f.type=='select'&&(selects[f.key]==null||selects[f.key]!.isEmpty)){_snack('${f.label} wajib diisi.');return false;}if(!['checkbox','file','select'].contains(f.type)&&(text[f.key]?.text.trim().isEmpty??true)){_snack('${f.label} wajib diisi.');return false;}}return true;}
 void _snack(String s){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
 Future<FormData>buildForm()async{final map=<String,dynamic>{'type':widget.type};if(widget.submissionId!=null)map['id']='${widget.submissionId}';for(final s in config.steps){for(final f in s.fields){if(f.type=='checkbox')map[f.key]=(checks[f.key]??false)?'1':'0';else if(f.type=='select')map[f.key]=selects[f.key]??'';else if(f.type=='file'){final pf=files[f.key];if(pf!=null){final path=pf.path;if(path!=null&&File(path).existsSync())map[f.key]=await MultipartFile.fromFile(path,filename:pf.name);}}else map[f.key]=text[f.key]?.text.trim()??'';}}return FormData.fromMap(map);}
 Future<void>submit()async{if(!canEdit)return;if(!validateCurrent())return;if(widget.type!='komunitas'){final nik=text['nik']?.text.replaceAll(RegExp(r'\D'),'')??'';if(nik.length!=16){_snack('NIK wajib terdiri dari 16 digit.');return;}}setState(()=>saving=true);try{final fd=await buildForm();final r=await ApiClient.instance.multipart('/api/akun/submissions',fd,patchMethod:widget.submissionId!=null);if(!mounted)return;_snack('${r['message']}');Navigator.pop(context,true);}catch(e){_snack(e.toString());}finally{if(mounted)setState(()=>saving=false);}}
 Widget field(FormFieldConfig f){if(f.type=='checkbox')return CheckboxListTile(contentPadding:EdgeInsets.zero,value:checks[f.key]??false,onChanged:canEdit&&!saving?(v)=>setState(()=>checks[f.key]=v??false):null,title:Text(f.label,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w600)),controlAffinity:ListTileControlAffinity.leading);if(f.type=='select'){final opts=options(f);final val=selects[f.key];final valid=opts.any((o)=>'${o.value}'==val)?val:null;return DropdownButtonFormField<String>(initialValue:valid,isExpanded:true,decoration:InputDecoration(labelText:f.label),items:opts.map((o)=>DropdownMenuItem(value:'${o.value}',child:Text(o.label,overflow:TextOverflow.ellipsis))).toList(),onChanged:canEdit&&!saving?(v)=>setState((){selects[f.key]=v;for(final s in config.steps){for(final child in s.fields.where((x)=>x.dependsOn==f.key)){selects[child.key]=null;}}}):null); }if(f.type=='file'){final current=files[f.key];final hasOld=existingFiles.containsKey(f.key);return InkWell(onTap:canEdit&&!saving?()=>pick(f):null,borderRadius:BorderRadius.circular(14),child:Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:AppColors.paperBlue,borderRadius:BorderRadius.circular(14),border:Border.all(color:AppColors.portalBorder)),child:Row(children:[Icon(f.fileKind=='image'?Icons.image_outlined:Icons.attach_file,color:AppColors.tealDark),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(f.label,style:const TextStyle(fontWeight:FontWeight.w700)),Text(current?.name??(hasOld?'File saat ini tersedia. Ketuk untuk mengganti.':'Ketuk untuk memilih file maksimal 5 MB.'),style:const TextStyle(fontSize:11,color:AppColors.inkSoft)),if(f.help!=null)Text(f.help!,style:const TextStyle(fontSize:10,color:AppColors.inkSoft))]))])));}final c=text.putIfAbsent(f.key,()=>TextEditingController());final isDate=f.type=='date';return TextFormField(controller:c,enabled:canEdit&&!saving,minLines:f.type=='textarea'?4:1,maxLines:f.type=='textarea'?7:1,keyboardType:['number','year'].contains(f.type)?TextInputType.number:f.type=='email'?TextInputType.emailAddress:f.type=='tel'?TextInputType.phone:TextInputType.text,readOnly:isDate,onTap:isDate?()async{final d=await showDatePicker(context:context,firstDate:DateTime(1900),lastDate:DateTime.now(),initialDate:DateTime.tryParse(c.text)??DateTime(1990));if(d!=null)c.text='${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';}:null,decoration:InputDecoration(labelText:f.label,hintText:f.placeholder,helperText:f.help));}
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
                        color: i <= step ? AppColors.teal : AppColors.portalBorder,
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
                            onPressed: saving ? null : () => setState(() => step--),
                            child: const Text('Kembali'),
                          ),
                        ),
                      if (step > 0) const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: saving || !canEdit
                              ? null
                              : () {
                                  if (!validateCurrent()) return;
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
