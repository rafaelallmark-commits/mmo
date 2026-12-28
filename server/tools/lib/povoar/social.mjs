// Vida social dos robôs, com moderação: a praça é o registro compartilhado do processo (quem está on-line,
// os grupos que eles formam entre si e o último que falou em cada mapa). Falas curtas e variadas no chat do
// mapa, raras (no máximo uma a cada vários minutos por robô e nunca duas de robôs em seguida no mesmo mapa),
// sem nome de ninguém; grupos de 2 ou 3 robôs do mesmo nível que caçam juntos por um tempo e se desfazem.

import { rota } from '../progressao/planos.mjs';

const sorteio = (a) => a[Math.floor(Math.random() * a.length)];
const entre = (a, b) => a + Math.random() * (b - a);
const MIN = 60_000;

// Falas por ocasião. Nada de nomes (nem de jogadores, nem de outros robôs), links ou pedidos.
const FALAS = {
  cidade: ['bom dia, gente', 'alguém sabe se o armeiro baixou o preço?', 'voltei pra reabastecer', 'essa praça é bonita de noite',
    'tônico tá caro hein', 'parada rápida e já volto pra estrada', 'quem mais tá subindo de nível hoje?', 'cidade cheia hoje'],
  caca: ['esses bichos não acabam', 'alguém mais caçando por aqui?', 'tá rendendo bem aqui', 'cuidado com o bando do lado de lá',
    'xp boa nesse canto', 'mais um pouco e subo', 'quase sem tônico', 'esse mapa é grande demais', 'achei um canto tranquilo pra caçar'],
  nivel: ['subi!', 'mais um nível', 'finalmente subi', 'opa, nível novo', 'agora vai'],
  missao: ['missão entregue', 'mais uma missão feita', 'essa missão deu trabalho', 'pronto, uma a menos'],
  grupo: ['bora junto', 'vamos nessa', 'eu puxo, vocês batem', 'boa!', 'valeu pelo grupo'],
  morte: ['ai, essa doeu', 'caí de bobeira', 'subestimei esse bicho', 'voltando pro posto...'],
};

export class Praca {
  constructor({ log = () => {} } = {}) {
    this.robos = new Map(); // nome (minúsculo) -> robô on-line
    this.ultimaFalaMapa = new Map(); // mapa -> { em, nome }
    this.ultimasFalas = []; // as últimas frases ditas por qualquer robô (não repete logo)
    this.grupos = new Map(); // id local -> { lider, membros: Set(nomes), ate, area }
    this.seq = 0;
    this.log = log;
  }

  entrou(r) { this.robos.set(r.nome.toLowerCase(), r); }
  saiu(r) {
    this.robos.delete(r.nome.toLowerCase());
    for (const g of this.grupos.values()) g.membros.delete(r.nome);
  }
  ehRobo(nome) { return typeof nome === 'string' && this.robos.has(nome.toLowerCase()); }

  // Pode falar? No máximo uma fala a cada 6–15 min por robô (o próprio robô guarda a hora da próxima),
  // nunca dois robôs seguidos no mesmo mapa em menos de 2 min, nada repetido entre as últimas 12.
  frase(r, ocasiao, mapa) {
    const agora = Date.now();
    if (agora < r.proximaFala) return null;
    const u = this.ultimaFalaMapa.get(mapa);
    if (u && agora - u.em < 2 * MIN) return null;
    const opcoes = (FALAS[ocasiao] ?? []).filter((f) => !this.ultimasFalas.includes(f));
    if (!opcoes.length) return null;
    const f = sorteio(opcoes);
    r.proximaFala = agora + entre(6, 15) * MIN;
    this.ultimaFalaMapa.set(mapa, { em: agora, nome: r.nome });
    this.ultimasFalas.push(f);
    if (this.ultimasFalas.length > 12) this.ultimasFalas.shift();
    return f;
  }

  // Na hora de mandar a frase (segundos depois da decisão): se o robô mudou de mapa, vale a vez do mapa novo,
  // que fica registrada; sem a vez lá, a frase é descartada.
  confirmarMapa(r, mapaDaDecisao, mapaAgora) {
    if (!mapaAgora) return false;
    if (mapaAgora === mapaDaDecisao) return true;
    const u = this.ultimaFalaMapa.get(mapaAgora);
    if (u && Date.now() - u.em < 2 * MIN) return false;
    this.ultimaFalaMapa.set(mapaAgora, { em: Date.now(), nome: r.nome });
    return true;
  }

