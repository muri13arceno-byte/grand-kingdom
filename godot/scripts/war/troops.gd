class_name Troops
extends RefCounted
## Tropas do jogador (M9): a sua lança, gente que você recruta, paga e leva para
## a batalha. Fica em GameState.troops como lista de
## {"name", "kind" ("infantaria" ou "arqueiro"), "xp", "kills"}.
## Quem morre na batalha sai da lista; quem volta ganha experiência e vira
## veterano. Soldo por dia junto com o seu; sem dinheiro, alguém deserta.

const RECRUIT_COST: Dictionary[String, int] = {"infantaria": 24, "arqueiro": 34}
const WAGE: Dictionary[String, int] = {"infantaria": 1, "arqueiro": 2}
const KIND_LABELS: Dictionary[String, String] = {"infantaria": "Infantaria", "arqueiro": "Arqueiro"}
## Quantos homens próprios cabem na lança por patente (índice em Ranks.LIST).
const MAX_BY_RANK: Array[int] = [3, 5, 6, 10, 16, 16, 20, 30, 40]
## Se a sua lança tem menos que isso, a Companhia completa com emprestados.
const LOAN_UP_TO: int = 5
const VETERAN_XP: int = 3
## Mérito para cada patente a partir de Veterano (promoção na batalha).
const MERIT_FOR_RANK: Dictionary[int, int] = {2: 10, 3: 15, 4: 22}

const NAMES: Array[String] = ["Aldo", "Benno", "Cord", "Dietl", "Egon", "Frido", "Gerlo", "Hartun", "Ivo",
	"Jost", "Kuno", "Lutz", "Malte", "Noll", "Odo", "Poldi", "Rasso", "Sigo", "Tamme", "Ulmo", "Volk", "Wendel"]


static func max_for(rank: int) -> int:
	return MAX_BY_RANK[clampi(rank, 0, MAX_BY_RANK.size() - 1)]


static func count() -> int:
	return GameState.troops.size()


static func daily_wage() -> int:
	var w: int = 0
	for t: Dictionary in GameState.troops:
		w += WAGE.get(String(t.get("kind", "infantaria")), 1)
	return w


## Por que não dá para recrutar ("" = dá).
static func recruit_block(kind: String) -> String:
	if not RECRUIT_COST.has(kind):
		return "Esse tipo de soldado não existe."
	if not GameState.has_flag(&"alistado"):
		return "Só quem está alistado na Companhia pode ter homens."
	if count() >= max_for(GameState.rank):
		return "Na sua patente cabem %d homens na lança." % max_for(GameState.rank)
	if GameState.coins < RECRUIT_COST[kind]:
		return "Falta dinheiro: o alistamento custa %s." % CharacterOptions.money_text(RECRUIT_COST[kind])
	return ""


## Recruta um homem. Retorna o texto para a tela.
static func recruit(kind: String) -> String:
	var why: String = recruit_block(kind)
	if not why.is_empty():
		return why
	GameState.add_coins(-RECRUIT_COST[kind])
	var used: Array[String] = []
	for t: Dictionary in GameState.troops:
		used.append(String(t.get("name", "")))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([GameState.world_seed, GameState.day, count(), kind])
	var name: String = NAMES[rng.randi() % NAMES.size()]
	var tries: int = 0
	while used.has(name) and tries < NAMES.size():
		name = NAMES[(NAMES.find(name) + 1) % NAMES.size()]
		tries += 1
	GameState.troops.append({"name": name, "kind": kind, "xp": 0, "kills": 0})
	return "%s entrou na sua lança (%s)." % [name, KIND_LABELS[kind].to_lower()]


## Dispensa o homem (índice). Retorna o texto.
static func dismiss(index: int) -> String:
	if index < 0 or index >= count():
		return ""
	var t: Dictionary = GameState.troops[index]
	GameState.troops.remove_at(index)
	return "%s foi dispensado e voltou para casa." % String(t.get("name", "?"))


static func is_veteran(t: Dictionary) -> bool:
	return int(t.get("xp", 0)) >= VETERAN_XP


## Soldo da lança, de manhã. Sem dinheiro, o mais novo deserta.
## Retorna o texto ("" = ninguém para pagar).
static func pay_wages() -> String:
	if GameState.troops.is_empty():
		return ""
	var due: int = daily_wage()
	if GameState.coins >= due:
		GameState.add_coins(-due)
		return "Você pagou o soldo da sua lança: −%s." % CharacterOptions.money_text(due)
	var t: Dictionary = GameState.troops[GameState.troops.size() - 1]
	GameState.troops.remove_at(GameState.troops.size() - 1)
	GameState.add_honor(-3)
	return "Sem soldo para a lança: %s desertou de madrugada." % String(t.get("name", "?"))


## Depois da batalha: quem morreu sai; quem voltou ganha experiência.
## fallen: nomes de quem caiu; kills: nome → abates.
static func after_battle(fallen: Array[String], kills: Dictionary) -> void:
	var keep: Array[Dictionary] = []
	for t: Dictionary in GameState.troops:
		var n: String = String(t.get("name", ""))
		if fallen.has(n):
			continue
		t["xp"] = int(t.get("xp", 0)) + 1 + int(kills.get(n, 0))
		t["kills"] = int(t.get("kills", 0)) + int(kills.get(n, 0))
		keep.append(t)
	GameState.troops.assign(keep)


## Patente depois da batalha: sobe uma de cada vez, a partir de Soldado de
## Linha (a primeira promoção é do sargento), até Sargento.
static func rank_for_merit(merit: int, rank: int) -> int:
	var next: int = rank + 1
	if rank < 1 or next > Ranks.MAX_RANK_WAR or not MERIT_FOR_RANK.has(next):
		return rank
	return next if merit >= MERIT_FOR_RANK[next] else rank


## Lê do save (só o que é válido).
static func read_save(data: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not data is Array:
		return out
	for v: Variant in data:
		if not v is Dictionary:
			continue
		var kind: String = str(v.get("kind", ""))
		var n: String = str(v.get("name", ""))
		if not RECRUIT_COST.has(kind) or n.is_empty():
			continue
		out.append({"name": n, "kind": kind, "xp": _count(v.get("xp", 0)), "kills": _count(v.get("kills", 0))})
	return out


## Número do save: inteiro, decimal ou texto com número; qualquer outra coisa vale 0.
static func _count(v: Variant) -> int:
	if v is int or v is float:
		return maxi(int(v), 0)
	if v is String and (v as String).is_valid_float():
		return maxi(int(float(v)), 0)
	return 0
