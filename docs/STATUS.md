# STATUS — onde parei

**2026-12-09:** M4 — Feridas e ferro **pronto na branch `m4-feridas-e-ferro`** (PR para revisão do CodeRabbit).
- **Inventário (I ou Tab):** equipamento (arma, escudo, cabeça, corpo), mochila com peso e desgaste de cada item, ferimentos, cicatrizes e bolsa. Equipar, tirar, usar atadura e largar. Abre com o jogo pausado.
- **Itens:** espada de treino, espada curta, espada velha da família, escudo de treino, escudo redondo, gambeson velho, gibão de lã, elmo amassado, ataduras. Os pertences da origem viram itens (saves antigos são convertidos).
- **Peso (escolha 4B):** capacidade 20 kg + 4 por Força. No limite, não dá para pegar mais nada até largar algo. Armadura vestida deixa o fôlego voltar mais devagar.
- **Desgaste e conserto:** arma, escudo e armadura gastam com o uso; quebrado não protege (arma quebrada bate pela metade). Bancada do armeiro no pátio: a primeira vez dá o equipamento das levas (usado); depois conserta por cobres.
- **Escudo (escolha 1A):** cobre o lado escolhido e os dois vizinhos, só o oposto fica aberto; gasta menos fôlego; aparar só no lado exato. Segura o botão direito para levantar o escudo; o esquerdo ataca com a espada. Com escudo, F vira empurrão de escudo.
- **Ferimentos:** o golpe pega cabeça, tronco, braço ou perna (pela direção). Corte e furo sangram (leve para sozinho, grave não), pancada forte quebra osso (braço quebrado bate fraco e lento; perna quebrada anda devagar e não corre), ferida grave sem tratamento infecciona e dá febre. **B** usa atadura. Sangrar até zero desmaia: você acorda enfaixado e sem a bolsa.
- **Curandeira (escolha 3A):** no canto do pátio, cobra cobres para pôr tala, tratar ferida grave e infecção. Ferida grave tratada sara com o tempo e deixa **cicatriz para sempre** (na cabeça, aparece no rosto).
- **Briga das levas (escolha 2A):** perto do Dagan, **R**. Você e 9 recrutas (braçadeira azul) contra 10 (vermelha), com espadas de madeira, alguns com escudo. Quem cai fica no chão; o último grupo de pé ganha 3 cobres. O pátio lembra o resultado. Fugir conta como fuga.
- Testes: `.\tools\run_tests.ps1` (83 passando). Prints: `godot/tools/brawl_shot.gd`; imagens em `docs/img/m4_*.png`.

**Antes:**
- M3 — Primeiro sangue concluído (PR #5 mergeado em 2026-12-08): combate a pé em 4 direções, bloqueio manual, stamina, dano por tipo, duelo com o Mestre Dagan.
- M2 — Criação de personagem concluído (PR #4 mergeado em 2026-12-08): título, criação em 11 etapas, saves com 3 espaços + autosave.
- Melhoria de qualidade visual concluída (PR #3 mergeado em 2026-12-08).
- M1 — Pé na estrada concluído (PR #1 mergeado em 2026-12-08).
- M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** M5 — A Companhia do Vau (thread novo).
