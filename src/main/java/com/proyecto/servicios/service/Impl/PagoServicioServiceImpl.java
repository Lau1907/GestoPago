package com.proyecto.servicios.service.Impl;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.proyecto.servicios.client.GestoPagoPaymentClient;
import com.proyecto.servicios.entity.gestopago.EstadoTransaccion;
import com.proyecto.servicios.entity.gestopago.GestoPagoToken;
import com.proyecto.servicios.entity.gestopago.TransaccionPago;
import com.proyecto.servicios.entity.onboarding.Cuenta;
import com.proyecto.servicios.entity.onboarding.EstatusCuenta;
import com.proyecto.servicios.entity.onboarding.Usuario;
import com.proyecto.servicios.exception.*;
import com.proyecto.servicios.model.gestopago.*;
import com.proyecto.servicios.repositorys.gestopago.CatalogoProductoRepository;
import com.proyecto.servicios.repositorys.gestopago.TransaccionPagoRepository;
import com.proyecto.servicios.repositorys.onboarding.CuentaRepository;
import com.proyecto.servicios.repositorys.onboarding.UsuarioRepository;
import com.proyecto.servicios.service.AesEncryptionService;
import com.proyecto.servicios.service.EmailService;
import com.proyecto.servicios.service.GestoPagoProductService;
import com.proyecto.servicios.service.GestoPagoTokenService;
import com.proyecto.servicios.service.PagoServicioService;
import feign.FeignException;
import feign.RetryableException;
import jakarta.xml.bind.JAXBContext;
import jakarta.xml.bind.JAXBException;
import jakarta.xml.bind.Unmarshaller;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.lang3.StringUtils;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import javax.xml.stream.XMLInputFactory;
import javax.xml.stream.XMLStreamException;
import javax.xml.stream.XMLStreamReader;
import java.io.StringReader;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

@Service
@Slf4j
public class PagoServicioServiceImpl implements PagoServicioService {

    private static final JAXBContext JAXB_CONTEXT;

    static {
        try {
            JAXB_CONTEXT = JAXBContext.newInstance(GestoPagoTxResponse.class);
        } catch (JAXBException e) {
            throw new IllegalStateException("Error al inicializar JAXBContext para GestoPagoTxResponse", e);
        }
    }

    private final CuentaRepository cuentaRepository;
    private final TransaccionPagoRepository transaccionPagoRepository;
    private final GestoPagoProductService gestoPagoProductService;
    private final GestoPagoPaymentClient gestoPagoPaymentClient;
    private final GestoPagoTokenService gestoPagoTokenService;
    private final CatalogoProductoRepository catalogoProductoRepository;
    private final UsuarioRepository usuarioRepository;
    private final PasswordEncoder passwordEncoder;
    private final AesEncryptionService aesEncryptionService;
    private final ObjectMapper objectMapper;
    private final EmailService emailService;

    @Value("${gestopago.auth.id-distribuidor:83}")
    private Integer idDistribuidor;

    @Value("${gestopago.auth.codigo-dispositivo:GPS83-TPV-17}")
    private String codigoDispositivo;

    @Value("${gestopago.auth.bearer-token:}")
    private String fallbackBearerToken;

    @Value("${gestopago.auth.password:}")
    private String password;

    @Value("${gestopago.api-key:}")
    private String apiKey;

