# Créditos

## Personagens, NPCs, armas e animações (Quaternius e KayKit, CC0)

Todos os pacotes abaixo têm licença **CC0 1.0** (domínio público; crédito não obrigatório, mantido por cortesia). As peças foram juntadas, convertidas e recoloridas pelas ferramentas de `tools/personagens/`; o detalhe por pasta está em `client/assets/characters/LICENCA.txt`.

| O quê | Pacote | Autor | Origem |
|---|---|---|---|
| Corpos, rostos, cabelos e olhos (`heroes/homem.glb`, `mulher.glb`, `pele_*`, `cabelo_*`, `olhos.png`) | Universal Base Characters (Standard) | Quaternius | <https://quaternius.itch.io/universal-base-characters> |
| Roupas de batedor e de camponês (mesmos arquivos, `ranger_*`, `peasant_*`) | Modular Character Outfits - Fantasy (Standard) | Quaternius | <https://quaternius.itch.io/modular-character-outfits-fantasy> |
| Elmo, chapéu, capa, veste e saia, ajustados aos corpos (`kit_*`) | KayKit: Adventurers 1.0 | Kay Lousberg | <https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0> |
| Animações (`heroes/animacoes.res`), transferidas para o esqueleto dos corpos | Universal Animation Library 1 e 2 (Standard) | Quaternius | <https://quaternius.com> |
| Arco, cajado e algumas de combate (mesmo arquivo) | RPG Characters (nov. 2020) | Quaternius | <https://opengameart.org/content/lowpoly-rpg-characters> |
| Defesa, conjuração longa e golpes de duas mãos (mesmo arquivo) | KayKit: Adventurers 1.0 e Skeletons 1.0 | Kay Lousberg | <https://github.com/KayKit-Game-Assets> |
| Armas, escudos, aljava, livro e frasco (`weapons/armas.res`) | Medieval Weapons Pack (set. 2018), RPG Characters, Fantasy Props MegaKit | Quaternius | <https://opengameart.org/content/lowpoly-medieval-weapons> e <https://quaternius.com> |
| Escudos e armas de aventureiro (mesmo arquivo) | KayKit: Adventurers 1.0 | Kay Lousberg | (acima) |

O crédito aparece também no rodapé do título, na tela **Créditos e licenças** e no `LICENCAS-TERCEIROS.txt` de cada pacote.

## Modelos do cenário (Quaternius, Kenney e iPoly3D, CC0)

