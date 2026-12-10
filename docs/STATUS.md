# STATUS — onde parei

**2026-12-10:** M8 — Estrada para o leste **pronto na branch `claude/project-thread-urd7ta`** (PR para revisão do CodeRabbit).
- **Mapa de viagem (M):** mapa de pergaminho com Aldermarch, Vau Cinzento, Pouso do Marco Velho e o Acampamento de Sorvale; Tornemor (cercada) e Rocabrava (tomada) aparecem, mas estão fechadas. Mostra estradas com km, o caminho, o tempo a pé e a cavalo, o risco do trecho e os exércitos andando (batedores de Graumark, coluna de Valdória, cerco de Konrad). Viajar faz o tempo passar (a pé 4 km/h, a cavalo 7 km/h vezes a velocidade do cavalo).
- **Regiões novas:** Vau Cinzento (vila da balsa no rio, peixaria da Hanne, Alcaide Brannoc, palheiro por 2 cobres), Pouso do Marco Velho (estalagem do Corvin, Cabo Ulf do posto de muda, cama por 5 cobres) e Acampamento de Sorvale (paliçada, tendas, Escrivão Lenz, vivandeiro Haskel, dormir ao relento na fogueira). Cada uma com mercado e preços próprios.
- **Encontros na estrada:** bandidos do Dente-Podre, desertores com fome, batedores de Graumark ou um mascate. Cada um com 2 a 4 escolhas (lutar, pagar pedágio, fugir, dar comida, ameaçar, se esconder, conversar). Lutar vira uma luta de verdade no trecho de estrada; vencer dá saque, perder deixa você roubado na beira da estrada. À noite e com batedores por perto é mais perigoso; a cavalo é mais seguro e se foge melhor.
- **Ordens do quadro (missões geradas):** quadro ao lado do Sargento Gamell, com 3 ordens a cada 2 dias: levar despacho, comprar e entregar mantimentos, caçar bandidos num trecho. Prazo, pagamento em cobre, +1 mérito; perder o prazo custa mérito. No máximo 2 ao mesmo tempo. Ficar mais de 2 dias longe de Aldermarch sem ordem também custa mérito.
- **Cavalo próprio:** Mestre Yesun, mercador de Sarkhan, tem um curral a oeste do pátio com 4 cavalos por semana (pangaré, rocim, palafrém, corcel de guerra), cada um com nome, pelagem, velocidade e fôlego. Dá para trocar o seu (ele paga 45%) ou vender. O cavalo vai junto nas viagens e fica amarrado onde você chega.
- Testes: `.\tools\run_tests.ps1` (166 passando). Prints: `godot/tools/m8_shot.gd`; imagens em `docs/img/m8_*.png`.

**Antes:**
- M7 — A cavalo concluído (PR #9 mergeado em 2026-12-10): cavalo da companhia com marchas e fôlego, golpe montado, lança, quintana e argolas.
- M6 — Mundo vivo concluído (PR #8 mergeado em 2026-12-09): tempo, estações, clima, facções, economia da Gunilde, soldo, crime e esperar/dormir.
- M5 — A Companhia do Vau concluído (PR #7 mergeado em 2026-12-09): conversas com 4 falas e ícones de impacto, missões do pátio, diário, patentes até Soldado de Linha.
- M4 — Feridas e ferro concluído (PR #6 mergeado em 2026-12-09): ferimentos, inventário com peso e conserto, escudo, curandeira, briga das levas 10 contra 10.
- M3 — Primeiro sangue concluído (PR #5 mergeado em 2026-12-08): combate a pé em 4 direções, bloqueio manual, stamina, dano por tipo, duelo com o Mestre Dagan.
- M2 — Criação de personagem concluído (PR #4 mergeado em 2026-12-08): título, criação em 11 etapas, saves com 3 espaços + autosave.
- Melhoria de qualidade visual concluída (PR #3 mergeado em 2026-12-08).
- M1 — Pé na estrada concluído (PR #1 mergeado em 2026-12-08).
- M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** M9 (ver `docs/ROADMAP.md`). O polimento gráfico grande fica para o fim do projeto.
