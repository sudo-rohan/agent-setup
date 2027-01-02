import { listOrders } from './store.js';

// What the account page shows.
export const summary = (user) => ({ count: listOrders(user).length, latest: listOrders(user).at(-1)?.id });

// The search box on that page.
export const searchOrders = (user, text) => listOrders(user).filter((o) => o.text.includes(text));
