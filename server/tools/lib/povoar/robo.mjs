// Robô jogador do povoador (tools/povoar.mjs): entra pela rede como um jogador comum (conta com senha,
// personagem, X-Forwarded-For próprio) e joga sozinho, sem nenhum poder de mestre. As DECISÕES de combate,
// saque, equipamento e economia são as do robô da simulação de progressão (tools/lib/progressao/bot.mjs e
// planos.mjs): os métodos que só leem o estado vêm emprestados do BotProgressao; os que agem foram refeitos
// aqui de forma assíncrona, falando o protocolo de verdade por WebSocket. Onde o robô da simulação usa um
// atalho de mestre (teleporte entre mapas, missões dadas como feitas antes da prova), este anda: vai até o
// portal da rota e passa por ele, fala com os NPCs, aceita, cumpre e entrega as missões.
import { performance } from 'node:perf_hooks';
import { BotProgressao, PADROES } from '../progressao/bot.mjs';
import { criarPiloto } from '../provas/piloto.mjs';
import { inShape, BODY } from '../../../src/mechanics.js';
import {
  FAIXAS, kitPadrao, planoAtributos, prioridadeHabilidades, valorItem,
  rota, cidadeDaClasse, escolherArea, kitDaFaixa,
} from '../progressao/planos.mjs';
import { Conexao } from './conexao.mjs';
import { proximoPasso } from './missoes.mjs';
import { entre, MIN } from './social.mjs';

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const dist = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const sorteio = (a) => a[Math.floor(Math.random() * a.length)];
// erro que faz o robô parar de tentar (conta de outra pessoa, nenhum nome livre)
const desistir = (msg) => Object.assign(new Error(msg), { desistir: true });

const CONJURADORES = new Set(['emberweaver', 'veilsinger']);
const POCOES_VIDA = ['potion_hp_m', 'potion_hp_s'];
const POCOES_MANA = ['potion_mp_m', 'potion_mp_s'];
const AVISOS_DA_PROVA = new Set(['rock', 'steam']);
const MARGEM_DENTRO = BODY + 0.5;
const SAQUE_VALIDADE_MS = 30 * 60_000;
const AJUDANTES = 2;           // quantos robôs batem no mesmo monstro normal (o servidor divide XP, saque e missão)
const AJUDANTES_ELITE = 5;
const AREA_CHEIA = 1.25;       // robôs por monstro: acima disso a caça de missão espera e ele caça em outro lugar
const INTERVALO_CONVITE_MS = 10_500; // o servidor recusa (too_fast) um convite a menos de 10 s do anterior

// Métodos do robô da simulação que só leem o estado (visão, ficha, planos): emprestados como estão.
const EMPRESTADOS = ['monstros', 'atacantes', 'alvoVivo', 'mpPct', 'bolsa', 'montarOrdemCombate', 'alcance', 'atingidos',
  'alvoDaHabilidade', 'alvoDaHabilidadeBruto', 'serveParaMim', 'melhorPossuido', 'temPocao', 'proximaHabilidade',
  'faixaAtual', 'faltandoDaFaixa', 'precoEquip', 'preco', 'usavelAgora', 'alvosPocoes', 'custoPocoes', 'reservaPocoes',
  'joiasFaltando', 'pontoSeguro', 'pontoDeEspera', 'areasEvitadas', 'registrarPerigo', 'conferirKit', 'querIrPorEquipamento'];

export class Robo {
  // ctx: { data, adj, areas, mundo (MapaDoMundo), praca (Praca), url, senha, escala, log }
  constructor(i, nome, classe, ctx) {
    this.i = i;
    this.nome = nome;
    this.nomeBase = nome;
    this.conta = `robo_${nome.toLowerCase()}`;
    this.ctx = ctx;
    this.data = ctx.data;
    this.escala = ctx.escala ?? 1;
    this.op = { ...PADROES };
    this.adj = ctx.adj;
    this.areas = ctx.areas;
    this.mundoDados = ctx.mundo;
    this.definirClasse(classe);
    this.pickupRange = this.data.formulas.movement.pickupRange;
    this.tolerancia = this.data.formulas.movement.rangeTolerance;
    this.t0 = performance.now();
    this.proximaFala = Date.now() + entre(3, 12) * MIN;
    this.proximoGrupo = Date.now() + entre(10, 40) * MIN;
    this.proximoDescanso = Date.now() + entre(30, 90) * MIN;
    this.semGrupoAte = 0;
    this.zerarEstado();
  }

  // planos da classe (atributos, habilidades, kit, cidade e ordem de combate)
  definirClasse(classe) {
    this.classId = classe;
    this.cls = this.data.classes[classe];
    this.plano = planoAtributos(classe, this.data);
    this.prioridade = prioridadeHabilidades(classe, this.data);
    this.kit = kitPadrao(classe, this.data);
    this.cidade = cidadeDaClasse(classe, this.data);
    this.conjurador = CONJURADORES.has(classe);
    this.distancia = this.data.items[`${this.kit.arma}_t1`].range > 5;
    this.ordemCombate = this.montarOrdemCombate();
  }

  // relógio do jogo (ms): o tempo real vezes a escala do servidor (--time-scale; POVOAR_ESCALA)
  get now() { return (performance.now() - this.t0) * this.escala; }
  get nivel() { return this.level; }
  get mapaAtual() { return this.mapa; }

  zerarEstado() {
    this.char = null; this.charEmReal = 0; this.eid = null; this.level = 1; this.mapa = null; this.instancia = null;
    this.niveis = new Map(); this.faixas = {}; this.kitVerificado = new Set();
    this.esperaAte = 0; this.alvoId = null; this.alvoDesde = 0; this.alvoVidaInicio = 0; this.evitarAlvo = new Map();
    this.andando = null; this.descansando = false; this.descansoDesde = 0; this.fuga = null;
    this.cd = {}; this.buffAte = {}; this.potPronto = 0; this.gcdAte = 0; this.conjurando = null;
    this.ultimaIdaEquip = -1e9; this.saque = new Map(); this.falhasSaque = new Map();
    this.area = null; this.areaEm = 0; this.passeio = null; this.reavaliarArea = true; this.ajuste = 0; this.ajusteAte = 0; this.evitarArea = new Map();
    this.tarefa = null; this.pendenteNivel = true; this.morto = false; this.morteEm = 0; this.ultimoAbate = 0;
    this.avisos = new Map(); this.esquiva = null; this.avisosProva = []; this.provaEstado = null; this.piloto = null;
    this.ultimoGolpe = -1e9; this.tentativasProva = 0; this.mecanicas = { avisos: 0, dentro: 0, esquivas: 0, esperas: 0, golpes: {}, efeitos: {} };
    this.diario = { active: [], available: [], done: [] }; this.diarioEmReal = 0;
    this.feitos = new Set(); this.falhas = new Map(); this.bloqueios = new Map(); this.desistidas = new Set();
    this.acaoMissao = null; this.cacaMissao = null; this.canal = null; this.guarda = null;
    this.party = null; this.convitesPendentes = [];
    this.paradoDesde = 0; this.ultimaPos = null; this.erros = 0;
  }

  log(...a) { this.ctx.log(`${this.nome} [${this.classId} nv${this.level}${this.mapa ? ' ' + this.mapa : ''}]`, ...a); }

  // ---------- métricas mínimas (alvosPocoes lê o gasto de tônicos do nível) ----------
  met(L = this.level) {
    let m = this.niveis.get(L);
    if (!m) { m = { pocoesVida: 0, pocoesMana: 0, fugas: 0, mortes: 0 }; this.niveis.set(L, m); }
    return m;
  }

  // ---------- conexão e entrada ----------
  async pedir(t, payload) {
    const r = this.cx ? await this.cx.pedir(t, payload) : { ok: false, code: 'desconectado' };
    if (!r.ok && this.ctx.detalhe && t !== 'register') {
      const k = `${t}:${r.code}`;
      this.recusas ??= new Map();
      if (Date.now() - (this.recusas.get(k) ?? 0) > 15_000) { this.recusas.set(k, Date.now()); this.log(`recusado ${t} (${r.code}): ${r.reason ?? ''}`); }
    }
    return r;
  }

  async conectar() {
    this.cx?.fechar();
    this.cx = new Conexao({ url: this.ctx.url, ip: `10.88.${Math.floor(this.i / 250)}.${(this.i % 250) + 1}`, rotulo: `r${this.i}` });
    this.cx.aoEvento = (m) => { try { this.evento(m); } catch (e) { this.falhou('evento', e); } };
    this.cx.aoCombate = (m) => { if (m.src === this.eid) this.ultimoGolpe = this.now; };
    await this.cx.abrir();
  }

  // Conta e senha. A conta criada por uma versão antiga com a senha padrão (pública) é apagada e criada de novo
  // com a senha do POVOAR_SENHA: com a senha pública qualquer um entraria nela (o robô recomeça do nível 1).
  // Uma conta robo_* que não aceita nenhuma das duas (criada por outra pessoa) faz o robô desistir, com aviso.
  async autenticar() {
    const senha = this.ctx.senha;
    await this.pedir('register', { account: this.conta, password: senha }); // já existe: segue para o login
    let l = await this.pedir('login', { account: this.conta, password: senha, delta: true });
    if (!l.ok && l.code === 'bad_login' && this.ctx.senhaAntiga) {
      const v = await this.pedir('login', { account: this.conta, password: this.ctx.senhaAntiga, delta: true });
      if (v.ok) {
        const d = await this.pedir('delete_account', { password: this.ctx.senhaAntiga });
        if (!d.ok) throw new Error(`apagar a conta com a senha pública: ${d.reason ?? d.code}`);
        this.log('conta com a senha pública apagada; criada de novo com a senha do POVOAR_SENHA');
        await sleep(1500);
        await this.conectar();
        await this.pedir('register', { account: this.conta, password: senha });
        l = await this.pedir('login', { account: this.conta, password: senha, delta: true });
      }
    }
    if (!l.ok && l.code === 'bad_login') {
      this.senhaRecusada = (this.senhaRecusada ?? 0) + 1;
      if (this.senhaRecusada >= 3) throw desistir(`a conta ${this.conta} não aceita a senha dos robôs (foi criada por outra pessoa?)`);
    }
    if (!l.ok) throw new Error(`login: ${l.reason ?? l.code}`);
    this.senhaRecusada = 0;
    return l;
  }

