// Capital e viagem rápida (D195). Pedrâmbar é a capital: concentra serviços e o "Portal da Capital", NPC
// (papel 'traveler') que leva a qualquer mapa aberto cujo nível de entrada o personagem já tem — o mesmo
// nível que os portais pedem — e à outra cidade. O Vau tem uma barqueira igual, que leva de volta à capital.
// Tudo conferido aqui no servidor: perto do NPC, de pé, nível, ouro e mapa aberto.

// Mapa capital (o primeiro marcado com "capital": true; Pedrâmbar se ninguém marcar).
export function capitalMapId(data) {
  return Object.entries(data.maps).find(([, m]) => m.capital)?.[0] ?? 'pedrambar';
}

// Nível para chegar a um mapa: o maior minLevel entre os portais que levam a ele (o portal de ida; os de volta
// pedem nível 1). Sem portal nenhum (calabouço, arena): não entra na viagem.
function entryLevel(data, mapId) {
  let lvl = -Infinity;
  for (const m of Object.values(data.maps)) {
    for (const pt of m.portals ?? []) if (pt.to === mapId) lvl = Math.max(lvl, pt.minLevel || 1);
  }
  return lvl;
}

// Destinos de viagem a partir de um NPC viajante: mapas abertos (não instanciados), menos o atual.
export function travelDestinations(data, char, fromMapId, npc, isOpen = () => true) {
  const per = npc?.travel?.goldPerLevel ?? 2;
  const capital = capitalMapId(data);
  const out = [];
  for (const [id, m] of Object.entries(data.maps)) {
    if (id === fromMapId || m.instanced || !m.implementedIn || !(m.spawns || m.city) || !m.guardPost) continue;
    const minLevel = entryLevel(data, id);
    if (!Number.isFinite(minLevel) || !isOpen(id)) continue;
    // cidades são de graça; mapas de caça custam pouco (2 de ouro por nível de entrada)
    const cost = m.city ? 0 : per * minLevel;
    const masters = (m.npcs ?? []).filter((n) => n.role === 'master').map((n) => ({ name: n.name, classId: n.classId }));
    out.push({
      mapId: id, name: m.title ?? m.name, minLevel, cost, city: !!m.city, capital: id === capital,
      levelRange: m.levelRange ?? null, ok: char.level >= minLevel, masters: m.city ? masters : undefined,
    });
  }
  // capital primeiro, depois a outra cidade, depois os mapas de caça por nível
  return out.sort((a, b) => (b.capital - a.capital) || (b.city - a.city) || (a.minLevel - b.minLevel) || a.name.localeCompare(b.name));
}

// Pedido de viagem: { npc, to }. Devolve a resposta do servidor (com 'after' que faz a troca de zona).
export function handleTravel(server, p, msg) {
  const n = p.zone.npcNear(p, msg?.npc);
  if (!n) return { ok: false, code: 'too_far', reason: 'Chegue mais perto do viajante.' };
  if (n.role !== 'traveler') return { ok: false, code: 'bad_npc', reason: 'Este NPC não faz viagens.' };
  const c = p.char;
  if (c.dead) return { ok: false, code: 'dead', reason: 'Você está caído.' };
  if (typeof msg.to !== 'string') return { ok: false, code: 'bad_request', reason: 'Destino inválido.' };
  const isOpen = (id) => server.zones.has(id) || !!server.world;
  const dest = travelDestinations(server.data, c, p.zone.mapId, n, isOpen).find((d) => d.mapId === msg.to);
  if (!dest) return { ok: false, code: 'bad_map', reason: 'Destino fora da rota da viagem.' };
  if (!dest.ok) return { ok: false, code: 'level', reason: `Nível ${dest.minLevel} exigido para ${dest.name}. Seu nível atual é ${c.level}.` };
  if (c.gold < dest.cost) return { ok: false, code: 'no_gold', reason: `Ouro insuficiente: a viagem custa ${dest.cost}, você tem ${c.gold}.` };
  const gp = server.data.maps[dest.mapId].guardPost;
  if (!server.zones.has(dest.mapId)) {
    if (!(server.world && server.openMap(dest.mapId))) return { ok: false, code: 'closed', reason: 'Esta área ainda não está aberta.' };
    const r = server.remoteMove(p, dest.mapId, gp.x, gp.z);
    if (r.ok) c.gold -= dest.cost;
    return r;
  }
  c.gold -= dest.cost;
  return { ok: true, to: dest.mapId, cost: dest.cost, cache: false, after: () => server.moveToZone(p, dest.mapId, gp.x, gp.z) };
}
