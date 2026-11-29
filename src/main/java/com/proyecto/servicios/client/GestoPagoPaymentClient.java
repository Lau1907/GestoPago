package com.proyecto.servicios.client;

import com.proyecto.servicios.config.GestoPagoFeignConfig;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestParam;

@FeignClient(name = "gestoPagoPaymentClient", url = "${gestopago.service.url}", configuration = GestoPagoFeignConfig.class)
public interface GestoPagoPaymentClient {

    /**
     * Consume el servicio externo transaccional POST /sistema/service/sendTx.do con payload cifrado (application/x-www-form-urlencoded).
     *
     * @param bearerToken Cabecera de autenticación "Bearer <token>"
     * @param apiKey      Cabecera opcional "X-API-Key"
     * @param random      Identificador aleatorio / timestamp de la transacción
     * @param signed      Payload JSON cifrado con AES-256-CBC codificado en Base64
     * @return Cadena con la respuesta transaccional en formato XML
     */
    @PostMapping(value = "/sistema/service/sendTx.do", consumes = MediaType.APPLICATION_FORM_URLENCODED_VALUE)
    String sendTxEncrypted(
            @RequestHeader("Authorization") String bearerToken,
            @RequestHeader(value = "X-API-Key", required = false) String apiKey,
            @RequestParam("random") String random,
            @RequestParam("signed") String signed
    );

    /**
     * Consume el servicio externo transaccional POST /sistema/service/sendTx.do de GestoPago (modo compatibilidad legacy).
     */
    @PostMapping(value = "/sistema/service/sendTx.do")
    String sendTx(
            @RequestHeader("Authorization") String bearerToken,
            @RequestParam("idProducto") Integer idProducto,
            @RequestParam("monto") String monto,
            @RequestParam("referencia") String referencia,
            @RequestParam(value = "digitoVerificador", required = false) String digitoVerificador,
            @RequestParam(value = "tipoFront", required = false) Integer tipoFront,
            @RequestParam(value = "idServicio", required = false) Integer idServicio
    );
}
