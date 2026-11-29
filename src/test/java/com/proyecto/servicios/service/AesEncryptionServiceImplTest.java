package com.proyecto.servicios.service;

import com.proyecto.servicios.service.Impl.AesEncryptionServiceImpl;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.security.SecureRandom;
import java.util.Base64;

import static org.junit.jupiter.api.Assertions.*;

class AesEncryptionServiceImplTest {

    private AesEncryptionServiceImpl aesEncryptionService;

    @BeforeEach
    void setUp() {
        aesEncryptionService = new AesEncryptionServiceImpl();
    }

    @Test
    @DisplayName("Cifrado y descifrado ida y vuelta con llaves por defecto debe preservar el texto original")
    void encryptAndDecrypt_Exitoso() {
        String original = "{\"idServicio\":56,\"idProducto\":185,\"montoPago\":\"10.00\",\"referencia\":\"9981234567\"}";

        String encrypted = aesEncryptionService.encrypt(original);

        assertNotNull(encrypted);
        assertNotEquals(original, encrypted);
        // Debe ser Base64 válido
        assertDoesNotThrow(() -> Base64.getDecoder().decode(encrypted));

        String decrypted = aesEncryptionService.decrypt(encrypted);

        assertEquals(original, decrypted);
    }

    @Test
    @DisplayName("encrypt con null debe retornar null")
    void encrypt_Null_RetornaNull() {
        assertNull(aesEncryptionService.encrypt(null));
    }

    @Test
    @DisplayName("decrypt con null debe retornar null")
    void decrypt_Null_RetornaNull() {
        assertNull(aesEncryptionService.decrypt(null));
    }

    @Test
    @DisplayName("Cifrado y descifrado con llaves personalizadas de 256 bits e IV de 128 bits")
    void encryptAndDecrypt_ConLlavesPersonalizadas() {
        byte[] customKey = new byte[32];
        byte[] customIv = new byte[16];
        new SecureRandom().nextBytes(customKey);
        new SecureRandom().nextBytes(customIv);

        String customKeyBase64 = Base64.getEncoder().encodeToString(customKey);
        String customIvBase64 = Base64.getEncoder().encodeToString(customIv);

        AesEncryptionServiceImpl customService = new AesEncryptionServiceImpl(customKeyBase64, customIvBase64);

        String payload = "{\"random\":\"1732800000\",\"horaLocal\":\"20261128143000\"}";

        String encrypted = customService.encrypt(payload);
        assertNotNull(encrypted);

        String decrypted = customService.decrypt(encrypted);
        assertEquals(payload, decrypted);
    }

    @Test
    @DisplayName("decrypt con texto cifrado corrupto o no válido debe lanzar RuntimeException")
    void decrypt_CipherInvalido_LanzaExcepcion() {
        String invalidBase64 = "NoEsUnCipherValidoEnBase64==";

        assertThrows(RuntimeException.class, () -> aesEncryptionService.decrypt(invalidBase64));
    }
}
