import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;

/**
 * Fija la fecha (columna boleta.fecha) de las boletas de demostracion a partir de un CSV.
 *
 * La API de ms-boletas sella la fecha con Instant.now() y no permite elegirla, por eso
 * las fechas historicas de la demo se cargan directamente en MySQL con este programa.
 * Es idempotente: se puede correr varias veces con el mismo CSV.
 *
 * Uso:
 *   java -cp <mysql-connector-jar> docs/demo/FijarFechasDemo.java docs/demo/fechas-boletas-demo.csv
 *
 * Variables de entorno: DB_USER (por defecto grwu), DB_PASSWORD (obligatoria).
 * El CSV debe tener al menos dos columnas: boleta_id,fecha_iso.
 * Se ignoran las lineas que no empiezan con "ORD-" (cabecera y comentarios).
 */
public class FijarFechasDemo {

    public static void main(String[] args) throws Exception {
        List<String> lineas = Files.readAllLines(Path.of(args[0]));
        String url = "jdbc:mysql://localhost:3306/grwu_boletas"
                + "?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC";
        String user = System.getenv("DB_USER") != null ? System.getenv("DB_USER") : "grwu";
        String pass = System.getenv("DB_PASSWORD");

        int filas = 0;
        int ignoradas = 0;
        try (Connection con = DriverManager.getConnection(url, user, pass)) {
            for (String linea : lineas) {
                if (linea == null || linea.isBlank() || !linea.trim().startsWith("ORD-")) {
                    ignoradas++;
                    continue;
                }
                String[] partes = linea.split(",");
                Instant instante = Instant.parse(partes[1].trim());
                LocalDateTime fechaUtc = LocalDateTime.ofInstant(instante, ZoneOffset.UTC);
                try (PreparedStatement ps = con.prepareStatement("UPDATE boleta SET fecha = ? WHERE id = ?")) {
                    ps.setObject(1, fechaUtc);
                    ps.setString(2, partes[0].trim());
                    filas += ps.executeUpdate();
                }
            }
            System.out.println("filas actualizadas: " + filas + " | lineas ignoradas: " + ignoradas);

            try (Statement st = con.createStatement();
                 ResultSet rs = st.executeQuery(
                         "SELECT id, estado, fecha, total FROM boleta ORDER BY fecha, id")) {
                while (rs.next()) {
                    System.out.printf("  %s  %-10s %s  %d%n",
                            rs.getString(1), rs.getString(2), rs.getObject(3), rs.getInt(4));
                }
            }
        }
    }
}
