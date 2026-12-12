class_name Encounters
extends RefCounted
## Encontros na estrada (M8). Cada trecho de viagem pode ter um encontro, com
## chance pelo perigo do trecho (WorldMap.leg_danger), pelas horas na estrada e
## por estar a cavalo. Quem aparece depende do trecho: perto da capital mais
## desertores e viajantes; na mata os homens do Dente-Podre; perto da fronteira
## os batedores de Graumark.
##
## Um encontro é um dicionário {"kind", "a", "b", "f" (onde no trecho, 0..1),
## "foes" (quantos), "toll" (pedágio)}. As escolhas e o que cada uma faz estão
## aqui; a luta em si acontece na região "estrada" (RoadFight).

const KINDS: Dictionary[String, Dictionary] = {
	"bandidos": {"title": "Homens do Dente-Podre",
		"text": "Três vultos saem do meio das árvores e fecham a estrada. Porretes, uma espada enferrujada, sorrisos podres. \"Pedágio da mata, soldadinho.\""},
	"desertores": {"title": "Desertores com fome",
		"text": "Dois homens magros, de túnica azul rasgada, sentados na beira da estrada. Arrancaram a torre do peito. Olham para a sua mochila como cachorro olha osso."},
	"batedores": {"title": "Batedores de Graumark",
		"text": "Cascos na curva. Três cavaleiros de preto e amarelo, escudo com o lobo. Batedores do Esfolador, longe das linhas. Já te viram."},
	"viajante": {"title": "Um mascate na estrada",
		"text": "Um velho puxa uma mula carregada de panelas e fitas. Para, tira o chapéu e sorri sem dentes. \"Notícia é de graça, rapaz. O resto se paga.\""},
}

## Quem aparece em cada tipo de estrada (pesos).
const WHO: Dictionary[String, Dictionary] = {
	"estrada": {"desertores": 0.35, "viajante": 0.35, "bandidos": 0.3},
	"mata": {"bandidos": 0.6, "desertores": 0.2, "viajante": 0.2},
	"fronteira": {"batedores": 0.45, "bandidos": 0.2, "desertores": 0.2, "viajante": 0.15},
}

const FOES: Dictionary[String, int] = {"bandidos": 3, "desertores": 2, "batedores": 3, "viajante": 0}

## Boatos do mascate (o último fala dos exércitos no mapa).
const RUMORS: Array[String] = [
	"Dizem que o Dente-Podre era sargento do rei. Desertou com a caixa do soldo e nunca mais saiu da mata.",
	"No Acampamento de Sorvale pagam o pão a peso de prata. Quem leva comida para lá volta com a bolsa cheia, se voltar.",
	"Peixe seco no Vau Cinzento custa quase nada. Lá na frente, vale ouro.",
	"Em Tornemor já comem os cavalos. Os nobres primeiro, os de carga depois.",
	"O mercador de cavalos de Aldermarch, aquele das estepes, sabe de tudo antes de todo mundo. Desconfio dele.",
]


## Chance de encontro num trecho (0..1).
static func chance(danger: float, hours: float, mounted: bool) -> float:
	var c: float = danger * clampf(hours / 7.0, 0.3, 1.5)
	if mounted:
		c *= 0.75
	return clampf(c, 0.0, 0.9)


## Sorteio fixo pela semente do mundo, pelo dia e pelo trecho.
static func rng_for(a: StringName, b: StringName, salt: String = "") -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([GameState.world_seed, GameState.day, int(GameState.minute / 30.0), String(a), String(b), salt])
	return rng


