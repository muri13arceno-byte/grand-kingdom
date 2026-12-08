# ARTE — Guia de estilo do Grand Kingdom

Toon 3D colorido e limpo, medieval. Inspiração de *direção de arte* apenas; nada copiado de outros jogos.
O código espelha esta paleta em `godot/scripts/palette.gd` (mudou aqui, mude lá).

![Cena de estilo (câmera distante)](img/m1_distante.png)

![Murilo Corvaz: frente, costas, correndo e rosto](img/murilo.png)

## Paleta (hex)

| Uso | Nome no código | Hex |
|---|---|---|
| Céu (topo) | `SKY_TOP` | `#4FA8EB` |
| Céu (horizonte) | `SKY_HORIZON` | `#CBE9FF` |
| Névoa lilás | `FOG_LILAC` | `#C9B8E8` |
| Tom das sombras | `SHADOW_TINT` | `#9E8FCC` |
| Grama | `GRASS` | `#6CC24A` |
| Grama escura | `GRASS_DARK` | `#3F8F3A` |
| Grama clara | `GRASS_LIGHT` | `#9ED15C` |
| Colina distante | `HILL_FAR` | `#7FB08A` |
| Terra da estrada | `DIRT` | `#C89B62` |
| Terra escura / sulcos | `DIRT_DARK` | `#9A7046` |
| Trigo | `WHEAT` | `#E8C35A` |
| Trigo escuro | `WHEAT_DARK` | `#C9963E` |
| Flores | `FLOWER_WHITE` / `_YELLOW` / `_LILAC` / `_RED` | `#FBF6EC` `#F6D04D` `#B79BE0` `#E76F6A` |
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
| Gambeson | `GAMBESON` | `#B9864E` |
| Pele do Murilo (morena) | `SKIN` | `#C98E62` |
| Sombra da pele (quente) | `SKIN_SHADOW` | `#B0707A` |
| Cabelo preto | `HAIR_BLACK` | `#2A2326` |
| Sobrancelhas | `BROWS` | `#3A2C2A` |
| Túnica de lã crua | `TUNIC` | `#8C603F` |
| Remendo da túnica | `TUNIC_PATCH` | `#6B4A33` |
| Calça de pano grosso | `PANTS` | `#B3A386` |
| Botas de couro | `BOOTS` | `#5E3C28` |
| Corda | `ROPE` | `#D2B57A` |
| Capuz de lã cinza | `HOOD` | `#8F9198` |
| Cobertor enrolado | `BLANKET` | `#9C5B45` |
| Contorno (texto da UI) | `OUTLINE` | `#2A1C17` |
| Tom da linha do contorno 3D | `OUTLINE_TINT` | `#4D3342` |

Cores de reino seguem a lore (`docs/lore/enciclopedia.md`): Valdória azul-escuro e prata; Graumark preto e amarelo.

## Proporções

- Personagens com ~1,8 m de altura, **cabeça ~15% maior** que o realista, **mãos e pés grandes**.
- Silhueta legível de longe: tronco largo, poucos detalhes pequenos, cores chapadas por peça de roupa.
- Construções um pouco "inchadas": telhados grandes e inclinados, beirais largos, chaminés grossas.

## Shaders

- **Luz toon** (`godot/shaders/toon_light.gdshaderinc`, usada por todos): um degrau de luz com borda macia, sombra puxada para **lilás** (`SHADOW_TINT`; na pele, `SKIN_SHADOW`, quente), sombra projetada com borda suave, brilho de borda leve do lado iluminado e brilho especular opcional (cabelo, olhos, couro).
- `toon.gdshader`: cor lisa por peça + faces viradas para baixo um pouco mais escuras (dá volume). Materiais saem de `Toon.material(cor, brilho)`, que reaproveita um material por cor.
- `ground.gdshader`: o chão todo. Grama com manchas suaves e a **estrada pintada** no próprio chão (borda irregular, sulcos de carroça, faixa de grama pisada). A curva da estrada é a mesma de `VillageStage._road_x`.
- `foliage.gdshader`: grama, flores e trigo em MultiMesh, cor por instância, base mais escura e balanço do vento.
- `character.gdshader`: personagens, cor lisa (ou textura nos olhos), cor de vértice para remendos, lado de dentro da roupa mais escuro.
- **Contorno em tela** (`screen_outline.gdshader`, nó `ScreenOutline` preso à câmera): acha bordas pela profundidade e pela normal e escurece a cor da própria cena (linha fina, contínua e colorida). Substituiu o contorno por casco invertido, que deixava falhas e "marcas de rascunho" nas quinas.
- Antisserrilhado MSAA 4x, sombras de 8192 px com filtro suave, SSAO leve e brilho (glow) fraco.

