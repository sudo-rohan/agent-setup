import { randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import { endAll, start } from './sessions.js';
import { send } from './mail.js';

const users = new Map(); // email -> user
const hash = (password, salt) => scryptSync(password, salt, 32);

export function signUp(email, password) {
  if (password.length < 8) throw new Error('Password is too short');
  if (users.has(email)) throw new Error('Already signed up');
  const salt = randomBytes(16);
  users.set(email, { id: users.size + 1, email, salt, hash: hash(password, salt) });
}

// Returns a session token.
export function signIn(email, password) {
  const user = users.get(email);
  if (!user || !timingSafeEqual(user.hash, hash(password, user.salt))) throw new Error('Wrong email or password');
  return start(user.id);
}

const HOUR = 60 * 60 * 1000;
const resets = new Map(); // token -> { email, until }

// Says nothing about an unknown email, so that nobody can find out who is a customer.
export function requestReset(email) {
  if (!users.has(email)) return;
  const token = randomBytes(24).toString('hex');
  resets.set(token, { email, until: Date.now() + HOUR });
  send(email, 'Reset your password', `https://shop.example/reset?token=${token}`);
}

export function resetPassword(token, newPassword) {
  const reset = resets.get(token);
  if (!reset || Date.now() >= reset.until) throw new Error('This link has expired');
  if (newPassword.length < 8) throw new Error('Password is too short');
  const user = users.get(reset.email);
  user.salt = randomBytes(16);
  user.hash = hash(newPassword, user.salt);
  for (const [t, r] of resets) if (r.email === reset.email) resets.delete(t);
  endAll(user.id);
}