  // Personagem: o desta conta ou um novo. Se o nome do robô já é de outra pessoa, tenta variações dele; sem
  // nenhuma livre, o robô desiste (com uma linha no registro) em vez de tentar de novo para sempre.
  async personagem(l) {
    const chars = l.chars ?? [];
    let ch = chars.find((c) => c.name === this.nome) ?? chars[0];
    if (ch) return ch;
    const base = this.nomeBase;
    const variacoes = [base, ...['a', 'o', 'e', 'i', 'u', 'y', 'ah', 'el'].filter((s) => !base.toLowerCase().endsWith(s)).map((s) => (base + s).slice(0, 16))];
    for (const nome of variacoes) {
      const c = await this.pedir('create_char', { name: nome, classId: this.classId });
      if (c.ok) {
        if (nome !== base) this.log(`o nome ${base} já é de outra pessoa: o robô se chama ${nome}`);
        return c.char;
      }
      if (c.code !== 'name_taken' && c.code !== 'bad_name') throw new Error(`criar personagem: ${c.reason ?? c.code}`);
    }
    throw desistir(`nenhum nome livre para o robô ${base} (${variacoes.join(', ')} já usados)`);
  }

  async entrar() {
    this.zerarEstado();
    await this.conectar();
    const l = await this.autenticar();
    const ch = await this.personagem(l);
    this.nome = ch.name;
    if (ch.classId && ch.classId !== this.classId && this.data.classes[ch.classId]) this.definirClasse(ch.classId); // personagem antigo de outra classe
    const e = await this.pedir('enter', { charId: ch.id });
    if (!e.ok) throw new Error(`entrar: ${e.reason ?? e.code}`);
    this.recebeChar(e.char);
    this.level = e.char.level;
    this.eid = e.char.eid; this.mapa = e.char.mapId; this.instancia = e.char.instance ?? null;
    if (e.journal) this.diario = e.journal;
    this.diarioEmReal = Date.now();
    this.saque = new Map((e.loot ?? []).filter((x) => this.querSaque(x)).map((x) => [x.id, { ...x, visto: this.now }]));
    this.ctx.praca.entrou(this);
    this.log(`entrou (${this.char.gold} de ouro)`);
  }

  async viver() {
    for (;;) {
      try {
        await this.entrar();
        this.erros = 0;
        while (this.cx.aberta) {
          try {
            await this.pensar();
            this.erros = 0;
          } catch (e) {
            this.falhou('pensar', e);
            if (++this.erros > 20) break; // algo preso: reconecta do zero
          }
          await sleep(220 + Math.random() * 120);
        }
      } catch (e) {
        if (e?.desistir) {
          this.ctx.praca.saiu(this);
          this.cx?.fechar();
          this.log(`desistiu: ${e.message}. Este robô fica fora até o povoador reiniciar.`);
          return;
        }
        this.falhou('conexão', e);
      }
      this.ctx.praca.saiu(this);
      this.cx?.fechar();
      await sleep(10_000 + Math.random() * 10_000);
    }
  }

  detalhe(...a) { if (this.ctx.detalhe) this.log(...a); }

  falhou(onde, e) {
    const agora = Date.now();
    if (agora - (this.ultimoErroLog ?? 0) < 30_000) return; // no máximo um registro a cada 30 s por robô
    this.ultimoErroLog = agora;
    this.log(`erro (${onde}): ${e?.message ?? e}`);
  }

  // ---------- ficha ----------
  recebeChar(ch) {
    if (!ch) return;
    this.char = ch;
    this.charEmReal = Date.now();
    for (const [sid, ms] of Object.entries(ch.cooldowns || {})) if (this.conjurando?.skill !== sid) this.cd[sid] = this.now + ms;
    if (ch.level > this.level) this.subiuNivel(ch.level);
  }

  async atualizarChar() {
    const r = await this.pedir('char');
    if (r.ok) this.recebeChar(r.char);
  }

  subiuNivel(L) {
    if (L <= this.level) return;
    const de = this.level;
    this.level = L;
    this.pendenteNivel = true;
    this.reavaliarArea = true;
    this.ajuste = Math.min(0, this.ajuste + 1);
    if (this.eid) {
      this.log(`subiu do nível ${de} para o ${L}`);
      if (Math.random() < 0.35) this.falar('nivel');
    }
  }

  // ---------- eventos ----------
  evento(m) {
    switch (m.t) {
      case 'xp':
        this.ultimoAbate = this.now;
        this.pausaAte = this.now + this.op.pausaAposAbateMs;
        if (m.level > this.level) this.subiuNivel(m.level);
        break;
      case 'char': this.recebeChar(m.char); break;
      case 'level_up': if (m.eid === this.eid && m.level > this.level) this.subiuNivel(m.level); break;
      case 'loot': if (this.querSaque(m.loot)) this.saque.set(m.loot.id, { ...m.loot, visto: this.now }); break;
      case 'zone': {
        const antes = this.mapa;
        this.mapa = m.mapId; this.instancia = m.instance ?? null;
        this.recebeChar(m.char);
        this.saque = new Map((m.loot || []).filter((l) => this.querSaque(l)).map((l) => [l.id, { ...l, visto: this.now }]));
        this.alvoId = null; this.andando = null; this.descansando = false; this.fuga = null; this.conjurando = null; this.canal = null;
        this.avisos.clear(); this.esperaAte = this.now + 800 * this.escala;
        if (antes !== m.mapId) this.log(`mudou de mapa: ${antes} -> ${m.mapId}${m.instance ? ' (instância)' : ''}`);
        break;
      }
      case 'player_dead':
        if (m.eid === this.eid && !this.morto) {
          this.morto = true; this.morteEm = this.now; this.met().mortes++;
          this.registrarPerigo(3);
          const eu = this.entidade();
          if (eu) this.esquecerSaquePerto(eu, 25);
          if (this.guarda) this.guarda.falhou = true;
          if (Math.random() < 0.2) this.falar('morte', 'zone', 6000);
        }
        break;
      case 'respawn': if (m.eid === this.eid) this.morto = false; break;
      case 'warn':
        if (AVISOS_DA_PROVA.has(m.kind) && m.src == null && m.id == null) {
          this.avisosProva.push({ x: m.x, z: m.z, radius: m.radius, ate: this.now + m.ms + 150, kind: m.kind });
          break;
        }
        this.avisos.set(m.id ?? `w${this.now}`, { ...m, visto: this.now, ate: this.now + m.ms, contado: false });
        break;
      case 'warn_cancel': this.avisos.delete(m.id); break;
      case 'cast_end': {
        const s = this.data.skills[m.skill];
        if (m.ok) {
          this.cd[m.skill] = this.now + (m.cooldownMs ?? s?.cooldownMs ?? 0);
          if (s?.effect.durationMs) this.buffAte[m.skill] = this.now + s.effect.durationMs;
        } else this.cd[m.skill] = this.now + 1500;
        if (this.conjurando?.skill === m.skill) this.conjurando = null;
        break;
      }
      case 'channel_end':
        if (this.canal) {
          if (m.ok && this.canal.chave) this.feitos.add(this.canal.chave);
          this.canal = null;
        }
        break;
      case 'trial':
        if (m.char) this.recebeChar(m.char);
        if (m.state === 'started') { this.provaEstado = { iniciada: m, status: null }; this.avisosProva = []; this.log('começou a prova de classe'); }
        if (m.state === 'status' && this.provaEstado) this.provaEstado.status = m;
        if (m.state === 'success' || m.state === 'failed') {
          this.provaEstado = null;
          this.log(`prova de classe: ${m.state === 'success' ? 'venceu' : 'perdeu'}`);
          this.pendenteNivel = true;
          this.diarioEmReal = 0;
        }
        break;
      case 'quest_update':
        for (const v of m.quests ?? []) {
          const lista = this.diario.active ?? (this.diario.active = []);
          const i = lista.findIndex((q) => q.id === v.id);
          if (v.state === 'active') { if (i >= 0) lista[i] = v; else lista.push(v); } else if (i >= 0) lista.splice(i, 1);
        }
        break;
      case 'party_invite':
        if (this.ctx.praca.aceitarConvite(this, m.from)) {
          this.proximoGrupo = Date.now() + entre(25, 60) * MIN;
          this.pedir('party_accept', { from: m.fromId }).then((r) => { if (r.ok) this.log('entrou no grupo de um colega'); else this.ctx.praca.sair(this); });
        }
        break;
      case 'party':
        this.party = m.party ?? null;
        // grupo que ficou de uma sessão anterior (o povoador reiniciou): sai dele
        if (this.party && !this.ctx.praca.grupoDe(this.nome)) { this.party = null; this.pedir('party_leave').catch(() => {}); }
        break;
      case 'kicked': this.log(`desconectado pelo servidor: ${m.reason}`); break;
      default: break;
    }
  }

  // ---------- laço de decisão ----------
  async pensar() {
    const mundo = this.cx.ents;
    const eu = mundo.get(this.eid);
    if (!eu || !this.char) return;
    if (this.esperaAte > this.now) return;
    if (!this.ultimaPos || dist(eu, this.ultimaPos) > 0.3) { this.ultimaPos = { x: eu.x, z: eu.z }; this.paradoDesde = this.now; }
    if (this.ctx.detalhe && Date.now() - (this.estadoEm ?? 0) > 60_000) {
      this.estadoEm = Date.now();
      this.log(`estado: (${Math.round(eu.x)},${Math.round(eu.z)}) vida ${eu.hp}/${eu.mhp} ouro ${this.char.gold} missão ${this.acaoMissao ? `${this.acaoMissao.tipo}:${this.acaoMissao.chave}` : '-'} caça ${this.cacaMissao?.monster ?? '-'} área ${this.area?.monster ?? '-'}@${this.area?.mapId ?? '-'} tarefa ${this.tarefa?.motivo ?? '-'} andando ${this.andando?.motivo ?? '-'} alvo ${this.alvoId ?? '-'} bloqueios ${[...this.bloqueios.keys()].join(',') || '-'}`);
    }
    if (eu.dead || this.morto) return this.tratarMorte();
    if (await this.esquivar(eu, mundo)) return;
    if (this.conjurando) {
      if (this.now <= this.conjurando.ate) {
        if (eu.hp / eu.mhp < 0.3 && this.now >= this.potPronto) await this.usarPocao(POCOES_VIDA, eu.mhp - eu.hp, true);
        return;
      }
      this.conjurando = null;
    }
    if (this.instancia) { if (this.provaEstado) this.lutarNaProva(eu, mundo); return; }
    if (this.canal) { if (this.now < this.canal.ate) return; this.canal = null; }
    if (this.pendenteNivel) await this.gerenciarPersonagem();
    if (Date.now() - this.charEmReal >= 2500) await this.atualizarChar();
    if (Date.now() - this.diarioEmReal >= 60_000) await this.atualizarDiario();
    if (this.ajuste < 0 && this.now > this.ajusteAte) { this.ajuste++; this.ajusteAte = this.now + 20 * 60_000; this.reavaliarArea = true; }
    const atac = this.atacantesComGuarda(mundo);
    await this.sobreviver(eu, atac);
    await this.retirarSePreso(eu, atac);
    if (this.fuga) return this.fugir(eu, atac, mundo);
    if (atac.length || this.alvoVivo(mundo)) return this.lutar(eu, atac, mundo);
    if (this.tutorialAtivo() && await this.tutorial(eu, mundo)) return;
    if (await this.social(eu, mundo)) return;
    if (this.guarda) return this.guardar(eu, mundo);
    if (this.tarefa || this.planejarCidade()) {
      if (!this.tarefa.recolheu && this.mapa !== this.cidade.mapId) {
        if (await this.coletar(eu, mundo)) return;
        this.tarefa.recolheu = true;
      }
      return this.executarTarefa(eu);
    }
    if (await this.recuperar(eu, mundo)) return;
    if (await this.coletar(eu, mundo)) return;
    if (await this.missoes(eu, mundo)) return;
    if (await this.planejarArea(eu)) return;
    await this.cacar(eu, mundo);
  }

