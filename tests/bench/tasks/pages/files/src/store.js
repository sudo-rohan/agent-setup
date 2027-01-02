// Orders: { id, userId, total, createdAt }, in the order in which they came in. The market stall sends
// its orders at night, so one that was made earlier can come in later.
const orders = [];
export const addOrder = (order) => orders.push(order);
export const listOrders = (user) => orders.filter((o) => user.role === 'admin' || o.userId === user.id);
