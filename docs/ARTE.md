# ARTE — Guia de estilo do Grand Kingdom

Toon 3D colorido e limpo, medieval. Inspiração de *direção de arte* apenas; nada copiado de outros jogos.
O código espelha esta paleta em `godot/scripts/palette.gd` (mudou aqui, mude lá).

![Cena de estilo (câmera distante)](img/m1_distante.png)

## Paleta (hex)

| Uso | Nome no código | Hex |
|---|---|---|
| Céu (topo) | `SKY_TOP` | `#4FA8EB` |
| Céu (horizonte) | `SKY_HORIZON` | `#CBE9FF` |
| Névoa lilás | `FOG_LILAC` | `#C9B8E8` |
| Tom das sombras | `SHADOW_TINT` | `#9E8FCC` |
| Grama | `GRASS` | `#6CC24A` |
| Grama escura | `GRASS_DARK` | `#3F8F3A` |
| Colina distante | `HILL_FAR` | `#7FB08A` |
| Terra da estrada | `DIRT` | `#C89B62` |
| Terra escura / sulcos | `DIRT_DARK` | `#9A7046` |
| Trigo | `WHEAT` | `#E8C35A` |
| Reboco | `PLASTER` | `#F3E9D2` |
| Viga do enxaimel | `TIMBER` | `#5A3A22` |
| Telhado vermelho | `ROOF_RED` | `#C8443A` |
| Telhado roxo | `ROOF_PURPLE` | `#7E57A8` |
| Madeira clara | `WOOD` | `#8B5A33` |
| Folhagem | `LEAF` | `#4FA64A` |
| Pedra | `STONE` | `#BDB6A8` |
| Pedra escura | `STONE_DARK` | `#8C867B` |
| Torre Branca | `TOWER_WHITE` | `#ECEAE3` |
| Valdória (azul-escuro) | `VALDORIA_BLUE` | `#1F3A6B` |
| Valdória (prata) | `VALDORIA_SILVER` | `#D9DEE6` |
| Pele (placeholder) | `SKIN` | `#E2B48C` |
| Gambeson | `GAMBESON` | `#B9864E` |
| Contorno | `OUTLINE` | `#2A1C17` |

Cores de reino seguem a lore (`docs/lore/enciclopedia.md`): Valdória azul-escuro e prata; Graumark preto e amarelo.

## Proporções

- Personagens com ~1,8 m de altura, **cabeça ~15% maior** que o realista, **mãos e pés grandes**.
- Silhueta legível de longe: tronco largo, poucos detalhes pequenos, cores chapadas por peça de roupa.
- Construções um pouco "inchadas": telhados grandes e inclinados, beirais largos, chaminés grossas.

## Shader toon base

- `godot/shaders/toon.gdshader`: luz em **2 degraus** com borda suave, sombra puxada para **lilás** (`SHADOW_TINT`), brilho de borda leve do lado iluminado, sem especular.
- `godot/shaders/outline.gdshader`: **contorno discreto** (casco invertido), usado como `next_pass`. Só em peças de destaque (personagens, casas, castelo), não em grama ou trigo.
- Materiais saem de `Toon.material(cor, contorno)` (`godot/scripts/toon.gd`), que reaproveita um material por cor.

## Ambiente

- Céu procedural azul vivo; **névoa de distância lilás** dá profundidade às colinas em camadas.
- Sol quente (`#FFF8E6`), sombras ligadas até 120 m. Tonemap Filmic, saturação +15%.
- Composição: personagem de costas no terço inferior, horizonte amplo, castelo como ponto focal.

## Câmera

- **Distante** (padrão): braço de 6 m, centralizada. **Ombro**: braço de 2,4 m, deslocada 0,55 m para a direita. Alterna com **V**.
- A câmera usa `SpringArm3D` e encurta ao encostar em paredes (camada 1 "mundo"); ignora o jogador (camada 2).

## Assets

- Nada externo no M1: tudo é gerado com primitivas no código.
- Assets futuros: **só CC0**, com o seu "sim" antes de cada download e registro em `docs/LICENCAS.md`.
