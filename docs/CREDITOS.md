# Créditos

## Modelos de personagem (VRM)

Os personagens jogáveis e os NPCs usam dois modelos VRM de exemplo publicados pelo VRM Consortium no repositório oficial da especificação VRM (`vrm-c/vrm-specification`, pasta `samples/`). Os arquivos foram renomeados de `.vrm` para `.glb` (o VRM é um glTF binário) e ficam em `client/assets/characters/`.

| Arquivo no projeto | Modelo original | Autor / direitos | Licença |
|---|---|---|---|
| `seed_san.glb` | **Seed-san** | **Seed-san model by VirtualCast, Inc.** | VRM Public License 1.0 — crédito obrigatório |
| `pixiv_sample.glb` | VRM1_Constraint_Twist_Sample | (c) 2022 pixiv Inc. | VRM Public License 1.0 — crédito dispensado (mantido por cortesia) |

Permissões conferidas nos metadados gravados em cada arquivo (`VRMC_vrm.meta`): uso como avatar por qualquer pessoa (`avatarPermission: everyone`), uso comercial inclusive por empresas (`commercialUsage: corporation`), redistribuição permitida (`allowRedistribution: true`), modificação e redistribuição de versões modificadas permitidas (`modification: allowModificationRedistribution`) e uso em conteúdo com violência permitido (`allowExcessivelyViolentUsage: true`). Licença: <https://vrm.dev/licenses/1.0/>.

Modificações feitas pelo jogo, em tempo de execução: troca de materiais por cel shading próprio, recolorização de cabelo, olhos e roupa, ocultação do braço robótico e da mochila do Seed-san, animação procedural do esqueleto e peças de equipamento presas aos ossos.

O crédito do Seed-san aparece no rodapé da tela de título, na tela **Créditos e licenças** e no `LICENCAS-TERCEIROS.txt` de cada pacote.

## Modelos do cenário (Kenney, CC0)

As peças prontas do cenário (D200) vêm de quatro kits de **Kenney (kenney.nl)**, licença **CC0 1.0** (domínio público; crédito não obrigatório, mantido por cortesia): **Nature Kit**, **Fantasy Town Kit**, **Castle Kit** e **Graveyard Kit**. Ficam em `client/assets/kenney/<kit>/` (só os `.glb` usados, a textura-paleta `Textures/colormap.png` e o `License.txt` de cada kit). O jogo junta as partes de cada modelo numa malha só, troca os materiais pelo cel shading do cenário e recolore folhas e grama com a paleta de cada mapa. O crédito aparece também na tela **Créditos e licenças** e no `LICENCAS-TERCEIROS.txt`.

## Modelos dos monstros (Quaternius, CC0)

