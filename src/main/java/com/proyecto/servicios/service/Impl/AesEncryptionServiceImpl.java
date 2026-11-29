package com.proyecto.servicios.service.Impl;

import com.proyecto.servicios.service.AesEncryptionService;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.Cipher;
import javax.crypto.SecretKey;
import javax.crypto.spec.IvParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.util.Base64;

@Service
@Slf4j
public class AesEncryptionServiceImpl implements AesEncryptionService {

    private static final String ALGORITHM = "AES";
    private static final String TRANSFORMATION = "AES/CBC/PKCS5Padding";

    public static final String DEFAULT_SECRET_KEY_BASE64 = "HPo7OLqB4Fkk4E2yGOtwqw8H5fHR9kNx67OR4g4UdlA=";
    public static final String DEFAULT_IV_BASE64 = "p5ldmBPdd/9pjC0bDC/nSg==";

    private final String secretKeyBase64;
    private final String ivBase64;

    public AesEncryptionServiceImpl(
            @Value("${gestopago.crypto.secret-key:" + DEFAULT_SECRET_KEY_BASE64 + "}") String secretKeyBase64,
            @Value("${gestopago.crypto.iv:" + DEFAULT_IV_BASE64 + "}") String ivBase64) {
        this.secretKeyBase64 = (secretKeyBase64 != null && !secretKeyBase64.trim().isEmpty())
                ? secretKeyBase64.trim()
                : DEFAULT_SECRET_KEY_BASE64;
        this.ivBase64 = (ivBase64 != null && !ivBase64.trim().isEmpty())
                ? ivBase64.trim()
                : DEFAULT_IV_BASE64;
    }

    public AesEncryptionServiceImpl() {
        this(DEFAULT_SECRET_KEY_BASE64, DEFAULT_IV_BASE64);
    }

    @Override
    public String encrypt(String plainText) {
        if (plainText == null) {
            return null;
        }
        try {
            byte[] keyBytes = Base64.getDecoder().decode(this.secretKeyBase64);
            byte[] ivBytes = Base64.getDecoder().decode(this.ivBase64);

            SecretKey secretKey = new SecretKeySpec(keyBytes, ALGORITHM);
            IvParameterSpec ivSpec = new IvParameterSpec(ivBytes);

            Cipher cipher = Cipher.getInstance(TRANSFORMATION);
            cipher.init(Cipher.ENCRYPT_MODE, secretKey, ivSpec);

            byte[] encryptedBytes = cipher.doFinal(plainText.getBytes(StandardCharsets.UTF_8));
            return Base64.getEncoder().encodeToString(encryptedBytes);
        } catch (Exception e) {
            log.error("Error al cifrar texto con AES-256-CBC: {}", e.getMessage());
            throw new RuntimeException("Error al cifrar información con AES-256-CBC", e);
        }
    }

    @Override
    public String decrypt(String cipherTextBase64) {
        if (cipherTextBase64 == null) {
            return null;
        }
        try {
            byte[] keyBytes = Base64.getDecoder().decode(this.secretKeyBase64);
            byte[] ivBytes = Base64.getDecoder().decode(this.ivBase64);

            SecretKey secretKey = new SecretKeySpec(keyBytes, ALGORITHM);
            IvParameterSpec ivSpec = new IvParameterSpec(ivBytes);

            Cipher cipher = Cipher.getInstance(TRANSFORMATION);
            cipher.init(Cipher.DECRYPT_MODE, secretKey, ivSpec);

            byte[] decodedCipherBytes = Base64.getDecoder().decode(cipherTextBase64);
            byte[] decryptedBytes = cipher.doFinal(decodedCipherBytes);
            return new String(decryptedBytes, StandardCharsets.UTF_8);
        } catch (Exception e) {
            log.error("Error al descifrar texto con AES-256-CBC: {}", e.getMessage());
            throw new RuntimeException("Error al descifrar información con AES-256-CBC", e);
        }
    }
}
