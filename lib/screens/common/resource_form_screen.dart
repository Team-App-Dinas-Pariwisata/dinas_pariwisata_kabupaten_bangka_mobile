import 'dart:io';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../models/form_models.dart';

class ResourceFormScreen extends StatefulWidget {
  final ResourceConfig config;
  final Map<String, dynamic>? initial;
  final Map<String, List<FieldOption>> lookups;
  const ResourceFormScreen({super.key, required this.config, this.initial, required this.lookups});

  @override
  State<ResourceFormScreen> createState() => _ResourceFormScreenState();
}

class _ResourceFormScreenState extends State<ResourceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _text = {};
  final Map<String, bool> _checks = {};
  final Map<String, String?> _selects = {};
  final Map<String, PlatformFile?> _images = {};
  final Map<String, Set<String>> _multis = {};
  bool saving = false;
  String? error;

  bool get editing => widget.initial != null && (int.tryParse('${widget.initial?['id'] ?? 0}') ?? 0) > 0;

  @override
  void initState() {
    super.initState();
    for (final field in widget.config.fields) {
      final raw = widget.initial?[field.key] ?? field.defaultValue;
      if (field.type == 'checkbox') {
        _checks[field.key] = raw == true || raw == 1 || raw == '1';
      } else if (field.type == 'multicheck') {
        _multis[field.key] = (raw is List ? raw : []).map((e) => '$e').toSet();
      } else if (field.type == 'select') {
        _selects[field.key] = raw == null || '$raw'.isEmpty ? null : '$raw';
      } else if (field.type != 'image') {
        var value = raw == null ? '' : '$raw';
        if (field.type == 'datetime-local' && value.contains(' ')) { final normalized = value.replaceFirst(' ', 'T'); value = normalized.length > 16 ? normalized.substring(0, 16) : normalized; }
        _text[field.key] = TextEditingController(text: value);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _text.values) c.dispose();
    super.dispose();
  }

  List<FieldOption> optionsFor(FormFieldConfig field) {
    final source = field.options.isNotEmpty ? field.options : (widget.lookups[field.lookup] ?? const <FieldOption>[]);
    if (field.lookup == 'kelurahan' && field.dependsOn != null) {
      final parent = _selects[field.dependsOn!];
      return source.where((o) => '${o.parentValue ?? ''}' == '${parent ?? ''}').toList();
    }
    return source;
  }

  Future<void> pickImage(String key) async {
    final files = await FilePicker.pickFiles(type: FileType.image, allowMultiple: false);
    if (files.isEmpty) return;
    setState(() => _images[key] = files.first);
  }

  Future<String?> uploadImage(String key, PlatformFile file) async {
    final path = file.path;
    if (path == null || !File(path).existsSync()) return null;
    final form = FormData.fromMap({
      'resource': widget.config.key,
      'image': await MultipartFile.fromFile(path, filename: file.name),
    });
    final payload = await ApiClient.instance.multipart('/api/uploads/r2', form);
    final data = Map<String, dynamic>.from(payload['data'] as Map);
    return '${data['storageUrl'] ?? data['url'] ?? ''}';
  }

  Future<void> save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { saving = true; error = null; });
    try {
      final data = <String, dynamic>{};
      for (final field in widget.config.fields) {
        if (field.type == 'checkbox') {
          data[field.key] = _checks[field.key] ?? false;
        } else if (field.type == 'multicheck') {
          data[field.key] = (_multis[field.key] ?? {}).map((e) => int.tryParse(e) ?? e).toList();
        } else if (field.type == 'select') {
          data[field.key] = _selects[field.key] ?? '';
        } else if (field.type == 'image') {
          final selected = _images[field.key];
          if (selected != null) {
            final url = await uploadImage(field.key, selected);
            if (url != null && url.isNotEmpty) data[field.key] = url;
          } else if (widget.initial != null && widget.initial![field.key] != null) {
            data[field.key] = widget.initial![field.key];
          }
        } else {
          data[field.key] = _text[field.key]?.text.trim() ?? '';
        }
      }
      dynamic payload;
      if (editing) {
        payload = await ApiClient.instance.patch('/api/crud', data: {'resource': widget.config.key, 'id': widget.initial!['id'], 'data': data});
      } else {
        payload = await ApiClient.instance.post('/api/crud', data: {'resource': widget.config.key, 'data': data});
      }
      if (!mounted) return;
      Navigator.pop(context, '${payload['message'] ?? 'Data berhasil disimpan.'}');
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> chooseDate(FormFieldConfig field) async {
    final current = DateTime.tryParse((_text[field.key]?.text ?? '').replaceFirst(' ', 'T')) ?? DateTime.now();
    final picked = await showDatePicker(context: context, firstDate: DateTime(1900), lastDate: DateTime(2100), initialDate: current);
    if (picked == null) return;
    if (field.type == 'datetime-local') {
      final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
      final t = time ?? const TimeOfDay(hour: 0, minute: 0);
      _text[field.key]!.text = '${picked.year.toString().padLeft(4,'0')}-${picked.month.toString().padLeft(2,'0')}-${picked.day.toString().padLeft(2,'0')}T${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}';
    } else {
      _text[field.key]!.text = '${picked.year.toString().padLeft(4,'0')}-${picked.month.toString().padLeft(2,'0')}-${picked.day.toString().padLeft(2,'0')}';
    }
    setState(() {});
  }

  Widget buildField(FormFieldConfig field) {
    if (field.type == 'checkbox') {
      return SwitchListTile.adaptive(
        value: _checks[field.key] ?? false,
        onChanged: saving ? null : (v) => setState(() => _checks[field.key] = v),
        contentPadding: EdgeInsets.zero,
        title: Text(field.label, style: const TextStyle(fontWeight: FontWeight.w600)),
      );
    }
    if (field.type == 'multicheck') {
      final opts = optionsFor(field);
      final selected = _multis[field.key] ?? <String>{};
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(field.label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, children: opts.map((o) => FilterChip(
            label: Text(o.label),
            selected: selected.contains('${o.value}'),
            onSelected: saving ? null : (v) => setState(() {
              if (v) { selected.add('${o.value}'); } else { selected.remove('${o.value}'); }
              _multis[field.key] = selected;
            }),
          )).toList()),
        ],
      );
    }
    if (field.type == 'select') {
      final options = optionsFor(field);
      final selected = _selects[field.key];
      final valid = options.any((o) => '${o.value}' == selected) ? selected : null;
      return DropdownButtonFormField<String>(
        value: valid,
        isExpanded: true,
        decoration: InputDecoration(labelText: field.label),
        items: options.map((o) => DropdownMenuItem(value: '${o.value}', child: Text(o.label, overflow: TextOverflow.ellipsis))).toList(),
        onChanged: saving ? null : (v) {
          setState(() {
            _selects[field.key] = v;
            for (final child in widget.config.fields.where((x) => x.dependsOn == field.key)) {
              _selects[child.key] = null;
            }
          });
        },
        validator: (v) => field.required && (v == null || v.isEmpty) ? '${field.label} wajib diisi.' : null,
      );
    }
    if (field.type == 'image') {
      final existing = '${widget.initial?[field.key] ?? ''}';
      final selected = _images[field.key];
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: saving ? null : () => pickImage(field.key),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.paperBlue, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.portalBorder)),
          child: Row(children: [
            const Icon(Icons.image_outlined, color: AppColors.tealDark), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(field.label, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(selected?.name ?? (existing.isNotEmpty ? 'Gambar saat ini tersedia. Ketuk untuk mengganti.' : 'Ketuk untuk memilih gambar.'), style: const TextStyle(fontSize: 12, color: AppColors.inkSoft)),
            ])),
          ]),
        ),
      );
    }

    final c = _text[field.key]!;
    final isDate = field.type == 'date' || field.type == 'datetime-local';
    return TextFormField(
      controller: c,
      readOnly: isDate,
      onTap: isDate ? () => chooseDate(field) : null,
      minLines: field.type == 'textarea' ? 4 : 1,
      maxLines: field.type == 'textarea' ? 8 : 1,
      keyboardType: field.type == 'number' ? const TextInputType.numberWithOptions(decimal: true, signed: true) : field.type == 'email' ? TextInputType.emailAddress : field.type == 'url' ? TextInputType.url : TextInputType.text,
      decoration: InputDecoration(labelText: field.label, hintText: field.placeholder, suffixIcon: isDate ? const Icon(Icons.calendar_month_outlined) : null),
      validator: (v) {
        if (field.required && (v == null || v.trim().isEmpty)) return '${field.label} wajib diisi.';
        if (field.type == 'number' && v != null && v.trim().isNotEmpty) {
          final n = num.tryParse(v.replaceAll(',', '.'));
          if (n == null) return 'Masukkan angka yang valid.';
          if (field.min != null && n < field.min!) return 'Minimal ${field.min}.';
          if (field.max != null && n > field.max!) return 'Maksimal ${field.max}.';
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(editing ? 'Edit ${widget.config.label}' : 'Tambah ${widget.config.label}')),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (error != null) Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)), child: Text(error!, style: TextStyle(color: Colors.red.shade800))),
                for (final field in widget.config.fields) ...[buildField(field), const SizedBox(height: 12)],
                const SizedBox(height: 6),
                ElevatedButton.icon(onPressed: saving ? null : save, icon: saving ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Icon(Icons.save_outlined), label: Text(saving ? 'Menyimpan…' : 'Simpan')),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      );
}
