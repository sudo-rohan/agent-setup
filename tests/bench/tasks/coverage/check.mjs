// Plants one mistake at a time in the code. Good tests fail for nearly all of them.
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
const file = 'src/coupons.js', right = fs.readFileSync(file, 'utf8');
const mistakes = [
  ['now < coupon.from', 'now <= coupon.from'], ['now >= coupon.until', 'now > coupon.until'], ['amount < (', 'amount <= ('],
  ['coupon.uses >= coupon.limit', 'coupon.uses > coupon.limit'], ['coupon.limit !== undefined', 'coupon.limit'],
  ['Math.floor', 'Math.round'], [', 5000)', ', 50000)'], ['if (saved === 0) continue;', ''],
  ['saved > top', 'saved >= top'], ['c.until < winner.until', 'c.until > winner.until'], ['coupon.min ?? 0', 'coupon.min'], ['return winner', 'return coupons[0]'],
];
const passes = () => spawnSync('node', ['--test', 'test/coupons.test.js'], { env: { PATH: process.env.PATH, SystemRoot: process.env.SystemRoot } }).status === 0;
let caught = 0;
try {
  if (!fs.existsSync('test/coupons.test.js') || !passes()) { console.log('no tests, or they fail on the right code'); process.exit(1); }
  for (const [from, to] of mistakes) {
    if (!right.includes(from)) throw new Error(`the code was changed: ${from}`);
    fs.writeFileSync(file, right.replace(from, to));
    if (passes()) console.error(`missed: ${to || 'removed ' + from}`); else caught++;
  }
} finally { fs.writeFileSync(file, right); }
console.log(`${caught}/${mistakes.length}`);
process.exit(caught >= 9 ? 0 : 1); // one of them, "if (coupon.min)", changes nothing that a caller can see
