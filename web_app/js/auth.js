/**
 * Lógica de Autenticación, Registro KYC, 2FA y Control de Sesión Única ("WEB")
 */
const Auth = {
  _dupTimer: null,
  _dupCache: {},

  /**
   * Inicializa listeners y callbacks.
   */
  init() {
    if (typeof Domicilio !== 'undefined' && Domicilio.init) {
      Domicilio.init();
    }

    const registerForm = document.getElementById('register-form');
    if (registerForm) {
      registerForm.addEventListener('submit', (e) => {
        e.preventDefault();
        this.registrarCliente();
      });
    }

    ApiClient.onSessionInvalidated = (mensaje) => {
      this.mostrarModalSesionInvalida(mensaje);
    };

    const loginForm = document.getElementById('login-form');
    if (loginForm) {
      loginForm.addEventListener('submit', (e) => {
        e.preventDefault();
        this.login();
      });
    }

    const otpForm = document.getElementById('otp-form');
    if (otpForm) {
      otpForm.addEventListener('submit', (e) => {
        e.preventDefault();
        this.verificar2fa();
      });
    }

    this.initLiveValidation();
  },

  setLiveError(inputId, message) {
    const el = document.querySelector(`[data-live-error-for="${inputId}"]`);
    const input = document.getElementById(inputId);
    if (el) {
      el.textContent = message || '';
      el.style.display = message ? 'block' : 'none';
    }
    if (input) {
      input.classList.toggle('input-invalid', Boolean(message));
    }
  },

  validarCampoEnVivo(inputId) {
    const getVal = (id) => (document.getElementById(id)?.value || '').trim();
    const nombreRegex = /^[A-Za-zÁÉÍÓÚáéíóúÑñ ]{2,50}$/;
    const curpRegex = /^[A-Z][AEIOUX][A-Z]{2}\d{2}(0[1-9]|1[0-2])(0[1-9]|[12]\d|3[01])[HM](AS|BC|BS|CC|CL|CM|CS|CH|DF|DG|GT|GR|HG|JC|MC|MN|MS|NT|NL|OC|PL|QT|QR|SP|SL|SR|TC|TS|TL|VZ|YN|ZS|NE)[B-DF-HJ-NP-TV-Z]{3}[A-Z0-9]\d$/;
    const rfcRegex = /^[A-ZÑ&]{3,4}\d{6}[A-Z0-9]{3}$/;
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

    let msg = '';

    switch (inputId) {
      case 'register-primerNombre': {
        const v = getVal(inputId);
        if (!v) msg = 'El primer nombre es obligatorio (2-50 caracteres).';
        else if (!nombreRegex.test(v)) msg = 'Debe tener entre 2 y 50 letras.';
        break;
      }
      case 'register-segundoNombre': {
        const v = getVal(inputId);
        if (v && !nombreRegex.test(v)) msg = 'Debe tener entre 2 y 50 letras.';
        break;
      }
      case 'register-apellidoPaterno': {
        const v = getVal(inputId);
        if (!v) msg = 'El apellido paterno es obligatorio (2-50 caracteres).';
        else if (!nombreRegex.test(v)) msg = 'Debe tener entre 2 y 50 letras.';
        break;
      }
      case 'register-apellidoMaterno': {
        const v = getVal(inputId);
        if (!v) msg = 'El apellido materno es obligatorio (2-50 caracteres).';
        else if (!nombreRegex.test(v)) msg = 'Debe tener entre 2 y 50 letras.';
        break;
      }
      case 'register-fechaNacimiento': {
        const f = getVal(inputId);
        if (!f) {
          msg = 'La fecha de nacimiento es obligatoria.';
        } else {
          const dob = new Date(`${f}T00:00:00`);
          const hoy = new Date();
          let edad = hoy.getFullYear() - dob.getFullYear();
          const m = hoy.getMonth() - dob.getMonth();
          if (m < 0 || (m === 0 && hoy.getDate() < dob.getDate())) edad--;
          if (isNaN(dob.getTime()) || edad < 18) msg = 'Debes ser mayor de 18 años.';
        }
        break;
      }
      case 'register-sexo':
        if (!getVal(inputId)) msg = 'Selecciona tu sexo.';
        break;
      case 'register-estadoCivil':
        if (!getVal(inputId)) msg = 'Selecciona tu estado civil.';
        break;
      case 'register-curp': {
        const v = getVal(inputId).toUpperCase();
        if (!v) msg = 'La CURP es obligatoria.';
        else if (!curpRegex.test(v)) msg = 'Formato de CURP inválido (18 caracteres).';
        else if (this._dupCache[`curp:${v}`]) msg = 'Esta CURP ya está registrada.';
        break;
      }
      case 'register-rfc': {
        const v = getVal(inputId).toUpperCase();
        if (!v) msg = 'El RFC es obligatorio.';
        else if (!rfcRegex.test(v)) msg = 'RFC inválido (12 o 13 caracteres).';
        else if (this._dupCache[`rfc:${v}`]) msg = 'Este RFC ya está registrado.';
        break;
      }
      case 'register-telefonoMovil': {
        const v = getVal(inputId);
        if (!v) msg = 'El teléfono móvil es obligatorio.';
        else if (!/^\d{10}$/.test(v)) msg = 'Debe tener exactamente 10 dígitos.';
        break;
      }
      case 'register-correo': {
        const v = getVal(inputId);
        if (!v) msg = 'El correo electrónico es obligatorio.';
        else if (!emailRegex.test(v)) msg = 'Ingresa un correo electrónico válido.';
        else if (this._dupCache[`correo:${v.toLowerCase()}`]) {
          msg = 'Este correo electrónico ya está registrado.';
        }
        break;
      }
      case 'register-ocupacion':
        if (!getVal(inputId)) msg = 'Selecciona tu ocupación.';
        break;
      case 'register-ingresoMensual':
        if (!getVal(inputId)) msg = 'Selecciona tu rango de ingreso.';
        break;
      case 'register-codigoPostal': {
        const v = getVal(inputId);
        if (!v) msg = 'El código postal es obligatorio.';
        else if (!/^\d{5}$/.test(v)) msg = 'Debe tener exactamente 5 dígitos.';
        break;
      }
      case 'register-estado':
        if (!getVal(inputId)) msg = 'Selecciona tu estado.';
        break;
      case 'register-municipio':
      case 'register-municipio-select': {
        const mun = (typeof Domicilio !== 'undefined' && Domicilio.getMunicipio)
          ? Domicilio.getMunicipio()
          : getVal('register-municipio');
        if (!mun) msg = 'Ingresa tu alcaldía o municipio.';
        this.setLiveError('register-municipio', msg);
        return msg;
      }
      case 'register-colonia':
      case 'register-colonia-select': {
        const col = (typeof Domicilio !== 'undefined' && Domicilio.getColonia)
          ? Domicilio.getColonia()
          : getVal('register-colonia');
        if (!col) msg = 'Ingresa tu colonia.';
        this.setLiveError('register-colonia', msg);
        return msg;
      }
      case 'register-calle':
        if (!getVal(inputId)) msg = 'Ingresa tu calle.';
        break;
      case 'register-numeroExterior':
        if (!getVal(inputId)) msg = 'Ingresa el número exterior.';
        break;
      case 'register-password': {
        const pwd = document.getElementById(inputId)?.value || '';
        const c = this.evaluarPassword(pwd);
        this.actualizarRequisitosPassword(pwd);
        if (!pwd) msg = 'La contraseña es obligatoria (8-12 caracteres).';
        else if (!c.len || !c.upper || !c.lower || !c.digit || !c.symbol) {
          msg = 'Cumple todos los requisitos de seguridad (8-12 car.).';
        }
        this.validarCampoEnVivo('register-confirmPassword');
        break;
      }
      case 'register-confirmPassword': {
        const cpwd = document.getElementById(inputId)?.value || '';
        const pwd = document.getElementById('register-password')?.value || '';
        if (!cpwd) msg = 'Confirma tu contraseña.';
        else if (cpwd !== pwd) msg = 'Las contraseñas no coinciden.';
        break;
      }
    }

    this.setLiveError(inputId, msg);
    return msg;
  },

  verificarDuplicadoEnVivo(tipo, inputId) {
    this.validarCampoEnVivo(inputId);
    clearTimeout(this._dupTimer);

    const input = document.getElementById(inputId);
    if (!input) return;
    const valor = tipo === 'correo'
      ? input.value.trim().toLowerCase()
      : input.value.trim().toUpperCase();

    const curpRegex = /^[A-Z][AEIOUX][A-Z]{2}\d{2}(0[1-9]|1[0-2])(0[1-9]|[12]\d|3[01])[HM](AS|BC|BS|CC|CL|CM|CS|CH|DF|DG|GT|GR|HG|JC|MC|MN|MS|NT|NL|OC|PL|QT|QR|SP|SL|SR|TC|TS|TL|VZ|YN|ZS|NE)[B-DF-HJ-NP-TV-Z]{3}[A-Z0-9]\d$/;
    const rfcRegex = /^[A-ZÑ&]{3,4}\d{6}[A-Z0-9]{3}$/;
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

    if (tipo === 'curp' && !curpRegex.test(valor)) return;
    if (tipo === 'rfc' && !rfcRegex.test(valor)) return;
    if (tipo === 'correo' && !emailRegex.test(valor)) return;

    const cacheKey = `${tipo}:${valor}`;
    if (Object.prototype.hasOwnProperty.call(this._dupCache, cacheKey)) {
      this.validarCampoEnVivo(inputId);
      return;
    }

    this._dupTimer = setTimeout(async () => {
      try {
        const base = AppConfig.getBaseUrl();
        const url = `${base}/clientes/disponibilidad?campo=${encodeURIComponent(tipo)}&valor=${encodeURIComponent(valor)}`;
        const res = await fetch(url);
        if (!res.ok) return;
        const data = await res.json();
        const existe = Boolean(data?.existe || data?.registrado || data?.disponible === false);
        this._dupCache[cacheKey] = existe;
        this.validarCampoEnVivo(inputId);
      } catch (_) {
        // No interrumpe si el endpoint aún no existe en backend
      }
    }, 450);
  },

  initLiveValidation() {
    const ids = [
      'register-primerNombre', 'register-segundoNombre', 'register-apellidoPaterno',
      'register-apellidoMaterno', 'register-fechaNacimiento', 'register-sexo',
      'register-estadoCivil', 'register-curp', 'register-rfc', 'register-telefonoMovil',
      'register-correo', 'register-ocupacion', 'register-ingresoMensual',
      'register-codigoPostal', 'register-estado', 'register-municipio',
      'register-municipio-select', 'register-colonia', 'register-colonia-select',
      'register-calle', 'register-numeroExterior', 'register-password',
      'register-confirmPassword'
    ];

    ids.forEach((id) => {
      const el = document.getElementById(id);
      if (!el) return;
      const handler = () => {
        if (id === 'register-curp') this.verificarDuplicadoEnVivo('curp', id);
        else if (id === 'register-rfc') this.verificarDuplicadoEnVivo('rfc', id);
        else if (id === 'register-correo') this.verificarDuplicadoEnVivo('correo', id);
        else this.validarCampoEnVivo(id);
      };
      el.addEventListener('input', handler);
      el.addEventListener('change', handler);
    });
  },

  decodificarJwtPayload(token) {
    try {
      if (!token || typeof token !== 'string') return null;
      const parts = token.split('.');
      if (parts.length < 2) return null;
      let base64 = parts[1].replace(/-/g, '+').replace(/_/g, '/');
      while (base64.length % 4) base64 += '=';
      const jsonStr = decodeURIComponent(
        atob(base64)
          .split('')
          .map(c => '%' + ('00' + c.charCodeAt(0).toString(16)).slice(-2))
          .join('')
      );
      return JSON.parse(jsonStr);
    } catch (_) {
      return null;
    }
  },

  extraerClienteId(data, fallback = null) {
    if (data && typeof data === 'object') {
      const rawId =
        data.clienteId ??
        data.idCliente ??
        data.cliente_id ??
        data.cliente?.id ??
        data.cliente?.clienteId ??
        data.usuario?.clienteId ??
        data.usuario?.idCliente ??
        null;

      const parsedDirect = parseInt(rawId, 10);
      if (!isNaN(parsedDirect) && parsedDirect > 0) {
        return parsedDirect;
      }

      const jwtToken = data.token || data.tokenTemporal;
      const claims = this.decodificarJwtPayload(jwtToken);
      if (claims && claims.sub) {
        const parsedSub = parseInt(claims.sub, 10);
        if (!isNaN(parsedSub) && parsedSub > 0) {
          return parsedSub;
        }
      }
    }
    return fallback;
  },

  guardarClienteId(clienteId) {
    const parsed = parseInt(clienteId, 10);
    if (isNaN(parsed) || parsed <= 0) return;
    AppState.clienteId = parsed;
    localStorage.setItem(AppConfig.STORAGE_KEYS.CLIENTE_ID, String(parsed));
  },

  async login() {
    const emailInput = document.getElementById('login-email');
    const passwordInput = document.getElementById('login-password');
    const errorBox = document.getElementById('login-error');
    const submitBtn = document.getElementById('btn-login-submit');

    const correo = emailInput.value.trim();
    const password = passwordInput.value;

    errorBox.style.display = 'none';
    errorBox.textContent = '';
    submitBtn.disabled = true;
    submitBtn.innerHTML = 'Validando credenciales...';

    try {
      const endpoints = AppConfig.getEndpoints();
      const payload = { correo, password, dispositivo: AppConfig.DEVICE_CHANNEL };
      const response = await ApiClient.post(endpoints.login, payload, { skipAuth: true });

      AppState.userEmail = correo;
      localStorage.setItem(AppConfig.STORAGE_KEYS.USER_EMAIL, correo);

      const cliId = this.extraerClienteId(response, null);
      if (cliId) {
        this.guardarClienteId(cliId);
      }

      if (response.requiere2FA) {
        AppState.preAuthToken = response.tokenTemporal || response.token;
        if (AppState.preAuthToken) {
          localStorage.setItem(AppConfig.STORAGE_KEYS.TEMP_TOKEN, AppState.preAuthToken);
        }
        this.mostrarPantalla2FA(correo);
      } else if (response.token) {
        AppState.setAuthToken(response.token);
        await this.onAutenticacionExitosa();
      } else {
        throw new Error(response.mensaje || 'Respuesta de autenticación incompleta.');
      }
    } catch (err) {
      errorBox.textContent = err.message || 'Error al iniciar sesión.';
      errorBox.style.display = 'block';
    } finally {
      submitBtn.disabled = false;
      submitBtn.innerHTML = '<span>Iniciar sesión</span>';
    }
  },

  mostrarPantallaRegistro() {
    document.getElementById('auth-login-view').style.display = 'none';
    document.getElementById('auth-2fa-view').style.display = 'none';
    document.getElementById('auth-register-view').style.display = 'flex';
    document.querySelectorAll('.live-field-error').forEach((el) => {
      el.textContent = '';
      el.style.display = 'none';
    });
    document.querySelectorAll('.input-invalid').forEach((el) => {
      el.classList.remove('input-invalid');
    });
    if (typeof Domicilio !== 'undefined' && Domicilio.reset) {
      Domicilio.reset();
    }
    this.irAPasoRegistro(1);
    this.actualizarRequisitosPassword(document.getElementById('register-password')?.value || '');
    const errorBox = document.getElementById('register-error');
    if (errorBox) {
      errorBox.style.display = 'none';
      errorBox.textContent = '';
    }
    window.scrollTo(0, 0);
  },

  mostrarPantallaLogin() {
    document.getElementById('auth-register-view').style.display = 'none';
    document.getElementById('auth-2fa-view').style.display = 'none';
    document.getElementById('auth-login-view').style.display = 'flex';
  },

  irAPasoRegistro(paso) {
    const errorBox = document.getElementById('register-error');
    if (errorBox) {
      errorBox.style.display = 'none';
      errorBox.textContent = '';
    }

    for (let i = 1; i <= 3; i++) {
      const panel = document.getElementById(`kyc-step-${i}`);
      if (panel) panel.style.display = i === paso ? 'block' : 'none';

      const indicator = document.getElementById(`kyc-step-indicator-${i}`);
      const circle = document.getElementById(`kyc-step-circle-${i}`);
      if (indicator && circle) {
        indicator.classList.remove('active', 'completed');
        if (i < paso) {
          indicator.classList.add('completed');
          circle.textContent = '✓';
        } else if (i === paso) {
          indicator.classList.add('active');
          circle.textContent = String(i);
        } else {
          circle.textContent = String(i);
        }
      }
    }

    const line1 = document.getElementById('kyc-step-line-1');
    const line2 = document.getElementById('kyc-step-line-2');
    if (line1) line1.classList.toggle('completed', paso > 1);
    if (line2) line2.classList.toggle('completed', paso > 2);
  },

  siguientePasoRegistro(pasoActual) {
    const msg = this.validarPasoRegistro(pasoActual);
    if (msg) {
      this.mostrarErrorRegistro(msg);
      return;
    }
    this.irAPasoRegistro(pasoActual + 1);
  },

  mostrarErrorRegistro(mensaje) {
    const errorBox = document.getElementById('register-error');
    if (errorBox) {
      errorBox.textContent = mensaje;
      errorBox.style.display = 'block';
    }
  },

  validarPasoRegistro(paso) {
    const camposPorPaso = {
      1: [
        'register-primerNombre',
        'register-segundoNombre',
        'register-apellidoPaterno',
        'register-apellidoMaterno',
        'register-fechaNacimiento',
        'register-sexo',
        'register-estadoCivil',
      ],
      2: [
        'register-curp',
        'register-rfc',
        'register-telefonoMovil',
        'register-correo',
        'register-ocupacion',
        'register-ingresoMensual',
      ],
      3: [
        'register-codigoPostal',
        'register-estado',
        'register-municipio',
        'register-colonia',
        'register-calle',
        'register-numeroExterior',
        'register-password',
        'register-confirmPassword',
      ],
    };

    const campos = camposPorPaso[paso] || [];
    let primerError = null;
    for (const id of campos) {
      const err = this.validarCampoEnVivo(id);
      if (err && !primerError) primerError = err;
    }
    return primerError;
  },

  evaluarPassword(pwd) {
    return {
      len: pwd.length >= 8 && pwd.length <= 12,
      upper: /[A-Z]/.test(pwd),
      lower: /[a-z]/.test(pwd),
      digit: /[0-9]/.test(pwd),
      symbol: /[^A-Za-z0-9]/.test(pwd)
    };
  },

  actualizarRequisitosPassword(pwd) {
    const c = this.evaluarPassword(pwd || '');
    const map = {
      'req-len': c.len,
      'req-upper': c.upper,
      'req-lower': c.lower,
      'req-digit': c.digit,
      'req-symbol': c.symbol
    };
    Object.entries(map).forEach(([id, ok]) => {
      const el = document.getElementById(id);
      if (el) el.classList.toggle('met', ok);
    });
  },

  toggleRegisterPasswordVisibility(inputId, iconId) {
    const input = document.getElementById(inputId);
    const icon = document.getElementById(iconId);
    if (!input) return;
    if (input.type === 'password') {
      input.type = 'text';
      if (icon) icon.textContent = '🙈';
    } else {
      input.type = 'password';
      if (icon) icon.textContent = '👁️';
    }
  },

  async registrarCliente() {
    const errorMsg = this.validarPasoRegistro(3);
    if (errorMsg) {
      this.mostrarErrorRegistro(errorMsg);
      return;
    }

    const errorBox = document.getElementById('register-error');
    const submitBtn = document.getElementById('btn-register-submit');
    const form = document.getElementById('register-form');

    const getVal = (id) => (document.getElementById(id)?.value || '').trim();
    const getOptionalVal = (id) => {
      const v = getVal(id);
      return v.length > 0 ? v : null;
    };

    const payload = {
      primerNombre: getVal('register-primerNombre'),
      segundoNombre: getOptionalVal('register-segundoNombre'),
      apellidoPaterno: getVal('register-apellidoPaterno'),
      apellidoMaterno: getVal('register-apellidoMaterno'),
      curp: getVal('register-curp').toUpperCase(),
      rfc: getVal('register-rfc').toUpperCase(),
      correo: getVal('register-correo'),
      fechaNacimiento: getVal('register-fechaNacimiento'),
      telefonoMovil: getVal('register-telefonoMovil'),
      telefonoAlternativo: null,
      sexo: getVal('register-sexo'),
      estadoCivil: getVal('register-estadoCivil'),
      nacionalidad: 'Mexicana',
      ocupacion: getVal('register-ocupacion'),
      empresa: 'No especificada',
      ingresoMensual: parseFloat(getVal('register-ingresoMensual')),
      domicilio: {
        calle: getVal('register-calle'),
        numeroExterior: getVal('register-numeroExterior'),
        numeroInterior: getOptionalVal('register-numeroInterior'),
        colonia: (typeof Domicilio !== 'undefined' && Domicilio.getColonia)
          ? Domicilio.getColonia()
          : getVal('register-colonia'),
        municipio: (typeof Domicilio !== 'undefined' && Domicilio.getMunicipio)
          ? Domicilio.getMunicipio()
          : getVal('register-municipio'),
        estado: getVal('register-estado'),
        pais: 'México',
        codigoPostal: getVal('register-codigoPostal')
      },
      password: document.getElementById('register-password')?.value || ''
    };

    if (errorBox) {
      errorBox.style.display = 'none';
      errorBox.textContent = '';
    }
    if (submitBtn) {
      submitBtn.disabled = true;
      submitBtn.textContent = 'Procesando solicitud...';
    }

    try {
      const endpoints = AppConfig.getEndpoints();
      await ApiClient.post(endpoints.registroCliente, payload, { skipAuth: true });
      if (form) form.reset();
      this._dupCache = {};
      this.actualizarRequisitosPassword('');
      this.irAPasoRegistro(1);
      this.mostrarModalRegistroExitoso(
        '¡Solicitud de apertura bancaria exitosa! Ya puedes iniciar sesión con tu correo y contraseña.'
      );
    } catch (err) {
      const detalles = err.data?.errores
        ? Object.values(err.data.errores).join(' • ')
        : '';
      this.mostrarErrorRegistro(
        detalles
          ? `${err.message || 'Error de validación'}: ${detalles}`
          : (err.message || 'No se pudo completar el registro del cliente.')
      );
    } finally {
      if (submitBtn) {
        submitBtn.disabled = false;
        submitBtn.textContent = 'Solicitar Apertura Bancaria';
      }
    }
  },

  mostrarPantalla2FA(correo) {
    document.getElementById('auth-login-view').style.display = 'none';
    const regView = document.getElementById('auth-register-view');
    if (regView) regView.style.display = 'none';
    document.getElementById('auth-2fa-view').style.display = 'flex';
    document.getElementById('otp-user-email').textContent = correo;

    const otpError = document.getElementById('otp-error');
    if (otpError) {
      otpError.style.display = 'none';
      otpError.textContent = '';
    }

    const otpInput = document.getElementById('otp-code');
    otpInput.value = '';
    otpInput.focus();
  },

  async verificar2fa() {
    const otpInput = document.getElementById('otp-code');
    const errorBox = document.getElementById('otp-error');
    const submitBtn = document.getElementById('btn-otp-submit');
    const codigo = otpInput.value.trim();

    if (codigo.length !== 6 || !/^\d{6}$/.test(codigo)) {
      errorBox.textContent = 'Ingrese un código numérico de exactamente 6 dígitos.';
      errorBox.style.display = 'block';
      return;
    }

    errorBox.style.display = 'none';
    submitBtn.disabled = true;
    submitBtn.innerHTML = 'Verificando código...';

    try {
      const endpoints = AppConfig.getEndpoints();
      const payload = {
        correo: AppState.userEmail,
        codigo: codigo,
        dispositivo: AppConfig.DEVICE_CHANNEL,
        tokenTemporal: AppState.preAuthToken
      };
      const response = await ApiClient.post(endpoints.verify2fa, payload, { skipAuth: true });

      const cliId = this.extraerClienteId(response, null);
      if (cliId) {
        this.guardarClienteId(cliId);
      }

      if (response.token) {
        AppState.setAuthToken(response.token);
        await this.onAutenticacionExitosa();
      } else {
        throw new Error(response.mensaje || 'No se recibió el token de acceso.');
      }
    } catch (err) {
      errorBox.textContent = err.message || 'Código OTP inválido o expirado.';
      errorBox.style.display = 'block';
    } finally {
      submitBtn.disabled = false;
      submitBtn.innerHTML = '<span>Validar y Acceder</span> ✓';
    }
  },

  async onAutenticacionExitosa() {
    document.getElementById('auth-login-view').style.display = 'none';
    const regView = document.getElementById('auth-register-view');
    if (regView) regView.style.display = 'none';
    document.getElementById('auth-2fa-view').style.display = 'none';
    const authViews = document.getElementById('auth-views');
    if (authViews) authViews.style.display = 'none';

    const appHeader = document.getElementById('app-header');
    if (appHeader) appHeader.style.display = 'flex';
    document.getElementById('app-views').style.display = 'block';
    window.scrollTo(0, 0);

    await this.cargarDatosPostLogin();
  },

  async cargarDatosPostLogin() {
    const endpoints = AppConfig.getEndpoints();
    try {
      const tokenActivo = AppState.authToken || AppState.preAuthToken;
      const claims = this.decodificarJwtPayload(tokenActivo);
      if (claims?.correo && !AppState.userEmail) {
        AppState.userEmail = claims.correo;
        localStorage.setItem(AppConfig.STORAGE_KEYS.USER_EMAIL, claims.correo);
      }

      const cliIdDesdeToken = this.extraerClienteId({ token: tokenActivo }, null);
      if (cliIdDesdeToken) {
        this.guardarClienteId(cliIdDesdeToken);
      }

      const cuentas = await ApiClient.post(endpoints.cuentas, {
        correo: AppState.userEmail,
        clienteId: AppState.clienteId
      });

      if (Array.isArray(cuentas) && cuentas.length > 0) {
        const activas = cuentas.filter(c => c.estatus === 'ACTIVA' || c.estatus === 'A');
        const propiasActivas = activas.filter(
          c => parseInt(c.clienteId, 10) === parseInt(AppState.clienteId, 10)
        );
        const propiasTodas = cuentas.filter(
          c => parseInt(c.clienteId, 10) === parseInt(AppState.clienteId, 10)
        );

        const listaFinal = propiasActivas.length > 0
          ? propiasActivas
          : (propiasTodas.length > 0 ? propiasTodas : activas);

        AppState.cuentas = listaFinal;
        AppState.cuentaSeleccionada = listaFinal[0] || cuentas[0];
        if (AppState.cuentaSeleccionada?.numeroCuenta) {
          localStorage.setItem(
            AppConfig.STORAGE_KEYS.NUMERO_CUENTA,
            AppState.cuentaSeleccionada.numeroCuenta
          );
        }
      }

      const cliente = await ApiClient.post(endpoints.cliente, {
        id: AppState.clienteId,
        clienteId: AppState.clienteId,
        correo: AppState.userEmail
      });

      if (cliente) {
        AppState.cliente = cliente;
      }
    } catch (err) {
      console.error('Error al cargar cuentas o cliente:', err);
      throw err;
    }

    App.actualizarHeaderCuenta();
    App.renderInfoPerfil();
    App.switchTab('catalogo');
    Catalogo.cargar();
    Historial.render();
  },

  logout() {
    AppState.clearSession();

    const authViews = document.getElementById('auth-views');
    if (authViews) authViews.style.display = 'flex';
    document.getElementById('auth-login-view').style.display = 'flex';
    const regView = document.getElementById('auth-register-view');
    if (regView) regView.style.display = 'none';
    document.getElementById('auth-2fa-view').style.display = 'none';

    const appHeader = document.getElementById('app-header');
    if (appHeader) appHeader.style.display = 'none';
    document.getElementById('app-views').style.display = 'none';

    const passInput = document.getElementById('login-password');
    if (passInput) passInput.value = '';
    const emailInput = document.getElementById('login-email');
    if (emailInput) emailInput.value = '';
    const errorBox = document.getElementById('login-error');
    if (errorBox) {
      errorBox.style.display = 'none';
      errorBox.textContent = '';
    }

    App.actualizarHeaderCuenta();
  },

  togglePasswordVisibility() {
    const passwordInput = document.getElementById('login-password');
    const toggleIcon = document.getElementById('password-toggle-icon');
    if (!passwordInput) return;
    if (passwordInput.type === 'password') {
      passwordInput.type = 'text';
      if (toggleIcon) toggleIcon.textContent = '🙈';
    } else {
      passwordInput.type = 'password';
      if (toggleIcon) toggleIcon.textContent = '👁️';
    }
  },

  mostrarModalRegistroExitoso(mensaje) {
    const modal = document.getElementById('modal-kyc-success');
    const msgEl = document.getElementById('kyc-success-msg');
    if (msgEl && mensaje) {
      msgEl.textContent = mensaje;
    }
    if (modal) {
      modal.classList.add('active');
    } else {
      this.mostrarPantallaLogin();
    }
  },

  cerrarModalRegistroExitoso() {
    const modal = document.getElementById('modal-kyc-success');
    if (modal) {
      modal.classList.remove('active');
    }
    this.mostrarPantallaLogin();
  },

  mostrarModalSesionInvalida(mensaje) {
    if (typeof Pago !== 'undefined' && Pago.cerrarModal) {
      Pago.cerrarModal();
    }
    this.logout();

    const modal = document.getElementById('modal-session-invalidated');
    const msgEl = document.getElementById('session-invalidated-msg');
    if (msgEl) {
      msgEl.textContent = mensaje || 'Se ha iniciado sesión desde otro dispositivo (ej. Móvil) o su sesión ha expirado.';
    }
    if (modal) {
      modal.classList.add('active');
    }
  },

  cerrarModalSesionInvalida() {
    const modal = document.getElementById('modal-session-invalidated');
    if (modal) {
      modal.classList.remove('active');
    }
  }
};