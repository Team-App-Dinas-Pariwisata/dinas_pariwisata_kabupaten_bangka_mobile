import '../models/form_models.dart';

FieldOption so(String label, dynamic value) => FieldOption(label, value);
FormFieldConfig sf(String key,String label,{String type='text',bool required=false,String? placeholder,String? lookup,String? dependsOn,List<FieldOption> options=const [],String? fileKind,String? help}) => FormFieldConfig(key:key,label:label,type:type,required:required,placeholder:placeholder,lookup:lookup,dependsOn:dependsOn,options:options,fileKind:fileKind,help:help);

final genderOptions=[so('Laki-laki','Laki-laki'),so('Perempuan','Perempuan')];

final Map<String, SubmissionConfig> submissionConfigs={
  'ekraf': SubmissionConfig('ekraf','Pengajuan Pelaku Ekraf','Lengkapi data pelaku dan usaha ekonomi kreatif dalam empat tahap.',[
    SubmissionStepConfig('Identitas Pelaku','Identitas','Informasi dasar pemilik atau pelaku ekonomi kreatif.',[
      sf('nama_lengkap','Nama Lengkap',required:true),sf('nik','NIK',required:true,placeholder:'16 digit NIK'),sf('jenis_kelamin','Jenis Kelamin',type:'select',options:genderOptions),sf('tempat_lahir','Tempat Lahir'),sf('tanggal_lahir','Tanggal Lahir',type:'date'),sf('no_hp','No. HP / WhatsApp',type:'tel',required:true),sf('email','Email',type:'email'),sf('alamat','Alamat Domisili',type:'textarea'),sf('kecamatan_id','Kecamatan',type:'select',lookup:'kecamatan'),sf('kelurahan_id','Desa / Kelurahan',type:'select',lookup:'kelurahan',dependsOn:'kecamatan_id'),sf('kode_pos','Kode Pos'),sf('komunitas_id','Komunitas / Asosiasi',type:'select',lookup:'komunitas',help:'Opsional jika Anda tergabung dalam komunitas.'),
    ]),
    SubmissionStepConfig('Profil Usaha','Usaha','Data usaha, subsektor, lokasi, dan skala aktivitas usaha.',[
      sf('nama_usaha','Nama Usaha',required:true),sf('nama_merek','Nama Merek / Brand'),sf('subsektor_id','Subsektor Ekraf',type:'select',lookup:'subsektor',required:true),sf('tahun_mulai_usaha','Tahun Mulai Usaha',type:'year'),sf('tahun_berdiri','Tahun Berdiri',type:'year'),sf('deskripsi_usaha','Deskripsi Usaha',type:'textarea'),sf('alamat_usaha','Alamat Usaha',type:'textarea'),sf('kecamatan_usaha_id','Kecamatan Usaha',type:'select',lookup:'kecamatan'),sf('kelurahan_usaha_id','Desa / Kelurahan Usaha',type:'select',lookup:'kelurahan',dependsOn:'kecamatan_usaha_id'),sf('latitude','Latitude',type:'number'),sf('longitude','Longitude',type:'number'),sf('jumlah_tenaga_kerja','Jumlah Tenaga Kerja',type:'number'),sf('omzet_per_tahun','Omzet per Tahun (Rp)',type:'number'),sf('media_sosial','Media Sosial'),sf('website','Website'),sf('link_shopee','Link Shopee',placeholder:'https://shopee.co.id/...'),
    ]),
    SubmissionStepConfig('Aktivitas & Pengembangan','Pengembangan','Ceritakan produk, pengalaman, kebutuhan, dan arah pengembangan usaha.',[
      sf('produk_jasa','Produk / Jasa',type:'textarea'),sf('visi_usaha','Visi Usaha',type:'textarea'),sf('misi_usaha','Misi Usaha',type:'textarea'),sf('prestasi','Prestasi',type:'textarea'),sf('pelatihan','Pelatihan yang Pernah Diikuti',type:'textarea'),sf('pameran','Pameran / Kegiatan yang Pernah Diikuti',type:'textarea'),sf('kendala_usaha','Kendala Usaha',type:'textarea'),sf('kebutuhan_pembinaan','Kebutuhan Pembinaan',type:'textarea'),
    ]),
    SubmissionStepConfig('Dokumen & Konfirmasi','Dokumen','Unggah dokumen pendukung. Dokumen yang tidak wajib dapat dikosongkan.',[
      sf('file_foto_diri','Foto Diri',type:'file',fileKind:'image'),sf('file_logo_usaha','Logo Usaha',type:'file',fileKind:'image'),sf('file_foto_dokumentasi','Foto Dokumentasi',type:'file',fileKind:'image'),sf('file_sertifikat','Sertifikat (Halal / PIRT / NIB / lainnya)',type:'file',fileKind:'document',help:'PDF, JPG/JPEG, atau PNG.'),sf('file_sertifikat_pelatihan','Sertifikat Pelatihan',type:'file',fileKind:'document',help:'PDF, JPG/JPEG, atau PNG.'),sf('konfirmasi_kebenaran','Saya menyatakan data yang diisi benar dan dapat diverifikasi oleh Dinas Pariwisata Kabupaten Bangka.',type:'checkbox',required:true),
    ]),
  ]),
  'sdm': SubmissionConfig('sdm','Pengajuan Pelaku SDM Pariwisata','Pendataan sumber daya manusia pariwisata melalui empat tahap sederhana.',[
    SubmissionStepConfig('Identitas Pribadi','Identitas','Masukkan data diri pelaku SDM pariwisata.',[
      sf('nama_lengkap','Nama Lengkap',required:true),sf('nik','NIK',required:true,placeholder:'16 digit NIK'),sf('email','Email',type:'email',required:true),sf('no_hp','No. HP / WhatsApp',type:'tel',required:true),sf('npwp','NPWP'),sf('alamat','Alamat Domisili',type:'textarea',required:true),
    ]),
    SubmissionStepConfig('Informasi Pekerjaan','Pekerjaan','Data jabatan dan tempat Anda bertugas di sektor pariwisata.',[
      sf('jabatan','Jabatan / Posisi',required:true),sf('tempat_bertugas','Tempat Bertugas',required:true),sf('alamat_bertugas','Alamat Tempat Bertugas',type:'textarea',required:true),sf('bulan_mulai_bertugas','Bulan Mulai Bertugas',type:'select',required:true,options:[so('Januari','1'),so('Februari','2'),so('Maret','3'),so('April','4'),so('Mei','5'),so('Juni','6'),so('Juli','7'),so('Agustus','8'),so('September','9'),so('Oktober','10'),so('November','11'),so('Desember','12')]),sf('tahun_mulai_bertugas','Tahun Mulai Bertugas',type:'year',required:true),
    ]),
    SubmissionStepConfig('Dokumen Pendukung','Dokumen','Tambahkan foto diri dan sertifikat pelatihan bila tersedia.',[
      sf('file_foto_diri','Foto Diri',type:'file',fileKind:'image'),sf('file_sertifikat_pelatihan','Sertifikat Pelatihan',type:'file',fileKind:'document',help:'PDF, JPG/JPEG, atau PNG.'),
    ]),
    SubmissionStepConfig('Publikasi & Konfirmasi','Konfirmasi','Tentukan persetujuan publikasi dan konfirmasi kebenaran data.',[
      sf('persetujuan_publikasi','Saya menyetujui data yang telah diverifikasi untuk dipublikasikan pada portal SI PARIK BANGKA Kabupaten Bangka.',type:'checkbox'),sf('konfirmasi_kebenaran','Saya menyatakan seluruh data yang saya kirim benar dan dapat diverifikasi.',type:'checkbox',required:true),
    ]),
  ]),
  'komunitas': SubmissionConfig('komunitas','Pengajuan Komunitas / Asosiasi / Lembaga','Daftarkan organisasi kreatif Anda dengan alur empat tahap.',[
    SubmissionStepConfig('Identitas Organisasi','Organisasi','Informasi dasar komunitas, asosiasi, lembaga, atau industri kreatif.',[
      sf('nama_organisasi','Nama Organisasi',required:true),sf('kategori','Kategori',type:'select',required:true,options:[so('Komunitas','Komunitas'),so('Industri Kreatif','Industri Kreatif'),so('Lembaga','Lembaga'),so('Asosiasi','Asosiasi')]),sf('email','Email Organisasi',type:'email',required:true),sf('tahun_berdiri','Tahun Berdiri',type:'year',required:true),sf('kecamatan_id','Kecamatan',type:'select',lookup:'kecamatan',required:true),sf('kelurahan_id','Desa / Kelurahan',type:'select',lookup:'kelurahan',dependsOn:'kecamatan_id',required:true),sf('alamat','Alamat Organisasi',type:'textarea',required:true),
    ]),
    SubmissionStepConfig('Profil & Kepengurusan','Profil','Lengkapi subsektor, profil badan hukum, dan data ketua organisasi.',[
      sf('subsektor_id','Subsektor Ekraf',type:'select',lookup:'subsektor'),sf('status_badan_hukum','Status Badan Hukum',type:'select',required:true,options:[so('Tidak Ada','Tidak Ada'),so('Ada','Ada')]),sf('nomor_akta','Nomor Akta'),sf('rincian','Rincian Kegiatan / Bidang',type:'textarea'),sf('visi_misi','Visi & Misi',type:'textarea'),sf('nama_ketua','Nama Ketua',required:true),sf('no_hp_ketua','No. HP Ketua',type:'tel',required:true),
    ]),
    SubmissionStepConfig('Lokasi & Dokumen','Dokumen','Tambahkan koordinat dan dokumen pendukung organisasi.',[
      sf('latitude','Latitude',type:'number'),sf('longitude','Longitude',type:'number'),sf('file_logo_organisasi','Logo Organisasi',type:'file',fileKind:'image'),sf('file_foto_dokumentasi','Foto Dokumentasi',type:'file',fileKind:'image'),sf('file_akta_badan_hukum','Akta Badan Hukum',type:'file',fileKind:'document',help:'PDF, JPG/JPEG, atau PNG.'),
    ]),
    SubmissionStepConfig('Publikasi & Konfirmasi','Konfirmasi','Konfirmasi data sebelum pengajuan dikirim ke petugas verifikasi.',[
      sf('persetujuan_publikasi','Saya menyetujui profil organisasi yang telah diverifikasi untuk dipublikasikan.',type:'checkbox'),sf('konfirmasi_kebenaran','Saya menyatakan seluruh data yang saya kirim benar dan dapat diverifikasi.',type:'checkbox',required:true),
    ]),
  ]),
};
