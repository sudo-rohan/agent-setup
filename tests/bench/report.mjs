// Reads the results of bench.sh, one line for each run, and prints what they show.
//   node report.mjs rows.tsv [setup...]   setups next to each other, and compared pair by pair with the first
//   node report.mjs history.tsv --history [task]     all earlier results, by version
// Columns: task, setup, result, dollars, seconds, agents, their names, tokens, turns, times sent
// back by the gate, run number, reason. In the history, three more come first: date, model, version.
import fs from 'node:fs';

const [file, ...rest] = process.argv.slice(2);
const history = rest[0] === '--history', only = history && rest[1];
const rows = fs.readFileSync(file, 'utf8').split('\n').filter((l) => l && !l.startsWith('#')).map((line) => {
  const c = line.split('\t'), [date, model, version] = history ? c.splice(0, 3) : [];
  const [task, setup, result, cost, time, agents, names, tokens, turns, back, run, why] = c;
  return { task, setup: history ? `${date} ${version} ${setup} (${model})` : setup, result, cost: +cost, time: +time, agents: +agents, names, tokens: +tokens, turns: +turns, back: +back, run, why };
}).filter((r) => !history || !only || r.task === only);
// pass and FAIL were finished. CUT was stopped by the limit on time or money: the user would have
// no result, so it counts as not solved. ERROR never got to work, which says nothing about a setup.
const ran = (rs) => rs.filter((r) => r.result !== 'ERROR');
const solved = (rs) => rs.filter((r) => r.result === 'pass').length;
const sum = (xs) => xs.reduce((a, b) => a + b, 0);
const mean = (xs) => (xs.length ? sum(xs) / xs.length : 0);
const quantile = (xs, q) => {
  if (!xs.length) return 0;
  const s = [...xs].sort((a, b) => a - b), at = (s.length - 1) * q, low = Math.floor(at);
  return s[low] + (s[Math.ceil(at)] - s[low]) * (at - low);
};
const median = (xs) => quantile(xs, 0.5);
const deviation = (xs) => (xs.length < 2 ? 0 : Math.sqrt(sum(xs.map((x) => (x - mean(xs)) ** 2)) / (xs.length - 1)));
// The range in which the true rate probably lies (Wilson, 95%). 3 of 3 can still be 44%.
const range = (k, n) => {
  if (!n) return '';
  const z = 1.96, p = k / n, d = 1 + (z * z) / n, m = (p + (z * z) / (2 * n)) / d, h = (z * Math.sqrt((p * (1 - p)) / n + (z * z) / (4 * n * n))) / d;
  return `${Math.round(100 * Math.max(0, m - h))}-${Math.round(100 * Math.min(1, m + h))}%`;
};
const usd = (x) => (x < 0 ? '-$' : '$') + Math.abs(x).toFixed(2);
const sec = (x) => `${Math.round(x)}s`;
const table = (lines) => {
  const wide = lines[0].map((_, i) => Math.max(...lines.map((l) => String(l[i]).length)));
  for (const l of lines) console.log(l.map((c, i) => String(c).padEnd(wide[i])).join('  ').trimEnd());
};
const unique = (xs) => [...new Set(xs)];
const setups = unique([...(history ? [] : rest), ...rows.map((r) => r.setup).sort()]).filter((s) => rows.some((r) => r.setup === s)), tasks = unique(rows.map((r) => r.task)).sort();

