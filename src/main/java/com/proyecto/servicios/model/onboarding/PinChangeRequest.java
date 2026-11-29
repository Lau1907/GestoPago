package com.proyecto.servicios.model.onboarding;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PinChangeRequest {

    @Pattern(regexp = "^$|^\\d{4}$", message = "El PIN actual debe contener exactamente 4 dígitos numéricos")
    private String pinActual;

    @NotBlank(message = "El nuevo PIN es obligatorio")
    @Pattern(regexp = "^\\d{4}$", message = "El PIN debe contener exactamente 4 dígitos numéricos")
    private String pin;
}