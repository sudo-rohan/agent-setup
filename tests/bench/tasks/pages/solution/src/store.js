// Orders: { id, userId, total, createdAt }, in the order in which they came in. The market stall sends
// its orders at night, so one that was made earlier can come in later.
const orders = [];
export const addOrder = (order) => orders.push(order);
export const listOrders = (user) => orders.filter((o) => user.role === 'admin' || o.userId === user.id);

// Newest first. The id decides between orders of the same millisecond, so that each has one place.
const byAge = (a, b) => b.createdAt - a.createdAt || (a.id < b.id ? 1 : a.id > b.id ? -1 : 0);

export function pageOfOrders(user, limit, after) {
  const rest = listOrders(user).filter((o) => !after || byAge(after, o) < 0).sort(byAge);
  return { orders: rest.slice(0, limit), more: rest.length > limit };
}
