import { orders } from './store.js';

// What we sold, for the tax office.
export const revenue = () => [...orders.values()].filter((o) => o.status === 'paid').reduce((sum, o) => sum + o.total, 0);
