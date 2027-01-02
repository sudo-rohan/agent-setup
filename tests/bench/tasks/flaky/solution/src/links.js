import { randomBytes } from 'node:crypto';

// A link that lets a customer track an order without signing in: /track/<order>/<key>
const keys = new Map(); // key -> order id

export function trackingLink(orderId) {
  const key = randomBytes(6).toString('base64url'); // plain base64 can hold a "/", which would end the key early
  keys.set(key, orderId);
  return `/track/${orderId}/${key}`;
}

// The order that a link is for. undefined if it isn't a link of ours.
export function orderFor(link) {
  const [, , orderId, key] = link.split('/');
  return keys.get(key) === orderId ? orderId : undefined;
}
