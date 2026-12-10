# STATUS — onde parei

**2026-12-09:** M6 — Mundo vivo **pronto na branch `claude/project-thread-eathj2`** (PR para revisão do CodeRabbit).
- **Tempo (escolha 1A):** 1 dia de jogo = 48 minutos reais. Relógio no canto de cima (dia, estação, hora, clima). Sol e lua andam, o céu fica laranja no nascer e no pôr do sol, a noite é escura e lanternas, tocha e fogueira acendem.
- **Estações:** 12 dias cada, começando no Outono (copas amarelando aos poucos, grama dourada), depois Inverno (neve no chão, nos telhados e nas copas, dia curto), Primavera e Verão. O ano vira na primavera.
- **Clima:** céu limpo, nublado, chuva, neblina e neve, puxados pela estação e mudando de 4 em 4 horas. Chuva deixa a estrada de lama; neblina e noite encurtam a vista de quem pode te ver roubando.
- **Facções (escolha 2A):** Companhia do Vau, Coroa de Valdória, Povo de Aldermarch, Clero da Chama e Graumark. O diário mostra só palavras ("desconfiam de você", "te respeitam"). Brigas, fugas, denúncias, promoção e falas mudam a reputação; quem veio de Graumark começa mal com o povo.
- **Economia:** banca da **Gunilde**, a vivandeira, do outro lado da estrada (pão, carne seca, cerveja, ataduras, capa de lã, escudo). Preço muda com o estoque (acabando encarece), a estação (comida cara no inverno), a reputação com o povo e Comércio. Ela só compra se tiver dinheiro na bolsa; o estoque volta aos poucos todo dia. Fecha de noite. Boatos de preço de Tornemor e Miranza nas conversas.
- **Soldo:** pago toda manhã para quem está alistado, mas às vezes atrasa (vem junto depois). O Tibald cobra a taxa de cama toda semana de quem pagou; sem os dois cobres, sem cama.
- **Comida (escolha 3A):** sem fome; comer e beber devolvem fôlego e um pouco de vida (inventário: Comer/Beber).
- **Crime (escolha 4A):** furtar dos caixotes da Gunilde (E). Quem vê depende da distância, de para onde a pessoa olha, da luz, do clima, de agachar e da Furtividade; o aviso diz quem está vendo. Pego: multa (10 cobres + o dobro do item) ou chibatadas no pátio sem dinheiro; reputação cai e quem viu lembra. Ninguém viu: no dia seguinte ela dá falta. **Guarda Orrin** vigia girando a cabeça.
- **Esperar (T) e dormir:** esperar 1 h, 4 h, até a noite ou até de manhã (não dá sangrando nem em luta; as feridas andam junto). Dormir na fogueira (ao relento: no frio ou na chuva, sem capa, acorda moído) ou no barracão (se tem cama).
- Testes: `.\tools\run_tests.ps1` (127 passando). Prints: `godot/tools/m6_shot.gd`; imagens em `docs/img/m6_*.png`.

**Antes:**
- M5 — A Companhia do Vau concluído (PR #7 mergeado em 2026-12-09): conversas com 4 falas e ícones de impacto, missões do pátio, diário, patentes até Soldado de Linha.
- M4 — Feridas e ferro concluído (PR #6 mergeado em 2026-12-09): ferimentos, inventário com peso e conserto, escudo, curandeira, briga das levas 10 contra 10.
- M3 — Primeiro sangue concluído (PR #5 mergeado em 2026-12-08): combate a pé em 4 direções, bloqueio manual, stamina, dano por tipo, duelo com o Mestre Dagan.
- M2 — Criação de personagem concluído (PR #4 mergeado em 2026-12-08): título, criação em 11 etapas, saves com 3 espaços + autosave.
- Melhoria de qualidade visual concluída (PR #3 mergeado em 2026-12-08).
- M1 — Pé na estrada concluído (PR #1 mergeado em 2026-12-08).
- M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** M7 — A cavalo. O polimento gráfico grande fica para o fim do projeto.
