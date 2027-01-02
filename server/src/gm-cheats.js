// Comandos de mestre de TESTE (D194): travar vida, mana sem gasto, sem recarga, velocidade, invisível aos
// monstros, matar o alvo, curar, limpar efeitos, ir até / puxar um jogador e criar monstros por perto.
// Os estados liga/desliga ficam em char.gmState: valem só nesta sessão (não vão para o banco, que grava
// colunas fixas) e somem ao sair ou ao trocar de processo. Permissão e auditoria ficam em GameServer.hGm.

// liga/desliga: comando -> chave em gmState
export const GM_TOGGLES = { god: 'god', mana_inf: 'mana', sem_recarga: 'cd', invisivel: 'invis' };
// comandos de cenário desta frente (entram em GM_SCENARIO_CMDS: só admin ou --dev)
export const GM_CHEAT_SCENARIO = ['master', 'god', 'mana_inf', 'sem_recarga', 'velocidade', 'invisivel', 'matar', 'curar', 'monstro', 'limpar', 'marca_equipe'];
const SPEED_MIN = 1, SPEED_MAX = 3;
const SPAWN_MAX = 10;

export const gmStateOf = (c) => (c.gmState ??= { god: false, mana: false, cd: false, invis: false, speed: 1 });

// Selos para a ficha e o painel (lista de textos curtos).
export function gmSeals(st) {
  if (!st) return [];
  const out = [];
  if (st.god) out.push('Vida travada');
  if (st.mana) out.push('Mana infinita');
  if (st.cd) out.push('Sem recarga');
  if (st.invis) out.push('Invisível');
  if (st.speed > 1) out.push(`Velocidade ×${st.speed}`);
  return out;
}

// Quem está no mundo agora (D232): jogadores e robôs do povoador (contas robo_*, tools/lib/povoar/robo.mjs), por mapa.
// Os de outra zona entram no total sem separação: o diretório delas não diz a conta.
export function onlineCount(srv) {
  const players = [], maps = new Map();
  let robots = 0;
  for (const [charId, s] of srv.byChar) {
    const p = srv.playerOf(charId);
    if (!p) continue;
    const robot = !!srv.store.findAccountById(s.accountId)?.name?.toLowerCase().startsWith('robo_');
    if (robot) robots++; else players.push(p.char.name);
    const name = srv.data.maps[p.zone.mapId]?.name ?? p.zone.mapId;
    maps.set(name, (maps.get(name) ?? 0) + 1);
  }
  const other = srv.remote?.size ?? 0;
  const total = players.length + robots + other;
  players.sort((a, b) => a.localeCompare(b));
  const plural = (n, um, varios) => `${n} ${n === 1 ? um : varios}`;
  const shown = players.slice(0, 20);
  const message = [
    `On-line agora: ${total} (${plural(players.length, 'jogador', 'jogadores')} e ${plural(robots, 'robô', 'robôs')}${other ? `, mais ${other} em outras zonas` : ''}).`,
    maps.size ? `Por mapa: ${[...maps].sort((a, b) => b[1] - a[1]).map(([n, q]) => `${n} ${q}`).join(', ')}.` : '',
    shown.length ? `Jogadores: ${shown.join(', ')}${players.length > shown.length ? ` e mais ${players.length - shown.length}` : ''}.` : '',
  ].filter(Boolean).join(' ');
  return { total, players: players.length, robots, other, message };
}

const view = (p, message) => ({ ok: true, cache: false, message, char: p.zone.charView(p), gm: { ...gmStateOf(p.char) } });

