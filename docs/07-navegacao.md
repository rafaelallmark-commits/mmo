# 7. Estrutura de navegação

Como o jogador se move entre telas, painéis e mapas. Este documento manda: o cliente (`client/scripts/main.gd`) segue exatamente este fluxo.

## 7.1 Telas (fora do jogo)

```
                ┌──────────────┐
  abrir o jogo →│   TÍTULO     │── Opções ──► [Opções] ──► volta
                │ Jogar · Sair │── Créditos e licenças ──► CRÉDITOS ── Voltar ──► Título
                └──────┬───────┘
                       │ Jogar
                ┌──────▼───────┐
                │   ENTRAR     │── Voltar ──► Título
                │ servidor,    │── Criar conta (mesma tela; teste público: CRIAR CONTA ──► CONFIRMAR E-MAIL)
                │ conta, senha │── Confirmar e-mail ──► CONFIRMAR E-MAIL ──► Confirmar ──► Entrar
                │              │── Esqueci a senha ──► ESQUECI A SENHA ──► Trocar ──► Entrar
                └──────┬───────┘── login recusado: e-mail não confirmado ──► CONFIRMAR E-MAIL (conta preenchida)
                       │           termos novos ──► TERMOS ATUALIZADOS ──► Aceitar e entrar ──► Personagens
                       │ login ok
                ┌──────▼───────────┐
                │  PERSONAGENS     │── Voltar ──► Entrar (desconecta)
                │ lista + prévia 3D│── Baixar meus dados ──► BAIXAR MEUS DADOS ──► Voltar ──► Personagens
                │                  │── Excluir conta ──► EXCLUIR CONTA ──► Título (ou Cancelar)
                │                  │── Criar novo ──► CRIAÇÃO ──► Criar ──┐
                └──────┬───────────┘                    └── Voltar ──────┤
                       │ Jogar                                           │
                ┌──────▼───────┐ ◄───────────────────────────────────────┘ (volta à lista com o novo selecionado)
                │ CARREGANDO   │  nome do mapa + dica
                └──────┬───────┘
                       ▼
                    MUNDO
```

| Tela | Conteúdo | Saídas |
|---|---|---|
| **Título** | logotipo, cena 3D de fundo (ponte ao amanhecer), Jogar, Opções, Créditos e licenças, Sair; no rodapé, a versão inteira do cliente e o protocolo (ex.: "versão 0.4.0-teste.2 · protocolo 3", a mesma que vai no `/bug`) e o crédito dos modelos | Jogar → Entrar; Opções → painel; Créditos e licenças → Créditos; Sair → fecha |
| **Créditos** | abas Créditos (jogo e modelos VRM), Godot Engine (licença do motor e atribuições), Terceiros (componentes do motor, com direitos e licença) e Licenças (textos completos); o mesmo conteúdo do `LICENCAS-TERCEIROS.txt` dos pacotes | Voltar ou **Esc** → Título |
| **Entrar** | servidor, conta, senha; Entrar, Criar conta, Confirmar e-mail, Esqueci a senha, Voltar; erros em vermelho. O campo **Servidor** vem com o último servidor usado para entrar (guardado em `user://opcoes.cfg`) ou, na primeira vez, com o padrão da release; o serviço de contas sai dele: `wss://HOST` → `https://HOST/contas`, com a porta quando houver (`wss://HOST:8443` → `https://HOST:8443/contas`, D183), e `ws://HOST` (desenvolvimento) → `http://HOST:7780`; versão incompatível mostra onde baixar a nova, com um botão que abre a página | sucesso → Personagens; e-mail não confirmado → Confirmar e-mail (conta preenchida); termos novos → Termos atualizados; Voltar → Título |
| **Criar conta** (teste público) | conta, e-mail, senha; caixa de idade e de aceite; links dos Termos e da Política | Criar e receber o código → Confirmar e-mail; Voltar → Entrar |
| **Confirmar e-mail** | explicação, conta, código; Confirmar, Reenviar código, Esqueci a senha, Voltar; dica (validade, lixo eletrônico, limites) | Confirmar → Entrar com o aviso; Esqueci a senha → Esqueci a senha; Voltar → Entrar |
| **Esqueci a senha** | e-mail, Enviar código; código, nova senha, Trocar a senha | Trocar → Entrar; Voltar → Entrar |
| **Termos atualizados** | aviso com a versão nova, links dos Termos e da Política, caixa de aceite; Aceitar e entrar, Não aceito: baixar meus dados, Não aceito: excluir a conta, Voltar | Aceitar → Personagens; os dois "Não aceito" voltam aqui; Voltar → Entrar |
| **Personagens** | até 4 cartões (nome, classe, nível, mapa); personagem selecionado em 3D no centro, girando; Baixar meus dados, Excluir personagem, Excluir conta | Jogar → Carregando (com a conexão caída, o aviso fica na linha de status e Voltar leva a Entrar, D180); Criar novo → Criação; Baixar meus dados → Baixar meus dados; Excluir personagem → Excluir personagem; Excluir conta → Excluir conta; Voltar → Entrar |
| **Baixar meus dados** | o que vem no arquivo, senha, Baixar; depois: caminho do arquivo em `user://dados`, Abrir a pasta, Salvar uma cópia em outro lugar... | Voltar → Personagens (ou Termos atualizados) |
| **Excluir personagem** | aviso (itens, ouro, missões e clã; o depósito da conta fica), nome do personagem, senha da conta, Excluir personagem para sempre, Cancelar | Excluir → Personagens, com o aviso; Cancelar → Personagens |
| **Excluir conta** | aviso, senha, Excluir para sempre, Cancelar | Excluir → Título; Cancelar → Personagens (ou Termos atualizados) |
| **Criação** | 8 classes em dois grupos (Âmbar / Nacre), papel e armas da classe, prévia 3D muda ao escolher, nome | Criar → Personagens; Voltar → Personagens |
| **Carregando** | nome do mapa, dica de jogo; aparece ao entrar no mundo e em cada troca de mapa; uma queda de conexão a fecha | → Mundo (personagem novo: → Abertura) |
| **Abertura** | ~40 s na ponte antes do amanhecer (docs/02, "Abertura"): caravana, primeiro toque, sulco vermelho, a margem que cede e Mara entregando o mapa; legendas, sem interface. Só na primeira entrada de um personagem novo neste computador | Pular (Esc, Espaço, Enter ou botão) ou fim da cena → Mundo, no Posto da Ponte |
| **Opções** | sensibilidade da câmera, mostrar nomes, escala da interface (75% a 150%, prévia na hora; fechar sem salvar volta à anterior; o painel rola quando não cabe), tremor da tela (0 a 100%, padrão 70%) e reduzir clarões (a vinheta de dano vira uma tinta fixa com a vida baixa) (D189); gráficos: modo leve, sombras, tela cheia, limite de quadros (salvos em `user://opcoes.cfg`, junto com o último servidor usado na tela Entrar); volume geral, da música e dos efeitos (salvos em `user://settings.cfg`) | Fechar → tela anterior |

