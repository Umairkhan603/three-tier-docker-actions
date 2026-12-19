const test = require('node:test');
const assert = require('node:assert/strict');
const app = require('./server');
test('health, inventory and safe database error', async t => {
  let down = false;
  const server = app({async query(sql){
    if(down) throw Error('private connection details');
    if(sql === 'SELECT 1') return {};
    if(sql === 'SELECT id, name FROM items ORDER BY id') return {rows:[{id:1,name:'Monitor'}]};
    throw Error('unexpected query');
  }}).listen(0,'127.0.0.1');
  t.after(()=>server.close());
  await require('node:events').once(server,'listening');
  const get = path => fetch('http://127.0.0.1:'+server.address().port+path);
  assert.deepEqual(await (await get('/health')).json(),{status:'ok'});
  assert.deepEqual(await (await get('/api/items')).json(),[{id:1,name:'Monitor'}]);
  down = true;
  const failure = await get('/health');
  assert.equal(failure.status,503);
  assert.deepEqual(await failure.json(),{error:'database unavailable'});
});
