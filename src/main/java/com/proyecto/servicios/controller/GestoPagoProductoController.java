package com.proyecto.servicios.controller;

import com.proyecto.servicios.entity.gestopago.GestoPagoToken;
import com.proyecto.servicios.model.gestopago.GestoPagoProductListResponse;
import com.proyecto.servicios.service.GestoPagoProductService;
import com.proyecto.servicios.service.GestoPagoTokenService;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.client.RestTemplate;

import java.time.Instant;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;

@RestController
@RequestMapping("/gestopago")
@Slf4j
public class GestoPagoProductoController {

    private static final long MEDIA_CACHE_TTL_SECONDS = 86400; // 24 horas en memoria

    private final GestoPagoProductService gestoPagoProductService;
    private final GestoPagoTokenService gestoPagoTokenService;
    private final RestTemplate restTemplate;
    private final Map<String, CacheEntry> mediaCache = new ConcurrentHashMap<>();

    @Value("${gestopago.service.url:https://gestopago.portalventas.net}")
    private String gestopagoServiceUrl;

    @Value("${gestopago.auth.id-distribuidor:83}")
    private Integer idDistribuidor;

    @Value("${gestopago.auth.codigo-dispositivo:GPS83-TPV-17}")
    private String codigoDispositivo;

    @Value("${gestopago.api-key:}")
    private String apiKey;

    public GestoPagoProductoController(
            GestoPagoProductService gestoPagoProductService,
            GestoPagoTokenService gestoPagoTokenService,
            RestTemplate restTemplate) {
        this.gestoPagoProductService = gestoPagoProductService;
        this.gestoPagoTokenService = gestoPagoTokenService;
        this.restTemplate = restTemplate;
    }

