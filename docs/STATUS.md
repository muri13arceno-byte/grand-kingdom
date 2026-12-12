# STATUS — onde parei

**2026-12-12:** M10 — Destinos **pronto na branch `claude/project-thread-41uboa`** (PR para revisão do CodeRabbit).
- **9 destinos** ligados ao que você fez: fama e honra (novas), riqueza, patente e se sobreviveu. De camponês a lorde (Senhor de terras), Cavaleiro da Coroa, Mercenário lendário, Mercador de Aldermarch, Herói do povo, De volta ao arado, Fora da lei, Mártir de Valdória e Uma vala sem nome.
- **Página do destino estilo gravura medieval:** a cena do fim em 3D, com o seu personagem, desenhada como gravura em pergaminho; ao lado, a crônica com seu nome e história e o livro com as 5 medidas em palavras.
- **Como a história acaba:** morrer na batalha (cair com feridas graves pode matar), fim da guerra (Rocabrava retomada; dá para continuar jogando) ou "Pendurar a espada" na mesa do Marechal. No diário (J), "O que dizem de você" mostra como você está indo.
- **Sons:** espadas, escudo, golpes, flechas, cascos, gritos de guerra, grito de vitória e trompa, feitos por síntese (`tools/gen_sfx.py`), com limite para a batalha não virar barulho.
- **Tela limpa:** a lista de comandos virou a Ajuda (H). **Opções e acessibilidade** no menu de pausa: tamanho do texto, volumes, legendas de sons, sensibilidade da câmera e eixo invertido.
- **Luz e neblina por região:** Vau Cinzento, Marco Velho, acampamento, estrada, campo de Sorvale e cerco de Rocabrava.
- Testes: `.\tools\run_tests.ps1` (209 passando). Prints: `godot/tools/m10_shot.gd`; imagens em `docs/img/m10_*.png`.

**Antes:**
- M9 — Guerra concluído (PR #11 mergeado em 2026-12-10): batalha com 100+ soldados, LOD, cerco por fases, tropas do jogador.
- M8 — Estrada para o leste concluído (PR #10 mergeado em 2026-12-10): mapa de viagem, Vau Cinzento, Marco Velho, acampamento, encontros na estrada, ordens geradas e cavalo próprio.
- M7 — A cavalo concluído (PR #9 mergeado em 2026-12-10): cavalo da companhia com marchas e fôlego, golpe montado, lança, quintana e argolas.
- M6 — Mundo vivo concluído (PR #8 mergeado em 2026-12-09): tempo, estações, clima, facções, economia da Gunilde, soldo, crime e esperar/dormir.
- M5 — A Companhia do Vau concluído (PR #7 mergeado em 2026-12-09): conversas com 4 falas e ícones de impacto, missões do pátio, diário, patentes até Soldado de Linha.
- M4 — Feridas e ferro concluído (PR #6 mergeado em 2026-12-09): ferimentos, inventário com peso e conserto, escudo, curandeira, briga das levas 10 contra 10.
- M3 — Primeiro sangue concluído (PR #5 mergeado em 2026-12-08): combate a pé em 4 direções, bloqueio manual, stamina, dano por tipo, duelo com o Mestre Dagan.
- M2 — Criação de personagem concluído (PR #4 mergeado em 2026-12-08): título, criação em 11 etapas, saves com 3 espaços + autosave.
- Melhoria de qualidade visual concluída (PR #3 mergeado em 2026-12-08).
- M1 — Pé na estrada concluído (PR #1 mergeado em 2026-12-08).
- M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** todos os marcos do ROADMAP estão feitos. Falta o polimento gráfico grande (personagens mais detalhados), combinado para o fim do projeto.