Os monstros (D205) usam modelos 3D animados de **Quaternius (quaternius.com)**, licença **CC0 1.0** (domínio público; crédito não obrigatório, mantido por cortesia), baixados do OpenGameArt.org: **Animated Monster Pack** (https://opengameart.org/content/lowpoly-animated-monsters: Bat, Dragon, Skeleton, Slime) e **Cute Animated Monsters** (https://opengameart.org/content/textured-cute-monster-pack: Alien, Alien_Tall, Bat, Bee, Crab, Cthulhu, Cyclops, Deer, Demon, Ghost, Panda, Skull, YellowDragon, Yeti). Ficam em `client/assets/monsters/` (só os `.fbx` usados — os do primeiro pacote com o prefixo `Lp_` —, a textura de 512 px de cada modelo do segundo pacote e o `License_AnimatedMonsterPack.txt`). O jogo recolore cada modelo por monstro, ajusta a altura pelo nível e posto (elite, chefe) e toca as animações dos próprios arquivos (parado, andar/voar, mordida/ataque, dano, morte). O crédito aparece também na tela **Créditos e licenças** e no `LICENCAS-TERCEIROS.txt`.
## NPCs (Quaternius, CC0)

Os NPCs dos mapas (D206) usam pessoas animadas do **Ultimate Animated Character Pack** de **Quaternius (quaternius.com)**, baixado do OpenGameArt (https://opengameart.org/content/animated-characters-pack), licença **CC0 1.0** (domínio público; crédito não obrigatório, mantido por cortesia). Ficam em `client/assets/npcs/`, só os 21 `.fbx` usados (sem `.blend`, `.obj` nem texturas: as cores vêm dos materiais do próprio arquivo). O jogo escolhe o modelo pelo NPC (ferreiro, armeiro, boticária, barqueira, mestres pela classe...), põe a arma do kit na mão dos mestres, troca o tom de pele e toca as animações do pacote (parado, andando, acenando, apanhando, caindo). O crédito aparece também na tela **Créditos e licenças** e no `LICENCAS-TERCEIROS.txt`.

## Texturas do terreno (ambientCG, CC0)

As texturas do chão (D202) vêm de **ambientCG (https://ambientcg.com)**, licença **CC0 1.0** (domínio público; crédito não obrigatório, mantido por cortesia): **Grass004** (grama), **Ground037** (grama rala com terra), **Ground048** (terra e folhiço), **Ground054** (trilha de terra batida), **Rock030** (rocha) e **PavingStones070** (calçamento das cidades). Ficam em `client/assets/textures/terrain/`, só a cor e, para trilha, rocha e calçamento, o mapa de normais (NormalGL), reduzidas de 1K para 512 px. O crédito aparece também na tela **Créditos e licenças** e no `LICENCAS-TERCEIROS.txt`.

## Ícone

O ícone do jogo é **original**, desenhado para o Cinzas do Meridiano: o sino de bronze que volta a tocar debaixo da terra, rachado de alto a baixo pelo **sulco vermelho** que se abre entre as pedras na abertura, brilhando como brasa, sobre fundo de fuligem com cinzas no ar. A fonte é o vetor `client/assets/icon/icon.svg`; `tools/icone/gerar_icone.gd` desenha com o rasterizador SVG do próprio Godot as versões usadas pelo jogo e pelos pacotes:

| Arquivo | Uso |
|---|---|
| `client/assets/icon/icon_256.png` | ícone do projeto (`config/icon`): janela e barra de tarefas, inclusive no Linux |
| `client/assets/icon/icon_1024.png` | ícone do `.app` do macOS (o Godot monta o `.icns` de 16 a 1024 px) |
| `client/assets/icon/icon.ico` | ícone do `.exe` do Windows (16, 32, 48, 64, 128 e 256 px; gravado pelo `rcedit` na exportação) |
| `deploy/site/icone.png` | ícone da página do jogo |

Para regerar depois de mudar o SVG, na raiz do repositório: `godot --headless --path client --script "$PWD/tools/icone/gerar_icone.gd"`.

## Motor e componentes de terceiros

O cliente é feito com o **Godot Engine 4.8** (licença MIT/Expat), que traz bibliotecas de terceiros: FreeType, HarfBuzz, ICU, ENet, Mbed TLS, zlib, libpng, ThorVG e outras, cada uma com os seus direitos e a sua licença (MIT, BSD, Apache 2.0, FTL, MPL 2.0, OFL, zlib, entre outras). A lista completa e os textos das licenças vêm do próprio motor (`Engine.get_license_text`, `get_copyright_info` e `get_license_info`) e acompanham **cada cópia distribuída** do jogo (D151):

- na tela **Créditos e licenças** do menu inicial (abas Créditos, Godot Engine, Terceiros e Licenças);
- no arquivo **`LICENCAS-TERCEIROS.txt`** dentro de cada pacote da release, gravado pelo próprio executável exportado (`--licenses=arquivo`) com o mesmo texto da tela.

A frase que a licença do FreeType pede na documentação de quem o distribui está nos dois lugares: *Portions of this software are copyright © The FreeType Project (www.freetype.org). All rights reserved.*

O cliente leva também a lista de autoridades certificadoras da Mozilla (`client/certs/ca-certificates.crt`, Mozilla Contributors, **MPL 2.0**; a mesma "CA certificates" que o Godot lista em Terceiros, numa versão mais nova), com que ele confere o certificado do servidor (D179). A tela de créditos cita a lista e o texto da MPL 2.0 está em Licenças.

Os pacotes trazem também o guia (`GUIA.txt`), os termos (`TERMOS.txt`) e a política de privacidade (`PRIVACIDADE.txt`).

A imagem Docker do servidor leva o Node.js (licença MIT, com as licenças dos componentes dele) e os pacotes npm `ws` e `pg` com as suas dependências (MIT e ISC); o texto da licença de cada pacote vai junto, em `node_modules/<pacote>/LICENSE` dentro da imagem.

## Interface

Painéis, molduras, esferas e ícones são **peças pintadas por autores diversos**, recortadas, redimensionadas, recoloridas e montadas por `tools/interface/montar_icones.py` e `montar_paineis.py` em `client/assets/ui/` (`LICENCA.txt` na pasta). Continuam desenhados por código: o mapa e os marcadores dele, as barras finas (XP, grupo, volume), o fundo dos quadrados de item e o setor da recarga.

| Pacote | Autor | Licença | Uso |
|---|---|---|---|
| [Painterly Spell Icons, partes 1 a 4](https://opengameart.org/content/painterly-spell-icons-part-1) | J. W. Bjerk (eleazzaar) | CC BY 3.0 | os 48 ícones de habilidade |
| [Fantasy Icon Pack e Golden Items (Rip/Upgrade)](https://opengameart.org/content/fantasy-icon-pack-by-ravenmore-0) | Ravenmore (dycha.net, ravenmore.itch.io) | CC BY 3.0 | itens e selos |
| [Some modified assets from Fantasy Icon Pack](https://opengameart.org/content/some-modified-assets-from-fantasy-icon-pack-by-ravenmore) | mold, sobre os de Ravenmore | CC BY 3.0 | itens |
| [Handpainted RPG Icons](https://opengameart.org/content/handpainted-rpg-icons) | LudicArts | CC BY 4.0 | itens |
| [Weapon Icons 32x32px Painterly](https://opengameart.org/content/weapon-icons-32x32px-painterly) | Scrittl | CC BY 3.0 | armas |
| [Drawn RPG Inventory Icons (Ardentryst)](https://opengameart.org/content/drawn-rpg-inventory-icons-ardentryst) | Elle Trudgett (c) 2008, github.com/elle-trudgett | CC BY 3.0 | itens |
| [Basic RPG Item Icons (remix)](https://opengameart.org/content/basic-rpg-item-icons-remix) | AntumDeluge, sobre os de yinakoSGA | CC BY 3.0 | itens |
| [Random RPG Icons, parte 1](https://opengameart.org/content/random-rpg-icons-part-1) | HorrorPen | CC BY 3.0 | itens |
| [Game Icons Knight Armor; Fantasy Mage Outfit; Fantasy Things; Staves 2D Weapon](https://opengameart.org/content/game-icons-knight-armor) | CraftPix.net 2D Game Assets | OGA-BY 3.0 | armaduras, vestes e cajados |
| [Armor Icons by Equipment Slot](https://opengameart.org/content/armor-icons-by-equipment-slot-with-transparency) | Clint Bellanger, Blarumyrran, crowline, Justin Nichol | CC0 | armaduras e silhuetas dos encaixes |
| [CC0 Headgear Icons](https://opengameart.org/content/cc0-headgear-icons) | AntumDeluge | CC0 | capuzes e elmos |
| [Fantasy Parchment Set; Fantasy GUI](https://opengameart.org/content/fantasy-gui-0) | MELLE | CC0 | pergaminho dos painéis |
| [Fantasy UI Box](https://opengameart.org/content/fantasy-ui-box) | StumpyStrust | CC0 | painéis |
| [Health Orb](https://opengameart.org/content/health-orb-11) | itsmars | CC0 | esferas de vida e mana |
| [Free Fantasy Game UI, versão 2](https://sungraphica.itch.io/) | SunGraphica | CC BY 4.0 | molduras, aro dourado e enfeites |
| [Lora](https://github.com/cyrealtype/Lora-Cyrillic) | The Lora Project Authors | SIL OFL 1.1 | texto (fontes/Lora-OFL.txt) |
| [Almendra](https://fonts.google.com/specimen/Almendra) | Ana Sanfelippo | SIL OFL 1.1 | títulos (fontes/Almendra-OFL.txt) |

## Som e música

Músicas, ambientes e efeitos são **gravações e composições de autor**, cortadas, misturadas, igualadas em volume e convertidas para ogg por `tools/audio/montar_sons.py` em `client/assets/audio/` (`LICENCA.txt` na pasta). Nada é sintetizado pelo jogo; os sons gerados por código do D80 saíram.

| Pacote | Autor | Licença | Uso |
|---|---|---|---|
| [Fantasy Orchestral Theme](https://opengameart.org/content/fantasy-orchestral-theme) | Joth | CC0 | musica/titulo |
| [Town Theme RPG; Battle Theme A; Crystal Cave (song18)](https://opengameart.org/content/town-theme-rpg) | cynicmusic (The Cynic Project, pixelsphere.org) | CC0 | musica/cidade_ambar, combate, caverna |
| [Medieval: Market Day, The Old Tower Inn, Exploration, The Bard's Tale, Battle](https://opengameart.org/content/medieval-market-day) | RandomMind | CC0 | musica/cidade_feira, cidade_nacar, estrada, alaude, combate_2 |
| [Dungeon Ambience](https://opengameart.org/content/dungeon-ambience) | yd | CC0 | musica/calabouco |
| [Epic Boss Battle](https://opengameart.org/content/boss-battle-music) | Juhani Junkala (SubspaceAudio) | CC0 | musica/chefe |
| [Forest Ambience](https://opengameart.org/content/forest-ambience) | TinyWorlds | CC0 | ambiente/campo |
| [Swamp Environment Audio](https://opengameart.org/content/swamp-environment-audio) | LokiF | CC0 | ambiente/brejo |
| [Wind](https://opengameart.org/content/wind) | IgnasD | CC0 | ambiente/vento; magias de vento e portal |
| [30 CC0 SFX Loops; 80 CC0 RPG SFX](https://opengameart.org/content/80-cc0-rpg-sfx) | rubberduck | CC0 | oficina, canal, vapor; lâminas, pedras, fogo, bichos |
| [RPG Audio; Impact Sounds](https://kenney.nl/assets/impact-sounds) | Kenney (kenney.nl) | CC0 | impactos, sinos, passos em pedra, papel, moedas |
| [RPG Sound Pack; Swishes Sound Pack](https://opengameart.org/content/rpg-sound-pack) | artisticdude | CC0 | golpes no ar, vozes de monstro, magia, tônico |
| [Monster Sound Pack, volume 2; Battle Sound Effects](https://opengameart.org/content/monster-sound-pack) | Ogrebane | CC0 | vozes de monstro, arco e golpes no ar |
| [Magic Spell SFX](https://opengameart.org/content/magic-spell-sfx) | JaggedStone | CC0 | magia sagrada, reforços, portal |
| [Level up, power up, coin](https://opengameart.org/content/level-up-power-up-coin-get-13-sounds) | wobbleboxx | CC0 | efeito negativo |
| [Fantasy Sound Effects Library](https://opengameart.org/content/fantasy-sound-effects-library) | Little Robot Sound Factory (littlerobotsoundfactory.com) | CC BY 3.0 | passos em terra e lama, fanfarras, clique, gruta, rugido, estrondos |
| [Footsteps on different surfaces](https://opengameart.org/content/footsteps-on-different-surfaces) | congusbongus, a partir de gravações de swuing (grama) e Eelke (metal), freesound.org | CC BY 3.0 | passos em grama e metal |
| [Magic SFX Sample](https://opengameart.org/content/magic-sfx-sample) | ViRiX Dreamcore (soundcloud.com/virix) | CC BY 3.0 | estouro de fogo, cura, vento |

Para remontar: `python3 -I tools/audio/montar_sons.py PASTA_DAS_FONTES client/assets/audio` (precisa do ffmpeg e dos pacotes baixados). Para conferir: `godot --headless --path client -s ../tools/audio/conferir_sons.gd`.

## Ferramentas

- Godot Engine 4.8 (MIT): cliente, exportação e o rasterizador do ícone.
- Node.js e os pacotes `ws` e `pg` (MIT): servidor.
- Caddy (Apache 2.0): proxy TLS e página do jogo na implantação.