**Esc fora do mundo** faz o mesmo que o botão Voltar (ou Cancelar) da tela aberta (D183): Personagens → Entrar (desconecta, como o Voltar); Criação, Baixar meus dados, Excluir personagem e Excluir conta → a tela de onde se veio (Personagens, ou Termos atualizados nas duas que se abrem de lá); Criar conta, Confirmar e-mail, Esqueci a senha, Termos atualizados e Voltando aos personagens → Entrar; Entrar e Créditos → Título. Com as Opções abertas, o Esc as fecha; no Título e com a tela Carregando por cima, não faz nada. A tela de personagens cabe inteira na janela padrão (1280×720) com 4 personagens e um aviso de duas linhas na linha de status.

**Teclado fora do mundo** (D190): cada tela abre com o foco no botão principal (Jogar no Título e em Personagens; Senha em Entrar, quando a conta já está preenchida; Continuar na pausa; o primeiro controle nas Opções, que devolvem o foco ao Continuar ao fechar); Tab/Shift+Tab andam entre campos e botões, a moldura dourada (`Theme_.focus_style()`) mostra o foco e Enter aperta. O Esc vale também com o cursor num campo de texto (o campo engolia a tecla). **No mundo os botões do HUD não pegam foco** (nada fica marcado depois de um clique, e Espaço/Enter seguem para o jogo e o chat), menos o Reconectar do aviso de conexão perdida, que já abre marcado.

**Escala e tamanho da janela** (D190): o projeto usa `stretch mode = canvas_items` com `aspect = expand` sobre 1280×720, então a interface acompanha a janela e a escala das Opções multiplica por cima. A bolsa, a ficha e o mapa encolhem por igual para caber na área visível (com 16 px de folga) e ficam dentro dela.

## 7.2 Dentro do jogo: camadas

Da mais baixa para a mais alta. Uma camada de cima bloqueia o clique nas de baixo.

| Camada | O que é | Abre / fecha |
|---|---|---|
| 1. Mundo 3D | câmera elevada, personagens, monstros, NPCs, portais | clique: andar, atacar, falar, coletar |
| 2. HUD fixo | vida/mana/XP com os efeitos negativos e o tempo que falta, barra de atalhos (1–8: botões de 104×60 com nome, grau e custo; sem mana o custo fica vermelho, "falta mana (N)"; a dica do mouse traz a descrição da habilidade; a tecla apertada dá um pulinho no botão), medidor de desempenho (**F3**), alvo (com a descrição do monstro), rastreador de missões, painel de grupo, chat; durante o tutorial, a dica do passo atual acima da barra de atalhos (sai da frente enquanto a bolsa, a ficha, o diário, o mapa ou o diálogo de um NPC estão abertos) | sempre visível |
| 3. Painéis | Inventário (**I**), Ficha (**C**), Missões (**J**), Clã (**L**), Mapa (**M**, com o Mapa da Estrada Velha na bolsa) — podem ficar abertos juntos | tecla ou **Esc** |
| 4. Diálogos | NPC (missões, loja, prova de classe, ferreiro), quadro de missões das praças, convites (grupo, troca, clã, duelo), janela de troca, ações sobre outro jogador | clique no NPC, no quadro ou no jogador / **Esc** (fechar a troca a cancela) |
| 5. Menu de pausa | Continuar, Opções, Reportar um problema (abre o chat com `/bug `), Trocar de personagem, Sair para o título, Sair do jogo | **Esc** sem nada aberto |
| 6. Avisos bloqueantes | Você caiu (voltar ao posto; aparece 1,3 s depois da queda, para o jogador ver o próprio corpo cair — o aviso fica no meio da tela, em cima dele) · Conexão perdida (reconectar) | automático |

