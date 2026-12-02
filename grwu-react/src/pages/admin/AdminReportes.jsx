// AdminReportes.jsx - Panel de reportes con gráficos (chart.js).
// Muestra: ventas reales y meta mensual, top 3 de productos, ventas por mes (barras)
// y ventas por categoría (torta). Los cálculos están en utils/reportes.js.
// Los datos salen de las boletas de ms-boletas (MySQL) y de las categorías de ms-catalogo;
// nada de localStorage. Cada ítem de la boleta trae el slug de su categoría.

import { useEffect, useMemo, useState } from 'react';
import { listarBoletas } from '../../services/boletas.js';
import { listarCategorias } from '../../services/categorias.js';
import { normalizarError } from '../../services/adapters.js';
import { formatearCLP } from '../../data/carritoData';
import GraficoChart from '../../components/GraficoChart.jsx';
import {
  SIN_CATEGORIA,
  ordenesDeVenta,
  productosMasVendidos,
  totalVentas,
  ventasPorCategoria,
  ventasPorMes
} from '../../utils/reportes';

const META_MENSUAL = 2000000;

// Nombre de la categoría de un ítem: el de ms-catalogo si lo conocemos; si no, el slug que guardó la boleta.
function nombreCategoria(slug, nombresPorSlug) {
  if (!slug) return SIN_CATEGORIA;
  if (nombresPorSlug.has(slug)) return nombresPorSlug.get(slug);
  return slug.charAt(0).toUpperCase() + slug.slice(1);
}

const AdminReportes = () => {
  const [boletas, setBoletas] = useState(null);
  const [categorias, setCategorias] = useState([]);
  const [error, setError] = useState('');

  useEffect(() => {
    let activo = true;
    listarBoletas()
      .then((datos) => { if (activo) setBoletas(datos); })
      .catch((err) => { if (activo) setError(normalizarError(err).mensaje); });
    // Si las categorías no cargan, el gráfico usa el slug de cada ítem: no es motivo para fallar.
    listarCategorias()
      .then((datos) => { if (activo) setCategorias(datos); })
      .catch(() => {});
    return () => { activo = false; };
  }, []);

  const reporte = useMemo(() => {
    const ordenes = boletas || [];
    const nombresPorSlug = new Map(categorias.map((c) => [c.slug, c.nombre]));
    return {
      totalVentas: totalVentas(ordenes),
      totalOrdenes: ordenesDeVenta(ordenes).length,
      masVendidos: productosMasVendidos(ordenes, 3),
      porMes: ventasPorMes(ordenes),
      porCategoria: ventasPorCategoria(ordenes, (item) => nombreCategoria(item.categoria, nombresPorSlug))
    };
  }, [boletas, categorias]);

  const avance = Math.min(Math.round((reporte.totalVentas / META_MENSUAL) * 100), 100);

  const encabezado = (
    <div className="mb-4">
      <h1 className="h2 fw-bold mb-0" style={{ fontFamily: "'Bebas Neue', sans-serif" }}>Reportes</h1>
      <p className="text-muted mb-0">Resumen de rendimiento de la tienda</p>
    </div>
  );

  if (error) {
    return (
      <div>
        {encabezado}
        <div className="alert alert-warning small">No se pudieron cargar las ventas: {error}</div>
      </div>
    );
  }

  if (boletas === null) {
    return (
      <div>
        {encabezado}
        <p className="text-muted">Cargando reportes...</p>
      </div>
    );
  }

  return (
    <div>
      {encabezado}

      <div className="row g-4">
        {/* Ventas reales */}
        <div className="col-lg-6">
          <div className="card border-0 shadow-sm h-100 p-4">
            <h5 className="fw-bold mb-3">Ventas Reales</h5>
            <h2 className="display-5 fw-bold mb-0" style={{ color: 'var(--color-primario)' }}>
              {formatearCLP(reporte.totalVentas)}
            </h2>
            <p className="text-muted small mb-4">Basado en {reporte.totalOrdenes} órdenes pagadas, enviadas o entregadas</p>

            <div className="mb-2 d-flex justify-content-between small fw-bold">
              <span>Meta Mensual ({formatearCLP(META_MENSUAL)})</span>
              <span>{avance}%</span>
            </div>
            <div className="progress" style={{ height: '10px' }}>
              <div
                className="progress-bar"
                role="progressbar"
                style={{ width: `${avance}%`, backgroundColor: 'var(--color-primario)' }}
              ></div>
            </div>
          </div>
        </div>

        {/* Top 3 productos */}
        <div className="col-lg-6">
          <div className="card border-0 shadow-sm h-100 p-4">
            <h5 className="fw-bold mb-3">Top 3 Productos Más Vendidos</h5>
            {reporte.masVendidos.length === 0 ? (
              <p className="text-muted small mt-3">Aún no hay ventas registradas.</p>
            ) : (
              <ul className="list-group list-group-flush">
                {reporte.masVendidos.map((prod, index) => (
                  <li key={prod.nombre} className="list-group-item d-flex justify-content-between align-items-center px-0">
                    {index + 1}. {prod.nombre}
                    <span className="badge bg-dark rounded-pill">{prod.cantidad} unidades</span>
                  </li>
                ))}
              </ul>
            )}
          </div>
        </div>

        {/* Gráfico: ventas por mes */}
        <div className="col-lg-6">
          <div className="card border-0 shadow-sm h-100">
            <div className="card-header bg-primary text-white fw-bold">Ventas por mes</div>
            <div className="card-body">
              <GraficoChart
                tipo="bar"
                titulo="Ventas por mes"
                descripcion="Gráfico de barras con las ventas por mes"
                etiquetas={reporte.porMes.etiquetas}
                valores={reporte.porMes.valores}
                valorMaximo={META_MENSUAL}
                mensajeVacio="Aún no hay ventas para graficar por mes."
              />
            </div>
          </div>
        </div>

        {/* Gráfico: ventas por categoría */}
        <div className="col-lg-6">
          <div className="card border-0 shadow-sm h-100">
            <div className="card-header bg-dark text-white fw-bold">Ventas por categoría</div>
            <div className="card-body">
              <GraficoChart
                tipo="pie"
                titulo="Ventas por categoría"
                descripcion="Gráfico de torta con las ventas por categoría"
                etiquetas={reporte.porCategoria.etiquetas}
                valores={reporte.porCategoria.valores}
                mensajeVacio="Aún no hay ventas para graficar por categoría."
              />
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};

export default AdminReportes;
