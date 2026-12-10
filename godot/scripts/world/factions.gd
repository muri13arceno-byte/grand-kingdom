class_name Factions
extends RefCounted
## Facções e reputação (M6). Cada facção guarda um número de −100 a +100 no
## GameState.reputation, mas o jogador só vê palavras (escolha 2A), como no
## mérito. A reputação muda preços, falas trancadas e como te tratam.

const MIN_REP: int = -100
const MAX_REP: int = 100

## Ordem em que aparecem no diário.
const LIST: Array[StringName] = [&"companhia", &"valdoria", &"povo", &"clero", &"graumark"]

const INFO: Dictionary[StringName, Dictionary] = {
	&"companhia": {"name": "Companhia do Vau", "short": "a Companhia do Vau", "color": Color("#8C603F"),
		"desc": "Os recrutas e a tropa do Pátio. Lembram de quem segura a fila e de quem dedura."},
	&"valdoria": {"name": "Coroa de Valdória", "short": "a Coroa de Valdória", "color": Color("#2F5A9E"),
		"desc": "Oficiais, guardas e nobres do Rei Ottmar. A lei do reino e a forca."},
	&"povo": {"name": "Povo de Aldermarch", "short": "o povo de Aldermarch", "color": Color("#6E8B3D"),
		"desc": "Camponeses, vendedores e a vivandeira. Decidem quanto você paga e o que fica sabendo."},
	&"clero": {"name": "Clero da Chama", "short": "o clero da Chama", "color": Color("#D9A13B"),
		"desc": "Frades e lectores da Fé da Chama Única. Perdoam por dinheiro, condenam de graça."},
	&"graumark": {"name": "Graumark", "short": "Graumark", "color": Color("#7A2E2E"),
		"desc": "O invasor do leste. Por enquanto só um nome que todo mundo cospe."},
}

## Reputação de começo de cada facção (somada à da ficha: reino e fé).
const START: Dictionary[StringName, int] = {
	&"companhia": 0, &"valdoria": 0, &"povo": 0, &"clero": 0, &"graumark": -30,
}


static func name_of(id: StringName) -> String:
	return String(INFO[id]["name"]) if INFO.has(id) else String(id).capitalize()


static func short_of(id: StringName) -> String:
	return String(INFO[id]["short"]) if INFO.has(id) else String(id).capitalize()


static func color_of(id: StringName) -> Color:
	return INFO[id]["color"] if INFO.has(id) else Color("#7A6A58")


static func get_rep(id: StringName) -> int:
	return int(GameState.reputation.get(id, 0))


## Soma à reputação (limitada a −100..+100). Retorna o valor novo.
static func change(id: StringName, amount: int) -> int:
	var before: int = get_rep(id)
	var after: int = clampi(before + amount, MIN_REP, MAX_REP)
	GameState.reputation[id] = after
	if tier(before) != tier(after):
		EventBus.reputation_tier_changed.emit(id, tier(after))
	return after


## Degrau da reputação (−3 a +3), usado para as palavras e para os preços.
static func tier(rep: int) -> int:
	if rep <= -60:
		return -3
	if rep <= -25:
		return -2
	if rep < -5:
		return -1
	if rep <= 5:
		return 0
	if rep < 25:
		return 1
	if rep < 60:
		return 2
	return 3


## O que a facção acha de você, em palavras (sem número).
static func opinion(id: StringName) -> String:
	match tier(get_rep(id)):
		-3: return "te odeiam"
		-2: return "são hostis com você"
		-1: return "desconfiam de você"
		0: return "não te conhecem"
		1: return "já ouviram falar bem de você"
		2: return "te respeitam"
	return "te honram"


## Multiplicador do preço de compra com quem é dessa facção: −3 → +30%, +3 → −15%.
static func price_mult(id: StringName) -> float:
	var t: int = tier(get_rep(id))
	return 1.0 - t * 0.05 if t > 0 else 1.0 - t * 0.1


## Reputação de começo: a padrão mais o que vem da ficha.
static func starting(from_sheet: Dictionary) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for id: StringName in START:
		out[id] = START[id]
	for k: Variant in from_sheet:
		var id: StringName = StringName(str(k))
		out[id] = clampi(int(out.get(id, 0)) + int(from_sheet[k]), MIN_REP, MAX_REP)
	# Quem veio de Graumark é visto pelo povo como espião, e lá ainda tem quem fale com ele.
	if GameState.sheet != null and GameState.sheet.kingdom == &"graumark":
		out[&"povo"] = clampi(out[&"povo"] - 15, MIN_REP, MAX_REP)
		out[&"graumark"] = 10
	return out
