package pe.edu.utp.legaldeadlineflow.controller;

import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.List;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import pe.edu.utp.legaldeadlineflow.dto.CargaTrabajoResponse;
import pe.edu.utp.legaldeadlineflow.service.CargaTrabajoService;

@Tag(name = "Carga de trabajo", description = "Tareas activas por responsable frente al umbral")
@RestController
@RequestMapping("/api/v1/responsables/carga")
public class CargaTrabajoController {

    private final CargaTrabajoService cargaTrabajoService;

    public CargaTrabajoController(CargaTrabajoService cargaTrabajoService) {
        this.cargaTrabajoService = cargaTrabajoService;
    }

    @GetMapping
    public List<CargaTrabajoResponse> consultar() {
        return cargaTrabajoService.consultar();
    }
}
