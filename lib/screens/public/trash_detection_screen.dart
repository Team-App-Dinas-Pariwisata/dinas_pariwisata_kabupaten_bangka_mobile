import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class TrashDetectionScreen extends StatefulWidget {
  const TrashDetectionScreen({super.key});

  @override
  State<TrashDetectionScreen> createState() => _TrashDetectionScreenState();
}

class _TrashDetectionScreenState extends State<TrashDetectionScreen> {
  Interpreter? _interpreter;
  File? _image;
  List<Detection> detections = [];
  List<String> labels = [];

  final int inputSize = 640;
  final int numClasses = 13;
  final double confThreshold = 0.4;
  final double iouThreshold = 0.5;

  int originalWidth = 0;
  int originalHeight = 0;

  @override
  void initState() {
    super.initState();
    loadModel();
  }

  Future<void> loadModel() async {
    _interpreter = await Interpreter.fromAsset('assets/models/sampah.tflite');
    print("Model Loaded");
  }

  Future<void> loadLabels() async {
    final data = await DefaultAssetBundle.of(
      context,
    ).loadString("assets/models/labels.txt");
    labels = data.split('\n');
  }

  Future<void> pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(source: source);

    if (picked != null) {
      _image = File(picked.path);

      img.Image decoded = img.decodeImage(_image!.readAsBytesSync())!;
      originalWidth = decoded.width;
      originalHeight = decoded.height;

      await loadLabels();
      runModel(_image!);
    }
  }

  Float32List preprocess(File imageFile) {
    img.Image image = img.decodeImage(imageFile.readAsBytesSync())!;
    img.Image resized = img.copyResize(image, width: 640, height: 640);

    var input = Float32List(1 * 640 * 640 * 3);
    int index = 0;

    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);

        input[index++] = pixel.r / 255.0;
        input[index++] = pixel.g / 255.0;
        input[index++] = pixel.b / 255.0;
      }
    }
    return input;
  }

  void runModel(File imageFile) {
    if (_interpreter == null) return;

    var input = preprocess(imageFile);

    // Output shape: [1, 17, 8400]
    // 17 = 4 (box) + 13 (classes)
    var output = List.generate(
      1,
      (_) => List.generate(17, (_) => List<double>.filled(8400, 0.0)),
    );

    _interpreter!.run(input.reshape([1, 640, 640, 3]), output);

    List<Detection> results = [];

    for (int i = 0; i < 8400; i++) {
      double maxScore = 0.0;
      int classIndex = -1;

      for (int c = 0; c < numClasses; c++) {
        double classScore = output[0][4 + c][i];
        if (classScore > maxScore) {
          maxScore = classScore;
          classIndex = c;
        }
      }

      if (maxScore > confThreshold) {
        double x = output[0][0][i];
        double y = output[0][1][i];
        double w = output[0][2][i];
        double h = output[0][3][i];

        // FIX: Model output adalah koordinat normalized (0-1) terhadap 640x640
        // Maka kalikan langsung dengan lebar/tinggi asli
        x *= originalWidth;
        y *= originalHeight;
        w *= originalWidth;
        h *= originalHeight;

        // Debug: cetak koordinat untuk verifikasi
        print('Detected: x=$x, y=$y, w=$w, h=$h, class=${labels[classIndex]}');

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
    }

    detections = nonMaxSuppression(results);
    print("Total detections: ${detections.length}");

    setState(() {});
  }

  List<Detection> nonMaxSuppression(List<Detection> boxes) {
    boxes.sort((a, b) => b.confidence.compareTo(a.confidence));
    List<Detection> finalBoxes = [];

    for (var box in boxes) {
      bool keep = true;
      for (var selected in finalBoxes) {
        if (iou(box, selected) > iouThreshold) {
          keep = false;
          break;
        }
      }
      if (keep) finalBoxes.add(box);
    }
    return finalBoxes;
  }

  double iou(Detection a, Detection b) {
    double x1 = max(a.left, b.left);
    double y1 = max(a.top, b.top);
    double x2 = min(a.right, b.right);
    double y2 = min(a.bottom, b.bottom);

    double interArea = max(0, x2 - x1) * max(0, y2 - y1);
    double unionArea = a.area + b.area - interArea;

    return unionArea == 0 ? 0 : interArea / unionArea;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text("YOLOv11 Camera Detection")),
        body: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: () => pickImage(ImageSource.gallery),
                  child: const Text("Gallery"),
                ),
                ElevatedButton(
                  onPressed: () => pickImage(ImageSource.camera),
                  child: const Text("Camera"),
                ),
              ],
            ),
            Expanded(
              child: _image == null
                  ? const Center(child: Text("No Image"))
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        double widgetWidth = constraints.maxWidth;
                        double widgetHeight = constraints.maxHeight;

                        double imageAspect = originalWidth / originalHeight;
                        double widgetAspect = widgetWidth / widgetHeight;

                        double displayWidth;
                        double displayHeight;
                        double offsetX = 0;
                        double offsetY = 0;

                        if (imageAspect > widgetAspect) {
                          displayWidth = widgetWidth;
                          displayHeight = widgetWidth / imageAspect;
                          offsetY = (widgetHeight - displayHeight) / 2;
                        } else {
                          displayHeight = widgetHeight;
                          displayWidth = widgetHeight * imageAspect;
                          offsetX = (widgetWidth - displayWidth) / 2;
                        }

                        double scaleX = displayWidth / originalWidth;
                        double scaleY = displayHeight / originalHeight;

                        return Stack(
                          children: [
                            Image.file(
                              _image!,
                              fit: BoxFit.contain,
                              width: widgetWidth,
                              height: widgetHeight,
                            ),
                            ...detections.map((d) {
                              return Positioned(
                                left: d.left * scaleX + offsetX,
                                top: d.top * scaleY + offsetY,
                                width: d.w * scaleX,
                                height: d.h * scaleY,
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: Colors.red,
                                      width: 2,
                                    ),
                                  ),
                                  child: Align(
                                    alignment: Alignment.topLeft,
                                    child: Container(
                                      color: Colors.red,
                                      padding: const EdgeInsets.all(2),
                                      child: Text(
                                        "${labels[d.classIndex]} ${(d.confidence * 100).toStringAsFixed(1)}%",
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class Detection {
  final double x, y, w, h, confidence;
  final int classIndex;

  Detection({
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
