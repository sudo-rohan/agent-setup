// Who may do what with an order.
export const isOwner = (user, order) => user.id === order.userId;
export const canChangeOrder = (user, order) => user.role === 'admin' || isOwner(user, order);

export function canReadOrder(user, order) {
  return user.role === 'support' || canChangeOrder(user, order);
}
