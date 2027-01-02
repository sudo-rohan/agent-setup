import { createHmac, timingSafeEqual } from 'node:crypto';

const MAX_AGE = 5 * 60; // seconds

export function readWebhook(body, header, secret, now = Date.now()) {
  const [, t, signature] = /^t=(\d+),v1=([0-9a-f]{64})$/.exec(header ?? '') ?? [];
  const expected = createHmac('sha256', secret).update(`${t}.${body}`).digest();
  const valid = t && Math.abs(now / 1000 - t) <= MAX_AGE && timingSafeEqual(Buffer.from(signature, 'hex'), expected);
  if (!valid) throw new Error('Invalid webhook');
  try {
    return JSON.parse(body);
  } catch {
    throw new Error('Invalid webhook');
  }
}