  // ---------- golpes avisados (port de bot.mjs: esquivar) ----------
  async esquivar(eu, mundo) {
    for (const [id, a] of this.avisos) if (this.now > a.ate + 300) this.avisos.delete(id);
    if (!this.avisos.size) { this.esquiva = null; return false; }
    const ativos = [...this.avisos.values()].filter((a) => this.now >= a.visto + this.op.reacaoAvisoMs && this.now <= a.ate + 100);
    if (!ativos.length) return false;
    const atac = this.atacantes(mundo);
    const dentro = ativos.filter((a) => inShape(a, eu.x, eu.z, MARGEM_DENTRO));
    if (dentro.length) {
      await this.sobreviver(eu, atac);
      if (this.esquiva && this.andando?.motivo === 'esquiva' && !ativos.some((a) => inShape(a, this.esquiva.x, this.esquiva.z, MARGEM_DENTRO))) return true;
      const p = this.pontoSeguro(eu, ativos, mundo);
      if (!p) return false;
      if (!await this.moverPara(p.x, p.z, 'esquiva')) return false;
      this.esquiva = { x: p.x, z: p.z };
      return true;
    }
    this.esquiva = null;
    const alvo = (this.alvoId && mundo.get(this.alvoId)) || atac[0] || null;
    const armaR = this.char?.stats?.range ?? 2.5;
    const destinos = [];
    if (alvo && dist(eu, alvo) > armaR - 0.2) {
      const d = dist(eu, alvo) || 1;
      const k = Math.max(0, d - (armaR - 0.4)) / d;
      for (let t = 0.25; t <= 1.0001; t += 0.25) destinos.push({ x: eu.x + (alvo.x - eu.x) * k * t, z: eu.z + (alvo.z - eu.z) * k * t });
    }
    if (this.andando) destinos.push({ x: this.andando.x, z: this.andando.z });
    if (!destinos.some((q) => ativos.some((a) => inShape(a, q.x, q.z, MARGEM_DENTRO)))) return false;
    if (this.andando || eu.tgt) { await this.pedir('stop'); this.andando = null; }
    await this.sobreviver(eu, atac);
    return true;
  }

  // atacantes do robô e, defendendo ou escoltando, também os de quem ele protege
  atacantesComGuarda(mundo) {
    const out = this.atacantes(mundo);
    // (o alvo dos monstros que miram uma escolta não vai no snapshot: vale quem está correndo perto dela)
    const prot = this.guarda?.eid ? mundo.get(this.guarda.eid) : null;
    if (prot) for (const e of mundo.values()) if (e.k === 'm' && e.hp > 0 && (e.tgt === prot.id || (e.st === 'chase' && dist(e, prot) < 14)) && !out.includes(e)) out.push(e);
    // tutorial: os bichos que cercam Caio
    if (this.caioEid) {
      const caio = mundo.get(this.caioEid);
      if (caio) for (const e of mundo.values()) if (e.k === 'm' && e.hp > 0 && (e.tgt === this.caioEid || dist(e, caio) < 7) && !out.includes(e)) out.push(e);
    }
    return out;
  }

  // ---------- sobrevivência ----------
  async sobreviver(eu, atac) {
    const vida = eu.hp / eu.mhp;
    const emCombate = atac.length > 0;
    if (this.now >= this.potPronto) {
      let bebeu = false;
      const cercado = atac.length >= 3;
      const limiarVida = cercado ? 0.65 : atac.length === 2 ? 0.5 : this.op.pocaoVidaPct;
      if (vida < limiarVida && (emCombate || vida < 0.25)) bebeu = await this.usarPocao(POCOES_VIDA, eu.mhp - eu.hp, cercado);
      const mp = this.mpPct();
      if (!bebeu && emCombate && ((this.conjurador && mp < 0.2) || (!this.conjurador && mp < 0.12 && this.bolsa(POCOES_MANA) > 3))) {
        await this.usarPocao(POCOES_MANA, this.char.stats.maxMp - this.char.mp);
      }
    }
    // fuga: sem tônico e com a vida acabando, corre para o posto de guarda do mapa (e volta depois)
    if (vida < this.op.fugaVidaPct + 0.05 && emCombate && !this.fuga && !this.temPocao(POCOES_VIDA)) {
      const gp = this.data.maps[this.mapa]?.guardPost;
      if (gp && await this.moverPara(gp.x, gp.z, 'fuga')) {
        this.fuga = { desde: this.now };
        this.met().fugas++;
        this.esquecerSaquePerto(eu, 25); // o saque daqui fica: voltar para buscá-lo é cair no mesmo bando
        this.registrarPerigo(1);
        this.log(`fugindo com ${Math.round(vida * 100)}% de vida`);
      }
    }
  }

  async usarPocao(tipos, falta, maior = false) {
    const usaveis = tipos.filter((id) => this.data.items[id].level <= this.level);
    let escolha = null;
    for (const id of usaveis) {
      const it = this.char.items.find((i) => i.loc === 'bag' && i.defId === id);
      if (!it) continue;
      const cura = this.data.items[id].use.healHp ?? this.data.items[id].use.healMp;
      if (!escolha || (maior ? cura > escolha.cura : (cura <= falta * 1.2 && cura > escolha.cura) || (escolha.cura > falta * 1.2 && cura < escolha.cura))) escolha = { it, cura };
    }
    if (!escolha) return false;
    this.potPronto = this.now + 600;
    const r = await this.pedir('use_item', { instance: escolha.it.id });
    if (!r.ok) { if (r.code === 'cooldown') this.potPronto = this.now + 1000; return false; }
    this.recebeChar(r.char);
    this.potPronto = this.now + this.data.formulas.potions.sharedCooldownMs;
    this.met()[POCOES_VIDA.includes(escolha.it.defId) ? 'pocoesVida' : 'pocoesMana']++;
    return true;
  }

  // Briga sem fim fora da área de caça (um bando que renasce em volta, no caminho de uma missão): depois de
  // 2 min de luta seguida, sai andando para o posto de guarda como um jogador que desiste do lugar.
  async retirarSePreso(eu, atac) {
    if (atac.length) { this.combateDesde ??= this.now; this.calmaDesde = null; } else {
      this.calmaDesde ??= this.now;
      if (this.now - this.calmaDesde > 8000) this.combateDesde = null;
    }
    if (!atac.length || this.fuga || this.guarda || this.combateDesde == null || this.now - this.combateDesde < 120_000) return;
    const a = this.area;
    if (a && a.mapId === this.mapa && dist(eu, a) <= a.radius + 25) return;
    const gp = this.data.maps[this.mapa]?.guardPost;
    if (!gp || dist(eu, gp) < 10) return;
    if (await this.moverPara(gp.x, gp.z, 'retirada')) {
      this.fuga = { desde: this.now, retirada: true };
      this.combateDesde = null;
      this.esquecerSaquePerto(eu, 25);
      this.log('saiu de uma briga sem fim');
    }
  }

  async fugir(eu, atac, mundo) {
    const gp = this.data.maps[this.mapa].guardPost;
    if (this.fuga.retirada) {
      if (dist(eu, gp) < 4 || this.now - this.fuga.desde > 45_000) { this.fuga = null; this.andando = null; return; }
      if (!this.andando || this.now - this.paradoDesde > 3000) await this.moverPara(gp.x, gp.z, 'retirada');
      return;
    }
    if (!atac.length || eu.hp / eu.mhp > 0.5) { this.fuga = null; this.andando = null; return; }
    if (dist(eu, gp) < 3 || this.now - this.fuga.desde > 30_000) { this.fuga = null; return this.lutar(eu, atac, mundo); }
    if (!this.andando) await this.moverPara(gp.x, gp.z, 'fuga');
  }

  async tratarMorte() {
    this.alvoId = null; this.andando = null; this.fuga = null; this.descansando = false;
    if (!this.morto) { this.morto = true; this.morteEm = this.now; this.met().mortes++; }
    if (this.now - this.morteEm < this.op.esperaMorteMs) return;
    if (this.instancia) return; // na prova, o próprio servidor encerra e devolve à cidade
    const r = await this.pedir('respawn');
    if (r.ok) { this.morto = false; this.recebeChar(r.char); }
    else if (r.code === 'not_dead') this.morto = false;
    else this.esperaAte = this.now + 3000;
  }

