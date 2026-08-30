import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_config.dart';
import 'mobile_session_store.dart';

/// Network image loader khusus SI PARIK.
///
/// Untuk gambar Cloudflare R2, widget mencoba beberapa URL secara berurutan:
/// 1. proxy web SI PARIK (/api/uploads/r2),
/// 2. URL r2.dev yang sudah tersimpan di database (jika ada),
/// 3. Public Development URL bucket R2 SI PARIK.
///
/// URL non-R2 tetap diperlakukan seperti Image.network biasa.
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
  late List<String> _candidates;
  int _index = 0;
  bool _advanceScheduled = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void didUpdateWidget(covariant ResilientNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.src != widget.src) _reset();
  }

  void _reset() {
    _candidates = AppConfig.imageCandidates(widget.src);
    _index = 0;
    _advanceScheduled = false;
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

  @override
  Widget build(BuildContext context) {
    if (_candidates.isEmpty) {
      final error = StateError('URL gambar kosong.');
      return widget.errorBuilder?.call(context, error, null) ??
          const SizedBox.shrink();
    }

    final url = _candidates[_index];
    final headers = <String, String>{
      'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
      'User-Agent': 'SI-PARIK-Flutter/1.3.3',
      'Referer': '${AppConfig.secureWebBaseUrl}/',
    };

    // File pengajuan R2 (/api/uploads/r2/submission) bersifat privat. Web
    // Next.js mengotorisasi GET menggunakan cookie appekraf_session. Token sesi
    // yang diterbitkan saat login mobile sama dengan nilai cookie web tersebut,
    // jadi kirimkan Cookie (dan Authorization untuk kompatibilitas endpoint
    // mobile) HANYA ketika gambar berasal dari origin SI PARIK sendiri.
    // Jangan pernah mengirim token ke r2.dev, Google avatar, atau host eksternal.
    final uri = Uri.tryParse(url);
    final webUri = Uri.tryParse(AppConfig.secureWebBaseUrl);
    final sameSiParikOrigin = uri != null &&
        webUri != null &&
        uri.scheme == webUri.scheme &&
        uri.host.toLowerCase() == webUri.host.toLowerCase() &&
        uri.port == webUri.port;
    final token = MobileSessionStore.instance.webSessionToken?.trim() ?? '';
    if (sameSiParikOrigin && token.isNotEmpty) {
      headers['Cookie'] = '${AppConfig.sessionCookieName}=$token';
      headers['Authorization'] = 'Bearer $token';
    }

    return Image.network(
      url,
      key: ValueKey<String>('r2-image-$_index-$url'),
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      alignment: widget.alignment,
      repeat: widget.repeat,
      filterQuality: widget.filterQuality,
      headers: headers,
      loadingBuilder: widget.loadingBuilder,
      errorBuilder: (context, error, stackTrace) {
        if (kDebugMode) {
          debugPrint(
            '[SI PARIK image] gagal kandidat ${_index + 1}/${_candidates.length}: '
            '$url -> $error',
          );
        }
        if (_index < _candidates.length - 1) {
          _scheduleAdvance(error, stackTrace);
          return const SizedBox.shrink();
        }
        return widget.errorBuilder?.call(context, error, stackTrace) ??
            const SizedBox.shrink();
      },
    );
  }
}
