export const log = [];
export const record = (user, action, orderId) => log.push({ user: user.id, action, orderId });
