package pe.edu.utp.legaldeadlineflow.controller;

import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import pe.edu.utp.legaldeadlineflow.dto.IndicadoresResponse;
import pe.edu.utp.legaldeadlineflow.service.IndicadoresService;

@Tag(name = "Indicadores", description = "Cifras del tablero y movimiento de 12 meses y 10 años")
@RestController
@RequestMapping("/api/v1/indicadores")
public class IndicadoresController {
    private final IndicadoresService service;
    public IndicadoresController(IndicadoresService service) { this.service = service; }
    @GetMapping
    public IndicadoresResponse consultar() { return service.consultar(); }
}
