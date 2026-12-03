package cl.grwu.boletas.config;

import cl.grwu.boletas.entity.Boleta;
import cl.grwu.boletas.repository.BoletaRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * Verifica la semilla de demostración: que sea idempotente y que la historia de ventas
 * cumpla las condiciones de la demo (68 boletas, cinco estados y entre $800.000 y
 * $1.000.000 de ventas por mes entre agosto y diciembre de 2026).
 */
@ExtendWith(MockitoExtension.class)
class SemillaBoletasTest {

    private static final Set<String> ESTADOS_DE_VENTA = Set.of("pagada", "enviada", "entregada");
    private static final Set<String> ESTADOS_ESPERADOS =
            Set.of("pagada", "rechazada", "enviada", "entregada", "cancelada");
    private static final Instant DESDE = Instant.parse("2026-08-01T00:00:00Z");
    private static final Instant HASTA = Instant.parse("2026-12-04T00:00:00Z");

    @Mock
    private BoletaRepository boletaRepository;

    private SemillaBoletas semilla;

    @BeforeEach
    void setUp() {
        semilla = new SemillaBoletas(boletaRepository, new ObjectMapper());
    }

    @Test
    void noSiembraSiLaTablaYaTieneBoletas() throws Exception {
        when(boletaRepository.count()).thenReturn(3L);

        semilla.run(null);

        verify(boletaRepository, never()).save(any());
    }

    @Test
    void siembraLas68BoletasCuandoLaTablaEstaVacia() throws Exception {
        when(boletaRepository.count()).thenReturn(0L);
        when(boletaRepository.save(any(Boleta.class))).thenAnswer(inv -> inv.getArgument(0));

        semilla.run(null);

        ArgumentCaptor<Boleta> captor = ArgumentCaptor.forClass(Boleta.class);
        verify(boletaRepository, times(68)).save(captor.capture());

        Boleta primera = captor.getAllValues().get(0);
        assertEquals("ORD-20260001", primera.getId());
        assertEquals(20260001L, primera.getNumero());
        assertNotNull(primera.getFecha());
        assertTrue(primera.getItems().size() >= 1);
    }

    @Test
    void laSemillaTieneLosCincoEstados() throws Exception {
        Set<String> estados = semilla.leerSemillas().stream()
                .map(SemillaBoletas.BoletaSeed::estado)
                .collect(Collectors.toSet());

        assertEquals(ESTADOS_ESPERADOS, estados);
    }

    @Test
    void lasVentasPorMesQuedanEntre800MilYUnMillon() throws Exception {
        Map<String, Integer> ventasPorMes = ventasPorMes();

        assertEquals(Set.of("2026-08", "2026-09", "2026-10", "2026-11", "2026-12"),
                ventasPorMes.keySet());
        ventasPorMes.forEach((mes, total) -> assertTrue(total >= 800_000 && total <= 1_000_000,
                "El mes " + mes + " suma " + total + ", fuera del rango de la demo"));
    }

    @Test
    void lasFechasEstanEntreAgostoYDiciembreDe2026() throws Exception {
        for (SemillaBoletas.BoletaSeed boleta : semilla.leerSemillas()) {
            Instant fecha = Instant.parse(boleta.fecha());
            assertTrue(!fecha.isBefore(DESDE) && fecha.isBefore(HASTA),
                    "Fecha fuera del rango de la demo: " + boleta.id() + " -> " + boleta.fecha());
        }
    }

    @Test
    void losTotalesCuadranConLosItems() throws Exception {
        for (SemillaBoletas.BoletaSeed boleta : semilla.leerSemillas()) {
            int sumaItems = boleta.items().stream().mapToInt(SemillaBoletas.ItemSeed::subtotal).sum();
            assertEquals(boleta.subtotal(), sumaItems, boleta.id() + ": subtotal no cuadra con los ítems");
            assertEquals(boleta.total(), boleta.subtotal() + boleta.envio(),
                    boleta.id() + ": total no cuadra con subtotal + envío");
        }
    }

    @Test
    void losIdsYNumerosSonUnicos() throws Exception {
        List<SemillaBoletas.BoletaSeed> boletas = semilla.leerSemillas();

        assertEquals(boletas.size(), boletas.stream().map(SemillaBoletas.BoletaSeed::id).distinct().count());
        assertEquals(boletas.size(), boletas.stream().map(SemillaBoletas.BoletaSeed::numero).distinct().count());
    }

    @Test
    void todasLasBoletasPertenecenAUnClienteConocido() throws Exception {
        Set<String> runsValidos = Set.of("205558993", "137954567"); // Javiera e Ignacio

        for (SemillaBoletas.BoletaSeed boleta : semilla.leerSemillas()) {
            assertTrue(runsValidos.contains(boleta.usuarioRun()),
                    boleta.id() + ": usuario inesperado " + boleta.usuarioRun());
        }
    }

    private Map<String, Integer> ventasPorMes() throws Exception {
        return semilla.leerSemillas().stream()
                .filter(b -> ESTADOS_DE_VENTA.contains(b.estado()))
                .collect(Collectors.groupingBy(
                        b -> b.fecha().substring(0, 7),
                        Collectors.summingInt(SemillaBoletas.BoletaSeed::total)));
    }
}
