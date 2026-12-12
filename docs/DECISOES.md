# Decisões

## 2026-12-08 — Respostas das 20 perguntas
Ver tabela em `GDD.md`. Pontos que fogem da recomendação inicial:
- **Tom:** sério, seinen, sem censura (resposta livre do usuário).
- **Combate:** direcional em 4 direções (em vez de híbrido).
- **Batalhas:** depende da cena; lutas pequenas até ~20, guerras com 100+.
- **Desmembramento:** adiado por pedido do usuário (2026-12-08); pode voltar num marco futuro.
- **Arte:** só CC0, sem modelagem no Blender.

## 2026-12-08 — Diálogo com 4 falas e ícones de impacto
- **Pedido do usuário:** nas conversas, o jogador sempre escolhe entre **4 falas**, cada uma com ícones mostrando o impacto no jogo (reputação, memória do NPC etc.). Detalhes em `GDD.md`, seção "Diálogo".
- **Decidido por Claude (pode mudar):** ícones mostram o que muda e para que lado, sem número exato; falas bloqueadas aparecem apagadas com cadeado e motivo; ícones podem ser escondidos nas configurações; teclas 1–4 e botões de face/direções no controle.

## Técnicas (decididas por Claude)
- GDScript tipado, sinais via autoload `EventBus`, estado global em `GameState`.
- Dados em Resources `.tres` (itens, tropas, facções, missões, personagens).
- Renderer Forward+.

## 2026-12-08 — M0 Fundação (técnicas)
- Física 3D: **Jolt** (padrão do Godot 4.6+).
- Input map: `move_*`, `look_*`, `sprint`, `jump`, `interact`, `attack`, `block`, `camera_toggle` (V), `pause` (Esc), com teclado/mouse e controle.
- Testes: `godot/tests/unit/test_*.gd` estendem `TestCase`; `tools/run_tests.ps1` roda tudo headless e falha também em `SCRIPT ERROR`.
- Arquivos `.uid` do Godot vão para o git (recomendação do Godot 4.4+).
- `PROMPT-GRAND-KINGDOM.md` fica **fora do git** por enquanto (brief pessoal; a lore já está em `docs/lore/`). Confirmado pelo usuário em 2026-12-08.
- Identidade git local: nome `murilao`, e-mail noreply do GitHub (não expõe o e-mail pessoal).

## 2026-12-08 — M1 Pé na estrada (técnicas)
- Cenário de estilo gerado por código (`village_stage.gd`) com primitivas, sem assets externos; semente fixa (1187) para ficar sempre igual.
- Shader toon próprio (2 degraus, sombra lilás, brilho de borda) + contorno por casco invertido só em peças de destaque.
- Camadas de física: 1 "mundo", 2 "jogador". A câmera (`SpringArm3D`) só colide com o mundo.
- Ação nova no input map: `crouch` (C / clique do analógico direito).
- Velocidades: andar 3,2 m/s, correr 6,5 m/s, agachado 1,6 m/s, pulo baixo (3,6 m/s para cima).
- "Interagir" fica para quando houver algo com que interagir (M3/M5).

## 2026-12-08 — Melhoria de qualidade visual
- **Pedido do usuário:** o estilo estava certo, mas a qualidade baixa (personagem com "marca de rascunho"). Subir a qualidade de tudo, principalmente do personagem, num 3D cartoon liso e caprichado, com personagens únicos do jogo.
- **Escolha do usuário (opção A):** usar corpo base e animações CC0 da Quaternius como base e fazer por cima o visual do jogo. Os dois downloads foram aprovados por ele.
- **Decidido por Claude (pode mudar):**
  - Contorno virou pós-processo em tela (profundidade + normal), no lugar do casco invertido.
  - Estrada pintada pelo shader do chão em vez de blocos; grama, flores e trigo com vento em MultiMesh.
  - Roupas geradas por código a partir do próprio corpo (`ClothBuilder`), sem Blender, mantendo a regra de não modelar fora do jogo.
  - Texturas de pele da Quaternius removidas (pele lisa, rosto limpo de 16 anos); corpo afinado por osso para o físico da ficha.
  - Velocidades de andar/correr do M1 mantidas; a animação mistura andar, trote e corrida pela velocidade para o pé não escorregar.

