# STATUS — onde parei

**2026-12-09:** M5 — A Companhia do Vau **pronto na branch `claude/project-thread-xt9rj5`** (PR para revisão do CodeRabbit). **Primeira versão jogável** (M0 a M5).
- **Conversas (E perto de alguém):** sempre 4 falas, teclas **1 a 4** (controle: A, B, X, Y) ou clique. O mundo para enquanto você escolhe (escolha 2A). Cada fala tem **ícones de impacto** desenhados a partir dos efeitos de verdade: brasão (reputação), olho (o NPC vai lembrar), rosto (relação), espadas (briga), moeda, pergaminho (missão), chama (fé), testemunha (crime), livro + habilidade (teste que pode falhar), ampulheta (consequência mais tarde), coroa quebrada (marca para os finais) e divisa (mérito/patente). Setas de 1 a 3 mostram o tamanho, sem número. Passar o mouse mostra o texto. Fala trancada fica apagada com cadeado e o motivo ("Só quem sabe ler", "Exige 5 cobres", "Só esquentados"). Menu de pausa: ligar/desligar os ícones (modo imersivo).
- **Falas mudam com a ficha:** temperamento, fé, classe, reino, motivo e sexo trocam o texto do NPC e das suas falas.
- **Gente nova no pátio:** Frei Odo (mesa sob o toldo azul), Sargento Gamell, Sir Edric com o estandarte, Cabo Tibald e os irmãos Pell no barracão, Wim, Ansel; a forca na beira da estrada.
- **Missões:** *Alistamento* (dar o nome ao frei; dá para subornar e ser escrito como "carregador", e o sargento descobre), *Primeiras lições* (armeiro, duelo com o Dagan e briga das levas sem fugir, depois relatar ao sargento) e *Taxa de cama* (o Tibald cobra; pagar, recusar e brigar com os Pell de porrete, blefar com Fala, ou contar ao sargento com o Wim de testemunha). Perder para os Pell custa a bolsa inteira.
- **Diário (J):** missões abertas e encerradas com o que aconteceu, as três tarefas das primeiras lições, patente e soldo, o que o sargento acha de você (frase, sem número: escolha 1B) e quem lembra do quê.
- **Patentes (escolha 4A):** mérito sobe com o que os superiores veem (aguentar e ganhar o duelo e a briga, falas honestas, resolver a taxa) e desce com fuga e mentira. Com mérito suficiente e as lições feitas, Sir Edric promove a **Soldado de Linha** (soldo 3). O resto das patentes vem com a guerra.
- **Memória dos NPCs:** cada um guarda o que você fez e disse e muda a conversa depois (o Tibald, punido, jura vingança; o Wim te procura agradecido).
- Testes: `.\tools\run_tests.ps1` (104 passando; um deles falha se algum ponto de conversa não tiver exatamente 4 falas). Prints: `godot/tools/m5_shot.gd`; imagens em `docs/img/m5_*.png`.

**Antes:**
- M4 — Feridas e ferro concluído (PR #6 mergeado em 2026-12-09): ferimentos, inventário com peso e conserto, escudo, curandeira, briga das levas 10 contra 10.
- M3 — Primeiro sangue concluído (PR #5 mergeado em 2026-12-08): combate a pé em 4 direções, bloqueio manual, stamina, dano por tipo, duelo com o Mestre Dagan.
- M2 — Criação de personagem concluído (PR #4 mergeado em 2026-12-08): título, criação em 11 etapas, saves com 3 espaços + autosave.
- Melhoria de qualidade visual concluída (PR #3 mergeado em 2026-12-08).
- M1 — Pé na estrada concluído (PR #1 mergeado em 2026-12-08).
- M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** teste da primeira versão jogável; depois o polimento gráfico (principalmente personagens) e o M6 — Mundo vivo.
