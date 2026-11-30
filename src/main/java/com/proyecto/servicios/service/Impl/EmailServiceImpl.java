package com.proyecto.servicios.service.Impl;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.proyecto.servicios.model.gestopago.PagoServicioResponse;
import com.proyecto.servicios.service.EmailService;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Slf4j
@Service
public class EmailServiceImpl implements EmailService {

  private static final String BREVO_API_URL = "https://api.brevo.com/v3/smtp/email";
  private static final DateTimeFormatter FORMATO_FECHA = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss");

  private final HttpClient httpClient;
  private final ObjectMapper objectMapper;
  private final String brevoApiKey;
  private final String senderEmail;
  private final String senderName;

  @Autowired
  public EmailServiceImpl(
      @Value("${brevo.api.key:${BREVO_API_KEY:}}") String brevoApiKey,
      @Value("${brevo.sender.email:${BREVO_SENDER_EMAIL:${spring.mail.username:}}}") String senderEmail,
      @Value("${brevo.sender.name:GestoPago Bank}") String senderName) {
    this.brevoApiKey = brevoApiKey;
    this.senderEmail = senderEmail;
    this.senderName = StringUtils.hasText(senderName) ? senderName : "GestoPago Bank";
    this.objectMapper = new ObjectMapper();
    this.httpClient = HttpClient.newBuilder()
        .connectTimeout(Duration.ofSeconds(15))
        .build();
  }

  @Override
  public void enviarCodigoOtp(String destinatario, String codigoOtp, int minutosExpiracion) {
    if (!isBrevoConfigured()) {
      log.warn("Brevo no configurado (BREVO_API_KEY o BREVO_SENDER_EMAIL vacío). No se envió el correo 2FA a {}",
          destinatario);
      return;
    }

    String htmlBody = """
        <div style="font-family: Arial, sans-serif; max-width: 520px; margin: 0 auto; padding: 24px; border: 1px solid #e5e7eb; border-radius: 10px; background-color: #ffffff;">
          <h2 style="color: #111827; margin-top: 0;">Verificación en dos pasos (2FA)</h2>
          <p style="color: #374151; font-size: 15px; line-height: 1.5;">
            Utiliza el siguiente código de seguridad de 6 dígitos para completar tu inicio de sesión:
          </p>
          <div style="margin: 24px 0; padding: 16px; background-color: #f3f4f6; border-radius: 8px; text-align: center;">
            <span style="font-size: 32px; font-weight: bold; letter-spacing: 8px; color: #1d4ed8;">%s</span>
          </div>
          <p style="color: #4b5563; font-size: 14px; line-height: 1.5;">
            Este código expirará en <strong>%d minutos</strong>.
          </p>
          <p style="color: #6b7280; font-size: 12px; margin-top: 24px;">
            Si no solicitaste este código, puedes ignorar este mensaje.
          </p>
        </div>
        """
        .formatted(codigoOtp, minutosExpiracion);

    try {
      enviarPorBrevo(destinatario, "Tu código de verificación 2FA - GestoPago", htmlBody);
      log.info("Correo con código OTP 2FA enviado exitosamente a {}", destinatario);
    } catch (Exception ex) {
      log.error("Error al enviar correo 2FA a {}: {}", destinatario, ex.getMessage(), ex);
      throw new IllegalStateException("No se pudo enviar el código de verificación por correo electrónico.", ex);
    }
  }

