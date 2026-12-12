# Grand Kingdom

RPG de ação medieval em terceira pessoa, 3D, feito em **Godot 4.7.2** (GDScript tipado).
Universo original: **Crônicas de Aço** — Ano 1187 da Chama, Valdória contra Graumark.

> Jogo original. Nenhum asset, nome ou arte de jogos comerciais. Arte 3D só CC0 (ver `docs/LICENCAS.md` quando houver assets).

## Estrutura

| Pasta | O que tem |
|---|---|
| `godot/` | Projeto Godot (abra o `project.godot`) |
| `godot/autoload/` | `EventBus` (sinais globais), `GameState` (estado do jogo) e `SaveSystem` (saves) |
| `godot/scenes/` | Título (`menu/`), criação (`creation/`), cena do jogo (`main`), cenário e pátio de treino (`world/`), jogador (`player/`), NPCs (`npc/`) e HUD (`ui/`) |
| `godot/scripts/combat/` | Regras do combate (`CombatRules`), lutador (`Fighter`), armas (`WeaponData`) e pose de combate por IK |
| `godot/scripts/character/` | Ficha (`CharacterSheet`) e opções/regras da criação (`CharacterOptions`) |
| `godot/data/` | Dados prontos (ficha do Murilo, armas) |
| `godot/shaders/` | Shader toon e contorno |
| `godot/tests/` | Testes headless |
| `docs/` | GDD, ARTE, ROADMAP, DECISOES, STATUS, LICENCAS e lore |
| `tools/` | Scripts de apoio (rodar testes etc.) |
| `art/source/` | Arquivos de origem de arte (pesados ficam fora do git) |

## Como abrir

1. Abra o Godot 4.7.2 e importe `godot/project.godot`.
2. Aperte F5. Abre a tela de título: **Novo jogo** leva à criação de personagem (11 etapas); **Continuar/Carregar** abre um save.

Na tela fica só o botão **Ajuda (H)**: a lista completa de comandos abre com **H** (ou "Comandos" no menu de pausa). **Esc → Opções e acessibilidade**: tamanho do texto, volumes, legendas de sons, sensibilidade da câmera e eixo invertido.

Controles: **WASD** andar · **Shift** correr · **C** agachar · **Espaço** pular · **V** trocar câmera · **E** interagir · **Esc** menu (continuar, opções, salvar, voltar ao título) · **H** ajuda · **M** mapa de viagem. A cavalo: **W/S** sobem e descem a marcha · **A/D** rédeas · **Shift** esporas · **clique direito** abaixa a lança · **X** troca espada e lança · **E** parado desce. Na batalha: **F1–F4** escolhem um esquadrão, **F5** todos os seus · **1** Carregar · **2** Segurar aqui · **3** Seguir você · **4** Recuar · **5** Avançar · **6** Formação · **7** Arqueiros atiram/seguram. Controle: analógicos, clique do analógico esquerdo corre, direito agacha.

Combate: **mexa o mouse** para escolher a direção (cima, baixo, esquerda, direita) · **clique esquerdo** ataca (segure para armar mais forte) · **clique direito** bloqueia o lado escolhido · **F** chuta. Controle: RB ataca, LB bloqueia, Y chuta, analógico direito escolhe a direção no duelo. O duelo de treino é com o Mestre Dagan, no pátio à esquerda da estrada (**E** perto dele).

Conversas: **E** perto de alguém · **1 a 4** escolhem a fala (controle: A, B, X, Y) · **J** diário (missões, patente, facções e quem lembra de você) · **I** inventário · **T** esperar. A Gunilde vende do outro lado da estrada; na fogueira (E) dá para dormir.

Destinos (M10): a história acaba morrendo na batalha, com o fim da guerra (Rocabrava retomada) ou em **Pendurar a espada** na mesa do Marechal. O fim depende de fama, honra, riqueza, patente e de ter sobrevivido; o diário (**J**) mostra "O que dizem de você".

Sons: gerados por `python3 tools/gen_sfx.py` (só precisa do numpy) em `godot/assets/audio/sfx/`.

## Como rodar os testes

No PowerShell, na raiz do repositório:

```powershell
.\tools\run_tests.ps1
```

Sai com código 0 se tudo passou e diferente de 0 se algo falhou. Se o Godot estiver em outro lugar, defina `GODOT_BIN` com o caminho do `Godot_v4.7.2-stable_win64_console.exe`.

## Fluxo de trabalho

Cada tarefa numa branch → Pull Request → revisão do CodeRabbit → corrigir → merge.
Roteiro dos marcos em [`docs/ROADMAP.md`](docs/ROADMAP.md); onde paramos em [`docs/STATUS.md`](docs/STATUS.md).
