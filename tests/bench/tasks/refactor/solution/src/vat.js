const RATES = { DE: 19, FR: 20, NL: 21 };

// Phone orders round down, and only invoices know Switzerland.
export function vat(net, country, { round = Math.round, extra = {} } = {}) {
  const rate = { ...RATES, ...extra }[country] ?? 0;
  return { rate, amount: round((net * rate) / 100) };
}