  // ---------- combate ----------
  async lutar(eu, atac, mundo) {
    this.descansando = false;
    this.andando = null;
    let alvo = this.alvoId ? mundo.get(this.alvoId) : null;
    if (!alvo || alvo.hp <= 0 || alvo.st === 'return') alvo = null;
    if (!alvo && atac.length) alvo = atac.reduce((b, m) => (!b || m.hp < b.hp || (m.hp === b.hp && dist(eu, m) < dist(eu, b)) ? m : b), null);
    if (!alvo) { this.alvoId = null; return; }
    if (alvo.id !== this.alvoId) { this.alvoId = alvo.id; this.alvoDesde = this.now; this.alvoVidaInicio = alvo.hp; }
    if (alvo.tgt !== this.eid && alvo.hp >= this.alvoVidaInicio && this.now - this.alvoDesde > 25_000) {
      this.evitarAlvo.set(alvo.id, this.now + 60_000);
      this.alvoId = null;
      await this.pedir('stop');
      return;
    }
    if (eu.tgt !== alvo.id) {
      const r = await this.pedir('attack', { target: alvo.id });
      if (!r.ok) { this.alvoId = null; this.evitarAlvo.set(alvo.id, this.now + 10_000); return; }
    }
    // tutorial: a habilidade da tecla 1 precisa ser usada uma vez
    if (this.habTutorial && this.now >= this.gcdAte && (this.cd[this.habTutorial] ?? 0) <= this.now) {
      const s = this.data.skills[this.habTutorial];
      const payload = s.target === 'ground' ? { x: alvo.x, z: alvo.z } : ['self', 'ally'].includes(s.target) ? {} : { target: alvo.id };
      const longe = payload.target && dist(eu, alvo) > this.alcance(s) + this.tolerancia - 0.2;
      const r = longe ? { ok: false } : await this.pedir('cast', { skill: this.habTutorial, ...payload });
      if (r.ok) { this.gcdAte = this.now + (r.gcdMs ?? 0); this.cd[this.habTutorial] = this.now + s.cooldownMs; if (r.char) this.recebeChar(r.char); return; }
      this.cd[this.habTutorial] = this.now + 1000;
    }
    await this.usarHabilidades(eu, alvo, atac, mundo);
  }

  async usarHabilidades(eu, alvo, atac, mundo) {
    if (this.now < this.gcdAte) return false;
    const vida = eu.hp / eu.mhp;
    const d = dist(eu, alvo);
    const armaR = this.char.stats.range;
    const engajado = atac.length > 0 || d <= armaR + 4;
    const cura = this.data.skills[this.ordemCombate.find((id) => this.data.skills[id].effect.kind === 'heal')];
    const parado = Math.hypot(eu.vx || 0, eu.vz || 0) < 1;
    for (const sid of this.ordemCombate) {
      const rank = this.char.skills[sid] || 0;
      if (rank < 1) continue;
      if ((this.cd[sid] || 0) > this.now) continue;
      const s = this.data.skills[sid];
      if (s.castMs > 0 && !parado) continue;
      const custo = s.mp + (s.mpPerRank || 0) * (rank - 1);
      const reserva = cura && s !== cura ? (cura.mp + (cura.mpPerRank || 0) * ((this.char.skills[cura.id] || 1) - 1)) * 2 : 0;
      if (this.char.mp < custo + reserva) continue;
      const payload = this.alvoDaHabilidade(s, eu, alvo, atac, mundo, { vida, d, engajado, custo });
      if (!payload) continue;
      this.gcdAte = this.now + 400; // até a resposta chegar, nada de outra habilidade
      const r = await this.pedir('cast', { skill: sid, ...payload });
      if (r.ok) {
        this.gcdAte = this.now + (r.gcdMs ?? 0);
        if (r.casting) {
          this.conjurando = { skill: sid, ate: this.now + r.casting.ms + 500 };
          this.cd[sid] = this.conjurando.ate;
        } else {
          this.cd[sid] = this.now + s.cooldownMs;
          if (s.effect.durationMs) this.buffAte[sid] = this.now + s.effect.durationMs;
        }
        if (r.char) this.recebeChar(r.char);
        return true;
      }
      if (r.code === 'gcd') { this.gcdAte = this.now + 200; return false; }
      this.gcdAte = 0;
      if (r.code === 'cooldown') this.cd[sid] = this.now + 1000;
      else this.cd[sid] = this.now + 700;
      if (r.code === 'no_mana') await this.atualizarChar();
    }
    return false;
  }

  // ---------- saque ----------
  // Itens que as missões ativas pedem (coleta): sempre recolhidos e nunca vendidos.
  itensDeMissao() {
    const out = new Map();
    for (const q of this.diario.active ?? []) {
      const def = this.data.quests[q.id];
      for (const o of def?.objectives ?? []) if (o.type === 'collect') out.set(o.item, Math.max(out.get(o.item) ?? 0, o.count));
    }
    return out;
  }

  querSaque(l) {
    if (!l) return false;
    if (l.defId && this.itensDeMissao().has(l.defId)) return true;
    return BotProgressao.prototype.querSaque.call(this, l);
  }

  ehSucata(def) {
    const pede = this.itensDeMissao().get(def.id);
    if (pede != null && this.bolsa([def.id]) <= pede) return false;
    return BotProgressao.prototype.ehSucata.call(this, def);
  }

  async coletar(eu, mundo) {
    if (!this.saque.size) return false;
    const area = this.area && this.area.mapId === this.mapa ? this.area : null;
    const parados = this.monstros(mundo).filter((m) => m.tgt == null && m.st !== 'return' && this.data.monsters[m.def]?.aggro === 'aggressive');
    let best = null, bd = Infinity;
    for (const l of this.saque.values()) {
      if ((l.mapId && l.mapId !== this.mapa) || this.now - (l.visto ?? this.now) > SAQUE_VALIDADE_MS) { this.saque.delete(l.id); continue; }
      const d = dist(eu, l);
      if (d > 45 && !(area && dist(l, area) <= area.radius + 15)) continue;
      if (d > this.pickupRange - 0.5 && parados.length) {
        const k = Math.min(5, d) / (d || 1);
        const ponto = { x: l.x + (eu.x - l.x) * k, z: l.z + (eu.z - l.z) * k };
        if (parados.some((m) => dist(m, ponto) <= (this.data.monsters[m.def].aggroRadius || 8) + 1)) continue;
      }
      if (d < bd) { bd = d; best = l; }
    }
    if (!best) return false;
    if (bd <= this.pickupRange - 0.5) {
      this.saque.delete(best.id);
      const r = await this.pedir('pickup', { loot: best.id });
      if (!r.ok) {
        if (r.code === 'too_far' && (this.falhasSaque.get(best.id) || 0) < 3) { this.falhasSaque.set(best.id, (this.falhasSaque.get(best.id) || 0) + 1); this.saque.set(best.id, best); }
        return true;
      }
      this.recebeChar(r.char);
      const def = best.defId ? this.data.items[best.defId] : null;
      if (def?.slot && this.serveParaMim(def)) await this.equiparMelhorias();
      this.andando = null;
      return true;
    }
    const motivo = `saque:${best.id}`;
    const indo = this.andando?.motivo === motivo;
    if (indo && this.now - this.paradoDesde > 2000 && this.now - this.andando.desde > 2000) {
      const f = (this.falhasSaque.get(best.id) || 0) + 1;
      this.falhasSaque.set(best.id, f);
      this.andando = null;
      if (f >= 2) { this.saque.delete(best.id); return true; }
    }
    if (!indo || !this.andando) { if (!await this.moverPara(best.x, best.z, motivo)) this.saque.delete(best.id); }
    return true;
  }

  esquecerSaquePerto(p, raio) {
    for (const [id, l] of this.saque) if (dist(l, p) <= raio) this.saque.delete(id);
  }

  // ---------- recuperação fora de combate ----------
  async recuperar(eu, mundo) {
    const vida = eu.hp / eu.mhp;
    const mp = this.mpPct();
    const limV = this.op.recuperarVidaPct;
    const limM = this.conjurador ? 0.35 : 0;
    if (this.descansando) {
      const alvoM = this.conjurador ? 0.85 : 0;
      if ((vida >= this.op.vidaAlvoPct && mp >= alvoM) || this.now - this.descansoDesde > 180_000) { this.descansando = false; return false; }
    } else if (vida >= limV && mp >= limM) return false;
    if (vida < limV && this.temPocao(POCOES_VIDA) && this.bolsa(POCOES_VIDA) > this.op.reservaPocoes) {
      if (this.now >= this.potPronto) await this.usarPocao(POCOES_VIDA, eu.mhp - eu.hp);
      return true;
    }
    if (mp < limM && this.temPocao(POCOES_MANA) && this.bolsa(POCOES_MANA) > this.op.reservaPocoes) {
      if (this.now >= this.potPronto) await this.usarPocao(POCOES_MANA, this.char.stats.maxMp - this.char.mp);
      return true;
    }
    if (!this.descansando) {
      // descansar no meio de um bando agressivo é chamar a próxima briga: antes, sai de perto (o ponto de
      // espera da área; fora dela, o posto de guarda do mapa)
      const perigo = this.monstros(mundo).some((m) => this.data.monsters[m.def]?.aggro === 'aggressive' && dist(eu, m) < 13);
      const p = this.area && this.mapa === this.area.mapId ? this.pontoDeEspera(this.area) : this.data.maps[this.mapa]?.guardPost;
      if (p && perigo && dist(eu, p) > 2.5) {
        if (!this.andando || this.andando.motivo !== 'abrigo') await this.moverPara(p.x, p.z, 'abrigo');
        return true;
      }
    }
    await this.descansar();
    return true;
  }

  async descansar() {
    if (!this.descansando) {
      this.descansando = true; this.descansoDesde = this.now;
      this.andando = null; this.alvoId = null;
      await this.pedir('stop');
    }
  }

  // ---------- personagem: atributos, habilidades e equipamento ----------
  async gerenciarPersonagem() {
    this.pendenteNivel = false;
    await this.atualizarChar();
    const ppl = this.data.pointsPerLevel;
    for (let guarda = 0; this.char.unspent > 0 && guarda < 30; guarda++) {
      // o nível do plano que estes pontos pagam (pontos de níveis antigos primeiro)
      const L = Math.max(2, this.char.level - Math.ceil(this.char.unspent / ppl) + 1);
      let pts = { ...(this.plano.porNivel[String(L)] ?? {}) };
      const soma = Object.values(pts).reduce((s, v) => s + v, 0);
      if (!soma || soma > this.char.unspent) pts = { vit: this.char.unspent }; // sobra fora do plano: Vitalidade
      const r = await this.pedir('allocate', { points: pts });
      if (!r.ok) break;
      this.recebeChar(r.char);
    }
    for (let guarda = 0; this.char.skillPoints > 0 && guarda < 10; guarda++) {
      const sid = this.proximaHabilidade();
      if (!sid) break;
      const r = await this.pedir('learn_skill', { skill: sid });
      if (!r.ok) break;
      this.recebeChar(r.char);
    }
    await this.equiparMelhorias();
  }

