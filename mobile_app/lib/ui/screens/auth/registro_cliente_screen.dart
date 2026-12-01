import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../../config/app_config.dart';
import '../../../models/onboarding/cliente_create_request.dart';
import '../../../services/cliente_service.dart';
import '../../../services/domicilio_service.dart';

class RegistroClienteScreen extends StatefulWidget {
  const RegistroClienteScreen({super.key});

  @override
  State<RegistroClienteScreen> createState() => _RegistroClienteScreenState();
}

class _RegistroClienteScreenState extends State<RegistroClienteScreen> {
  static const Color _bgDark = Color(0xFF0B1120);
  static const Color _cardDark = Color(0xFF111827);
  static const Color _surfaceDark = Color(0xFF0F172A);
  static const Color _inputDark = Color(0xFF1F2937);
  static const Color _borderDark = Color(0xFF374151);
  static const Color _blueAccent = Color(0xFF2563EB);
  static const Color _greenOk = Color(0xFF10B981);

  static const List<String> _estadosMexico = [
    'Aguascalientes',
    'Baja California',
    'Baja California Sur',
    'Campeche',
    'Chiapas',
    'Chihuahua',
    'Ciudad de México',
    'Coahuila',
    'Colima',
    'Durango',
    'Estado de México',
    'Guanajuato',
    'Guerrero',
    'Hidalgo',
    'Jalisco',
    'Michoacán',
    'Morelos',
    'Nayarit',
    'Nuevo León',
    'Oaxaca',
    'Puebla',
    'Querétaro',
    'Quintana Roo',
    'San Luis Potosí',
    'Sinaloa',
    'Sonora',
    'Tabasco',
    'Tamaulipas',
    'Tlaxcala',
    'Veracruz',
    'Yucatán',
    'Zacatecas',
  ];

  static const List<String> _ocupaciones = [
    'Empleado',
    'Independiente / Freelancer',
    'Empresario',
    'Estudiante',
    'Comerciante',
    'Profesionista',
    'Jubilado',
  ];

  static const Map<String, double> _rangosIngreso = {
    'Menos de \$10,000': 8000.00,
    '\$10,000 - \$20,000': 15000.00,
    '\$20,001 - \$40,000': 30000.00,
    'Más de \$40,000': 50000.00,
  };

  static final RegExp _nombreRegex = RegExp(r'^[A-Za-zÁÉÍÓÚáéíóúÑñ ]{2,50}$');
  static final RegExp _curpRegex = RegExp(
    r'^[A-Z][AEIOUX][A-Z]{2}\d{2}(0[1-9]|1[0-2])(0[1-9]|[12]\d|3[01])[HM](AS|BC|BS|CC|CL|CM|CS|CH|DF|DG|GT|GR|HG|JC|MC|MN|MS|NT|NL|OC|PL|QT|QR|SP|SL|SR|TC|TS|TL|VZ|YN|ZS|NE)[B-DF-HJ-NP-TV-Z]{3}[A-Z0-9]\d$',
  );
  static final RegExp _rfcRegex = RegExp(r'^[A-ZÑ&]{3,4}\d{6}[A-Z0-9]{3}$');
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _formKey = GlobalKey<FormState>();
  final _clienteService = ClienteService();

  int _currentStep = 0;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _stepError;

  final Map<String, String?> _liveErrors = {};
  final Map<String, String?> _dupErrors = {
    'curp': null,
    'rfc': null,
    'correo': null,
  };
  final Map<String, bool> _dupChecking = {
    'curp': false,
    'rfc': false,
    'correo': false,
  };
  Timer? _dupDebounce;

  // Paso 1
  final _primerNombreController = TextEditingController();
  final _segundoNombreController = TextEditingController();
  final _apellidoPaternoController = TextEditingController();
  final _apellidoMaternoController = TextEditingController();
  final _fechaNacimientoController = TextEditingController();
  String? _sexo;
  String? _estadoCivil;

  // Paso 2
  final _curpController = TextEditingController();
  final _rfcController = TextEditingController();
  final _telefonoMovilController = TextEditingController();
  final _correoController = TextEditingController();
  String? _ocupacion;
  String? _rangoIngresoKey;

