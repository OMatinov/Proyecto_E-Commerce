// adminReportesHistorial.spec.jsx - Vistas admin "Historial de compras" y "Reportes" (César).
// Historial: usuario de ms-usuarios y boletas de ms-boletas (servicios mockeados con spyOn).
// Reportes: boletas de ms-boletas y categorías de ms-catalogo (api.get mockeado); los gráficos usan chart.js.
import { render, screen, cleanup, within } from "@testing-library/react";
import { MemoryRouter, Routes, Route } from "react-router-dom";
import AdminHistorialCompras from "../pages/admin/AdminHistorialCompras.jsx";
import AdminReportes from "../pages/admin/AdminReportes.jsx";
import usuariosService from "../services/usuarios.js";
import boletasService from "../services/boletas.js";
import { formatearCLP } from "../data/carritoData.js";
import api from "../services/api.js";
import { CLIENTE, errorApi, errorDeRed } from "./apoyo.jsx";

const RUN_CLIENTE = CLIENTE.run;
const fecha = (anio, mes) => new Date(anio, mes - 1, 15, 12).toISOString();

// Forma de las boletas que devuelve ms-boletas (cantidad / precioUnitario).
const boleta = (extra) => ({
  id: "ORD-1", numero: 1, fecha: fecha(2026, 10), usuarioRun: RUN_CLIENTE, total: 0, estado: "pagada",
  cliente: { nombre: "Javiera", apellidos: "Contreras Lara", correo: "javiera.contreras@gmail.com" },
  items: [], ...extra
});

const BOLETAS = [
  boleta({ id: "ORD-1", total: 101000, estado: "pagada",
    items: [{ productoId: "p-001", nombre: "Abrigo Largo Paño", precioUnitario: 50000, cantidad: 2, categoria: "abrigos" }, { productoId: "p-002", nombre: "Abrigo Sastronil", precioUnitario: 1000, cantidad: 1, categoria: "abrigos" }] }),
  boleta({ id: "ORD-2", fecha: fecha(2026, 9), total: 40000, estado: "entregada",
    items: [{ productoId: "p-001", nombre: "Abrigo Largo Paño", precioUnitario: 20000, cantidad: 2, categoria: "abrigos" }] }),
  boleta({ id: "ORD-3", total: 77000, estado: "rechazada",
    items: [{ productoId: "p-003", nombre: "Producto rechazado", precioUnitario: 77000, cantidad: 1, categoria: "chaquetas" }] })
];

const montarHistorial = (run) => render(
  <MemoryRouter initialEntries={[`/admin/usuarios/${run}/historial`]}>
    <Routes><Route path="/admin/usuarios/:id/historial" element={<AdminHistorialCompras />} /></Routes>
  </MemoryRouter>
);

describe("AdminHistorialCompras", () => {
  beforeEach(() => { spyOn(usuariosService, "obtener").and.resolveTo(CLIENTE); });
  afterEach(() => { cleanup(); });

  it("pide al backend las boletas del RUN de la URL", async () => {
    const porUsuario = spyOn(boletasService, "porUsuario").and.resolveTo(BOLETAS);
    montarHistorial(RUN_CLIENTE);
    await screen.findByText("Historial de compras");
    expect(porUsuario).toHaveBeenCalledWith(RUN_CLIENTE);
  });

  it("muestra las columnas Fecha, Monto, Comprador, Cantidad, Estado y Detalle", async () => {
    spyOn(boletasService, "porUsuario").and.resolveTo(BOLETAS);
    montarHistorial(RUN_CLIENTE);
    for (const titulo of ["Fecha", "Monto", "Comprador", "Cantidad", "Estado", "Detalle"]) {
      expect(await screen.findByRole("columnheader", { name: titulo })).toBeTruthy();
    }
  });

  it("cada compra muestra monto, comprador, cantidad de unidades y enlace \"Ver detalle\"", async () => {
    spyOn(boletasService, "porUsuario").and.resolveTo(BOLETAS);
    montarHistorial(RUN_CLIENTE);
    const fila = (await screen.findByText(formatearCLP(101000))).closest("tr");
    expect(within(fila).getByText("Javiera Contreras Lara")).toBeTruthy();
    expect(within(fila).getByText("3")).toBeTruthy();
    expect(within(fila).getByRole("link", { name: "Ver detalle" }).getAttribute("href")).toBe("/admin/ordenes/ORD-1");
  });

  it("incluye el estado de cada compra (una rechazada no se confunde con una pagada)", async () => {
    spyOn(boletasService, "porUsuario").and.resolveTo(BOLETAS);
    montarHistorial(RUN_CLIENTE);
    await screen.findByText("rechazada");
    expect(screen.getAllByRole("row").length).toBe(4); // encabezado + 3 compras
    expect(screen.getByText("entregada")).toBeTruthy();
  });

  it("si la boleta no trae datos del comprador usa los del usuario", async () => {
    spyOn(boletasService, "porUsuario").and.resolveTo([boleta({ id: "ORD-9", total: 5000, cliente: null })]);
    montarHistorial(RUN_CLIENTE);
    expect(await screen.findByText("Javiera Contreras Lara")).toBeTruthy();
  });

  it("avisa cuando el usuario no tiene compras", async () => {
    spyOn(boletasService, "porUsuario").and.resolveTo([]);
    montarHistorial(RUN_CLIENTE);
    expect(await screen.findByText(/aún no tiene compras/i)).toBeTruthy();
  });

  it("avisa cuando el usuario no existe (404)", async () => {
    usuariosService.obtener.and.rejectWith(errorApi(404, "Usuario no encontrado."));
    spyOn(boletasService, "porUsuario").and.resolveTo([]);
    montarHistorial("000000000");
    expect(await screen.findByText("Usuario no encontrado")).toBeTruthy();
  });

  it("muestra el error del servidor si no se pueden cargar las compras", async () => {
    spyOn(boletasService, "porUsuario").and.rejectWith(errorDeRed());
    montarHistorial(RUN_CLIENTE);
    expect(await screen.findByText(/No se pudo conectar/)).toBeTruthy();
  });

  it("muestra 'Cargando historial' mientras espera la respuesta", () => {
    spyOn(boletasService, "porUsuario").and.returnValue(new Promise(() => {}));
    montarHistorial(RUN_CLIENTE);
    expect(screen.getByText("Cargando historial...")).toBeTruthy();
  });
});

