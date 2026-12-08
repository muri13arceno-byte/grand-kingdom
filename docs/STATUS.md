# STATUS — onde parei

**2026-12-08:** M3 — Primeiro sangue **pronto na branch `m3-primeiro-sangue`** (PR para revisão do CodeRabbit).
- **Pátio de treino** (Pátio das Levas) à esquerda da estrada, perto de onde o jogo começa: terra batida, cerca, postes, boneco de palha, armeiro e o **Mestre Dagan Volk** (alto, magro, tapa-olho, cicatriz).
- **Combate a pé em 4 direções:** o movimento do mouse escolhe cima, baixo, esquerda ou direita (no controle, o analógico direito durante o duelo). Clique esquerdo ataca (segurar arma o golpe e bate mais forte), clique direito bloqueia, **F** chuta.
- **Bloqueio manual e direcional:** bloqueie o lado de onde o golpe vem (a seta vermelha na mira mostra). Bloquear na hora certa **apara** e deixa o outro aberto. Armar o golpe e bloquear antes de soltar = finta. Chute quebra a guarda de quem só bloqueia.
- **Stamina:** golpe, bloqueio, chute e finta gastam; sem fôlego não ataca e a guarda quebra. Volta sozinha depois de um tempo parado.
- **Dano por tipo:** corte, perfuração e impacto; a armadura reduz cada tipo de um jeito; força, Esgrima e golpe segurado aumentam o dano. Espada de madeira bate só impacto.
- **Duelo de treino:** perto do Dagan, **E**. Melhor de 3 rodadas; a câmera trava nele. Perder não acaba o jogo, mas ele comenta e lembra (resultado salvo no save). Fugir do pátio conta como derrota.
- **Esgrima sobe pelo uso** (acertar, bloquear, aparar) e fica no save.
- HUD: vida e stamina, barra do adversário, placar, mira de 4 setas e falas em legenda.
- Testes: `.\tools\run_tests.ps1` (62 passando). Prints: `godot/tools/duel_shot.gd`; imagens em `docs/img/m3_*.png`.
un_tests.ps1` (62 passando). Prints: `godot/tools/duel_shot.gd`; imagens em `docs/img/m3_*.png`.

**Antes:**
- M2 — Criação de personagem concluído (PR #4 mergeado em 2026-12-08): título, criação em 11 etapas, saves com 3 espaços + autosave.
- Melhoria de qualidade visual concluída (PR #3 mergeado em 2026-12-08).
- M1 — Pé na estrada concluído (PR #1 mergeado em 2026-12-08).
- M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** M4 — Feridas e ferro (thread novo).
