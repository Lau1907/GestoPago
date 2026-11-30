import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../core/api/api_client.dart';
import '../models/gestopago/pago_response.dart';

class HistorialService {
  final ApiClient _apiClient;
  static const String _keyHistorial = 'historial_movimientos_gestopago';

  HistorialService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  /// Guarda o actualiza un movimiento en la caché local persistente
  Future<void> registrarCompraExitosa(PagoServicioResponse pago) async {
    final comprasList = await _obtenerMovimientosLocales();

    final idx = comprasList.indexWhere((c) =>
        (c.idempotencyKey != null &&
            pago.idempotencyKey != null &&
            c.idempotencyKey == pago.idempotencyKey) ||
        (c.idTransaccion != null &&
            pago.idTransaccion != null &&
            c.idTransaccion == pago.idTransaccion));

    if (idx >= 0) {
      comprasList[idx] = pago;
    } else {
      comprasList.insert(0, pago);
    }

    final prefs = await SharedPreferences.getInstance();
    final rawList = comprasList.map((c) => c.toJson()).toList();
    await prefs.setString(_keyHistorial, jsonEncode(rawList));
  }

  /// Consulta los movimientos desde el backend (incluye EXITOSA y FALLIDA/RECHAZADA)
  /// y hace fallback a caché local si ocurre un error de conexión.
  Future<List<PagoServicioResponse>> obtenerMovimientos({
    int? clienteId,
    String? numeroCuenta,
  }) async {
    try {
      final body = <String, dynamic>{
        'soloExitosas': false,
        if (clienteId != null && clienteId > 0) 'clienteId': clienteId,
        if (numeroCuenta != null && numeroCuenta.isNotEmpty)
          'numeroCuenta': numeroCuenta,
      };

      final response = await _apiClient.post(
        AppConfig.historialPagosEndpoint,
        body: body,
        requiresAuth: true,
      );

      List<dynamic>? rawItems;
      if (response is List) {
        rawItems = response;
      } else if (response is Map<String, dynamic>) {
        final posibleLista = response['movimientos'] ??
            response['historial'] ??
            response['transacciones'] ??
            response['content'] ??
            response['data'];
        if (posibleLista is List) {
          rawItems = posibleLista;
        }
      }

      if (rawItems != null) {
        final list = rawItems
            .where((item) => item is Map)
            .map((item) =>
                PagoServicioResponse.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();

        final prefs = await SharedPreferences.getInstance();
        final rawList = list.map((c) => c.toJson()).toList();
        await prefs.setString(_keyHistorial, jsonEncode(rawList));

        return list;
      }
    } catch (_) {
      // Fallback a caché local ante falta de red o error temporal
    }

    return _obtenerMovimientosLocales();
  }

  /// Mantiene compatibilidad si algún código llama a obtenerComprasExitosas
  Future<List<PagoServicioResponse>> obtenerComprasExitosas({
    int? clienteId,
    String? numeroCuenta,
  }) async {
    final todos = await obtenerMovimientos(
      clienteId: clienteId,
      numeroCuenta: numeroCuenta,
    );
    return todos.where((p) => p.isExitosa).toList();
  }

  Future<List<PagoServicioResponse>> _obtenerMovimientosLocales() async {
    final prefs = await SharedPreferences.getInstance();
    final rawString = prefs.getString(_keyHistorial);

    if (rawString == null || rawString.trim().isEmpty) {
      return [];
    }

    try {
      final decoded = jsonDecode(rawString);
      if (decoded is List) {
        return decoded
            .where((item) => item is Map)
            .map((item) =>
                PagoServicioResponse.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();
      }
    } catch (_) {
      return [];
    }
    return [];
  }

  Future<void> limpiarHistorial() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyHistorial);
  }
}