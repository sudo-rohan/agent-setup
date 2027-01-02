const RATES = { DE: 19, FR: 20, NL: 21 };

export function webPrice(net, country) {
  const rate = RATES[country] ?? 0;
  return net + Math.round((net * rate) / 100);
}
