// Orders: { id, userId, total, status, text, deletedAt }
export const orders = new Map();

// Customers don't see an order that they deleted. The record stays, for accounting.
const sees = (user, order) => user.role === 'admin' || (order.userId === user.id && !order.deletedAt);

export function getOrder(user, id) {
  const order = orders.get(id);
  if (!order || !sees(user, order)) throw new Error('Order not found');
  return order;
}
export const listOrders = (user) => [...orders.values()].filter((o) => sees(user, o));

export function deleteOrder(user, id) {
  getOrder(user, id).deletedAt ??= Date.now();
}
