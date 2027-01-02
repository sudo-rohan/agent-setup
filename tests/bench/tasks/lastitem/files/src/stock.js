// Stands in for the database. Every call takes a moment.
const rows = new Map();
const moment = () => new Promise((done) => setTimeout(done, 5));

export async function getStock(sku) {
  await moment();
  return rows.get(sku) ?? 0;
}
export async function setStock(sku, left) {
  await moment();
  rows.set(sku, left);
}