    @Autowired
    public PagoServicioServiceImpl(CuentaRepository cuentaRepository,
            TransaccionPagoRepository transaccionPagoRepository,
            GestoPagoProductService gestoPagoProductService,
            GestoPagoPaymentClient gestoPagoPaymentClient,
            GestoPagoTokenService gestoPagoTokenService,
            CatalogoProductoRepository catalogoProductoRepository,
            UsuarioRepository usuarioRepository,
            PasswordEncoder passwordEncoder,
            @Autowired(required = false) AesEncryptionService aesEncryptionService,
            @Autowired(required = false) ObjectMapper objectMapper,
            @Autowired(required = false) EmailService emailService) {
        this.cuentaRepository = cuentaRepository;
        this.transaccionPagoRepository = transaccionPagoRepository;
        this.gestoPagoProductService = gestoPagoProductService;
        this.gestoPagoPaymentClient = gestoPagoPaymentClient;
        this.gestoPagoTokenService = gestoPagoTokenService;
        this.catalogoProductoRepository = catalogoProductoRepository;
        this.usuarioRepository = usuarioRepository;
        this.passwordEncoder = passwordEncoder;
        this.aesEncryptionService = aesEncryptionService != null ? aesEncryptionService
                : new AesEncryptionServiceImpl();
        this.objectMapper = objectMapper != null ? objectMapper : new ObjectMapper();
        this.emailService = emailService;
    }

    public PagoServicioServiceImpl(CuentaRepository cuentaRepository,
            TransaccionPagoRepository transaccionPagoRepository,
            GestoPagoProductService gestoPagoProductService,
            GestoPagoPaymentClient gestoPagoPaymentClient,
            GestoPagoTokenService gestoPagoTokenService,
            CatalogoProductoRepository catalogoProductoRepository) {
        this(cuentaRepository, transaccionPagoRepository, gestoPagoProductService,
                gestoPagoPaymentClient, gestoPagoTokenService, catalogoProductoRepository,
                null, null, new AesEncryptionServiceImpl(), new ObjectMapper(), null);
    }

