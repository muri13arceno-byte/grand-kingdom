# Decisões

## 2026-12-08 — Respostas das 20 perguntas
Ver tabela em `GDD.md`. Pontos que fogem da recomendação inicial:
- **Tom:** sério, seinen, sem censura (resposta livre do usuário).
- **Combate:** direcional em 4 direções (em vez de híbrido).
- **Batalhas:** depende da cena; lutas pequenas até ~20, guerras com 100+.
- **Desmembramento:** adiado por pedido do usuário (2026-12-08); pode voltar num marco futuro.
- **Arte:** só CC0, sem modelagem no Blender.

## 2026-12-08 — Diálogo com 4 falas e ícones de impacto
- **Pedido do usuário:** nas conversas, o jogador sempre escolhe entre **4 falas**, cada uma com ícones mostrando o impacto no jogo (reputação, memória do NPC etc.). Detalhes em `GDD.md`, seção "Diálogo".
- **Decidido por Claude (pode mudar):** ícones mostram o que muda e para que lado, sem número exato; falas bloqueadas aparecem apagadas com cadeado e motivo; ícones podem ser escondidos nas configurações; teclas 1–4 e botões de face/direções no controle.

## Técnicas (decididas por Claude)
- GDScript tipado, sinais via autoload `EventBus`, estado global em `GameState`.
- Dados em Resources `.tres` (itens, tropas, facções, missões, personagens).
- Renderer Forward+.

## 2026-12-08 — M0 Fundação (técnicas)
- Física 3D: **Jolt** (padrão do Godot 4.6+).
- Input map: `move_*`, `look_*`, `sprint`, `jump`, `interact`, `attack`, `block`, `camera_toggle` (V), `pause` (Esc), com teclado/mouse e controle.
- Testes: `godot/tests/unit/test_*.gd` estendem `TestCase`; `tools/run_tests.ps1` roda tudo headless e falha também em `SCRIPT ERROR`.
- Arquivos `.uid` do Godot vão para o git (recomendação do Godot 4.4+).
- `PROMPT-GRAND-KINGDOM.md` fica **fora do git** por enquanto (brief pessoal; a lore já está em `docs/lore/`). Confirmado pelo usuário em 2026-12-08.
- Identidade git local: nome `murilao`, e-mail noreply do GitHub (não expõe o e-mail pessoal).

## 2026-12-08 — M1 Pé na estrada (técnicas)
- Cenário de estilo gerado por código (`village_stage.gd`) com primitivas, sem assets externos; semente fixa (1187) para ficar sempre igual.
- Shader toon próprio (2 degraus, sombra lilás, brilho de borda) + contorno por casco invertido só em peças de destaque.
- Camadas de física: 1 "mundo", 2 "jogador". A câmera (`SpringArm3D`) só colide com o mundo.
- Ação nova no input map: `crouch` (C / clique do analógico direito).
- Velocidades: andar 3,2 m/s, correr 6,5 m/s, agachado 1,6 m/s, pulo baixo (3,6 m/s para cima).
- "Interagir" fica para quando houver algo com que interagir (M3/M5).

## 2026-12-08 — Melhoria de qualidade visual
- **Pedido do usuário:** o estilo estava certo, mas a qualidade baixa (personagem com "marca de rascunho"). Subir a qualidade de tudo, principalmente do personagem, num 3D cartoon liso e caprichado, com personagens únicos do jogo.
- **Escolha do usuário (opção A):** usar corpo base e animações CC0 da Quaternius como base e fazer por cima o visual do jogo. Os dois downloads foram aprovados por ele.
- **Decidido por Claude (pode mudar):**
  - Contorno virou pós-processo em tela (profundidade + normal), no lugar do casco invertido.
  - Estrada pintada pelo shader do chão em vez de blocos; grama, flores e trigo com vento em MultiMesh.
  - Roupas geradas por código a partir do próprio corpo (`ClothBuilder`), sem Blender, mantendo a regra de não modelar fora do jogo.
  - Texturas de pele da Quaternius removidas (pele lisa, rosto limpo de 16 anos); corpo afinado por osso para o físico da ficha.
  - Velocidades de andar/correr do M1 mantidas; a animação mistura andar, trote e corrida pela velocidade para o pé não escorregar.
