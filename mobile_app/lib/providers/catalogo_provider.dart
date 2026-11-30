import 'package:flutter/foundation.dart';
import '../../models/gestopago/producto_item.dart';
import '../../services/catalogo_service.dart';

class CatalogoProvider extends ChangeNotifier {
  static const List<String> categoriasWeb = [
    'TELEFONÍA',
    'SERVICIOS',
    'INTERNET/TV',
    'ENTRETENIMIENTO',
  ];

  final CatalogoService _catalogoService;

  List<ProductoItem> _todosLosProductos = [];
  List<ProductoItem> _productosFiltrados = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _filtroTexto = '';
  String? _categoriaSeleccionada;

  List<ProductoItem> get productos => _productosFiltrados;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get filtroTexto => _filtroTexto;
  String? get categoriaSeleccionada => _categoriaSeleccionada;
  List<String> get categoriasDisponibles => categoriasWeb;

  CatalogoProvider({CatalogoService? catalogoService})
      : _catalogoService = catalogoService ?? CatalogoService();

  String clasificarCategoria(String? servicio) {
    final s = (servicio ?? '').toUpperCase().trim();
    if (s.isEmpty) return 'SERVICIOS';

    if (s.contains('TEL') ||
        s.contains('MOVIL') ||
        s.contains('MÓVIL') ||
        s.contains('RECARGA') ||
        s.contains('BAIT') ||
        s.contains('DIRI') ||
        s.contains('FREEDOMPOP') ||
        s.contains('FLASH') ||
        s.contains('WEEX') ||
        s.contains('VIRGIN') ||
        s.contains('PILLOPHONE') ||
        s.contains('COMPARTFON') ||
        s.contains('BIGCEL') ||
        s.contains('MACROPAY') ||
        s.contains('AIRALO') ||
        s.contains('NEOWAY') ||
        s.contains('BENEFI')) {
      return 'TELEFONÍA';
    }

    if (s.contains('INTERNET') ||
        s.contains('TV') ||
        s.contains('CABLE') ||
        s.contains('DISH') ||
        s.contains('SKY') ||
        s.contains('IZZI') ||
        s.contains('MEGACABLE') ||
        s.contains('TOTALPLAY') ||
        s.contains('ENLACE') ||
        s.contains('BLUETELECOM')) {
      return 'INTERNET/TV';
    }

    if (s.contains('GAME') ||
        s.contains('XBOX') ||
        s.contains('PLAYSTATION') ||
        s.contains('NINTENDO') ||
        s.contains('STEAM') ||
        s.contains('ROBLOX') ||
        s.contains('FREE FIRE') ||
        s.contains('CALL OF DUTY') ||
        s.contains('BLIZZARD') ||
        s.contains('CINE') ||
        s.contains('SPOTIFY') ||
        s.contains('NETFLIX') ||
        s.contains('DISNEY') ||
        s.contains('AMAZON') ||
        s.contains('ACUARIO') ||
        s.contains('ENTRETENIMIENTO') ||
        s.contains('JUEGO')) {
      return 'ENTRETENIMIENTO';
    }

    return 'SERVICIOS';
  }

  Future<void> cargarProductos() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final lista = await _catalogoService.obtenerProductos();
      _todosLosProductos = lista;
      _aplicarFiltros();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  void filtrarPorTexto(String query) {
    _filtroTexto = query.toLowerCase().trim();
    _aplicarFiltros();
    notifyListeners();
  }

  void filtrarPorCategoria(String? categoria) {
    if (categoria == null || categoria == 'TODOS') {
      _categoriaSeleccionada = null;
    } else if (_categoriaSeleccionada == categoria) {
      _categoriaSeleccionada = null;
    } else {
      _categoriaSeleccionada = categoria;
    }
    _aplicarFiltros();
    notifyListeners();
  }

  void _aplicarFiltros() {
    final catActiva = (_categoriaSeleccionada ?? 'TODOS').toUpperCase();

    _productosFiltrados = _todosLosProductos.where((p) {
      final catProducto = clasificarCategoria(p.servicio);
      final matchCat = catActiva == 'TODOS' || catProducto == catActiva;
      final matchText = _filtroTexto.isEmpty ||
          p.producto.toLowerCase().contains(_filtroTexto) ||
          p.servicio.toLowerCase().contains(_filtroTexto);
      return matchCat && matchText;
    }).toList();
  }
}