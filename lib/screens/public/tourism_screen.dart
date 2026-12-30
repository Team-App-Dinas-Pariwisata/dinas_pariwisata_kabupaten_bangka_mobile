import 'package:flutter/material.dart';
import '../../core/resilient_network_image.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../common/ui_helpers.dart';
import 'public_shell.dart' show absoluteUrl;
import 'recommendation_screen.dart';

class TourismHubScreen extends StatelessWidget {
  const TourismHubScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Jelajah Bangka')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SectionTitle(eyebrow: 'JELAJAH', title: 'Pilih pengalaman yang ingin Anda temukan.'),
            const SizedBox(height: 10),
            AccentActionCard(
              title: 'Pencarian Rekomendasi',
              subtitle: 'Atur budget, jarak, kebutuhan khusus, dan prioritas untuk mendapatkan ranking SAW.',
              icon: Icons.auto_awesome,
              color: AppColors.amber,
              softColor: AppColors.amberSoft,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RecommendationScreen())),
            ),
            const SizedBox(height: 4),
            _category(context, 'tempat-wisata', 'Tempat Wisata', 'Pantai, alam, budaya, dan destinasi pilihan.', Icons.beach_access_outlined, 'assets/images/hero.jpg', AppColors.ocean, AppColors.oceanSoft),
            _category(context, 'kuliner', 'Kuliner', 'Cita rasa khas Bangka dan usaha kuliner lokal.', Icons.restaurant_outlined, 'assets/images/kuliner.png', AppColors.coral, AppColors.coralSoft),
            _category(context, 'hotel', 'Hotel', 'Hotel dan penginapan untuk perjalanan Anda.', Icons.hotel_outlined, 'assets/images/hero.jpg', AppColors.indigo, AppColors.indigoSoft),
            _category(context, 'satwa-endemik', 'Satwa Endemik', 'Kenali fauna dan informasi konservasi.', Icons.pets_outlined, 'assets/images/kriya.jpg', AppColors.emerald, AppColors.emeraldSoft),
          ],
        ),
      );

  Widget _category(
    BuildContext context,
    String kind,
    String title,
    String sub,
    IconData icon,
    String asset,
    Color color,
    Color softColor,
  ) =>
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, softColor],
          ),
          border: Border.all(color: color.withValues(alpha: 0.28), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.14),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TourismListScreen(kind: kind, title: title))),
            child: Column(
              children: [
                SizedBox(
                  height: 132,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(asset, fit: BoxFit.cover),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              color.withValues(alpha: 0.25),
                              color.withValues(alpha: 0.72),
                            ],
                          ),
                        ),
                      ),
                      Center(
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
                          ),
                          child: Icon(icon, color: Colors.white, size: 32),
                        ),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  title: Text(title, style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 16.5)),
                  subtitle: Text(sub, style: const TextStyle(color: AppColors.inkSoft, fontSize: 12.5)),
                  trailing: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    child: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class TourismListScreen extends StatefulWidget {
  final String kind; final String title;
  const TourismListScreen({super.key,required this.kind,required this.title});
  @override State<TourismListScreen> createState()=>_TourismListScreenState();
}
class _TourismListScreenState extends State<TourismListScreen>{
  bool loading=true; String? error; List<dynamic> items=[]; int page=1,totalPages=1;
  @override void initState(){super.initState();load();}
  Future<void> load({int? target})async{final p=target??page;setState((){loading=true;error=null;});try{final r=await ApiClient.instance.get('/api/mobile/public/tourism',query:{'kind':widget.kind,'page':p,'pageSize':12});final d=Map<String,dynamic>.from(r['data'] as Map);if(!mounted)return;setState((){items=(d['items'] as List? ??[]);page=int.tryParse('${d['page']}')??1;totalPages=int.tryParse('${d['totalPages']}')??1;});}catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>loading=false);}}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.title)),body:loading?loadingView():error!=null?Padding(padding:const EdgeInsets.all(16),child:errorView(error!,retry:load)):RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),children:[
    if(items.isEmpty) const EmptyState(icon:Icons.travel_explore,title:'Belum ada data',message:'Konten publik akan tampil setelah dipublikasikan oleh petugas.'),
    ...items.map((x)=>_TourismCard(item:Map<String,dynamic>.from(x as Map),kind:widget.kind)),
    if(totalPages>1) Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(onPressed:page>1?()=>load(target:page-1):null,icon:const Icon(Icons.chevron_left)),Text('Halaman $page / $totalPages',style:const TextStyle(fontWeight:FontWeight.w700)),IconButton(onPressed:page<totalPages?()=>load(target:page+1):null,icon:const Icon(Icons.chevron_right))]))
  ])));
}
class _TourismCard extends StatelessWidget{final Map<String,dynamic> item;final String kind;const _TourismCard({required this.item,required this.kind});
 @override Widget build(BuildContext context){final image=absoluteUrl('${item['image']??''}');return Card(clipBehavior:Clip.antiAlias,margin:const EdgeInsets.only(bottom:12),child:InkWell(onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>TourismDetailScreen(kind:kind,slug:'${item['slug']??''}',fallback:item))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[SizedBox(height:175,width:double.infinity,child:image.isEmpty?Container(color:AppColors.paperBlue,child:const Icon(Icons.image_outlined,size:44)):ResilientNetworkImage(image,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Container(color:AppColors.paperBlue,child:const Icon(Icons.broken_image_outlined)))),Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[if('${item['category']??''}'.isNotEmpty)Text('${item['category']}',style:const TextStyle(color:AppColors.tealDark,fontSize:12,fontWeight:FontWeight.w800)),const SizedBox(height:4),Text('${item['title']??'-'}',style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800)),if('${item['summary']??''}'.isNotEmpty)...[const SizedBox(height:6),Text('${item['summary']}',maxLines:3,overflow:TextOverflow.ellipsis,style:const TextStyle(color:AppColors.inkSoft,height:1.35))],if('${item['address']??''}'.isNotEmpty)...[const SizedBox(height:8),Row(children:[const Icon(Icons.location_on_outlined,size:16,color:AppColors.inkSoft),const SizedBox(width:4),Expanded(child:Text('${item['address']}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,color:AppColors.inkSoft)))])]]))])));}}

class TourismDetailScreen extends StatefulWidget{final String kind,slug;final Map<String,dynamic> fallback;const TourismDetailScreen({super.key,required this.kind,required this.slug,required this.fallback});@override State<TourismDetailScreen> createState()=>_TourismDetailScreenState();}
class _TourismDetailScreenState extends State<TourismDetailScreen>{bool loading=true;String? error;Map<String,dynamic>? item;@override void initState(){super.initState();load();}Future<void>load()async{try{final r=await ApiClient.instance.get('/api/mobile/public/tourism',query:{'kind':widget.kind,'slug':widget.slug});if(!mounted)return;setState(()=>item=Map<String,dynamic>.from(r['data'] as Map));}catch(e){item=widget.fallback;error=e.toString();}finally{if(mounted)setState(()=>loading=false);}}
 @override Widget build(BuildContext context){final d=item??widget.fallback;final image=absoluteUrl('${d['image']??''}');return Scaffold(appBar:AppBar(title:Text('${d['title']??'Detail'}')),body:loading?loadingView():ListView(children:[if(image.isNotEmpty)ResilientNetworkImage(image,height:230,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink()),Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[if(error!=null)Text('Menampilkan data tersimpan karena detail server belum dapat dimuat.',style:TextStyle(color:Colors.orange.shade800,fontSize:12)),if('${d['category']??''}'.isNotEmpty)Text('${d['category']}',style:const TextStyle(color:AppColors.tealDark,fontWeight:FontWeight.w800)),Text('${d['title']??'-'}',style:const TextStyle(fontSize:28,fontWeight:FontWeight.w800,height:1.1)),if('${d['subtitle']??''}'.isNotEmpty)Padding(padding:const EdgeInsets.only(top:5),child:Text('${d['subtitle']}',style:const TextStyle(color:AppColors.inkSoft))),if('${d['address']??''}'.isNotEmpty)Padding(padding:const EdgeInsets.only(top:12),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.location_on_outlined,color:AppColors.tealDark),const SizedBox(width:8),Expanded(child:Text('${d['address']}'))])),const SizedBox(height:18),if('${d['summary']??''}'.isNotEmpty)Text('${d['summary']}',style:const TextStyle(fontSize:16,fontWeight:FontWeight.w600,height:1.5)),if('${d['description']??''}'.isNotEmpty)...[const SizedBox(height:14),Text('${d['description']}',style:const TextStyle(height:1.55))],for(final e in [('detail_primary','Informasi utama'),('detail_secondary','Informasi tambahan'),('detail_tertiary','Catatan')])if('${d[e.$1]??''}'.isNotEmpty)...[const SizedBox(height:18),Text(e.$2,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)),const SizedBox(height:5),Text('${d[e.$1]}',style:const TextStyle(height:1.5))],if(d['price_from']!=null||d['price_to']!=null)...[const SizedBox(height:18),Text('Kisaran harga',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)),Text('${rupiah(d['price_from'])}${d['price_to']!=null?' - ${rupiah(d['price_to'])}':''}')]]))]));}}