// Devolve a resposta do comando, ou null se não é um comando desta frente.
export function gmCheat(srv, p, msg) {
  const c = p.char;
  const z = p.zone;
  const st = gmStateOf(c);
  const cmd = msg.cmd;
  if (cmd === 'gm_state') return { ok: true, cache: false, gm: { ...st }, seals: gmSeals(st) };
  if (Object.hasOwn(GM_TOGGLES, cmd)) {
    const k = GM_TOGGLES[cmd];
    st[k] = typeof msg.on === 'boolean' ? msg.on : !st[k];
    if (k === 'invis' && st.invis) {
      // some da mira de todos os monstros da zona
      for (const m of z.monsters.values()) { m.threat.delete(c.id); if (m.targetId === p.eid) { m.targetId = null; if (m.state === 'chase') m.state = 'idle'; } }
    }
    if (k === 'cd' && st.cd) p.cooldowns = {};
    if (k === 'mana' && st.mana) c.mp = p.stats.maxMp;
    if (k === 'god' && st.god) c.hp = Math.max(c.hp, 1);
    const names = { god: 'Vida travada', mana: 'Mana infinita', cd: 'Sem recarga', invis: 'Invisível aos monstros' };
    return view(p, `${names[k]}: ${st[k] ? 'ligado' : 'desligado'}.`);
  }
  if (cmd === 'master') {
    // tudo de uma vez: vida travada, mana infinita, sem recarga e velocidade máxima (de novo desliga tudo)
    const on = typeof msg.on === 'boolean' ? msg.on : !(st.god && st.mana && st.cd && st.speed >= SPEED_MAX);
    st.god = on; st.mana = on; st.cd = on; st.speed = on ? SPEED_MAX : 1;
    if (on) { p.cooldowns = {}; c.mp = p.stats.maxMp; c.hp = Math.max(c.hp, 1); }
    if (z.players.get(c.id) === p) z.send(c.id, { t: 'speed', moveSpeed: z.moveSpeedOf(p) });
    return view(p, on ? 'Modo mestre ligado: vida travada, mana infinita, sem recarga e velocidade ×' + SPEED_MAX + '.' : 'Modo mestre desligado.');
  }
  if (cmd === 'marca_equipe') {
    // só --dev (autotest e capturas): liga/desliga a marca da equipe (coroa GM, D209) nesta sessão
    if (!srv.opts.dev) return { ok: false, code: 'forbidden', reason: 'Só em servidor de desenvolvimento.' };
    c.staff = typeof msg.on === 'boolean' ? msg.on : !c.staff;
    return view(p, `Marca da equipe: ${c.staff ? 'ligada' : 'desligada'}.`);
  }
  if (cmd === 'velocidade') {
    const v = Number(msg.value);
    if (!Number.isFinite(v) || v < SPEED_MIN || v > SPEED_MAX) return { ok: false, code: 'bad_request', reason: `Velocidade de ${SPEED_MIN} a ${SPEED_MAX}.` };
    st.speed = Math.round(v * 10) / 10;
    if (z.players.get(c.id) === p) z.send(c.id, { t: 'speed', moveSpeed: z.moveSpeedOf(p) });
    return view(p, `Velocidade ×${st.speed}.`);
  }
  if (cmd === 'curar') {
    if (c.dead) return { ok: false, code: 'dead', reason: 'Você está caído.' };
    c.hp = p.stats.maxHp; c.mp = p.stats.maxMp;
    return view(p, 'Vida e mana cheias.');
  }
  if (cmd === 'limpar') {
    const had = p.debuffs.length + (p.stunUntil > z.now ? 1 : 0);
    for (const d of p.debuffs) z.broadcast({ t: 'cleanse', eid: p.eid, id: d.id });
    if (p.stunUntil > z.now) z.broadcast({ t: 'cleanse', eid: p.eid, id: 'stun' });
    p.debuffs = []; p.stunUntil = 0;
    z.recalc(p);
    return view(p, had ? `Efeitos negativos retirados (${had}).` : 'Nenhum efeito negativo.');
  }
  if (cmd === 'matar') {
    const m = typeof msg.target === 'string' ? z.monsters.get(msg.target) : (p.targetId ? z.monsters.get(p.targetId) : null);
    if (!m || m.state === 'dead') return { ok: false, code: 'bad_target', reason: 'Selecione um monstro vivo.' };
    // crédito do golpe para o mestre (saque e XP seguem a regra de sempre)
    m.threat.set(c.id, (m.threat.get(c.id) ?? 0) + m.hp);
    m.score?.set?.(c.id, (m.score.get(c.id) ?? 0) + m.hp);
    z.killMonster(m);
    return view(p, `${m.def.name ?? m.defId} derrubado.`);
  }
  if (cmd === 'monstro') {
    const def = typeof msg.id === 'string' ? srv.data.monsters[msg.id] : null;
    if (!def) return { ok: false, code: 'bad_monster', reason: 'Monstro inexistente.' };
    const n = Math.max(1, Math.min(SPAWN_MAX, Number.isInteger(msg.qty) ? msg.qty : 1));
    for (let i = 0; i < n; i++) {
      const m = z.spawnMonster({ monster: def.id, x: c.x + 3, z: c.z + 3, radius: 3 }, { noRespawn: true });
      m.temp = true; // some 3 s depois de morrer, sem voltar
    }
    return { ok: true, cache: false, message: `${n}× ${def.name ?? def.id} perto de você.` };
  }
  if (cmd === 'online') return { ok: true, cache: false, ...onlineCount(srv) };
  if (cmd === 'ir_jogador' || cmd === 'puxar') {
    const tid = typeof msg.name === 'string' ? srv.byName.get(msg.name.trim().toLowerCase()) : null;
    const t = tid ? srv.playerOf(tid) : null;
    if (!t) return { ok: false, code: 'offline', reason: 'Jogador não está on-line neste servidor.' };
    if (t === p) return { ok: false, code: 'bad_request', reason: 'Esse é você.' };
    const [mover, to] = cmd === 'ir_jogador' ? [p, t] : [t, p];
    const x = to.char.x + 1, zz = to.char.z + 1;
    const destKey = srv.charZone.get(to.char.id);
    if (srv.charZone.get(mover.char.id) === destKey) {
      const mc = mover.char;
      mc.x = x; mc.z = zz; mover.dest = null; mover.path = null; mc.chase = null; mc.speed = 0; mc.vx = 0; mc.vz = 0;
      return { ok: true, cache: false, message: cmd === 'ir_jogador' ? `Você foi até ${t.char.name}.` : `${t.char.name} veio até você.`, char: p.zone.charView(p) };
    }
    if (mover === p) return { ok: true, cache: false, message: `Indo até ${t.char.name}.`, after: () => srv.moveToZone(p, destKey, x, zz) };
    srv.moveToZone(t, destKey, x, zz);
    return { ok: true, cache: false, message: `${t.char.name} veio até você.` };
  }
  return null;
}
