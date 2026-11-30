import 'package:flutter/foundation.dart';
import '../../models/gestopago/pago_response.dart';
import '../../services/historial_service.dart';

class HistorialProvider extends ChangeNotifier {
  final HistorialService _historialService;

  List<PagoServicioResponse> _movimientos = [];
  bool _isLoading = false;
  String? _errorMessage;
  int? _lastClienteId;
  String? _lastNumeroCuenta;

  List<PagoServicioResponse> get movimientos => _movimientos;
  List<PagoServicioResponse> get comprasExitosas =>
      _movimientos.where((c) => c.isExitosa).toList();
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  HistorialProvider({HistorialService? historialService})
      : _historialService = historialService ?? HistorialService();

  /// Consulta los movimientos del cliente/cuenta desde el backend
  Future<void> cargarHistorial({int? clienteId, String? numeroCuenta}) async {
    if (clienteId != null) _lastClienteId = clienteId;
    if (numeroCuenta != null) _lastNumeroCuenta = numeroCuenta;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final list = await _historialService.obtenerMovimientos(
        clienteId: _lastClienteId,
        numeroCuenta: _lastNumeroCuenta,
      );
      _movimientos = list;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> limpiar() async {
    await _historialService.limpiarHistorial();
    _movimientos = [];
    _lastClienteId = null;
    _lastNumeroCuenta = null;
    notifyListeners();
  }
}