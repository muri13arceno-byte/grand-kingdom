# STATUS — onde parei

**2026-12-08:** M1 — Pé na estrada **pronto na branch `m1-pe-na-estrada`** (PR para revisão do CodeRabbit).
- Cena principal: estrada de terra, vila de enxaimel com 3 casas, carroça, campo de trigo cercado, árvores, colinas em camadas, castelo da Torre Branca ao fundo, névoa lilás.
- Personagem placeholder: anda (WASD), corre (Shift), agacha (C), pulo baixo (Espaço). Movimento relativo à câmera.
- Câmera alternável (V): distante e ombro, com colisão (`SpringArm3D`).
- Shader toon base + contorno discreto; guia em `docs/ARTE.md`.
- Testes: `.\tools\run_tests.ps1` (15 passando).
un_tests.ps1` (15 passando).
- Prints: `godot/tools/screenshot.gd` gera imagens da cena (ver `docs/img/`).

**Antes:** M0 — Fundação concluído (repositório, projeto Godot, testes headless).

**Próximo:** depois do merge do M1, M2 — Criação de personagem (thread novo).
