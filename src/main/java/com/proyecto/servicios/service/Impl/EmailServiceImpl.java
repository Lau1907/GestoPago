package com.proyecto.servicios.service.Impl;

import com.proyecto.servicios.model.gestopago.PagoServicioResponse;
import com.proyecto.servicios.service.EmailService;
import jakarta.mail.MessagingException;
import jakarta.mail.internet.MimeMessage;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.MailException;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.time.format.DateTimeFormatter;

@Slf4j
@Service
public class EmailServiceImpl implements EmailService {

  private static final DateTimeFormatter FORMATO_FECHA = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss");

  private final JavaMailSender mailSender;
  private final String mailUsername;

  @Autowired
  public EmailServiceImpl(
      @Autowired(required = false) JavaMailSender mailSender,
      @Value("${spring.mail.username:}") String mailUsername) {
    this.mailSender = mailSender;
    this.mailUsername = mailUsername;
  }

  @Override
  public void enviarCodigoOtp(String destinatario, String codigoOtp, int minutosExpiracion) {
    if (mailSender == null || !StringUtils.hasText(mailUsername)) {
      log.warn("Servicio SMTP no configurado (MAIL_USERNAME vacío). No se envió el correo 2FA a {}", destinatario);
      return;
    }

    try {
      MimeMessage message = mailSender.createMimeMessage();
      MimeMessageHelper helper = new MimeMessageHelper(message, true, "UTF-8");

      helper.setFrom(mailUsername);
      helper.setTo(destinatario);
      helper.setSubject("Tu código de verificación 2FA - GestoPago");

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

      helper.setText(htmlBody, true);
      mailSender.send(message);
      log.info("Correo con código OTP 2FA enviado exitosamente a {}", destinatario);
    } catch (MessagingException | MailException ex) {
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
    if (mailSender == null || !StringUtils.hasText(mailUsername)) {
      log.warn("Servicio SMTP no configurado (MAIL_USERNAME vacío). No se envió el comprobante de pago a {}",
          destinatario);
      return;
    }

    try {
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

      MimeMessage message = mailSender.createMimeMessage();
      MimeMessageHelper helper = new MimeMessageHelper(message, true, "UTF-8");

      helper.setFrom(mailUsername);
      helper.setTo(destinatario);
      helper.setSubject("Comprobante de Pago (" + estadoTexto + ") - Folio " + folio);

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

      helper.setText(htmlBody, true);
      mailSender.send(message);
      log.info("Comprobante de pago ({}) enviado exitosamente a {}", estadoTexto, destinatario);
    } catch (MessagingException | MailException ex) {
      log.error("Error al enviar comprobante de pago a {}: {}", destinatario, ex.getMessage(), ex);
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