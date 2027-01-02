import { shipping, subtotal, total } from './cart.js';
import { format } from './money.js';

// order: { id, email, items }
export const invoice = (order) => [
  `Invoice ${order.id}`,
  ...order.items.map((i) => `${i.quantity} x ${i.sku}: ${format(i.price * i.quantity)}`),
  `Shipping: ${format(shipping(subtotal(order.items)))}`,
  `Total: ${format(total(order.items))}`,
].join('\n');