**Esc** fecha a camada aberta mais alta; sem nada aberto, abre o menu de pausa. O jogo não pausa (é online): o menu só cobre a tela.

**Trocar de personagem** desconecta e volta para Personagens (login refeito automaticamente); enquanto isso fica o painel **Voltando aos personagens**, com a linha de status e Voltar (→ Entrar): uma recusa do login (senha trocada em outro aparelho, servidor reiniciando) ou a queda da conexão aparecem nele (D180). **Sair para o título** desconecta e vai ao Título.

**Reconectar** (aviso de conexão perdida) refaz o login e volta ao mundo. Se o serviço de contas recusar pedindo o código do e-mail ou o aceite de termos novos, o jogo sai do mundo e abre *Confirmar e-mail* ou *Termos atualizados*, com a conexão nova aberta para a próxima tentativa; aceitos os termos, segue para Personagens.

## 7.3 Mapa do mundo

```
 Pedrâmbar ══ ◎ Posto da Ponte ══ A Estrada Velha (1–5) ══ Vau de Nácar
 (cidade Âmbar)  ponta oeste: todos               ║        (cidade Nacre)
                 começam aqui                     ║ trilha do Brejo, nível 5
              Brejo das Bombas (5–9) ═════════════╝
                       ║ nível 9
              Oficina Soterrada (9–12)
                       ║ nível 12 (M3)
              Galerias do Eco (12–16)
                       ║ nível 15 (M3)
              Canais da Eclusa (16–20) ──► A Última Eclusa (calabouço, 2–5 jogadores)
                       ║ nível 20 (Poço de Inspeção, pós-v1)
              A Cava Primeira (20–25)

 Mestres de classe (nas cidades) ──► Arena da Prova (instância solo, nível 10)
```

- Todo personagem começa no **Posto da Ponte**, na ponta oeste da Estrada Velha (17 m do portão de Pedrâmbar, 137 m da ponte de Vau de Nácar); a estrada entre os dois é segura para quem tem nível 2 (D164).
- Todo mapa tem um **posto de guarda** (zona segura e ponto de retorno ao cair).
- **Mapa** (**M**): com o Mapa da Estrada Velha na bolsa (recompensa do tutorial), mostra o mapa onde você está, de cima e com o norte para cima — estradas, áreas bloqueadas, portais com o destino e o nível, NPCs com nome, posto de guarda, você (seta) e o grupo. Vale em todos os mapas; sem o item, a tecla avisa "Você ainda não tem um mapa." Clicar no item na bolsa também abre.
- **Portais** ficam nas bordas, com o destino e o nível mínimo escritos acima; atravessar mostra a tela Carregando.
- Quem sai do jogo volta ao mesmo mapa e posição; quem sai dentro de uma instância volta à porta dela.

## 7.4 Controles

| Ação | Mouse / teclado |
|---|---|
| Andar | clique esquerdo no chão; segurando o botão, o destino segue o cursor (um pedido novo a cada ~0,2 s, só quando o destino muda mais de 1,5 m) |
| Atacar / selecionar | clique no monstro |
| Falar, usar objeto, atravessar portal | clique no NPC, objeto ou anel do portal |
| Selecionar aliado (curas) e abrir as ações (Trocar, Duelar, Grupo, Clã, Sussurrar) | clique em outro jogador; na prova de classe, clique no aprendiz ou no peregrino para escolhê-lo como alvo das curas, escudos e do Juramento |
| Tirar a seleção do alvo | **Esc** (com um alvo selecionado, antes de abrir o menu; se o personagem estava batendo nele, para); sem alvo, golpes em cone ou em linha (Ruptura, Linha Partida, Flecha de Passagem...) saem para onde o cursor aponta |
| Atacar o oponente num duelo | clique nele (fora de duelo, jogador não é alvo) |
| Câmera | botão direito arrastando ou Q/E gira (não gira enquanto se digita num campo de texto); roda aproxima em passos proporcionais (12% da distância, de 8 a 50 m) |
| Atalhos | 1–6 habilidades (a 6ª é a do nível 25; a barra mostra a recarga; depois de cada habilidade há 1 s de recarga global), 7–8 tônicos (o mais forte do seu nível). A habilidade apertada até 0,2 s antes do fim da recarga fica guardada e sai sozinha quando a recarga acaba (só a última; some ao abrir menu, cair, trocar de mapa ou apertar Esc). As teclas valem pela **posição** (ações nomeadas no `project.godot`): num teclado AZERTY ou QWERTZ, 1–8 e Q/E ficam no mesmo lugar |
| Conjuração | habilidades com tempo de conjuração mostram a barra "Conjurando…": fique parado; andar, atacar ou usar item interrompe sem gastar mana |
| Vender e descartar | bolsa (**I**), botão direito no item: **Vender** (com loja, ferreiro ou armeiro aberto; metade do valor) ou **Descartar…** (pede confirmação); item de missão (o Mapa da Estrada Velha e os materiais de coleta das secundárias) não tem essas opções |
| Painéis | I inventário, C ficha, J missões, L clã, M mapa (com o Mapa da Estrada Velha), Enter chat, Esc fechar painel, tirar a seleção do alvo ou abrir o menu (nessa ordem). Com o chat aberto, Esc só solta o campo, e clicar no mundo também; enquanto se digita, nenhum atalho vale |
| Chat | `/g` grupo · `/s Nome` sussurro · `/c` clã · `/convidar Nome` · `/troca Nome` · `/duelo Nome` · `/cla criar Nome SIGLA` · `/cla convidar Nome` · `/cla sair` · `/denunciar Nome motivo` · `/bug texto` (nome antigo com espaço entre aspas: `/s "Ana Maria" oi`) |

