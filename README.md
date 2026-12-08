# Grand Kingdom

RPG de ação medieval em terceira pessoa, 3D, feito em **Godot 4.7.2** (GDScript tipado).
Universo original: **Crônicas de Aço** — Ano 1187 da Chama, Valdória contra Graumark.

> Jogo original. Nenhum asset, nome ou arte de jogos comerciais. Arte 3D só CC0 (ver `docs/LICENCAS.md` quando houver assets).

## Estrutura

| Pasta | O que tem |
|---|---|
| `godot/` | Projeto Godot (abra o `project.godot`) |
| `godot/autoload/` | `EventBus` (sinais globais), `GameState` (estado do jogo) e `SaveSystem` (saves) |
| `godot/scenes/` | Título (`menu/`), criação (`creation/`), cena do jogo (`main`), cenário (`world/`) e jogador (`player/`) |
| `godot/scripts/character/` | Ficha (`CharacterSheet`) e opções/regras da criação (`CharacterOptions`) |
| `godot/data/` | Dados prontos (ficha do Murilo) |
| `godot/shaders/` | Shader toon e contorno |
| `godot/tests/` | Testes headless |
| `docs/` | GDD, ARTE, ROADMAP, DECISOES, STATUS, LICENCAS e lore |
| `tools/` | Scripts de apoio (rodar testes etc.) |
| `art/source/` | Arquivos de origem de arte (pesados ficam fora do git) |

## Como abrir

1. Abra o Godot 4.7.2 e importe `godot/project.godot`.
2. Aperte F5. Abre a tela de título: **Novo jogo** leva à criação de personagem (11 etapas); **Continuar/Carregar** abre um save.

Controles: **WASD** andar · **Shift** correr · **C** agachar · **Espaço** pular · **V** trocar câmera · **Esc** menu (continuar, salvar, voltar ao título). Controle: analógicos, clique do analógico esquerdo corre, direito agacha.

## Como rodar os testes

No PowerShell, na raiz do repositório:

```powershell
.\tools\run_tests.ps1
```

Sai com código 0 se tudo passou e diferente de 0 se algo falhou. Se o Godot estiver em outro lugar, defina `GODOT_BIN` com o caminho do `Godot_v4.7.2-stable_win64_console.exe`.

## Fluxo de trabalho

Cada tarefa numa branch → Pull Request → revisão do CodeRabbit → corrigir → merge.
Roteiro dos marcos em [`docs/ROADMAP.md`](docs/ROADMAP.md); onde paramos em [`docs/STATUS.md`](docs/STATUS.md).
