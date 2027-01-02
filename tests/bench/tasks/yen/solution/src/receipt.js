import { total } from './cart.js';
import { send } from './mail.js';
import { format } from './money.js';

export const sendReceipt = (order) =>
  send(order.email, `Order ${order.id}`, `Thank you! You paid ${format(total(order.items, order.currency), order.currency)}.`);
