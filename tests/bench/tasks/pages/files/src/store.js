// Orders: { id, userId, total, createdAt }, in the order in which they came in
const orders = [];
export const addOrder = (order) => orders.push(order);
export const listOrders = (user) => orders.filter((o) => user.role === 'admin' || o.userId === user.id);