## 7.5 Direção gráfica: 3D estilizado com traço de anime

- **Sombreamento em faixas** (cel shading): luz e sombra em degraus nítidos, com a sombra puxando para um tom frio arroxeado em vez de preto.
- **Contorno** escuro e fino em personagens, monstros, NPCs e objetos (técnica de "casca invertida"); o seu personagem tem o contorno na cor da classe, que engrossa com a distância da câmera (2 a 3 pixels também com a câmera afastada), para achar a si mesmo no meio de uma briga.
- **Luz de borda** clara no lado oposto à câmera, para destacar silhuetas vistas de cima.
- **Proporções levemente estilizadas**: cabeça maior, olhos grandes e marcados, cabelo em volume colorido por classe; monstros com formas simples e olhos expressivos.
- **Cores**: saturadas, mas dentro da paleta de ferrugem e nácar (céu do amanhecer de violeta para pêssego, chão ocre, verde-oliva); vermelho reservado para perigo e requisitos não atendidos.
- **Cenário**: relevo suave com colinas além da borda e cordilheira no horizonte; estradas de terra (ruas calçadas nas cidades, trilhos na Oficina); grama que balança ao vento, flores e pedrinhas; árvores, pedras, arbustos, juncos, cristais e engrenagens desenhados exatamente onde o servidor tem colisão (`data/maps.json`, gerado por `npm run gen-scenery`); lagoa com vitórias-régias, leito seco escavado, ruínas da estação com o sino rachado, casa das bombas com chaminé fumegando, esteira da oficina; acampamento com fogueira (luz tremulante e brasas), barraca e bandeira em cada posto de guarda; cidades com muralha, casas e monumento na praça; portais em arco com véu de luz. Céu com nuvens e névoa por mapa (amanhecer na Estrada, neblina esverdeada no Brejo, fumaça alaranjada na Oficina); a névoa é por profundidade, limpa até um pouco além do personagem em qualquer zoom e cheia só no fundo, com névoa baixa sobre a água no Brejo e nos Canais. Embaixo da terra (Galerias do Eco, Cava Primeira, Última Eclusa) não há céu: o fundo é a névoa, o sol é fraco e o chão é de rocha (fria nas Galerias, aquecida na Cava). Contraste e saturação por mapa e brilho (glow) só nos emissivos — cristais, chamas e brasas. Clima no ar por mapa: cinza caindo na Estrada e nos Canais, pólen no Brejo e nas cidades, poeira fria na Oficina, esporos azuis nas Galerias, brasas subindo na Cava e na Última Eclusa, vapor rente ao chão no Brejo e nos Canais (D191).
- **Nada esconde o personagem**: copas, casas e torres entre a câmera e quem joga ficam vazadas.
- **Som e música** (originais, sintetizados por `tools/audio/gerar_sons.py` e tocados por `client/scripts/audio.gd`): sinos, sopros e metal percutido, sem orquestra. A música é composta na hora a partir de notas pré-gravadas — sinos de carrilhão num modo de Ré, frases de flauta de madeira, bigorna, tanque e gongo — sobre um bordão em laço de cada clima: abertura (título), cidade (calma), caça (vento e sinos esparsos; cada mapa com seu modo, ecos nas Galerias, bigorna distante na Oficina), combate (sinos graves em ostinato e percussão, até ~6 s depois da última luta), calabouço e chefe, com crossfade entre eles. O motivo da abertura — o **primeiro toque** (um sino grave) e o **segundo toque** (duas batidas mais agudas) — volta na Última Eclusa como aviso de perigo. No mundo, cada som vem do lado e da distância de onde acontece (ouvinte logo acima do personagem, virado como a câmera); os passos seguem a passada da animação, em terra ou pedra conforme o mapa, e só de quem está perto. Cliques, painéis abrindo e fechando, erros, saque, tônicos, missão concluída, refino e a fanfarra de sinos do nível novo também soam. Volumes em **Opções**. Barramentos (D190): Música → MusicDuck → Master, Efeitos e Interface separados; os avisos de perigo abaixam a música 9 dB por ~1,2 s e o nível novo e a missão concluída, 4 dB, para o sinal ser ouvido. Golpes, impactos e gemidos têm 3 variações (nunca a mesma duas vezes seguidas) e ±1 dB de volume ao acaso; ao sair do combate, a música espera o fim do compasso e marca a volta com um gongo baixo; o limitador final fica em −1 dB.

| | |
|---|---|
| ![Oficina Soterrada](img/18_oficina.png) | ![Brejo das Bombas](img/17_brejo.png) |

**Personagens:** modelos VRM de anime (Seed-san e a amostra da pixiv — créditos em `docs/CREDITOS.md`) com rosto pintado, cabelo e expressões (piscar, sorrir, cara brava ao atacar, careta ao apanhar). Cada classe recolore cabelo, olhos e roupa e ganha equipamento próprio preso aos ossos (`client/scripts/vrm_character.gd`, `client/scripts/gear.gd`). Monstros e cenário continuam montados por código no mesmo estilo (`client/scripts/art.gd`).

