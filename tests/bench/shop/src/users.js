import { randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import { start } from './sessions.js';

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
