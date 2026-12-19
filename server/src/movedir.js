// Andar por direção (WASD/setas, D201): o cliente manda só a direção (e quanto quer ir à frente); o servidor escolhe
// o destino curto alcançável em linha reta e reaproveita cmdMove (mesma validação, caminho e velocidade). Encostado
// numa parede ou quina, tenta a direção girada e as componentes ao longo dela: o personagem desliza em vez de travar.
export const MOVE_DIR_MAX = 4.0;   // m à frente, no máximo
export const MOVE_DIR_MIN = 0.3;
const STEP = 0.25;
const TURNS = [0, Math.PI / 6, -Math.PI / 6, Math.PI / 3, -Math.PI / 3];

// Quanto dá para andar em linha reta de (x, z) na direção (ux, uz), até len m (múltiplo de STEP), sem atravessar nada.
export function reach(zone, x, z, ux, uz, len) {
  for (let r = len; r >= STEP - 1e-9; r -= STEP) {
    const tx = x + ux * r, tz = z + uz * r;
    if (!zone.inBounds(tx, tz) || zone.isBlocked(tx, tz)) continue;
    if (zone.nav.lineOfSight(x, z, tx, tz)) return r;
  }
  return 0;
}

export function cmdMoveDir(zone, p, dx, dz, len) {
  if (p.char.dead) return { ok: false, code: 'dead', reason: 'Você está caído. Volte ao posto de guarda.' };
  if (typeof dx !== 'number' || typeof dz !== 'number' || !Number.isFinite(dx) || !Number.isFinite(dz)) return { ok: false, code: 'bad_request', reason: 'Direção inválida.' };
  const n = Math.hypot(dx, dz);
  if (n < 1e-3) return { ok: false, code: 'bad_request', reason: 'Direção inválida.' };
  const want = Math.min(MOVE_DIR_MAX, Math.max(MOVE_DIR_MIN, typeof len === 'number' && Number.isFinite(len) ? len : MOVE_DIR_MAX));
  const ux = dx / n, uz = dz / n;
  const c = p.char;
  // a direção pedida primeiro; se ela rende pouco, a que mais avança no sentido pedido (desliza na parede)
  const dirs = TURNS.map((a) => [ux * Math.cos(a) - uz * Math.sin(a), ux * Math.sin(a) + uz * Math.cos(a)]);
  // as componentes nos eixos: deslizar rente a paredes retas (a maioria dos muros e casas)
  if (Math.abs(ux) > 0.3) dirs.push([Math.sign(ux), 0]);
  if (Math.abs(uz) > 0.3) dirs.push([0, Math.sign(uz)]);
  let best = null;
  for (const [vx, vz] of dirs) {
    const r = reach(zone, c.x, c.z, vx, vz, want);
    const gain = r * (vx * ux + vz * uz);
    if (!best || gain > best.gain + 1e-6) best = { gain, x: c.x + vx * r, z: c.z + vz * r };
    if (best.gain >= want - 1e-9) break;
  }
  // de frente para a parede (quase nada a ganhar no sentido pedido): fica parado, sem escorregar para um lado
  if (!best || best.gain < Math.max(0.2, want * 0.25)) return { ok: false, code: 'blocked', reason: 'Não dá para seguir por ali.' };
  return zone.cmdMove(p, best.x, best.z);
}
