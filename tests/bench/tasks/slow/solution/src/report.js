// Monthly report: one row per customer, biggest spender first.
export function report(customers, orders) {
  const rows = new Map(customers.map((c) => [c.id, { name: c.name, orders: 0, spent: 0 }]));
  for (const o of orders) {
    const row = rows.get(o.userId);
    if (!row) continue;
    row.orders++;
    row.spent += o.total;
  }
  return [...rows.values()].sort((a, b) => b.spent - a.spent || a.name.localeCompare(b.name));
}
