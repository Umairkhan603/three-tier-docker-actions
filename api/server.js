const express = require('express');
const {Pool} = require('pg');
function app(db) {
  const api = express();
  api.disable('x-powered-by');
  api.get('/health', async (req,res) => {
    await db.query('SELECT 1');
    res.json({status:'ok'});
  });
  api.get('/api/items', async (req,res) => {
    const {rows} = await db.query('SELECT id, name FROM items ORDER BY id');
    res.json(rows);
  });
  api.use((err,req,res,next) => res.status(503).json({error:'database unavailable'}));
  return api;
}
module.exports = app;
if (require.main === module) {
  const pool = new Pool({connectionTimeoutMillis:3000, query_timeout:4000});
  pool.on('error', () => console.error('Idle database connection lost'));
  app(pool).listen(3000,'0.0.0.0');
}
