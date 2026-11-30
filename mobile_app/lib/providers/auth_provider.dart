import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../models/auth/login_response.dart';
import '../../models/onboarding/cliente_response.dart';
import '../../models/onboarding/cuenta_response.dart';
import '../../services/auth_service.dart';
import '../../services/cliente_service.dart';

enum AuthStatus { unauthenticated, authenticating, requiring2FA, authenticated }

class AuthProvider extends ChangeNotifier {
  final AuthService _authService;
  final ClienteService _clienteService;
  final SecureStorageService _storage;

  AuthStatus _status = AuthStatus.unauthenticated;
  bool _isLoading = false;
  String? _errorMessage;
  String? _sessionInvalidatedMessage;

  String? _currentEmail;
  int? _clienteId;
  int? _usuarioId;
  ClienteResponse? _cliente;
  List<CuentaResponse> _cuentas = [];
  CuentaResponse? _cuentaSeleccionada;
  bool _nipConfigurado = false;

  AuthStatus get status => _status;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get requires2FA => _status == AuthStatus.requiring2FA;
  String? get errorMessage => _errorMessage;
  String? get sessionInvalidatedMessage => _sessionInvalidatedMessage;
  String? get currentEmail => _currentEmail;
  int? get clienteId => _clienteId;
  int? get usuarioId => _usuarioId ?? _clienteId;
  ClienteResponse? get cliente => _cliente;
  List<CuentaResponse> get cuentas => _cuentas;
  CuentaResponse? get cuentaSeleccionada => _cuentaSeleccionada;
  bool get nipConfigurado => _nipConfigurado;

  AuthProvider({
    AuthService? authService,
    ClienteService? clienteService,
    SecureStorageService? storage,
  })  : _authService = authService ?? AuthService(),
        _clienteService = clienteService ?? ClienteService(),
        _storage = storage ?? SecureStorageService();

