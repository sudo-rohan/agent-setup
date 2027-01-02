// Monthly report: one row per customer, biggest spender first.
export function report(customers, orders) {
  const rows = [];
  for (const c of customers) {
    const own = orders.filter((o) => o.userId === c.id);
    const spent = own.reduce((sum, o) => sum + o.total, 0);
    rows.push({ name: c.name, orders: own.length, spent });
  }
  return rows.sort((a, b) => b.spent - a.spent || a.name.localeCompare(b.name));
}
