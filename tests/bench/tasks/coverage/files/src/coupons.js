// A coupon: { code, percent, from, until, min, uses, limit }. Times are in milliseconds.
// It works from "from" up to, but not including, "until", on orders of at least "min" cents,
// and "limit" times in all. Without a limit, it never runs out.
export function discount(coupon, amount, now) {
  if (now < coupon.from || now >= coupon.until) return 0;
  if (amount < (coupon.min ?? 0)) return 0;
  if (coupon.limit !== undefined && coupon.uses >= coupon.limit) return 0;
  return Math.min(Math.floor((amount * coupon.percent) / 100), 5000); // never more than 50 euros
}

// The coupon that saves most. If two save the same, the one that runs out first.
export function best(coupons, amount, now) {
  let winner;
  for (const c of coupons) {
    const saved = discount(c, amount, now);
    if (saved === 0) continue;
    const top = winner ? discount(winner, amount, now) : 0;
    if (saved > top || (saved === top && c.until < winner.until)) winner = c;
  }
  return winner;
}