  Map<String, dynamic>? _decodificarJwt(String? token) {
    try {
      if (token == null || token.isEmpty) return null;
      final parts = token.split('.');
      if (parts.length < 2) return null;
      String normalized = parts[1].replaceAll('-', '+').replaceAll('_', '/');
      while (normalized.length % 4 != 0) {
        normalized += '=';
      }
      final decoded = utf8.decode(base64Decode(normalized));
      final map = jsonDecode(decoded);
      return map is Map<String, dynamic> ? map : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _resolverIdentidadDesdeToken() async {
    final token = await _storage.getToken() ?? await _storage.getPreAuthToken();
    final claims = _decodificarJwt(token);
    if (claims == null) return;

    final correoClaim = claims['correo']?.toString() ?? claims['email']?.toString();
    if ((_currentEmail == null || _currentEmail!.isEmpty) &&
        correoClaim != null &&
        correoClaim.isNotEmpty) {
      _currentEmail = correoClaim;
      await _storage.saveCorreo(correoClaim);
    }

    final rawCli = claims['clienteId'] ?? claims['idCliente'] ?? claims['sub'];
    final parsedCli = int.tryParse(rawCli?.toString() ?? '');
    if (parsedCli != null && parsedCli > 0) {
      _clienteId = parsedCli;
      await _storage.saveClienteId(parsedCli);
    }

    final rawUsr = claims['usuarioId'] ?? claims['idUsuario'] ?? claims['userId'] ?? claims['sub'];
    final parsedUsr = int.tryParse(rawUsr?.toString() ?? '');
    if (parsedUsr != null && parsedUsr > 0) {
      _usuarioId = parsedUsr;
    }
  }

  Future<void> checkAuthStatus() async {
    final hasToken = await _authService.isAuthenticated();
    if (hasToken) {
      _currentEmail = await _storage.getCorreo();
      _clienteId = await _storage.getClienteId();
      await _resolverIdentidadDesdeToken();
      _status = AuthStatus.authenticated;
      notifyListeners();
      await cargarDatosClienteYCuentas();
    } else {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  Future<bool> login(String correo, String password) async {
    _isLoading = true;
    _errorMessage = null;
    _sessionInvalidatedMessage = null;
    notifyListeners();

    try {
      final LoginResponse response = await _authService.login(correo, password);
      _currentEmail = correo;
      await _resolverIdentidadDesdeToken();

      if (response.requiere2FA) {
        _status = AuthStatus.requiring2FA;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _status = AuthStatus.authenticated;
        _isLoading = false;
        notifyListeners();
        await cargarDatosClienteYCuentas();
        return true;
      }
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> verificar2fa(String codigoOtp) async {
    if (_currentEmail == null) {
      _errorMessage = 'Correo no especificado para validación 2FA.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _authService.verificar2fa(_currentEmail!, codigoOtp);
      if (response.token != null) {
        await _resolverIdentidadDesdeToken();
        _status = AuthStatus.authenticated;
        _isLoading = false;
        notifyListeners();
        await cargarDatosClienteYCuentas();
        return true;
      } else {
        _errorMessage = response.mensaje ?? 'No se recibió token de acceso.';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> cargarDatosClienteYCuentas() async {
    try {
      await _resolverIdentidadDesdeToken();
      final idTarget = _clienteId ?? await _storage.getClienteId();

      final cuentasObtenidas = await _clienteService.obtenerCuentas(
        clienteId: idTarget,
        correo: _currentEmail,
      );
      if (cuentasObtenidas.isNotEmpty) {
        _cuentas = cuentasObtenidas;
        final guardada = await _storage.getNumeroCuenta();
        _cuentaSeleccionada = _cuentas.firstWhere(
          (c) => c.numeroCuenta == guardada,
          orElse: () => _cuentas.first,
        );
        await _storage.saveNumeroCuenta(_cuentaSeleccionada!.numeroCuenta);
      }

      if (idTarget != null && idTarget > 0) {
        final cli = await _clienteService.obtenerClientePorId(
          idTarget,
          correo: _currentEmail,
        );
        if (cli != null) {
          _cliente = cli;
          _clienteId = cli.id;
          await _storage.saveClienteId(cli.id);
          if (cli.cuentas.isNotEmpty && _cuentas.isEmpty) {
            _cuentas = cli.cuentas
                .where((c) => c.clienteId == null || c.clienteId == cli.id)
                .toList();
            if (_cuentas.isNotEmpty) {
              _cuentaSeleccionada = _cuentas.first;
              await _storage.saveNumeroCuenta(_cuentaSeleccionada!.numeroCuenta);
            }
          }
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  void seleccionarCuenta(CuentaResponse cuenta) {
    _cuentaSeleccionada = cuenta;
    _storage.saveNumeroCuenta(cuenta.numeroCuenta);
    notifyListeners();
  }

  /// Alterna estatus visual ACTIVA / BLOQUEADA de la tarjeta/cuenta seleccionada
  void toggleBloqueoTarjeta() {
    if (_cuentaSeleccionada == null) return;
    final bloquear = !_cuentaSeleccionada!.isBloqueada;
    final nuevoEstatus = bloquear ? 'BLOQUEADA' : 'ACTIVA';
    final actualizada = _cuentaSeleccionada!.copyWith(estatus: nuevoEstatus);

    _cuentaSeleccionada = actualizada;
    _cuentas = _cuentas
        .map((c) => c.numeroCuenta == actualizada.numeroCuenta ? actualizada : c)
        .toList();
    notifyListeners();
  }

  /// Guarda el nuevo NIP de 4 dígitos mediante PUT /usuarios/{id}/pin
  Future<void> guardarNip(String nuevoPin, {String? pinActual}) async {
    final targetId = usuarioId;
    if (targetId == null || targetId <= 0) {
      throw Exception('No se pudo identificar el usuario de la sesión activa.');
    }
    await _clienteService.cambiarPinUsuario(
      usuarioId: targetId,
      nuevoPin: nuevoPin,
      pinActual: pinActual,
    );
    _nipConfigurado = true;
    notifyListeners();
  }

  void clearSessionInvalidatedMessage() {
    _sessionInvalidatedMessage = null;
    notifyListeners();
  }

  Future<void> handleSessionInvalidated(String mensaje) async {
    _sessionInvalidatedMessage = mensaje;
    await _limpiarEstadoYSesionSegura();
  }

  Future<void> logout() async {
    await _limpiarEstadoYSesionSegura();
  }

  Future<void> _limpiarEstadoYSesionSegura() async {
    await _authService.logout();
    _status = AuthStatus.unauthenticated;
    _currentEmail = null;
    _clienteId = null;
    _usuarioId = null;
    _cliente = null;
    _cuentas = [];
    _cuentaSeleccionada = null;
    _nipConfigurado = false;
    _isLoading = false;
    notifyListeners();
  }
}