O cenário pintado (D214) usa três kits de **Quaternius (quaternius.com)**, licença **CC0 1.0** (domínio público; crédito não obrigatório, mantido por cortesia): **Stylized Nature MegaKit** (árvores, arbustos, flores, relva, cogumelos e pedras), **Medieval Village MegaKit** (casas, telhados, portas, janelas, chaminés, heras, carroças e arcos) e **Fantasy Props MegaKit** (bancas, barris, caixas, lampiões, estandartes, bigorna, caldeirão...). Ficam em `client/assets/mundo/{natureza,vila,aderecos}/` (só os `.gltf`/`.bin` usados, com as texturas em `client/assets/mundo/texturas/`). Os cristais das cavernas são do **Lowpoly Crystals Pack** de **iPoly3D** (https://opengameart.org/content/lowpoly-crystals-pack), CC0, em `client/assets/mundo/cristais/`.

O que não tem par nesses kits (fogueira, cesto de fogo, obelisco, roda e uma pedra dos efeitos) continua sendo de três kits de **Kenney (kenney.nl)**, licença **CC0 1.0**: **Nature Kit**, **Fantasy Town Kit** e **Graveyard Kit**, em `client/assets/kenney/<kit>/` (só os `.glb` usados, a textura-paleta e o `License.txt` de cada kit), com uma textura pintada projetada por cima. Arquivo a arquivo em `client/assets/mundo/LICENCA.txt`; o crédito aparece também na tela **Créditos e licenças**.

## Modelos dos monstros (Quaternius, KayKit e OpenGameArt)

Os monstros (D218) usam modelos animados de vários autores, em `client/assets/monsters/`; o `LICENCA.txt` da pasta diz a origem de cada arquivo.

- **Quaternius (quaternius.com)**, CC0 1.0: Ultimate Animated Animals (lobo, raposa), Easy Enemies (rato, sapo, serpente, aranha), Animated Dinosaurs (estegossauro), Animal Pack Vol. 2 (águia), Animated Mechs (George, Leela, Mike, Stan) e Sci-Fi Essentials Kit (EyeDrone, QuadShell).
- **Kay Lousberg, KayKit (kaylousberg.com)**, CC0 1.0: Mystery Monthly Series (Clanker, 4GTN, Frost Golem, Black Knight, Necromancer, Robot), Character Pack: Skeletons (Rogue, Mage, machado, maça, besta), Character Animations, Dungeon Remastered (pilar, grade) e Prototype Bits (boneco, alvo).
- **OpenGameArt.org**, CC0 1.0: Boar e Robot Enemy Pack (tehbucket), Crocodile (br-n518), Evil Giant Rat e Alien Bug Animated (cdmir), Vampire Bat Animated (Danimal), Limule (Snabisch), High-poly church bell (Lamoot).
- **Roach, game-ready and animated**, de **Danimal** (https://opengameart.org/content/roach-game-ready-and-animated), licença **CC-BY-SA 3.0** (https://creativecommons.org/licenses/by-sa/3.0/): crédito obrigatório; alterado (textura reduzida, clipes cortados e renomeados, normais refeitas). O `roach.glb` continua sob a mesma licença.

O jogo recolore cada modelo por monstro com um material pintado próprio, ajusta o tamanho pelo nível e posto (elite, chefe) e toca as animações dos arquivos. O crédito aparece também na tela **Créditos e licenças** e no `LICENCAS-TERCEIROS.txt`.

## Texturas dos efeitos de habilidade (Kenney, CC0)

As 25 texturas pintadas de `client/assets/fx/` (fumaça, fogo, faíscas, clarões, cortes, símbolos) são do **Particle Pack** de **Kenney (kenney.nl)**, licença **CC0 1.0**; o `LICENCA.txt` da pasta traz o texto original. O jogo as tinge com a cor de cada classe.

### Marcos, rochas, minas, água e cidades (D219)

Peças prontas de outros autores, em `client/assets/mundo/`, convertidas para `.glb` em metros, com malha reduzida e recoloridas pelo jogo. Todas **CC0 1.0**:

| Arquivos | Pacote | Autor |
|---|---|---|
| `ruinas/ (exceto estatua e farol)` | [3TD Fantasy Ruins Pack](https://opengameart.org/content/3td-fantasy-ruins-pack) | hreikin |
| `ruinas/estatua.glb` | [Knight statue](https://opengameart.org/content/knight-statue) | yd |
| `ruinas/farol.glb` | [Statue holding Lightpost](https://opengameart.org/content/statue-holding-lightpost) | Colorado Stark |
| `rochas/pintada_*.glb e texturas/rocha_pintada_*.jpg` | [handpainted style rocks](https://opengameart.org/content/handpainted-style-rocks) | rubberduck |
| `rochas/laje_*.glb` | [Stylized Desert Stones](https://opengameart.org/content/stylized-desert-stones) | FabinhoSC |
| `rochas/penhasco_*.glb e bloco_*.glb` | [Big LowPoly Environment Pack](https://opengameart.org/content/big-lowpoly-environment-pack) | zisongbr |
| `rochas/ponta_*, pontas_*, cascalho_*, mina/, texturas/madeira.jpg e ferro.jpg` | [free mine assets pack](https://opengameart.org/content/free-mine-assets-pack) | rubberduck |
| `agua/barco.glb` | [Medieval Boat](https://opengameart.org/content/medieval-boat) | AnyRPG |
| `cidade/fonte*.glb` | [Medieval Fountains](https://opengameart.org/content/medieval-fountains) | AnyRPG |
| `cidade/barraca, toldo e tenda` | [Medieval Tents](https://opengameart.org/content/medieval-tents) | AnyRPG |
| `cidade/poco.glb e texturas/poco.jpg` | [Covered well](https://opengameart.org/content/covered-well) | Iconoclast |
| `terreno/` | [Modular Terrain](https://opengameart.org/content/modular-terrain) | Keith at Fertile Soil Productions |
| `masmorra/ e texturas/kk_masmorra.png` | [KayKit: Dungeon Remastered 1.0](https://github.com/KayKit-Game-Assets) | Kay Lousberg (kaylousberg.com) |
| `cripta/ e texturas/kk_cripta.png` | [KayKit: Halloween Bits 1.0](https://github.com/KayKit-Game-Assets) | Kay Lousberg (kaylousberg.com) |
| `hexa/ e texturas/kk_hexa.png` | [KayKit: Medieval Hexagon Pack 1.0](https://github.com/KayKit-Game-Assets) | Kay Lousberg (kaylousberg.com) |

## Texturas do chão e da água (OpenGameArt, CC-BY 3.0 e CC0)

Texturas pintadas à mão, reduzidas para 1024 px, em `client/assets/mundo/texturas/`; o jogo aproveita o desenho da pincelada e pinta com a paleta de cada mapa:

| Arquivo | Origem | Autor | Licença |
|---|---|---|---|
| `chao_grama.jpg` | [Hand painted materials](https://opengameart.org/content/hand-painted-materials) | **Oiva Kahri** | **CC-BY 3.0** (https://creativecommons.org/licenses/by/3.0/), crédito obrigatório |
| `chao_relva.jpg` | [Groundcover](https://opengameart.org/content/groundcover) | Starry Skydancer | CC0 1.0 |
| `chao_trilha.jpg` | [Handpainted stone way texture](https://opengameart.org/content/handpainted-stone-way-texture) | MELLE | CC0 1.0 |
| `chao_calcada.jpg` | [4 hand painted ground textures](https://opengameart.org/content/4-hand-painted-ground-textures) | Drummyfish | CC0 1.0 |
| `chao_rocha.jpg` | [Brushed rocks](https://opengameart.org/content/brushed-rocks) | Starry Skydancer | CC0 1.0 |
| `chao_caverna.jpg` | [Handpainted stone texture](https://opengameart.org/content/handpainted-stone-texture) | MELLE | CC0 1.0 |
| `agua.jpg` | [Hand painted water texture 2k](https://opengameart.org/content/hand-painted-water-texture-2k) | PamNawi | CC0 1.0 |
| `lava.jpg` | [Hand Painted Texture Pack 1](https://opengameart.org/content/hand-painted-texture-pack-1) | **Chloe Wolfe / Cairo Creative Studios** | **CC-BY 3.0** (https://creativecommons.org/licenses/by/3.0/), crédito obrigatório |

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
| [Monster Sound Pack; Battle Sound Effects](https://opengameart.org/content/monster-sound-pack-volume-1) | Ogrebane | CC0 | vozes de monstro, arco e golpes no ar |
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