  @Override
  public void enviarComprobantePago(String destinatario, PagoServicioResponse comprobante) {
    if (!StringUtils.hasText(destinatario) || comprobante == null) {
      log.warn("No se puede enviar comprobante de pago: destinatario o comprobante vacío.");
      return;
    }
    if (!isBrevoConfigured()) {
      log.warn("Brevo no configurado (BREVO_API_KEY o BREVO_SENDER_EMAIL vacío). No se envió el comprobante a {}",
          destinatario);
      return;
    }

    boolean esExitosa = "EXITOSA".equalsIgnoreCase(comprobante.getEstado())
        || "APROBADA".equalsIgnoreCase(comprobante.getEstado());
    String estadoTexto = esExitosa ? "PAGO EXITOSO"
        : (StringUtils.hasText(comprobante.getEstado()) ? comprobante.getEstado() : "TRANSACCIÓN RECHAZADA");
    String colorEstado = esExitosa ? "#16a34a" : "#dc2626";
    String folio = StringUtils.hasText(comprobante.getFolioGestoPago())
        ? comprobante.getFolioGestoPago()
        : (comprobante.getIdTransaccion() != null ? "TX-" + comprobante.getIdTransaccion() : "-");
    String fechaTexto = comprobante.getFecha() != null ? comprobante.getFecha().format(FORMATO_FECHA) : "-";
    String montoTexto = comprobante.getMonto() != null ? "$" + comprobante.getMonto().toPlainString() + " MXN"
        : "$0.00 MXN";
    BigDecimal saldoAnt = comprobante.getSaldoAnterior();
    BigDecimal saldoNvo = comprobante.getSaldoNuevo() != null ? comprobante.getSaldoNuevo()
        : (!esExitosa ? saldoAnt : null);
    String saldoAntTexto = saldoAnt != null ? "$" + saldoAnt.toPlainString() + " MXN" : "-";
    String saldoNvoTexto = saldoNvo != null ? "$" + saldoNvo.toPlainString() + " MXN" : "-";
    String mensajeDetalle = StringUtils.hasText(comprobante.getMensajeGestoPago())
        ? (StringUtils.hasText(comprobante.getCodigoGestoPago())
            ? "[" + comprobante.getCodigoGestoPago() + "] " + comprobante.getMensajeGestoPago()
            : comprobante.getMensajeGestoPago())
        : (esExitosa ? "Operación aplicada exitosamente."
            : "La operación fue rechazada por el proveedor. No se aplicó ningún cargo a su cuenta.");

    String htmlBody = """
        <div style="font-family: Arial, sans-serif; max-width: 560px; margin: 0 auto; padding: 24px; border: 1px solid #e5e7eb; border-radius: 10px; background-color: #ffffff; color: #111827;">
          <h2 style="margin-top: 0; color: #111827;">Comprobante Oficial de Pago</h2>
          <div style="margin: 12px 0 18px;">
            <span style="display: inline-block; padding: 6px 12px; border-radius: 999px; font-weight: bold; font-size: 12px; color: #ffffff; background-color: %s;">%s</span>
          </div>
          <p style="font-size: 14px; color: #374151; background: #f9fafb; padding: 12px; border-radius: 8px; border-left: 4px solid %s;">
            %s
          </p>
          <table style="width: 100%%; border-collapse: collapse; font-size: 14px; margin-top: 16px;">
            <tr><td style="padding: 6px 0; color: #6b7280;">Folio:</td><td style="padding: 6px 0; text-align: right; font-weight: bold;">%s</td></tr>
            <tr><td style="padding: 6px 0; color: #6b7280;">Servicio:</td><td style="padding: 6px 0; text-align: right;">%s</td></tr>
            <tr><td style="padding: 6px 0; color: #6b7280;">Producto:</td><td style="padding: 6px 0; text-align: right;">%s</td></tr>
            <tr><td style="padding: 6px 0; color: #6b7280;">Referencia:</td><td style="padding: 6px 0; text-align: right;">%s</td></tr>
            <tr><td style="padding: 6px 0; color: #6b7280;">Cuenta:</td><td style="padding: 6px 0; text-align: right;">%s</td></tr>
            <tr><td style="padding: 6px 0; color: #6b7280;">Monto:</td><td style="padding: 6px 0; text-align: right; font-weight: bold; color: %s;">%s</td></tr>
            <tr><td style="padding: 6px 0; color: #6b7280;">Saldo anterior:</td><td style="padding: 6px 0; text-align: right;">%s</td></tr>
            <tr><td style="padding: 6px 0; color: #6b7280;">Saldo nuevo:</td><td style="padding: 6px 0; text-align: right;">%s</td></tr>
            <tr><td style="padding: 6px 0; color: #6b7280;">Fecha / Hora:</td><td style="padding: 6px 0; text-align: right;">%s</td></tr>
            <tr><td style="padding: 6px 0; color: #6b7280;">Clave Idempotencia:</td><td style="padding: 6px 0; text-align: right; font-size: 12px;">%s</td></tr>
          </table>
        </div>
        """
        .formatted(
            colorEstado,
            escaparHtml(estadoTexto),
            colorEstado,
            escaparHtml(mensajeDetalle),
            escaparHtml(folio),
            escaparHtml(comprobante.getServicio() != null ? comprobante.getServicio() : "-"),
            escaparHtml(comprobante.getProducto() != null ? comprobante.getProducto() : "-"),
            escaparHtml(comprobante.getReferencia() != null ? comprobante.getReferencia() : "-"),
            escaparHtml(comprobante.getNumeroCuenta() != null ? comprobante.getNumeroCuenta() : "-"),
            colorEstado,
            escaparHtml(montoTexto),
            escaparHtml(saldoAntTexto),
            escaparHtml(saldoNvoTexto),
            escaparHtml(fechaTexto),
            escaparHtml(comprobante.getIdempotencyKey() != null ? comprobante.getIdempotencyKey() : "-"));

    try {
      enviarPorBrevo(destinatario, "Comprobante de Pago (" + estadoTexto + ") - Folio " + folio, htmlBody);
      log.info("Comprobante de pago ({}) enviado exitosamente a {}", estadoTexto, destinatario);
    } catch (Exception ex) {
      log.error("Error al enviar comprobante de pago a {}: {}", destinatario, ex.getMessage(), ex);
    }
  }

  private boolean isBrevoConfigured() {
    return StringUtils.hasText(brevoApiKey) && StringUtils.hasText(senderEmail);
  }

  private void enviarPorBrevo(String destinatario, String asunto, String htmlContent) throws Exception {
    Map<String, Object> payload = new LinkedHashMap<>();
    payload.put("sender", Map.of(
        "name", senderName,
        "email", senderEmail.trim()));
    payload.put("to", List.of(Map.of("email", destinatario.trim())));
    payload.put("subject", asunto);
    payload.put("htmlContent", htmlContent);

    String jsonBody = objectMapper.writeValueAsString(payload);

    HttpRequest request = HttpRequest.newBuilder()
        .uri(URI.create(BREVO_API_URL))
        .timeout(Duration.ofSeconds(20))
        .header("accept", "application/json")
        .header("content-type", "application/json")
        .header("api-key", brevoApiKey.trim())
        .POST(HttpRequest.BodyPublishers.ofString(jsonBody))
        .build();

    HttpResponse<String> response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
    if (response.statusCode() < 200 || response.statusCode() >= 300) {
      throw new IllegalStateException(
          "Brevo API respondió HTTP " + response.statusCode() + ": " + response.body());
    }
  }

  private String escaparHtml(String texto) {
    if (texto == null) {
      return "";
    }
    return texto
        .replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace("\"", "&quot;");
  }
}