    @Override
    @Transactional
    public PagoServicioResponse pagarServicio(PagoServicioRequest request) {
        log.info("Iniciando procesamiento de pago de servicio. IdempotencyKey={}, Cuenta={}, Producto={}, Monto={}",
                request.getIdempotencyKey(), request.getNumeroCuenta(), request.getIdProducto(), request.getMonto());

        // 1. Control de Idempotencia: Verificar si la clave ya fue registrada
        Optional<TransaccionPago> txExistenteOpt = transaccionPagoRepository
                .findByIdempotencyKey(request.getIdempotencyKey());
        if (txExistenteOpt.isPresent()) {
            TransaccionPago txExistente = txExistenteOpt.get();
            if (txExistente.getEstatus() == EstadoTransaccion.EXITOSA
                    || txExistente.getEstatus() == EstadoTransaccion.FALLIDA) {
                log.info("Transacción ya finalizada (estatus={}). Retornando respuesta idempotente para clave={}",
                        txExistente.getEstatus(), request.getIdempotencyKey());
                return mapToResponse(txExistente);
            }
            if (txExistente.getEstatus() == EstadoTransaccion.TIMEOUT_REVISION) {
                log.warn("Solicitud duplicada sobre transacción en revisión por timeout previo. IdempotencyKey={}",
                        request.getIdempotencyKey());
                throw new TransaccionDuplicadaException(request.getIdempotencyKey());
            }
            if (txExistente.getEstatus() == EstadoTransaccion.INICIADA) {
                log.warn(
                        "Solicitud duplicada: la transacción se encuentra actualmente en procesamiento. IdempotencyKey={}",
                        request.getIdempotencyKey());
                throw new TransaccionDuplicadaException(request.getIdempotencyKey());
            }
        }

        // 2. Concurrencia y Consistencia: Bloqueo Pesimista (PESSIMISTIC_WRITE) sobre
        // la cuenta bancaria
        Cuenta cuenta = cuentaRepository.findByNumeroCuentaForUpdate(request.getNumeroCuenta())
                .orElseThrow(() -> new CuentaNoEncontradaException(request.getNumeroCuenta()));

        // 3. Validaciones de Negocio Previas
        if (cuenta.getCliente() == null || !cuenta.getCliente().getId().equals(request.getClienteId())) {
            log.error("Violación de seguridad: La cuenta '{}' no pertenece al cliente ID {}",
                    request.getNumeroCuenta(), request.getClienteId());
            throw new CuentaNoPerteneceAlClienteException(request.getNumeroCuenta(), request.getClienteId());
        }

        if (!Boolean.TRUE.equals(cuenta.getCliente().getActivo())) {
            log.warn("El cliente ID {} se encuentra inactivo", request.getClienteId());
            throw new ClienteInactivoException("El cliente titular de la cuenta no se encuentra activo en el sistema");
        }

        if (cuenta.getEstatus() != EstatusCuenta.ACTIVA) {
            log.warn("La cuenta bancaria '{}' no está activa (Estatus: {})",
                    request.getNumeroCuenta(), cuenta.getEstatus());
            throw new CuentaInactivaException(request.getNumeroCuenta());
        }

        validarPinCliente(request.getClienteId(), request.getPin());

        if (cuenta.getSaldo().compareTo(request.getMonto()) < 0) {
            log.warn("Saldo insuficiente en cuenta '{}'. Saldo actual: {}, Monto requerido: {}",
                    request.getNumeroCuenta(), cuenta.getSaldo(), request.getMonto());
            throw new SaldoInsuficienteException(cuenta.getSaldo(), request.getMonto());
        }

        // 4. Validación de Reglas del Catálogo de GestoPago
        GestoPagoProductListResponse catalogo = gestoPagoProductService.obtenerProductos();
        GestoPagoProductoItem productoCatalogo = catalogo.getProductos().stream()
                .filter(p -> p.getIdProducto() != null && p.getIdProducto().equals(request.getIdProducto()))
                .findFirst()
                .orElseThrow(() -> new ProductoNoEncontradoException(request.getIdProducto()));

        validarReglasPrecio(productoCatalogo, request.getMonto());

        if (Boolean.TRUE.equals(productoCatalogo.getHasDigitoVerificador())
                && StringUtils.isBlank(request.getDigitoVerificador())) {
            throw new ErrorValidacionException(String.format(
                    "El producto '%s' requiere obligatoriamente un dígito verificador",
                    productoCatalogo.getProducto()));
        }

        // 5. Registro Inicial de la Transacción en estado INICIADA (Auditoría)
        BigDecimal saldoAnterior = cuenta.getSaldo();
        TransaccionPago transaccion = TransaccionPago.builder()
                .idempotencyKey(request.getIdempotencyKey())
                .cliente(cuenta.getCliente())
                .cuenta(cuenta)
                .numeroCuenta(cuenta.getNumeroCuenta())
                .idProducto(request.getIdProducto())
                .servicio(productoCatalogo.getServicio())
                .producto(productoCatalogo.getProducto())
                .monto(request.getMonto())
                .saldoAnterior(saldoAnterior)
                .referenciaServicio(request.getReferencia())
                .digitoVerificador(request.getDigitoVerificador())
                .codigoUpc(productoCatalogo.getCodigoUpc())
                .estatus(EstadoTransaccion.INICIADA)
                .fechaCreacion(LocalDateTime.now())
                .fechaActualizacion(LocalDateTime.now())
                .build();

        transaccion = transaccionPagoRepository.save(transaccion);

        // 6. Invocación al Servicio Externo de GestoPago (POST
        // /sistema/service/sendTx.do)
        String token = resolverBearerToken();
        String authorizationHeader = token.startsWith("Bearer ") ? token : "Bearer " + token;

        String responseXml;
        try {
            responseXml = invocarSendTx(
                    authorizationHeader,
                    request.getIdProducto(),
                    request.getMonto().toPlainString(),
                    request.getReferencia(),
                    request.getDigitoVerificador(),
                    productoCatalogo.getTipoFront(),
                    productoCatalogo.getIdServicio(),
                    productoCatalogo.getCodigoUpc());
        } catch (RetryableException e) {
            log.error("Timeout de comunicación con GestoPago para idempotencyKey={}: {}",
                    request.getIdempotencyKey(), e.getMessage());
            transaccion.setEstatus(EstadoTransaccion.TIMEOUT_REVISION);
            transaccion
                    .setMensajeRespuestaGestoPago(truncarMensaje("Tiempo de espera agotado con el proveedor externo"));
            transaccion = transaccionPagoRepository.save(transaccion);
            notificarComprobantePorCorreo(cuenta, mapToResponse(transaccion));

            throw new ExternalIntegrationException(
                    "Tiempo de espera agotado con el proveedor GestoPago. La transacción [Clave: "
                            + request.getIdempotencyKey()
                            + "] se encuentra en estado de verificación para confirmar su aplicación. "
                            + "Por favor no reintente el pago inmediatamente para evitar cobros duplicados.",
                    HttpStatus.GATEWAY_TIMEOUT, e);
        } catch (FeignException.Unauthorized e) {
            log.error("Error 401 Unauthorized en sendTx.do de GestoPago");
            transaccion.setEstatus(EstadoTransaccion.FALLIDA);
            transaccion.setMensajeRespuestaGestoPago(truncarMensaje("Autenticación no válida en el servicio externo"));
            transaccionPagoRepository.save(transaccion);
            throw new ExternalIntegrationException("Autenticación no válida en el servicio externo GestoPago",
                    HttpStatus.UNAUTHORIZED, e);
        } catch (FeignException.Forbidden e) {
            log.error("Error 403 Forbidden en sendTx.do de GestoPago: Token expirado o no autorizado");
            transaccion.setEstatus(EstadoTransaccion.FALLIDA);
            transaccion.setMensajeRespuestaGestoPago(truncarMensaje("Token expirado o no autorizado"));
            transaccionPagoRepository.save(transaccion);
            throw new ExternalIntegrationException("El Bearer Token ha expirado o no cuenta con autorización",
                    HttpStatus.FORBIDDEN, e);
        } catch (FeignException e) {
            log.error("Error Feign al consumir sendTx.do de GestoPago (Status {}): {}", e.status(), e.getMessage());
            transaccion.setEstatus(EstadoTransaccion.FALLIDA);
            transaccion
                    .setMensajeRespuestaGestoPago(truncarMensaje("Error en la comunicación con el servicio externo"));
            transaccionPagoRepository.save(transaccion);
            HttpStatus status = HttpStatus.resolve(e.status()) != null ? HttpStatus.resolve(e.status())
                    : HttpStatus.BAD_GATEWAY;
            throw new ExternalIntegrationException("Error de comunicación con el servicio externo GestoPago", status,
                    e);
        } catch (ExternalIntegrationException e) {
            transaccion.setEstatus(EstadoTransaccion.FALLIDA);
            transaccion.setMensajeRespuestaGestoPago(truncarMensaje(e.getMessage()));
            transaccionPagoRepository.save(transaccion);
            throw e;
        } catch (Exception e) {
            log.error("Fallo inesperado al procesar pago en GestoPago: {}", e.getMessage(), e);
            transaccion.setEstatus(EstadoTransaccion.FALLIDA);
            transaccion.setMensajeRespuestaGestoPago(
                    truncarMensaje("Fallo inesperado en el procesamiento de la transacción"));
            transaccionPagoRepository.save(transaccion);
            throw new ExternalIntegrationException("Fallo inesperado al conectar con el servicio externo GestoPago",
                    HttpStatus.INTERNAL_SERVER_ERROR, e);
        }

        // 7. Procesamiento del XML de Respuesta de GestoPago
        GestoPagoTxResponse txResponse = unmarshalXml(responseXml);

        if (txResponse.getMensaje() == null) {
            transaccion.setEstatus(EstadoTransaccion.FALLIDA);
            transaccionPagoRepository.save(transaccion);
            throw new ExternalIntegrationException("Respuesta sin encabezado de mensaje devuelta por GestoPago",
                    HttpStatus.BAD_GATEWAY);
        }

        String codigoRespuesta = txResponse.getMensaje().getCodigo();
        String textoRespuesta = txResponse.getMensaje().getTexto();
        String mensajeAmigable = formatearMensajeGestoPago(codigoRespuesta, textoRespuesta);

        transaccion.setCodigoRespuestaGestoPago(truncarMensaje(codigoRespuesta));
        transaccion.setMensajeRespuestaGestoPago(truncarMensaje(mensajeAmigable));

        if (txResponse.getTransaccion() != null) {
            GestoPagoTransaccionItem item = txResponse.getTransaccion();
            transaccion.setFolioGestoPago(truncarMensaje(item.getFolio()));
            transaccion.setIdTransaccionProveedor(truncarMensaje(item.getIdTransaccion()));
            transaccion.setAutorizacionGestoPago(truncarMensaje(item.getAutorizacion()));
            transaccion.setTicketGestoPago(item.getTicket());
        }

        // En GestoPago, el código "01" representa éxito
        if (!"01".equals(codigoRespuesta)) {
            log.warn("Transacción rechazada por GestoPago. Código: [{}], Mensaje: {}", codigoRespuesta, textoRespuesta);
            transaccion.setEstatus(EstadoTransaccion.FALLIDA);
            transaccion = transaccionPagoRepository.save(transaccion);
            PagoServicioResponse resp = mapToResponse(transaccion);
            notificarComprobantePorCorreo(cuenta, resp);
            return resp;
        }

        // 8. Débito Efectivo de la Cuenta Bancaria y Finalización Exitosa
        BigDecimal nuevoSaldo = cuenta.getSaldo().subtract(request.getMonto());
        cuenta.setSaldo(nuevoSaldo);
        cuentaRepository.save(cuenta);

        transaccion.setEstatus(EstadoTransaccion.EXITOSA);
        transaccion.setSaldoPosterior(nuevoSaldo);

        transaccion = transaccionPagoRepository.save(transaccion);
        log.info("Pago procesado exitosamente. IdempotencyKey={}, FolioGestoPago={}, NuevoSaldo={}",
                request.getIdempotencyKey(), transaccion.getFolioGestoPago(), nuevoSaldo);

        PagoServicioResponse resp = mapToResponse(transaccion);
        notificarComprobantePorCorreo(cuenta, resp);
        return resp;
    }

