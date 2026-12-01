package pe.edu.utp.legaldeadlineflow.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirements;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import pe.edu.utp.legaldeadlineflow.dto.LoginRequest;
import pe.edu.utp.legaldeadlineflow.dto.LoginResponse;
import pe.edu.utp.legaldeadlineflow.dto.UsuarioResponse;
import pe.edu.utp.legaldeadlineflow.security.AuthService;

@Tag(name = "Autenticación", description = "Inicio de sesión con JWT y usuario actual")
@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @Operation(summary = "Iniciar sesión", description = "Devuelve el token JWT. Tras 5 contraseñas incorrectas en 15 minutos responde 429.")
    @SecurityRequirements
    @PostMapping("/login")
    public ResponseEntity<LoginResponse> login(@Valid @RequestBody LoginRequest request) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(authService.login(request));
    }

    @Operation(summary = "Usuario de la sesión actual")
    @GetMapping("/me")
    public UsuarioResponse actual() {
        return authService.actual();
    }
}
