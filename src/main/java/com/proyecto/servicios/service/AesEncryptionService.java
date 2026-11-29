package com.proyecto.servicios.service;

public interface AesEncryptionService {

    /**
     * Cifra una cadena de texto en claro usando AES-256-CBC con PKCS5Padding.
     *
     * @param plainText Texto en claro a cifrar
     * @return Texto cifrado codificado en Base64
     */
    String encrypt(String plainText);

    /**
     * Descifra una cadena cifrada en Base64 usando AES-256-CBC con PKCS5Padding.
     *
     * @param cipherTextBase64 Texto cifrado en Base64
     * @return Texto original en claro descifrado
     */
    String decrypt(String cipherTextBase64);
}
