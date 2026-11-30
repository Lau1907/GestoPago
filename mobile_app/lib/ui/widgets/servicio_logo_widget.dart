import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../models/gestopago/producto_item.dart';

class ServicioLogoWidget extends StatefulWidget {
  final ProductoItem producto;
  final double size;
  final IconData fallbackIcon;

  const ServicioLogoWidget({
    super.key,
    required this.producto,
    this.size = 48,
    this.fallbackIcon = Icons.payments_outlined,
  });

  @override
  State<ServicioLogoWidget> createState() => _ServicioLogoWidgetState();
}

class _ServicioLogoWidgetState extends State<ServicioLogoWidget> {
  static final Map<String, Uint8List> _cacheBytes = {};
  static final Set<String> _urlsFallidas = {};

  final SecureStorageService _storage = SecureStorageService();
  Uint8List? _bytes;
  bool _loading = false;
  bool _failed = false;

  String _resolverUrl() {
    if (widget.producto.idServicio > 0) {
      final base = AppConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
      return '$base/gestopago/servicios/logo/${widget.producto.idServicio}';
    }
    final raw = widget.producto.urlLogo?.trim() ?? '';
    if (raw.isEmpty) return '';
    if (raw.toLowerCase().contains('gestopago.portalventas.net/gestopago/logo/')) {
      return '';
    }
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    final base = AppConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
    return '$base/${raw.replaceFirst(RegExp(r'^/+'), '')}';
  }

  @override
  void initState() {
    super.initState();
    _cargarLogo();
  }

  @override
  void didUpdateWidget(covariant ServicioLogoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.producto.idServicio != widget.producto.idServicio ||
        oldWidget.producto.urlLogo != widget.producto.urlLogo) {
      _cargarLogo();
    }
  }

  Future<void> _cargarLogo() async {
    final url = _resolverUrl();
    if (url.isEmpty || _urlsFallidas.contains(url)) {
      if (mounted) {
        setState(() {
          _bytes = null;
          _loading = false;
          _failed = true;
        });
      }
      return;
    }

    if (_cacheBytes.containsKey(url)) {
      if (mounted) {
        setState(() {
          _bytes = _cacheBytes[url];
          _loading = false;
          _failed = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final token = await _storage.getToken();
      final headers = <String, String>{
        'Accept': 'image/*,*/*;q=0.8',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

      final resp = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 10));

      if (resp.statusCode >= 200 && resp.statusCode < 300 && resp.bodyBytes.isNotEmpty) {
        _cacheBytes[url] = resp.bodyBytes;
        if (mounted) {
          setState(() {
            _bytes = resp.bodyBytes;
            _loading = false;
            _failed = false;
          });
        }
        return;
      }
    } catch (_) {
      // Cae al fallback visual
    }

    _urlsFallidas.add(url);
    if (mounted) {
      setState(() {
        _bytes = null;
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool tieneImagen = _bytes != null && !_failed;
    final double innerPadding = tieneImagen ? 4.0 : 0.0;

    Widget child;
    if (tieneImagen) {
      child = Image.memory(
        _bytes!,
        width: widget.size - (innerPadding * 2),
        height: widget.size - (innerPadding * 2),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => Icon(
          widget.fallbackIcon,
          color: AppTheme.primaryLight,
          size: widget.size * 0.54,
        ),
      );
    } else if (_loading) {
      child = SizedBox(
        width: widget.size * 0.42,
        height: widget.size * 0.42,
        child: const CircularProgressIndicator(
          strokeWidth: 2,
          color: AppTheme.primaryLight,
        ),
      );
    } else {
      child = Icon(
        widget.fallbackIcon,
        color: AppTheme.primaryLight,
        size: widget.size * 0.54,
      );
    }

    return Container(
      width: widget.size,
      height: widget.size,
      padding: EdgeInsets.all(innerPadding),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tieneImagen
            ? Colors.white
            : AppTheme.primary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: tieneImagen
              ? Colors.white.withValues(alpha: 0.9)
              : AppTheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: child,
      ),
    );
  }
}