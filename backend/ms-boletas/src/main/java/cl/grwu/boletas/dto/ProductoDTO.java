package cl.grwu.boletas.dto;

import lombok.Data;

@Data
public class ProductoDTO {
    private String id;
    private String nombre;
    private Integer precio;
    private Integer stock;
    private String imagen;
    private String categoriaSlug; // ms-catalogo lo entrega como "categoriaSlug"
    
}