## 2026-12-08 — M2 Criação de personagem
- **Decidido por Claude (pode mudar):**
  - O jogo abre na tela de título (cena principal virou `scenes/menu/title_screen.tscn`); "Continuar" abre o save mais recente.
  - Saves em **JSON** (`user://saves/slot_1..3.json` e `slot_auto.json`), não em `.tres`: um `.tres` pode carregar script e rodar código, um save baixado da internet não deve poder. A ficha continua um Resource (`CharacterSheet`) e o Murilo fica salvo como `.tres` em `godot/data/characters/`.
  - Gravação segura (arquivo temporário e depois troca) e campo `version`; migração passo a passo (v0 → v1). Save de versão mais nova é recusado.
  - 3 espaços + autosave. O menu de pausa (Esc) salva no espaço escolhido.
  - Corpo feminino e cabelos novos copiados do pacote Quaternius já aprovado (sem download novo).
  - Roupa muda de cor pela classe social (`Palette.OUTFITS`); o corte é o mesmo para todos por enquanto.
  - Regras de trava: "Veterano" de luta pede 20+ anos; "Fita da irmã" pede irmãos; segredo "Sabe ler e esconde" pede o ofício de leitura. Ao mudar uma escolha que quebra outra, a outra volta para uma opção válida.
  - Valores de começo por classe: camponês 7 cobres, órfão 2, ferreiro 15, caçador 10, mercador 60, nobre 1 prata e 50 cobres. Partir "por fome" corta o dinheiro pela metade.
  - Barba por fazer pintada na pele (cor de vértice), barba cheia com malha própria.

## 2026-12-08 — M3 Primeiro sangue
- **Escolhas do usuário (1A, 2A, 3A, 4A, confirmadas em 2026-12-08):** direção do golpe pelo movimento do mouse (analógico direito no duelo); bloqueio manual e direcional; duelo com o Dagan em melhor de 3 rodadas com espada de madeira, perder não acaba o jogo mas ele lembra; sem escudo no M3 (entra com o equipamento no M4).
- **Decidido por Claude (pode mudar):**
  - Direção = lado de onde o golpe sai, visto por quem ataca; quem defende bloqueia o lado espelhado (golpe da esquerda chega pela direita). A mira mostra em vermelho por onde vem o golpe.
  - Aparar: bloqueio levantado (ou trocado de lado) até 0,22 s antes do golpe chegar (+0,1 s com Esgrima 100). Quem é aparado fica aberto 0,85 s.
  - Segurar o golpe armado bate até 25% mais; dá para fintar trocando para o bloqueio.
  - Stamina: 80 + 5 por ponto de Vigor; golpe 14, bloqueio 10 (vezes o peso da arma), chute 18, finta 6; volta 24/s depois de 0,7 s sem gastar (metade bloqueando).
  - Chute (F / botão Y): quebra a guarda de quem está bloqueando.
  - Dano: base da arma × (força, Esgrima, golpe segurado) × (1 − armadura do tipo). Espada de madeira: impacto 18 de lado e 14 na estocada.
  - Esgrima sobe pelo uso: prática por acerto, bloqueio e aparada; cada ponto pede um pouco mais de prática. A prática fica no save (`skill_xp`, campo novo opcional: saves antigos abrem sem ele).
  - Golpes animados por IK (TwoBoneIK3D do Godot no braço e na perna) e giro do tronco por código, por cima das animações CC0 já aprovadas; a arma é feita por código. Nenhum download novo.
  - Dagan: lê o golpe e bloqueia o lado certo ~68% das vezes, com reação de 0,14–0,34 s; chuta quem fica bloqueando mais de 1 s; recua quando cansa; ataca pelo lado que o jogador não guarda. Tapa-olho e cicatriz feitos como marcas de NPC (não aparecem na criação).
  - Pátio de treino ao lado da estrada, perto do começo (centro em x −20, z 12). Sair do pátio no meio da luta conta como fuga.
  - Física: camada 3 "npc"; o jogador colide com mundo e NPCs.

