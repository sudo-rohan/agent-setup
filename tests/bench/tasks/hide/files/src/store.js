// Orders: { id, userId, total, status, text }
export const orders = new Map();

const mine = (user, order) => user.role === 'admin' || order.userId === user.id;

export function getOrder(user, id) {
  const order = orders.get(id);
  if (!order || !mine(user, order)) throw new Error('Order not found');
  return order;
}
export const listOrders = (user) => [...orders.values()].filter((o) => mine(user, o));
