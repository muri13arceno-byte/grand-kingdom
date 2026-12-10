class_name Ranks
extends RefCounted
## Patentes militares de Valdória (docs/lore/enciclopedia.md), do mais baixo ao
## mais alto, com o soldo por dia em cobres (escudeiro e acima não têm soldo).
## Sobe-se por mérito visto pelos superiores (GDD, decisão 10). No M5 só dá para
## chegar a Soldado de Linha; o resto vem com a guerra.

const LIST: Array[Dictionary] = [
	{"id": &"recruta", "label": "Recruta de Infantaria", "soldo": 2},
	{"id": &"soldado", "label": "Soldado de Linha", "soldo": 3},
	{"id": &"veterano", "label": "Veterano", "soldo": 4},
	{"id": &"cabo", "label": "Cabo de Lança", "soldo": 6},
	{"id": &"sargento", "label": "Sargento", "soldo": 10},
	{"id": &"escudeiro", "label": "Escudeiro", "soldo": 0},
	{"id": &"cavaleiro", "label": "Cavaleiro", "soldo": 0},
	{"id": &"bandeirado", "label": "Cavaleiro Bandeirado", "soldo": 0},
	{"id": &"senhor", "label": "Senhor", "soldo": 0},
]
## Mérito para a primeira promoção (Recruta → Soldado de Linha).
const MERIT_SOLDADO: int = 6
## Até onde o sargento promove na conversa (escolha 4A do M5).
const MAX_RANK_NOW: int = 1
## M9: até onde se sobe por mérito na guerra (o Marechal promove depois da batalha).
const MAX_RANK_WAR: int = 4


static func label(rank: int) -> String:
	return String(LIST[clampi(rank, 0, LIST.size() - 1)]["label"])


static func soldo(rank: int) -> int:
	return int(LIST[clampi(rank, 0, LIST.size() - 1)]["soldo"])


## O que o sargento acha de você, sem número (escolha 1B).
static func opinion(merit: int, rank: int) -> String:
	if rank >= 1:
		if merit >= MERIT_SOLDADO + 6:
			return "O sargento já não grita com você. Com os outros, sim."
		return "\"Soldado. Não deixa subir pra cabeça.\" O sargento ainda te vigia."
	if merit < 0:
		return "\"Problema.\" O sargento está de olho em você, e não é por bem."
	if merit < 3:
		return "\"Mais uma batata na fila.\" O sargento nem sabe seu nome."
	if merit < MERIT_SOLDADO:
		return "\"Talvez preste.\" O sargento já sabe seu nome."
	return "O sargento falou seu nome para Sir Edric."
