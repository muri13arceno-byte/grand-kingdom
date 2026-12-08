# STATUS — onde parei

**2026-12-08:** Melhoria de qualidade visual **pronta na branch `qualidade-visual`** (PR para revisão do CodeRabbit).
- Personagem novo: **Murilo Corvaz** como na ficha (pele morena, cabelo preto, túnica de lã marrom remendada, calça de pano grosso, botas gastas, corda na cintura, capuz cinza caído e cobertor enrolado nas costas). Corpo base e animações CC0 da Quaternius; roupas e visual feitos pelo jogo.
- Animações de verdade: parado, andar, trote, corrida, agachado e pulo, ligadas à velocidade.
- Contorno novo em tela (sem falhas nem "marca de rascunho"), luz toon refeita, antisserrilhado, sombras suaves.
- Cenário: chão pintado com estrada de borda irregular, grama alta, flores, pedrinhas, árvores mais cheias, trigo balançando no vento.
- Testes: `.\tools\run_tests.ps1` (21 passando).
- Prints: `godot/tools/screenshot.gd` (cena) e `godot/tools/character_shot.gd` (personagem de perto). Imagens em `docs/img/`.

**Antes:**
- M1 — Pé na estrada concluído (PR #1 mergeado em 2026-12-08).
- M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** M2 — Criação de personagem (thread novo). O corpo base, o afinamento por osso e as roupas por código já servem de ponto de partida para a tela de criação.
