import { listOrders, orders } from './store.js';

// What the account page shows.
export const summary = (user) => ({ count: listOrders(user).length, latest: listOrders(user).at(-1)?.id });

// The search box on that page.
export const searchOrders = (user, text) =>
  [...orders.values()].filter((o) => (user.role === 'admin' || o.userId === user.id) && o.text.includes(text));
