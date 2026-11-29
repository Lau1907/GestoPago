package com.proyecto.servicios.service;

import com.proyecto.servicios.model.gestopago.PagoServicioResponse;

public interface EmailService {

    void enviarCodigoOtp(String destinatario, String codigoOtp, int minutosExpiracion);

    void enviarComprobantePago(String destinatario, PagoServicioResponse comprobante);
}