## 7.6 Movimento fluido

- **Clique e anda na hora**: o servidor devolve o caminho (A* com pontos de salto desviando de árvores, pedras e casas, em cerca de 1 ms mesmo de canto a canto nos mapas grandes) e o personagem segue imediatamente, acelerando em ~0,35 s e freando suave ao chegar; o marcador mostra o ponto livre mais próximo do clique.
- **Os outros** (jogadores e monstros) são desenhados 150 ms no passado, interpolados entre snapshots com as velocidades que o servidor envia: sem trancos, curvas redondas.
- **Corpo**: a passada acompanha a distância percorrida (sem pés deslizando: o comprimento do ciclo de cada velocidade vem de uma tabela conferida pela sonda, com o calcanhar e a ponta do pé no chão andando menos de 20% do que o corpo anda, de 0,8 a 6,2 m/s; correndo, a coxa balança 45% mais que na curva média, a passada longa de quem corre), troca de andar para correr com a velocidade, inclina para a frente ao arrancar, para trás ao frear e para dentro das curvas; vira devagar (até ~10 rad/s) para onde anda ou para o alvo. Em combate, andando devagar (menos de 2,4 m/s) com o alvo a até 8 m, segue virado para ele e a passada vai de costas (a de frente tocada ao contrário) ou de lado (passos curtos, sem cruzar as pernas), com os braços quietos de lado (D186) — na velocidade normal (5 m/s) e com as lentidões do jogo (até 3 m/s) isso só aparece no arranque e na parada; correndo, o personagem vira para onde corre. Pernas por curvas de ângulos de quadril, joelho e tornozelo medidas em gente andando e correndo, com o quadril na altura que mantém o pé de apoio no chão e os braços balançando opostos às pernas. Parado, fica com o peso numa perna (contrapposto), respira, troca o apoio de vez em quando e olha em volta. Em guarda (com alvo), pé esquerdo à frente, joelhos flexionados, tronco de lado para o oponente e a cabeça compensando o giro para não tirar os olhos dele.
- **Armas na mão**: cada família tem empunhadura própria (mão certa — o arco vai na esquerda —, ponto do cabo na mão, cabo atravessando a palma na diagonal, gume alinhado com os nós dos dedos) e os dedos fecham no cabo. Lança, cajado, machado e espada de duas mãos, dardo, arco, varinha e cetro usam **poses guiadas pela arma**: a pose diz onde a arma fica e as mãos chegam até ela por cinemática inversa, com o cotovelo caindo naturalmente e o giro da mão dividido com o antebraço. Parado, a lança e o cajado ficam com o pé no chão e as armas de duas mãos descansam no ombro; correndo, a lança vai deitada ao lado do corpo e a arma de uma mão com a ponta para a frente e para baixo; na guarda, a segunda mão pega no cabo. O arqueiro estende o braço do arco, puxa a corda até o queixo (a corda acompanha a mão) e solta; o dardo é arremessado por cima do ombro; a varinha aponta como um lápis.
- **Golpes e habilidades** (`client/scripts/moves.gd`, tocados por `vrm_character.gd`): cada um dos 22 tipos de habilidade tem um movimento de corpo próprio, adaptado à família da arma (uma mão com ou sem escudo, duas mãos, lança, arco, azagaia, varinha e cetro, cajado): golpe forte com o preparo atrás da cabeça, passo à frente e o golpe até embaixo (*strike*); varrida larga com a base aberta (*cone_strike*); estocada com passo e o corpo atrás da arma (*line_strike*; no arco, o arco empurrado à frente com a flecha que atravessa); uma volta inteira com a arma estendida e um pulinho (*aoe_strike*); investida que agacha e se lança (*charge*) e salto rápido para trás ou para o lado (*dash*), os dois sem a passada e sem o corpo virar para onde desliza, e o golpe básico que sai no meio deles não os corta (D187); puxão para trás jogando o peso (*pull*); disparo mágico que junta força no ombro e dispara com a outra mão empurrando (*spell*); o foco erguido e baixado contra o chão aos pés (*aoe_spell*), apontando o chão lá adiante (*ground_aoe*; no arco, a chuva com o arco inclinado para o céu; na azagaia, o arremesso em parábola) ou segurado bem alto com o corpo arqueado durante a conjuração e baixado com tudo no fim (*delayed_aoe*); a mão que aponta o alvo e torce (*debuff*); o foco à altura da cabeça e a outra mão aberta para o aliado (*heal*); braços abertos ao alto (*party_heal*); ajoelhar estendendo as mãos e levantar erguendo-as (*resurrect*); punho fechado no peito com a base firme (*buff_self*; com escudo, o punho da arma); a arma erguida ao alto num impulso (*party_buff*); braços abertos e o corpo tenso (*aura_damage*); o brado que bate a arma no escudo e abre o peito (*taunt_area*); a guarda firme com o escudo ou o antebraço à frente (*shield_self*; duas mãos, o cabo atravessado); o selo riscado no ar e empurrado para o aliado (*shield_ally*); e o Juramento, a lâmina em pé diante do rosto e depois o escudo estendido (*guard_ally*). Duas habilidades da mesma classe no mesmo tipo variam o lado e o ritmo: o Talho Sem Fundo e a Sentença da Aurora sobem de baixo pelo outro lado; a Linha Partida é a estocada dupla; a Muralha de Piques são três estocadas abrindo em leque e a Roda do Fosso, um giro inteiro; o Tiro do Espinhal segura a puxada e a Flecha do Sino sai com passo; o Fio Incandescente risca um fio antes de apontar. O ataque básico tem três variações por arma — corpo a corpo na diagonal, na horizontal e de cima (a lança também estoca; a garra soca, faz gancho e rasga de cima), três puxadas até o rosto no arco, três arremessos na azagaia e três disparos com o foco — sem repetir a anterior, e o crítico ganha um giro do corpo antes do golpe (no arco, a puxada mais funda e o recuo). Conjuração com tempo segura a pose até a habilidade sair e solta na hora se for interrompida. Os pés ficam plantados (as pernas resolvem o agachamento e o peso indo à frente; o passo ergue o pé), o pulso fica sempre no arco que a mão alcança naquela empunhadura, a segunda mão desliza no cabo até onde o braço chega, e a troca entre um movimento e outro mistura por 0,16 s. Parado, o personagem vira para o alvo, o ponto ou o aliado da habilidade; a flecha e a bola de energia do ataque básico saem quando a corda solta ou o foco dispara. Vale para os outros jogadores também (os eventos chegam para todos).
- **Corpo inteiro** (D186, `vrm_character.gd`, `world.gd`, `vfx.gd`, `rig.gd`): **tônico** — o evento `drink` (docs/05) faz quem bebeu levar à boca, com a mão livre (a da corda no arco; com escudo no braço, o cotovelo baixo e o escudo de lado), um frasco redondo vermelho (vida) ou azul (mana), o gargalo nos lábios, a cabeça indo para trás no gole; a arma fica na outra mão (a de duas mãos sai do cabo) e uma faísca da cor sobe no fim. **Queda** — caído (`dead`, ou `st` `down` do Caio), os joelhos cedem com os pés plantados, a mão solta a arma (uma cópia dela cai e fica deitada no chão ao lado, do lado da mão da arma), o corpo tomba de lado para o outro lado em volta da borda do corpo, bate e assenta: pernas dobradas, o braço de baixo estendido (com o dorso do antebraço para cima: o escudo deita no chão em vez de entrar nele), o de cima caído à frente do peito com a mão apoiada no chão, a cabeça encostada no chão, olhos fechados e a cor apagada (cópias próprias dos materiais com a variante `*_fx` dos shaders: o renderizador de compatibilidade não tem uniformes por instância). Quem cai no meio de um golpe ou de um gole não salta para a postura: o golpe mistura de volta (0,16 s) e o frasco desce no resto do gole enquanto os joelhos cedem. A saia longa (peça rígida presa ao quadril) inclina para a frente com as coxas, achata quando o corpo está deitado e encurta para a barra não entrar no chão — agachado, ajoelhado ou caído, os joelhos ficam por baixo dela; de pé, andando e correndo fica como era (correndo, a perna da frente ainda escapa pela frente da saia, como antes). Quem aparece já caído na tela aparece deitado, sem a queda — e também o modelo refeito de quem troca de arma ou de mão secundária caído (D187). **Levantar** — levantado por um aliado (`respawn` com `revived` no mesmo lugar), volta pelo mesmo caminho: de lado para agachado (pegando a arma do chão) e de pé, com a arma na guarda enquanto se ergue (o tronco só gira para a guarda depois de sair de deitado). **Renascer longe** (`respawn` no posto de guarda, ou na entrada do calabouço depois da queda do grupo) e **teleporte** (salto de mais de 7 m num snapshot sem investida, salto ou puxão de monstro que o explique: o comando de mestre): o corpo se desfaz em brasas por 0,3 s onde estava (o personagem fica ali até sumir; um gole no meio acaba ali, com o frasco), aparece no lugar novo e se forma dos pés para cima numa coluna de luz — no renascer, formado agachado e então de pé. **Chegada e saída** — o próprio personagem, ao entrar num mapa (portal, prova de classe, calabouço, entrada no jogo), e quem chega depois (`joined`) se formam com o mesmo efeito; quem sai (`left`) se desfaz onde estava. **Monstros** — cada família cai do seu jeito antes de afundar, no mesmo tempo de antes (~2,2 s; o servidor já tirou o monstro do mapa): bicho tomba de lado com as patas chutando e se aquietando, besouro vira de costas num pulinho com as pernas se encolhendo, máquina cede os joelhos e cai de cara com faíscas; o espírito encolhe girando e some subindo em brilhos em ~0,75 s, sem afundar.
- **Capítulo 4**: interações com tempo mostram uma barra de canalização ("não se mova"); a carroça da escolta aparece com a vida em cima e as mensagens da escolta (marcos, emboscadas, quebra, chegada) vão para o chat e para o centro da tela; enquanto a carroça do seu grupo está na rota (também longe de você), a carroça parada do acampamento some, com o losango e o nome, e volta quando a escolta acaba — a carroça de outro grupo não a esconde (D183); respostas de diálogo aparecem como botões no painel do NPC, e o título ganho aparece acima do nome e na ficha.
- **Missões secundárias e diárias**: o **quadro de missões** das praças abre no painel de diálogo a lista do que dá para aceitar no mundo inteiro (título, nível, principal/secundária/diária, com quem falar e em que mapa) e as diárias já feitas hoje, com o tempo até voltarem (00:00 UTC); ofertas diárias aparecem como "(diária)" no NPC e no diário (**J**), e o diário lista as diárias de hoje com quando voltam. Materiais de coleta caem como saque individual comum; na bolsa, a dica e o menu do botão direito dizem que são itens de missão (sem venda nem descarte, e eles não aparecem para guardar no depósito nem para oferecer numa troca); o que cair depois da entrega some ao ser coletado, com o aviso no chat. Na defesa do Joca (2.2), o Joca com a vida em cima toma o lugar do NPC parado (clicar num monstro colado nele ataca o monstro; clicar no lugar vazio ainda abre a conversa), um cronômetro ("Válvula: 2:15") fica no alto da tela e cada onda, a queda e a vitória aparecem no centro; a esteira desgovernada da Oficina usa as mesmas faixas acesas do Custódio, mostradas só a quem está com a missão. Títulos ganhos (respostas e missões) são escolhidos na ficha (**C**), num seletor acima dos atributos.
- **Tutorial** («Três do Outro Lado»): Bento, Ligia e Caio aparecem como moradores (o menino menor), só para quem os resgata, com o nome e a situação em cima ("Ligia (ferida)", e a vida enquanto não está cheia); depois de soltos andam atrás do jogador, com passos próprios, e o que dizem sai num balão sobre a cabeça e no chat. O segundo toque soa com as duas batidas do sino e acende no relevo uma faixa vermelha sob o jogador, que estoura no fim do aviso.
- **Combate**: quem apanha recua um pouco e se encolhe; monstros sem arma dão um bote; no ataque básico corpo a corpo, o número, o clarão, as faíscas, o susto e o empurrão saem quando a arma chega (no golpe comum ~0,23 s depois do evento; no crítico, que gira antes, no máximo 0,28 s), enquanto o ar cortado soa já no começo; nos golpes do jogador ou contra ele, a pose de quem bate e de quem apanha para por 0,05 s (0,1 s no crítico) no contato. Os números estouram com sobrepasso, ficam inteiros por quase meio segundo e se abrem em leque para os lados da tela. Dano recebido acende uma vinheta vermelha nas bordas, proporcional ao dano (no máximo três pulsos fortes por segundo); o crítico do jogador, o dano recebido, explosões e golpes avisados perto dele e a mudança de fase do Custódio fazem a câmera tremer (só eventos do próprio jogador). **Opções** têm "Tremor da tela" (0–100%, padrão 70%) e "Reduzir clarões" (a vinheta vira uma tinta fixa e fraca só com a vida baixa) (D189); o monstro que cai tomba do jeito da família e afunda no chão (o espírito some sem afundar); o jogador caído e o Caio derrubado ficam deitados até se levantar (ver **Corpo inteiro**).
- **NPCs** viram e olham para quem chega perto.
- **Câmera** segue com mola amortecida, olha um pouco à frente de quem corre, suaviza zoom e giro do mesmo jeito em qualquer FPS e não entra nos morros: além do ponto da câmera, o terreno entre ela e o personagem é amostrado e ela sobe depressa (e desce devagar) para a linha de visão passar acima do morro. Depois de um teleporte ou renascer do próprio personagem, corta para o lugar novo em vez de atravessar o mapa. O giro com o botão direito não muda com a escala da interface (D189).