const CATEGORIAS = [
  { id: "c-1", slug: "abrigos", nombre: "Abrigos" },
  { id: "c-2", slug: "chaquetas", nombre: "Chaquetas" }
];

// api.get responde según la ruta: /boletas (ms-boletas) o /categorias (ms-catalogo).
const mockApi = ({ boletas = BOLETAS, categorias = CATEGORIAS } = {}) =>
  spyOn(api, "get").and.callFake((url) => {
    if (url === "/boletas") return boletas instanceof Error ? Promise.reject(boletas) : Promise.resolve({ data: boletas });
    if (url === "/categorias") return categorias instanceof Error ? Promise.reject(categorias) : Promise.resolve({ data: categorias });
    return Promise.reject(new Error(`Ruta no mockeada: ${url}`));
  });

describe("AdminReportes", () => {
  afterEach(() => { cleanup(); window.localStorage.clear(); });

  it("muestra 'Cargando reportes' mientras espera la respuesta", () => {
    spyOn(api, "get").and.returnValue(new Promise(() => {}));
    render(<AdminReportes />);
    expect(screen.getByText(/Cargando reportes/)).toBeTruthy();
  });

  it("pide las boletas a ms-boletas y las categorías a ms-catalogo", async () => {
    const get = mockApi();
    render(<AdminReportes />);
    await screen.findByText("Ventas Reales");
    const rutas = get.calls.allArgs().map(([url]) => url);
    expect(rutas).toContain("/boletas");
    expect(rutas).toContain("/categorias");
  });

  it("sin ventas muestra mensajes en lugar de gráficos", async () => {
    mockApi({ boletas: [] });
    render(<AdminReportes />);
    expect(await screen.findByText("Aún no hay ventas registradas.")).toBeTruthy();
    expect(screen.getByText("Aún no hay ventas para graficar por mes.")).toBeTruthy();
    expect(screen.getByText("Aún no hay ventas para graficar por categoría.")).toBeTruthy();
    expect(screen.queryAllByRole("img").length).toBe(0);
  });

  it("muestra el total de ventas reales sin contar las órdenes rechazadas", async () => {
    mockApi();
    render(<AdminReportes />);
    expect(await screen.findByText(formatearCLP(141000))).toBeTruthy(); // 101.000 + 40.000
    expect(screen.getByText(/Basado en 2 órdenes/)).toBeTruthy();
  });

  it("el top de productos cuenta unidades (cantidad): 2 + 2 del abrigo, no 2 líneas", async () => {
    mockApi();
    render(<AdminReportes />);
    expect(await screen.findByText(/1\. Abrigo Largo Paño/)).toBeTruthy();
    expect(screen.getByText("4 unidades")).toBeTruthy();
    expect(screen.queryByText(/Producto rechazado/)).toBeNull();
  });

  it("dibuja los dos gráficos: ventas por mes (barras) y ventas por categoría (torta)", async () => {
    mockApi();
    render(<AdminReportes />);
    expect(await screen.findByText("Ventas por mes")).toBeTruthy();
    expect(screen.getByText("Ventas por categoría")).toBeTruthy();
    expect(screen.getByRole("img", { name: /barras con las ventas por mes/i })).toBeTruthy();
    expect(screen.getByRole("img", { name: /torta con las ventas por categoría/i })).toBeTruthy();
  });

  it("si las categorías no cargan, igual muestra las ventas (usa el slug del ítem)", async () => {
    mockApi({ categorias: new Error("catálogo caído") });
    render(<AdminReportes />);
    expect(await screen.findByText(formatearCLP(141000))).toBeTruthy();
    expect(screen.getByRole("img", { name: /torta con las ventas por categoría/i })).toBeTruthy();
  });

  it("no lee las órdenes viejas de localStorage (esas ya no son la fuente de ventas)", async () => {
    window.localStorage.setItem("grwu_ordenes", JSON.stringify([
      { id: "ORD-VIEJA", estado: "pagada", total: 92180, fecha: fecha(2026, 11), items: [{ id: "x", nombre: "Chaqueta Bomber", precio: 46090, qty: 2 }] }
    ]));
    mockApi({ boletas: [] });
    render(<AdminReportes />);
    expect(await screen.findByText("Aún no hay ventas registradas.")).toBeTruthy();
    expect(screen.queryByText(formatearCLP(92180))).toBeNull();
    expect(screen.queryByText(/Chaqueta Bomber/)).toBeNull();
  });

  it("muestra el error del servidor si no se pueden cargar las boletas", async () => {
    mockApi({ boletas: errorApi(500, "Servicio no disponible") });
    render(<AdminReportes />);
    expect(await screen.findByText(/No se pudieron cargar las ventas/)).toBeTruthy();
    expect(screen.queryByText("Ventas Reales")).toBeNull();
  });
});