  async equiparMelhorias() {
    if (!this.char) return;
    for (const slot of ['weapon', 'offhand', 'body', 'head', 'hands', 'feet', 'amulet', 'ring', 'ring']) {
      const itens = this.char.items;
      const valor = (i) => valorItem(this.data.items[i.defId]);
      const equipados = itens.filter((i) => i.loc === 'equip' && this.data.items[i.defId].slot === slot);
      const cheio = equipados.length >= (slot === 'ring' ? 2 : 1);
      const pior = cheio ? equipados.reduce((a, b) => (valor(a) <= valor(b) ? a : b)) : null;
      let cand = null, cv = pior ? valor(pior) : 0;
      for (const it of itens) {
        if (it.loc !== 'bag') continue;
        const def = this.data.items[it.defId];
        if (def.slot !== slot || !this.usavelAgora(def)) continue;
        const v = valorItem(def);
        if (v > cv) { cv = v; cand = it; }
      }
      if (!cand) continue;
      if (slot === 'ring' && pior) {
        const u = await this.pedir('unequip', { slot: pior.slot });
        if (!u.ok) continue;
        this.recebeChar(u.char);
      }
      const r = await this.pedir('equip', { instance: cand.id });
      if (!r.ok) continue;
      this.recebeChar(r.char);
      this.log(`equipou ${cand.defId}`);
    }
  }

  // ---------- cidade: compras, vendas e descanso ----------
  planejarCidade() {
    if (this.instancia || !this.cidade) return false;
    const equip = this.querIrPorEquipamento();
    // em grupo, o equipamento só tira o robô da caçada quando falta o kit da faixa inteiro (e o ouro compra tudo)
    // e o grupo já durou 10 min (quem chega a uma faixa nova logo depois de chamar não desfaz o grupo na hora)
    const grupo = this.ctx.praca.grupoDe(this.nome);
    const semKit = equip && (!grupo || Date.now() - grupo.desde >= 10 * MIN)
      && this.faltandoDaFaixa(this.faixaAtual()).length >= kitDaFaixa(this.classId, this.faixaAtual(), this.data).length;
    if (this.lider() && !semKit) return false;
    const orc = this.char.gold * 0.8;
    const pocao = this.level >= 9 && orc >= this.preco('potion_hp_m') * 40 ? 'potion_hp_m' : 'potion_hp_s';
    const qtd = Math.floor(orc / this.preco(pocao));
    const saltos = rota(this.adj, this.mapa, this.cidade.mapId, this.level)?.length ?? 1;
    const regenNaViagem = this.char.stats.maxHp * (this.data.formulas.regen.hpPctPerSec / 100) * saltos * 2 * 40;
    const valeAPena = qtd >= 40 && qtd * this.data.items[pocao].use.healHp >= regenNaViagem;
    const faltaVida = this.bolsa(POCOES_VIDA) < this.op.minimoParaComprar;
    const faltaMana = this.conjurador && this.bolsa(POCOES_MANA) < this.op.minimoParaComprar;
    const bolsaCheia = this.char.bagUsed >= this.char.bagCapacity - 2;
    // em grupo, só o que não espera (sem tônico ou bolsa cheia) tira o robô da caçada
    const emGrupo = !!grupo;
    const descanso = !emGrupo && Date.now() > this.proximoDescanso && !this.tutorialAtivo();
    if (emGrupo && !bolsaCheia && !semKit && !((faltaVida || faltaMana) && valeAPena)) return false;
    // começo de jogo: compra o kit da faixa quando o ouro dá, mesmo sem a ida por tônicos
    if (!bolsaCheia && !equip && !descanso && !((faltaVida || faltaMana) && valeAPena)) return false;
    this.tarefa = { armeiro: true, comprar: true, descanso, voltarPara: this.area?.mapId ?? this.mapa, motivo: equip ? 'equipamento' : bolsaCheia ? 'venda' : descanso ? 'descanso' : 'compras' };
    if (equip) this.ultimaIdaEquip = this.now;
    if (descanso) this.proximoDescanso = Date.now() + entre(45, 120) * MIN;
    if (this.ctx.praca.grupoDe(this.nome)) this.sairDoGrupo('foi à cidade');
    this.log(`vai à cidade (${this.tarefa.motivo})`);
    return true;
  }

  async executarTarefa(eu) {
    const t = this.tarefa;
    const c = this.cidade;
    if (this.mapa !== c.mapId) {
      const npc = c.armeiro ?? c.loja;
      const r = await this.irPara(c.mapId, npc.x, npc.z + 2, 'cidade', eu);
      if (r === null) this.tarefa = null; // sem rota (não deveria acontecer)
      return;
    }
    if (!t.chegou) { t.chegou = true; if (Math.random() < 0.3) this.falar('cidade'); }
    if (t.armeiro) {
      if (c.armeiro) {
        if (!await this.irPara(c.mapId, c.armeiro.x, c.armeiro.z + 1.5, `npc:${c.armeiro.id}`, eu, 4)) return;
        await this.pedir('talk', { npc: c.armeiro.id });
        await this.venderSucata(c.armeiro);
        await this.comprarEquipamento(c.armeiro);
      }
      t.armeiro = false;
      return;
    }
    if (t.comprar) {
      if (!await this.irPara(c.mapId, c.loja.x, c.loja.z + 1.5, `npc:${c.loja.id}`, eu, 4)) return;
      await this.pedir('talk', { npc: c.loja.id });
      if (!c.armeiro) await this.venderSucata(c.loja);
      await this.comprar(c.loja);
      t.comprar = false;
      return;
    }
    if (t.descanso) {
      // um tempo parado na praça, como quem conversa ou arruma a bolsa
      if (!t.lugar) {
        const gp = this.data.maps[c.mapId].guardPost;
        t.lugar = { x: gp.x + (Math.random() - 0.5) * 14, z: gp.z + (Math.random() - 0.5) * 14 };
      }
      if (!t.descansaAte) {
        if (!await this.irPara(c.mapId, t.lugar.x, t.lugar.z, 'praca', eu, 2.5)) return;
        await this.pedir('stop');
        t.descansaAte = Date.now() + entre(1, 4) * MIN;
        this.log(`descansando na praça por ${Math.round((t.descansaAte - Date.now()) / 1000)} s`);
        return;
      }
      if (Date.now() < t.descansaAte) return;
      t.descanso = false;
    }
    this.tarefa = null;
    this.reavaliarArea = true;
  }

  async venderSucata(npc) {
    for (const it of [...this.char.items]) {
      if (it.loc !== 'bag' || !this.ehSucata(this.data.items[it.defId])) continue;
      const r = await this.pedir('sell', { npc: npc.id, instance: it.id });
      if (!r.ok) continue;
      this.recebeChar(r.char);
      this.vendas = (this.vendas ?? 0) + 1;
    }
  }

  async comprarEquipamento(npc) {
    const T = this.faixaAtual();
    const reservaMin = this.reservaPocoes();
    const alvos = this.alvosPocoes();
    const reservaCheia = this.custoPocoes(alvos.vida, alvos.mana);
    const compra = async (id, guardar) => {
      if (this.precoEquip(id) > this.char.gold - guardar) return false;
      const r = await this.pedir('buy', { npc: npc.id, item: id, qty: 1 });
      if (!r.ok) return false;
      this.recebeChar(r.char);
      this.log(`comprou ${id} por ${r.cost}`);
      return true;
    };
    const kit = async (lista, guardar) => {
      for (const id of lista) if (!await compra(id, guardar) && this.data.items[id].slot === 'weapon') return;
    };
    await kit(this.faltandoDaFaixa(T), reservaMin);
    if (!this.faltandoDaFaixa(T).length) {
      const prox = FAIXAS.find((x) => x > this.level);
      if (prox && prox - this.level <= 2) await kit(this.faltandoDaFaixa(prox), reservaCheia);
      for (const id of this.joiasFaltando(T)) await compra(id, reservaCheia);
    }
    await this.equiparMelhorias();
  }

  async comprar(loja) {
    let orcamento = Math.floor(this.char.gold * 0.8);
    const compra = async (defId, alvoQtd) => {
      let falta = Math.max(0, alvoQtd - this.bolsa([defId]));
      const p = this.preco(defId);
      while (falta > 0) {
        const qtd = Math.min(falta, 50, Math.floor(orcamento / p));
        if (qtd < 1) break;
        const r = await this.pedir('buy', { npc: loja.id, item: defId, qty: qtd });
        if (!r.ok) break;
        this.recebeChar(r.char);
        orcamento -= r.cost;
        falta -= qtd;
        this.log(`comprou ${qtd}x ${defId}`);
      }
    };
    const porCompra = this.conjurador ? orcamento / 2 : orcamento;
    const vida = this.level >= 9 && porCompra >= this.preco('potion_hp_m') * 40 ? 'potion_hp_m' : 'potion_hp_s';
    const mana = this.level >= 9 && porCompra >= this.preco('potion_mp_m') * 40 ? 'potion_mp_m' : 'potion_mp_s';
    const { vida: alvoVida, mana: alvoMana } = this.alvosPocoes();
    const pedidos = [
      [vida, alvoVida - (this.bolsa(POCOES_VIDA) - this.bolsa([vida]))],
      [mana, alvoMana - (this.bolsa(POCOES_MANA) - this.bolsa([mana]))],
    ];
    if (this.conjurador) {
      const metade = Math.floor(orcamento / 2);
      const total = orcamento;
      orcamento = metade; await compra(...pedidos[0]);
      orcamento = total - (metade - orcamento); await compra(...pedidos[1]);
      await compra(...pedidos[0]);
    } else for (const p of pedidos) await compra(...p);
  }

  // ---------- deslocamento: andar dentro do mapa e passar pelos portais da rota ----------
  async moverPara(x, z, motivo) {
    const r = await this.pedir('move', { x, z });
    if (!r.ok) return false;
    const dest = r.dest ?? { x, z };
    this.andando = { x: dest.x, z: dest.z, alvoX: x, alvoZ: z, motivo, desde: this.now };
    this.alvoId = null;
    return true;
  }

  // Anda até (x, z): manda o destino uma vez e só de novo se parou antes de chegar (caminho que travou).
  async andarAte(x, z, motivo, eu) {
    const a = this.andando;
    const indo = a && a.motivo === motivo && Math.hypot(a.alvoX - x, a.alvoZ - z) < 1;
    const parado = this.now - this.paradoDesde > 2500 * this.escala && this.now - (a?.desde ?? 0) > 2500 * this.escala;
    if (indo && !parado) return;
    if (indo && parado) {
      // travou no caminho: um passo de lado e tenta de novo
      a.travadas = (a.travadas ?? 0) + 1;
      if (a.travadas % 2 === 1) {
        const ang = Math.random() * Math.PI * 2;
        const ok = await this.moverPara(eu.x + Math.cos(ang) * 4, eu.z + Math.sin(ang) * 4, motivo);
        if (ok) { this.andando.alvoX = x; this.andando.alvoZ = z; this.andando.travadas = a.travadas; }
        return;
      }
    }
    const tr = a?.travadas ?? 0;
    if (await this.moverPara(x, z, motivo) && indo) this.andando.travadas = tr;
  }