    @GetMapping(value = "/productos", produces = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<GestoPagoProductListResponse> obtenerProductos() {
        log.info("Petición recibida en endpoint GET /gestopago/productos");
        GestoPagoProductListResponse response = gestoPagoProductService.obtenerProductos();
        return new ResponseEntity<>(response, HttpStatus.OK);
    }

    @PostMapping(value = "/sincronizar", produces = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<GestoPagoProductListResponse> sincronizarCatalogo() {
        log.info("Petición recibida en endpoint POST /gestopago/sincronizar");
        GestoPagoProductListResponse response = gestoPagoProductService.sincronizarCatalogoDesdeGestoPago();
        return new ResponseEntity<>(response, HttpStatus.OK);
    }

    @GetMapping("/servicios/logo/{idServicio}")
    public ResponseEntity<byte[]> obtenerLogoServicio(@PathVariable String idServicio) {
        if (idServicio == null || !idServicio.matches("^[0-9]+$")) {
            return ResponseEntity.badRequest().build();
        }

        String baseUrl = gestopagoServiceUrl.replaceAll("/+$", "");
        String url = baseUrl + "/sistema/images/gestopago/servicios/" + idServicio + ".png";
        byte[] bytes = obtenerConCache(url);

        if (bytes != null && bytes.length > 0) {
            HttpHeaders headers = new HttpHeaders();
            headers.setContentType(MediaType.IMAGE_PNG);
            headers.setCacheControl(CacheControl.maxAge(24, TimeUnit.HOURS).cachePublic());
            return new ResponseEntity<>(bytes, headers, HttpStatus.OK);
        }

        // Respaldo 1: imagen por defecto en classpath:static/images/logo-default.png
        try {
            org.springframework.core.io.ClassPathResource fallbackResource = new org.springframework.core.io.ClassPathResource(
                    "static/images/logo-default.png");
            if (fallbackResource.exists()) {
                byte[] fallbackBytes = fallbackResource.getInputStream().readAllBytes();
                if (fallbackBytes.length > 0) {
                    HttpHeaders headers = new HttpHeaders();
                    headers.setContentType(MediaType.IMAGE_PNG);
                    headers.setCacheControl(CacheControl.maxAge(24, TimeUnit.HOURS).cachePublic());
                    return new ResponseEntity<>(fallbackBytes, headers, HttpStatus.OK);
                }
            }
        } catch (Exception ex) {
            log.debug("No se pudo cargar imagen por defecto desde classpath: {}", ex.getMessage());
        }

        // Respaldo 2: insignia SVG con 200 OK si no existe archivo por defecto
        String svg = """
                <svg xmlns="http://www.w3.org/2000/svg" width="120" height="120" viewBox="0 0 120 120">
                  <rect width="120" height="120" rx="20" fill="#1e293b"/>
                  <circle cx="60" cy="46" r="18" fill="#38bdf8" fill-opacity="0.2" stroke="#38bdf8" stroke-width="2.5"/>
                  <text x="60" y="52" font-family="Arial, sans-serif" font-size="14" font-weight="bold" fill="#e2e8f0" text-anchor="middle">GP</text>
                  <text x="60" y="88" font-family="Arial, sans-serif" font-size="11" fill="#94a3b8" text-anchor="middle">SERVICIO</text>
                </svg>
                """;
        HttpHeaders svgHeaders = new HttpHeaders();
        svgHeaders.setContentType(MediaType.valueOf("image/svg+xml"));
        svgHeaders.setCacheControl(CacheControl.maxAge(24, TimeUnit.HOURS).cachePublic());
        return new ResponseEntity<>(svg.getBytes(java.nio.charset.StandardCharsets.UTF_8), svgHeaders, HttpStatus.OK);
    }

    @GetMapping("/referencias/imagen/{idServicio}")
    public ResponseEntity<byte[]> obtenerImagenReferencia(@PathVariable String idServicio) {
        if (idServicio == null || !idServicio.matches("^[0-9]+$")) {
            return ResponseEntity.badRequest().build();
        }

        String baseUrl = gestopagoServiceUrl.replaceAll("/+$", "");
        String url = baseUrl + "/sistema/images/gestopago/referencias/" + idServicio + ".jpg";
        byte[] bytes = obtenerConCache(url);

        if (bytes == null || bytes.length == 0) {
            return ResponseEntity.notFound().build();
        }

        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.IMAGE_JPEG);
        headers.setCacheControl(CacheControl.maxAge(24, TimeUnit.HOURS).cachePublic());
        return new ResponseEntity<>(bytes, headers, HttpStatus.OK);
    }

    private byte[] obtenerConCache(String url) {
        CacheEntry cached = mediaCache.get(url);
        if (cached != null && !cached.isExpired()) {
            return cached.data;
        }

        byte[] descargado = descargarConAutenticacion(url);
        if (descargado != null && descargado.length > 0) {
            mediaCache.put(url, new CacheEntry(descargado, Instant.now().plusSeconds(MEDIA_CACHE_TTL_SECONDS)));
        }
        return descargado;
    }

    private byte[] descargarConAutenticacion(String url) {
        try {
            String bearerToken = resolverBearerToken();
            if (bearerToken == null || bearerToken.isBlank()) {
                log.warn("No hay token activo de GestoPago para descargar {}", url);
                return null;
            }

            HttpHeaders headers = new HttpHeaders();
            headers.set("Authorization", bearerToken);
            if (apiKey != null && !apiKey.isBlank()) {
                headers.set("X-API-Key", apiKey);
            }

            ResponseEntity<byte[]> response = restTemplate.exchange(
                    url,
                    HttpMethod.GET,
                    new HttpEntity<>(headers),
                    byte[].class);

            if (response.getStatusCode().is2xxSuccessful() && response.getBody() != null) {
                return response.getBody();
            }
            return null;
        } catch (Exception ex) {
            log.warn("Error descargando recurso de GestoPago {}: {}", url, ex.getMessage());
            return null;
        }
    }

    private String resolverBearerToken() {
        Optional<GestoPagoToken> tokenOpt = gestoPagoTokenService.obtenerTokenActivo(idDistribuidor, codigoDispositivo);
        if (tokenOpt.isEmpty() || tokenOpt.get().getToken() == null || tokenOpt.get().getToken().isBlank()) {
            gestoPagoTokenService.renovarToken();
            tokenOpt = gestoPagoTokenService.obtenerTokenActivo(idDistribuidor, codigoDispositivo);
        }

        if (tokenOpt.isEmpty() || tokenOpt.get().getToken() == null || tokenOpt.get().getToken().isBlank()) {
            return null;
        }

        String raw = tokenOpt.get().getToken().trim();
        String prefijo = (tokenOpt.get().getTokenType() != null && !tokenOpt.get().getTokenType().isBlank())
                ? tokenOpt.get().getTokenType().trim()
                : "Bearer";

        return raw.toLowerCase().startsWith("bearer ") ? raw : prefijo + " " + raw;
    }

    private record CacheEntry(byte[] data, Instant expiresAt) {
        boolean isExpired() {
            return Instant.now().isAfter(expiresAt);
        }
    }
}