class_name Palette
extends RefCounted
## Paleta oficial (espelho de docs/ARTE.md). Mudou aqui, mude lá.

const SKY_TOP: Color = Color("#4FA8EB")
const SKY_HORIZON: Color = Color("#CBE9FF")
const FOG_LILAC: Color = Color("#C9B8E8")
const SHADOW_TINT: Color = Color("#9E8FCC")

const GRASS: Color = Color("#6CC24A")
const GRASS_DARK: Color = Color("#3F8F3A")
const GRASS_LIGHT: Color = Color("#9ED15C")
const HILL_FAR: Color = Color("#7FB08A")
const DIRT: Color = Color("#C89B62")
const DIRT_DARK: Color = Color("#9A7046")
const WHEAT: Color = Color("#E8C35A")
const WHEAT_DARK: Color = Color("#C9963E")

const FLOWER_WHITE: Color = Color("#FBF6EC")
const FLOWER_YELLOW: Color = Color("#F6D04D")
const FLOWER_LILAC: Color = Color("#B79BE0")
const FLOWER_RED: Color = Color("#E76F6A")

const PLASTER: Color = Color("#F3E9D2")
const TIMBER: Color = Color("#5A3A22")
const ROOF_RED: Color = Color("#C8443A")
const ROOF_PURPLE: Color = Color("#7E57A8")
const WOOD: Color = Color("#8B5A33")
const LEAF: Color = Color("#4FA64A")

const STONE: Color = Color("#BDB6A8")
const STONE_DARK: Color = Color("#8C867B")
const TOWER_WHITE: Color = Color("#ECEAE3")
const VALDORIA_BLUE: Color = Color("#1F3A6B")
const VALDORIA_SILVER: Color = Color("#D9DEE6")

const GAMBESON: Color = Color("#B9864E")

# Murilo Corvaz (ficha): pele morena queimada de sol, cabelo preto,
# túnica de lã crua marrom remendada, calça de pano grosso, botas gastas,
# capuz de lã cinza e cobertor enrolado.
const SKIN: Color = Color("#C98E62")
const SKIN_SHADOW: Color = Color("#B0707A")
const HAIR_BLACK: Color = Color("#2A2326")
const BROWS: Color = Color("#3A2C2A")
const TUNIC: Color = Color("#8C603F")
const TUNIC_PATCH: Color = Color("#6B4A33")
const PANTS: Color = Color("#B3A386")
const BOOTS: Color = Color("#5E3C28")
const ROPE: Color = Color("#D2B57A")
const HOOD: Color = Color("#8F9198")
const BLANKET: Color = Color("#9C5B45")
const OUTLINE: Color = Color("#2A1C17")
## Multiplica a cor da cena na linha do contorno (linha "colorida", não preta).
const OUTLINE_TINT: Color = Color("#4D3342")

## Roupa de chegada por classe social (criação de personagem).
## "campones" é a roupa do Murilo. Chaves: tunic, patch, pants, boots, rope, hood, blanket.
const OUTFITS: Dictionary[StringName, Dictionary] = {
	&"campones": {"tunic": TUNIC, "patch": TUNIC_PATCH, "pants": PANTS, "boots": BOOTS,
		"rope": ROPE, "hood": HOOD, "blanket": BLANKET},
	&"ferreiro": {"tunic": Color("#6E5B4C"), "patch": Color("#54453A"), "pants": Color("#8E8170"),
		"boots": Color("#4A3022"), "rope": Color("#5E3C28"), "hood": Color("#5F5B57"), "blanket": Color("#7A5340")},
	&"cacador": {"tunic": Color("#5E7A3E"), "patch": Color("#4A6131"), "pants": Color("#8A7A5A"),
		"boots": Color("#5E3C28"), "rope": Color("#B89A64"), "hood": Color("#6B5A3A"), "blanket": Color("#7E6A48")},
	&"mercador": {"tunic": Color("#3F6A8C"), "patch": Color("#33566F"), "pants": Color("#B3A386"),
		"boots": Color("#5E3C28"), "rope": Color("#5E3C28"), "hood": Color("#8F9198"), "blanket": Color("#B0703F")},
	&"nobre": {"tunic": Color("#8E2F3A"), "patch": Color("#8E2F3A"), "pants": Color("#4A4058"),
		"boots": Color("#3E2A20"), "rope": Color("#C9A24A"), "hood": VALDORIA_BLUE, "blanket": Color("#5A4A6E")},
	&"orfao": {"tunic": Color("#8A8274"), "patch": Color("#6E675B"), "pants": Color("#9C927E"),
		"boots": Color("#5A4636"), "rope": Color("#B8A27A"), "hood": Color("#6F6A66"), "blanket": Color("#7D6E5C")},
	# Só de NPC (não aparecem na criação): hábito do frei, tropa e cavaleiro.
	&"clero": {"tunic": Color("#6B4A33"), "patch": Color("#5A3E2B"), "pants": Color("#6B4A33"),
		"boots": Color("#3E2A20"), "rope": Color("#D9CDB0"), "hood": Color("#6B4A33"), "blanket": Color("#5A3E2B")},
	&"soldado": {"tunic": Color("#3A5688"), "patch": Color("#2F4670"), "pants": Color("#8E8170"),
		"boots": Color("#4A3022"), "rope": Color("#5E3C28"), "hood": Color("#6E7480"), "blanket": Color("#7A5340")},
	# M8: soldados de Graumark (preto e amarelo) e bandidos da mata (trapos).
	&"graumark": {"tunic": Color("#2E2A2C"), "patch": Color("#C9A227"), "pants": Color("#4A4440"),
		"boots": Color("#221C1A"), "rope": Color("#C9A227"), "hood": Color("#3A3436"), "blanket": Color("#5A4A2E")},
	&"bandido": {"tunic": Color("#6E5A3E"), "patch": Color("#4E4232"), "pants": Color("#5E5444"),
		"boots": Color("#3A2A20"), "rope": Color("#8A7450"), "hood": Color("#4A3E30"), "blanket": Color("#6A5440")},
	&"cavaleiro": {"tunic": Color("#9AA3AE"), "patch": Color("#7D8691"), "pants": Color("#4A4F58"),
		"boots": Color("#2E2A28"), "rope": Color("#C9A24A"), "hood": VALDORIA_BLUE, "blanket": VALDORIA_BLUE},
}
