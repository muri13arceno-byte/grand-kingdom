# STATUS — onde parei

**2026-12-08:** M2 — Criação de personagem **pronto na branch `m2-criacao-personagem`** (PR para revisão do CodeRabbit).
- O jogo agora abre na **tela de título**: Novo jogo, Continuar, Carregar (3 espaços, com apagar) e Sair.
- **Criação em 11 etapas** (Corpo, Rosto, Cabelo e barba, Origem, Aptidões, Fé, Temperamento, Segredo, Pertences, Nome, Ficha), com prévia 3D que gira (arrastar) e aproxima do rosto (roda do mouse), botão **Aleatório** em cada etapa e **Tudo aleatório**.
- Corpo masculino e feminino, altura, físico, idade (15–40), formato do rosto, nariz, boca, orelhas, olhos (formato e cor), sobrancelhas, pele (10 tons), marcas (sardas, cicatrizes, pinta), 7 cabelos, 7 cores de cabelo e barba.
- A origem muda o começo: dinheiro, itens, roupa (cor por classe), habilidades, atributos, reputação e uma **missão pessoal** vinda do segredo.
- Opções impossíveis ficam travadas com o motivo (ex.: "Veterano" pede 20 anos; "Fita da irmã" pede irmãos).
- Ficha final em pergaminho com a história em uma frase. O Murilo da lore é o padrão (`godot/data/characters/murilo_corvaz.tres`).
- **Save/load**: 3 espaços + autosave, arquivo JSON com versão e migração (save antigo v0 abre normal; save de versão mais nova ou quebrado é recusado sem travar). **Esc** no jogo abre o menu com salvar.
- Testes: `.\tools\run_tests.ps1` (44 passando). Autosave ao abrir o menu (Esc), ao voltar ao título e a cada 5 minutos.
- Prints: `godot/tools/creation_shot.gd` (título e etapas) e `godot/tools/lineup_shot.gd` (5 personagens aleatórios). Imagens em `docs/img/m2_*.png`.

**Antes:**
- Melhoria de qualidade visual concluída (PR #3 mergeado em 2026-12-08).
- M1 — Pé na estrada concluído (PR #1 mergeado em 2026-12-08).
- M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** M3 (thread novo).