  // ---------- caça sem fila (D231) ----------
  // Quantos outros robôs caçam na área, por monstro dela: 1 = um robô por monstro.
  lotacao(r, area) {
    let n = 0;
    for (const o of this.robos.values()) if (o !== r && o.area?.id === area.id && !o.tarefa) n++;
    return n / Math.max(1, area.count);
  }

  // Quantos outros robôs já batem neste monstro.
  batendo(r, monstro) {
    let n = 0;
    for (const o of this.robos.values()) if (o !== r && o.mapa === r.mapa && o.alvoId === monstro) n++;
    return n;
  }

  // ---------- grupos ----------
  grupoDe(nome) {
    for (const [id, g] of this.grupos) if (g.membros.has(nome)) return { id, ...g, g };
    return null;
  }

  // O robô `r` quer formar um grupo: escolhe 1 ou 2 robôs on-line no mesmo mapa, com até 2 níveis de
  // diferença, fora de grupo, livres (sem cidade, prova nem tutorial) e a até 60 m. Devolve os nomes.
  parceiros(r) {
    const eu = r.entidade();
    if (!eu) return [];
    // o líder caça no mapa da área dele (mapaDoGrupo, fixo enquanto o grupo durar); se ela está em outro mapa, cada
    // convidado precisa ter rota até lá pelo próprio nível, senão ficaria para trás logo no começo
    const destino = r.area?.mapId ?? r.mapa;
    const alcanca = (o) => destino === o.mapa || !!rota(o.adj, o.mapa, destino, o.nivel);
    const livres = [...this.robos.values()].filter((o) => o !== r && o.mapa === r.mapa && o.livreParaGrupo() && !this.grupoDe(o.nome)
      && Math.abs(o.nivel - r.nivel) <= 2 && alcanca(o) && o.entidade() && Math.hypot(o.entidade().x - eu.x, o.entidade().z - eu.z) <= 60);
    livres.sort(() => Math.random() - 0.5);
    return livres.slice(0, Math.random() < 0.5 ? 1 : 2);
  }

  abrirGrupo(lider, convidados) {
    const id = `g${++this.seq}`;
    this.grupos.set(id, { lider: lider.nome, mapa: lider.area?.mapId ?? lider.mapa, membros: new Set([lider.nome]), convidados: new Set(convidados.map((c) => c.nome)), desde: Date.now(), ate: Date.now() + entre(12, 30) * MIN });
    return id;
  }

  // Convite recebido: aceita se vem de um robô que montou o grupo com este (e ele está livre); de outros,
  // deixa vencer (os robôs não seguem ordens de ninguém).
  aceitarConvite(r, de) {
    for (const g of this.grupos.values()) {
      if (g.lider === de && g.convidados.has(r.nome) && r.livreParaGrupo()) {
        g.convidados.delete(r.nome);
        g.membros.add(r.nome);
        return true;
      }
    }
    return false;
  }

  lider(r) {
    const g = this.grupoDe(r.nome);
    if (!g || g.lider === r.nome) return null;
    return this.robos.get(g.lider.toLowerCase()) ?? null;
  }

  // Mapa onde o grupo caça, para o líder (null: não lidera nenhum grupo): o da área dele quando chamou os colegas.
  mapaDoGrupo(r) {
    const g = this.grupoDe(r.nome);
    return g && g.lider === r.nome ? g.mapa : null;
  }

  // grupo que já passou do tempo (ou ficou só com um): todos saem
  vencido(r) {
    const g = this.grupoDe(r.nome);
    if (!g) return false;
    return Date.now() > g.ate || (g.membros.size < 2 && g.convidados.size === 0) || !this.robos.has(g.lider.toLowerCase());
  }

  sair(r) {
    const g = this.grupoDe(r.nome);
    if (!g) return;
    g.g.membros.delete(r.nome);
    if (g.lider === r.nome) g.g.ate = 0; // o líder saiu: o grupo acaba
    if (!g.g.membros.size) this.grupos.delete(g.id);
  }
}

export { FALAS, entre, MIN };