  // Paso 3
  final _codigoPostalController = TextEditingController();
  String? _estadoSeleccionado;
  String? _municipioSeleccionado;
  String? _coloniaSeleccionada;
  List<String> _municipiosDisponibles = [];
  List<String> _coloniasDisponibles = [];
  bool _municipioManual = false;
  bool _coloniaManual = false;
  String _cpStatus = '';
  bool _cpLoading = false;
  String _ultimoCpConsultado = '';
  final _municipioController = TextEditingController();
  final _coloniaController = TextEditingController();
  final _calleController = TextEditingController();
  final _numeroExteriorController = TextEditingController();
  final _numeroInteriorController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _dupDebounce?.cancel();
    _primerNombreController.dispose();
    _segundoNombreController.dispose();
    _apellidoPaternoController.dispose();
    _apellidoMaternoController.dispose();
    _fechaNacimientoController.dispose();
    _curpController.dispose();
    _rfcController.dispose();
    _telefonoMovilController.dispose();
    _correoController.dispose();
    _codigoPostalController.dispose();
    _municipioController.dispose();
    _coloniaController.dispose();
    _calleController.dispose();
    _numeroExteriorController.dispose();
    _numeroInteriorController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _seleccionarFecha() async {
    final now = DateTime.now();
    final initial = DateTime(now.year - 20, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1920),
      lastDate: now,
    );
    if (picked != null) {
      final y = picked.year.toString().padLeft(4, '0');
      final m = picked.month.toString().padLeft(2, '0');
      final d = picked.day.toString().padLeft(2, '0');
      setState(() {
        _fechaNacimientoController.text = '$y-$m-$d';
      });
      _touchCampo('fechaNacimiento');
    }
  }

  bool _esMayorDeEdad(String fecha) {
    final parsed = DateTime.tryParse(fecha);
    if (parsed == null) return false;
    final hoy = DateTime.now();
    int edad = hoy.year - parsed.year;
    if (hoy.month < parsed.month ||
        (hoy.month == parsed.month && hoy.day < parsed.day)) {
      edad--;
    }
    return edad >= 18;
  }

  bool _pwdHasLen(String p) => p.length >= 8 && p.length <= 12;
  bool _pwdHasUpper(String p) => RegExp(r'[A-Z]').hasMatch(p);
  bool _pwdHasLower(String p) => RegExp(r'[a-z]').hasMatch(p);
  bool _pwdHasDigit(String p) => RegExp(r'[0-9]').hasMatch(p);
  bool _pwdHasSymbol(String p) => RegExp(r'[^A-Za-z0-9]').hasMatch(p);

  String? _validarCampoEnVivo(String campo) {
    switch (campo) {
      case 'primerNombre':
        final v = _primerNombreController.text.trim();
        if (v.isEmpty) return 'El primer nombre es obligatorio (2-50 caracteres).';
        if (!_nombreRegex.hasMatch(v)) return 'Debe tener entre 2 y 50 letras.';
        return null;

      case 'segundoNombre':
        final v = _segundoNombreController.text.trim();
        if (v.isNotEmpty && !_nombreRegex.hasMatch(v)) {
          return 'Debe tener entre 2 y 50 letras.';
        }
        return null;

      case 'apellidoPaterno':
        final v = _apellidoPaternoController.text.trim();
        if (v.isEmpty) return 'El apellido paterno es obligatorio (2-50 caracteres).';
        if (!_nombreRegex.hasMatch(v)) return 'Debe tener entre 2 y 50 letras.';
        return null;

      case 'apellidoMaterno':
        final v = _apellidoMaternoController.text.trim();
        if (v.isEmpty) return 'El apellido materno es obligatorio (2-50 caracteres).';
        if (!_nombreRegex.hasMatch(v)) return 'Debe tener entre 2 y 50 letras.';
        return null;

      case 'fechaNacimiento':
        final f = _fechaNacimientoController.text.trim();
        if (f.isEmpty) return 'La fecha de nacimiento es obligatoria.';
        if (!_esMayorDeEdad(f)) return 'Debes ser mayor de 18 años.';
        return null;

      case 'sexo':
        return _sexo == null ? 'Selecciona tu sexo.' : null;

      case 'estadoCivil':
        return _estadoCivil == null ? 'Selecciona tu estado civil.' : null;

      case 'curp':
        final c = _curpController.text.trim().toUpperCase();
        if (c.isEmpty) return 'La CURP es obligatoria.';
        if (!_curpRegex.hasMatch(c)) return 'Formato de CURP inválido (18 caracteres).';
        if (_dupErrors['curp'] != null) return _dupErrors['curp'];
        return null;

      case 'rfc':
        final r = _rfcController.text.trim().toUpperCase();
        if (r.isEmpty) return 'El RFC es obligatorio.';
        if (!_rfcRegex.hasMatch(r)) return 'RFC inválido (12 o 13 caracteres).';
        if (_dupErrors['rfc'] != null) return _dupErrors['rfc'];
        return null;

      case 'telefono':
        final t = _telefonoMovilController.text.trim();
        if (t.isEmpty) return 'El teléfono móvil es obligatorio.';
        if (!RegExp(r'^\d{10}$').hasMatch(t)) return 'Debe tener exactamente 10 dígitos.';
        return null;

      case 'correo':
        final em = _correoController.text.trim();
        if (em.isEmpty) return 'El correo electrónico es obligatorio.';
        if (!_emailRegex.hasMatch(em)) return 'Ingresa un correo electrónico válido.';
        if (_dupErrors['correo'] != null) return _dupErrors['correo'];
        return null;

      case 'ocupacion':
        return _ocupacion == null ? 'Selecciona tu ocupación.' : null;

      case 'ingreso':
        return _rangoIngresoKey == null ? 'Selecciona tu rango de ingreso.' : null;

      case 'cp':
        final cp = _codigoPostalController.text.trim();
        if (cp.isEmpty) return 'El código postal es obligatorio.';
        if (!RegExp(r'^\d{5}$').hasMatch(cp)) return 'Debe tener exactamente 5 dígitos.';
        return null;

      case 'estado':
        return _estadoSeleccionado == null ? 'Selecciona tu estado.' : null;

      case 'municipio':
        return _municipioController.text.trim().isEmpty
            ? 'Ingresa tu alcaldía o municipio.'
            : null;

      case 'colonia':
        return _coloniaController.text.trim().isEmpty
            ? 'Ingresa tu colonia.'
            : null;

      case 'calle':
        return _calleController.text.trim().isEmpty ? 'Ingresa tu calle.' : null;

      case 'numExt':
        return _numeroExteriorController.text.trim().isEmpty
            ? 'Ingresa el número exterior.'
            : null;

      case 'password':
        final p = _passwordController.text;
        if (p.isEmpty) return 'La contraseña es obligatoria (8-12 caracteres).';
        if (!_pwdHasLen(p) ||
            !_pwdHasUpper(p) ||
            !_pwdHasLower(p) ||
            !_pwdHasDigit(p) ||
            !_pwdHasSymbol(p)) {
          return 'Cumple todos los requisitos de seguridad (8-12 car.).';
        }
        return null;

      case 'confirmPassword':
        final cpwd = _confirmPasswordController.text;
        if (cpwd.isEmpty) return 'Confirma tu contraseña.';
        if (cpwd != _passwordController.text) return 'Las contraseñas no coinciden.';
        return null;

      default:
        return null;
    }
  }

  void _touchCampo(String campo) {
    setState(() {
      _liveErrors[campo] = _validarCampoEnVivo(campo);
      _stepError = null;
    });
  }

  void _programarVerificacionDuplicado(String tipo, String valor) {
    _dupDebounce?.cancel();
    setState(() {
      _dupErrors[tipo] = null;
      _liveErrors[tipo] = _validarCampoEnVivo(tipo);
    });

    final limpio = tipo == 'correo'
        ? valor.trim().toLowerCase()
        : valor.trim().toUpperCase();
    if (tipo == 'curp' && !_curpRegex.hasMatch(limpio)) return;
    if (tipo == 'rfc' && !_rfcRegex.hasMatch(limpio)) return;
    if (tipo == 'correo' && !_emailRegex.hasMatch(limpio)) return;

    _dupDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() => _dupChecking[tipo] = true);
      try {
        final uri = Uri.parse(
          '${AppConfig.baseUrl}/clientes/disponibilidad?campo=$tipo&valor=${Uri.encodeComponent(limpio)}',
        );
        final res = await http.get(uri).timeout(const Duration(seconds: 8));
        if (!mounted) return;
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body);
          final existe = body is Map &&
              (body['existe'] == true ||
                  body['registrado'] == true ||
                  body['disponible'] == false);
          if (existe) {
            final label = tipo == 'curp'
                ? 'Esta CURP ya está registrada.'
                : (tipo == 'rfc'
                    ? 'Este RFC ya está registrado.'
                    : 'Este correo electrónico ya está registrado.');
            setState(() {
              _dupErrors[tipo] = label;
              _liveErrors[tipo] = label;
            });
          }
        }
      } catch (_) {
        // No bloquea si el endpoint aún no está expuesto en el backend
      } finally {
        if (mounted) setState(() => _dupChecking[tipo] = false);
      }
    });
  }

  String? _validarPaso(int step) {
    final campos = step == 0
        ? [
            'primerNombre',
            'segundoNombre',
            'apellidoPaterno',
            'apellidoMaterno',
            'fechaNacimiento',
            'sexo',
            'estadoCivil',
          ]
        : step == 1
            ? ['curp', 'rfc', 'telefono', 'correo', 'ocupacion', 'ingreso']
            : [
                'cp',
                'estado',
                'municipio',
                'colonia',
                'calle',
                'numExt',
                'password',
                'confirmPassword',
              ];

    String? primerError;
    setState(() {
      for (final c in campos) {
        final err = _validarCampoEnVivo(c);
        _liveErrors[c] = err;
        primerError ??= err;
      }
    });
    return primerError;
  }

  Future<void> _onCpInput(String cp) async {
    _touchCampo('cp');
    final clean = cp.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.length < 5) {
      setState(() {
        _cpStatus = '';
        _ultimoCpConsultado = '';
      });
      return;
    }
    if (clean == _ultimoCpConsultado) return;
    _ultimoCpConsultado = clean;
    setState(() {
      _cpLoading = true;
      _cpStatus = 'Consultando C.P. en México...';
    });
    final resultado = await DomicilioService.buscarPorCodigoPostal(clean);
    if (!mounted) return;
    if (resultado != null && resultado.estado.isNotEmpty) {
      _aplicarResultadoPostal(resultado);
      final resumen = resultado.municipio.isNotEmpty
          ? '${resultado.municipio}, ${resultado.estado}'
          : '${resultado.estado} (selecciona o escribe tu municipio)';
      setState(() {
        _cpLoading = false;
        _cpStatus = '✓ C.P. $clean localizado: $resumen';
      });
      _touchCampo('estado');
      _touchCampo('municipio');
      _touchCampo('colonia');
    } else {
      setState(() {
        _cpLoading = false;
        _cpStatus =
            'C.P. no encontrado en línea. Selecciona Estado/Municipio o usa "Otra / Ingresar manualmente".';
      });
    }
  }

  void _aplicarResultadoPostal(ResultadoPostal r) {
    setState(() {
      _estadoSeleccionado = r.estado;
      _municipiosDisponibles = DomicilioService.municipiosDe(r.estado);
      if (r.municipio.isNotEmpty && !_municipiosDisponibles.contains(r.municipio)) {
        _municipiosDisponibles = [r.municipio, ..._municipiosDisponibles];
      }
      _municipioSeleccionado = r.municipio.isNotEmpty ? r.municipio : null;
      _municipioController.text = r.municipio;
      _municipioManual = false;

      _coloniasDisponibles = r.colonias.isNotEmpty
          ? r.colonias
          : (r.municipio.isNotEmpty ? DomicilioService.coloniasDe(r.estado, r.municipio) : []);
      _coloniaSeleccionada = _coloniasDisponibles.isNotEmpty ? _coloniasDisponibles.first : null;
      _coloniaController.text = _coloniaSeleccionada ?? '';
      _coloniaManual = _coloniasDisponibles.isEmpty && r.municipio.isNotEmpty;
    });
  }

  void _onEstadoChange(String? estado) {
    if (estado == null) return;
    setState(() {
      _estadoSeleccionado = estado;
      _municipiosDisponibles = DomicilioService.municipiosDe(estado);
      _municipioSeleccionado = null;
      _municipioController.clear();
      _municipioManual = false;
      _coloniasDisponibles = [];
      _coloniaSeleccionada = null;
      _coloniaController.clear();
      _coloniaManual = false;
    });
    _touchCampo('estado');
    _touchCampo('municipio');
    _touchCampo('colonia');
  }

  void _onMunicipioChange(String? mun) {
    if (mun == DomicilioService.manualValue) {
      setState(() {
        _municipioManual = true;
        _municipioSeleccionado = null;
        _municipioController.clear();
        _coloniasDisponibles = [];
        _coloniaSeleccionada = null;
        _coloniaController.clear();
        _coloniaManual = true;
      });
      _touchCampo('municipio');
      _touchCampo('colonia');
      return;
    }
    if (mun == null) return;
    final colonias = DomicilioService.coloniasDe(_estadoSeleccionado ?? '', mun);
    final cpSugerido = DomicilioService.cpDe(_estadoSeleccionado ?? '', mun);
    setState(() {
      _municipioSeleccionado = mun;
      _municipioManual = false;
      _municipioController.text = mun;
      _coloniasDisponibles = colonias;
      _coloniaSeleccionada = colonias.isNotEmpty ? colonias.first : null;
      _coloniaController.text = colonias.isNotEmpty ? colonias.first : '';
      _coloniaManual = colonias.isEmpty;
      if (_codigoPostalController.text.trim().isEmpty && cpSugerido.isNotEmpty) {
        _codigoPostalController.text = cpSugerido;
        _ultimoCpConsultado = cpSugerido;
        _cpStatus = 'C.P. sugerido ($cpSugerido) para $mun';
      }
    });
    _touchCampo('municipio');
    _touchCampo('colonia');
    if (_codigoPostalController.text.trim().isNotEmpty) {
      _touchCampo('cp');
    }
  }

  void _onColoniaChange(String? col) {
    if (col == DomicilioService.manualValue) {
      setState(() {
        _coloniaManual = true;
        _coloniaSeleccionada = null;
        _coloniaController.clear();
      });
      _touchCampo('colonia');
      return;
    }
    if (col == null) return;
    setState(() {
      _coloniaSeleccionada = col;
      _coloniaManual = false;
      _coloniaController.text = col;
    });
    _touchCampo('colonia');
  }

  void _siguientePaso() {
    final err = _validarPaso(_currentStep);
    if (err != null) {
      setState(() => _stepError = err);
      return;
    }
    setState(() {
      _stepError = null;
      _currentStep++;
    });
  }

  void _pasoAnterior() {
    if (_currentStep > 0) {
      setState(() {
        _stepError = null;
        _currentStep--;
      });
    }
  }

  Future<void> _onSolicitarApertura() async {
    final err = _validarPaso(2);
    if (err != null) {
      setState(() => _stepError = err);
      return;
    }

    setState(() {
      _stepError = null;
      _isLoading = true;
    });

    final request = ClienteCreateRequest(
      primerNombre: _primerNombreController.text.trim(),
      segundoNombre: _segundoNombreController.text.trim().isEmpty
          ? null
          : _segundoNombreController.text.trim(),
      apellidoPaterno: _apellidoPaternoController.text.trim(),
      apellidoMaterno: _apellidoMaternoController.text.trim(),
      curp: _curpController.text.trim().toUpperCase(),
      rfc: _rfcController.text.trim().toUpperCase(),
      correo: _correoController.text.trim(),
      fechaNacimiento: _fechaNacimientoController.text.trim(),
      telefonoMovil: _telefonoMovilController.text.trim(),
      telefonoAlternativo: null,
      sexo: _sexo!,
      estadoCivil: _estadoCivil!,
      nacionalidad: 'Mexicana',
      ocupacion: _ocupacion!,
      empresa: 'No especificada',
      ingresoMensual: _rangosIngreso[_rangoIngresoKey!]!,
      domicilio: DomicilioDto(
        calle: _calleController.text.trim(),
        numeroExterior: _numeroExteriorController.text.trim(),
        numeroInterior: _numeroInteriorController.text.trim().isEmpty
            ? null
            : _numeroInteriorController.text.trim(),
        colonia: _coloniaController.text.trim(),
        municipio: _municipioController.text.trim(),
        estado: _estadoSeleccionado!,
        pais: 'México',
        codigoPostal: _codigoPostalController.text.trim(),
      ),
      password: _passwordController.text,
    );

    try {
      final ok = await _clienteService.registrarCliente(request);
      if (!mounted) return;
      setState(() => _isLoading = false);

      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '¡Solicitud de apertura bancaria exitosa! Ya puedes iniciar sesión con tu correo y contraseña.',
            ),
            backgroundColor: _greenOk,
          ),
        );
        Navigator.pop(context);
      } else {
        setState(() {
          _stepError =
              'No se pudo completar la solicitud. Verifica tus datos o intenta más tarde.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _stepError = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      });
    }
  }

  InputDecoration _darkInputDecoration(
    String label, {
    String? hint,
    Widget? suffixIcon,
    String? errorText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixIcon: suffixIcon,
      errorText: errorText,
      errorMaxLines: 2,
      errorStyle: const TextStyle(color: Color(0xFFF87171), fontSize: 11),
      filled: true,
      fillColor: _inputDark,
      labelStyle: const TextStyle(color: Color(0xFFD1D5DB), fontSize: 13),
      hintStyle: const TextStyle(color: Color(0xFF6B7280), fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _borderDark),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _borderDark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _blueAccent, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFF87171)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFF87171), width: 1.8),
      ),
    );
  }

  Widget _buildStepIndicator(int stepIndex, String label) {
    final bool isCompleted = stepIndex < _currentStep;
    final bool isActive = stepIndex == _currentStep;

    Color circleColor = _inputDark;
    Color borderColor = _borderDark;
    Color textColor = const Color(0xFF9CA3AF);

    if (isCompleted) {
      circleColor = _greenOk;
      borderColor = const Color(0xFF34D399);
      textColor = const Color(0xFF34D399);
    } else if (isActive) {
      circleColor = _blueAccent;
      borderColor = const Color(0xFF60A5FA);
      textColor = const Color(0xFF60A5FA);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor, width: 1.5),
          ),
          alignment: Alignment.center,
          child: isCompleted
              ? const Icon(Icons.check, size: 16, color: Colors.white)
              : Text(
                  '${stepIndex + 1}',
                  style: TextStyle(
                    color: isActive ? Colors.white : const Color(0xFF9CA3AF),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: textColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildStepper() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        color: _surfaceDark,
        border: Border(bottom: BorderSide(color: Color(0xFF1F2937))),
      ),
      child: Row(
        children: [
          _buildStepIndicator(0, '1 Personal'),
          Expanded(
            child: Container(
              height: 2,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: _currentStep > 0 ? _greenOk : const Color(0xFF1F2937),
            ),
          ),
          _buildStepIndicator(1, '2 Identidad'),
          Expanded(
            child: Container(
              height: 2,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: _currentStep > 1 ? _greenOk : const Color(0xFF1F2937),
            ),
          ),
          _buildStepIndicator(2, '3 Domicilio'),
        ],
      ),
    );
  }

  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Paso 1 de 3: Datos Personales',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _primerNombreController,
                style: const TextStyle(color: Colors.white),
                onChanged: (_) => _touchCampo('primerNombre'),
                decoration: _darkInputDecoration(
                  'Primer Nombre *',
                  hint: 'Juan',
                  errorText: _liveErrors['primerNombre'],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _segundoNombreController,
                style: const TextStyle(color: Colors.white),
                onChanged: (_) => _touchCampo('segundoNombre'),
                decoration: _darkInputDecoration(
                  'Segundo Nombre',
                  hint: 'Opcional',
                  errorText: _liveErrors['segundoNombre'],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _apellidoPaternoController,
                style: const TextStyle(color: Colors.white),
                onChanged: (_) => _touchCampo('apellidoPaterno'),
                decoration: _darkInputDecoration(
                  'Apellido Paterno *',
                  hint: 'Gómez',
                  errorText: _liveErrors['apellidoPaterno'],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _apellidoMaternoController,
                style: const TextStyle(color: Colors.white),
                onChanged: (_) => _touchCampo('apellidoMaterno'),
                decoration: _darkInputDecoration(
                  'Apellido Materno *',
                  hint: 'López',
                  errorText: _liveErrors['apellidoMaterno'],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _fechaNacimientoController,
          readOnly: true,
          onTap: _seleccionarFecha,
          style: const TextStyle(color: Colors.white),
          decoration: _darkInputDecoration(
            'Fecha de Nacimiento (Mayor de 18 años) *',
            hint: 'YYYY-MM-DD',
            errorText: _liveErrors['fechaNacimiento'],
            suffixIcon: IconButton(
              icon: const Icon(Icons.calendar_today, color: Color(0xFF9CA3AF)),
              onPressed: _seleccionarFecha,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _sexo,
                dropdownColor: _cardDark,
                style: const TextStyle(color: Colors.white),
                decoration: _darkInputDecoration('Sexo *', errorText: _liveErrors['sexo']),
                items: const [
                  DropdownMenuItem(value: 'H', child: Text('Hombre')),
                  DropdownMenuItem(value: 'M', child: Text('Mujer')),
                ],
                onChanged: (v) {
                  setState(() => _sexo = v);
                  _touchCampo('sexo');
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _estadoCivil,
                dropdownColor: _cardDark,
                style: const TextStyle(color: Colors.white),
                decoration: _darkInputDecoration(
                  'Estado Civil *',
                  errorText: _liveErrors['estadoCivil'],
                ),
                items: const [
                  DropdownMenuItem(value: 'S', child: Text('Soltero(a)')),
                  DropdownMenuItem(value: 'C', child: Text('Casado(a)')),
                  DropdownMenuItem(value: 'D', child: Text('Divorciado(a)')),
                  DropdownMenuItem(value: 'V', child: Text('Viudo(a)')),
                  DropdownMenuItem(value: 'U', child: Text('Unión Libre')),
                ],
                onChanged: (v) {
                  setState(() => _estadoCivil = v);
                  _touchCampo('estadoCivil');
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        ElevatedButton(
          onPressed: _siguientePaso,
          style: ElevatedButton.styleFrom(
            backgroundColor: _blueAccent,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text(
            'Continuar a Identidad Oficial →',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Paso 2 de 3: Identidad Fiscal y Contacto',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _curpController,
                maxLength: 18,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(color: Colors.white),
                onChanged: (v) {
                  final upper = v.toUpperCase();
                  if (v != upper) {
                    _curpController.value = TextEditingValue(
                      text: upper,
                      selection: TextSelection.collapsed(offset: upper.length),
                    );
                  }
                  _programarVerificacionDuplicado('curp', upper);
                },
                decoration: _darkInputDecoration(
                  'CURP (18 caracteres) *',
                  hint: 'GOGL800101HMNLRR09',
                  errorText: _liveErrors['curp'],
                  suffixIcon: _dupChecking['curp'] == true
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF60A5FA),
                            ),
                          ),
                        )
                      : null,
                ).copyWith(counterText: ''),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _rfcController,
                maxLength: 13,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(color: Colors.white),
                onChanged: (v) {
                  final upper = v.toUpperCase();
                  if (v != upper) {
                    _rfcController.value = TextEditingValue(
                      text: upper,
                      selection: TextSelection.collapsed(offset: upper.length),
                    );
                  }
                  _programarVerificacionDuplicado('rfc', upper);
                },
                decoration: _darkInputDecoration(
                  'RFC (12-13 car.) *',
                  hint: 'GOGJ800101ABC',
                  errorText: _liveErrors['rfc'],
                  suffixIcon: _dupChecking['rfc'] == true
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF60A5FA),
                            ),
                          ),
                        )
                      : null,
                ).copyWith(counterText: ''),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _telefonoMovilController,
          keyboardType: TextInputType.phone,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 10,
          style: const TextStyle(color: Colors.white),
          onChanged: (_) => _touchCampo('telefono'),
          decoration: _darkInputDecoration(
            'Teléfono Móvil (10 dígitos) *',
            hint: '5512345678',
            errorText: _liveErrors['telefono'],
          ).copyWith(counterText: ''),
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _correoController,
          keyboardType: TextInputType.emailAddress,
          style: const TextStyle(color: Colors.white),
          onChanged: (v) => _programarVerificacionDuplicado('correo', v),
          decoration: _darkInputDecoration(
            'Correo Electrónico *',
            hint: 'usuario@correo.com',
            errorText: _liveErrors['correo'],
            suffixIcon: _dupChecking['correo'] == true
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF60A5FA),
                      ),
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _ocupacion,
                isExpanded: true,
                dropdownColor: _cardDark,
                style: const TextStyle(color: Colors.white),
                decoration: _darkInputDecoration(
                  'Ocupación *',
                  errorText: _liveErrors['ocupacion'],
                ),
                items: _ocupaciones
                    .map(
                      (o) => DropdownMenuItem(
                        value: o,
                        child: Text(o, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  setState(() => _ocupacion = v);
                  _touchCampo('ocupacion');
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _rangoIngresoKey,
                isExpanded: true,
                dropdownColor: _cardDark,
                style: const TextStyle(color: Colors.white),
                decoration: _darkInputDecoration(
                  'Rango de Ingreso *',
                  errorText: _liveErrors['ingreso'],
                ),
                items: _rangosIngreso.keys
                    .map(
                      (k) => DropdownMenuItem(
                        value: k,
                        child: Text(k, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  setState(() => _rangoIngresoKey = v);
                  _touchCampo('ingreso');
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            OutlinedButton(
              onPressed: _pasoAnterior,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: _borderDark),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Atrás'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _siguientePaso,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blueAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text(
                  'Continuar a Domicilio →',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPwdReqItem(String label, bool met) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: met ? _greenOk : _inputDark,
            border: Border.all(
              color: met ? const Color(0xFF34D399) : const Color(0xFF4B5563),
            ),
          ),
          child: met
              ? const Icon(Icons.check, size: 11, color: Colors.white)
              : null,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: met ? const Color(0xFF34D399) : const Color(0xFF9CA3AF),
            fontWeight: met ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  Widget _buildStep3() {
    final pwd = _passwordController.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Paso 3 de 3: Domicilio y Acceso',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _codigoPostalController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 5,
                style: const TextStyle(color: Colors.white),
                onChanged: _onCpInput,
                decoration: _darkInputDecoration(
                  'C.P. (5 dígitos) *',
                  hint: '01234',
                  errorText: _liveErrors['cp'],
                  suffixIcon: _cpLoading
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF60A5FA),
                            ),
                          ),
                        )
                      : null,
                ).copyWith(counterText: ''),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<String>(
                key: ValueKey('estado_$_estadoSeleccionado'),
                initialValue: _estadoSeleccionado,
                isExpanded: true,
                dropdownColor: _cardDark,
                style: const TextStyle(color: Colors.white),
                decoration: _darkInputDecoration(
                  'Estado *',
                  errorText: _liveErrors['estado'],
                ),
                hint: const Text(
                  'Selecciona',
                  style: TextStyle(color: Color(0xFF6B7280)),
                ),
                items: _estadosMexico
                    .map(
                      (e) => DropdownMenuItem(
                        value: e,
                        child: Text(e, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: _onEstadoChange,
              ),
            ),
          ],
        ),

        if (_cpStatus.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            _cpStatus,
            style: TextStyle(
              fontSize: 11,
              color: _cpStatus.startsWith('✓')
                  ? const Color(0xFF34D399)
                  : const Color(0xFFFBBF24),
            ),
          ),
        ],
        const SizedBox(height: 14),

        if (!_municipioManual && _municipiosDisponibles.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            key: ValueKey('mun_${_estadoSeleccionado}_$_municipioSeleccionado'),
            initialValue: _municipioSeleccionado,
            isExpanded: true,
            dropdownColor: _cardDark,
            style: const TextStyle(color: Colors.white),
            decoration: _darkInputDecoration(
              'Alcaldía / Municipio *',
              errorText: _liveErrors['municipio'],
            ),
            hint: const Text(
              'Selecciona alcaldía / municipio',
              style: TextStyle(color: Color(0xFF6B7280)),
            ),
            items: [
              ..._municipiosDisponibles.map(
                (m) => DropdownMenuItem(
                  value: m,
                  child: Text(m, overflow: TextOverflow.ellipsis),
                ),
              ),
              const DropdownMenuItem(
                value: '__MANUAL__',
                child: Text(
                  'Otra / Ingresar manualmente',
                  style: TextStyle(color: Color(0xFF60A5FA)),
                ),
              ),
            ],
            onChanged: _onMunicipioChange,
          ),
        ] else ...[
          TextFormField(
            controller: _municipioController,
            style: const TextStyle(color: Colors.white),
            onChanged: (_) => _touchCampo('municipio'),
            decoration: _darkInputDecoration(
              'Alcaldía / Municipio *',
              hint: 'Escribir alcaldía o municipio',
              errorText: _liveErrors['municipio'],
              suffixIcon: _municipioManual
                  ? IconButton(
                      icon: const Icon(Icons.list, color: Color(0xFF60A5FA), size: 20),
                      tooltip: 'Volver al selector',
                      onPressed: () {
                        setState(() {
                          _municipioManual = false;
                          _municipioController.clear();
                        });
                        _touchCampo('municipio');
                      },
                    )
                  : null,
            ),
          ),
        ],
        const SizedBox(height: 14),

        if (!_coloniaManual && _coloniasDisponibles.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            key: ValueKey('col_${_municipioSeleccionado}_$_coloniaSeleccionada'),
            initialValue: _coloniaSeleccionada,
            isExpanded: true,
            dropdownColor: _cardDark,
            style: const TextStyle(color: Colors.white),
            decoration: _darkInputDecoration(
              'Colonia *',
              errorText: _liveErrors['colonia'],
            ),
            hint: const Text(
              'Selecciona colonia',
              style: TextStyle(color: Color(0xFF6B7280)),
            ),
            items: [
              ..._coloniasDisponibles.map(
                (c) => DropdownMenuItem(
                  value: c,
                  child: Text(c, overflow: TextOverflow.ellipsis),
                ),
              ),
              const DropdownMenuItem(
                value: '__MANUAL__',
                child: Text(
                  'Otra / Ingresar manualmente',
                  style: TextStyle(color: Color(0xFF60A5FA)),
                ),
              ),
            ],
            onChanged: _onColoniaChange,
          ),
        ] else ...[
          TextFormField(
            controller: _coloniaController,
            style: const TextStyle(color: Colors.white),
            onChanged: (_) => _touchCampo('colonia'),
            decoration: _darkInputDecoration(
              'Colonia *',
              hint: 'Escribir colonia',
              errorText: _liveErrors['colonia'],
              suffixIcon: _coloniaManual && _coloniasDisponibles.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.list, color: Color(0xFF60A5FA), size: 20),
                      tooltip: 'Volver al selector',
                      onPressed: () {
                        setState(() {
                          _coloniaManual = false;
                          _coloniaController.clear();
                        });
                        _touchCampo('colonia');
                      },
                    )
                  : null,
            ),
          ),
        ],
        const SizedBox(height: 14),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _calleController,
                style: const TextStyle(color: Colors.white),
                onChanged: (_) => _touchCampo('calle'),
                decoration: _darkInputDecoration(
                  'Calle *',
                  hint: 'Av. Insurgentes',
                  errorText: _liveErrors['calle'],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                controller: _numeroExteriorController,
                style: const TextStyle(color: Colors.white),
                onChanged: (_) => _touchCampo('numExt'),
                decoration: _darkInputDecoration(
                  'Num. Ext. *',
                  hint: '123',
                  errorText: _liveErrors['numExt'],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                controller: _numeroInteriorController,
                style: const TextStyle(color: Colors.white),
                decoration: _darkInputDecoration('Num. Int.', hint: 'Opc.'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          maxLength: 12,
          style: const TextStyle(color: Colors.white),
          onChanged: (_) {
            setState(() {
              _liveErrors['password'] = _validarCampoEnVivo('password');
              if (_confirmPasswordController.text.isNotEmpty) {
                _liveErrors['confirmPassword'] =
                    _validarCampoEnVivo('confirmPassword');
              }
            });
          },
          decoration: _darkInputDecoration(
            'Contraseña de Acceso (8-12 car.) *',
            hint: '••••••••',
            errorText: _liveErrors['password'],
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                color: const Color(0xFF9CA3AF),
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ).copyWith(counterText: ''),
        ),
        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _surfaceDark,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF1F2937)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'REQUISITOS DE SEGURIDAD',
                style: TextStyle(
                  color: Color(0xFF9CA3AF),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  _buildPwdReqItem('8-12 caracteres', _pwdHasLen(pwd)),
                  _buildPwdReqItem('Mayúscula (A-Z)', _pwdHasUpper(pwd)),
                  _buildPwdReqItem('Minúscula (a-z)', _pwdHasLower(pwd)),
                  _buildPwdReqItem('Número (0-9)', _pwdHasDigit(pwd)),
                  _buildPwdReqItem(r'Símbolo (@,#,$, etc.)', _pwdHasSymbol(pwd)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        TextFormField(
          controller: _confirmPasswordController,
          obscureText: _obscureConfirmPassword,
          maxLength: 12,
          style: const TextStyle(color: Colors.white),
          onChanged: (_) => _touchCampo('confirmPassword'),
          decoration: _darkInputDecoration(
            'Confirmar Contraseña *',
            hint: '••••••••',
            errorText: _liveErrors['confirmPassword'],
            suffixIcon: IconButton(
              icon: Icon(
                _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                color: const Color(0xFF9CA3AF),
              ),
              onPressed: () => setState(
                () => _obscureConfirmPassword = !_obscureConfirmPassword,
              ),
            ),
          ).copyWith(counterText: ''),
        ),
        const SizedBox(height: 22),

        Row(
          children: [
            OutlinedButton(
              onPressed: _isLoading ? null : _pasoAnterior,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: _borderDark),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Atrás'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _isLoading ? null : _onSolicitarApertura,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blueAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Solicitar Apertura Bancaria',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Container(
            decoration: BoxDecoration(
              color: _cardDark,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF1F2937)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: const BoxDecoration(
                      color: _surfaceDark,
                      border: Border(bottom: BorderSide(color: Color(0xFF1F2937))),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => Navigator.pop(context),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: _inputDark,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: _borderDark),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.arrow_back, size: 15, color: Color(0xFF93C5FD)),
                                SizedBox(width: 6),
                                Text(
                                  'Solicitud de Apertura Bancaria',
                                  style: TextStyle(
                                    color: Color(0xFF93C5FD),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: _blueAccent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.account_balance,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Apertura de Cuenta Digital',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Proceso de Onboarding Oficial KYC',
                                    style: TextStyle(
                                      color: Color(0xFF9CA3AF),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  _buildStepper(),

                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_stepError != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Colors.red.shade400.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Text(
                              _stepError!,
                              style: TextStyle(color: Colors.red.shade200, fontSize: 13),
                            ),
                          ),
                        if (_currentStep == 0) _buildStep1(),
                        if (_currentStep == 1) _buildStep2(),
                        if (_currentStep == 2) _buildStep3(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}