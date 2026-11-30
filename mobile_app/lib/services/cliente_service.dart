import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../config/app_config.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_exceptions.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../models/onboarding/cliente_create_request.dart';
import '../../models/onboarding/cliente_response.dart';
import '../../models/onboarding/cuenta_response.dart';

class ClienteService {
  final ApiClient _apiClient;
  final SecureStorageService _storage;

  ClienteService({ApiClient? apiClient, SecureStorageService? storage})
      : _apiClient = apiClient ?? ApiClient(),
        _storage = storage ?? SecureStorageService();

  /// Registra un nuevo cliente mediante POST /clientes
  /// Lanza un mensaje descriptivo si el backend rechaza o valida algún campo.
  Future<bool> registrarCliente(ClienteCreateRequest request) async {
    try {
      final responseJson = await _apiClient.post(
        AppConfig.registrarClienteEndpoint,
        body: request.toJson(),
        requiresAuth: false,
      );
      return responseJson != null;
    } on ValidationException catch (e) {
      throw Exception(_limpiarMensaje(e.message));
    } on ServerException catch (e) {
      throw Exception(_limpiarMensaje(e.message));
    } on NetworkException catch (e) {
      throw Exception(_limpiarMensaje(e.message));
    } catch (e) {
      throw Exception(_limpiarMensaje(e.toString()));
    }
  }

  String _limpiarMensaje(String raw) {
    final cleaned = raw.replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
    return cleaned.isNotEmpty
        ? cleaned
        : 'No se pudo completar la solicitud. Verifica tus datos o intenta más tarde.';
  }

  /// Consulta los datos del cliente por ID o correo (POST /clientes/consultar)
  Future<ClienteResponse?> obtenerClientePorId(int clienteId, {String? correo}) async {
    try {
      final body = <String, dynamic>{
        'id': clienteId,
        'clienteId': clienteId,
        if (correo != null && correo.isNotEmpty) 'correo': correo,
      };
      final responseJson = await _apiClient.post(
        AppConfig.buscarClienteEndpoint,
        body: body,
        requiresAuth: true,
      );

      if (responseJson is Map<String, dynamic>) {
        return ClienteResponse.fromJson(responseJson);
      }
    } catch (_) {}
    return null;
  }

  /// Consulta cuentas y filtra las del cliente autenticado (POST /cuentas/buscar)
  Future<List<CuentaResponse>> obtenerCuentas({int? clienteId, String? correo}) async {
    try {
      final body = <String, dynamic>{
        if (correo != null && correo.isNotEmpty) 'correo': correo,
        if (clienteId != null && clienteId > 0) 'clienteId': clienteId,
      };
      final responseJson = await _apiClient.post(
        AppConfig.listarCuentasEndpoint,
        body: body,
        requiresAuth: true,
      );

      if (responseJson is List) {
        final todas = responseJson
            .where((item) => item is Map)
            .map((item) => CuentaResponse.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList();

        if (clienteId != null && clienteId > 0) {
          final propias = todas.where((c) => c.clienteId == clienteId).toList();
          final propiasActivas = propias.where((c) => c.isActiva).toList();
          if (propiasActivas.isNotEmpty) return propiasActivas;
          if (propias.isNotEmpty) return propias;
        }

        final activas = todas.where((c) => c.isActiva).toList();
        return activas.isNotEmpty ? activas : todas;
      }
    } catch (_) {}
    return [];
  }

  /// Actualiza el NIP de 4 dígitos del usuario (PUT /usuarios/{id}/pin)
  Future<void> cambiarPinUsuario({
    required int usuarioId,
    required String nuevoPin,
    String? pinActual,
  }) async {
    final token = await _storage.getToken();
    final base = AppConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/usuarios/$usuarioId/pin');

    final payload = <String, dynamic>{
      'pin': nuevoPin,
      if (pinActual != null && pinActual.trim().isNotEmpty)
        'pinActual': pinActual.trim(),
    };

    final response = await http
        .put(
          uri,
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
            'Accept': 'application/json',
            if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode(payload),
        )
        .timeout(AppConfig.requestTimeout);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    String mensaje = 'No se pudo actualizar el NIP (${response.statusCode}).';
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          mensaje = decoded['mensaje']?.toString() ??
              decoded['message']?.toString() ??
              mensaje;
        }
      } catch (_) {}
    }
    throw Exception(mensaje);
  }
}
