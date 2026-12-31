// Check the literal keys used in addon code, including translation format arguments.
// This also runs in GitHub Actions without installing JavaScript dependencies.
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';

const read = name => readFileSync('GuildLoom/' + name, 'utf8');
const locale = read('Locale.lua');
const translations = new Map();
const formats = s => s.match(/%(?:\d+(?:\.\d+)?)?[a-zA-Z%]/g) || [];
for (const [,key,value] of locale.matchAll(/^\s*\[("(?:[^"\\]|\\.)*")\]\s*=\s*("(?:[^"\\]|\\.)*"),/gm)) {
  const en = JSON.parse(key), de = JSON.parse(value);
  assert(!translations.has(en), 'Duplicate translation for ' + en);
  assert(en.trim() && de.trim(), 'Empty translation for ' + en);
  const a = formats(en), b = formats(de);
  // date() allows the day, month and year to move. string.format() is positional.
  if (en === '%Y-%m-%d %H:%M') { a.sort(); b.sort(); }
  assert.deepEqual(a,b,'Format mismatch for ' + en);
  translations.set(en,de);
}

const used = new Set();
const addons = readdirSync('.').filter(dir => /^GuildLoom(?:_\w+)?$/.test(dir));
for (const dir of addons) for (const file of readdirSync(dir).filter(f => f.endsWith('.lua') && f !== 'Locale.lua')) {
  const source = readFileSync(dir+'/'+file,'utf8');
  for (const [,key] of source.matchAll(/\bL\[("(?:[^"\\]|\\.)*")\]/g)) {
    const en = JSON.parse(key);
    assert(translations.has(en), file + ' has no German translation for ' + en);
    used.add(en);
  }
}
assert(used.size > 0, 'No localized strings found');
for (const en of translations.keys()) assert(used.has(en),'Unused translation for ' + en);
console.log('Localization: ' + used.size + ' English keys with German translations and matching format arguments.');
