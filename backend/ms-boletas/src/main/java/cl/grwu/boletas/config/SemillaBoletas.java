package cl.grwu.boletas.config;

import cl.grwu.boletas.entity.Boleta;
import cl.grwu.boletas.entity.DetalleBoleta;
import cl.grwu.boletas.repository.BoletaRepository;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.io.InputStream;
import java.time.Instant;
import java.util.List;

/**
 * Carga la historia de ventas de demostración (68 boletas de agosto a diciembre de 2026)
 * desde src/main/resources/seed/boletas.json.
 *
 * Reglas:
 * - Solo se ejecuta si la tabla está vacía: nunca duplica ni pisa compras que ya existan.
 * - Son ventas ya cerradas: la fecha, el estado y los totales vienen fijos en el JSON.
 *   No pasa por la pasarela simulada ni por ms-catalogo, así que el stock del catálogo
 *   queda como stock disponible actual. Las compras que se hacen en vivo sí pasan por
 *   BoletaService y descuentan stock normalmente.
 * - Se puede desactivar con la variable de entorno SEMILLA_BOLETAS=false.
 */
@Component
@ConditionalOnProperty(name = "semilla.boletas.habilitada", havingValue = "true", matchIfMissing = true)
public class SemillaBoletas implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(SemillaBoletas.class);
    private static final String RUTA_SEMILLA = "seed/boletas.json";

    private final BoletaRepository boletaRepository;
    private final ObjectMapper objectMapper;

    public SemillaBoletas(BoletaRepository boletaRepository, ObjectMapper objectMapper) {
        this.boletaRepository = boletaRepository;
        this.objectMapper = objectMapper;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) throws Exception {
        long existentes = boletaRepository.count();
        if (existentes > 0) {
            log.info("Semilla de boletas: se omite, la tabla ya tiene {} boletas", existentes);
            return;
        }

        List<BoletaSeed> semillas = leerSemillas();
        for (BoletaSeed semilla : semillas) {
            boletaRepository.save(aEntidad(semilla));
        }
        log.info("Semilla de boletas: se cargaron {} boletas de demostración", semillas.size());
    }

    List<BoletaSeed> leerSemillas() throws Exception {
        ClassPathResource recurso = new ClassPathResource(RUTA_SEMILLA);
        if (!recurso.exists()) {
            throw new IllegalStateException("No se encontró el archivo de semilla: " + RUTA_SEMILLA);
        }
        try (InputStream entrada = recurso.getInputStream()) {
            return objectMapper.readValue(entrada, new TypeReference<List<BoletaSeed>>() {
            });
        }
    }

    private Boleta aEntidad(BoletaSeed semilla) {
        if (semilla.items() == null || semilla.items().isEmpty()) {
            throw new IllegalStateException("La boleta " + semilla.id() + " de la semilla no tiene ítems");
        }

        Boleta boleta = new Boleta();
        boleta.setId(semilla.id());
        boleta.setNumero(semilla.numero());
        boleta.setFecha(Instant.parse(semilla.fecha()));
        boleta.setUsuarioRun(semilla.usuarioRun());
        boleta.setClienteNombre(semilla.cliente().nombre());
        boleta.setClienteApellidos(semilla.cliente().apellidos());
        boleta.setClienteCorreo(semilla.cliente().correo());
        boleta.setDireccionCalle(semilla.direccion().calle());
        boleta.setDireccionDepartamento(semilla.direccion().departamento());
        boleta.setDireccionIndicaciones(semilla.direccion().indicaciones());
        boleta.setDireccionRegion(semilla.direccion().region());
        boleta.setDireccionComuna(semilla.direccion().comuna());
        boleta.setSubtotal(semilla.subtotal());
        boleta.setEnvio(semilla.envio());
        boleta.setTotal(semilla.total());
        boleta.setDespacho(semilla.despacho());
        boleta.setMetodoPago(semilla.metodoPago());
        boleta.setEstado(semilla.estado());
        boleta.setMotivoRechazo(semilla.motivoRechazo());

        for (ItemSeed item : semilla.items()) {
            DetalleBoleta detalle = new DetalleBoleta();
            detalle.setProductoId(item.productoId());
            detalle.setNombreProducto(item.nombre());
            detalle.setPrecioUnitario(item.precioUnitario());
            detalle.setImagen(item.imagen());
            detalle.setCategoria(item.categoria());
            detalle.setCantidad(item.cantidad());
            detalle.setSubtotalLinea(item.subtotal());
            boleta.agregarItem(detalle);
        }
        return boleta;
    }

    public record BoletaSeed(
            String id,
            Long numero,
            String fecha,
            String usuarioRun,
            ClienteSeed cliente,
            DireccionSeed direccion,
            Integer subtotal,
            Integer envio,
            Integer total,
            String despacho,
            String metodoPago,
            String estado,
            String motivoRechazo,
            List<ItemSeed> items
    ) {
    }

    public record ClienteSeed(String nombre, String apellidos, String correo) {
    }

    public record DireccionSeed(
            String calle,
            String departamento,
            String indicaciones,
            String region,
            String comuna
    ) {
    }

    public record ItemSeed(
            String productoId,
            String nombre,
            String imagen,
            String categoria,
            Integer precioUnitario,
            Integer cantidad,
            Integer subtotal
    ) {
    }
}