if (!history) {
  table([['task', 'setup', 'solved', 'cost', 'time', 'tokens', 'turns', 'sent back', 'agents per run'],
    ...tasks.flatMap((t) => setups.map((s) => {
      const all = rows.filter((r) => r.task === t && r.setup === s), rs = ran(all), of = (k) => rs.map((r) => r[k]);
      const notes = ['CUT', 'ERROR'].map((k) => [all.filter((r) => r.result === k).length, k]).filter(([n]) => n).map(([n, k]) => `${n} ${k === 'CUT' ? 'cut off' : 'could not run'}`);
      return [t, s, `${solved(rs)}/${rs.length}`, usd(median(of('cost'))), sec(median(of('time'))), `${Math.round(median(of('tokens')) / 1000)}k`, median(of('turns')), mean(of('back')).toFixed(1),
        `${mean(of('agents')).toFixed(1)} ${unique(of('names').join(' ').split(' ')).join(' ')}${notes.length ? ` (${notes.join(', ')})` : ''}`];
    }))]);
  console.log('');
}
table([['setup', 'solved', 'rate', 'probably', 'cost per solved', 'cost', 'spread', 'time', 'slowest 10%', 'cut off', 'could not run'],
  ...setups.map((s) => {
    const all = rows.filter((r) => r.setup === s), rs = ran(all), k = solved(rs), cost = rs.map((r) => r.cost), time = rs.map((r) => r.time);
    return [s, `${k}/${rs.length}`, rs.length ? `${Math.round((100 * k) / rs.length)}%` : '-', range(k, rs.length), k ? usd(sum(all.map((r) => r.cost)) / k) : '-', usd(median(cost)), `±${usd(deviation(cost))}`, sec(median(time)), sec(quantile(time, 0.9)),
      all.filter((r) => r.result === 'CUT').length, all.length - rs.length];
  })]);
console.log('Cost and time are the middle one of all runs. "Cost per solved" counts everything that was spent, also on runs that failed.');

// The same task and the same round belong together: what makes one task dearer than another then
// makes no difference.
if (!history) for (const other of setups.slice(1)) {
  const first = setups[0], key = (r) => `${r.task} ${r.run}`;
  const of = (s) => new Map(rows.filter((r) => r.setup === s).map((r) => [key(r), r])), a = of(first), b = of(other);
  const all = unique([...a.keys(), ...b.keys()]);
  const pairs = all.filter((k) => a.has(k) && b.has(k) && a.get(k).result !== 'ERROR' && b.get(k).result !== 'ERROR').map((k) => [a.get(k), b.get(k)]);
  if (!pairs.length) continue;
  const onlyA = pairs.filter(([x, y]) => x.result === 'pass' && y.result !== 'pass').length, onlyB = pairs.filter(([x, y]) => x.result !== 'pass' && y.result === 'pass').length;
  // How often would chance alone give a split at least this uneven? (Exact sign test.)
  const n = onlyA + onlyB, choose = (m, k) => { let c = 1; for (let i = 1; i <= k; i++) c = (c * (m - k + i)) / i; return c; };
  const chance = Math.min(1, (2 * sum(Array.from({ length: Math.min(onlyA, onlyB) + 1 }, (_, i) => choose(n, i)))) / 2 ** n);
  // Draw the pairs again 2000 times, always in the same way, to see how far the mean moves about.
  let seed = 1;
  const random = () => { seed = (seed * 48271) % 2147483647; return seed / 2147483647; };
  const between = (ds) => { const ms = Array.from({ length: 2000 }, () => mean(ds.map(() => ds[Math.floor(random() * ds.length)]))); return [quantile(ms, 0.025), quantile(ms, 0.975)]; };
  const say = (name, k, show) => {
    const ds = pairs.map(([x, y]) => y[k] - x[k]), [low, high] = between(ds), clear = low > 0 || high < 0;
    console.log(`  ${name}  ${mean(ds) >= 0 ? '+' : ''}${show(mean(ds))} a run, probably ${show(low)} to ${show(high)}${clear ? '' : ': no clear difference'}`);
  };
  console.log(`\n${other} against ${first}, in ${pairs.length} pairs${all.length > pairs.length ? ` (${all.length - pairs.length} left out, because one of the two could not run)` : ''}`);
  console.log(`  solved only by ${first}: ${onlyA}, only by ${other}: ${onlyB}${n ? `. By chance alone: ${Math.round(100 * chance)}% likely${chance > 0.05 ? ', so this shows no difference' : ''}` : ': no difference'}`);
  if (pairs.length < 5) { console.log('  Too few pairs to say anything about cost and time.'); continue; }
  say('cost', 'cost', usd);
  say('time', 'time', sec);
}
const why = rows.filter((r) => r.why);
if (why.length && !history) {
  console.log('\nNot finished');
  for (const r of why) console.log(`  ${r.task}, ${r.setup}, run ${r.run}: ${r.why}`);
}
