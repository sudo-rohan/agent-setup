import { getStock, setStock } from './stock.js';

export async function buy(sku, quantity) {
  const left = await getStock(sku);
  if (left < quantity) throw new Error('Sold out');
  await setStock(sku, left - quantity);
  return { sku, quantity };
}