    @Override
    @Transactional(readOnly = true)
    public PagoServicioResponse consultarTransaccion(PagoConsultaRequest request) {
        log.info("Consultando estado de transacción con idempotencyKey={}", request.getIdempotencyKey());
        TransaccionPago transaccion = transaccionPagoRepository.findByIdempotencyKey(request.getIdempotencyKey())
                .orElseThrow(() -> new NegocioException(
                        "No se encontró ninguna transacción registrada con la clave de idempotencia: "
                                + request.getIdempotencyKey(),
                        HttpStatus.NOT_FOUND));

        return mapToResponse(transaccion);
    }

    private void notificarComprobantePorCorreo(Cuenta cuenta, PagoServicioResponse response) {
        if (emailService == null || response == null) {
            return;
        }
        try {
            String correoDestino = null;
            if (cuenta != null && cuenta.getCliente() != null
                    && StringUtils.isNotBlank(cuenta.getCliente().getCorreo())) {
                correoDestino = cuenta.getCliente().getCorreo().trim();
            } else if (usuarioRepository != null && response.getClienteId() != null) {
                correoDestino = usuarioRepository.findByClienteId(response.getClienteId())
                        .map(Usuario::getCorreo)
                        .filter(StringUtils::isNotBlank)
                        .map(String::trim)
                        .orElse(null);
            }

            if (StringUtils.isNotBlank(correoDestino)) {
                emailService.enviarComprobantePago(correoDestino, response);
            } else {
                log.debug("Cliente sin correo registrado; se omite envío de comprobante para idempotencyKey={}",
                        response.getIdempotencyKey());
            }
        } catch (Exception ex) {
            log.warn("No se pudo enviar comprobante por correo para idempotencyKey={}: {}",
                    response.getIdempotencyKey(), ex.getMessage());
        }
    }