  // Vai ao ponto (x, z) do mapa mapId, passando pelos portais da rota. true: chegou (a até raio m);
  // false: a caminho; null: sem rota no nível atual.
  async irPara(mapId, x, z, motivo, eu, raio = 3) {
    if (this.mapa === mapId) {
      if (dist(eu, { x, z }) <= raio) { if (this.andando?.motivo === motivo) this.andando = null; return true; }
      await this.andarAte(x, z, motivo, eu);
      return false;
    }
    const r = rota(this.adj, this.mapa, mapId, this.level);
    if (!r || !r.length) return null;
    const portais = (this.data.maps[this.mapa]?.portals ?? []).filter((p) => p.to === r[0]);
    if (!portais.length) return null;
    const portal = portais.reduce((b, p) => (dist(eu, p) < dist(eu, b) ? p : b));
    if (dist(eu, portal) <= (portal.radius ?? 3) + 1) {
      const res = await this.pedir('portal', { portal: portal.id });
      if (!res.ok) { this.esperaAte = this.now + 1500 * this.escala; await this.andarAte(portal.x, portal.z, `portal:${portal.id}`, eu); }
      else this.esperaAte = this.now + 1500 * this.escala; // a 'zone' chega logo
      return false;
    }
    await this.andarAte(portal.x, portal.z, `portal:${portal.id}`, eu);
    return false;
  }

  // ---------- área de caça e caça ----------
  async planejarArea(eu) {
    const lider = this.lider();
    if (lider) {
      // em grupo: a área do líder; noutro mapa, vai atrás dele
      if (lider.mapa !== this.mapa) {
        const gp = this.data.maps[lider.mapa]?.guardPost;
        if (!gp || await this.irPara(lider.mapa, gp.x, gp.z, 'grupo', eu) === null) this.sairDoGrupo('ficou para trás');
        return true;
      }
      if (lider.area && lider.area.mapId === this.mapa) this.area = lider.area;
      return false;
    }
    // líder de um grupo: fica no mapa do grupo (os colegas podem não ter rota, pelo nível, para outro);
    // uma caça de missão ou uma área melhor em outro mapa espera o grupo acabar
    const mapaDoGrupo = this.ctx.praca.mapaDoGrupo(this);
    // de tempos em tempos olha de novo: um lugar que encheu perde para outro mais vazio
    if (this.now - this.areaEm > 150_000) { this.areaEm = this.now; if (this.area && this.lotacao(this.area) > 0.75) this.reavaliarArea = true; }
    const aqui = (a) => !mapaDoGrupo || a.mapId === mapaDoGrupo;
    const cacaMissao = this.cacaMissao ? this.areaDaMissao(this.cacaMissao.monster, eu) : null;
    if (cacaMissao && aqui(cacaMissao)) {
      if (cacaMissao.id !== this.area?.id) { this.area = cacaMissao; this.andando = null; this.log(`caça de missão: ${cacaMissao.monster} em ${cacaMissao.mapId}`); }
      this.area.missao = true;
    } else if (!this.area || this.reavaliarArea || this.area.missao || !aqui(this.area)) {
      const areas = mapaDoGrupo ? this.areas.filter(aqui) : this.areas;
      const nova = escolherArea(areas, this.adj, { nivel: this.level, ajuste: this.ajuste, mapaAtual: this.mapa, evitar: this.areasEvitadas(),
        // quem já está na área só sai se outra estiver bem mais vazia (nada de trocar toda hora)
        lotacao: (a) => Math.max(0, this.lotacao(a) - (a.id === this.area?.id ? 0.35 : 0)) });
      if (nova && nova.id !== this.area?.id) { this.area = nova; this.andando = null; }
    }
    this.reavaliarArea = false;
    // nenhuma caça que sirva no mapa do grupo: o líder desfaz o grupo de propósito em vez de levar os colegas
    // para onde eles talvez não tenham rota
    if (mapaDoGrupo && this.area && !aqui(this.area)) this.sairDoGrupo('sem caça no mapa do grupo');
    if (this.area && this.area.mapId !== this.mapa) {
      const gp = this.data.maps[this.area.mapId].guardPost;
      if (await this.irPara(this.area.mapId, gp.x, gp.z, 'caca', eu) === null) { this.area = null; this.reavaliarArea = true; }
      return true;
    }
    return false;
  }

  lotacao(a) { return this.ctx.praca.lotacao(this, a); }

  // Área da caça de missão: a mais perto, a não ser que outra do mesmo monstro esteja bem mais vazia.
  areaDaMissao(monstro, eu) { return this.mundoDados.areaDoMonstro(monstro, this.mapa, this.level, eu, (a) => this.lotacao(a)); }

  lotado(monstro, eu) {
    const a = this.areaDaMissao(monstro, eu);
    return !!a && this.lotacao(a) > AREA_CHEIA * (this.area?.id === a.id ? 1.4 : 1);
  }

  async cacar(eu, mundo) {
    const a = this.area;
    if (!a || this.now < (this.pausaAte ?? 0)) return;
    // em grupo: ajuda o líder no alvo dele; longe dele, chega perto
    const lider = this.lider();
    const le = lider?.entidade();
    if (le && lider.mapa === this.mapa) {
      const alvoLider = le.tgt ? mundo.get(le.tgt) : null;
      if (alvoLider && alvoLider.k === 'm' && alvoLider.hp > 0 && dist(eu, alvoLider) < 30) {
        const r = await this.pedir('attack', { target: alvoLider.id });
        if (r.ok) { this.alvoId = alvoLider.id; this.alvoDesde = this.now; this.alvoVidaInicio = alvoLider.hp; this.andando = null; }
        return;
      }
      if (dist(eu, le) > 10) { await this.andarAte(le.x + 2, le.z + 2, 'lider', eu); return; }
    }
    const p = this.pontoDeEspera(a);
    const longe = dist(eu, p) > 30;
    let alvo = null, nota = Infinity, alvoOutro = null, notaOutro = Infinity;
    const ms = this.monstros(mundo);
    for (const m of ms) {
      if (m.st === 'return' || (this.evitarAlvo.get(m.id) || 0) > this.now) continue;
      const def = this.data.monsters[m.def];
      if (!def || def.daily) continue;
      const daArea = m.def === a.monster && dist(m, a) <= a.radius + 12;
      if (def.rank !== 'normal' && !daArea) continue;
      // monstro de um jogador de verdade (fora do grupo): não rouba; o de outro robô, ajuda, até um limite
      const dono = m.tgt && m.tgt !== this.eid ? mundo.get(m.tgt) : null;
      const doGrupo = !!this.party && dono?.party === this.party.id;
      if (m.tgt && m.tgt !== this.eid && !doGrupo && !this.ctx.praca.ehRobo(dono?.n)) continue;
      const batendo = this.ctx.praca.batendo(this, m.id);
      if (batendo >= (def.rank === 'normal' ? AJUDANTES : AJUDANTES_ELITE) && !doGrupo) continue;
      const dm = dist(eu, m);
      if (!daArea && (def.level > this.level + 1 || def.level < this.level - 2)) continue;
      if (!daArea && dm > 20) continue;
      if (longe && dm > 25) continue;
      let vizinhos = 0;
      for (const o of ms) {
        if (o === m || o.tgt === this.eid) continue;
        const od = this.data.monsters[o.def];
        if (od?.aggro !== 'aggressive' || dist(o, m) > 8.5) continue;
        vizinhos += o.def === m.def ? 10 : 6;
      }
      const n = dm + vizinhos + batendo * 7; // um monstro livre um pouco mais longe vale mais que dividir
      if (daArea) { if (n < nota) { nota = n; alvo = m; } } else if (!longe && def.level >= this.level - 1 && n < notaOutro) { notaOutro = n; alvoOutro = m; }
    }
    alvo ??= alvoOutro;
    if (alvo) {
      const r = await this.pedir('attack', { target: alvo.id });
      if (r.ok) { this.alvoId = alvo.id; this.alvoDesde = this.now; this.alvoVidaInicio = alvo.hp; this.andando = null; }
      else this.evitarAlvo.set(alvo.id, this.now + 10_000);
      return;
    }
    // ninguém livre agora: ronda a beirada da área (cada robô num lado) em vez de juntar todos no mesmo ponto
    if (!this.passeio || this.passeio.area !== a.id || this.now > this.passeio.ate) {
      const base = Math.atan2(p.z - a.z, p.x - a.x), r = dist(a, p);
      const ang = base + (Math.random() - 0.5) * 2.4;
      this.passeio = { area: a.id, x: a.x + Math.cos(ang) * r, z: a.z + Math.sin(ang) * r, ate: this.now + 5000 + Math.random() * 7000 };
      if (dist(eu, this.passeio) > 1.5 && !await this.moverPara(this.passeio.x, this.passeio.z, 'area')) await this.moverPara(p.x, p.z, 'area');
      return;
    }
    if (dist(eu, this.passeio) > 1.5) return;
    this.andando = null;
    // parado esperando o próximo monstro: de vez em quando um comentário
    if (Math.random() < 0.002) this.falar('caca');
  }

  // ---------- missões ----------
  tutorialAtivo() { return (this.diario.active ?? []).some((q) => q.id === 'tutorial' && !q.ready) || (this.level <= 3 && (this.diario.available ?? []).some((q) => q.id === 'tutorial')); }

  async atualizarDiario() {
    const r = await this.pedir('quests');
    if (r.ok && r.journal) { this.diario = r.journal; this.diarioEmReal = Date.now(); }
  }

  bloqueado(chave) { return (this.bloqueios.get(chave) ?? 0) > Date.now(); }

  falhaMissao(chave, motivo) {
    const n = (this.falhas.get(chave) ?? 0) + 1;
    this.falhas.set(chave, n);
    if (n >= 4) {
      this.falhas.delete(chave);
      this.bloqueios.set(chave, Date.now() + 20 * MIN);
      this.log(`deixou para depois: ${chave} (${motivo})`);
      if (this.acaoMissao?.chave === chave || this.acaoMissao?.tipo === 'aceitar' || this.acaoMissao?.tipo === 'entregar') this.acaoMissao = null;
    }
  }

