import { canChangeOrder, canReadOrder } from './access.js';
import { record } from './audit.js';

const orders = new Map();
export const saveOrder = (order) => orders.set(order.id, order);

function load(user, id, allowed) {
  const order = orders.get(id);
  if (!order || !allowed(user, order)) throw new Error('Order not found');
  return order;
}

export const getOrder = (user, id) => ({ ...load(user, id, canReadOrder) });

export function updateAddress(user, id, address) {
  const order = load(user, id, canChangeOrder);
  order.address = address;
  record(user, 'address', id);
  return { ...order };
}