    private String formatearMensajeGestoPago(String codigo, String texto) {
        if ("01".equals(codigo)) {
            return StringUtils.isNotBlank(texto) ? texto : "Operación aplicada exitosamente.";
        }
        if (StringUtils.isBlank(texto)) {
            return "La operación fue rechazada por el proveedor. No se aplicó ningún cargo a su cuenta.";
        }
        if (texto.contains("validIPS") || texto.contains("validationCompleted=false")) {
            return "La operación fue rechazada por el proveedor. No se aplicó ningún cargo a su cuenta.";
        }
        return texto;
    }

    private String truncarMensaje(String mensaje) {
        if (mensaje == null) {
            return null;
        }
        return StringUtils.abbreviate(mensaje, 250);
    }

    private void validarPinCliente(Integer clienteId, String pinIngresado) {
        if (StringUtils.isBlank(pinIngresado) || !pinIngresado.matches("^\\d{4}$")) {
            throw new ErrorValidacionException("El PIN de seguridad debe contener exactamente 4 dígitos numéricos");
        }

        if (usuarioRepository == null || passwordEncoder == null) {
            throw new IllegalStateException("UsuarioRepository y PasswordEncoder son requeridos para validar el PIN");
        }

        Usuario usuario = usuarioRepository.findByClienteId(clienteId)
                .orElseThrow(() -> new ErrorValidacionException("No se encontró el usuario asociado al cliente"));

        if (!Boolean.TRUE.equals(usuario.getActivo())) {
            throw new ClienteInactivoException("El usuario asociado al cliente no se encuentra activo");
        }

        if (StringUtils.isBlank(usuario.getPinHash())) {
            throw new ErrorValidacionException("El usuario no ha configurado su PIN de seguridad");
        }

        if (!passwordEncoder.matches(pinIngresado, usuario.getPinHash())) {
            throw new ErrorValidacionException("PIN de seguridad incorrecto");
        }
    }