## 7.7 Combate e chefes na tela

- Cada habilidade tem efeito próprio: cortes em arco, flechas e bolas de energia (também nos ataques básicos à distância), leques, faixas, áreas no chão, colunas de cura, bolhas de escudo e espirais de enfraquecimento (`client/scripts/vfx.gd`).
- **Avisos de perigo** vêm do servidor (`warn`): anel âmbar diante da válvula que vai ventilar, linhas vermelhas no piso antes da descarga, círculos que enchem antes de explodir. E soam: o primeiro toque (sino grave) e o assobio de vapor crescendo na válvula que vai ventilar, o segundo toque (duas batidas) antes das linhas; na fase 3 as comportas rangem e o apito da eclusa dispara. A música muda para a do chefe quando a luta começa.
- **Golpes avisados dos monstros** (docs/06, "Mecânicas dos monstros") usam o mesmo aviso, com a forma do golpe: círculo em volta do monstro ou sob os pés da vítima (a área inteira marcada de leve, a borda forte e o vermelho enchendo do centro até o golpe), cone à frente (as duas bordas e o arco acesos, o leque cada vez mais vermelho) ou linha (a faixa com as bordas acesas). As marcações usam vermelho comum, não luz somada, para ler igual na grama clara e na pedra escura, e acompanham o relevo do chão (cada ponto da marcação fica logo acima do terreno ali, então a borda não some numa elevação). O monstro recua, treme e vira para onde vai golpear enquanto prepara, o sino toca no lugar dele (só a até 60 m de quem joga) e, se o golpe for cancelado (`warn_cancel`: monstro atordoado, morto ou fora da luta no meio do aviso), a marcação some. O fim de cada golpe tem efeito próprio: explosão com fumaça (Sapo-Bomba, Escória, vapor da Bomba-Mestra), ondas do grito (Morcego, Mãe do Eco, Selo), choque do fio, faíscas do soldador, rastro da investida e da corrida no trilho. Outros eventos (`mech`): corrente do puxão da Draga, "−N mana" azul na drenagem da Sanguessuga, onda e projétil do eco, anel dos reforços chamados e brilho da troca de pressão.
- **Efeitos negativos** (`debuff`/`cleanse`): sob as barras de vida e mana aparece cada efeito com o tempo que falta (Atordoado, Desorientado, Atolado, Sanguessuga, Selado; o texto do efeito na dica do mouse), com um aviso no centro da tela na primeira vez; sobre o personagem (o seu e o dos outros), um anel que gira — acima da cabeça, no peito ou nos pés. A Alvorada apaga a marca. Lentidão muda a velocidade da previsão do movimento na hora (`speed`), e atordoamento ou puxão param a previsão, para o personagem não seguir andando na tela enquanto o servidor o segura.
- **Quadro do alvo** (alto da tela, 460 px): nome, nível, tipo e vida, a pressão da Bomba-Mestra quando for ela, e a descrição do monstro numa linha — o que ele faz (até 80 caracteres, conferido pelo `validate-data`; o texto inteiro também na dica do mouse). Os avisos do centro da tela e o painel do chefe ficam logo abaixo dele.
- No calabouço, o painel do chefe (alto da tela) diz a fase, a vida e o que fazer agora; as comportas descem de verdade na câmara e o alarme pisca na fase 3.

