import test from 'node:test';
import assert from 'node:assert/strict';
import { signUp, signIn } from '../src/users.js';
import { userFor } from '../src/sessions.js';

signUp('ann@example.com', 'correct horse');
test('signing in starts a session', () => assert.equal(userFor(signIn('ann@example.com', 'correct horse')), 1));
test('a wrong password does not', () => assert.throws(() => signIn('ann@example.com', 'nope nope'), /Wrong/));
test('short passwords are refused', () => assert.throws(() => signUp('bob@example.com', 'short'), /too short/));
