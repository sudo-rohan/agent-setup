import { total } from './cart.js';
import { send } from './mail.js';

export const sendReceipt = (order) =>
  send(order.email, `Order ${order.id}`, `Thank you! You paid €${(total(order.items) / 100).toFixed(2)}.`);
