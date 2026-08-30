import 'dart:io';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../data/resource_configs.dart';
import '../data/submission_configs.dart';
import '../models/app_user.dart';
import '../models/form_models.dart';
import 'app_config.dart';
import 'mobile_session_store.dart';
import 'secure_web_service.dart';

class FirebaseDataException implements Exception {
  final String message;
  const FirebaseDataException(this.message);
  @override
  String toString() => message;
}

class FirebaseDataService {
  FirebaseDataService._();
  static final FirebaseDataService instance = FirebaseDataService._();

  FirebaseDatabase get db => FirebaseDatabase.instance;
  FirebaseAuth get auth => FirebaseAuth.instance;

  static String dbNow([DateTime? value]) {
    final d = (value ?? DateTime.now()).toLocal();
    String p(int n) => n.toString().padLeft(2, '0');
    return '${d.year.toString().padLeft(4, '0')}-${p(d.month)}-${p(d.day)} ${p(d.hour)}:${p(d.minute)}:${p(d.second)}';
  }

  static bool truthy(dynamic value) => value == true || value == 1 || value == '1';

  static int toTime(dynamic value) {
    if (value == null || '$value'.trim().isEmpty) return 0;
    if (value is num) return value.toInt();
    final parsed = DateTime.tryParse('$value'.replaceFirst(' ', 'T'));
    return parsed?.millisecondsSinceEpoch ?? 0;
  }

  static double? numberOrNull(dynamic value) {
    if (value == null || '$value'.trim().isEmpty) return null;
    return double.tryParse('$value');
  }

  static String? textOrNull(dynamic value) {
    if (value == null) return null;
    final text = '$value'.trim();
    return text.isEmpty ? null : text;
  }

  static bool published(Map<String, dynamic> row) {
    if (!truthy(row['aktif']) || !truthy(row['dipublikasikan'])) return false;
    final publishedAt = toTime(row['tanggal_publikasi']);
    return publishedAt > 0 && publishedAt <= DateTime.now().millisecondsSinceEpoch;
  }

  Future<void> ensureAnonymousSession() async {
    if (auth.currentUser != null) return;
    await auth.signInAnonymously();
  }

  Future<List<Map<String, dynamic>>> all(String table) async {
    final snap = await db.ref(table).get();
    if (!snap.exists || snap.value == null) return [];
    final value = snap.value;
    final out = <Map<String, dynamic>>[];
    if (value is Map) {
      for (final entry in value.entries) {
        if (entry.value is! Map) continue;
        final row = Map<String, dynamic>.from(entry.value as Map);
        row.putIfAbsent('id', () {
          final n = int.tryParse('${entry.key}');
          return n ?? '${entry.key}';
        });
        out.add(row);
      }
    } else if (value is List) {
      for (var i = 0; i < value.length; i++) {
        final item = value[i];
        if (item is! Map) continue;
        final row = Map<String, dynamic>.from(item);
        row.putIfAbsent('id', () => i);
        out.add(row);
      }
    }
    return out;
  }

  Future<List<Map<String, dynamic>>> queryByChild(
    String table,
    String child,
    dynamic value,
  ) async {
    final snap = await db.ref(table).orderByChild(child).equalTo(value).get();
    if (!snap.exists || snap.value == null) return [];

    final raw = snap.value;
    final out = <Map<String, dynamic>>[];

    // Realtime Database dapat mengembalikan child dengan key numerik sebagai
    // List, terutama pada database hasil migrasi dari SQL. Karena itu hasil
    // query harus menangani Map maupun List.
    if (raw is Map) {
      for (final entry in raw.entries) {
        final item = entry.value;
        if (item is! Map) continue;
        final row = Map<String, dynamic>.from(item);
        row.putIfAbsent('id', () {
          final numeric = int.tryParse('${entry.key}');
          return numeric ?? '${entry.key}';
        });
        out.add(row);
      }
    } else if (raw is List) {
      for (var i = 0; i < raw.length; i++) {
        final item = raw[i];
        if (item is! Map) continue;
        final row = Map<String, dynamic>.from(item);
        row.putIfAbsent('id', () => i);
        out.add(row);
      }
    }

    return out;
  }

  Future<Map<String, dynamic>?> byId(String table, dynamic id) async {
    final snap = await db.ref('$table/$id').get();
    if (!snap.exists || snap.value is! Map) return null;
    final row = Map<String, dynamic>.from(snap.value as Map);
    row.putIfAbsent('id', () => int.tryParse('$id') ?? '$id');
    return row;
  }

  Future<int> createNumeric(String table, Map<String, dynamic> data) async {
    final id = DateTime.now().microsecondsSinceEpoch;
    final now = dbNow();
    await db.ref('$table/$id').set(_clean({
      ...data,
      'id': id,
      'created_at': data['created_at'] ?? now,
      'updated_at': data['updated_at'] ?? now,
    }));
    return id;
  }

  Future<void> updateById(String table, dynamic id, Map<String, dynamic> patch) async {
    await db.ref('$table/$id').update(_clean({
      ...patch,
      'updated_at': patch['updated_at'] ?? dbNow(),
    }));
  }

  Future<void> deleteById(String table, dynamic id) => db.ref('$table/$id').remove();

  Map<String, dynamic> _clean(Map<String, dynamic> input) {
    final output = <String, dynamic>{};
    for (final e in input.entries) {
      final value = e.value;
      if (value is double && (!value.isFinite)) {
        output[e.key] = null;
      } else if (value is Map) {
        output[e.key] = _clean(Map<String, dynamic>.from(value));
      } else if (value is List) {
        output[e.key] = value.map((x) => x is Map ? _clean(Map<String, dynamic>.from(x)) : x).toList();
      } else {
        output[e.key] = value;
      }
    }
    return output;
  }

  String normalizeRole(String role) {
    if (role == 'super_admin' || role == 'admin') return 'admin';
    if (['operator', 'verifikator', 'pengguna'].contains(role)) return 'pengguna';
    if (role == 'pengaju') return 'pengaju';
    return role;
  }

  Future<AppUser?> currentAppUser({bool allowCreateApplicant = false}) async {
    final firebaseUser = auth.currentUser;
    if (firebaseUser == null || firebaseUser.isAnonymous) return null;

    try {
      final token = await firebaseUser.getIdTokenResult();
      final claims = token.claims ?? const <String, dynamic>{};
      final dbId = int.tryParse('${claims['db_id'] ?? 0}') ?? 0;
      final role = normalizeRole('${claims['role'] ?? ''}');
      if (dbId <= 0 || !['admin', 'pengguna', 'pengaju'].contains(role)) return null;

      final row = await byId('pengguna', dbId);
      if (row == null || '${row['status'] ?? 'active'}' != 'active') return null;
      final rowRole = normalizeRole('${row['role'] ?? ''}');
      if (rowRole != role) return null;

      final appUser = AppUser(
        id: dbId,
        role: rowRole,
        name: '${row['name'] ?? ''}',
        email: '${row['email'] ?? ''}',
        phone: row['phone']?.toString(),
        avatarUrl: row['avatar_url']?.toString(),
      );
      await MobileSessionStore.instance.updateUser(appUser);
      return appUser;
    } catch (_) {
      return MobileSessionStore.instance.user;
    }
  }

  Future<AppUser> loginStaff(String email, String password, String requestedRole) async {
    final result = await SecureWebService.instance.loginStaff(email, password, requestedRole);
    await auth.signOut();
    await auth.signInWithCustomToken(result.firebaseCustomToken);
    await MobileSessionStore.instance.save(sessionToken: result.sessionToken, appUser: result.user);
    return result.user;
  }

  Future<AppUser> loginGoogleIdToken(String idToken) async {
    final result = await SecureWebService.instance.loginGoogle(idToken);
    await auth.signOut();
    await auth.signInWithCustomToken(result.firebaseCustomToken);
    await MobileSessionStore.instance.save(sessionToken: result.sessionToken, appUser: result.user);
    return result.user;
  }

