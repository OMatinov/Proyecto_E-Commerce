// GraficoChart.jsx - Gráfico de chart.js (barras o torta) para el panel de reportes.
// Autor: César
//
// Crea el gráfico sobre un <canvas> y lo destruye al desmontar o al cambiar los datos.
// Si no hay datos muestra un mensaje en vez de un gráfico vacío.

import { useEffect, useRef } from "react";
import { Chart, registerables } from "chart.js";

Chart.register(...registerables);

// Paleta de 12 colores distintos: los tres primeros son los de la marca GRWU y el resto
// son tonos separados en matiz y luminosidad para que dos porciones vecinas nunca se
// confundan. Con 12 hay margen suficiente para no repetir color aunque el informe
// muestre todas las categorías del catálogo.
const PALETA = [
  "#4B1D5A", // morado (primario)
  "#244FA4", // azul (secundario)
  "#02756D", // verde azulado (acento)
  "#E5A13A", // ámbar
  "#C2185B", // magenta
  "#7CB342", // verde lima
  "#5D4037", // café
  "#00ACC1", // cian
  "#8E24AA", // violeta
  "#EF6C00", // naranja
  "#546E7A", // gris azulado
  "#D81B60"  // frambuesa
];

const colorDe = (i, alfa) => {
  const hex = PALETA[i % PALETA.length];
  const n = parseInt(hex.slice(1), 16);
  return `rgba(${(n >> 16) & 255}, ${(n >> 8) & 255}, ${n & 255}, ${alfa})`;
};

export default function GraficoChart({ tipo = "bar", etiquetas, valores, titulo, descripcion, valorMaximo, mensajeVacio = "Aún no hay datos para mostrar." }) {
  const canvasRef = useRef(null);
  const hayDatos = valores.length > 0;

  useEffect(() => {
    if (!hayDatos || !canvasRef.current) return undefined;

    const esTorta = tipo === "pie" || tipo === "doughnut";
    let grafico;
    try {
      grafico = new Chart(canvasRef.current, {
        type: tipo,
        data: {
          labels: etiquetas,
          datasets: [{
            label: titulo,
            data: valores,
            backgroundColor: etiquetas.map((_, i) => colorDe(i, 0.55)),
            borderColor: etiquetas.map((_, i) => colorDe(i, 1)),
            borderWidth: 2
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: true,
          plugins: {
            legend: { display: esTorta },
            tooltip: {
              callbacks: {
                label: (ctx) => ` ${ctx.label}: $${Number(ctx.parsed.y ?? ctx.parsed).toLocaleString("es-CL")}`
              }
            }
          },
          scales: esTorta ? {} : {
            y: {
              beginAtZero: true,
              // Techo del eje (p. ej. la meta mensual). Se usa suggestedMax para no
              // recortar un mes que llegue a superar la meta.
              ...(valorMaximo ? { suggestedMax: valorMaximo } : {}),
              ticks: { callback: (v) => "$" + Number(v).toLocaleString("es-CL") }
            }
          }
        }
      });
    } catch (error) {
      // Un gráfico que falla no debe romper todo el panel de reportes.
      console.error("No se pudo dibujar el gráfico:", error);
      return undefined;
    }

    // En entornos sin canvas (pruebas en Node) chart.js no crea el gráfico; no hay nada que destruir.
    return () => { if (grafico.ctx) grafico.destroy(); };
  }, [tipo, etiquetas, valores, titulo, valorMaximo, hayDatos]);

  if (!hayDatos) return <p className="text-muted small mb-0">{mensajeVacio}</p>;

  return (
    <canvas ref={canvasRef} role="img" aria-label={descripcion || titulo}></canvas>
  );
}