## Sorteia o encontro de um trecho ({} = viagem tranquila).
## force: tipo obrigatório (a ordem de caça manda achar os bandidos).
static func roll(leg: Dictionary, hours: float, mounted: bool, force: String = "") -> Dictionary:
	var a: StringName = leg["a"]
	var b: StringName = leg["b"]
	var rng: RandomNumberGenerator = rng_for(a, b)
	var kind: String = force
	if kind.is_empty():
		var night: bool = Calendar.daylight(GameState.minute, GameState.day) < 0.3
		var danger: float = WorldMap.leg_danger(a, b, WorldMap.now_days(), night)
		if rng.randf() >= chance(danger, hours, mounted):
			return {}
		var weights: Dictionary = (WHO.get(String(leg.get("who", "estrada")), WHO["estrada"]) as Dictionary).duplicate()
		if not WorldMap.hostile_near(a, b, WorldMap.now_days()).is_empty():
			weights["batedores"] = float(weights.get("batedores", 0.0)) + 0.5
		kind = _pick(weights, rng.randf())
	return make(kind, a, b, rng.randf_range(0.3, 0.7))


static func make(kind: String, a: StringName, b: StringName, f: float) -> Dictionary:
	return {"kind": kind, "a": a, "b": b, "f": f, "foes": int(FOES.get(kind, 0)), "toll": toll(GameState.coins)}


static func _pick(weights: Dictionary, roll_value: float) -> String:
	var total: float = 0.0
	for k: Variant in weights:
		total += float(weights[k])
	var x: float = roll_value * total
	for k: Variant in weights:
		x -= float(weights[k])
		if x <= 0.0:
			return String(k)
	return String(weights.keys().back())


## Pedágio dos bandidos: metade da bolsa, entre 3 e 30 cobres.
static func toll(coins: int) -> int:
	return clampi(coins / 2, 3, 30)


static func title(enc: Dictionary) -> String:
	return String(KINDS[enc["kind"]]["title"])


static func text(enc: Dictionary) -> String:
	return String(KINDS[enc["kind"]]["text"])


## Mesma regra das falas: 50% quando a habilidade iguala a dificuldade.
static func skill_chance(skill: StringName, dc: int) -> float:
	var s: int = int(GameState.skills.get(skill, 0))
	return clampf(0.5 + (s - dc) * 0.025, 0.1, 0.95)


static func food_uid(inv: Inventory) -> int:
	for id: StringName in [&"pao", &"carne_seca", &"peixe_seco"]:
		var uid: int = inv.find_uid(id)
		if uid >= 0:
			return uid
	return -1