  Future<String> uploadFile(File file, String folder, {String? filename, String? contentType}) async {
    if (!await file.exists()) throw const FirebaseDataException('File yang dipilih tidak ditemukan.');
    final parts = folder.split('/').where((x) => x.trim().isNotEmpty).toList();
    try {
      if (parts.isNotEmpty && parts.first == 'resources' && parts.length >= 2) {
        return await SecureWebService.instance.uploadImageToR2(file, parts[1]);
      }
      if (parts.isNotEmpty && parts.first == 'detections') {
        return await SecureWebService.instance.uploadImageToR2(file, 'deteksi');
      }
      if (parts.isNotEmpty && parts.first == 'submissions' && parts.length >= 3) {
        return await SecureWebService.instance.uploadSubmissionToR2(file, parts[1], parts[2]);
      }
      throw const FirebaseDataException('Tujuan upload Cloudflare R2 tidak dikenali.');
    } on SecureWebServiceException catch (e) {
      throw FirebaseDataException(e.message);
    }
  }

  // ---------- Lookups ----------
  Future<Map<String, List<Map<String, dynamic>>>> staffLookups() async {
    final kb = await all('master_kategori_berita');
    final ka = await all('master_kategori_acara');
    final kw = await all('master_kategori_wisata');
    final kk = await all('master_kategori_kuliner');
    final jh = await all('master_jenis_hotel');
    final kec = await all('master_kecamatan');
    final kel = await all('master_kelurahan');
    final sk = await all('master_status_konservasi');
    int alpha(Map<String, dynamic> a, Map<String, dynamic> b, String key) => '${a[key] ?? ''}'.toLowerCase().compareTo('${b[key] ?? ''}'.toLowerCase());
    List<Map<String, dynamic>> active(List<Map<String, dynamic>> rows) => rows.where((x) => truthy(x['aktif'])).toList();
    return {
      'kategori-berita': (active(kb)..sort((a,b) => alpha(a,b,'nama_kategori'))).map((r)=>{'value':r['id'],'label':r['nama_kategori']}).toList(),
      'kategori-acara': (active(ka)..sort((a,b) => alpha(a,b,'nama_kategori'))).map((r)=>{'value':r['id'],'label':r['nama_kategori']}).toList(),
      'kategori-wisata': (active(kw)..sort((a,b) => alpha(a,b,'nama_kategori'))).map((r)=>{'value':r['id'],'label':r['nama_kategori']}).toList(),
      'kategori-kuliner': (active(kk)..sort((a,b) => alpha(a,b,'nama_kategori'))).map((r)=>{'value':r['id'],'label':r['nama_kategori']}).toList(),
      'jenis-hotel': (active(jh)..sort((a,b) => alpha(a,b,'nama_jenis'))).map((r)=>{'value':r['id'],'label':r['nama_jenis']}).toList(),
      'kecamatan': (active(kec)..sort((a,b) => alpha(a,b,'nama_kecamatan'))).map((r)=>{'value':r['id'],'label':r['nama_kecamatan']}).toList(),
      'kelurahan': (kel..sort((a,b) => alpha(a,b,'nama_kelurahan'))).map((r)=>{'value':r['id'],'label':'${r['jenis'] ?? ''} ${r['nama_kelurahan'] ?? ''}'.trim(),'parentValue':r['kecamatan_id']}).toList(),
      'status-konservasi': (active(sk)..sort((a,b) => alpha(a,b,'nama_status'))).map((r)=>{'value':r['id'],'label':'${r['kode'] ?? ''} - ${r['nama_status'] ?? ''}'.trim()}).toList(),
    };
  }

  Future<Map<String, List<Map<String, dynamic>>>> publicLookups() async {
    final subsektor = (await all('master_subsektor_ekraf')).where((x)=>truthy(x['aktif'])).toList()..sort((a,b)=>'${a['nama_subsektor']}'.compareTo('${b['nama_subsektor']}'));
    final kec = (await all('master_kecamatan')).where((x)=>truthy(x['aktif'])).toList()..sort((a,b)=>'${a['nama_kecamatan']}'.compareTo('${b['nama_kecamatan']}'));
    final kel = (await all('master_kelurahan'))..sort((a,b)=>'${a['nama_kelurahan']}'.compareTo('${b['nama_kelurahan']}'));
    final komunitas = (await all('master_komunitas')).where((x)=>truthy(x['aktif'])).toList()..sort((a,b)=>'${a['nama_komunitas']}'.compareTo('${b['nama_komunitas']}'));
    return {
      'subsektor': subsektor.map((r)=>{'value':r['id'],'label':r['nama_subsektor']}).toList(),
      'kecamatan': kec.map((r)=>{'value':r['id'],'label':r['nama_kecamatan']}).toList(),
      'kelurahan': kel.map((r)=>{'value':r['id'],'label':'${r['jenis'] ?? ''} ${r['nama_kelurahan'] ?? ''}'.trim(),'parentValue':r['kecamatan_id'],'kecamatan_id':r['kecamatan_id']}).toList(),
      'komunitas': komunitas.map((r)=>{'value':r['id'],'label':r['nama_komunitas']}).toList(),
    };
  }

  // ---------- Staff resources ----------
  String resourceTable(String key) => const {
    'berita':'berita','acara':'acara','tempat-wisata':'tempat_wisata','hotel':'hotel','kuliner':'kuliner','satwa-endemik':'satwa_endemik',
  }[key] ?? key;

  Future<List<Map<String, dynamic>>> resourceRows(String key) async {
    final rows = await all(resourceTable(key));
    final lookups = await staffLookups();
    String? label(String lookup, dynamic value) {
      for (final row in lookups[lookup] ?? const <Map<String,dynamic>>[]) {
        if ('${row['value']}' == '$value') return '${row['label']}';
      }
      return null;
    }
    for (final row in rows) {
      if (key == 'berita') row['kategori_berita'] = label('kategori-berita', row['kategori_berita_id']);
      if (key == 'acara') row['kategori_acara'] = label('kategori-acara', row['kategori_acara_id']);
      if (key == 'tempat-wisata') row['kategori_wisata'] = label('kategori-wisata', row['kategori_wisata_id']);
      if (key == 'hotel') row['jenis_hotel'] = label('jenis-hotel', row['jenis_hotel_id']);
      if (key == 'kuliner') row['kategori_kuliner'] = label('kategori-kuliner', row['kategori_kuliner_id']);
      if (key == 'satwa-endemik') row['status_konservasi'] = label('status-konservasi', row['status_konservasi_id']);
      if (row['kecamatan_id'] != null) row['kecamatan'] = label('kecamatan', row['kecamatan_id']);
    }
    rows.sort((a,b)=>toTime(b['created_at']).compareTo(toTime(a['created_at'])));
    return rows;
  }

