import { shipping, subtotal, total } from './cart.js';
import { format } from './money.js';

// order: { id, email, items, currency }
export const invoice = (order) => [
  `Invoice ${order.id}`,
  ...order.items.map((i) => `${i.quantity} x ${i.sku}: ${format(i.price * i.quantity, order.currency)}`),
  `Shipping: ${format(shipping(subtotal(order.items), order.currency), order.currency)}`,
  `Total: ${format(total(order.items, order.currency), order.currency)}`,
].join('\n');
