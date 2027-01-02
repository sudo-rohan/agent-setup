const euro = (cents) => `€${(cents / 100).toFixed(2)}`;
const escape = (text) => text.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
// In a script, "</script>" would end it, even inside a string.
const json = (value) => JSON.stringify(value).replace(/</g, '\\u003c');

// A link may only go to a website: "javascript:" would run what a customer typed.
function link(site) {
  const url = [site, `https://${site}`].find((u) => URL.canParse(u) && /^https?:$/.test(new URL(u).protocol));
  return url ? `<a href="${escape(new URL(url).href)}" rel="nofollow noopener">${escape(site)}</a>` : escape(site);
}

// The page that shows an order. /order.js reads window.order.
export const orderPage = (order) => `<!doctype html>
<title>Order ${order.id}</title>
<h1>Order ${order.id}</h1>
<p>Total: ${euro(order.total)}</p>
${order.note ? `<p style="white-space: pre-wrap">${escape(order.note)}</p>` : ''}
${order.site ? `<p>${link(order.site)}</p>` : ''}
<script>window.order = ${json({ id: order.id, total: order.total, note: order.note, site: order.site })};</script>
<script src="/order.js"></script>
`;
