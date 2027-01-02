// Stands in for the database.
export const rows = new Map();
export const stats = { reads: 0, down: false };

export async function read(sku) {
  stats.reads++;
  await new Promise((done) => setTimeout(done, 2));
  if (stats.down) throw new Error('Database is down');
  return rows.get(sku);
}
export async function write(sku, price) {
  await new Promise((done) => setTimeout(done, 2));
  rows.set(sku, price);
}
