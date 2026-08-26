import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';
import 'recommendation_screen.dart';

class SupportScreen extends StatefulWidget{const SupportScreen({super.key});@override State<SupportScreen>createState()=>_SupportScreenState();}
class _SupportScreenState extends State<SupportScreen>with SingleTickerProviderStateMixin{late final TabController tabs;@override void initState(){super.initState();tabs=TabController(length:2,vsync:this);}@override void dispose(){tabs.dispose();super.dispose();}@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Pojok Bincang'),bottom:TabBar(controller:tabs,tabs:const[Tab(text:'Petugas'),Tab(text:'Asisten AI')])),body:TabBarView(controller:tabs,children:const[GuestChatScreen(),AiChatScreen()]));}

class GuestChatScreen extends StatefulWidget{const GuestChatScreen({super.key});@override State<GuestChatScreen>createState()=>_GuestChatScreenState();}
class _GuestChatScreenState extends State<GuestChatScreen>{final input=TextEditingController();final storage=const FlutterSecureStorage();String?guestId;bool loading=true,sending=false;String?error;List<dynamic>messages=[];@override void initState(){super.initState();init();}@override void dispose(){input.dispose();super.dispose();}
 String generateId(){const chars='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-';final r=Random.secure();return List.generate(36,(_)=>chars[r.nextInt(chars.length)]).join();}
 Future<void>init()async{var id=await storage.read(key:'guest_chat_id');id=(id!=null&&RegExp(r'^[a-zA-Z0-9_-]{20,80}$').hasMatch(id))?id:generateId();await storage.write(key:'guest_chat_id',value:id);guestId=id;await load();}
 Future<void>load()async{if(guestId==null)return;setState((){loading=true;error=null;});try{final r=await ApiClient.instance.get('/api/chat/guest',query:{'guest_id':guestId});if(mounted)setState(()=>messages=((r['data']as Map?)?['messages']as List? ??[]));}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>loading=false);}}
 Future<void>send()async{final text=input.text.trim();if(text.isEmpty||guestId==null)return;setState(()=>sending=true);try{await ApiClient.instance.post('/api/chat/guest',data:{'guest_id':guestId,'message':text});input.clear();await load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>sending=false);}}
 @override Widget build(BuildContext context)=>Column(children:[Expanded(child:loading?loadingView():error!=null?Padding(padding:const EdgeInsets.all(16),child:errorView(error!,retry:load)):messages.isEmpty?const EmptyState(icon:Icons.support_agent,title:'Mulai percakapan',message:'Kirim pertanyaan kepada petugas SI PARIK BANGKA.'):RefreshIndicator(onRefresh:load,child:ListView.builder(reverse:true,padding:const EdgeInsets.all(14),itemCount:messages.length,itemBuilder:(_,i){final m=Map<String,dynamic>.from(messages[messages.length-1-i]as Map);final mine='${m['sender_type']}'=='guest';return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(margin:const EdgeInsets.only(bottom:8),constraints:const BoxConstraints(maxWidth:320),padding:const EdgeInsets.symmetric(horizontal:13,vertical:10),decoration:BoxDecoration(color:mine?AppColors.portalNavy:Colors.white,borderRadius:BorderRadius.circular(15),border:mine?null:Border.all(color:AppColors.portalBorder)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[if(!mine)Text('${m['sender_name_snapshot']??'Petugas'}',style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800,color:AppColors.tealDark)),Text('${m['message']??''}',style:TextStyle(color:mine?Colors.white:AppColors.ink,height:1.35)),Text(displayDate(m['created_at']),style:TextStyle(fontSize:9,color:mine?Colors.white60:AppColors.inkSoft))])));})) ),_Composer(controller:input,sending:sending,onSend:send,hint:'Tulis pesan ke petugas…')]);}

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});
  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final input = TextEditingController();
  bool sending = false;
  final List<Map<String, dynamic>> messages = [
    {
      'role': 'ai',
      'text': 'Halo. Saya dapat membantu mencari hotel, kuliner, tempat wisata, atau satwa endemik berdasarkan kebutuhan Anda.',
    }
  ];

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Map<String, String>? searchParams(dynamic redirectUrl) {
    final raw = '$redirectUrl';
    if (raw.isEmpty || raw == 'null') return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.path.contains('/pencarian')) return null;
    return uri.queryParameters;
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    setState(() {
      messages.add({'role': 'user', 'text': text});
      sending = true;
    });
    input.clear();
    try {
      final r = await ApiClient.instance.post('/api/ai/chat', data: {'message': text, 'useAI': true});
      final reply = '${r['response'] ?? r['message'] ?? 'Kriteria sudah saya terima.'}';
      final params = searchParams(r['redirect_url']);
      if (mounted) {
        setState(() => messages.add({
              'role': 'ai',
              'text': reply,
              if (params != null) 'searchParams': params,
            }));
      }
    } catch (e) {
      if (mounted) setState(() => messages.add({'role': 'ai', 'text': 'Layanan AI belum dapat merespons: $e'}));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: messages.length,
              itemBuilder: (_, i) {
                final m = messages[i];
                final mine = m['role'] == 'user';
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    constraints: const BoxConstraints(maxWidth: 330),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: mine ? AppColors.portalNavy : AppColors.paperBlue,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${m['text']}', style: TextStyle(color: mine ? Colors.white : AppColors.ink, height: 1.4)),
                        if (m['searchParams'] is Map) ...[
                          const SizedBox(height: 9),
                          FilledButton.icon(
                            onPressed: () {
                              final raw = Map<dynamic, dynamic>.from(m['searchParams'] as Map);
                              final params = raw.map((k, v) => MapEntry('$k', '$v'));
                              Navigator.push(context, MaterialPageRoute(builder: (_) => RecommendationScreen(initial: params)));
                            },
                            icon: const Icon(Icons.auto_awesome, size: 17),
                            label: const Text('Buka Hasil Rekomendasi'),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          _Composer(controller: input, sending: sending, onSend: send, hint: 'Contoh: wisata keluarga tiket di bawah 20 ribu'),
        ],
      );
}

class _Composer extends StatelessWidget{final TextEditingController controller;final bool sending;final VoidCallback onSend;final String hint;const _Composer({required this.controller,required this.sending,required this.onSend,required this.hint});@override Widget build(BuildContext context)=>SafeArea(top:false,child:Container(padding:const EdgeInsets.fromLTRB(10,8,10,10),decoration:const BoxDecoration(color:Colors.white,border:Border(top:BorderSide(color:AppColors.portalBorder))),child:Row(children:[Expanded(child:TextField(controller:controller,maxLines:4,minLines:1,onSubmitted:(_)=>onSend(),decoration:InputDecoration(hintText:hint,isDense:true))),const SizedBox(width:8),IconButton.filled(onPressed:sending?null:onSend,icon:sending?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.send))])));}
