package com.proyecto.servicios.service;

import com.proyecto.servicios.model.onboarding.PasswordChangeRequest;
import com.proyecto.servicios.model.onboarding.PinChangeRequest;
import com.proyecto.servicios.model.onboarding.UsuarioResponse;

public interface UsuarioService {

    UsuarioResponse obtenerPorId(Integer id, String authenticatedUserId);

    void cambiarPassword(Integer id, PasswordChangeRequest request, String authenticatedUserId);

    void configurarPin(Integer id, PinChangeRequest request, String authenticatedUserId);
}