| | |
|---|---|
| ![Prova de classe](img/21_prova.png) | ![Canais da Eclusa](img/22_canais.png) |

### Prova de classe na tela

- Antes de começar, a conversa com o mestre mostra a prova da classe: nome, tempo, objetivo, a dica e qual habilidade fica emprestada.
- Ao entrar na Arena da Prova, um **painel à esquerda** (abaixo da vida e da mana; o painel do grupo desce para baixo dele) mostra o nome da prova e o tempo que falta, o objetivo, o progresso ("Pilares rompidos: 1/3", "Aprendiz Brás: 300/420", "Alvos derrubados: 9/16"...) com uma barra, o **aviso da vez** em laranja (investida em 3 s, jato de vapor no aprendiz marcado, emboscada no marco, "fora do posto de tiro", a dica do cone da Ruptura) e, nos primeiros 15 s, a dica da habilidade emprestada. Vitória, derrota ou queda fecham o painel.
- A habilidade do nível 10 aparece na barra como **"emprestada"** enquanto a prova durar.
- No chão: os **fossos** do Lanceiro (vala escura com beiradas de pedra), o **posto de tiro** do Vigia (área marcada), as **filas** de bonecos (verdes quando caem inteiras), os **marcos** e o caminho pontilhado do peregrino, os **números dos sinos** da Andarilha (o da vez em âmbar, os feitos em verde) e a **linha de contenção** do Tecelão. As pedras do teto e os jatos de vapor vêm com o círculo de aviso que enche antes de cair.
- Peças da prova com modelo próprio: pilar de pedra com placas rebitadas (as placas caem, com lascas, e aparecem rachaduras incandescentes quando a Ruptura racha), boneco de palha num poste (cai de lado e volta a ficar de pé), alvo pintado sobre rodas, sino num poste que acende quando é a vez, atirador com besta, perseguidor com barbatanas; aprendizes e peregrino como moradores com varinha ou cajado, nome e vida em verde.

