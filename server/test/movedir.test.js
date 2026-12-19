// Andar por direção (WASD, D201): destino curto à frente validado no servidor, deslizando ao longo das paredes.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { NavGrid } from '../src/nav.js';
import { cmdMoveDir, MOVE_DIR_MAX } from '../src/movedir.js';
import { GameServer } from '../src/server.js';
import { SimClient, sleep } from './helpers/client.js';

// zona mínima: só o que cmdMoveDir usa (limites, bloqueios, navegação e um cmdMove que devolve o destino)
function fakeZone(blocked) {
  const map = { size: [40, 40], blocked, props: [] };
  const z = {
    nav: new NavGrid(map, { cell: 0.5, radius: 0.4 }),
    inBounds: (x, zz) => x >= 0 && zz >= 0 && x <= 40 && zz <= 40,
    isBlocked: (x, zz) => blocked.some((b) => x >= b.x0 && x <= b.x1 && zz >= b.z0 && zz <= b.z1),
    cmdMove: (p, x, zz) => ({ ok: true, dest: { x, z: zz }, path: [[x, zz]] }),
  };
  return z;
}

test('move_dir: campo aberto vai até 4 m na direção pedida; entradas ruins são recusadas', () => {
  const z = fakeZone([]);
  const p = { char: { x: 20, z: 20, dead: false } };
  const r = cmdMoveDir(z, p, 0, 1);
  assert.equal(r.ok, true);
  assert.ok(Math.abs(r.dest.x - 20) < 1e-6 && Math.abs(r.dest.z - (20 + MOVE_DIR_MAX)) < 1e-6, JSON.stringify(r.dest));
  const curto = cmdMoveDir(z, p, 3, 0, 1);
  assert.ok(Math.abs(curto.dest.x - 21) < 1e-6);
  assert.equal(cmdMoveDir(z, p, 0, 0).ok, false);
  assert.equal(cmdMoveDir(z, p, NaN, 1).ok, false);
  assert.equal(cmdMoveDir(z, p, '1', 1).ok, false);
  assert.ok(Math.abs(cmdMoveDir(z, p, 0, 1, 999).dest.z - 24) < 1e-6, 'len acima do teto vira o teto');
  assert.equal(cmdMoveDir(z, { char: { x: 20, z: 20, dead: true } }, 0, 1).ok, false);
});

test('move_dir: encostado numa parede em diagonal, desliza ao longo dela em vez de travar', () => {
  // parede ao norte (z de 22 a 23); andando na diagonal norte-leste, o destino sai para leste, sem atravessar
  const z = fakeZone([{ x0: 0, z0: 22, x1: 40, z1: 23 }]);
  const p = { char: { x: 10, z: 21, dead: false } };
  const r = cmdMoveDir(z, p, 1, 1);
  assert.equal(r.ok, true, r.reason);
  assert.ok(r.dest.x > 11.5, `deslizou para leste: ${JSON.stringify(r.dest)}`);
  assert.ok(r.dest.z < 22 - 0.4, 'não entra na parede');
  // de frente para a parede: nada a ganhar, recusa sem mexer
  assert.equal(cmdMoveDir(z, p, 0, 1).ok, false);
});

test('move_dir no servidor real: o personagem anda na direção pedida', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'cinzas-movedir-'));
  const server = new GameServer({ port: 0, host: '127.0.0.1', dbPath: join(dir, 'm.db'), timeScale: 4, seed: 7, dev: true, log: false });
  const port = await server.start();
  try {
    const c = new SimClient('md');
    await c.connect(`ws://127.0.0.1:${port}`);
    await c.request('register', { account: 'acc_md', password: 'senha123' });
    await c.request('login', { account: 'acc_md', password: 'senha123' });
    const cr = await c.request('create_char', { name: 'Andarilho', classId: 'breaker' });
    assert.equal(cr.ok, true, cr.reason);
    await c.request('enter', { charId: cr.char.id });
    const zone = [...server.zones.values()].find((zz) => zz.players.has(cr.char.id));
    const p = zone.players.get(cr.char.id);
    const x0 = p.char.x, z0 = p.char.z;
    // primeira direção livre entre as quatro
    let ok = null;
    for (const [dx, dz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const r = await c.request('move_dir', { dx, dz });
      if (r.ok) { ok = { dx, dz }; break; }
    }
    assert.ok(ok, 'alguma direção livre perto do ponto de entrada');
    await sleep(400);
    const moved = (p.char.x - x0) * ok.dx + (p.char.z - z0) * ok.dz;
    assert.ok(moved > 0.3, `andou ${moved.toFixed(2)} m na direção pedida`);
    assert.equal((await c.request('move_dir', { dx: 'a', dz: 0 })).ok, false);
    c.ws.close();
  } finally { await server.stop().catch(() => {}); rmSync(dir, { recursive: true, force: true }); }
});
