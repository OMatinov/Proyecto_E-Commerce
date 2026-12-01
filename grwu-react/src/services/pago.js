// pago.js - Métodos de pago que ofrece el Checkout.
// Autor: César
//
// La pasarela de pago es SIMULADA y vive en el backend (ms-boletas): rechaza montos sobre $100.000 y una
// fracción de pagos al azar. El frontend ya no decide si un pago se aprueba; solo envía el método elegido.

export const METODOS_PAGO = {
  credito: "Tarjeta de crédito",
  debito: "Tarjeta de débito",
  transferencia: "Transferencia electrónica"
};