## 2026-12-09 — M4 Feridas e ferro
- **Escolhas do usuário (1A, 2A, 3A, 4B, confirmadas em 2026-12-09):** escudo cobre o lado escolhido e os dois vizinhos, botão direito levanta o escudo e o esquerdo ataca com a espada, F com escudo vira empurrão; briga em dois grupos de até 10, você num deles; atadura para o sangramento e curandeira paga para osso, ferida grave e infecção; peso tem limite duro: além da capacidade não dá para pegar mais nada (o que vem de casa entra sempre).
- **Decidido por Claude (pode mudar):**
  - Itens em `data/items/*.tres` (`ItemData`); o que o jogador carrega fica no `Inventory` (entradas com desgaste e quantidade) dentro do `GameState`. Preços em cobres, base do conserto (35% do valor pelo desgaste todo).
  - Save versão 2: `items` (só nomes) virou `inventory`; saves antigos são convertidos (mesmos pertences, mais a espada de treino e 3 ataduras). Feridas e cicatrizes também vão para o save.
  - Todo recruta começa com espada de treino e 3 ataduras. O equipamento das levas (gambeson, elmo, escudo de treino, usados a 80%) sai uma vez na bancada do armeiro.
  - Capacidade: 20 kg + 4 por Força. Acima disso: −60% de velocidade por 100% a mais (mínimo 45%), sem correr, +80% de fôlego gasto. Armadura vestida: −10% na recuperação do fôlego a cada 6 kg.
  - Onde o golpe pega sai da direção: de cima, mais cabeça; de lado, braço e tronco; estocada, tronco e perna. Armadura vale por parte (elmo na cabeça, gambeson no tronco e braços; perna sem armadura por enquanto).
  - Feridas: golpe abaixo de 6 de dano não abre ferida. Grave a partir de 25% da vida (corte), 22% (furo); pancada de 22% no braço ou perna quebra o osso. Corte leve para de sangrar sozinho; grave só com atadura. Grave sem tratamento não sara, limita a vida (−12% cada) e infecciona em ~8 minutos (febre: −25% de vida e menos fôlego). Tratada, sara em 10 minutos de jogo e vira cicatriz.
  - Vida volta sozinha devagar (1,5/s depois de 6 s sem apanhar) até o limite das feridas.
  - Desmaiar sangrando fora de luta do pátio: acorda com 25% da vida, enfaixado, e perde todo o dinheiro (GDD, decisão 16). Equipamento fica (perder equipamento entra quando houver inimigos de verdade).
  - Curandeira: tala 6 cobres, ferida grave 3, infecção 4. Arranhão ela enfaixa de graça.
  - Briga: 19 recrutas com fichas sorteadas (semente fixa) entram no pátio um por quadro; assistem ao duelo encostados na cerca. No máximo 2 golpeando o mesmo alvo ao mesmo tempo. Tempo máximo 150 s (empate). Prêmio 3 cobres.
  - Sem arma: punhos (impacto fraco). Escudo, elmo e gambeson feitos por código; com elmo o cabelo fica escondido.
  - Teclas novas: I/Tab inventário, B atadura, R briga das levas.

## 2026-12-09 — M5 A Companhia do Vau
- **Escolhas (perguntadas ao usuário; feitas com a recomendada até ele responder):** 1B mérito sem número (o diário mostra uma frase do sargento); 2A o mundo para durante a conversa; 3A recusar a taxa de cama vira briga de verdade com os irmãos Pell; 4A nesta etapa só dá para subir até Soldado de Linha.
- **Decidido por Claude (pode mudar):**
  - Conversas escritas como dicionários em `godot/data/dialogues/*.gd` e montadas em Resources (`DialogueData`, `DialogueNode`, `DialogueChoice`); cada fala tem lista de efeitos `{tipo, alvo, valor}`. Os ícones saem só desses efeitos (`DialogueEffects.icons`).
  - Condições em texto curto (`quest:alistamento=ativa`, `mem:wim:prometeu`, `merit>=6`, `temp:esquentado`, `skill:fala>=30`...), que também geram o motivo do cadeado.
  - Variação de texto pela ficha na ordem: temperamento, fé, classe, reino, motivo, segredo, sexo. Marcas `{nome}`, `{sobrenome}`, `{masc|fem}`.
  - Teste de habilidade: 50% quando a habilidade iguala a dificuldade, ±2,5% por ponto (mínimo 10%, máximo 95%). Fala sobe pelo uso, mais quando falha.
  - Mérito: alistar sem enrolar +1, aceitar as ordens +1, aguentar o duelo +1 (ganhar +2), aguentar a briga +1 (ganhar +1), relatório honesto +1, resolver a taxa +1 ou +2, contar ao Sir Edric das listas +2; fugir −2, mentir ao sargento sobre o suborno −3. Promoção com 6. Só a primeira vez de cada coisa conta.
  - Save: campos novos opcionais (`rank`, `merit`, `npc_memory`, `relations`; missões ganham `kind`, `state`, `stage` e `log`). Saves antigos abrem e ganham a missão de alistamento. Sem mudar a versão do save.
  - Configuração dos ícones fica em `user://settings.cfg`, fora do save.
  - Personagens novos feitos com a mesma ficha do jogador (`CharacterSheet`), com roupas novas só de NPC (hábito do frei, túnica da tropa, cavaleiro). Arma nova: porrete de carvalho (impacto).
  - Teclas novas: 1 a 4 (falas), J (diário).

