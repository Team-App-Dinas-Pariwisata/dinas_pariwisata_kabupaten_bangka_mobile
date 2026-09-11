import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../core/session_controller.dart';
import 'trash_reports_screen.dart';

class TrashDetectionScreen extends StatefulWidget {
  final SessionController session;
  const TrashDetectionScreen({super.key, required this.session});

  @override
  State<TrashDetectionScreen> createState() => _TrashDetectionScreenState();
}

class _TrashDetectionScreenState extends State<TrashDetectionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _notes = TextEditingController();
  final _picker = ImagePicker();

  Interpreter? _interpreter;
  File? _image;
  List<Detection> detections = [];
  List<String> labels = [];
  List<LocationOption> _locations = [];
  LocationOption? _selectedLocation;
  Position? _position;

  bool _initializing = true;
  bool _locating = false;
  bool _runningModel = false;
  bool _saving = false;
  String? _locationError;
  String? _dataError;

  static const int inputSize = 640;
  static const int numClasses = 3;
  static const double confThreshold = 0.4;
  static const double iouThreshold = 0.5;

  int originalWidth = 0;
  int originalHeight = 0;

  @override
  void initState() {
    super.initState();
    _name.text = widget.session.user?.name ?? '';
    _initialize();
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    _interpreter?.close();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      await Future.wait([_loadModelAndLabels(), _loadLocations()]);
      await _detectPosition();
    } finally {
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<void> _loadModelAndLabels() async {
    try {
      _interpreter = await Interpreter.fromAsset(
        'assets/models/model_sampah.tflite',
      );
      final input = _interpreter!.getInputTensor(0);
      final output = _interpreter!.getOutputTensor(0);
      debugPrint("INPUT ${input.shape} ${input.type}");
      debugPrint("OUTPUT ${output.shape} ${output.type}");

      if (!mounted) return;
      final data = await DefaultAssetBundle.of(
        context,
      ).loadString('assets/models/labels.txt');
      labels = data
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } catch (e) {
      if (mounted)
        setState(() => _dataError = 'Model deteksi belum dapat dimuat: $e');
    }
  }

  Future<void> _loadLocations() async {
    final found = <LocationOption>[];
    try {
      const kinds = ['tempat-wisata', 'kuliner', 'hotel', 'satwa-endemik'];
      final responses = await Future.wait(
        kinds.map(
          (kind) => ApiClient.instance.get(
            '/api/mobile/public/tourism',
            query: {'kind': kind, 'page': 1, 'pageSize': 500},
          ),
        ),
      );
      for (var i = 0; i < responses.length; i++) {
        final payload = responses[i];
        final data = payload['data'] is Map
            ? Map<String, dynamic>.from(payload['data'] as Map)
            : <String, dynamic>{};
        final rows = data['items'] as List? ?? const [];
        for (final raw in rows) {
          if (raw is! Map) continue;
          final item = Map<String, dynamic>.from(raw);
          final lat = double.tryParse(
            '${item['latitude'] ?? item['lat'] ?? ''}',
          );
          final lon = double.tryParse(
            '${item['longitude'] ?? item['lng'] ?? item['lon'] ?? ''}',
          );
          found.add(
            LocationOption(
              id: '${item['id'] ?? ''}',
              type: '${item['type'] ?? kinds[i]}',
              name: '${item['title'] ?? item['nama'] ?? '-'}'.trim(),
              address: '${item['address'] ?? item['alamat'] ?? ''}'.trim(),
              latitude: lat,
              longitude: lon,
            ),
          );
        }
      }
      found.sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );
      if (mounted) setState(() => _locations = found);
    } catch (e) {
      if (mounted)
        setState(
          () => _dataError = 'Daftar lokasi database belum dapat dimuat: $e',
        );
    }
  }

  Future<void> _detectPosition() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) throw Exception('Layanan lokasi/GPS belum aktif.');

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Izin lokasi belum diberikan.');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      setState(() => _position = position);
      _selectNearestLocation();
    } catch (e) {
      if (mounted)
        setState(
          () => _locationError = e.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _selectNearestLocation() {
    final position = _position;
    if (position == null || _locations.isEmpty) return;
    LocationOption? nearest;
    var best = double.infinity;
    for (final location in _locations) {
      if (location.latitude == null || location.longitude == null) continue;
      final distance = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        location.latitude!,
        location.longitude!,
      );
      if (distance < best) {
        best = distance;
        nearest = location.copyWith(distanceMeters: distance);
      }
    }
    if (nearest != null && mounted) {
      setState(() => _selectedLocation = nearest);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 88,
      maxWidth: 1800,
    );
    if (picked == null) return;

    final file = File(picked.path);
    final decoded = img.decodeImage(await file.readAsBytes());
    if (decoded == null) {
      _snack('Gambar tidak dapat dibaca. Pilih gambar lain.');
      return;
    }

    setState(() {
      _image = file;
      originalWidth = decoded.width;
      originalHeight = decoded.height;
      detections = [];
      _runningModel = true;
    });

    try {
      _runModel(file);
    } catch (e) {
      _snack('Deteksi gambar gagal: $e');
    } finally {
      if (mounted) setState(() => _runningModel = false);
    }
  }

  Float32List _preprocess(File imageFile) {
    final image = img.decodeImage(imageFile.readAsBytesSync());

    if (image == null) {
      throw Exception('Format gambar tidak didukung.');
    }

    final resized = img.copyResize(image, width: inputSize, height: inputSize);

    // MODEL INPUT:
    // [1,3,640,640]
    //
    // Channel order:
    // RRRRR...
    // GGGGG...
    // BBBBB...

    final input = Float32List(3 * inputSize * inputSize);

    int index = 0;

    // RED CHANNEL
    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);

        input[index++] = pixel.r / 255.0;
      }
    }

    // GREEN CHANNEL
    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);

        input[index++] = pixel.g / 255.0;
      }
    }

    // BLUE CHANNEL
    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);

        input[index++] = pixel.b / 255.0;
      }
    }

    return input;
  }

  void _runModel(File imageFile) {
    final interpreter = _interpreter;

    if (interpreter == null) {
      throw Exception('Model belum siap.');
    }

    final input = _preprocess(imageFile);

    final output = List.generate(
      1,
      (_) => List.generate(7, (_) => List<double>.filled(8400, 0)),
    );

    interpreter.run(input.reshape([1, 3, inputSize, inputSize]), output);

    final results = <Detection>[];

    for (int i = 0; i < 8400; i++) {
      double maxScore = 0;

      int classIndex = -1;

      for (int c = 0; c < numClasses; c++) {
        final score = output[0][4 + c][i];

        if (score > maxScore) {
          maxScore = score;

          classIndex = c;
        }
      }

      if (maxScore < confThreshold || classIndex < 0) {
        continue;
      }

      double x = output[0][0][i];

      double y = output[0][1][i];

      double w = output[0][2][i];

      double h = output[0][3][i];

      // Model YOLO biasanya output 640 pixel

      x = x / inputSize * originalWidth;

      y = y / inputSize * originalHeight;

      w = w / inputSize * originalWidth;

      h = h / inputSize * originalHeight;

      results.add(
        Detection(
          x: x,
          y: y,
          w: w,
          h: h,

          confidence: maxScore,

          classIndex: classIndex,
        ),
      );
    }

    if (mounted) {
      setState(() {
        detections = _nonMaxSuppression(results);
      });
    }
  }

  List<Detection> _nonMaxSuppression(List<Detection> boxes) {
    boxes.sort((a, b) => b.confidence.compareTo(a.confidence));
    final selected = <Detection>[];
    for (final box in boxes) {
      var keep = true;
      for (final other in selected) {
        if (box.classIndex == other.classIndex &&
            _iou(box, other) > iouThreshold) {
          keep = false;
          break;
        }
      }
      if (keep) selected.add(box);
    }
    return selected;
  }

  double _iou(Detection a, Detection b) {
    final x1 = max(a.left, b.left);
    final y1 = max(a.top, b.top);
    final x2 = min(a.right, b.right);
    final y2 = min(a.bottom, b.bottom);
    final inter = max(0.0, x2 - x1) * max(0.0, y2 - y1);
    final union = a.area + b.area - inter;
    return union <= 0 ? 0 : inter / union;
  }

  String _labelFor(Detection detection) {
    if (detection.classIndex >= 0 && detection.classIndex < labels.length) {
      return labels[detection.classIndex];
    }
    return 'Kelas ${detection.classIndex + 1}';
  }

  Detection? get _primaryDetection {
    if (detections.isEmpty) return null;
    return detections.reduce((a, b) => a.confidence >= b.confidence ? a : b);
  }

  Map<String, Map<String, dynamic>> get _detectionTypes {
    final grouped = <String, Map<String, dynamic>>{};
    for (final detection in detections) {
      final label = _labelFor(detection);
      final current =
          grouped[label] ??
          <String, dynamic>{'label': label, 'count': 0, 'maxConfidence': 0.0};
      current['count'] = (current['count'] as int) + 1;
      current['maxConfidence'] = max(
        current['maxConfidence'] as double,
        detection.confidence,
      );
      grouped[label] = current;
    }
    return grouped;
  }

  Future<File> _buildDetectionResultImage() async {
    final source = _image;
    if (source == null) throw Exception('Gambar deteksi belum tersedia.');
    final decoded = img.decodeImage(await source.readAsBytes());
    if (decoded == null)
      throw Exception('Gambar hasil deteksi tidak dapat diproses.');

    final boxColor = img.ColorRgb8(30, 92, 122);
    final textColor = img.ColorRgb8(255, 255, 255);
    final thickness = max(3, (decoded.width / 500).round());

    for (final detection in detections) {
      final x1 = detection.left.round().clamp(0, decoded.width - 1).toInt();
      final y1 = detection.top.round().clamp(0, decoded.height - 1).toInt();
      final x2 = detection.right.round().clamp(0, decoded.width - 1).toInt();
      final y2 = detection.bottom.round().clamp(0, decoded.height - 1).toInt();
      img.drawRect(
        decoded,
        x1: x1,
        y1: y1,
        x2: x2,
        y2: y2,
        color: boxColor,
        thickness: thickness,
      );

      final label =
          '${_labelFor(detection)} ${(detection.confidence * 100).toStringAsFixed(0)}%';
      final font = decoded.width >= 1000 ? img.arial24 : img.arial14;
      final labelHeight = decoded.width >= 1000 ? 30 : 20;
      final estimatedWidth = min(
        decoded.width - x1,
        max(90, label.length * (decoded.width >= 1000 ? 14 : 9)),
      ).toInt();
      final labelTop = max(0, y1 - labelHeight).toInt();
      img.fillRect(
        decoded,
        x1: x1,
        y1: labelTop,
        x2: min(decoded.width - 1, x1 + estimatedWidth).toInt(),
        y2: min(decoded.height - 1, labelTop + labelHeight).toInt(),
        color: boxColor,
      );
      img.drawString(
        decoded,
        label,
        font: font,
        x: min(decoded.width - 1, x1 + 4).toInt(),
        y: min(decoded.height - 1, labelTop + 2).toInt(),
        color: textColor,
      );
    }

    final path =
        '${source.parent.path}/si_parik_detection_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final output = File(path);
    await output.writeAsBytes(img.encodeJpg(decoded, quality: 92), flush: true);
    return output;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_image == null) {
      _snack('Pilih gambar dari kamera atau galeri terlebih dahulu.');
      return;
    }
    if (_position == null) {
      _snack(
        'Koordinat belum tersedia. Aktifkan GPS lalu tekan Ambil Ulang Lokasi.',
      );
      return;
    }
    if (_selectedLocation == null) {
      _snack('Pilih lokasi dari daftar tempat SI PARIK BANGKA.');
      return;
    }

    setState(() => _saving = true);
    File? detectionResultFile;
    try {
      final primary = _primaryDetection;
      detectionResultFile = await _buildDetectionResultImage();
      final detectionRows = detections
          .map(
            (d) => {
              'label': _labelFor(d),
              'confidence': d.confidence,
              'class_index': d.classIndex,
              'x': d.x,
              'y': d.y,
              'w': d.w,
              'h': d.h,
            },
          )
          .toList();
      final form = FormData.fromMap({
        'nama_pelapor': _name.text.trim(),
        'lokasi_id': _selectedLocation!.id,
        'lokasi_jenis': _selectedLocation!.type,
        'lokasi_nama': _selectedLocation!.name,
        'latitude': _position!.latitude,
        'longitude': _position!.longitude,
        'catatan': _notes.text.trim(),
        'deteksi_utama': primary == null ? '' : _labelFor(primary),
        'confidence': primary?.confidence ?? 0,
        'jumlah_objek': detectionRows.length,
        'detections': jsonEncode(detectionRows),
        'image': await MultipartFile.fromFile(
          detectionResultFile.path,
          filename: detectionResultFile.uri.pathSegments.isEmpty
              ? 'hasil_deteksi.jpg'
              : detectionResultFile.uri.pathSegments.last,
        ),
      });
      final response = await ApiClient.instance.multipart(
        '/api/mobile/detections',
        form,
      );
      if (!mounted) return;
      _snack('${response['message'] ?? 'Laporan berhasil dikirim.'}');
      setState(() {
        _image = null;
        detections = [];
        _notes.clear();
      });
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (detectionResultFile != null) {
        try {
          await detectionResultFile.delete();
        } catch (_) {}
      }
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Deteksi & Laporan'),
        actions: [
          IconButton(
            tooltip: 'Lihat laporan deteksi',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TrashReportsScreen()),
            ),
            icon: const Icon(Icons.list_alt_outlined),
          ),
          IconButton(
            tooltip: 'Muat ulang lokasi',
            onPressed: _locating ? null : _detectPosition,
            icon: const Icon(Icons.my_location),
          ),
        ],
      ),
      body: _initializing
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                children: [
                  _introCard(),
                  if (_dataError != null) ...[
                    const SizedBox(height: 12),
                    _notice(_dataError!, Icons.info_outline, AppColors.warning),
                  ],
                  const SizedBox(height: 18),
                  const _FormHeading(
                    number: '01',
                    title: 'Identitas pelapor',
                    subtitle: 'Nama diambil otomatis dari akun yang login.',
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _name,
                    readOnly: true,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nama pelapor',
                      hintText: 'Nama dari akun Anda',
                      prefixIcon: Icon(Icons.person_outline),
                      suffixIcon: Icon(Icons.lock_outline, size: 18),
                    ),
                    validator: (value) => (value ?? '').trim().length < 2
                        ? 'Nama wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  const _FormHeading(
                    number: '02',
                    title: 'Gambar deteksi',
                    subtitle: 'Ambil foto langsung atau pilih dari galeri.',
                  ),
                  const SizedBox(height: 10),
                  _imagePickerCard(),
                  const SizedBox(height: 20),
                  const _FormHeading(
                    number: '03',
                    title: 'Lokasi kejadian',
                    subtitle:
                        'Koordinat GPS dicocokkan otomatis ke lokasi terdekat pada database.',
                  ),
                  const SizedBox(height: 10),
                  _locationCard(),
                  const SizedBox(height: 20),
                  const _FormHeading(
                    number: '04',
                    title: 'Catatan',
                    subtitle:
                        'Tambahkan informasi yang membantu petugas menindaklanjuti.',
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _notes,
                    minLines: 4,
                    maxLines: 7,
                    maxLength: 1500,
                    decoration: const InputDecoration(
                      hintText:
                          'Contoh: sampah menumpuk di sisi jalan dekat pintu masuk lokasi…',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _submit,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_outlined),
                      label: Text(
                        _saving ? 'Mengirim laporan…' : 'Kirim Laporan Deteksi',
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _introCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.portalNavy2,
            AppColors.portalNavy,
            AppColors.portalAccent,
          ],
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.center_focus_strong, color: Colors.white, size: 34),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Deteksi Sampah',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Foto diproses di perangkat. Data laporan, lokasi, koordinat dan hasil deteksi disimpan melalui backend SI PARIK BANGKA ke database MySQL.',
                  style: TextStyle(color: Colors.white70, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _imagePickerCard() {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: _image == null
                ? Container(
                    color: AppColors.paperBlue,
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.image_search_outlined,
                            size: 54,
                            color: AppColors.portalAccent,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Belum ada gambar',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.inkSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : _detectionPreview(),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _runningModel
                        ? null
                        : () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Kamera'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _runningModel
                        ? null
                        : () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galeri'),
                  ),
                ),
              ],
            ),
          ),
          if (_runningModel)
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: LinearProgressIndicator(),
            )
          else if (_image != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: _detectionSummary(),
            ),
        ],
      ),
    );
  }

  Widget _detectionPreview() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (originalWidth <= 0 || originalHeight <= 0)
          return Image.file(_image!, fit: BoxFit.contain);
        final widgetWidth = constraints.maxWidth;
        final widgetHeight = constraints.maxHeight;
        final imageAspect = originalWidth / originalHeight;
        final widgetAspect = widgetWidth / widgetHeight;
        late double displayWidth;
        late double displayHeight;
        var offsetX = 0.0;
        var offsetY = 0.0;
        if (imageAspect > widgetAspect) {
          displayWidth = widgetWidth;
          displayHeight = widgetWidth / imageAspect;
          offsetY = (widgetHeight - displayHeight) / 2;
        } else {
          displayHeight = widgetHeight;
          displayWidth = widgetHeight * imageAspect;
          offsetX = (widgetWidth - displayWidth) / 2;
        }
        final scaleX = displayWidth / originalWidth;
        final scaleY = displayHeight / originalHeight;
        return Stack(
          children: [
            Positioned.fill(child: Image.file(_image!, fit: BoxFit.contain)),
            ...detections.map(
              (d) => Positioned(
                left: max(0.0, d.left * scaleX + offsetX),
                top: max(0.0, d.top * scaleY + offsetY),
                width: max(1.0, min(widgetWidth, d.w * scaleX)),
                height: max(1.0, min(widgetHeight, d.h * scaleY)),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColors.portalAccent,
                      width: 2.2,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  alignment: Alignment.topLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 3,
                    ),
                    color: AppColors.portalNavy,
                    child: Text(
                      '${_labelFor(d)} ${(d.confidence * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _detectionSummary() {
    final primary = _primaryDetection;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.portalAccentSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: primary == null
          ? const Text(
              'Belum ada objek sampah yang melewati ambang keyakinan model.',
              style: TextStyle(color: AppColors.inkSoft),
            )
          : Row(
              children: [
                const Icon(Icons.auto_awesome, color: AppColors.portalNavy),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Terdeteksi ${detections.length} objek dari ${_detectionTypes.length} jenis: ${_detectionTypes.values.map((item) => '${item['label']} ×${item['count']}').join(', ')}. Utama: ${_labelFor(primary)} (${(primary.confidence * 100).toStringAsFixed(1)}%).',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _locationCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_position != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.portalAccentSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.gps_fixed, color: AppColors.portalNavy),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${_position!.latitude.toStringAsFixed(7)}, ${_position!.longitude.toStringAsFixed(7)}\nAkurasi ±${_position!.accuracy.toStringAsFixed(0)} meter',
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _locating ? null : _detectPosition,
                      tooltip: 'Ambil ulang lokasi',
                      icon: _locating
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh),
                    ),
                  ],
                ),
              )
            else
              _notice(
                _locationError ?? 'Koordinat belum tersedia.',
                Icons.location_off_outlined,
                AppColors.warning,
                action: TextButton.icon(
                  onPressed: _locating ? null : _detectPosition,
                  icon: const Icon(Icons.my_location),
                  label: const Text('Ambil Lokasi'),
                ),
              ),
            const SizedBox(height: 12),
            Autocomplete<LocationOption>(
              key: ValueKey(_selectedLocation?.key ?? 'location-search'),
              initialValue: TextEditingValue(
                text: _selectedLocation?.displayName ?? '',
              ),
              displayStringForOption: (option) => option.displayName,
              optionsBuilder: (value) {
                final q = value.text.trim().toLowerCase();
                if (q.isEmpty) return _locations.take(40);
                return _locations
                    .where((location) {
                      return location.displayName.toLowerCase().contains(q) ||
                          location.address.toLowerCase().contains(q) ||
                          location.categoryLabel.toLowerCase().contains(q);
                    })
                    .take(40);
              },
              onSelected: (option) =>
                  setState(() => _selectedLocation = option),
              fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
                return TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: const InputDecoration(
                    labelText: 'Lokasi dari database',
                    hintText: 'Cari wisata, kuliner, hotel, atau satwa endemik',
                    prefixIcon: Icon(Icons.search),
                    suffixIcon: Icon(Icons.arrow_drop_down),
                  ),
                  onChanged: (value) {
                    if (_selectedLocation != null &&
                        value != _selectedLocation!.displayName) {
                      setState(() => _selectedLocation = null);
                    }
                  },
                  validator: (_) => _selectedLocation == null
                      ? 'Pilih salah satu lokasi dari daftar.'
                      : null,
                );
              },
              optionsViewBuilder: (context, onSelected, options) {
                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 6,
                    borderRadius: BorderRadius.circular(14),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: 320,
                        maxWidth: min(
                          MediaQuery.of(context).size.width - 32,
                          560,
                        ),
                      ),
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        shrinkWrap: true,
                        itemCount: options.length,
                        itemBuilder: (context, index) {
                          final option = options.elementAt(index);
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              option.icon,
                              color: AppColors.portalNavy,
                            ),
                            title: Text(
                              option.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${option.categoryLabel}${option.address.isEmpty ? '' : ' • ${option.address}'}',
                              maxLines: 2,
                            ),
                            onTap: () => onSelected(option),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
            if (_selectedLocation?.distanceMeters != null) ...[
              const SizedBox(height: 8),
              Text(
                'Dipilih otomatis dari GPS • sekitar ${_formatDistance(_selectedLocation!.distanceMeters!)} dari koordinat Anda.',
                style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _notice(String text, IconData icon, Color color, {Widget? action}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.24)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
          if (action != null) action,
        ],
      ),
    );
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
}