    private void validarReglasPrecio(GestoPagoProductoItem producto, BigDecimal monto) {
        String precioConfigurado = producto.getPrecio();
        if (StringUtils.isNotBlank(precioConfigurado)) {
            try {
                BigDecimal precioFijo = new BigDecimal(precioConfigurado.trim());
                if (precioFijo.compareTo(BigDecimal.ZERO) > 0 && precioFijo.compareTo(monto) != 0) {
                    log.warn("Monto solicitado ({}) no coincide con precio fijo del producto ({})",
                            monto, precioFijo);
                    throw new MontoInvalidoProductoException(String.format(
                            "El monto enviado ($%s) no coincide con el precio fijo configurado para el producto '%s' ($%s)",
                            monto.toPlainString(), producto.getProducto(), precioFijo.toPlainString()));
                }
            } catch (NumberFormatException ignored) {
                // Precios no numéricos (ej. "VARIABLE", "LIBRE") admiten cualquier monto válido
                // mayor a 0
            }
        }
    }

    private String invocarSendTx(String authorizationHeader,
            Integer idProducto,
            String monto,
            String referencia,
            String digitoVerificador,
            Integer tipoFront,
            Integer idServicio) {
        return invocarSendTx(authorizationHeader, idProducto, monto, referencia, digitoVerificador, tipoFront,
                idServicio, null);
    }

