// Aparência dos itens (D192): o snapshot conta aos outros o que cada jogador veste — "eq" com os defIds de
// cabeça, corpo, mãos e pés ("head|body|hands|feet", vazio = sem peça) e "rf" com o refino da arma e da mão
// secundária ("enhArma,enhSecundária"). Os campos são aditivos (w e oh seguem iguais) e ficam no grupo A dos
// snapshots por diferença: só voltam a ser enviados quando uma peça visível ou um refino muda, e não quando muda
// anel ou amuleto.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { GameServer } from '../src/server.js';
import { SimClient, sleep } from './helpers/client.js';

async function withServer(fn) {
  const dir = mkdtempSync(join(tmpdir(), 'cinzas-aparencia-'));
  const server = new GameServer({ port: 0, host: '127.0.0.1', dbPath: join(dir, 'a.db'), seed: 77, dev: true, log: false, rateLimit: 1000, rateBurst: 1000 });
  const port = await server.start();
  try { await fn(server, `ws://127.0.0.1:${port}`); } finally { await server.stop().catch(() => {}); rmSync(dir, { recursive: true, force: true }); }
}

async function enter(url, label, classId, delta, level = 1) {
  const c = new SimClient(label, { delta });
  await c.connect(url);
  await c.request('register', { account: `ap_${label}`, password: 'senha123' });
  await c.request('login', { account: `ap_${label}`, password: 'senha123' });
  const r = await c.request('create_char', { name: `Ap${label}`, classId });
  assert.equal(r.ok, true, r.reason);
  const e = await c.request('enter', { charId: r.char.id });
  assert.equal(e.ok, true, e.reason);
  if (level > 1) assert.equal((await c.request('gm', { cmd: 'xp', level })).ok, true);
  return c;
}

async function giveEquip(c, defId) {
  const g = await c.request('gm', { cmd: 'give', defId });
  assert.equal(g.ok, true, g.reason);
  const r = await c.request('equip', { instance: g.instanceId });
  assert.equal(r.ok, true, r.reason);
  return g.instanceId;
}

const equippedId = (c, slot) => c.char.items.find((i) => i.loc === 'equip' && i.slot === slot)?.id;

test('snapshot completo traz eq e rf; w e oh continuam iguais', async () => {
  await withServer(async (server, url) => {
    const a = await enter(url, 'cheio', 'bastion', false, 5);
    const zone = server.zones.get('estrada_velha');
    let me = zone.snapshot().ents.find((e) => e.id === a.char.eid);
    // kit da classe: martelo, escudo e couraça de faixa 1; sem elmo, luvas nem botas
    assert.equal(me.w, 'hammer_1h_t1');
    assert.equal(me.oh, 'shield_t1');
    assert.equal(me.eq, '|heavy_armor_t1||');
    assert.equal(me.rf, '0,0');
    await giveEquip(a, 'heavy_helm_t1');
    await giveEquip(a, 'heavy_boots_t1');
    assert.equal((await a.request('gm', { cmd: 'set_enh', instance: equippedId(a, 'weapon'), enh: 4 })).ok, true);
    assert.equal((await a.request('gm', { cmd: 'set_enh', instance: equippedId(a, 'offhand'), enh: 2 })).ok, true);
    me = zone.snapshot().ents.find((e) => e.id === a.char.eid);
    assert.equal(me.eq, 'heavy_helm_t1|heavy_armor_t1||heavy_boots_t1');
    assert.equal(me.rf, '4,2');
    assert.equal(me.w, 'hammer_1h_t1');
    // o mesmo no registro do snapshot por diferença (grupo A, JSON válido)
    const rec = zone.snapRecords().find((r) => r.id === a.char.eid);
    const A = JSON.parse(`{${rec.A}}`);
    assert.equal(A.eq, me.eq);
    assert.equal(A.rf, me.rf);
    assert.equal(A.w, me.w);
    assert.equal(A.oh, me.oh);
    // tira a couraça: o corpo fica vazio
    assert.equal((await a.request('unequip', { slot: 'body' })).ok, true);
    me = zone.snapshot().ents.find((e) => e.id === a.char.eid);
    assert.equal(me.eq, 'heavy_helm_t1|||heavy_boots_t1');
    await a.close();
  });
});

test('diferença: A só volta quando muda peça visível ou refino, não com anel ou amuleto', async () => {
  await withServer(async (server, url) => {
    const a = await enter(url, 'veste', 'breaker', false, 5);
    const b = await enter(url, 'olha', 'warden', true);
    const zone = server.zones.get('estrada_velha');
    const pa = zone.players.get(a.char.id);
    const pb = zone.players.get(b.char.id);
    pa.char.x = pb.char.x + 2; pa.char.z = pb.char.z + 1;
    await b.waitFor((m) => m.t === 'snap' && b.entity(a.char.eid)?.eq === '|heavy_armor_t1||', 3000, 'a visível com o kit');
    // o anel já vai antes (a Vitalidade dele muda a vida máxima, que também está na identidade)
    await giveEquip(a, 'ring_furrow');
    // registra o que b recebe sobre a a partir daqui
    const got = [];
    const push = b.push.bind(b);
    b.push = (m) => { if (m.t === 'snap') for (const d of m.ents) if (d.id === a.char.eid) got.push(d); push(m); };
    const settle = () => sleep(350);
    await settle();
    got.length = 0;
    // amuleto (sem vida máxima): não reenvia A (nem eq nem rf)
    await giveEquip(a, 'amulet_t5');
    await settle();
    assert.equal(got.filter((d) => 'eq' in d || 'rf' in d || 'n' in d).length, 0, 'amuleto não reenvia a identidade');
    // elmo: A volta com o eq novo (e um só reenvio)
    got.length = 0;
    await giveEquip(a, 'heavy_helm_t1');
    await settle();
    const withEq = got.filter((d) => 'eq' in d);
    assert.equal(withEq.length, 1, 'um reenvio da identidade ao trocar o elmo');
    assert.equal(withEq[0].eq, 'heavy_helm_t1|heavy_armor_t1||');
    assert.equal(b.entity(a.char.eid).eq, 'heavy_helm_t1|heavy_armor_t1||');
    // refino da arma: rf muda
    got.length = 0;
    assert.equal((await a.request('gm', { cmd: 'set_enh', instance: equippedId(a, 'weapon'), enh: 3 })).ok, true);
    await settle();
    assert.equal(got.filter((d) => 'rf' in d).length, 1);
    assert.equal(b.entity(a.char.eid).rf, '3,0');
    // refino do anel: nada
    got.length = 0;
    assert.equal((await a.request('gm', { cmd: 'set_enh', instance: equippedId(a, 'ring1'), enh: 2 })).ok, true);
    await settle();
    assert.equal(got.filter((d) => 'eq' in d || 'rf' in d).length, 0, 'refino do anel não reenvia a identidade');
    await a.close(); await b.close();
  });
});
