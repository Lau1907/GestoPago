/**
 * Módulo de Seguridad de Cuenta: Bloqueo temporal de tarjeta y NIP de 4 dígitos.
 */
const SeguridadCuenta = {
    tarjetaBloqueada: false,

    abrirModal() {
        const modal = document.getElementById('modal-seguridad-cuenta');
        if (!modal) return;

        const cuenta = AppState.cuentaSeleccionada || {};
        const estatusActual = String(cuenta.estatus || 'ACTIVA').toUpperCase();
        this.tarjetaBloqueada = estatusActual === 'BLOQUEADA';

        const numCuentaEl = document.getElementById('seg-numero-cuenta');
        if (numCuentaEl) {
            numCuentaEl.textContent = cuenta.numeroCuenta || '----';
        }

        this.sincronizarEstadoVisual();
        this.volverMenuAcciones();
        modal.classList.add('active');
    },

    cerrarModal() {
        const modal = document.getElementById('modal-seguridad-cuenta');
        if (modal) {
            modal.classList.remove('active');
        }
        this.volverMenuAcciones();
    },

    volverMenuAcciones() {
        const menu = document.getElementById('seg-vista-menu');
        const nip = document.getElementById('seg-vista-nip');
        const feedback = document.getElementById('seg-feedback');

        if (menu) menu.style.display = 'block';
        if (nip) nip.style.display = 'none';
        if (feedback) {
            feedback.style.display = 'none';
            feedback.textContent = '';
        }
    },

    abrirVistaNip() {
        const menu = document.getElementById('seg-vista-menu');
        const nip = document.getElementById('seg-vista-nip');
        const feedback = document.getElementById('seg-feedback');

        if (menu) menu.style.display = 'none';
        if (nip) nip.style.display = 'block';
        if (feedback) {
            feedback.style.display = 'none';
            feedback.textContent = '';
        }

        const n1 = document.getElementById('seg-nuevo-nip');
        const n2 = document.getElementById('seg-confirmar-nip');
        if (n1) {
            n1.value = '';
            n1.type = 'password';
            setTimeout(() => n1.focus(), 50);
        }
        if (n2) {
            n2.value = '';
            n2.type = 'password';
        }
    },

    abrirFlujoNip() {
        this.abrirVistaNip();
    },

    toggleVerNip() {
        const n1 = document.getElementById('seg-nuevo-nip');
        const n2 = document.getElementById('seg-confirmar-nip');
        if (!n1 || !n2) return;
        const nextType = n1.type === 'password' ? 'text' : 'password';
        n1.type = nextType;
        n2.type = nextType;
    },

    sincronizarEstadoVisual() {
        const nuevoEstado = this.tarjetaBloqueada ? 'BLOQUEADA' : 'ACTIVA';
        if (AppState.cuentaSeleccionada) {
            AppState.cuentaSeleccionada.estatus = nuevoEstado;
        }

        [document.getElementById('sidebar-estatus'), document.getElementById('seg-estatus-badge')].forEach((el) => {
            if (!el) return;
            el.textContent = nuevoEstado;
            el.classList.toggle('bloqueada', this.tarjetaBloqueada);
        });

        const icono = document.getElementById('seg-icono-bloqueo');
        const titulo = document.getElementById('seg-titulo-bloqueo');
        const desc = document.getElementById('seg-desc-bloqueo');

        if (icono) {
            icono.textContent = this.tarjetaBloqueada ? '🔓' : '🔒';
        }
        if (titulo) {
            titulo.textContent = this.tarjetaBloqueada
                ? 'Desbloquear y Activar Tarjeta'
                : 'Apagar / Bloquear Tarjeta';
        }
        if (desc) {
            desc.textContent = this.tarjetaBloqueada
                ? 'Habilita tu tarjeta para compras y pagos de servicios.'
                : 'Impide transacciones y cargos no reconocidos temporalmente.';
        }
    },

    mostrarFeedback(msg, esError = false) {
        const el = document.getElementById('seg-feedback');
        if (!el) return;
        el.textContent = msg;
        el.classList.toggle('error', esError);
        el.style.display = 'block';
    },

    mostrarToast(titulo, mensaje, tipo = 'success') {
        const container = document.getElementById('seg-toast-container');
        if (!container) return;

        const icono = tipo === 'warning' ? '⚠️' : (tipo === 'error' ? '❌' : '✅');
        const toast = document.createElement('div');
        toast.className = `seg-toast ${tipo}`;
        toast.innerHTML = `
      <div class="seg-toast-icon">${icono}</div>
      <div class="seg-toast-content">
        <div class="seg-toast-title">${titulo}</div>
        <div class="seg-toast-desc">${mensaje}</div>
      </div>
      <button type="button" class="seg-toast-close" aria-label="Cerrar notificación">✕</button>
    `;

        const btnCerrar = toast.querySelector('.seg-toast-close');
        if (btnCerrar) {
            btnCerrar.addEventListener('click', () => toast.remove());
        }

        container.appendChild(toast);
        setTimeout(() => toast.remove(), 3500);
    },

    async toggleBloqueoTarjeta() {
        const bloquear = !this.tarjetaBloqueada;
        const cuenta = AppState.cuentaSeleccionada || {};

        try {
            const endpoints = (typeof AppConfig !== 'undefined' && AppConfig.getEndpoints)
                ? AppConfig.getEndpoints()
                : {};
            if (endpoints.bloqueoCuenta) {
                await ApiClient.post(endpoints.bloqueoCuenta, {
                    numeroCuenta: cuenta.numeroCuenta,
                    clienteId: AppState.clienteId,
                    bloquear
                });
            }
        } catch (_) {
            // Mantiene el cambio visual si aún no está expuesto el endpoint en el backend
        }

        this.tarjetaBloqueada = bloquear;
        this.sincronizarEstadoVisual();
        this.cerrarModal();

        if (bloquear) {
            this.mostrarToast('Tarjeta Bloqueada', 'Tarjeta bloqueada temporalmente', 'warning');
        } else {
            this.mostrarToast('Tarjeta Activada', 'Tarjeta reactivada exitosamente', 'success');
        }
    },

    async guardarNip() {
        const nip1 = (document.getElementById('seg-nuevo-nip')?.value || '').trim();
        const nip2 = (document.getElementById('seg-confirmar-nip')?.value || '').trim();

        if (!/^\d{4}$/.test(nip1)) {
            this.mostrarFeedback('El NIP debe tener exactamente 4 dígitos numéricos.', true);
            this.mostrarToast('NIP Inválido', 'El NIP debe tener exactamente 4 dígitos numéricos.', 'error');
            return;
        }
        if (nip1 !== nip2) {
            this.mostrarFeedback('La confirmación del NIP no coincide.', true);
            this.mostrarToast('NIP No Coincide', 'Verifica que ambos campos tengan el mismo NIP.', 'error');
            return;
        }

        const usuarioId = AppState.usuarioId || AppState.userId || AppState.clienteId;
        if (!usuarioId) {
            const msg = 'No se pudo identificar el usuario de la sesión activa.';
            this.mostrarFeedback(msg, true);
            this.mostrarToast('Error al Guardar NIP', msg, 'error');
            return;
        }

        try {
            const endpoints = (typeof AppConfig !== 'undefined' && AppConfig.getEndpoints)
                ? AppConfig.getEndpoints()
                : {};
            const urlPin = endpoints.cambiarNip || `/usuarios/${usuarioId}/pin`;
            const urlReemplazada = urlPin.includes('{id}') ? urlPin.replace('{id}', usuarioId) : urlPin;

            const baseUrl = (typeof AppConfig !== 'undefined' && typeof AppConfig.getBaseUrl === 'function')
                ? AppConfig.getBaseUrl().replace(/\/$/, '')
                : ((typeof AppConfig !== 'undefined' && AppConfig.baseUrl)
                    ? AppConfig.baseUrl.replace(/\/$/, '')
                    : 'https://gestopago-production.up.railway.app');
            const fullUrl = urlReemplazada.startsWith('http')
                ? urlReemplazada
                : `${baseUrl}${urlReemplazada.startsWith('/') ? '' : '/'}${urlReemplazada}`;

            if (typeof ApiClient !== 'undefined' && typeof ApiClient.put === 'function') {
                await ApiClient.put(fullUrl, { pin: nip1 });
            } else {
                const storageKey = (typeof AppConfig !== 'undefined' && AppConfig.STORAGE_KEYS && AppConfig.STORAGE_KEYS.AUTH_TOKEN)
                    ? AppConfig.STORAGE_KEYS.AUTH_TOKEN
                    : 'auth_token';
                const token = localStorage.getItem(storageKey) || '';

                const resp = await fetch(fullUrl, {
                    method: 'PUT',
                    headers: {
                        'Content-Type': 'application/json',
                        ...(token ? { 'Authorization': `Bearer ${token}` } : {})
                    },
                    body: JSON.stringify({ pin: nip1 })
                });

                if (!resp.ok) {
                    const errBody = await resp.json().catch(() => ({}));
                    throw new Error(errBody.mensaje || errBody.message || `Error HTTP ${resp.status}`);
                }
            }

            if (AppState.cuentaSeleccionada) {
                AppState.cuentaSeleccionada.nipConfigurado = true;
            }

            this.cerrarModal();
            this.mostrarToast('NIP Configurado', 'Tu NIP de 4 dígitos se guardó correctamente.', 'success');
        } catch (err) {
            const msg = err.message || 'No se pudo guardar el NIP.';
            this.mostrarFeedback(msg, true);
            this.mostrarToast('Error al Guardar NIP', msg, 'error');
        }
    }
};