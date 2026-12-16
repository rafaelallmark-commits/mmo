// Povoar o mundo: N jogadores robôs que entram no servidor como jogadores comuns (conta, senha e personagem)
// e jogam sozinhos como jogadores de verdade, sem nenhum poder de mestre:
//   - fazem o tutorial e as missões principais e secundárias ao alcance (falam com os NPCs, aceitam, cumprem os
//     objetivos de matar, coletar, falar, interagir, defender e escoltar, e entregam); a prova de classe só
//     com a cadeia feita de verdade, jogada pelo mesmo piloto dos testes;
//   - caçam no nível, puxando um monstro por vez, com atributos pelo plano da classe, habilidades na ordem de
//     combate, recarga global, conjuração parada, cura própria, tônicos, desvio dos avisos no chão e fuga;
//   - vendem o que não usam, compram no armeiro da cidade da classe as peças da faixa, equipam o que é melhor e
//     compram tônicos, indo a pé até os NPCs e passando pelos portais da rota;
//   - com moderação: grupos de 2 ou 3 robôs do mesmo nível que caçam juntos por um tempo, frases curtas e raras
//     no chat do mapa, e uma parada na praça da cidade de vez em quando.
// A lógica de decisão é a do robô da simulação de progressão (tools/lib/progressao/bot.mjs e planos.mjs); a
// conversa com o servidor e o resto ficam em tools/lib/povoar/.
//
//   node tools/povoar.mjs [--url ws://servidor:7777] [--robos 25] [--senha ...] [--escala 1] [--primeiro 0] [--detalhe]
//
// Variáveis: POVOAR_URL, POVOAR_ROBOS, POVOAR_SENHA, POVOAR_ESCALA (a --time-scale do servidor, só em testes),
// POVOAR_PRIMEIRO (índice do primeiro robô; para rodar dois povoadores sem repetir contas). No deploy elas vão no
// .env (o compose as repassa ao serviço). POVOAR_SENHA é obrigatória fora da própria máquina (ver SENHA abaixo).
// Feito para o teste público com cadastro por senha (CINZAS_AUTH=password ou both). No compose do deploy roda
// como o serviço "povoar" (perfil "robos"): docker compose --profile robos up -d povoar. Cada robô se conecta
// direto na zona pela rede interna e se apresenta com um X-Forwarded-For próprio (a zona confia no cabeçalho
// porque só o proxy e esta rede a alcançam), para o limite de conexões por endereço valer por robô.
// Rodar de novo reaproveita as mesmas contas e personagens (o progresso continua). Um erro de um robô fica
// nele (que reconecta sozinho); nada derruba o processo.
import { loadGameData } from '../src/data.js';
import { areasDeCaca, grafoMapas } from './lib/progressao/planos.mjs';
import { MapaDoMundo } from './lib/povoar/missoes.mjs';
import { Praca } from './lib/povoar/social.mjs';
import { Robo } from './lib/povoar/robo.mjs';

const args = process.argv.slice(2);
const arg = (k, d) => { const i = args.indexOf(`--${k}`); return i >= 0 ? args[i + 1] : d; };
const URL = arg('url', process.env.POVOAR_URL || 'ws://servidor:7777');
const N = Math.max(1, Math.min(60, Number(arg('robos', process.env.POVOAR_ROBOS || 25)) || 25));
const SENHA_TESTE = 'robo-cinzas-2026'; // pública (está no repositório): só para servidor local de teste
const ESCALA = Math.max(0.1, Number(arg('escala', process.env.POVOAR_ESCALA || 1)) || 1);
const DETALHE = args.includes('--detalhe') || process.env.POVOAR_DETALHE === '1';
const PRIMEIRO = Math.max(0, Number(arg('primeiro', process.env.POVOAR_PRIMEIRO || 0)) || 0);

// A senha das contas robo_* vem de --senha ou POVOAR_SENHA (no deploy, do .env, que o instalar-vps.sh preenche
// com uma aleatória). A padrão é pública: só vale contra um servidor na própria máquina (127.0.0.1/localhost);
// contra qualquer outro (o VPS) o povoador se recusa a subir sem uma senha própria de pelo menos 12 caracteres,
// porque qualquer um entraria nas contas dos robôs.
const local = (() => { try { return ['127.0.0.1', 'localhost', '[::1]'].includes(new globalThis.URL(URL).hostname); } catch { return false; } })();
const SENHA = arg('senha', process.env.POVOAR_SENHA || '') || (local ? SENHA_TESTE : '');
if (!local && (!SENHA || SENHA === SENHA_TESTE || SENHA.length < 12)) {
  console.error(`povoar: defina POVOAR_SENHA (no .env do deploy; pelo menos 12 caracteres, não a padrão) para os robôs em ${URL}.`
    + ' Sem ela qualquer um entraria nas contas robo_*. O deploy/instalar-vps.sh gera uma aleatória.');
  process.exit(1);
}

const data = loadGameData();
const CLASSES = Object.keys(data.classes);
const NOMES = ['Aurelio', 'Brisa', 'Caetano', 'Dalva', 'Eitor', 'Fabiola', 'Gaspar', 'Heloisa', 'Iracema', 'Joaquim',
  'Lucinda', 'Matheo', 'Nayara', 'Otavio', 'Petra', 'Quiteria', 'Raimundo', 'Sabrina', 'Tadeu', 'Ursula',
  'Valdemar', 'Wanda', 'Ximena', 'Yago', 'Zuleica', 'Anselmo', 'Benedita', 'Cirilo', 'Damiana', 'Elias',
  'Florinda', 'Gervasio', 'Hilda', 'Inacio', 'Jandira', 'Leopoldo', 'Marcelina', 'Nestor', 'Olimpia', 'Pericles',
  'Rosalia', 'Silvio', 'Teodora', 'Ubirajara', 'Vicencia', 'Wilmar', 'Xavier', 'Yolanda', 'Zacarias', 'Amelia',
  'Bonifacio', 'Clotilde', 'Diogenes', 'Eulalia', 'Fausto', 'Genoveva', 'Horacio', 'Ivone', 'Jeronimo', 'Laurinda'];

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);

// nada derruba o processo: o que escapar de um robô vira uma linha no registro
process.on('unhandledRejection', (e) => log('erro sem tratamento (ignorado):', e?.message ?? e));
process.on('uncaughtException', (e) => log('exceção sem tratamento (ignorada):', e?.message ?? e));

const adj = grafoMapas(data);
const ctx = { data, adj, areas: areasDeCaca(data), mundo: new MapaDoMundo(data, adj), praca: new Praca({ log }), url: URL, senha: SENHA, senhaAntiga: SENHA === SENHA_TESTE ? null : SENHA_TESTE, nomes: NOMES, escala: ESCALA, log, detalhe: DETALHE };

log(`povoando ${URL} com ${N} robôs${ESCALA !== 1 ? ` (relógio do jogo ${ESCALA}x)` : ''}`);
for (let k = 0; k < N; k++) {
  const i = PRIMEIRO + k;
  const nome = NOMES[i % NOMES.length] + (i >= NOMES.length ? String.fromCharCode(97 + Math.floor(i / NOMES.length)) : '');
  new Robo(i, nome, CLASSES[i % CLASSES.length], ctx).viver();
  await sleep(1500); // entram aos poucos
}
