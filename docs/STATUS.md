# STATUS — onde parei

**2026-12-10:** M7 — A cavalo **pronto na branch `claude/project-thread-n6ak2x`** (PR para revisão do CodeRabbit).
- **Cavalo da companhia (escolha 4A):** o cavalariço **Bertram** fica na estrebaria do **campo de justa**, a leste do pátio. Alistado, ele passa a missão "Lições de sela" e empresta o **Castanho** e uma lança de freixo. Cavalo próprio fica para o M8.
- **Montar e andar (escolha 1A):** E perto do Castanho monta. O cavalo tem marchas: **W** sobe (passo, trote, galope), **S** desce, freia e dá ré; **A/D** são as rédeas; **Shift** é a espora (disparada, gasta muito fôlego). Ele acelera e freia com peso, vira menos quanto mais rápido, e tem barra de fôlego própria: cansado, não passa do trote. E parado desmonta.
- **Golpe a cavalo (escolha 2A):** com a espada, o mouse escolhe cima, esquerda ou direita (baixo vira cima). O dano cresce com a velocidade de encontro; em galope contra um escudo o braço dá um tranco.
- **Lança (escolha 3A):** X troca espada e lança. Botão direito abaixa a lança (só pega de verdade a galope); a mira mostra onde a ponta vai. Carga derruba quem não segura no escudo; a lança pode quebrar (o Bertram vende outra por 2 cobres).
- **Treino:** quintana (boneco que gira: acerto no meio gira devagar, torto gira rápido e o saco de areia acerta quem passa devagar, podendo derrubar) e três argolas na outra pista. A missão pede 3 acertos em cheio e 3 argolas; o Bertram fecha a missão e dá mérito.
- Cavalo feito todo por código (alazão com meias, arreios azuis de Valdória), sem asset novo.
- Testes: `.\tools\run_tests.ps1` (143 passando). Prints: `godot/tools/m7_shot.gd`; imagens em `docs/img/m7_*.png`.

**Antes:**
- M6 — Mundo vivo concluído (PR #8 mergeado em 2026-12-09): tempo, estações, clima, facções, economia da Gunilde, soldo, crime e esperar/dormir.
- M5 — A Companhia do Vau concluído (PR #7 mergeado em 2026-12-09): conversas com 4 falas e ícones de impacto, missões do pátio, diário, patentes até Soldado de Linha.
- M4 — Feridas e ferro concluído (PR #6 mergeado em 2026-12-09): ferimentos, inventário com peso e conserto, escudo, curandeira, briga das levas 10 contra 10.
- M3 — Primeiro sangue concluído (PR #5 mergeado em 2026-12-08): combate a pé em 4 direções, bloqueio manual, stamina, dano por tipo, duelo com o Mestre Dagan.
- M2 — Criação de personagem concluído (PR #4 mergeado em 2026-12-08): título, criação em 11 etapas, saves com 3 espaços + autosave.
- Melhoria de qualidade visual concluída (PR #3 mergeado em 2026-12-08).
- M1 — Pé na estrada concluído (PR #1 mergeado em 2026-12-08).
- M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** M8 — Estrada para o leste (mapa de viagem, compra do próprio cavalo). O polimento gráfico grande fica para o fim do projeto.