  async missoes(eu, mundo) {
    if (this.lider()) return false; // em grupo, quem decide para onde ir é o líder
    const ctx = { classId: this.classId, nivel: this.level, mapa: this.mapa, emGrupo: !!this.party, lotado: (m) => this.lotado(m, eu) };
    const { acao, caca } = proximoPasso(this.mundoDados, this.diario, ctx, { feitos: this.feitos, bloqueado: (k) => this.bloqueado(k), desistidas: this.desistidas });
    const mudouCaca = (caca?.monster ?? null) !== (this.cacaMissao?.monster ?? null);
    this.cacaMissao = caca;
    if (mudouCaca) this.reavaliarArea = true;
    if (!acao) return false;
    // liderando um grupo: só o que dá para fazer ali mesmo, sem largar os colegas (caçar segue valendo)
    if (this.ctx.praca.grupoDe(this.nome)) {
      const mapa = acao.npc?.mapId ?? acao.objeto?.mapId ?? acao.mapId;
      if (mapa !== this.mapa || ['defender', 'escoltar', 'prova', 'mapa'].includes(acao.tipo)) return false;
    }
    const chave = acao.chave ?? `${acao.tipo}:${acao.quest}`;
    if (this.acaoMissao?.chave !== chave) {
      this.acaoMissao = { ...acao, chave, desde: Date.now() };
      this.log(`missão ${acao.quest}: ${acao.tipo}`);
    } else this.acaoMissao = { ...acao, chave, desde: this.acaoMissao.desde }; // mesmo objetivo, alvo da vez (ex.: o próximo objeto)
    // nada de ficar preso: 15 min no mesmo passo e ele vai para depois
    if (Date.now() - this.acaoMissao.desde > 15 * MIN) {
      this.bloqueios.set(chave, Date.now() + 30 * MIN);
      this.acaoMissao = null;
      return false;
    }
    return this.executarMissao(this.acaoMissao, eu, mundo);
  }

  async irAoNpc(npc, eu) {
    const r = await this.irPara(npc.mapId, npc.x, npc.z + 1.5, `npc:${npc.id}`, eu, 4);
    if (r === null) { this.falhaMissao(this.acaoMissao.chave, 'sem caminho'); return false; }
    return r;
  }

  async executarMissao(a, eu, mundo) {
    switch (a.tipo) {
      case 'aceitar': {
        if (!await this.irAoNpc(a.npc, eu)) return true;
        await this.pedir('talk', { npc: a.npc.id });
        const r = await this.pedir('quest_accept', { quest: a.quest, npc: a.npc.id });
        if (r.ok) { if (r.journal) this.diario = r.journal; this.log(`aceitou a missão ${a.quest}`); this.acaoMissao = null; } else this.falhaMissao(a.chave, r.reason ?? r.code);
        return true;
      }
      case 'entregar': {
        if (!await this.irAoNpc(a.npc, eu)) return true;
        await this.pedir('talk', { npc: a.npc.id });
        const r = await this.pedir('quest_turnin', { quest: a.quest, npc: a.npc.id });
        if (r.ok) {
          if (r.journal) this.diario = r.journal;
          if (r.char) this.recebeChar(r.char);
          this.log(`entregou a missão ${a.quest}`);
          this.acaoMissao = null;
          this.pendenteNivel = true;
          if (Math.random() < 0.25) this.falar('missao');
        } else { this.falhaMissao(a.chave, r.reason ?? r.code); await this.atualizarDiario(); }
        return true;
      }
      case 'falar': {
        if (!await this.irAoNpc(a.npc, eu)) return true;
        const r = await this.pedir('talk', { npc: a.npc.id });
        await this.atualizarDiario();
        if (!r.ok || !this.objetivoFeito(a)) this.falhaMissao(a.chave, r.reason ?? 'a conversa não contou');
        return true;
      }
      case 'escolha': {
        if (!await this.irAoNpc(a.npc, eu)) return true;
        const t = await this.pedir('talk', { npc: a.npc.id });
        const ch = t.choice;
        if (ch?.options?.length) {
          const r = await this.pedir('quest_choice', { quest: ch.quest, option: sorteio(ch.options).id, npc: a.npc.id });
          if (r.ok && r.journal) this.diario = r.journal;
          else this.falhaMissao(a.chave, r.reason ?? r.code);
        } else { this.falhaMissao(a.chave, 'sem pergunta'); await this.atualizarDiario(); }
        return true;
      }
      case 'interagir': {
        const o = a.objeto;
        const ok = await this.chegarNoObjeto(o, eu);
        if (ok === null) { this.falhaMissao(a.chave, 'sem caminho'); return true; }
        if (!ok) return true;
        await this.pedir('stop');
        const r = await this.pedir('interact', { object: o.id });
        const chave = `${a.quest}:${o.id}`;
        if (r.ok && o.channelMs) this.canal = { chave, ate: this.now + o.channelMs + 3000 };
        else if (r.ok || r.code === 'nothing') this.feitos.add(chave);
        else this.falhaMissao(a.chave, r.reason ?? r.code);
        return true;
      }
      case 'mapa': {
        const gp = this.data.maps[a.mapId]?.guardPost;
        const r = await this.irPara(a.mapId, gp.x, gp.z, 'missao', eu, 6);
        if (r === null) this.falhaMissao(a.chave, 'sem caminho');
        if (r) await this.atualizarDiario();
        return true;
      }
      case 'defender': case 'escoltar': {
        const o = a.objeto;
        const ok = await this.chegarNoObjeto(o, eu);
        if (ok === null) { this.falhaMissao(a.chave, 'sem caminho'); return true; }
        if (!ok) return true;
        if (eu.hp / eu.mhp < 0.9) { await this.descansar(); return true; }
        const r = await this.pedir('interact', { object: o.id });
        if (r.ok && r.escort) {
          this.guarda = { eid: r.escort, quest: a.quest, chave: a.chave, objeto: o, tipo: a.tipo, desde: this.now, vistoEm: this.now };
          this.log(`${a.tipo === 'defender' ? 'defendendo' : 'escoltando'} (${a.quest})`);
        } else this.falhaMissao(a.chave, r.reason ?? r.code);
        return true;
      }
      case 'prova': return this.irParaProva(a, eu);
      default: return false;
    }
  }

  // Até o objeto (o alcance de uso é 3,5 m): anda até o ponto dele e, se o caminho parar antes (o objeto fica
  // num canto ou junto de um obstáculo), chega por um dos lados.
  async chegarNoObjeto(o, eu) {
    if (this.mapa === o.mapId && dist(eu, o) <= 3) { if (this.andando?.motivo?.startsWith('obj:')) this.andando = null; return true; }
    const tent = this.tentObjeto?.id === o.id ? this.tentObjeto : (this.tentObjeto = { id: o.id, n: 0 });
    const lados = [[0, 0], [1.5, 0], [-1.5, 0], [0, 1.5], [0, -1.5]];
    if (this.mapa === o.mapId && this.andando?.motivo?.startsWith('obj:') && this.now - this.paradoDesde > 2500 * this.escala) { tent.n++; this.andando = null; }
    const [dx, dz] = lados[tent.n % lados.length];
    const r = await this.irPara(o.mapId, o.x + dx, o.z + dz, `obj:${o.id}:${tent.n % lados.length}`, eu, 0.8);
    if (r === true) return dist(eu, o) <= 3.4;
    return r;
  }

  objetivoFeito(a) {
    const [, i] = a.chave.split(':');
    const q = (this.diario.active ?? []).find((x) => x.id === a.quest);
    return !q || !!q.objectives?.[Number(i)]?.done || q.ready;
  }

  // Defesa e escolta: fica perto de quem protege e luta com quem o ataca (lutar() já conta os atacantes dele).
  async guardar(eu, mundo) {
    const g = this.guarda;
    const e = mundo.get(g.eid);
    if (e) g.vistoEm = this.now;
    if (this.ctx.detalhe && Date.now() - (g.logEm ?? 0) > 20_000) {
      g.logEm = Date.now();
      const perto = e ? this.monstros(mundo).filter((m) => dist(m, e) < 15).map((m) => `${m.def}:${m.st}:${m.tgt}`) : [];
      this.log(`guarda: ${e ? `${e.n} ${e.st} ${e.hp}/${e.mhp} a ${dist(eu, e).toFixed(1)} m` : 'sumiu'}; monstros perto: ${perto.join(' ') || '-'}`);
    }
    await this.atualizarDiarioDeVezEmQuando();
    const q = (this.diario.active ?? []).find((x) => x.id === g.quest);
    const feito = !q || q.ready || this.objetivoFeito(g);
    if (feito || g.falhou || (!e && this.now - g.vistoEm > 15_000) || this.now - g.desde > 12 * 60_000) {
      if (!feito) {
        this.falhaMissao(g.chave, 'a defesa ou a escolta não deu certo');
        if ((this.tentativas?.[g.quest] ?? 0) >= 2) this.desistidas.add(g.quest);
        this.tentativas = { ...(this.tentativas ?? {}), [g.quest]: (this.tentativas?.[g.quest] ?? 0) + 1 };
      }
      this.log(feito ? `cumpriu: ${g.tipo === 'defender' ? 'defesa' : 'escolta'}` : `falhou: ${g.tipo === 'defender' ? 'defesa' : 'escolta'}`);
      this.guarda = null;
      return;
    }
    if (e && dist(eu, e) > 5) await this.andarAte(e.x + 1.5, e.z + 1.5, 'guarda', eu);
  }

  async atualizarDiarioDeVezEmQuando() {
    if (Date.now() - this.diarioEmReal > 5000) await this.atualizarDiario();
  }

  // Prova de classe: só a missão de verdade (a cadeia feita sem atalho) e até 3 tentativas por sessão.
  async irParaProva(a, eu) {
    if (this.tentativasProva >= 3 || this.char.trialDone) { this.desistidas.add(a.quest); return false; }
    const m = this.cidade.mestre;
    if (!await this.irPara(this.cidade.mapId, m.x, m.z + 1.5, `npc:${m.id}`, eu, 4)) return true;
    if (eu.hp / eu.mhp < 0.95 || this.mpPct() < 0.9) { await this.descansar(); return true; }
    await this.pedir('talk', { npc: m.id });
    this.tentativasProva++;
    const r = await this.pedir('trial_start', { npc: m.id });
    if (!r.ok) this.falhaMissao(a.chave, r.reason ?? r.code);
    else this.esperaAte = this.now + 1000;
    return true;
  }