## 2026-12-09 — M6 Mundo vivo
- **Escolhas do usuário (1A, 2A, 3A, 4A, confirmadas em 2026-12-09):** 1 dia de jogo = 48 minutos reais; reputação das facções só em palavras; sem fome (comida só devolve fôlego e vida); pego roubando leva multa ou chibatadas e perde reputação.
- **Decidido por Claude (pode mudar):**
  - Tempo no `GameState` (`day` + `minute`); contas em `Calendar`. Começa às 8h do 1º dia do Outono. Estações de 12 dias. Nascer e pôr do sol mudam com a estação.
  - Clima em `Weather`, sorteado pela semente do jogo + dia + bloco de 4 horas (o save só guarda a semente). Metade das vezes repete o bloco anterior. Neve só no inverno; neblina só até o meio-dia. O primeiro dia tem sol até a tarde.
  - Neve, chuva e estação vão para os shaders por variáveis globais (`season_tint`, `snow_amount`, `wetness`); copas das árvores trocam de cor no outono e no inverno. Chuva e neve são partículas que seguem a câmera.
  - Facções em `Factions`: companhia, valdoria, povo, clero, graumark. Degraus em palavras: −60/−25/−5/+5/+25/+60. Preço com quem é da facção: −10% a +30%.
  - Mercado em `Market`: preço = valor × região × estação × escassez (raiz de normal/atual, 0,7 a 2,5) × reputação × Comércio (−0,25% por ponto). Venda paga 40% (+0,2% por ponto de Comércio, até 65%). Estoque e bolsa voltam 1/3 do que falta por dia. Regiões além de Aldermarch já têm preço (Tornemor cercada: comida 2,6×) para o mapa de viagem do M8.
  - Soldo de manhã com 25% de chance de atrasar. Taxa de cama de 2 cobres a cada 7 dias depois de pagar uma vez.
  - Testemunhas: 15 m de vista com sol, cone de 120°, ouve colado (1,8 m). Agachar ×0,6; Furtividade até −40%; noite até ×0,35; neblina ×0,5.
  - Save: campos novos opcionais (`minute`, `world_seed`, `market`, `soldo_owed`), sem mudar a versão. Saves antigos ganham as facções novas.
  - Personagens novos: Gunilde (vivandeira) e Guarda Orrin, feitos com a ficha. Itens novos: pão, carne seca, cerveja, capa de lã. Tecla nova: T (esperar).

## 2026-12-10 — M7 A cavalo
- **Escolhas do usuário (1A, 2A, 3A, 4A, confirmadas em 2026-12-10):** cavalo com inércia e marchas (W/S, A/D rédeas, Shift espora, fôlego do cavalo); golpe a cavalo pela direção do mouse com dano pela velocidade e tranco no braço contra escudo; lança abaixada no botão direito, só a galope, mira, derruba e pode quebrar, com quintana e argolas para treinar; cavalariço Bertram empresta o Castanho depois de uma missão curta (cavalo próprio no M8).
- **Decidido por Claude (pode mudar):**
  - Regras em `HorseRules` (`godot/scripts/mount/horse_rules.gd`). Velocidades: passo 1,8, trote 4,2, galope 8, disparada 11 m/s; ré 1,1. Aceleração 3,2 e freio 6,5 m/s². Curva de 120°/s parado até 40°/s na disparada.
  - Fôlego do cavalo 100: parado +12/s, passo +8, trote +2, galope −5, disparada −13. Abaixo de 18 não passa do trote. Montaria reduz o gasto em até 30% e dá até +8% de velocidade.
  - Golpe montado: bônus até +90% pela velocidade de encontro (de frente conta toda, de lado 70%, se afastando nada) e +0,7 m de alcance. Bônus acima de 55% num escudo dá tranco de 1,6 s.
  - Carga: lança só conta acima de 6 m/s. Dano base 34 (Força, Montaria e mira somam). Abaixar leva 0,55 s e gasta 4 de fôlego/s. Quebra: 12% + até 30% pela velocidade + até 15% pela mira, no máximo 60%. Quem segura no escudo perde fôlego e cambaleia; sem escudo leva furo no tronco e cai.
  - Atropelar a partir de 3,6 m/s. Cair da sela: chance pela força do tranco, menos pela Montaria (3% a 90%); queda tira 5 de vida.
  - Quintana: acerto em cheio até 14 cm do meio; giro de 2,2 a 9,5 rad/s pela distância e velocidade. Argolas: tolerância de 16 cm + 8 cm pela Montaria; voltam em 6 s.
  - Montaria sobe com uso (andar a cavalo, acertos, cargas).
  - Cavalo (`HorseModel`) feito todo por código, com animação de passo/trote/galope por tabela de fases; cavaleiro usa a animação "Driving" do pacote UAL já aprovado e um modificador de esqueleto (`RidePose`) que abre as pernas na sela.
  - Lança de freixo: alcance 2,6, peso 3,5 kg, 60 de durabilidade, valor 40. Tecla nova: X (trocar espada/lança).
  - Sem conversa, duelo, briga ou dormir em cima do cavalo.