class _FormHeading extends StatelessWidget {
  final String number;
  final String title;
  final String subtitle;

  const _FormHeading({
    required this.number,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.portalNavy,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.inkSoft,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class LocationOption {
  final String id;
  final String type;
  final String name;
  final String address;
  final double? latitude;
  final double? longitude;
  final double? distanceMeters;

  const LocationOption({
    required this.id,
    required this.type,
    required this.name,
    required this.address,
    this.latitude,
    this.longitude,
    this.distanceMeters,
  });

  String get key => '$type:$id';

  String get categoryLabel => switch (type) {
    'tempat-wisata' => 'Tempat Wisata',
    'kuliner' => 'Kuliner',
    'hotel' => 'Hotel',
    'satwa-endemik' => 'Satwa Endemik',
    _ => type,
  };

  IconData get icon => switch (type) {
    'tempat-wisata' => Icons.beach_access_outlined,
    'kuliner' => Icons.restaurant_outlined,
    'hotel' => Icons.hotel_outlined,
    'satwa-endemik' => Icons.pets_outlined,
    _ => Icons.place_outlined,
  };

  String get displayName => '$categoryLabel • $name';

  LocationOption copyWith({double? distanceMeters}) => LocationOption(
    id: id,
    type: type,
    name: name,
    address: address,
    latitude: latitude,
    longitude: longitude,
    distanceMeters: distanceMeters ?? this.distanceMeters,
  );

  @override
  String toString() => displayName;
}

class Detection {
  final double x;
  final double y;
  final double w;
  final double h;
  final double confidence;
  final int classIndex;

  const Detection({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.confidence,
    required this.classIndex,
  });

  double get left => x - w / 2;
  double get top => y - h / 2;
  double get right => x + w / 2;
  double get bottom => y + h / 2;
  double get area => w * h;
}