## Personagens

- Corpo base com esqueleto e animações CC0 da Quaternius (ver `LICENCAS.md`), **sem as texturas originais**: pele lisa, cores do jogo, luz toon. Só a textura dos olhos ficou.
- O visual é do jogo: roupas geradas por código em `godot/scripts/cloth_builder.gd` (casca do corpo recortada por osso e inflada; barra da túnica, cinto, capuz e cobertor). Como usam os pesos do corpo, deformam junto em qualquer animação.
- Corpo afinado por osso (`ClothBuilder.Body.slim`) para cada personagem ter o físico da ficha. Cabeça +16% e mãos +12% (escala de osso). Rosto do Murilo rejuvenescido por código (mandíbula e queixo mais estreitos, olhos maiores, sobrancelhas finas) e quadril/alto da coxa escondidos sob a túnica para nada atravessar a roupa.
- Animações: parado, andar, trote, corrida, agachado e pulo, misturadas pela velocidade real (o pé não escorrega). As animações só giram ossos (sem posição nem escala, menos a pélvis), então as proporções de cada personagem ficam.
- **Criação de personagem (M2):** corpo masculino e feminino com o mesmo esqueleto; altura por escala; físico por afinamento de osso; rosto deformado por código (formato, nariz, boca, orelhas, juventude); olhos tingidos por cor (`iris_color` no `character.gdshader`); barba por fazer pintada na pele; sardas, cicatrizes e pinta como pequenas peças coladas no rosto.
- Tons de pele: muito clara `#EBC6AA`, clara `#DFB28E`, rosada `#DCA387`, trigueira `#D7A279`, morena `#C98E62`, oliva `#B98A5A`, morena escura `#9C6A44`, parda `#865636`, escura `#6A422B`, muito escura `#4F3121`.
- Cabelo: preto `#2A2326`, castanho-escuro `#4A3226`, castanho `#6E4A30`, ruivo `#A4482A`, loiro-palha `#C9A25E`, loiro-claro `#E2C98E`, grisalho `#8C8A88`, branco `#DEDAD2`.
- Roupa por classe (`Palette.OUTFITS`, túnica): camponês marrom de lã, ferreiro `#6E5B4C`, caçador verde `#5E7A3E`, mercador azul `#3F6A8C`, nobre vinho `#8E2F3A` com corda dourada e capuz azul de Valdória, órfão cinza `#8A8274`.
- Interface: pergaminho `UiTheme.PARCHMENT`, couro nas bordas, tinta escura e azul de Valdória `#1F3A6B` no destaque.
- Prints de perto: `Godot_console.exe --path godot -s res://tools/character_shot.gd -- <pasta>`.

## Ambiente

- Céu procedural azul vivo; **névoa de distância lilás** dá profundidade às colinas em camadas.
- Sol quente (`#FFF8E6`), sombras ligadas até 120 m. Tonemap Filmic, saturação +15%.
- Composição: personagem de costas no terço inferior, horizonte amplo, castelo como ponto focal.

## Câmera

- **Distante** (padrão): braço de 6 m, centralizada. **Ombro**: braço de 2,4 m, deslocada 0,55 m para a direita. Alterna com **V**.
- A câmera usa `SpringArm3D` e encurta ao encostar em paredes (camada 1 "mundo"); ignora o jogador (camada 2).

## Assets

- Cenário: gerado por código (primitivas, MultiMesh e shaders).
- Personagens: corpo base e animações CC0 (Quaternius), em `godot/assets/`.
- Assets novos: **só CC0**, com o seu "sim" antes de cada download e registro em `docs/LICENCAS.md`.
