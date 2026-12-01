package pe.edu.utp.legaldeadlineflow.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import io.swagger.v3.oas.models.servers.Server;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.List;

/**
 * Documentación OpenAPI de la API REST. Swagger UI queda en /api/swagger-ui.html: se inicia sesión con
 * POST /api/v1/auth/login, se copia el token y se pega en «Authorize» para probar los demás endpoints.
 */
@Configuration
public class OpenApiConfiguration {

    static final String ESQUEMA_JWT = "bearerAuth";

    @Bean
    OpenAPI legalDeadlineOpenApi() {
        return new OpenAPI()
                .info(new Info()
                        .title("LegalDeadline Flow API")
                        .version("v1")
                        .description("API REST para gestionar expedientes, tareas y plazos de un estudio jurídico "
                                + "ficticio, con permisos por rol y auditoría. Para probarla: ejecuta "
                                + "POST /api/v1/auth/login con una cuenta demo, copia el campo accessToken y "
                                + "pégalo en Authorize."))
                // Servidor relativo: Swagger UI llama a la API en el mismo origen desde el que se abre
                // (Azure con HTTPS, Vercel o local). Si se calculara desde la petición, detrás de nginx o
                // Caddy saldría http:// o sin el puerto, y el navegador bloquearía las llamadas.
                .servers(List.of(new Server().url("/").description("Mismo origen que Swagger UI")))
                .components(new Components().addSecuritySchemes(ESQUEMA_JWT, new SecurityScheme()
                        .type(SecurityScheme.Type.HTTP).scheme("bearer").bearerFormat("JWT")
                        .description("Token devuelto por POST /api/v1/auth/login")))
                .addSecurityItem(new SecurityRequirement().addList(ESQUEMA_JWT));
    }
}
