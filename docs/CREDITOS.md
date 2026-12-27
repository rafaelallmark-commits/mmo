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

O que não tem par nesses kits (muralha com ameias, torres, portão, fonte, colunas, tronco, toco, barraca, fogueira, placa, vitória-régia, roda) continua sendo de quatro kits de **Kenney (kenney.nl)**, licença **CC0 1.0**: **Nature Kit**, **Fantasy Town Kit**, **Castle Kit** e **Graveyard Kit**, em `client/assets/kenney/<kit>/` (só os `.glb` usados, a textura-paleta e o `License.txt` de cada kit), com uma textura pintada projetada por cima. Arquivo a arquivo em `client/assets/mundo/LICENCA.txt`; o crédito aparece também na tela **Créditos e licenças**.

## Modelos dos monstros (Quaternius, KayKit e OpenGameArt)

Os monstros (D218) usam modelos animados de vários autores, em `client/assets/monsters/`; o `LICENCA.txt` da pasta diz a origem de cada arquivo.

- **Quaternius (quaternius.com)**, CC0 1.0: Ultimate Animated Animals (lobo, raposa), Easy Enemies (rato, sapo, serpente, aranha), Animated Dinosaurs (estegossauro), Animal Pack Vol. 2 (águia), Animated Mechs (George, Leela, Mike, Stan) e Sci-Fi Essentials Kit (EyeDrone, QuadShell).
- **Kay Lousberg, KayKit (kaylousberg.com)**, CC0 1.0: Mystery Monthly Series (Clanker, 4GTN, Frost Golem, Black Knight, Necromancer, Robot), Character Pack: Skeletons (Rogue, Mage, machado, maça, besta), Character Animations, Dungeon Remastered (pilar, grade) e Prototype Bits (boneco, alvo).
- **OpenGameArt.org**, CC0 1.0: Boar e Robot Enemy Pack (tehbucket), Crocodile (br-n518), Evil Giant Rat e Alien Bug Animated (cdmir), Vampire Bat Animated (Danimal), Limule (Snabisch), High-poly church bell (Lamoot).
- **Roach, game-ready and animated**, de **Danimal** (https://opengameart.org/content/roach-game-ready-and-animated), licença **CC-BY-SA 3.0** (https://creativecommons.org/licenses/by-sa/3.0/): crédito obrigatório; alterado (textura reduzida, clipes cortados e renomeados, normais refeitas). O `roach.glb` continua sob a mesma licença.

O jogo recolore cada modelo por monstro com um material pintado próprio, ajusta o tamanho pelo nível e posto (elite, chefe) e toca as animações dos arquivos. O crédito aparece também na tela **Créditos e licenças** e no `LICENCAS-TERCEIROS.txt`.

## Texturas dos efeitos de habilidade (Kenney, CC0)

As 38 texturas pintadas de `client/assets/fx/` (fumaça, fogo, faíscas, clarões, cortes, símbolos) são do **Particle Pack** de **Kenney (kenney.nl)**, licença **CC0 1.0**; o `LICENCA.txt` da pasta traz o texto original. O jogo as tinge com a cor de cada classe.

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

## Som e música

Todos os efeitos sonoros e toda a música do jogo são **originais**: nada foi gravado, baixado ou tirado de bancos de sons. Cada arquivo de `client/audio/` — efeitos em `sfx/`; notas de sino e de flauta, bordões e percussão do sequenciador em `music/` — é sintetizado do zero por `tools/audio/gerar_sons.py` (Python 3 + numpy, semente fixa por som: duas execuções geram arquivos idênticos byte a byte). As técnicas são todas de síntese: parciais inarmônicas com decaimento exponencial para sinos e metais, ruído filtrado para passos e golpes no ar, corda de Karplus-Strong para o arco, pulso glotal com formantes para grunhidos e uma reverberação curta por convolução com resposta sintética. A música é montada durante o jogo por `client/scripts/audio.gd`, que só sequencia essas notas pré-gravadas.

Para regerar os sons: `python3 tools/audio/gerar_sons.py` (depois abra o projeto no Godot ou rode `godot --headless --path client --import`).

## Ferramentas

- Godot Engine 4.8 (MIT): cliente, exportação e o rasterizador do ícone.
- Node.js e os pacotes `ws` e `pg` (MIT): servidor.
- Caddy (Apache 2.0): proxy TLS e página do jogo na implantação.
