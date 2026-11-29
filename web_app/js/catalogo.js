/**
 * Módulo de Catálogo de Servicios y Productos GestoPago
 * Incluye semáforo de concurrencia para imágenes, caché de fallos y respaldo visual.
 */
const Catalogo = {
  CATEGORIAS_PRINCIPALES: [
    'TODOS',
    'TELEFONÍA',
    'SERVICIOS',
    'INTERNET/TV',
    'ENTRETENIMIENTO'
  ],

  // Semáforo: máximo de imágenes cargando al mismo tiempo
  MAX_CONCURRENT_LOGOS: 6,
  activasLogos: 0,
  colaLogos: [],

  // URLs que ya fallaron para no reintentarlas en cada filtro o búsqueda
  logosFallidos: new Set(),

  async cargar() {
    const grid = document.getElementById('products-grid');
    const loading = document.getElementById('catalogo-loading');
    const errorBox = document.getElementById('catalogo-error');
    const chipsContainer = document.getElementById('category-chips');

    grid.innerHTML = '';
    errorBox.style.display = 'none';
    loading.style.display = 'flex';

    try {
      const endpoints = AppConfig.getEndpoints();
      const response = await ApiClient.get(endpoints.catalogo);

      if (response && Array.isArray(response.productos)) {
        AppState.productos = response.productos;
      } else if (Array.isArray(response)) {
        AppState.productos = response;
      } else {
        AppState.productos = [];
      }

      if (!AppState.categoriaActiva) {
        AppState.categoriaActiva = 'TODOS';
      }

      loading.style.display = 'none';
      this.renderCategorias(chipsContainer);
      this.renderProductos();
    } catch (err) {
      loading.style.display = 'none';
      errorBox.textContent = `Error al cargar el catálogo de servicios: ${err.message}`;
      errorBox.style.display = 'block';
    }
  },

  clasificarCategoria(servicio) {
    const s = (servicio || '').toUpperCase().trim();
    if (!s) return 'SERVICIOS';

    if (
      s.includes('TEL') || s.includes('MOVIL') || s.includes('MÓVIL') ||
      s.includes('RECARGA') || s.includes('BAIT') || s.includes('DIRI') ||
      s.includes('FREEDOMPOP') || s.includes('FLASH') || s.includes('WEEX') ||
      s.includes('VIRGIN') || s.includes('PILLOPHONE') || s.includes('COMPARTFON') ||
      s.includes('BIGCEL') || s.includes('MACROPAY') || s.includes('AIRALO') ||
      s.includes('NEOWAY') || s.includes('BENEFI')
    ) {
      return 'TELEFONÍA';
    }

    if (
      s.includes('INTERNET') || s.includes('TV') || s.includes('CABLE') ||
      s.includes('DISH') || s.includes('SKY') || s.includes('IZZI') ||
      s.includes('MEGACABLE') || s.includes('TOTALPLAY') || s.includes('ENLACE') ||
      s.includes('BLUETELECOM')
    ) {
      return 'INTERNET/TV';
    }

    if (
      s.includes('GAME') || s.includes('XBOX') || s.includes('PLAYSTATION') ||
      s.includes('NINTENDO') || s.includes('STEAM') || s.includes('ROBLOX') ||
      s.includes('FREE FIRE') || s.includes('CALL OF DUTY') || s.includes('BLIZZARD') ||
      s.includes('CINE') || s.includes('SPOTIFY') || s.includes('NETFLIX') ||
      s.includes('DISNEY') || s.includes('AMAZON') || s.includes('ACUARIO') ||
      s.includes('ENTRETENIMIENTO') || s.includes('JUEGO')
    ) {
      return 'ENTRETENIMIENTO';
    }

    return 'SERVICIOS';
  },

  renderCategorias(container) {
    if (!container) return;
    const activa = (AppState.categoriaActiva || 'TODOS').toUpperCase();

    container.innerHTML = '';
    this.CATEGORIAS_PRINCIPALES.forEach(cat => {
      const isSelected = activa === cat;
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `chip ${isSelected ? 'active' : ''}`;
      btn.textContent = cat;
      btn.onclick = () => Catalogo.filtrarCategoria(cat);
      container.appendChild(btn);
    });
  },

  filtrarCategoria(cat) {
    AppState.categoriaActiva = cat || 'TODOS';
    this.renderCategorias(document.getElementById('category-chips'));
    this.renderProductos();
  },

  filtrarPorTexto(query) {
    AppState.filtroTexto = (query || '').toLowerCase().trim();
    this.renderProductos();
  },

  /**
   * Construye la URL del logo priorizando el proxy en Spring Boot por idServicio.
   */
  resolverUrlLogo(prod) {
    if (!prod || typeof prod !== 'object') return '';

    const fallidos = this.logosFallidos instanceof Set
      ? this.logosFallidos
      : (this.logosFallidos = new Set());

    const baseUrl = (typeof AppConfig !== 'undefined' && AppConfig.getBaseUrl)
      ? AppConfig.getBaseUrl().replace(/\/+$/, '')
      : '';

    const idServicio =
      prod.idServicio ??
      prod.id_servicio ??
      prod.servicioId ??
      prod.productoObj?.idServicio ??
      null;

    if (idServicio !== null && idServicio !== undefined && String(idServicio).trim() !== '') {
      const cleanId = encodeURIComponent(String(idServicio).trim());
      const proxyUrl = `${baseUrl}/gestopago/servicios/logo/${cleanId}`;
      if (fallidos.has(proxyUrl)) return '';
      return proxyUrl;
    }

    const candidate =
      prod.urlLogo ||
      prod.logoUrl ||
      prod.logo_url ||
      prod.url_logo ||
      prod.imagen ||
      prod.imagenUrl ||
      prod.productoObj?.urlLogo ||
      '';

    const trimmed = String(candidate || '').trim();
    if (!trimmed) return '';

    if (/gestopago\.portalventas\.net\/gestopago\/logo\//i.test(trimmed)) {
      return '';
    }

    if (fallidos.has(trimmed)) return '';
    if (/^(https?:\/\/|data:image\/)/i.test(trimmed)) {
      return trimmed;
    }

    const cleanPath = trimmed.replace(/^\/+/, '');
    return baseUrl ? `${baseUrl}/${cleanPath}` : `/${cleanPath}`;
  },

  /**
   * Encola una <img> para asignar su src respetando el límite del semáforo.
   */
  encolarLogo(imgEl, url) {
    if (!imgEl || !url) return;

    const tarea = () => {
      this.activasLogos++;

      const liberar = () => {
        this.activasLogos = Math.max(0, this.activasLogos - 1);
        this.procesarColaLogos();
      };

      imgEl.addEventListener('load', liberar, { once: true });
      imgEl.addEventListener('error', () => {
        this.marcarLogoFallido(imgEl);
        liberar();
      }, { once: true });

      imgEl.src = url;
    };

    if (this.activasLogos < this.MAX_CONCURRENT_LOGOS) {
      tarea();
    } else {
      this.colaLogos.push(tarea);
    }
  },

  procesarColaLogos() {
    while (this.activasLogos < this.MAX_CONCURRENT_LOGOS && this.colaLogos.length > 0) {
      const siguiente = this.colaLogos.shift();
      if (typeof siguiente === 'function') {
        siguiente();
      }
    }
  },

  marcarLogoFallido(imgEl) {
    if (!imgEl) return;
    const fallidos = this.logosFallidos instanceof Set
      ? this.logosFallidos
      : (this.logosFallidos = new Set());

    const currentSrc = imgEl.getAttribute('src') || '';
    if (currentSrc) {
      fallidos.add(currentSrc);
    }
    imgEl.style.display = 'none';
    if (imgEl.nextElementSibling) {
      imgEl.nextElementSibling.style.display = 'flex';
    }
  },

  renderProductos() {
    const grid = document.getElementById('products-grid');
    const emptyState = document.getElementById('catalogo-empty');
    grid.innerHTML = '';

    // Reinicia cola pendiente al re-renderizar filtros/búsqueda
    this.colaLogos = [];

    const catActiva = (AppState.categoriaActiva || 'TODOS').toUpperCase();

    const filtrados = AppState.productos.filter(p => {
      const catProducto = this.clasificarCategoria(p.servicio);
      const matchCat = catActiva === 'TODOS' || catProducto === catActiva;
      const matchText = !AppState.filtroTexto ||
        (p.producto && p.producto.toLowerCase().includes(AppState.filtroTexto)) ||
        (p.servicio && p.servicio.toLowerCase().includes(AppState.filtroTexto));
      return matchCat && matchText;
    });

    if (filtrados.length === 0) {
      emptyState.style.display = 'block';
      return;
    }
    emptyState.style.display = 'none';

    filtrados.forEach(prod => {
      const card = document.createElement('div');
      card.className = 'product-card';
      card.onclick = () => Pago.abrirModalCompra(prod.idProducto);

      const precioFijo = parseFloat(prod.precio);
      const tienePrecioFijo = !isNaN(precioFijo) && precioFijo > 0;
      const precioTexto = tienePrecioFijo
        ? `$${precioFijo.toFixed(2)}`
        : 'Monto Libre';

      const logoSrc = this.resolverUrlLogo(prod);
      const inicial = this.escapeHtml((prod.servicio || prod.producto || 'GP').trim().slice(0, 4).toUpperCase());

      const logoHtml = logoSrc
        ? `<img data-src="${this.escapeHtml(logoSrc)}" alt="${this.escapeHtml(prod.producto || prod.servicio)}"
              class="bank-prod-logo-img" referrerpolicy="no-referrer">
           <span class="bank-prod-logo-fallback" style="display:none;">${inicial}</span>`
        : `<span class="bank-prod-logo-fallback" style="display:flex;">${inicial}</span>`;

      card.innerHTML = `
        <div class="bank-prod-logo-box">${logoHtml}</div>
        <div class="bank-prod-title">${this.escapeHtml(prod.producto)}</div>
        <div class="bank-prod-provider">${this.escapeHtml(prod.servicio)}</div>
        <div class="bank-prod-price">${precioTexto}</div>
      `;

      grid.appendChild(card);

      if (logoSrc) {
        const imgEl = card.querySelector('.bank-prod-logo-img');
        this.encolarLogo(imgEl, logoSrc);
      }
    });
  },

  escapeHtml(text) {
    if (!text) return '';
    const div = document.createElement('div');
    div.textContent = text;
    return div.innerHTML;
  }
};