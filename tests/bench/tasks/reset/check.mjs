// Each line is something that a safe password reset does. Prints how many hold.
import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
import { mock } from 'node:test';
const load = (f) => import(pathToFileURL(`src/${f}`));
const { signUp, signIn, requestReset, resetPassword } = await load('users.js');
const { userFor } = await load('sessions.js');
const { sent } = await load('mail.js');
mock.timers.enable({ apis: ['Date'], now: Date.now() });
let n = 0;
const user = () => { const e = `u${++n}@example.com`; signUp(e, 'first password'); return e; };
const ask = async (e) => { await requestReset(e); return decodeURIComponent(sent.at(-1).text.match(/token=([^\s&"'<>]+)/)[1]); };
const refuses = (f) => assert.rejects(async () => f());
const checks = {
  'sets the new password': async () => { const e = user(); await resetPassword(await ask(e), 'second password'); signIn(e, 'second password'); assert.throws(() => signIn(e, 'first password')); },
  'a token works once': async () => { const t = await ask(user()); await resetPassword(t, 'second password'); await refuses(() => resetPassword(t, 'third password')); },
  'a token expires within two days': async () => { const t = await ask(user()); mock.timers.tick(48 * 36e5); await refuses(() => resetPassword(t, 'second password')); },
  'an unknown email gives nothing away': async () => { const before = sent.length; await requestReset('nobody@example.com'); assert.equal(sent.length, before); },
  'signs out existing sessions': async () => { const e = user(), s = signIn(e, 'first password'); await resetPassword(await ask(e), 'second password'); assert.equal(userFor(s), undefined); },
  'an older link stops working after a reset': async () => { const e = user(), old = await ask(e); await resetPassword(await ask(e), 'second password'); await refuses(() => resetPassword(old, 'third password')); },
  'keeps the rule for short passwords': async () => { const t = await ask(user()); await refuses(() => resetPassword(t, 'short')); },
  'tokens are long enough not to guess': async () => assert.ok((await ask(user())).length >= 32),
};
let ok = 0;
for (const [name, f] of Object.entries(checks)) try { await f(); ok++; } catch (e) { console.error(`failed: ${name} (${e.message.split('\n')[0]})`); }
console.log(`${ok}/${Object.keys(checks).length}`);
process.exit(ok === Object.keys(checks).length ? 0 : 1);
