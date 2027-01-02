import { total } from './cart.js';

export const revenue = (orders) => orders.reduce((sum, order) => sum + total(order.items), 0);
