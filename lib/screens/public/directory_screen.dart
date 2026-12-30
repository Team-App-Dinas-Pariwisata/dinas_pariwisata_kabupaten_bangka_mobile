import 'package:flutter/material.dart';
import '../../core/resilient_network_image.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';
import 'public_shell.dart' show absoluteUrl;
import 'directory_detail_screen.dart';
import 'subsector_screen.dart';

class DirectoryScreen extends StatefulWidget { final bool standalone; const DirectoryScreen({super.key,this.standalone=false}); @override State<DirectoryScreen> createState()=>_DirectoryScreenState(); }
class _DirectoryScreenState extends State<DirectoryScreen>{
 final q=TextEditingController(); String type=''; bool loading=true; String? error; List<dynamic> items=[];
 @override void initState(){super.initState();load();} @override void dispose(){q.dispose();super.dispose();}
 Future<void>load()async{setState((){loading=true;error=null;});try{final query=<String,dynamic>{'limit':40};if(type.isNotEmpty)query['type']=type;if(q.text.trim().isNotEmpty)query['q']=q.text.trim();final r=await ApiClient.instance.get('/api/public/direktori',query:query);if(mounted)setState(()=>items=(r['data']as List? ??[]));}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>loading=false);}}
 @override Widget build(BuildContext context){final body=RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),children:[const SectionTitle(eyebrow:'DIREKTORI TERVERIFIKASI',title:'Pelaku, SDM, dan komunitas yang telah diverifikasi.'),const SizedBox(height:12),AccentActionCard(title:'17 Subsektor Ekraf',subtitle:'Jelajahi pelaku Ekraf terverifikasi per subsektor.',icon:Icons.grid_view_outlined,color:AppColors.plum,softColor:AppColors.plumSoft,onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const SubsectorListScreen()))),const SizedBox(height:4),TextField(controller:q,onSubmitted:(_)=>load(),decoration:InputDecoration(hintText:'Cari nama, usaha, subsektor, atau lokasi',prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(onPressed:load,icon:const Icon(Icons.arrow_forward)))),const SizedBox(height:10),SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[_chip('Semua',''),_chip('Pelaku Ekraf','ekraf'),_chip('SDM Pariwisata','sdm'),_chip('Komunitas','komunitas')])),const SizedBox(height:14),if(loading)loadingView()else if(error!=null)errorView(error!,retry:load)else if(items.isEmpty)const EmptyState(icon:Icons.verified_outlined,title:'Tidak ada hasil',message:'Ubah kata kunci atau kategori pencarian.')else ...items.map((x)=>_DirectoryCard(item:Map<String,dynamic>.from(x as Map)))]));return widget.standalone?Scaffold(appBar:AppBar(title:const Text('Direktori')),body:body):Scaffold(appBar:AppBar(title:const Text('Direktori')),body:body);}
 Widget _chip(String label,String value)=>Padding(padding:const EdgeInsets.only(right:8),child:ChoiceChip(label:Text(label),selected:type==value,onSelected:(_){setState(()=>type=value);load();}));
}
class _DirectoryCard extends StatelessWidget {
  final Map<String, dynamic> item;
  const _DirectoryCard({required this.item});

  Color _accent(String type) {
    if (type == 'sdm') return AppColors.ocean;
    if (type == 'komunitas') return AppColors.plum;
    return AppColors.tealRich;
  }

  @override
  Widget build(BuildContext context) {
    final u = absoluteUrl('${item['image'] ?? ''}');
    final type = '${item['type'] ?? 'ekraf'}';
    final accent = _accent(type);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.25), width: 1.2),
      ),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DirectoryDetailScreen(
              type: type,
              id: int.parse('${item['id']}'),
              fallback: item,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 76,
                height: 76,
                child: u.isEmpty
                    ? Container(color: accent.withValues(alpha: 0.14), child: Icon(Icons.storefront_outlined, color: accent))
                    : ResilientNetworkImage(u, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: accent.withValues(alpha: 0.14), child: Icon(Icons.storefront_outlined, color: accent))),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('${item['title'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                  if ('${item['unggulan'] ?? 0}' == '1') const Icon(Icons.star, color: Colors.amber, size: 18),
                ]),
                if ('${item['category'] ?? ''}'.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text('${item['category']}', style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                if ('${item['subtitle'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${item['subtitle']}', style: const TextStyle(fontSize: 12))),
                if ('${item['location'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Text('${item['location']}', style: const TextStyle(fontSize: 12, color: AppColors.inkSoft))),
                if ('${item['description'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${item['description']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AppColors.inkSoft, height: 1.35))),
                Padding(padding: const EdgeInsets.only(top: 7), child: Text('Lihat profil →', style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w800))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
