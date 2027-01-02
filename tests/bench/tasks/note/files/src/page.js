const euro = (cents) => `€${(cents / 100).toFixed(2)}`;

// The page that shows an order. /order.js reads window.order.
export const orderPage = (order) => `<!doctype html>
<title>Order ${order.id}</title>
<h1>Order ${order.id}</h1>
<p>Total: ${euro(order.total)}</p>
<script>window.order = ${JSON.stringify({ id: order.id, total: order.total })};</script>
<script src="/order.js"></script>
`;
