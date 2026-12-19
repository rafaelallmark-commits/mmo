// Onde fica o próximo passo de uma missão ativa (D196): o minimapa e o mapa grande (M) do cliente marcam
// esse ponto com uma estrela e traçam a rota até ele. Só leitura dos dados (data/maps.json e a missão):
// nada muda na regra das missões. Devolve { map, x, z, label } ou null (objetivo sem lugar: nível, pontos...).

function pointsIn(maps, mapId, pick) {
  const m = maps[mapId];
  return m ? pick(m) : null;
}

// Candidatos { map, x, z, label } para um objetivo ainda não cumprido.
function candidates(data, quests, char, q, o) {
  const maps = data.maps ?? {};
  const out = [];
  const add = (map, x, z, label) => { if (map && Number.isFinite(x) && Number.isFinite(z)) out.push({ map, x, z, label }); };
  const npcAt = (ref) => {
    const ids = (Array.isArray(ref) ? ref : [ref]).map((r) => (r === '@master' ? `master_${char.classId}` : r));
    const where = quests.npcMapFor(char, q, ref);
    for (const mapId of Object.keys(maps)) {
      for (const n of maps[mapId]?.npcs ?? []) if (ids.includes(n.id)) {
        if (!where.length || where.includes(mapId)) add(mapId, n.x, n.z, String(n.name ?? '').split(',')[0]);
      }
    }
  };
  switch (o.type) {
    case 'talk': npcAt(o.npc); break;
    case 'kill': case 'questDrop': case 'collect': {
      const mon = o.monster ?? o.drop?.monster;
      if (!mon) break;
      for (const [mapId, m] of Object.entries(maps)) {
        if (m?.instanced) continue;
        for (const sp of m?.spawns ?? []) if (sp.monster === mon) add(mapId, sp.x, sp.z, data.monsters?.[mon]?.name ?? 'Caça');
      }
      break;
    }
    case 'interact':
      for (const [mapId, m] of Object.entries(maps)) for (const ob of m?.objects ?? []) if ((o.objects ?? []).includes(ob.id)) add(mapId, ob.x, ob.z, ob.name);
      break;
    case 'enterMap':
      for (const [mapId, m] of Object.entries(maps)) for (const p of m?.portals ?? []) if (p.to === o.map) add(mapId, p.x, p.z, maps[o.map]?.name ?? o.map);
      break;
    case 'escort': case 'defend': {
      const key = o.type === 'escort' ? 'escort' : 'defense';
      for (const [mapId, m] of Object.entries(maps)) for (const ob of m?.objects ?? []) if (ob[key] === o[key]) add(mapId, ob.x, ob.z, ob.name);
      break;
    }
    case 'rescue': {
      const who = pointsIn(maps, char.mapId, (m) => m.rescue?.people?.[o.who]);
      if (who) add(char.mapId, who.x, who.z, who.name);
      break;
    }
    case 'arrive': case 'bell': {
      const gp = pointsIn(maps, char.mapId, (m) => m.guardPost);
      if (gp) add(char.mapId, gp.x, gp.z, gp.name);
      break;
    }
    default: break;
  }
  return out;
}

// O ponto da missão: com tudo pronto, quem recebe a entrega; senão o primeiro objetivo não cumprido que tem lugar.
// Entre vários lugares, o do mapa onde o personagem está e, nele, o mais perto.
export function questGoal(data, quests, char, q, st, objectives) {
  if (st.state !== 'active') return null;
  let list = [];
  if (objectives.every((o) => o.done)) {
    const fake = { type: 'talk', npc: q.turnIn };
    list = candidates(data, quests, char, q, fake);
    if (list.length) list = list.map((c) => ({ ...c, label: `Entregar: ${c.label}` }));
  } else {
    for (let i = 0; i < q.objectives.length && !list.length; i++) {
      if (objectives[i].done) continue;
      list = candidates(data, quests, char, q, q.objectives[i]);
    }
  }
  if (!list.length) return null;
  const here = list.filter((c) => c.map === char.mapId);
  const pool = here.length ? here : list;
  const d = (c) => (c.x - (char.x ?? 0)) ** 2 + (c.z - (char.z ?? 0)) ** 2;
  return pool.reduce((a, b) => (here.length && d(b) < d(a) ? b : a));
}
