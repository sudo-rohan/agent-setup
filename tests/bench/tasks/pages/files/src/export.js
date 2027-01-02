import { listOrders } from './store.js';

export const exportCsv = (user) => ['id,total', ...listOrders(user).map((o) => `${o.id},${o.total}`)].join('\n');
