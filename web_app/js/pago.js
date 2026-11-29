/**
 * Módulo de Pagos, Compras en 2 Pasos (Datos + PIN 4 dígitos) e Idempotencia
 */
const Pago = {
  productoActual: null,
  idempotencyKeyActual: null,
  datosValidadosPaso1: null,

  abrirModalCompra(idProducto) {
    const prod = AppState.productos.find(p => p.idProducto === idProducto);
    if (!prod) return;

    this.productoActual = prod;
    this.idempotencyKeyActual = AppState.generateIdempotencyKey();
    this.datosValidadosPaso1 = null;

    document.getElementById('modal-prod-nombre').textContent = prod.producto;
    document.getElementById('modal-prod-servicio').textContent = prod.servicio;

    const cuenta = AppState.cuentaSeleccionada;
    document.getElementById('modal-cuenta-numero').textContent = cuenta
      ? `•••• •••• ${cuenta.numeroCuenta.slice(-4)}`
      : 'Sin cuenta asignada';
    document.getElementById('modal-cuenta-saldo').textContent = cuenta
      ? `$${cuenta.saldo.toFixed(2)} MXN`
      : '$0.00 MXN';

    const precioFijo = parseFloat(prod.precio);
    const tienePrecioFijo = !isNaN(precioFijo) && precioFijo > 0;

    const montoInput = document.getElementById('modal-input-monto');
    montoInput.value = tienePrecioFijo ? precioFijo.toFixed(2) : '';
    montoInput.disabled = tienePrecioFijo;

    const dvContainer = document.getElementById('modal-dv-container');
    const dvInput = document.getElementById('modal-input-dv');
    if (prod.hasDigitoVerificador) {
      dvContainer.style.display = 'block';
      dvInput.value = '';
    } else {
      dvContainer.style.display = 'none';
      dvInput.value = '';
    }

    document.getElementById('modal-input-referencia').value = '';
    const pinInput = document.getElementById('modal-input-pin');
    if (pinInput) pinInput.value = '';

    document.getElementById('modal-idempotency-key').textContent = `Clave Idempotencia: ${this.idempotencyKeyActual}`;

    this.ocultarBannersEstado();
    this.irAPasoPago(1);

    document.getElementById('modal-compra').classList.add('active');
  },

  irAPasoPago(paso) {
    const step1 = document.getElementById('pago-step-1');
    const step2 = document.getElementById('pago-step-2');
    const btnStep1 = document.getElementById('btn-continuar-pin');
    const btnBack = document.getElementById('btn-volver-datos');
    const btnConfirm = document.getElementById('btn-autorizar-debito');

    this.ocultarBannersEstado();

    if (paso === 1) {
      if (step1) step1.style.display = 'block';
      if (step2) step2.style.display = 'none';
      if (btnStep1) {
        btnStep1.style.display = 'inline-flex';
        btnStep1.disabled = false;
      }
      if (btnBack) btnBack.style.display = 'none';
      if (btnConfirm) {
        btnConfirm.style.display = 'none';
        btnConfirm.disabled = false;
        btnConfirm.innerHTML = 'Confirmar y Pagar';
      }
    } else {
      if (step1) step1.style.display = 'none';
      if (step2) step2.style.display = 'block';
      if (btnStep1) btnStep1.style.display = 'none';
      if (btnBack) btnBack.style.display = 'inline-flex';
      if (btnConfirm) {
        btnConfirm.style.display = 'inline-flex';
        btnConfirm.disabled = false;
        btnConfirm.innerHTML = 'Confirmar y Pagar';
      }

      const montoResumen = document.getElementById('pin-resumen-monto');
      const refResumen = document.getElementById('pin-resumen-ref');
      if (montoResumen && this.datosValidadosPaso1) {
        montoResumen.textContent = `$${this.datosValidadosPaso1.monto.toFixed(2)} MXN`;
      }
      if (refResumen && this.datosValidadosPaso1) {
        refResumen.textContent = this.datosValidadosPaso1.referencia;
      }

      const pinInput = document.getElementById('modal-input-pin');
      if (pinInput) {
        pinInput.value = '';
        setTimeout(() => pinInput.focus(), 50);
      }
    }
  },

  continuarAPasoPin() {
    const referencia = document.getElementById('modal-input-referencia').value.trim();
    const montoStr = document.getElementById('modal-input-monto').value.trim();
    const dv = document.getElementById('modal-input-dv').value.trim();

    this.ocultarBannersEstado();

    if (!referencia || referencia.length < 3) {
      this.mostrarBannerRechazo('Por favor ingrese una referencia válida de al menos 3 caracteres.');
      return;
    }

    const monto = parseFloat(montoStr);
    if (isNaN(monto) || monto <= 0) {
      this.mostrarBannerRechazo('Ingrese un monto monetario mayor a cero.');
      return;
    }

    if (this.productoActual.hasDigitoVerificador && !dv) {
      this.mostrarBannerRechazo('Este producto requiere obligatoriamente un dígito verificador.');
      return;
    }

    const cuenta = AppState.cuentaSeleccionada;
    if (!cuenta) {
      this.mostrarBannerRechazo('No hay una cuenta bancaria activa seleccionada.');
      return;
    }

    if (cuenta.saldo < monto) {
      this.mostrarBannerRechazo(`Saldo insuficiente. Saldo disponible: $${cuenta.saldo.toFixed(2)} MXN, requerido: $${monto.toFixed(2)} MXN.`);
      return;
    }

    this.datosValidadosPaso1 = {
      referencia,
      monto,
      dv: dv || undefined
    };

    this.irAPasoPago(2);
  },

  cerrarModal() {
    const modal = document.getElementById('modal-compra');
    if (modal) modal.classList.remove('active');
  },

  ocultarBannersEstado() {
    document.getElementById('banner-processing').style.display = 'none';
    document.getElementById('banner-rejected').style.display = 'none';
    document.getElementById('banner-pending').style.display = 'none';
    document.getElementById('banner-network-error').style.display = 'none';
  },

  registrarMovimientoEnEstado(compra) {
    if (!compra || typeof AppState === 'undefined') return;
    if (typeof AppState.guardarCompraExitosa === 'function') {
      AppState.guardarCompraExitosa(compra);
    } else if (Array.isArray(AppState.historialExitoso)) {
      const idx = AppState.historialExitoso.findIndex(
        item => item.idempotencyKey && item.idempotencyKey === compra.idempotencyKey
      );
      if (idx >= 0) {
        AppState.historialExitoso[idx] = compra;
      } else {
        AppState.historialExitoso.unshift(compra);
      }
    }
    if (typeof Historial !== 'undefined' && typeof Historial.render === 'function') {
      Historial.render();
    }
  },

  /**
   * Ejecución real de la compra tras validar PIN de 4 dígitos -> POST /pagos/servicio
   */
  async ejecutarPago() {
    if (!this.datosValidadosPaso1) {
      this.continuarAPasoPin();
      if (!this.datosValidadosPaso1) return;
    }

    const pinInput = document.getElementById('modal-input-pin');
    const pin = (pinInput ? pinInput.value : '').trim();

    this.ocultarBannersEstado();

    if (!/^\d{4}$/.test(pin)) {
      this.mostrarBannerRechazo('Ingresa tu PIN de seguridad de 4 dígitos numéricos para autorizar.');
      if (pinInput) pinInput.focus();
      return;
    }

    const cuenta = AppState.cuentaSeleccionada;
    if (!cuenta) {
      this.mostrarBannerRechazo('No hay una cuenta bancaria activa seleccionada.');
      return;
    }

    const submitBtn = document.getElementById('btn-autorizar-debito');
    const backBtn = document.getElementById('btn-volver-datos');

    document.getElementById('banner-processing').style.display = 'flex';
    submitBtn.disabled = true;
    if (backBtn) backBtn.disabled = true;
    submitBtn.innerHTML = 'Procesando con GestoPago...';

    const payload = {
      clienteId: AppState.clienteId || 1,
      numeroCuenta: cuenta.numeroCuenta,
      idProducto: this.productoActual.idProducto,
      monto: this.datosValidadosPaso1.monto,
      referencia: this.datosValidadosPaso1.referencia,
      digitoVerificador: this.datosValidadosPaso1.dv,
      pin: pin,
      idempotencyKey: this.idempotencyKeyActual
    };

    try {
      const endpoints = AppConfig.getEndpoints();
      const response = await ApiClient.post(endpoints.pagar, payload);

      this.ocultarBannersEstado();
      submitBtn.disabled = false;
      if (backBtn) backBtn.disabled = false;
      submitBtn.innerHTML = 'Confirmar y Pagar';

      if (response && (response.estado === 'EXITOSA' || response.estado === 'APROBADA')) {
        if (response.saldoNuevo !== undefined && response.saldoNuevo !== null) {
          cuenta.saldo = parseFloat(response.saldoNuevo);
          App.actualizarHeaderCuenta();
        }

        this.registrarMovimientoEnEstado(response);
        this.cerrarModal();
        this.mostrarTicketComprobante(response);
      } else if (response && (response.estado === 'TIMEOUT_REVISION' || response.estado === 'INICIADA')) {
        this.registrarMovimientoEnEstado(response);
        this.mostrarBannerPendiente(response.mensajeGestoPago || 'La transacción se encuentra en estado de verificación con el proveedor.');
      } else if (response && response.estado === 'FALLIDA') {
        this.registrarMovimientoEnEstado(response);
        this.cerrarModal();
        this.mostrarTicketComprobante(response);
      } else {
        this.mostrarBannerRechazo((response && response.mensajeGestoPago) || 'La transacción fue rechazada por el proveedor del servicio.');
      }
    } catch (err) {
      this.ocultarBannersEstado();
      submitBtn.disabled = false;
      if (backBtn) backBtn.disabled = false;
      submitBtn.innerHTML = 'Reintentar Pago';

      if (err.isPending || err.status === 504) {
        this.registrarMovimientoEnEstado({
          idempotencyKey: this.idempotencyKeyActual,
          clienteId: AppState.clienteId,
          numeroCuenta: cuenta.numeroCuenta,
          idProducto: this.productoActual.idProducto,
          servicio: this.productoActual.servicio,
          producto: this.productoActual.producto,
          monto: this.datosValidadosPaso1.monto,
          saldoAnterior: cuenta.saldo,
          referencia: this.datosValidadosPaso1.referencia,
          estado: 'TIMEOUT_REVISION',
          mensajeGestoPago: err.message,
          fecha: new Date().toISOString()
        });
        this.mostrarBannerPendiente(err.message);
      } else if (err.isNetworkError) {
        this.mostrarBannerErrorRed(err.message);
      } else {
        this.mostrarBannerRechazo(err.message);
      }
    }
  },

  async reconsultarTransaccion() {
    if (!this.idempotencyKeyActual) return;

    this.ocultarBannersEstado();
    document.getElementById('banner-processing').style.display = 'flex';

    try {
      const endpoints = AppConfig.getEndpoints();
      const response = await ApiClient.post(endpoints.consultarPago, {
        idempotencyKey: this.idempotencyKeyActual
      });

      this.ocultarBannersEstado();

      if (response && response.estado === 'EXITOSA') {
        if (response.saldoNuevo !== undefined && response.saldoNuevo !== null) {
          if (AppState.cuentaSeleccionada) {
            AppState.cuentaSeleccionada.saldo = parseFloat(response.saldoNuevo);
            App.actualizarHeaderCuenta();
          }
        }
        this.registrarMovimientoEnEstado(response);
        this.cerrarModal();
        this.mostrarTicketComprobante(response);
      } else if (response && (response.estado === 'TIMEOUT_REVISION' || response.estado === 'INICIADA')) {
        this.registrarMovimientoEnEstado(response);
        this.mostrarBannerPendiente('La transacción continúa en verificación por el proveedor externo.');
      } else {
        this.registrarMovimientoEnEstado(response);
        this.mostrarBannerRechazo(response.mensajeGestoPago || 'La transacción resultó rechazada.');
      }
    } catch (err) {
      this.ocultarBannersEstado();
      this.mostrarBannerErrorRed(err.message);
    }
  },

  mostrarBannerRechazo(msg) {
    const b = document.getElementById('banner-rejected');
    document.getElementById('banner-rejected-msg').textContent = msg;
    b.style.display = 'flex';
  },

  mostrarBannerPendiente(msg) {
    const b = document.getElementById('banner-pending');
    document.getElementById('banner-pending-msg').textContent = msg;
    b.style.display = 'flex';
  },

  mostrarBannerErrorRed(msg) {
    const b = document.getElementById('banner-network-error');
    document.getElementById('banner-network-msg').textContent = msg;
    b.style.display = 'flex';
  },

  mostrarTicketComprobante(compra) {
    if (!compra) return;
    const esExitosa = compra.estado === 'EXITOSA' || compra.estado === 'APROBADA';
    const logoEl = document.getElementById('ticket-service-logo');
    const titleEl = document.getElementById('ticket-status-title');
    const badgeEl = document.getElementById('ticket-status-badge');
    const msgEl = document.getElementById('ticket-status-msg');
    const montoEl = document.getElementById('ticket-monto');

    const serviceIcon = (typeof Catalogo !== 'undefined' && Catalogo.obtenerIcono)
      ? Catalogo.obtenerIcono(compra.servicio)
      : (esExitosa ? '✅' : '❌');

    if (logoEl) {
      const logoSrc = (typeof Catalogo !== 'undefined' && Catalogo.resolverUrlLogo)
        ? Catalogo.resolverUrlLogo(compra)
        : (compra.urlLogo || '');
      if (logoSrc) {
        logoEl.innerHTML = `<img src="${logoSrc}" alt="${compra.servicio || 'Servicio'}"
          style="width:48px;height:48px;object-fit:contain;border-radius:8px;background:#fff;padding:2px;"
          onerror="this.outerHTML='<span>${serviceIcon}</span>'">`;
      } else {
        logoEl.textContent = serviceIcon;
      }
    }
    if (titleEl) {
      titleEl.textContent = esExitosa ? '¡Pago Aplicado con Éxito!' : 'Transacción Rechazada';
    }
    if (badgeEl) {
      badgeEl.textContent = compra.estado || (esExitosa ? 'EXITOSA' : 'FALLIDA');
      badgeEl.className = esExitosa ? 'badge-success' : 'badge-rejected';
      badgeEl.style.background = '';
      badgeEl.style.color = '';
      badgeEl.style.display = 'inline-block';
      badgeEl.style.padding = '4px 12px';
      badgeEl.style.borderRadius = '20px';
      badgeEl.style.fontWeight = '700';
      badgeEl.style.fontSize = '12px';
    }
    if (msgEl) {
      msgEl.textContent = compra.mensajeGestoPago
        ? `${compra.codigoGestoPago ? `[${compra.codigoGestoPago}] ` : ''}${compra.mensajeGestoPago}`
        : '';
    }

    document.getElementById('ticket-folio').textContent =
      compra.folioGestoPago || (compra.idTransaccion ? `TX-${compra.idTransaccion}` : '-');
    document.getElementById('ticket-provider-tx').textContent =
      compra.idTransaccionProveedor || '-';
    document.getElementById('ticket-upc').textContent = compra.codigoUpc || 'N/A';
    document.getElementById('ticket-auth').textContent =
      compra.autorizacionGestoPago || '-';
    document.getElementById('ticket-servicio').textContent = compra.servicio || 'Servicio';
    document.getElementById('ticket-producto').textContent = compra.producto || 'Producto';
    document.getElementById('ticket-referencia').textContent = compra.referencia || '-';
    document.getElementById('ticket-cuenta').textContent = compra.numeroCuenta
      ? `•••• •••• ${String(compra.numeroCuenta).slice(-4)}`
      : '-';

    if (montoEl) {
      montoEl.textContent = `$${parseFloat(compra.monto || 0).toFixed(2)} MXN`;
      montoEl.style.color = esExitosa ? 'var(--accent)' : 'var(--danger)';
    }
    document.getElementById('ticket-saldo-ant').textContent = compra.saldoAnterior != null
      ? `$${parseFloat(compra.saldoAnterior).toFixed(2)} MXN`
      : '-';
    document.getElementById('ticket-saldo-nuevo').textContent = compra.saldoNuevo != null
      ? `$${parseFloat(compra.saldoNuevo).toFixed(2)} MXN`
      : (compra.saldoAnterior != null && !esExitosa ? `$${parseFloat(compra.saldoAnterior).toFixed(2)} MXN` : '-');
    document.getElementById('ticket-idempotencia').textContent = compra.idempotencyKey || '-';
    document.getElementById('ticket-fecha').textContent = compra.fecha
      ? new Date(compra.fecha).toLocaleString('es-MX')
      : new Date().toLocaleString('es-MX');

    const leyendaBox = document.getElementById('ticket-leyenda-box');
    const leyendaText = document.getElementById('ticket-leyenda-text');
    if (compra.ticket) {
      leyendaText.textContent = compra.ticket;
      leyendaBox.style.display = 'block';
    } else {
      leyendaBox.style.display = 'none';
    }

    document.getElementById('modal-ticket').classList.add('active');
  },

  cerrarTicket() {
    document.getElementById('modal-ticket').classList.remove('active');
  }
};