## Escolhas: [{"id", "text", "ok", "why"}]. Sempre de 2 a 4.
static func choices(enc: Dictionary, mounted: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var flee: String = "Esporear e fugir" if mounted else "Correr para o mato"
	match String(enc["kind"]):
		"bandidos":
			out.append({"id": "lutar", "text": "Lutar", "ok": true})
			var t: int = int(enc["toll"])
			out.append({"id": "pagar", "text": "Pagar o pedágio (%s)" % CharacterOptions.money_text(t),
				"ok": GameState.coins >= t, "why": "Você não tem isso tudo"})
			out.append({"id": "fugir", "text": flee, "ok": true})
			out.append({"id": "entregar", "text": "Entregar a bolsa inteira", "ok": true})
		"desertores":
			out.append({"id": "lutar", "text": "Lutar", "ok": true})
			out.append({"id": "comida", "text": "Dar comida a eles", "ok": food_uid(GameState.inventory) >= 0,
				"why": "Você não tem comida"})
			out.append({"id": "ameacar", "text": "Mandar sumirem (Fala)", "ok": true})
			out.append({"id": "fugir", "text": flee, "ok": true})
		"batedores":
			out.append({"id": "lutar", "text": "Lutar", "ok": true})
			out.append({"id": "fugir", "text": flee, "ok": true})
			out.append({"id": "esconder", "text": "Sair da estrada e se esconder (Furtividade)", "ok": true})
		_:
			out.append({"id": "conversar", "text": "\"Que notícias o senhor traz?\"", "ok": true})
			out.append({"id": "comprar", "text": "Comprar um pão (2 cobres)", "ok": GameState.coins >= 2, "why": "Falta dinheiro"})
			out.append({"id": "seguir", "text": "Seguir viagem", "ok": true})
	return out


## Chance de fugir: a cavalo quase sempre (pelo cavalo); a pé, pouca.
static func flee_chance(enc: Dictionary, mounted: bool, horse_speed: float) -> float:
	if mounted:
		var c: float = 0.8 * horse_speed
		if enc["kind"] == "batedores":
			c -= 0.25  # eles também estão a cavalo
		return clampf(c, 0.2, 0.95)
	var base: float = 0.3 if enc["kind"] != "batedores" else 0.1
	return clampf(base + int(GameState.skills.get(&"furtividade", 0)) * 0.003, 0.05, 0.6)


## Aplica a escolha. Volta {"text", "fight" (bool), "done" (bool: segue viagem)}.
static func resolve(enc: Dictionary, choice: String, mounted: bool, horse_speed: float = 1.0,
		rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = rng_for(enc["a"], enc["b"], choice)
	var inv: Inventory = GameState.inventory
	match choice:
		"lutar":
			return {"text": "Você puxa a arma.", "fight": true, "done": false}
		"pagar":
			var t: int = int(enc["toll"])
			if not GameState.add_coins(-t):
				return {"text": "Você não tem isso tudo.", "fight": false, "done": false}
			return {"text": "Eles contam as moedas, riem e abrem caminho. Um deles cospe na sua bota.", "fight": false, "done": true}
		"entregar":
			var all: int = GameState.coins
			GameState.add_coins(-all)
			Factions.change(&"companhia", -1)
			GameState.add_honor(-2)
			return {"text": "Você joga a bolsa no chão. Eles pegam e somem na mata, rindo.", "fight": false, "done": true}
		"comida":
			var uid: int = food_uid(inv)
			if uid < 0:
				return {"text": "Você não tem comida.", "fight": false, "done": false}
			inv.remove(uid, 1)
			Factions.change(&"povo", 1)
			GameState.add_honor(4)
			return {"text": "O mais velho pega a comida com as duas mãos. \"Que a Chama te guarde, irmão.\" Eles somem para o oeste.", "fight": false, "done": true}
		"ameacar":
			var ok: bool = rng.randf() < skill_chance(&"fala", 20)
			GameState.train_skill(&"fala", 1.0 if ok else 2.0)
			if ok:
				return {"text": "Eles se olham, medem sua arma e se afastam devagar, sem virar as costas.", "fight": false, "done": true}
			return {"text": "\"Fome dá coragem, soldado.\" Eles se levantam com as facas.", "fight": true, "done": false}
		"fugir":
			if rng.randf() < flee_chance(enc, mounted, horse_speed):
				return {"text": "Você escapa. Os gritos ficam para trás.", "fight": false, "done": true, "fled": true}
			return {"text": "Não dá. Eles te alcançam.", "fight": true, "done": false}
		"esconder":
			var c: float = skill_chance(&"furtividade", 30) - (0.15 if mounted else 0.0)
			var hid: bool = rng.randf() < c
			GameState.train_skill(&"furtividade", 1.5)
			if hid:
				return {"text": "Você se joga no meio dos arbustos. Os cavalos passam a dez passos. Ninguém olha.", "fight": false, "done": true}
			return {"text": "Um galho estala. \"Ali!\" Os batedores viram os cavalos.", "fight": true, "done": false}
		"conversar":
			var i: int = rng.randi() % (RUMORS.size() + 1)
			var t2: String = army_rumor() if i >= RUMORS.size() else RUMORS[i]
			return {"text": "\"%s\" O mascate ajeita o chapéu e segue." % t2, "fight": false, "done": true}
		"comprar":
			if not GameState.add_coins(-2):
				return {"text": "Falta dinheiro.", "fight": false, "done": false}
			if inv.add(&"pao") < 0:
				GameState.add_coins(2)
				return {"text": "Não cabe na mochila.", "fight": false, "done": false}
			return {"text": "Pão de ontem, duro como pedra. Mas é pão.", "fight": false, "done": true}
		"seguir":
			return {"text": "Você acena e segue.", "fight": false, "done": true}
	return {"text": "", "fight": false, "done": true}


## Boato sobre onde estão os batedores de Graumark agora.
static func army_rumor() -> String:
	for army: Dictionary in WorldMap.ARMIES:
		if army["id"] == &"batedores":
			var p: Vector2 = WorldMap.army_pos(army, WorldMap.now_days())
			var best: StringName = WorldMap.START
			var best_d: float = INF
			for id: StringName in WorldMap.visible_places():
				var d: float = p.distance_to(WorldMap.place(id)["pos"])
				if d < best_d:
					best_d = d
					best = id
			return "Vi cavaleiros de preto e amarelo perto de %s. Se for para lá, vá de olho aberto." % WorldMap.place_name(best)
	return RUMORS[0]


# ---------------------------------------------------------------- fim da luta

## Prêmio de quem venceu: moedas e às vezes alguma coisa. Retorna o texto.
static func loot(enc: Dictionary, rng: RandomNumberGenerator = null) -> String:
	if rng == null:
		rng = rng_for(enc["a"], enc["b"], "saque")
	var kind: String = enc["kind"]
	var n: int = int(enc.get("foes", 2))
	var coins: int = 0
	var items: Array[StringName] = []
	match kind:
		"bandidos":
			coins = rng.randi_range(3, 10) * n
			if rng.randf() < 0.35:
				items.append(&"espada_curta")
		"batedores":
			coins = rng.randi_range(5, 14) * n
			if rng.randf() < 0.3:
				items.append(&"escudo_redondo")
			if rng.randf() < 0.5:
				items.append(&"carne_seca")
		_:
			coins = rng.randi_range(0, 3)
	GameState.add_coins(coins)
	var got: PackedStringArray = []
	if coins > 0:
		got.append(CharacterOptions.money_text(coins))
	for id: StringName in items:
		if GameState.inventory.can_carry(id) and GameState.inventory.add(id) >= 0:
			got.append(ItemCatalog.get_item(id).display_name.to_lower())
	if kind == "batedores":
		Factions.change(&"valdoria", 3)
		Factions.change(&"graumark", -3)
	elif kind == "bandidos":
		Factions.change(&"povo", 2)
	if got.is_empty():
		return "Nada nos bolsos deles além de piolho."
	return "Nos corpos: %s." % ", ".join(got)


## Quem perdeu acorda roubado (GDD, decisão 16). Retorna o texto.
static func robbed(enc: Dictionary) -> String:
	var lost: int = GameState.coins
	GameState.add_coins(-lost)
	var inv: Inventory = GameState.inventory
	var taken: String = ""
	if enc["kind"] == "desertores":
		var uid: int = food_uid(inv)
		while uid >= 0:
			inv.remove(uid, 999)
			uid = food_uid(inv)
		taken = " Levaram a comida."
	elif enc["kind"] == "bandidos":
		var best_uid: int = -1
		var best_value: int = 0
		for e: Dictionary in inv.entries:
			var item: ItemData = Inventory.item_of(e)
			if item != null and not inv.is_equipped(int(e["uid"])) and item.value > best_value:
				best_value = item.value
				best_uid = int(e["uid"])
		if best_uid >= 0:
			taken = " Levaram também: %s." % Inventory.item_of(inv.get_entry(best_uid)).display_name.to_lower()
			inv.remove(best_uid, 999)
	var bag: String = " A bolsa sumiu (%s)." % CharacterOptions.money_text(lost) if lost > 0 else ""
	return "Você acorda na beira da estrada, com a boca cheia de terra.%s%s" % [bag, taken]
