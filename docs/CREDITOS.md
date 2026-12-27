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

## Modelos dos monstros (Quaternius, KayKit e OpenGameArt)

Os monstros (D214) usam modelos animados de vários autores, em `client/assets/monsters/`; o `LICENCA.txt` da pasta diz a origem de cada arquivo.

- **Quaternius (quaternius.com)**, CC0 1.0: Ultimate Animated Animals (lobo, raposa), Easy Enemies (rato, sapo, serpente, aranha), Animated Dinosaurs (estegossauro), Animal Pack Vol. 2 (águia), Animated Mechs (George, Leela, Mike, Stan) e Sci-Fi Essentials Kit (EyeDrone, QuadShell).
- **Kay Lousberg, KayKit (kaylousberg.com)**, CC0 1.0: Mystery Monthly Series (Clanker, 4GTN, Frost Golem, Black Knight, Necromancer, Robot), Character Pack: Skeletons (Rogue, Mage, machado, maça, besta), Character Animations, Dungeon Remastered (pilar, grade) e Prototype Bits (boneco, alvo).
- **OpenGameArt.org**, CC0 1.0: Boar e Robot Enemy Pack (tehbucket), Crocodile (br-n518), Evil Giant Rat e Alien Bug Animated (cdmir), Vampire Bat Animated (Danimal), Limule (Snabisch), High-poly church bell (Lamoot).
- **Roach, game-ready and animated**, de **Danimal** (https://opengameart.org/content/roach-game-ready-and-animated), licença **CC-BY-SA 3.0** (https://creativecommons.org/licenses/by-sa/3.0/): crédito obrigatório; alterado (textura reduzida, clipes cortados e renomeados, normais refeitas). O `roach.glb` continua sob a mesma licença.

O jogo recolore cada modelo por monstro com um material pintado próprio, ajusta o tamanho pelo nível e posto (elite, chefe) e toca as animações dos arquivos. O crédito aparece também na tela **Créditos e licenças** e no `LICENCAS-TERCEIROS.txt`.

## Texturas dos efeitos de habilidade (Kenney, CC0)

As 38 texturas pintadas de `client/assets/fx/` (fumaça, fogo, faíscas, clarões, cortes, símbolos) são do **Particle Pack** de **Kenney (kenney.nl)**, licença **CC0 1.0**; o `LICENCA.txt` da pasta traz o texto original. O jogo as tinge com a cor de cada classe.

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

## Som e música

Todos os efeitos sonoros e toda a música do jogo são **originais**: nada foi gravado, baixado ou tirado de bancos de sons. Cada arquivo de `client/audio/` — efeitos em `sfx/`; notas de sino e de flauta, bordões e percussão do sequenciador em `music/` — é sintetizado do zero por `tools/audio/gerar_sons.py` (Python 3 + numpy, semente fixa por som: duas execuções geram arquivos idênticos byte a byte). As técnicas são todas de síntese: parciais inarmônicas com decaimento exponencial para sinos e metais, ruído filtrado para passos e golpes no ar, corda de Karplus-Strong para o arco, pulso glotal com formantes para grunhidos e uma reverberação curta por convolução com resposta sintética. A música é montada durante o jogo por `client/scripts/audio.gd`, que só sequencia essas notas pré-gravadas.

Para regerar os sons: `python3 tools/audio/gerar_sons.py` (depois abra o projeto no Godot ou rode `godot --headless --path client --import`).

## Ferramentas

- Godot Engine 4.8 (MIT): cliente, exportação e o rasterizador do ícone.
- Node.js e os pacotes `ws` e `pg` (MIT): servidor.
- Caddy (Apache 2.0): proxy TLS e página do jogo na implantação.