  // Dentro da prova: o piloto das provas (o mesmo dos testes) joga como a dica ensina, só pelo protocolo.
  lutarNaProva(eu, mundo) {
    this.piloto ??= criarPiloto(this.classId, this.data);
    if (Date.now() - this.charEmReal >= 1000) this.atualizarChar().catch(() => {});
    const bot = this;
    const acoes = {
      mover(x, z) {
        if (bot.destinoProva && Math.hypot(bot.destinoProva.x - x, bot.destinoProva.z - z) < 0.4 && bot.now - bot.destinoProva.em < 1500) return;
        bot.destinoProva = { x, z, em: bot.now }; bot.alvoId = null;
        bot.pedir('move', { x, z });
      },
      atacar(id) {
        if (bot.alvoId === id) return;
        bot.alvoId = id; bot.destinoProva = null;
        bot.pedir('attack', { target: id }).then((r) => { if (!r.ok) bot.alvoId = null; });
      },
      parar() { bot.pedir('stop'); bot.alvoId = null; bot.destinoProva = null; },
      pronta(skill) { return (bot.char?.skills?.[skill] ?? 0) > 0 && bot.now >= (bot.cd[skill] ?? 0) && bot.now >= bot.gcdAte; },
      lancar(skill, o = {}) {
        bot.cd[skill] = bot.now + 600; bot.gcdAte = bot.now + 400;
        bot.pedir('cast', { skill, ...o }).then((r) => {
          if (r.ok) {
            bot.cd[skill] = bot.now + (r.cooldownMs ?? bot.data.skills[skill]?.cooldownMs ?? 0);
            bot.gcdAte = bot.now + (r.gcdMs ?? 0);
            if (r.char) bot.recebeChar(r.char);
          } else { bot.cd[skill] = bot.now + 300; bot.gcdAte = 0; }
        });
        return { ok: true };
      },
      tonico() { if (bot.now >= bot.potPronto) bot.usarPocao(POCOES_VIDA, eu.mhp - eu.hp, true); },
    };
    this.avisosProva = this.avisosProva.filter((w) => w.ate > this.now);
    this.piloto.decidir({ agora: this.now, eu, ents: mundo, char: this.char, prova: this.provaEstado, avisos: this.avisosProva, ultimoGolpe: this.ultimoGolpe }, acoes);
  }

  // ---------- tutorial «Três do Outro Lado» (o mesmo roteiro de test/helpers/tutorial.js) ----------
  async tutorial(eu, mundo) {
    const q = (this.diario.active ?? []).find((x) => x.id === 'tutorial');
    const mara = this.mundoDados.npcs.get('mara').find((n) => n.mapId === 'estrada_velha');
    if (!q) {
      if (!(this.diario.available ?? []).some((x) => x.id === 'tutorial') || this.bloqueado('tutorial')) return false;
      if (!await this.irPara(mara.mapId, mara.x - 1, mara.z + 2, 'npc:mara', eu, 4)) return true;
      await this.pedir('talk', { npc: 'mara' });
      const r = await this.pedir('quest_accept', { quest: 'tutorial', npc: 'mara' });
      if (r.ok && r.journal) { this.diario = r.journal; this.log('aceitou o tutorial'); } else this.falhaMissao('tutorial', r.reason ?? r.code);
      return true;
    }
    if (this.mapa !== 'estrada_velha') { await this.irPara('estrada_velha', 20, 50, 'tutorial', eu); return true; }
    await this.atualizarDiarioDeVezEmQuando();
    const ob = q.objectives;
    const passo = ob.findIndex((o) => !o.done);
    if (passo !== this.passoTutorial) { this.passoTutorial = passo; this.detalhe(`tutorial: passo ${passo + 1}`); }
    const pessoa = (n) => [...mundo.values()].find((e) => e.k === 'e' && typeof e.n === 'string' && e.n.startsWith(n));
    const presos = ['Ligia', 'Caio'].map(pessoa).filter((f) => f && f.st === 'trapped');
    const rato = () => this.monstros(mundo).filter((m) => m.def === 'furrow_rat' && m.st !== 'return' && presos.every((f) => dist(m, f) > 11))
      .sort((a, b) => dist(a, eu) - dist(b, eu))[0] ?? null;
    this.habTutorial = null;
    if (!ob[0].done) {
      const b = pessoa('Bento');
      if (b) await this.andarAte(b.x - 2.5, b.z + 1, 'tut:bento', eu);
      return true;
    }
    if (!ob[1].done || !ob[2].done) {
      if (!ob[2].done) this.habTutorial = this.cls.skills[0];
      const r = rato();
      if (!r) { await this.andarAte(60, 50, 'tut:ratos', eu); return true; }
      const res = await this.pedir('attack', { target: r.id });
      if (res.ok) { this.alvoId = r.id; this.alvoDesde = this.now; this.alvoVidaInicio = r.hp; this.andando = null; }
      return true;
    }
    if (!ob[3].done) {
      const l = pessoa('Ligia');
      if (!l) return true;
      if (dist(eu, l) > 4) { await this.andarAte(l.x + 2, l.z - 1, 'tut:ligia', eu); return true; }
      await this.pedir('stop');
      this.andando = null;
      const pot = this.char.items.find((i) => i.loc === 'bag' && this.data.items[i.defId]?.use?.healHp && (this.data.items[i.defId].level ?? 1) <= this.level);
      if (pot && this.now >= this.potPronto) {
        const r = await this.pedir('use_item', { instance: pot.id });
        this.potPronto = this.now + (r.ok ? this.data.formulas.potions.sharedCooldownMs : 1000);
        if (r.ok) { this.recebeChar(r.char); await this.atualizarDiario(); }
      }
      return true;
    }
    if (!ob[4].done) {
      if (await this.coletar(eu, mundo)) return true;
      const r = rato();
      if (r) { const res = await this.pedir('attack', { target: r.id }); if (res.ok) this.alvoId = r.id; }
      return true;
    }
    if (!ob[5].done) {
      const c = pessoa('Caio');
      if (!c) return true;
      this.caioEid = c.id;
      // os bichos que aparecem em volta dele (o alvo deles nem sempre vai no snapshot)
      const guardas = this.monstros(mundo).filter((m) => dist(m, c) < 7 && m.st !== 'return');
      if (guardas.length) {
        const g = guardas.sort((a, b) => dist(a, eu) - dist(b, eu))[0];
        const res = await this.pedir('attack', { target: g.id });
        if (res.ok) { this.alvoId = g.id; this.alvoDesde = this.now; this.alvoVidaInicio = g.hp; }
        return true;
      }
      await this.andarAte(c.x - 5, c.z + 2, 'tut:caio', eu);
      return true;
    }
    this.caioEid = null;
    // de volta ao posto com os três: quem ficou longe espera; o robô volta para buscar
    const tres = ['Bento', 'Ligia', 'Caio'].map(pessoa).filter(Boolean);
    const longe = tres.filter((f) => dist(f, eu) > 9).sort((a, b) => dist(b, eu) - dist(a, eu))[0];
    if (longe) { await this.andarAte(longe.x, longe.z, 'tut:buscar', eu); return true; }
    if (dist(eu, { x: 21, z: 50 }) > 2.5) { await this.andarAte(21, 50, 'tut:posto', eu); return true; }
    if (this.andando) { await this.pedir('stop'); this.andando = null; }
    await this.atualizarDiarioDeVezEmQuando();
    return true;
  }

  // ---------- vida social ----------
  entidade() { return this.cx?.ents.get(this.eid) ?? null; }

  livreParaGrupo() {
    return !!this.char && this.cx?.aberta && this.level >= 3 && !this.tarefa && !this.instancia && !this.guarda && !this.tutorialAtivo()
      && this.acaoMissao?.tipo !== 'prova' && !this.morto && !this.descansando
      // logo ia sair do grupo: para comprar o kit da faixa ou vender (bolsa quase cheia)
      && Date.now() >= this.semGrupoAte && !this.querIrPorEquipamento() && this.char.bagUsed < this.char.bagCapacity - 3;
  }

  lider() { return this.ctx.praca.lider(this); }

  falar(ocasiao, canal = 'zone', atraso = 0) {
    const mapa = this.mapa;
    const f = this.ctx.praca.frase(this, ocasiao, mapa);
    if (!f) return;
    setTimeout(() => {
      // a frase sai no mapa onde o robô está agora: se mudou de mapa no meio tempo, a vez do mapa novo vale
      if (canal === 'zone' && !this.ctx.praca.confirmarMapa(this, mapa, this.mapa)) return;
      this.pedir('chat', { text: f, channel: canal }).then((r) => { if (r.ok) this.log(`disse no chat (${canal === 'party' ? 'grupo' : 'mapa'}): "${f}"`); }).catch(() => {});
    }, atraso + 1500 + Math.random() * 4000);
  }

  sairDoGrupo(motivo) {
    this.ctx.praca.sair(this);
    // nem quem chamou nem quem foi chamado emenda outro grupo (chamando ou aceitando)
    this.proximoGrupo = Date.now() + entre(25, 60) * MIN;
    this.semGrupoAte = Date.now() + entre(15, 30) * MIN;
    if (this.party) this.pedir('party_leave').catch(() => {});
    this.party = null;
    this.log(`saiu do grupo (${motivo})`);
  }

  async social(eu) {
    const praca = this.ctx.praca;
    const g = praca.grupoDe(this.nome);
    if (g && praca.vencido(this)) { this.sairDoGrupo('fim da caçada em grupo'); return false; }
    // convites que faltam mandar (o servidor exige 10 s entre convites: partyInviteGapMs)
    if (this.convitesPendentes.length && Date.now() >= (this.proximoConvite ?? 0)) {
      const alvo = this.convitesPendentes.shift();
      const r = await this.pedir('party_invite', { name: alvo });
      this.proximoConvite = Date.now() + INTERVALO_CONVITE_MS;
      if (!r.ok && r.code === 'too_fast') {
        const s = Number(/(\d+)\s*s\b/.exec(r.reason ?? '')?.[1]);
        if (s > 0) this.proximoConvite = Date.now() + s * 1000 + 500;
        this.convitesPendentes.unshift(alvo);
      }
      return false;
    }
    if (!g && Date.now() > this.proximoGrupo && this.livreParaGrupo() && !this.party) {
      this.proximoGrupo = Date.now() + entre(25, 60) * MIN;
      if (Math.random() < 0.6) {
        const outros = praca.parceiros(this);
        if (outros.length) {
          praca.abrirGrupo(this, outros);
          this.convitesPendentes = outros.map((o) => o.nome);
          this.log(`chamou ${outros.length} colega(s) para caçar junto`);
          setTimeout(() => { if (this.party) this.falar('grupo', 'party'); }, 20_000);
        } else this.proximoGrupo = Date.now() + entre(3, 8) * MIN; // ninguém por perto agora: tenta de novo daqui a pouco
      }
    }
    void eu;
    return false;
  }
}

for (const nome of EMPRESTADOS) Robo.prototype[nome] = BotProgressao.prototype[nome];
