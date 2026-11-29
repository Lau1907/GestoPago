const App = {

  init() {
    Auth.init();
    if (typeof Domicilio !== 'undefined' && Domicilio.init) {
      Domicilio.init();
    }
    AppState.cargarHistorialLocal();

    // ---- sesión existente -------------------------------------------------
    if (AppState.isAuthenticated()) {
      document.getElementById('auth-login-view').style.display = 'none';
      document.getElementById('auth-2fa-view').style.display = 'none';
      const authViews = document.getElementById('auth-views');
      if (authViews) authViews.style.display = 'none';

      document.getElementById('app-views').style.display = 'block';
      const appHeader = document.getElementById('app-header');
      if (appHeader) appHeader.style.display = 'flex';
      window.scrollTo(0, 0);

      Auth.cargarDatosPostLogin()
        .then(() => {
          this.actualizarHeaderCuenta();
          this.renderInfoPerfil();
          Catalogo.cargar();
          Historial.render();
        })
        .catch(err => {
          if (!err.isSessionInvalidated) {
            console.error('Error al cargar datos post‑login:', err);
          }
        });
    } else {
      document.getElementById('auth-login-view').style.display = 'flex';
      document.getElementById('auth-2fa-view').style.display = 'none';
      document.getElementById('app-views').style.display = 'none';
      const appHeader = document.getElementById('app-header');
      if (appHeader) appHeader.style.display = 'none';
    }

    // ---- buscador en el catálogo ------------------------------------------
    const searchInput = document.getElementById('search-catalog');
    if (searchInput) {
      searchInput.addEventListener('input', e => {
        Catalogo.filtrarPorTexto(e.target.value);
      });
    }

    // ---- UI inicial -------------------------------------------------------
    this.actualizarHeaderCuenta();
    this.renderInfoPerfil();
  },

  /** Cambia la pestaña visible */
  switchTab(tabId) {
    document.querySelectorAll('.tab-btn, .bank-top-tab').forEach(btn => {
      btn.classList.toggle('active', btn.dataset.tab === tabId);
    });

    document.querySelectorAll('.view-section').forEach(sec => {
      sec.classList.remove('active');
    });

    const targetSection = document.getElementById(`section-${tabId}`);
    if (targetSection) {
      targetSection.classList.add('active');
    }

    if (tabId === 'catalogo') {
      if (AppState.productos.length === 0) {
        Catalogo.cargar();
      }
    } else if (tabId === 'historial') {
      Historial.cargar();
    } else if (tabId === 'perfil') {
      this.renderInfoPerfil();
    }
  },

  /** Actualiza el header y el panel lateral bancario con la cuenta actual */
  actualizarHeaderCuenta() {
    const cuenta = AppState.cuentaSeleccionada;
    const accountBadge = document.getElementById('header-account-badge');
    const balanceSpan = document.getElementById('header-balance');
    const accountNumSpan = document.getElementById('header-account-num');
    const userEmailSpan = document.getElementById('header-user-email');

    const sidebarBalance = document.getElementById('sidebar-balance');
    const sidebarTitular = document.getElementById('sidebar-titular');
    const sidebarCuenta = document.getElementById('sidebar-cuenta');
    const sidebarEstatus = document.getElementById('sidebar-estatus');
    const sidebarTreasuryBalance = document.getElementById('sidebar-treasury-balance');
    const sidebarTxCount = document.getElementById('sidebar-tx-count');

    const saldoNum = cuenta ? parseFloat(cuenta.saldo || 0) : 0;
    const saldoFormateado = `$${saldoNum.toFixed(2)} MXN`;
    const ultimos4 = cuenta && cuenta.numeroCuenta
      ? String(cuenta.numeroCuenta).slice(-4)
      : '----';
    const estatusActual = cuenta && cuenta.estatus ? String(cuenta.estatus).toUpperCase() : 'ACTIVA';
    const estaBloqueada = estatusActual === 'BLOQUEADA';

    if (AppState.isAuthenticated() && cuenta) {
      if (accountBadge) accountBadge.style.display = 'block';
      if (balanceSpan) balanceSpan.textContent = saldoFormateado;
      if (accountNumSpan) accountNumSpan.textContent = `Cuenta: •••• ${ultimos4}`;
      if (userEmailSpan) userEmailSpan.textContent = AppState.userEmail || 'Usuario';
    } else {
      if (accountBadge) accountBadge.style.display = 'none';
      if (userEmailSpan) userEmailSpan.textContent = 'Portal Transaccional Corporativo • Canal WEB';
    }

    if (sidebarEstatus) {
      sidebarEstatus.textContent = estaBloqueada ? 'BLOQUEADA' : 'ACTIVA';
      sidebarEstatus.classList.toggle('bloqueada', estaBloqueada);
    }
    if (sidebarBalance) sidebarBalance.textContent = saldoFormateado;
    if (sidebarCuenta) sidebarCuenta.textContent = `•••• ${ultimos4}`;
    if (sidebarTitular) {
      const cli = AppState.cliente;
      const nombreCompleto = cli
        ? [cli.primerNombre, cli.segundoNombre, cli.apellidoPaterno, cli.apellidoMaterno]
          .filter(Boolean)
          .join(' ')
          .trim()
        : '';
      sidebarTitular.textContent = nombreCompleto || AppState.userEmail || 'Cliente Titular';
    }
    if (sidebarTreasuryBalance) sidebarTreasuryBalance.textContent = `$${saldoNum.toFixed(2)}`;
    if (sidebarTxCount) {
      const totalCompletadas = Array.isArray(AppState.historialExitoso)
        ? AppState.historialExitoso.length
        : 0;
      sidebarTxCount.textContent = `${totalCompletadas} completadas`;
    }

    const currentUrlLabel = document.getElementById('current-backend-url-label');
    if (currentUrlLabel) {
      currentUrlLabel.textContent = AppConfig.getBaseUrl();
    }
  },

  /** Rellena la sección de perfil */
  renderInfoPerfil() {
    const emailEl = document.getElementById('profile-email');
    const nameEl = document.getElementById('profile-name');
    const cuentaEl = document.getElementById('profile-account');
    const saldoEl = document.getElementById('profile-balance');
    const urlInput = document.getElementById('settings-base-url');

    if (emailEl) emailEl.textContent = AppState.userEmail || '-';
    if (nameEl) {
      const cli = AppState.cliente;
      const nombre = cli ? `${cli.primerNombre || ''} ${cli.apellidoPaterno || ''}`.trim() : 'Cliente Titular';
      nameEl.textContent = nombre || 'Cliente Titular';
    }

    const cuenta = AppState.cuentaSeleccionada;
    if (cuentaEl) cuentaEl.textContent = cuenta ? cuenta.numeroCuenta : '-';
    if (saldoEl) saldoEl.textContent = cuenta ? `$${parseFloat(cuenta.saldo || 0).toFixed(2)} MXN` : '$0.00 MXN';

    if (urlInput) {
      urlInput.value = AppConfig.getBaseUrl();
    }
  },

  /** Cambia la URL del backend y recarga datos si está autenticado */
  guardarConfiguracionUrl() {
    const input = document.getElementById('settings-base-url');
    if (input && input.value.trim()) {
      AppConfig.setBaseUrl(input.value.trim());
      this.actualizarHeaderCuenta();
      alert(`URL de backend actualizada a: ${AppConfig.getBaseUrl()}`);
      if (AppState.isAuthenticated()) {
        Catalogo.cargar();
        Auth.cargarDatosPostLogin();
      }
    }
  },

  /** Selecciona una URL predefinida */
  setUrlPredefinida(url) {
    const input = document.getElementById('settings-base-url');
    if (input) {
      input.value = url;
      this.guardarConfiguracionUrl();
    }
  }
};

// Arrancar al cargar el DOM
document.addEventListener('DOMContentLoaded', () => {
  App.init();
});