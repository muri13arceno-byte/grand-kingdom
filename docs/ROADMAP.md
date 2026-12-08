# ROADMAP — Grand Kingdom

Cada marco termina com algo que dá para abrir no Godot e testar, e um resumo de como testar.

| Marco | Nome | Entrega jogável |
|---|---|---|
| M0 | Fundação | Pastas, docs, repositório no GitHub com CodeRabbit, projeto Godot (Forward+, input map, EventBus, GameState), runner de testes headless |
| M1 | Pé na estrada | Cena de estilo: estrada de terra, vila de enxaimel com 3 casas, campo, castelo ao fundo; personagem placeholder andando e correndo; câmera alternável com colisão; shader toon base; `docs/ARTE.md` com paleta |
| M2 | Criação de personagem | Tela completa de 11 etapas com placeholders de malha; ficha `CharacterSheet` (Murilo em `.tres`); save/load JSON com slots, autosave e migração |
| M3 | Primeiro sangue | Combate a pé direcional, stamina, dano por tipo; duelo de treino com o Mestre Dagan no Pátio das Levas |
| M4 | Feridas e ferro | Ferimentos completos, inventário, equipamento, peso e conserto; briga de até 20 no pátio |
| M5 | A Companhia do Vau | Diálogos com variações, primeiras missões do Pátio das Levas, diário, patentes |
| M6 | Mundo vivo | Facções, reputação, economia, dia/noite, estações e clima |
| M7 | A cavalo | Montaria, golpe com velocidade, carga com lança |
| M8 | Estrada para o leste | Mapa de viagem, regiões exploráveis, missões geradas |
| M9 | Guerra | Batalha com 100+ unidades, formações e ordens, cerco simples, tropas do jogador |
| M10 | Destinos | Finais diferentes, polimento, acessibilidade completa |

**Vertical slice (1ª versão jogável):** M0 a M5, tudo no Pátio das Levas e arredores de Aldermarch.
