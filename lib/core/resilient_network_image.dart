import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_config.dart';

/// Network image loader untuk versi MySQL/API.
///
/// Tetap memakai backend MySQL sebagai sumber data. Widget ini hanya membuat
/// URL gambar lebih tahan terhadap referensi relatif / object-key R2 dan ikut
/// mengirim cookie sesi ke origin backend ketika gambar memang dilindungi.
class ResilientNetworkImage extends StatefulWidget {
  final String src;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final AlignmentGeometry alignment;
  final ImageRepeat repeat;
  final FilterQuality filterQuality;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;
  final ImageLoadingBuilder? loadingBuilder;

  const ResilientNetworkImage(
    this.src, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.repeat = ImageRepeat.noRepeat,
    this.filterQuality = FilterQuality.medium,
    this.errorBuilder,
    this.loadingBuilder,
  });

  @override
  State<ResilientNetworkImage> createState() => _ResilientNetworkImageState();
}

class _ResilientNetworkImageState extends State<ResilientNetworkImage> {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  late List<String> _candidates;
  int _index = 0;
  String _sessionToken = '';
  bool _advanceScheduled = false;

  @override
  void initState() {
    super.initState();
    _reset();
    _loadSession();
  }

  @override
  void didUpdateWidget(covariant ResilientNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.src != widget.src) _reset();
  }

  Future<void> _loadSession() async {
    final token = (await _storage.read(key: 'session_token') ?? '').trim();
    if (mounted && token != _sessionToken) setState(() => _sessionToken = token);
  }

  void _reset() {
    _candidates = _imageCandidates(widget.src);
    _index = 0;
    _advanceScheduled = false;
  }

  List<String> _imageCandidates(String source) {
    final value = source.trim();
    if (value.isEmpty || value == 'null') return const [];
    final result = <String>[];
    void add(String v) {
      final x = v.trim();
      if (x.isNotEmpty && !result.contains(x)) result.add(x);
    }

    final base = Uri.tryParse(AppConfig.apiBaseUrl);
    String? r2KeyFrom(String raw) {
      final parsed = Uri.tryParse(raw);
      String path = parsed != null && parsed.hasScheme ? parsed.path : raw;
      try { path = Uri.decodeComponent(path); } catch (_) {}
      path = path.replaceFirst(RegExp(r'^/+'), '');
      final marker = 'appekraf/';
      final index = path.indexOf(marker);
      if (index < 0) return null;
      final key = path.substring(index);
      if (key.contains('..') || key.contains('\\')) return null;
      return key;
    }

    void addProxyForKey(String? key) {
      if (base == null || key == null || key.isEmpty) return;
      add(base.resolve('/api/uploads/r2').replace(queryParameters: {'key': key}).toString());
    }

    final uri = Uri.tryParse(value);
    if (uri != null && uri.hasScheme) {
      final host = uri.host.toLowerCase();
      final apiHost = base?.host.toLowerCase();
      final looksLikeR2 = host == 'r2.dev' ||
          host.endsWith('.r2.dev') ||
          host == 'r2.cloudflarestorage.com' ||
          host.endsWith('.r2.cloudflarestorage.com');
      final sameApiHost = apiHost != null && host == apiHost;
      if (looksLikeR2 || sameApiHost) addProxyForKey(r2KeyFrom(value));
      add(value);
    } else if (value.startsWith('/')) {
      if (base != null) add(base.resolve(value).toString());
      addProxyForKey(r2KeyFrom(value));
    } else if (value.startsWith('appekraf/')) {
      addProxyForKey(value);
      if (base != null) add(base.resolve('/$value').toString());
    } else {
      if (base != null) add(base.resolve('/$value').toString());
    }

    return result;
  }

  void _scheduleAdvance(Object error, StackTrace? stackTrace) {
    if (_advanceScheduled || _index >= _candidates.length - 1) return;
    _advanceScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _index += 1;
        _advanceScheduled = false;
      });
    });
  }

  Map<String, String> _headersFor(String url) {
    final headers = <String, String>{
      'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
      'User-Agent': 'SI-PARIK-Flutter-MySQL/1.3.3',
    };
    final uri = Uri.tryParse(url);
    final api = Uri.tryParse(AppConfig.apiBaseUrl);
    final sameOrigin = uri != null &&
        api != null &&
        uri.scheme == api.scheme &&
        uri.host.toLowerCase() == api.host.toLowerCase() &&
        uri.port == api.port;
    if (sameOrigin) {
      headers['Referer'] = '${AppConfig.apiBaseUrl}/';
      if (_sessionToken.isNotEmpty) {
        headers['Cookie'] = 'appekraf_session=$_sessionToken';
        headers['Authorization'] = 'Bearer $_sessionToken';
      }
    }
    return headers;
  }

  @override
  Widget build(BuildContext context) {
    if (_candidates.isEmpty) {
      final error = StateError('URL gambar kosong.');
      return widget.errorBuilder?.call(context, error, null) ?? const SizedBox.shrink();
    }

    final url = _candidates[_index];
    return Image.network(
      url,
      key: ValueKey<String>('mysql-image-$_index-$url-$_sessionToken'),
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      alignment: widget.alignment,
      repeat: widget.repeat,
      filterQuality: widget.filterQuality,
      headers: _headersFor(url),
      loadingBuilder: widget.loadingBuilder,
      errorBuilder: (context, error, stackTrace) {
        if (kDebugMode) {
          debugPrint('[SI PARIK image] kandidat ${_index + 1}/${_candidates.length} gagal: $url -> $error');
        }
        if (_index < _candidates.length - 1) {
          _scheduleAdvance(error, stackTrace);
          return const SizedBox.shrink();
        }
        return widget.errorBuilder?.call(context, error, stackTrace) ?? const SizedBox.shrink();
      },
    );
  }
}