## 2026-12-10 — M8 Estrada para o leste
- **Escolhas de Claude pelas opções recomendadas (o usuário pode trocar):** mapa de viagem em pergaminho 2D na tecla M, com exércitos andando e o tempo passando na viagem (alternativa: mapa 3D em miniatura); 3 regiões novas feitas por código mais um trecho de estrada para os encontros (alternativa: uma região só, mais detalhada); ordens geradas num quadro ao lado do sargento (alternativa: cada NPC pede ordens na conversa); cavalo próprio comprado do Mestre Yesun num curral a oeste do pátio, com troca (alternativa: feira de cavalos no Vau Cinzento, ou o Bertram vender o Castanho a prazo); viajar de qualquer lugar pelo M (alternativa: só pelo marco da estrada).
- **Decidido por Claude (pode mudar):**
  - Mapa em `WorldMap` (`godot/scripts/travel/world_map.gd`). Estradas: Aldermarch–Vau 24 km (perigo 0,12), Vau–Marco 30 km (0,34, mata), Marco–Acampamento 32 km (0,30, fronteira). A pé 4 km/h; a cavalo 7 km/h × velocidade do cavalo. Caminho por Dijkstra.
  - Exércitos: cerco de Konrad parado em Tornemor; batedores de Graumark rodando Acampamento–Marco–Vau a cada 5 dias; coluna de Valdória Aldermarch–Acampamento a cada 8 dias. Batedores a menos de 70 px do trecho somam +0,25 de perigo; noite ×1,3.
  - Encontros em `Encounters`: chance = perigo × (horas/7, entre 0,3 e 1,5), ×0,75 a cavalo, no máximo 90%. Sorteio fixo pela semente, dia, meia hora e trecho. Pedágio = metade da bolsa (3 a 30 cobres). Fugir: a pé 30% (10% contra batedores), +0,3% por ponto de Furtividade, a cavalo 80% × velocidade (−25% contra batedores). Ameaçar e se esconder usam Fala e Furtividade (50% quando a habilidade iguala a dificuldade); se esconder a cavalo tem −15 pontos (Furtividade 30 dá 35%).
  - Perder a luta da estrada (GDD, decisão 16): acorda com 25% de vida, sem a bolsa; bandidos levam o item mais valioso não equipado, desertores levam a comida.
  - Ordens em `Orders`: 3 por período de 2 dias, sorteadas pela semente. Despacho: 4 + 0,25 cobre/km, prazo pelo tempo a pé ×2. Mantimentos: 3 a 6 de pão, carne seca ou peixe seco, paga 1,5× o preço local + 4. Caça: 15 a 25 cobres, o trecho força o encontro com bandidos. Entregar dá +1 mérito e +2 (caça +3) de reputação com a companhia; perder o prazo −1 mérito e −2.
  - Ausência: alistado, mais de 2 dias fora de Aldermarch sem ordem ativa custa −1 mérito e −2 com a companhia por dia.
  - Cavalos em `HorseMarket`: pangaré ~95, rocim ~200, palafrém ~420, corcel de guerra ~4200 cobres (±10%), 4 por semana com pelagens diferentes. Comércio dá −0,2% por ponto. Troca paga 45% do preço. Arreio de couro simples (o azul de Valdória é só da companhia).
  - Regiões montadas longe de Aldermarch na mesma cena (Vau em x=1000, Marco 2000, Acampamento 3000, estrada 4000); Aldermarch some quando se está fora. Gente nova feita com a ficha (`CharacterSheet`): Hanne, Brannoc, Corvin, Ulf, Haskel, Lenz, Yesun, bandidos e batedores (roupas novas só de NPC: bandido e Graumark).
  - Save: campos novos opcionais (`region`, `road`, `orders`, `own_horse`, `away_days`), sem mudar a versão. Save antigo começa em Aldermarch.
  - Itens novos: peixe seco e despacho selado. Tecla nova: M (mapa).