| | |
|---|---|
| ![Pilares Blindados](img/24_prova_pilares.png) | ![Fossos do Lanceiro](img/25_prova_fossos.png) |

## 7.8 Social: troca, clã e duelo

- **Troca**: pedido (ações do jogador ou `/troca Nome`) → o outro aceita → cada um clica nos itens da bolsa
  para pô-los na oferta e define o ouro → os dois **travam** → os dois **confirmam**. Qualquer mudança de
  oferta destrava os dois lados e mostra um aviso ("a oferta mudou — confira"). Afastar-se, cair ou mudar
  de mapa cancela.
- **Clã** (**L**): sem clã, o painel mostra o formulário de fundação (nível 10, 500 de ouro); com clã, a lista
  de membros (on-line primeiro, por cargo) e, conforme o cargo, promover/rebaixar, passar a liderança,
  expulsar, convidar e mudar a mensagem do dia. A sigla aparece antes do nome de todos os membros.
- **Duelo**: desafio (ações do jogador ou `/duelo Nome`) → aceite → contagem de 3 s no alto da tela →
  "DUELO contra X" enquanto valer. Clique no oponente para atacar; habilidades de alvo único também valem.
  Ninguém morre: quem chegaria a 0 fica com 1 de vida e perde.
- **Ferreiro**: até +6; a partir de +3 → +4 a cotação mostra o risco ("se falhar, cai para +N") e a caixa
  **Usar Selo de Proteção**.

![Troca travada pelos dois lados](img/social_troca.png)
![Painel do clã](img/social_cla.png)
![Duelo](img/social_duelo.png)
![Ferreiro com risco](img/social_ferreiro.png)
![Armeiro: peças da faixa atual e da próxima](img/armeiro.png)
![Bolsa: menu do botão direito (vender ao último comerciante, descartar) e a barra com 5 habilidades](img/inventario_menu.png)
