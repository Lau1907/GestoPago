/**
 * Módulo de Historial de Compras y Movimientos
 * Sincronizado en tiempo real con el backend de Spring Boot y filtrado por cliente/cuenta activa.
 */
const Historial = {
  isLoading: false,

  /**
   * Filtra una lista de transacciones dejando las de la cuenta/cliente actual
   * (incluyendo exitosas, rechazadas/fallidas y en revisión).
   */
  filtrarTransaccionesUsuario(lista) {
    if (!Array.isArray(lista)) return [];
    const clienteIdActual = parseInt(AppState.clienteId, 10);
    const cuentaActual = AppState.cuentaSeleccionada?.numeroCuenta
      ? String(AppState.cuentaSeleccionada.numeroCuenta).trim()
      : null;

    return lista.filter(item => {
      const estadoValido = ['EXITOSA', 'APROBADA', 'FALLIDA', 'RECHAZADA', 'TIMEOUT_REVISION'].includes(item.estado);
      if (!estadoValido) return false;

      const coincideCliente = !isNaN(clienteIdActual) && item.clienteId != null
        ? parseInt(item.clienteId, 10) === clienteIdActual
        : true;

      const coincideCuenta = cuentaActual && item.numeroCuenta
        ? String(item.numeroCuenta).trim() === cuentaActual
        : true;

      return coincideCliente && coincideCuenta;
    });
  },

  async cargar() {
    const list = document.getElementById('history-list');
    const emptyState = document.getElementById('history-empty');
    this.isLoading = true;

    if (list) {
      list.innerHTML = `
        <div style="text-align: center; padding: 30px; color: var(--primary); font-weight: 600;">
          ⏳ Sincronizando movimientos con el servidor...
        </div>
      `;
    }
    if (emptyState) {
      emptyState.style.display = 'none';
    }

    try {
      const endpoints = AppConfig.getEndpoints();
      const numeroCuenta = AppState.cuentaSeleccionada
        ? AppState.cuentaSeleccionada.numeroCuenta
        : null;

      const payload = {
        clienteId: AppState.clienteId,
        numeroCuenta: numeroCuenta,
        soloExitosas: false
      };

      const response = await ApiClient.post(endpoints.historial, payload);
      if (Array.isArray(response)) {
        AppState.historialExitoso = this.filtrarTransaccionesUsuario(response);
        const storageKey = `${AppConfig.STORAGE_KEYS.HISTORIAL}_${AppState.clienteId || 'default'}`;
        localStorage.setItem(storageKey, JSON.stringify(AppState.historialExitoso));
      } else {
        AppState.historialExitoso = [];
      }
    } catch (err) {
      console.warn('No se pudo sincronizar historial con el backend, usando almacenamiento local:', err.message);
      const storageKey = `${AppConfig.STORAGE_KEYS.HISTORIAL}_${AppState.clienteId || 'default'}`;
      try {
        const raw = localStorage.getItem(storageKey);
        const parsed = raw ? JSON.parse(raw) : [];
        AppState.historialExitoso = this.filtrarTransaccionesUsuario(parsed);
      } catch (_) {
        AppState.historialExitoso = [];
      }
    } finally {
      this.isLoading = false;
      this.render();
      if (typeof App !== 'undefined' && App.actualizarHeaderCuenta) {
        App.actualizarHeaderCuenta();
      }
    }
  },

  render() {
    const list = document.getElementById('history-list');
    const emptyState = document.getElementById('history-empty');
    if (!list) return;
    list.innerHTML = '';

    const movimientos = this.filtrarTransaccionesUsuario(AppState.historialExitoso);
    AppState.historialExitoso = movimientos;

    if (!movimientos || movimientos.length === 0) {
      if (emptyState) emptyState.style.display = 'block';
      return;
    }
    if (emptyState) emptyState.style.display = 'none';

    movimientos.forEach((pago, index) => {
      const card = document.createElement('div');
      card.className = 'history-card';
      card.style.cursor = 'pointer';
      card.onclick = () => Pago.mostrarTicketComprobante(pago);

      const fechaStr = pago.fecha
        ? new Date(pago.fecha).toLocaleString('es-MX', {
          day: '2-digit', month: 'short', year: 'numeric',
          hour: '2-digit', minute: '2-digit'
        })
        : 'Reciente';

      const montoNum = parseFloat(pago.monto || 0);
      const esExitosa = pago.estado === 'EXITOSA' || pago.estado === 'APROBADA';
      const esRevision = pago.estado === 'TIMEOUT_REVISION';

      const badgeClass = esExitosa ? 'badge-success' : 'badge-rejected';
      const badgeTexto = esExitosa ? '✓ Exitosa' : (esRevision ? '⏳ En Revisión' : '✕ Rechazada');

      card.innerHTML = `
        <div class="history-left">
          <div class="history-product">${Catalogo.escapeHtml(pago.producto || 'Servicio')}</div>
          <div class="history-details">
            <strong>${Catalogo.escapeHtml(pago.servicio || '')}</strong> • Folio: <strong>${Catalogo.escapeHtml(pago.folioGestoPago || 'GP-' + (pago.idTransaccion || index + 1))}</strong>
          </div>
          <div class="history-details">
            Ref: ${Catalogo.escapeHtml(pago.referencia || '-')} • ${fechaStr}
          </div>
        </div>
        <div class="history-right">
          <div class="history-amount">$${montoNum.toFixed(2)} MXN</div>
          <span class="${badgeClass}">${badgeTexto}</span>
          <span style="font-size: 11px; color: var(--primary); font-weight: 600; margin-top: 2px;">Ver Ticket ➔</span>
        </div>
      `;

      list.appendChild(card);
    });
  }
};