## 2026-12-10 — M9 Guerra
- **Ideias do usuário aplicadas:** soldados em esquadrões que seguem um líder (só o esquadrão escolhe o caminho); LOD pela distância da câmera (contorno some, sombra simples, animação em taxa menor); cerco por fases (aríete e escadas sob flechas, portão, praça central).
- **Escolhas do usuário (2026-12-10):** manda quem tem a patente mais alta e mais mérito entre os presentes (você manda na sua lança e nos esquadrões cujo oficial supera; o resto segue o Marechal); batalhas só em guerra ou invasão, sem horário, no ritmo do jogo; no começo a pé, e com patente e mérito dá para escolher a cavalo; sem salvar no meio da batalha.
- **Escolhas de Claude pelas opções recomendadas (o usuário pode trocar):** a sua lança segue você por padrão; a fase 3 do cerco começa com um corte para dentro do portão (alternativa: entrar andando); promoção até Sargento por mérito de guerra.
- **Decidido por Claude (pode mudar):**
  - Regras em `WarRules` (`godot/scripts/war/war_rules.gd`), lança em `Troops`, esquadrão em `Squad`, batalha em `Battle` (montada longe, em x=5000).
  - Moral começa em 100, foge abaixo de 20. Perdas pesam 70 (proporcional ao tamanho), líder caído −10, vizinho em fuga −5, inimigo em fuga +8. Liderança perto (15 m) segura a moral.
  - Flechas: 42 m/s, alcance 12 a 80 m, dano 26, um tiro a cada 3,6 a 5,2 s; erro cresce com a distância e cai com a habilidade Arco. Escudo erguido de frente segura; parede de escudos segura quase tudo; ameias seguram 45% na muralha; a equipe do aríete fica debaixo do teto.
  - LOD: perto até 22 m (no máximo 14 soldados), longe acima de 50 m, folga de 3 m. Animação a cada 1/4/10 quadros, decisão a cada 2/3/6.
  - Cerco: portão 100 de vida, aríete com 6 homens anda 1,2 m/s e bate a cada 2,8 s (7,5 de dano com equipe cheia); escada leva 6 s para subir com 2 homens no pé, um homem sobe a cada 1,4 s; praça tomada em 15 s sem defensor a 9 m.
  - Lança: recruta 3, soldado 5, veterano 6, cabo 10, sargento 16. Infante 24 cobres e 1/dia; arqueiro 34 e 2/dia. Mérito de guerra: veterano 10, cabo 15, sargento 22, uma patente por batalha.
  - Saque: 14 cobres na 1ª vitória, 6 nas seguintes, +2 por abate seu. Cair na batalha não mata: acorda no acampamento com 25% de vida, com a bolsa.
  - Guerra em `Campaign` (`godot/scripts/war/campaign.gd`): invasão a cada 5 a 8 dias (a primeira em 2 a 4), a qualquer hora; o exército espera 18 h (cerco 30 h). Sem você, Valdória vence 55% das invasões e 35% dos cercos, e você perde 1 de mérito se estiver alistado. Vencer em Sorvale marca o cerco 2 dias depois; Rocabrava tomada não volta.
  - Oficiais: Sargento Brunn (Sargento, mérito 30), Cabo Wessel (Cabo, 16), Cabo Ottmar (Cabo, 14), Sir Aldric Vane (Cavaleiro, 40). Empate não tira o comando do oficial. O Marechal solta a infantaria aos 12 s (cerco 6 s), o aríete aos 4 s e a cavalaria quando a briga começa ou aos 40 s.
  - A cavalo: Cabo de Lança, ou Veterano com 18 de mérito. Sem cavalo próprio, a Companhia empresta o Castanho.
  - Personagem novo: Marechal Hartwin Strand (52 anos, grisalho, cicatriz na sobrancelha), feito com a ficha. Teclas novas na batalha: F1 a F5 e 5, 6, 7.

