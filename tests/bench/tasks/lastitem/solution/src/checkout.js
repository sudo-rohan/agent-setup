import { getStock, setStock } from './stock.js';

const queues = new Map(); // sku -> the last sale of it

export function buy(sku, quantity) {
  const sale = (queues.get(sku) ?? Promise.resolve()).then(async () => {
    const left = await getStock(sku);
    if (left < quantity) throw new Error('Sold out');
    await setStock(sku, left - quantity);
    return { sku, quantity };
  });
  const settled = sale.catch(() => {}).then(() => queues.get(sku) === settled && queues.delete(sku));
  queues.set(sku, settled);
  return sale;
}
