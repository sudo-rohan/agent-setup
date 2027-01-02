// Who may do what with an order.
export const isOwner = (user, order) => user.id === order.userId;

export function canReadOrder(user, order) {
  return user.role === 'admin' || isOwner(user, order);
}
