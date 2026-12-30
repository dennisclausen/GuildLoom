// Run the actual local page script with Web Crypto and only a mock clipboard.
// No generated secret goes into test output, artifacts or the real clipboard.
import assert from 'node:assert/strict';
import { webcrypto } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
const page = readFileSync('GuildLoom/KeyGenerator.html','utf8');
assert.match(page,/connect-src 'none'/);
assert.doesNotMatch(page,/\b(?:fetch|XMLHttpRequest|sendBeacon|localStorage|sessionStorage|Math\.random)\b/);
const elements = {}, events = {};
let copied;
const clipboard={writeText:async(value)=>{copied=value;}};
const get = id => elements[id] ||= {value:'',type:'password',select(){this.selected=true;}};
const source=page.match(/<script>([\s\S]+?)<\/script>/)[1];
runInNewContext(source,{
  document:{getElementById:get},window:{addEventListener:(name,fn)=>events[name]=fn},
  crypto:webcrypto,navigator:{clipboard}
});
assert.equal(get('key').value,'');
get('generate').onclick();
assert.ok(/^[a-f0-9]{64}$/.test(get('key').value));
assert.equal(get('key').type,'password');
await get('copy').onclick();
assert.ok(copied===get('key').value);
get('show').onclick();
assert.equal(get('key').type,'text');
get('clear').onclick();
assert.equal(get('key').value,'');
get('generate').onclick();
assert.ok(copied!==get('key').value);
clipboard.writeText=async()=>{throw Error('disabled')};
await get('copy').onclick();
assert.equal(get('key').type,'password');
assert.match(get('status').textContent,/Show/);
get('show').onclick();
assert.equal(get('key').selected,true);
get('show').onclick();
const pending=get('copy').onclick();
events.pagehide();
await pending;
assert.equal(get('status').textContent,'Key cleared.');
assert.equal(get('key').type,'password');
assert.equal(get('key').value,'');
assert.equal(get('copy').disabled,true);
console.log('Offline key generator: Web Crypto, visibility, copy and cleanup passed.');
