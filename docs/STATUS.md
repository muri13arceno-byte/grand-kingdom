# STATUS — onde parei

**2026-12-10:** M9 — Guerra **pronto na branch `claude/project-thread-ne42x9`** (PR para revisão do CodeRabbit).
- **A guerra anda sozinha:** batalhas só quando há invasão (Graumark entra em Sorvale a cada 5 a 8 dias, a primeira de 2 a 4 dias depois do começo) ou guerra (vencer em Sorvale abre o cerco de Rocabrava 2 dias depois). Não há hora marcada: o Marechal toca a reunir quando o exército chega, a qualquer hora, e espera 18 h (cerco 30 h). Quem não aparece perde 1 de mérito e a batalha acontece sem você.
- **Mesa de guerra do Marechal Strand** (acampamento de Sorvale, [E]): mostra o que se sabe da guerra, leva à batalha aberta, escolhe ir a pé ou a cavalo, recruta e dispensa os homens da sua lança.
- **Quem manda:** a patente mais alta e, empatando, o mérito. Você sempre manda na sua lança; nos outros esquadrões só se superar o oficial (Sargento Brunn na infantaria, Cabo Wessel nos arqueiros, Cabo Ottmar no aríete, Sir Aldric Vane na cavalaria). O resto segue o Marechal.
- **A pé ou a cavalo:** no começo, a pé. A partir de Cabo de Lança (ou Veterano com 18 de mérito) dá para ir a cavalo: o seu, ou o Castanho emprestado da Companhia.
- **Batalha do Campo de Sorvale:** 101 soldados (Valdória 42 + a sua lança de 5, Graumark 54) em esquadrões de infantaria, porreteiros, arqueiros e cavalaria. F1 a F4 escolhem um esquadrão, F5 todos os seus; 1 Carregar · 2 Segurar aqui · 3 Seguir você · 4 Recuar · 5 Avançar · 6 Formação (linha, parede de escudos, solta, coluna, cunha) · 7 Arqueiros atiram ou seguram. Moral por esquadrão: perdas, líder caído e vizinhos em fuga fazem o esquadrão fugir.
- **Esquadrões com líder:** só o esquadrão decide para onde ir; cada soldado só procura o seu lugar na formação ou o inimigo mais perto (grade espacial). Flechas de verdade (balística, erro pela distância, escudo erguido e parede de escudos seguram).
- **LOD:** perto da câmera (até 22 m, no máximo 14 soldados) tudo completo; de 22 a 50 m a animação roda a cada 4 quadros, sem sombra de verdade (sombra redonda simples) e sem ajuste de pose; acima de 50 m a cada 10 quadros e sem arma na mão. O contorno preto some entre 22 e 42 m durante a batalha.
- **Cerco de Rocabrava em 3 fases:** 1. levar o aríete até o portão debaixo das flechas (a infantaria põe 2 escadas e sobe na muralha); 2. bater no portão até ele cair; 3. corte para dentro, a muralha fica para trás e é preciso tomar a praça do mercado (ficar nela sem defensor por perto).
- **Tropas do jogador:** recrutar infantaria (24 cobres, 1/dia) e arqueiro (34, 2/dia); cabem 3 (Recruta) a 5 (Soldado) homens, a Companhia completa até 5 com emprestados. Quem não recebe deserta. Quem cai na batalha morre; 3 batalhas ou abates viram veterano.
- **Promoção na guerra:** mérito de batalha (vitória +3, derrota +1, 3 abates +1) leva até Sargento.
- **Desempenho (medido na nuvem, sem placa de vídeo):** cerca de 0,09 ms por soldado por quadro (era 0,13 antes do LOD e da grade), batalha montada em 3,5 s (era 9 s).
- Testes: `.\tools\run_tests.ps1` (190 passando). Prints: `godot/tools/m9_shot.gd`; imagens em `docs/img/m9_*.png`.

**Antes:**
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

**Próximo:** M10 — Destinos (ver `docs/ROADMAP.md`). O polimento gráfico grande fica para o fim do projeto.