  String slugify(String value) {
    var slug = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s-]'), '').trim().replaceAll(RegExp(r'\s+'), '-').replaceAll(RegExp(r'-+'), '-');
    return slug.isEmpty ? 'item' : slug;
  }

  Map<String,dynamic> normalizeResourceData(ResourceConfig config, Map<String,dynamic> raw) {
    final out = <String,dynamic>{};
    for (final field in config.fields) {
      if (!raw.containsKey(field.key)) continue;
      dynamic value = raw[field.key];
      if (field.type == 'checkbox') value = truthy(value) ? 1 : 0;
      if (field.type == 'number') value = '$value'.trim().isEmpty ? null : num.tryParse('$value'.replaceAll(',', '.'));
      if (field.type == 'datetime-local' && value != null && '$value'.contains('T')) value = '$value'.replaceFirst('T', ' ').padRight(19, '0');
      if (value is String) value = value.trim().isEmpty ? null : value.trim();
      out[field.key] = value;
    }
    return out;
  }

  Future<Map<String,dynamic>> saveResource(ResourceConfig config, Map<String,dynamic> raw, {dynamic id}) async {
    final data = normalizeResourceData(config, raw);
    for (final f in config.fields.where((x)=>x.required)) {
      if (data[f.key] == null || '${data[f.key]}'.trim().isEmpty) throw FirebaseDataException('${f.label} wajib diisi.');
    }
    final appUser = await currentAppUser();
    final table = resourceTable(config.key);
    if (id == null) {
      String? source;
      for (final key in config.titleKeys) { if (textOrNull(data[key]) != null) { source = '${data[key]}'; break; } }
      if (source != null) data['slug'] = '${slugify(source)}-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
      if (truthy(data['dipublikasikan']) && textOrNull(data['tanggal_publikasi']) == null) data['tanggal_publikasi'] = dbNow();
      data['created_by'] = appUser?.id ?? 0;
      data['updated_by'] = appUser?.id ?? 0;
      final newId = await createNumeric(table, data);
      return {'message':'${config.label} berhasil ditambahkan.','id':newId};
    }
    if (truthy(data['dipublikasikan']) && textOrNull(data['tanggal_publikasi']) == null) data['tanggal_publikasi'] = dbNow();
    data['updated_by'] = appUser?.id ?? 0;
    await updateById(table,id,data);
    return {'message':'${config.label} berhasil diperbarui.','id':id};
  }

  Future<Map<String,dynamic>> removeResource(ResourceConfig config, dynamic id) async {
    await deleteById(resourceTable(config.key), id);
    return {'message':'${config.label} berhasil dihapus.'};
  }

  // ---------- Public content ----------
  Future<List<Map<String,dynamic>>> _publicNewsRows() async {
    final rows = await queryByChild('berita','dipublikasikan',1);
    final cats = {for (final x in (await all('master_kategori_berita')).where((x)=>truthy(x['aktif']))) '${x['id']}':'${x['nama_kategori'] ?? ''}'};
    final out = rows.where(published).where((r)=>cats.containsKey('${r['kategori_berita_id']}')).map((r)=>{...r,'nama_kategori':cats['${r['kategori_berita_id']}']}).toList();
    out.sort((a,b)=> (truthy(b['headline'])?1:0).compareTo(truthy(a['headline'])?1:0) != 0 ? (truthy(b['headline'])?1:0).compareTo(truthy(a['headline'])?1:0) : toTime(b['tanggal_publikasi']).compareTo(toTime(a['tanggal_publikasi'])));
    return out;
  }

  Future<List<Map<String,dynamic>>> _publicEventRows() async {
    final rows = await queryByChild('acara','dipublikasikan',1);
    final cats = {for (final x in (await all('master_kategori_acara')).where((x)=>truthy(x['aktif']))) '${x['id']}':'${x['nama_kategori'] ?? ''}'};
    final out = rows.where(published).where((r)=>'${r['status_acara']}'!='Dibatalkan' && cats.containsKey('${r['kategori_acara_id']}')).map((r)=>{...r,'nama_kategori':cats['${r['kategori_acara_id']}']}).toList();
    out.sort((a,b)=>toTime(a['tanggal_mulai']).compareTo(toTime(b['tanggal_mulai'])));
    return out;
  }

  Future<Map<String,dynamic>> publicContent(String type, {int page=1, int pageSize=12, String? slug}) async {
    final rows = type == 'news' ? await _publicNewsRows() : await _publicEventRows();
    if (slug != null && slug.trim().isNotEmpty) {
      for (final row in rows) { if ('${row['slug']}' == slug) return row; }
      throw const FirebaseDataException('Data tidak ditemukan.');
    }
    final safePage = max(1,page); final safeSize = min(24,max(1,pageSize)); final offset=(safePage-1)*safeSize;
    return {'items':rows.skip(offset).take(safeSize).toList(),'total':rows.length,'page':safePage,'pageSize':safeSize,'totalPages':max(1,(rows.length/safeSize).ceil())};
  }

  // ---------- Tourism ----------
  Future<List<Map<String,dynamic>>> _tourismRows(String kind) async {
    if (kind == 'tempat-wisata') {
      final cats={for(final x in (await all('master_kategori_wisata')).where((x)=>truthy(x['aktif']))) '${x['id']}':'${x['nama_kategori'] ?? ''}'};
      final rows=(await queryByChild('tempat_wisata','dipublikasikan',1)).where(published).where((r)=>cats.containsKey('${r['kategori_wisata_id']}')).map((r)=>{
        'id':r['id'],'slug':r['slug'],'title':r['nama_tempat'],'category':cats['${r['kategori_wisata_id']}'],'summary':r['deskripsi_singkat'],'description':r['deskripsi'],'image':r['foto_utama'],'address':r['alamat'],'subtitle':r['nama_pengelola'],'badge':r['waktu_kunjungan_terbaik'],'price_from':r['harga_tiket_domestik_dewasa'],'price_to':r['harga_tiket_mancanegara'],'detail_primary':r['daya_tarik_utama'],'detail_secondary':r['akses_transportasi'],'detail_tertiary':r['informasi_keselamatan'],'latitude':r['latitude'],'longitude':r['longitude'],'published_at':r['tanggal_publikasi'],'unggulan':r['unggulan']??0,'urutan_tampil':r['urutan_tampil']??0,
      }).toList();
      _sortTourism(rows); return rows;
    }
    if (kind == 'kuliner') {
      final cats={for(final x in (await all('master_kategori_kuliner')).where((x)=>truthy(x['aktif']))) '${x['id']}':'${x['nama_kategori'] ?? ''}'};
      final rows=(await queryByChild('kuliner','dipublikasikan',1)).where(published).where((r)=>cats.containsKey('${r['kategori_kuliner_id']}')).map((r)=>{
        'id':r['id'],'slug':r['slug'],'title':r['nama_usaha'],'category':cats['${r['kategori_kuliner_id']}'],'summary':r['deskripsi_singkat'],'description':r['deskripsi'],'image':r['foto_utama'],'address':r['alamat'],'subtitle':r['nama_pemilik'],'badge':r['status_halal'],'price_from':r['harga_mulai'],'price_to':r['harga_sampai'],'detail_primary':r['cita_rasa_khas'],'detail_secondary':r['menu_unggulan'],'detail_tertiary':r['metode_pembayaran'],'latitude':r['latitude'],'longitude':r['longitude'],'published_at':r['tanggal_publikasi'],'unggulan':r['unggulan']??0,'urutan_tampil':r['urutan_tampil']??0,
        '_raw':r,
      }).toList();
      _sortTourism(rows); return rows;
    }
    if (kind == 'hotel') {
      final cats={for(final x in (await all('master_jenis_hotel')).where((x)=>truthy(x['aktif']))) '${x['id']}':'${x['nama_jenis'] ?? ''}'};
      final rows=(await queryByChild('hotel','dipublikasikan',1)).where(published).where((r)=>cats.containsKey('${r['jenis_hotel_id']}')).map((r)=>{
        'id':r['id'],'slug':r['slug'],'title':r['nama_hotel'],'category':cats['${r['jenis_hotel_id']}'],'summary':r['deskripsi_singkat'],'description':r['deskripsi'],'image':r['foto_utama'],'address':r['alamat'],'subtitle':r['nama_pengelola'],'badge':r['klasifikasi_bintang']==null?null:'${r['klasifikasi_bintang']} bintang','price_from':r['harga_mulai'],'price_to':r['harga_sampai'],'detail_primary':r['informasi_reservasi'],'detail_secondary':r['aksesibilitas'],'detail_tertiary':r['kebijakan_hotel'],'latitude':r['latitude'],'longitude':r['longitude'],'published_at':r['tanggal_publikasi'],'unggulan':r['unggulan']??0,'urutan_tampil':r['urutan_tampil']??0,
        '_raw':r,
      }).toList();
      _sortTourism(rows); return rows;
    }
    final locations=await all('public_satwa_locations');
    final rows=(await queryByChild('satwa_endemik','dipublikasikan',1)).where(published).map((r){
      final locs=locations.where((x)=>'${x['satwa_endemik_id']}'=='${r['id']}' && truthy(x['aktif']) && '${x['tingkat_sensitivitas']}'!='Rahasia').toList();
      final lats=locs.map((x)=>numberOrNull(x['latitude_publik'])).whereType<double>().toList();
      final lons=locs.map((x)=>numberOrNull(x['longitude_publik'])).whereType<double>().toList();
      return {'id':r['id'],'slug':r['slug'],'title':r['nama_umum'],'category':r['status_endemisitas'],'summary':r['deskripsi_singkat'],'description':r['deskripsi'],'image':r['foto_utama'],'address':r['wilayah_endemik'],'subtitle':r['nama_ilmiah'],'badge':r['status_perlindungan_indonesia'],'price_from':null,'price_to':null,'detail_primary':r['habitat'],'detail_secondary':r['persebaran'],'detail_tertiary':r['fakta_unik'],'latitude':lats.isEmpty?null:lats.reduce((a,b)=>a+b)/lats.length,'longitude':lons.isEmpty?null:lons.reduce((a,b)=>a+b)/lons.length,'published_at':r['tanggal_publikasi'],'unggulan':r['unggulan']??0,'urutan_tampil':r['urutan_tampil']??0,'_raw':r,'_locations':locs};
    }).toList();
    _sortTourism(rows); return rows;
  }

  void _sortTourism(List<Map<String,dynamic>> rows) {
    rows.sort((a,b){
      final featured=(num.tryParse('${b['unggulan']??0}') ?? 0).compareTo(num.tryParse('${a['unggulan']??0}') ?? 0); if(featured!=0)return featured;
      final order=(num.tryParse('${a['urutan_tampil']??0}') ?? 0).compareTo(num.tryParse('${b['urutan_tampil']??0}') ?? 0); if(order!=0)return order;
      return toTime(b['published_at']).compareTo(toTime(a['published_at']));
    });
  }

  Future<Map<String,dynamic>> tourism(String kind, {int page=1,int pageSize=12,String? slug}) async {
    final rows=await _tourismRows(kind);
    if(slug!=null&&slug.isNotEmpty){for(final row in rows){if('${row['slug']}'==slug)return row;}throw const FirebaseDataException('Data tidak ditemukan.');}
    final safePage=max(1,page), safeSize=min(24,max(1,pageSize)), offset=(safePage-1)*safeSize;
    return {'items':rows.skip(offset).take(safeSize).map((x){final y={...x};y.remove('_raw');y.remove('_locations');return y;}).toList(),'total':rows.length,'page':safePage,'pageSize':safeSize,'totalPages':max(1,(rows.length/safeSize).ceil())};
  }

  Future<List<Map<String,dynamic>>> detectionLocationOptions() async {
    final out=<Map<String,dynamic>>[];
    for(final kind in const ['tempat-wisata','kuliner','hotel','satwa-endemik']){
      final rows=await _tourismRows(kind);
      for(final r in rows){out.add({...r,'type':kind});}
    }
    return out;
  }

  // ---------- Directory and subsectors ----------
  Future<Map<String, Map<String,String>>> _directoryMaps() async {
    final sub={for(final x in await all('master_subsektor_ekraf')) '${x['id']}':'${x['nama_subsektor']??''}'};
    final kec={for(final x in await all('master_kecamatan')) '${x['id']}':'${x['nama_kecamatan']??''}'};
    final kel={for(final x in await all('master_kelurahan')) '${x['id']}':'${x['nama_kelurahan']??''}'};
    return {'sub':sub,'kec':kec,'kel':kel};
  }


  String? _publicDirectoryImage(String type, dynamic id, dynamic source) {
    final original = textOrNull(source);
    if (original == null) return null;
    if (!AppConfig.isSubmissionR2Reference(original)) return original;
    final publicUrl = AppConfig.publicDirectoryImageUrl(type, id);
    return publicUrl.isEmpty ? original : publicUrl;
  }

  Future<List<Map<String,dynamic>>> _buildDirectoryTypeFromPrivate(String type) async {
    final maps=await _directoryMaps();
    String? loc(dynamic kel,dynamic kec,dynamic address){final parts=<String>[];if(maps['kel']!['$kel']?.isNotEmpty==true)parts.add(maps['kel']!['$kel']!);if(maps['kec']!['$kec']?.isNotEmpty==true)parts.add(maps['kec']!['$kec']!);return parts.isNotEmpty?parts.join(', '):textOrNull(address);}
    if(type=='ekraf'){
      final rows=(await all('pengajuan_ekraf')).where((r)=>'${r['status']}'=='Disetujui').map((r)=>{'id':r['id'],'type':'ekraf','title':textOrNull(r['nama_merek'])??textOrNull(r['nama_usaha'])??r['nama_lengkap']??'Pelaku Ekraf','subtitle':r['nama_lengkap'],'category':maps['sub']!['${r['subsektor_id']}'],'subsektor_id':r['subsektor_id'],'kecamatan_id':r['kecamatan_usaha_id'],'location':loc(r['kelurahan_usaha_id'],r['kecamatan_usaha_id'],r['alamat_usaha']),'description':textOrNull(r['deskripsi_usaha'])??textOrNull(r['produk_jasa']),'image':_publicDirectoryImage('ekraf',r['id'],textOrNull(r['file_logo_usaha'])??textOrNull(r['file_foto_dokumentasi'])??textOrNull(r['file_foto_diri'])),'unggulan':r['unggulan']??0,'registration_number':r['no_registrasi'],'address':r['alamat_usaha'],'latitude':r['latitude'],'longitude':r['longitude'],'updated_at':r['updated_at'],'year_started':r['tahun_mulai_usaha']??r['tahun_berdiri'],'employee_count':r['jumlah_tenaga_kerja'],'products_services':r['produk_jasa'],'vision':r['visi_usaha'],'mission':r['misi_usaha'],'achievements':r['prestasi'],'trainings':r['pelatihan'],'exhibitions':r['pameran'],'social_media':r['media_sosial'],'website':r['website'],'shopee':r['link_shopee'],'role':null,'workplace':null,'workplace_address':null,'start_month':null,'start_year':null,'organization_kind':null,'legal_status':null,'legal_number':null,'chairman':null,'vision_mission':null}).toList();
      rows.sort((a,b)=>(num.tryParse('${b['unggulan']??0}') ?? 0).compareTo(num.tryParse('${a['unggulan']??0}') ?? 0));return rows;
    }
    if(type=='sdm'){
      final rows=(await all('pengajuan_sdm_pariwisata')).where((r)=>'${r['status_pengajuan']}'=='Disetujui'&&truthy(r['persetujuan_publikasi'])).map((r)=>{'id':r['id'],'type':'sdm','title':r['nama_lengkap']??'SDM Pariwisata','subtitle':r['jabatan'],'category':'SDM Pariwisata','kecamatan_id':r['kecamatan_id'],'location':r['tempat_bertugas'],'description':r['tempat_bertugas'],'image':_publicDirectoryImage('sdm',r['id'],r['file_foto_diri']),'unggulan':0,'registration_number':r['no_registrasi'],'address':r['alamat_bertugas'],'updated_at':r['updated_at'],'role':r['jabatan'],'workplace':r['tempat_bertugas'],'workplace_address':r['alamat_bertugas'],'start_month':r['bulan_mulai_bertugas'],'start_year':r['tahun_mulai_bertugas']}).toList();return rows;
    }
    final rows=(await all('pengajuan_komunitas_asosiasi')).where((r)=>'${r['status_pengajuan']}'=='Disetujui'&&truthy(r['persetujuan_publikasi'])).map((r)=>{'id':r['id'],'type':'komunitas','title':r['nama_organisasi']??'Komunitas','subtitle':r['kategori'],'category':maps['sub']!['${r['subsektor_id']}']??r['kategori'],'subsektor_id':r['subsektor_id'],'kecamatan_id':r['kecamatan_id'],'location':loc(r['kelurahan_id'],r['kecamatan_id'],r['alamat']),'description':r['rincian'],'image':_publicDirectoryImage('komunitas',r['id'],textOrNull(r['file_logo_organisasi'])??textOrNull(r['file_foto_dokumentasi'])),'unggulan':0,'registration_number':r['no_registrasi'],'address':r['alamat'],'latitude':r['latitude'],'longitude':r['longitude'],'updated_at':r['updated_at'],'organization_kind':r['kategori'],'legal_status':r['status_badan_hukum'],'legal_number':r['nomor_akta'],'chairman':r['nama_ketua'],'vision_mission':r['visi_misi']}).toList();return rows;
  }


  Future<List<Map<String,dynamic>>> _directoryType(String type) async {
    final rawRows = await all('public_directory/$type');
    final rows = rawRows.map((row) {
      final item = Map<String,dynamic>.from(row);
      final source = item['image'];
      if (source != null) {
        item['image'] = _publicDirectoryImage(type, item['id'], source);
      }
      return item;
    }).toList();
    rows.sort((a,b)=>(num.tryParse('${b['unggulan']??0}')??0).compareTo(num.tryParse('${a['unggulan']??0}')??0));
    return rows;
  }

  Future<void> syncPublicDirectoryMirrors({List<String> types=const ['ekraf','sdm','komunitas']}) async {
    final user=await currentAppUser();
    if(user==null||!['pengguna','admin'].contains(user.role))return;
    for(final type in types){
      final rows=await _buildDirectoryTypeFromPrivate(type);
      final payload=<String,dynamic>{};
      for(final row in rows){payload['${row['id']}']=_clean(row);}
      await db.ref('public_directory/$type').set(payload);
    }
  }

  Future<void> syncPublicSatwaLocations() async {
    final user=await currentAppUser();if(user==null||!['pengguna','admin'].contains(user.role))return;
    final rows=(await all('satwa_endemik_lokasi')).where((x)=>truthy(x['aktif'])&&'${x['tingkat_sensitivitas']}'!='Rahasia');
    final payload=<String,dynamic>{};
    for(final r in rows){payload['${r['id']}']={'id':r['id'],'satwa_endemik_id':r['satwa_endemik_id'],'nama_lokasi':r['nama_lokasi'],'latitude_publik':r['latitude_publik'],'longitude_publik':r['longitude_publik'],'aktif':1};}
    await db.ref('public_satwa_locations').set(payload);
  }

  Future<List<Map<String,dynamic>>> directory({String? type,String query='',bool featuredOnly=false,int limit=40}) async {
    final types=type==null||type.isEmpty?const ['ekraf','sdm','komunitas']:[type];
    final rows=<Map<String,dynamic>>[];for(final t in types){if(featuredOnly&&t!='ekraf')continue;rows.addAll(await _directoryType(t));}
    final q=query.trim().toLowerCase();
    final filtered=rows.where((x)=>(!featuredOnly||truthy(x['unggulan']))&&(q.isEmpty||['title','subtitle','category','location','description','products_services'].any((k)=>'${x[k]??''}'.toLowerCase().contains(q)))).toList();
    filtered.sort((a,b)=>(num.tryParse('${b['unggulan']??0}') ?? 0).compareTo(num.tryParse('${a['unggulan']??0}') ?? 0));return filtered.take(limit).toList();
  }

  Future<Map<String,dynamic>> directoryDetail(String type,dynamic id) async {final rows=await _directoryType(type);final idx=rows.indexWhere((x)=>'${x['id']}'=='$id');if(idx<0)throw const FirebaseDataException('Profil tidak ditemukan.');final related=rows.where((x)=>'${x['id']}'!='$id').take(3).toList();return {'item':rows[idx],'related':related};}

  Future<List<Map<String,dynamic>>> publicSubsectors() async {
    final subs=(await all('master_subsektor_ekraf')).where((x)=>truthy(x['aktif'])).toList();final ekraf=await _directoryType('ekraf');
    return subs.map((r)=>{...r,'pelaku_count':ekraf.where((p)=>'${p['subsektor_id']}'=='${r['id']}').length}).toList()..sort((a,b)=>int.tryParse('${a['id']}')!.compareTo(int.tryParse('${b['id']}')!));
  }

  Future<Map<String,dynamic>> publicSubsector(dynamic id,{int page=1,int pageSize=9}) async {
    final subs=await publicSubsectors();final matches=subs.where((x)=>'${x['id']}'=='$id');final sub=matches.isEmpty?null:matches.first;if(sub==null)throw const FirebaseDataException('Subsektor tidak ditemukan.');
    final rows=(await _directoryType('ekraf')).where((x)=>'${x['category']}'=='${sub['nama_subsektor']}').toList();final safe=max(1,page),size=min(24,max(1,pageSize)),offset=(safe-1)*size;
    return {'subsector':sub,'items':rows.skip(offset).take(size).toList(),'total':rows.length,'page':safe,'perPage':size,'totalPages':max(1,(rows.length/size).ceil())};
  }

  Future<Map<String,dynamic>> ekrafStatistics() async {
    final approved=await _directoryType('ekraf');
    final kec=(await all('master_kecamatan')).where((x)=>truthy(x['aktif'])).map((k)=>{'id':k['id'],'label':k['nama_kecamatan'],'total':approved.where((p)=>'${p['kecamatan_id']}'=='${k['id']}').length}).toList()..sort((a,b)=>(b['total'] as int).compareTo(a['total'] as int));
    final sub=(await all('master_subsektor_ekraf')).where((x)=>truthy(x['aktif'])).map((s)=>{'id':s['id'],'label':s['nama_subsektor'],'total':approved.where((p)=>'${p['subsektor_id']}'=='${s['id']}').length}).toList()..sort((a,b)=>(b['total'] as int).compareTo(a['total'] as int));
    return {'total':approved.length,'kecamatan':kec,'subsektor':sub};
  }

  // ---------- Detection reports ----------
  Future<Map<String,dynamic>> createDetectionReport({required String namaPelapor,required String lokasiId,required String lokasiJenis,required String lokasiNama,required double latitude,required double longitude,String? catatan,required File image,String? deteksiUtama,double? confidence,List<Map<String,dynamic>> detections=const []}) async {
    if(namaPelapor.trim().isEmpty)throw const FirebaseDataException('Nama pelapor wajib diisi.');
    late final R2UploadReference uploadedImage;
    try {
      uploadedImage=await SecureWebService.instance.uploadImageToR2Detailed(image,'deteksi');
    } on SecureWebServiceException catch(e) {
      throw FirebaseDataException(e.message);
    }
    final imageUrl=uploadedImage.url;

    final grouped=<String,Map<String,dynamic>>{};
    for(final detection in detections){
      final label='${detection['label']??''}'.trim();
      if(label.isEmpty)continue;
      final score=double.tryParse('${detection['confidence']??0}')??0;
      final current=grouped[label]??<String,dynamic>{'label':label,'count':0,'max_confidence':0.0,'confidence_sum':0.0};
      current['count']=(int.tryParse('${current['count']??0}')??0)+1;
      current['max_confidence']=max(double.tryParse('${current['max_confidence']??0}')??0,score);
      current['confidence_sum']=(double.tryParse('${current['confidence_sum']??0}')??0)+score;
      grouped[label]=current;
    }
    final detectionTypes=grouped.values.map((item){
      final count=int.tryParse('${item['count']??0}')??0;
      final sum=double.tryParse('${item['confidence_sum']??0}')??0;
      return <String,dynamic>{
        'label':item['label'],
        'count':count,
        'max_confidence':item['max_confidence'],
        'avg_confidence':count>0?sum/count:0.0,
      };
    }).toList()..sort((a,b)=>(int.tryParse('${b['count']}')??0).compareTo(int.tryParse('${a['count']}')??0));

    final id=await createNumeric('laporan_deteksi',{
      'nama_pelapor':namaPelapor.trim(),
      'lokasi_id':lokasiId,
      'lokasi_jenis':lokasiJenis,
      'lokasi_nama':lokasiNama,
      'latitude':latitude,
      'longitude':longitude,
      'catatan':textOrNull(catatan),
      'image_url':imageUrl,
      'image_key':uploadedImage.key.isEmpty?null:uploadedImage.key,
      'image_kind':'hasil_deteksi',
      'deteksi_utama':textOrNull(deteksiUtama),
      'confidence':confidence==null?null:confidence.clamp(0,1),
      'jumlah_objek':detections.length,
      'deteksi_jenis':detectionTypes,
      'detections':detections,
      'status':'baru',
      'source':'flutter-firebase-r2',
      'reporter_uid':auth.currentUser?.uid,
    });
    return {'message':'Laporan deteksi berhasil dikirim.','data':{'id':id,'jumlah_objek':detections.length,'jumlah_jenis':detectionTypes.length}};
  }

  Future<Map<String,dynamic>> detectionReports({int limit=1000}) async {final rows=await all('laporan_deteksi');rows.sort((a,b)=>toTime(b['created_at']).compareTo(toTime(a['created_at'])));return {'items':rows.take(limit).toList(),'total':rows.length};}

  Future<Map<String,dynamic>> deleteDetectionReport(dynamic id) async {
    final user=await currentAppUser();
    if(user==null||!['pengguna','admin'].contains(user.role))throw const FirebaseDataException('Akses ditolak.');
    try{return await SecureWebService.instance.deleteDetectionWithImage(id);}
    on SecureWebServiceException catch(e){throw FirebaseDataException(e.message);}
  }

  // ---------- Dashboard ----------
  Future<Map<String,dynamic>> dashboardSummary() async {
    await syncPublicDirectoryMirrors();
    await syncPublicSatwaLocations();
    final e=await all('pengajuan_ekraf'),s=await all('pengajuan_sdm_pariwisata'),k=await all('pengajuan_komunitas_asosiasi'),b=await all('berita'),a=await all('acara');
    final pending=<Map<String,dynamic>>[];
    for(final r in e.where((x)=>['Menunggu','Perlu Perbaikan'].contains('${x['status']??'Menunggu'}'))){pending.add({'id':r['id'],'jenis':'ekraf','no_registrasi':r['no_registrasi'],'nama':r['nama_usaha']??r['nama_lengkap'],'detail':r['nama_lengkap'],'status':r['status']??'Menunggu','created_at':r['created_at']});}
    for(final r in s.where((x)=>['Menunggu','Perlu Perbaikan'].contains('${x['status_pengajuan']??'Menunggu'}'))){pending.add({'id':r['id'],'jenis':'sdm','no_registrasi':r['no_registrasi'],'nama':r['nama_lengkap'],'detail':r['tempat_bertugas'],'status':r['status_pengajuan']??'Menunggu','created_at':r['created_at']});}
    for(final r in k.where((x)=>['Menunggu','Perlu Perbaikan'].contains('${x['status_pengajuan']??'Menunggu'}'))){pending.add({'id':r['id'],'jenis':'komunitas','no_registrasi':r['no_registrasi'],'nama':r['nama_organisasi'],'detail':r['kategori'],'status':r['status_pengajuan']??'Menunggu','created_at':r['created_at']});}
    pending.sort((x,y)=>toTime(y['created_at']).compareTo(toTime(x['created_at'])));
    String st(String type, Map<String,dynamic> row) => type=='ekraf' ? '${row['status'] ?? 'Menunggu'}' : '${row['status_pengajuan'] ?? 'Menunggu'}';
    final allSubmissions=<MapEntry<String,Map<String,dynamic>>>[
      ...e.map((x)=>MapEntry('ekraf',x)),
      ...s.map((x)=>MapEntry('sdm',x)),
      ...k.map((x)=>MapEntry('komunitas',x)),
    ];
    final approved=allSubmissions.where((x)=>st(x.key,x.value)=='Disetujui').length;
    final rejected=allSubmissions.where((x)=>st(x.key,x.value)=='Ditolak').length;
    return {
      'total':allSubmissions.length,
      'menunggu':pending.length,
      'disetujui':approved,
      'ditolak':rejected,
      'ekraf':e.length,'sdm':s.length,'komunitas':k.length,
      'berita':b.length,'acara':a.length,'recent':pending.take(8).toList(),'pending':pending.length,
    };
  }

  // ---------- Applicant submissions ----------
  String submissionTable(String type)=>const {'ekraf':'pengajuan_ekraf','sdm':'pengajuan_sdm_pariwisata','komunitas':'pengajuan_komunitas_asosiasi'}[type]??type;
  String submissionStatus(String type,Map<String,dynamic> row)=>'${type=='ekraf'?row['status']??'Menunggu':row['status_pengajuan']??'Menunggu'}';
  bool canApplicantEdit(String status)=>['Menunggu','Perlu Perbaikan','Ditolak'].contains(status);

  Future<Map<String,dynamic>> applicantSummary() async {
    final user=await currentAppUser();if(user==null)throw const FirebaseDataException('Silakan masuk sebagai pengaju.');final uid=auth.currentUser!.uid;
    final items=<Map<String,dynamic>>[];
    for(final type in const ['ekraf','sdm','komunitas']){for(final r in await queryByChild(submissionTable(type),'created_by_uid',uid)){final status=submissionStatus(type,r);items.add({...r,'type':type,'typeLabel':type=='ekraf'?'Pelaku Ekraf':type=='sdm'?'SDM Pariwisata':'Komunitas','title':type=='ekraf'?(r['nama_usaha']??r['nama_lengkap']):type=='sdm'?(r['tempat_bertugas']??r['nama_lengkap']):r['nama_organisasi'],'status':status,'canEdit':canApplicantEdit(status)});}}
    items.sort((a,b)=>toTime(b['created_at']).compareTo(toTime(a['created_at'])));final approved=items.where((x)=>'${x['status']}'=='Disetujui').length;final pending=items.where((x)=>['Menunggu','Perlu Perbaikan'].contains('${x['status']}')).length;return {'items':items,'total':items.length,'approved':approved,'pending':pending};
  }

  Future<Map<String,dynamic>> applicantSubmission(String type,dynamic id) async {final user=await currentAppUser();if(user==null)throw const FirebaseDataException('Sesi pengaju tidak valid.');final row=await byId(submissionTable(type),id);if(row==null)throw const FirebaseDataException('Pengajuan tidak ditemukan.');final uid=auth.currentUser!.uid;if('${row['created_by_uid']??''}'!=uid && !(user.id>0&&'${row['created_by']}'=='${user.id}'))throw const FirebaseDataException('Pengajuan bukan milik akun ini.');final status=submissionStatus(type,row);return {...row,'status_label':status,'can_edit':canApplicantEdit(status)};}

  String registration(String type){final prefix=type=='ekraf'?'EKR':type=='sdm'?'SDM':'KOM';final stamp=DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();return '$prefix-${DateTime.now().year}-${stamp.substring(max(0,stamp.length-8))}';}

  Future<Map<String,dynamic>> saveApplicantSubmission(String type,Map<String,dynamic> values,Map<String,File> files,{dynamic id}) async {
    final user=await currentAppUser();if(user==null)throw const FirebaseDataException('Sesi pengaju tidak valid.');final table=submissionTable(type);final uid=auth.currentUser!.uid;Map<String,dynamic>? existing;if(id!=null)existing=await applicantSubmission(type,id);
    final data=<String,dynamic>{...values};
    for(final e in files.entries){data[e.key]=await uploadFile(e.value,'submissions/$type/${e.key}',filename:e.value.uri.pathSegments.last);}
    data['created_by_uid']=uid;data['updated_by_uid']=uid;data['updated_by']=user.id;
    if(id==null){data['no_registrasi']=registration(type);data['created_by']=user.id;data[type=='ekraf'?'status':'status_pengajuan']='Menunggu';final newId=await createNumeric(table,data);return {'message':'Pengajuan berhasil dikirim.','data':{'id':newId,'no_registrasi':data['no_registrasi']}};}
    final status=existing==null?'':submissionStatus(type,existing);if(!canApplicantEdit(status))throw const FirebaseDataException('Pengajuan yang sudah disetujui tidak dapat diubah.');
    data[type=='ekraf'?'status':'status_pengajuan']='Menunggu';data['catatan_verifikasi']=null;data['diverifikasi_oleh']=null;data['tanggal_verifikasi']=null;if(type!='ekraf'){data['alasan_penolakan']=null;data['dipublikasikan']=0;data['tanggal_publikasi']=null;}
    await updateById(table,id,data);return {'message':'Perubahan pengajuan berhasil disimpan dan dikirim kembali untuk verifikasi.','data':{'id':id,'status':'Menunggu'}};
  }

  Future<List<Map<String,dynamic>>> staffSubmissions(String type) async {
    final rows=await all(submissionTable(type));final look=await publicLookups();
    String? find(String key,dynamic id){for(final o in look[key]??const[]){if('${o['value']}'=='$id')return '${o['label']}';}return null;}
    for(final r in rows){r['status_label']=submissionStatus(type,r);if(type!='sdm')r['subsektor_label']=find('subsektor',r['subsektor_id']);r['kecamatan_label']=find('kecamatan',r['kecamatan_id']);}
    rows.sort((a,b)=>toTime(b['created_at']).compareTo(toTime(a['created_at'])));return rows;
  }

  Future<Map<String,dynamic>> deleteStaffSubmission(String type,dynamic id) async {
    final user=await currentAppUser();
    if(user==null||!['pengguna','admin'].contains(user.role))throw const FirebaseDataException('Akses ditolak.');
    try{
      final result=await SecureWebService.instance.deleteSubmissionWithFiles(type,id);
      await syncPublicDirectoryMirrors(types:[type]);
      return result;
    } on SecureWebServiceException catch(e){throw FirebaseDataException(e.message);}
  }

  Future<Map<String,dynamic>> verifySubmission(String type,dynamic id,String action,{String note='',int? unggulan}) async {
    final user=await currentAppUser();if(user==null||!['pengguna','admin'].contains(user.role))throw const FirebaseDataException('Akses ditolak.');final table=submissionTable(type);final row=await byId(table,id);if(row==null)throw const FirebaseDataException('Pengajuan tidak ditemukan.');
    if(action=='feature'){if(type!='ekraf'||'${row['status']}'!='Disetujui')throw const FirebaseDataException('Hanya Pelaku Ekraf disetujui yang dapat dijadikan unggulan.');await updateById(table,id,{'unggulan':unggulan==1?1:0,'updated_by':user.id});await syncPublicDirectoryMirrors(types:[type]);return {'message':unggulan==1?'Pelaku Ekraf ditandai sebagai unggulan.':'Status unggulan dihapus.'};}
    if(action=='reject'&&note.trim().isEmpty)throw const FirebaseDataException('Alasan penolakan wajib diisi.');final status=action=='approve'?'Disetujui':'Ditolak';final patch=<String,dynamic>{'catatan_verifikasi':textOrNull(note),'diverifikasi_oleh':user.id,'tanggal_verifikasi':dbNow(),'updated_by':user.id};
    if(type=='ekraf'){patch['status']=status;patch['unggulan']=status=='Disetujui'?(row['unggulan']??0):0;}else{patch['status_pengajuan']=status;patch['alasan_penolakan']=action=='reject'?note:null;final publish=status=='Disetujui'&&truthy(row['persetujuan_publikasi']);patch['dipublikasikan']=publish?1:0;patch['tanggal_publikasi']=publish?(row['tanggal_publikasi']??dbNow()):null;}
    if(type=='komunitas'&&action=='approve'&&row['master_komunitas_id']==null){patch['master_komunitas_id']=await createNumeric('master_komunitas',{'nama_komunitas':row['nama_organisasi']??'Komunitas','ketua':row['nama_ketua'],'no_hp':row['no_hp_ketua'],'email':row['email'],'alamat':row['alamat'],'keterangan':row['rincian'],'aktif':1});}
    await updateById(table,id,patch);await syncPublicDirectoryMirrors(types:[type]);return {'message':action=='approve'?'Pengajuan berhasil disetujui.':'Pengajuan berhasil ditolak.'};
  }

  // ---------- Account and admin users ----------
  Future<Map<String,dynamic>> account() async {
    final u=await currentAppUser();
    if(u==null)throw const FirebaseDataException('Sesi tidak valid.');
    return {'id':u.id,'role':u.role,'name':u.name,'email':u.email,'phone':u.phone,'avatar_url':u.avatarUrl};
  }

  Future<Map<String,dynamic>> updateAccount({required String name,required String phone,String currentPassword='',String newPassword=''}) async {
    final u=await currentAppUser();
    if(u==null||u.role!='pengguna')throw const FirebaseDataException('Sesi petugas tidak valid.');
    try {
      final result=await SecureWebService.instance.updateAccount(name:name,phone:phone,currentPassword:currentPassword,newPassword:newPassword);
      final refreshed=await currentAppUser();
      if(refreshed!=null)await MobileSessionStore.instance.updateUser(refreshed);
      return result;
    } on SecureWebServiceException catch(e){throw FirebaseDataException(e.message);}
  }

  Future<List<Map<String,dynamic>>> adminUsers() async {
    final current=await currentAppUser();
    if(current?.role!='admin')throw const FirebaseDataException('Akses ditolak.');
    try{return await SecureWebService.instance.adminUsers();}
    on SecureWebServiceException catch(e){throw FirebaseDataException(e.message);}
  }

  Future<Map<String,dynamic>> createStaffUser({required String name,required String email,required String phone,required String password,required String status}) async {
    final current=await currentAppUser();
    if(current?.role!='admin')throw const FirebaseDataException('Hanya Admin yang dapat membuat akun petugas.');
    try{return await SecureWebService.instance.createStaff(name:name,email:email,phone:phone,password:password,status:status);}
    on SecureWebServiceException catch(e){throw FirebaseDataException(e.message);}
  }

  Future<Map<String,dynamic>> updateStaffProfile(Map<String,dynamic> item,{required String name,required String email,required String phone,required String status,String password=''}) async {
    final current=await currentAppUser();
    if(current?.role!='admin')throw const FirebaseDataException('Akses ditolak.');
    final id=int.tryParse('${item['id']??0}')??0;
    if(id<=0)throw const FirebaseDataException('ID pengguna tidak valid.');
    try{return await SecureWebService.instance.updateStaff(id:id,name:name,email:email,phone:phone,status:status,password:password);}
    on SecureWebServiceException catch(e){throw FirebaseDataException(e.message);}
  }

  Future<Map<String,dynamic>> disableStaffProfile(Map<String,dynamic> item) async {
    final current=await currentAppUser();
    if(current?.role!='admin')throw const FirebaseDataException('Akses ditolak.');
    final id=int.tryParse('${item['id']??0}')??0;
    if(id<=0)throw const FirebaseDataException('ID pengguna tidak valid.');
    try{return await SecureWebService.instance.updateStaff(
      id:id,
      name:'${item['name']??''}',
      email:'${item['email']??''}',
      phone:'${item['phone']??''}',
      status:'inactive',
    );}
    on SecureWebServiceException catch(e){throw FirebaseDataException(e.message);}
  }

  // ---------- Guest/staff chat (Firebase direct, isolated from web chat schema) ----------
  String _chatUid(){final uid=auth.currentUser?.uid;if(uid==null||uid.isEmpty)throw const FirebaseDataException('Sesi chat belum siap.');return uid;}

  Future<Map<String,dynamic>> _guestConversation({bool create=false}) async {
    final uid=_chatUid();final ref=db.ref('mobile_chat_conversations/$uid');final snap=await ref.get();
    if(snap.exists&&snap.value is Map){final row=Map<String,dynamic>.from(snap.value as Map);row['id']=uid;return row;}
    if(!create)throw const FirebaseDataException('Percakapan belum ada.');
    final row={'id':uid,'guest_owner_uid':uid,'guest_name':'Pengunjung','status':'open','last_message_at':dbNow(),'created_at':dbNow(),'updated_at':dbNow()};
    await ref.set(row);return Map<String,dynamic>.from(row);
  }

  Future<List<Map<String,dynamic>>> guestMessages(String guestId) async {final uid=_chatUid();if(guestId!=uid)throw const FirebaseDataException('Sesi chat tidak sesuai.');try{await _guestConversation();}catch(_){return [];}final rows=await all('mobile_chat_messages/$uid');rows.sort((a,b)=>toTime(a['created_at']).compareTo(toTime(b['created_at'])));return rows;}
  Future<void> sendGuestMessage(String guestId,String message) async {final uid=_chatUid();if(guestId!=uid)throw const FirebaseDataException('Sesi chat tidak sesuai.');await _guestConversation(create:true);await createNumeric('mobile_chat_messages/$uid',{'conversation_id':uid,'guest_owner_uid':uid,'sender_type':'guest','sender_name_snapshot':'Pengunjung','message':message.trim(),'read_by_staff':0});await db.ref('mobile_chat_conversations/$uid').update({'last_message':message.trim(),'last_message_at':dbNow(),'status':'open','updated_at':dbNow()});}

  Future<List<Map<String,dynamic>>> staffConversations() async {final conv=await all('mobile_chat_conversations');for(final c in conv){final uid='${c['id']}';final ms=await all('mobile_chat_messages/$uid');ms.sort((a,b)=>toTime(b['created_at']).compareTo(toTime(a['created_at'])));if(ms.isNotEmpty){c['last_message']=ms.first['message'];c['last_message_at']=ms.first['created_at'];}c['unread_count']=ms.where((m)=>'${m['sender_type']}'=='guest'&&!truthy(m['read_by_staff'])).length;}conv.sort((a,b)=>toTime(b['last_message_at']).compareTo(toTime(a['last_message_at'])));return conv;}
  Future<List<Map<String,dynamic>>> staffMessages(dynamic conversationId) async {final rows=await all('mobile_chat_messages/$conversationId');rows.sort((a,b)=>toTime(a['created_at']).compareTo(toTime(b['created_at'])));for(final r in rows.where((x)=>'${x['sender_type']}'=='guest'&&!truthy(x['read_by_staff']))){await updateById('mobile_chat_messages/$conversationId',r['id'],{'read_by_staff':1});}return rows;}
  Future<void> sendStaffMessage(dynamic conversationId,String message) async {final user=await currentAppUser();if(user==null||!['admin','pengguna'].contains(user.role))throw const FirebaseDataException('Akses ditolak.');await createNumeric('mobile_chat_messages/$conversationId',{'conversation_id':'$conversationId','sender_type':'staff','sender_user_id':user.id,'sender_name_snapshot':user.name,'message':message.trim(),'read_by_staff':1});await db.ref('mobile_chat_conversations/$conversationId').update({'last_message':message.trim(),'last_message_at':dbNow(),'status':'open','updated_at':dbNow()});}

  // ---------- Simple direct recommendation ----------
  List<Map<String,dynamic>> recommendationCriteria(String category) {
    if(category=='hotel')return const [{'code':'rating','label':'Klasifikasi hotel','type':'benefit','description':'Prioritas pada klasifikasi bintang.'},{'code':'price','label':'Harga','type':'cost','description':'Prioritas pada harga yang lebih sesuai budget.'},{'code':'distance','label':'Jarak','type':'cost','description':'Prioritas pada lokasi yang lebih dekat.'}];
    if(category=='kuliner')return const [{'code':'keyword','label':'Kesesuaian kuliner','type':'benefit','description':'Kesesuaian nama, menu, dan deskripsi.'},{'code':'price','label':'Harga','type':'cost','description':'Prioritas pada kisaran harga.'},{'code':'distance','label':'Jarak','type':'cost','description':'Prioritas pada lokasi yang lebih dekat.'}];
    if(category=='satwa-endemik')return const [{'code':'keyword','label':'Kesesuaian satwa','type':'benefit','description':'Kesesuaian nama, habitat, dan persebaran.'},{'code':'distance','label':'Jarak lokasi pengamatan','type':'cost','description':'Prioritas lokasi pengamatan terdekat.'}];
    return const [{'code':'keyword','label':'Kesesuaian destinasi','type':'benefit','description':'Kesesuaian nama dan daya tarik.'},{'code':'price','label':'Harga tiket','type':'cost','description':'Prioritas tiket sesuai budget.'},{'code':'distance','label':'Jarak','type':'cost','description':'Prioritas destinasi lebih dekat.'}];
  }

  double _distanceKm(double lat1,double lon1,double lat2,double lon2){const r=6371.0;double rad(double x)=>x*pi/180;final dLat=rad(lat2-lat1),dLon=rad(lon2-lon1);final a=sin(dLat/2)*sin(dLat/2)+cos(rad(lat1))*cos(rad(lat2))*sin(dLon/2)*sin(dLon/2);return 2*r*atan2(sqrt(a),sqrt(1-a));}

  Future<Map<String,dynamic>> recommendations(Map<String,dynamic> input) async {
    final category='${input['category']??'tempat-wisata'}',keyword='${input['keyword']??''}'.trim().toLowerCase();final lat=numberOrNull(input['latitude']),lon=numberOrNull(input['longitude']),maxDistance=numberOrNull(input['maxDistanceKm']),maxBudget=numberOrNull(input['maxBudget']);final requirements=Map<String,dynamic>.from(input['requirements'] as Map? ?? const {});final rows=await _tourismRows(category);final candidates=<Map<String,dynamic>>[];
    for(final raw in rows){final row={...raw};final hay='${row['title']??''} ${row['category']??''} ${row['summary']??''} ${row['description']??''} ${row['detail_primary']??''}'.toLowerCase();if(keyword.isNotEmpty&&!hay.contains(keyword))continue;double? distance;if(lat!=null&&lon!=null&&numberOrNull(row['latitude'])!=null&&numberOrNull(row['longitude'])!=null){distance=_distanceKm(lat,lon,numberOrNull(row['latitude'])!,numberOrNull(row['longitude'])!);if(maxDistance!=null&&distance>maxDistance)continue;}final price=numberOrNull(row['price_from']);if(maxBudget!=null&&price!=null&&price>maxBudget)continue;final rawData=Map<String,dynamic>.from(row['_raw'] as Map? ?? const {});if(category=='hotel'&&numberOrNull(requirements['minStars'])!=null&&(numberOrNull(rawData['klasifikasi_bintang'])??0)<numberOrNull(requirements['minStars'])!)continue;if(category=='kuliner'&&truthy(requirements['deliveryOnly'])&&!truthy(rawData['tersedia_delivery']))continue;if(category=='tempat-wisata'&&truthy(requirements['childFriendly'])&&!truthy(rawData['cocok_anak']))continue;if(category=='tempat-wisata'&&truthy(requirements['familyFriendly'])&&!truthy(rawData['cocok_keluarga']))continue;if(category=='tempat-wisata'&&truthy(requirements['seniorFriendly'])&&!truthy(rawData['ramah_lansia']))continue;
      var score=0.55;if(keyword.isNotEmpty)score+=0.15;if(distance!=null)score+=0.15*(1-min(distance/100,1));if(price!=null&&maxBudget!=null&&maxBudget>0)score+=0.15*(1-min(price/maxBudget,1));if(truthy(row['unggulan']))score+=0.08;score=score.clamp(0.0,1.0);row.remove('_raw');row.remove('_locations');row['distanceKm']=distance==null?null:double.parse(distance.toStringAsFixed(1));row['priceFrom']=price;row['score']=score;row['reasons']=[if(keyword.isNotEmpty)'Sesuai kata kunci',if(distance!=null)'Jarak ${distance.toStringAsFixed(1)} km',if(truthy(row['unggulan']))'Pilihan unggulan'];candidates.add(row);}
    candidates.sort((a,b)=>(b['score'] as num).compareTo(a['score'] as num));final limited=candidates.take(int.tryParse('${input['limit']??12}')??12).toList();for(var i=0;i<limited.length;i++)limited[i]['rank']=i+1;return {'items':limited,'totalMatched':candidates.length,'totalCandidates':rows.length};
  }
}

extension _FirstOrNull<T> on Iterable<T> { T? get firstOrNull => isEmpty ? null : first; }