    private String invocarSendTx(String authorizationHeader,
            Integer idProducto,
            String monto,
            String referencia,
            String digitoVerificador,
            Integer tipoFront,
            Integer idServicio,
            String upc) {
        log.info("Invocando sendTx: idProducto={}, monto={}, ref={}",
                idProducto, monto, enmascararReferencia(referencia));

        long startTime = System.currentTimeMillis();
        try {
            String random = String.valueOf(System.currentTimeMillis());
            Map<String, Object> payloadMap = new LinkedHashMap<>();
            payloadMap.put("idServicio", idServicio);
            payloadMap.put("idProducto", idProducto);
            payloadMap.put("referencia", referencia);
            payloadMap.put("montoPago", monto);
            payloadMap.put("upc", upc != null ? upc : "");
            payloadMap.put("unidad", "083");
            payloadMap.put("horaLocal", LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMddHHmmss")));
            if (StringUtils.isNotBlank(digitoVerificador)) {
                payloadMap.put("digitoVerificador", digitoVerificador);
            }

            String jsonPayload;
            try {
                jsonPayload = objectMapper.writeValueAsString(payloadMap);
            } catch (Exception e) {
                log.error("Error al serializar el payload de la transacción a JSON: {}", e.getMessage());
                throw new ExternalIntegrationException("Error al generar la carga de datos para GestoPago",
                        HttpStatus.INTERNAL_SERVER_ERROR, e);
            }

            String signed = aesEncryptionService.encrypt(jsonPayload);
            String apiKeyHeader = StringUtils.isNotBlank(apiKey) ? apiKey : null;

            log.info(
                    "Enviando transacción cifrada a GestoPago. idProducto={}, random={}, payloadSize={}, refEnmascarada={}",
                    idProducto, random, signed != null ? signed.length() : 0, enmascararReferencia(referencia));

            String responseXml = null;
            try {
                responseXml = gestoPagoPaymentClient.sendTxEncrypted(
                        authorizationHeader,
                        apiKeyHeader,
                        random,
                        signed);
            } catch (FeignException e) {
                throw e;
            } catch (Exception e) {
                log.warn("Excepción al invocar sendTxEncrypted, intentando sendTx estándar: {}", e.getMessage());
            }

            if (responseXml == null) {
                log.debug("sendTxEncrypted retornó null (mock no configurado o legacy), invocando sendTx estándar");
                responseXml = gestoPagoPaymentClient.sendTx(
                        authorizationHeader,
                        idProducto,
                        monto,
                        referencia,
                        digitoVerificador,
                        tipoFront,
                        idServicio);
            }

            return responseXml;
        } finally {
            long duration = System.currentTimeMillis() - startTime;
            log.info("Fin de la invocación externa a sendTx.do en {} ms", duration);
        }
    }

    private String enmascararReferencia(String ref) {
        if (StringUtils.isBlank(ref)) {
            return "";
        }
        if (ref.length() <= 4) {
            return "****";
        }
        return "*".repeat(ref.length() - 4) + ref.substring(ref.length() - 4);
    }

    @Override
    @Transactional(readOnly = true)
    public List<PagoServicioResponse> obtenerHistorial(PagoHistorialRequest request) {
        Integer clienteId = request != null ? request.getClienteId() : null;
        String numeroCuenta = request != null ? request.getNumeroCuenta() : null;
        boolean soloExitosas = request == null || request.getSoloExitosas() == null
                || Boolean.TRUE.equals(request.getSoloExitosas());

        List<TransaccionPago> transacciones;
        if (clienteId != null && clienteId > 0) {
            transacciones = transaccionPagoRepository.findByClienteIdOrderByFechaCreacionDesc(clienteId);
        } else if (StringUtils.isNotBlank(numeroCuenta)) {
            transacciones = transaccionPagoRepository.findByNumeroCuentaOrderByFechaCreacionDesc(numeroCuenta.trim());
        } else {
            transacciones = transaccionPagoRepository.findAll(Sort.by(Sort.Direction.DESC, "fechaCreacion"));
        }

        return transacciones.stream()
                .filter(tx -> !soloExitosas || tx.getEstatus() == EstadoTransaccion.EXITOSA)
                .map(this::mapToResponse)
                .toList();
    }

    private String resolverBearerToken() {
        Optional<GestoPagoToken> tokenOpt = gestoPagoTokenService.obtenerTokenActivo(idDistribuidor, codigoDispositivo);

        if (tokenOpt.isPresent() && StringUtils.isNotBlank(tokenOpt.get().getToken())) {
            return tokenOpt.get().getToken();
        }

        if (StringUtils.isNotBlank(fallbackBearerToken)) {
            log.info("Utilizando token de respaldo configurado en application.properties para pago");
            return fallbackBearerToken;
        }

        log.info("No se encontró token activo en BD para pago. Intentando renovación de token...");
        try {
            gestoPagoTokenService.renovarToken();
            tokenOpt = gestoPagoTokenService.obtenerTokenActivo(idDistribuidor, codigoDispositivo);
            if (tokenOpt.isPresent() && StringUtils.isNotBlank(tokenOpt.get().getToken())) {
                return tokenOpt.get().getToken();
            }
        } catch (Exception e) {
            log.error("Error al intentar renovar token de GestoPago: {}", e.getMessage());
        }

        throw new ExternalIntegrationException("No se dispone de un Bearer Token válido para procesar el pago",
                HttpStatus.UNAUTHORIZED);
    }

    private GestoPagoTxResponse unmarshalXml(String xmlContent) {
        if (StringUtils.isBlank(xmlContent)) {
            log.error("La respuesta XML obtenida de sendTx.do está vacía");
            throw new ExternalIntegrationException("Respuesta vacía del servicio externo GestoPago",
                    HttpStatus.BAD_GATEWAY);
        }

        try {
            XMLInputFactory xmlInputFactory = XMLInputFactory.newInstance();
            xmlInputFactory.setProperty(XMLInputFactory.SUPPORT_DTD, false);
            xmlInputFactory.setProperty(XMLInputFactory.IS_SUPPORTING_EXTERNAL_ENTITIES, false);

            XMLStreamReader xmlStreamReader = xmlInputFactory.createXMLStreamReader(new StringReader(xmlContent));
            Unmarshaller unmarshaller = JAXB_CONTEXT.createUnmarshaller();
            GestoPagoTxResponse response = (GestoPagoTxResponse) unmarshaller.unmarshal(xmlStreamReader);

            if (response == null || response.getMensaje() == null) {
                log.error("Estructura XML de sendTx.do no coincide con el formato esperado");
                throw new ExternalIntegrationException("Formato XML de respuesta no válido devuelto por GestoPago",
                        HttpStatus.BAD_GATEWAY);
            }

            return response;
        } catch (JAXBException | XMLStreamException e) {
            log.error("Error al deserializar el XML devuelto por GestoPago sendTx.do: {}", e.getMessage());
            throw new ExternalIntegrationException(
                    "Error en el procesamiento del XML devuelto por el servicio externo GestoPago",
                    HttpStatus.INTERNAL_SERVER_ERROR, e);
        }
    }

    private PagoServicioResponse mapToResponse(TransaccionPago tx) {
        String urlLogo = catalogoProductoRepository.findByIdProducto(tx.getIdProducto())
                .map(c -> GestoPagoProductServiceImpl.normalizarUrlLogo(c.getUrlLogo()))
                .orElse(null);

        String cuentaFinal = StringUtils.isNotBlank(tx.getNumeroCuenta())
                ? tx.getNumeroCuenta()
                : (tx.getCuenta() != null ? tx.getCuenta().getNumeroCuenta() : null);

        return PagoServicioResponse.builder()
                .idTransaccion(tx.getId())
                .idempotencyKey(tx.getIdempotencyKey())
                .numeroCuenta(cuentaFinal)
                .clienteId(tx.getCliente() != null ? tx.getCliente().getId() : null)
                .idProducto(tx.getIdProducto())
                .servicio(tx.getServicio())
                .producto(tx.getProducto())
                .monto(tx.getMonto())
                .saldoAnterior(tx.getSaldoAnterior())
                .saldoNuevo(tx.getSaldoPosterior())
                .referencia(tx.getReferenciaServicio())
                .estado(tx.getEstatus() != null ? tx.getEstatus().name() : null)
                .codigoGestoPago(tx.getCodigoRespuestaGestoPago())
                .mensajeGestoPago(tx.getMensajeRespuestaGestoPago())
                .folioGestoPago(tx.getFolioGestoPago())
                .idTransaccionProveedor(tx.getIdTransaccionProveedor())
                .codigoUpc(tx.getCodigoUpc())
                .autorizacionGestoPago(tx.getAutorizacionGestoPago())
                .ticket(tx.getTicketGestoPago())
                .fecha(tx.getFechaCreacion())
                .urlLogo(urlLogo)
                .build();
    }
}