## 2026-12-12 — M10 Destinos
- **Ideias do usuário aplicadas:** finais ligados às variáveis do jogo (fama, honra, riqueza, patente e sobrevivência) com telas ilustradas estilo gravura medieval; a lista fixa de comandos saiu da tela e foi para um botão de ajuda; sons de espada, cascos e gritos de guerra; luz e neblina próprias de cada região.
- **Decidido por Claude (pode mudar):**
  - Fama (0 a 100) e honra (−100 a +100) novas no `GameState` (vão no save; save antigo começa em 0). Fama: vitória +8 (repetida +3), derrota +2, +1 por abate até 10, promoção +5, luta da estrada vencida +2. Honra: vitória +2, derrota +1, roubo pego −10, roubo descoberto −6, crime na conversa −5, faltar à batalha −5, faltar à chamada −3, lança desertando sem soldo −3, entregar a bolsa −2, dar comida a desertores +4.
  - Riqueza = moedas + valor do cavalo próprio. Rico a partir de 300 cobres; "tem do que viver" a partir de 150.
  - 9 destinos em `Destiny` (`godot/scripts/destiny/destiny.gd`), na ordem: morto com honra ≥ 0 → Mártir de Valdória; morto sem honra → Uma vala sem nome; honra ≤ −30 → Fora da lei; Sargento + fama 55 + honra 20 + Rocabrava retomada → Senhor de terras ("de camponês a lorde"); Cabo + fama 35 + honra 10 → Cavaleiro da Coroa; fama 40 + 150 cobres + honra < 20 → Mercenário lendário; 300 cobres → Mercador de Aldermarch; povo ≥ 25 + honra 15 → Herói do povo; o resto → De volta ao arado.
  - A história acaba de 3 jeitos: morte na batalha, fim da guerra (Rocabrava retomada; dá para continuar jogando) e "Pendurar a espada" na mesa do Marechal (pede confirmação).
  - Morte na batalha: ao cair, chance de 8% + 22% por ferida grave sem tratamento + 5% por queda anterior na guerra (−5% com o dente de lobo), no máximo 85%. Morreu: a página do destino e volta ao título, sem autosave (o save de antes da batalha continua lá). Espada pendurada também não salva.
  - A gravura é a cena 3D do fim (o corpo da ficha de quem jogou, com castelo, banca, túmulo, mata...) desenhada pelo shader `engraving.gdshader`: linhas de buril que engrossam no escuro, hachura cruzada nas sombras, contorno, papel com fibras e tinta que falha. Uma cena por destino, montada por código (`DestinyDiorama`).
  - No diário, "O que dizem de você": fama, honra, riqueza e sobrevivência em palavras (sem número).
  - Sons gerados por síntese em `tools/gen_sfx.py` (nada baixado): espada contra espada, escudo, golpe no corpo, vento do golpe, flecha, cascos (4 variações), grito de guerra (16 vozes), grito de vitória e trompa. Autoload `Sfx`: no máximo 3 toques do mesmo som a cada 0,15 s, nada além de 55 m da câmera, 28 vozes 3D. Gritos na carga e no começo da batalha (com a trompa), vitória ou trompa de recuo no fim, cascos em cada pata que pousa.
  - Ajuda na tecla H (e "Comandos" no menu de pausa): todos os comandos por assunto; na batalha as ordens aparecem primeiro, a cavalo as rédeas. Na tela fica só "Câmera" e o botão "Ajuda (H)".
  - Opções e acessibilidade (menu de pausa): tamanho do texto (normal, grande, muito grande), volume geral e dos efeitos, legendas de sons, sensibilidade da câmera (30% a 250%), eixo vertical invertido e ícones das falas. Ficam em `user://settings.cfg`, fora do save.
  - Luz e neblina por lugar (`RegionMood`): névoa azulada e rasteira no Vau Cinzento, mata verde e mais fechada no Marco Velho, fumaça de fogueira no acampamento, poeira na estrada e no campo de Sorvale, fumaça alaranjada no cerco de Rocabrava. A troca é suave.
