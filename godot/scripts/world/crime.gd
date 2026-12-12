class_name Crime
extends RefCounted
## Crimes com testemunhas (M6). Quem vê é quem está perto, virado para você e
## com luz para enxergar: de noite, na chuva e na neblina se vê bem menos.
## Agachar e a Furtividade encurtam a distância. Colado em alguém, ele ouve.
## Pego (escolha 4A): multa, ou chibatadas no pátio se não tiver como pagar;
## a reputação cai e quem viu lembra.

## Distância máxima em que alguém te vê roubando, com sol e céu limpo (m).
const SIGHT_RANGE: float = 15.0
## Campo de visão (graus).
const FOV_DEG: float = 120.0
## Tão perto que ouve mesmo de costas (m).
const HEAR_RANGE: float = 1.8
const CROUCH_MULT: float = 0.6
## Multa: base mais o dobro do valor do que ia levar (cobres).
const FINE_BASE: int = 10
## Chibatadas: tiram esta fração da vida e deixam um vergão nas costas.
const LASH_DAMAGE: float = 0.45


## Quanto alcança a vista de alguém agora (m), com luz, clima, agachar e Furtividade.
static func sight_range(sight: float, crouching: bool, stealth: int) -> float:
	return SIGHT_RANGE * sight * (CROUCH_MULT if crouching else 1.0) * (1.0 - clampi(stealth, 0, 100) * 0.004)


## Alguém em `from`, olhando para `forward`, vê quem está em `target`?
static func sees(from: Vector3, forward: Vector3, target: Vector3, reach: float, crouching: bool) -> bool:
	var to: Vector3 = target - from
	to.y = 0.0
	var d: float = to.length()
	if d <= HEAR_RANGE * (0.5 if crouching else 1.0):
		return true
	if d > reach:
		return false
	var f: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	return f.dot(to / d) >= cos(deg_to_rad(FOV_DEG * 0.5))


## Testemunhas entre os observadores {"id", "node": Node3D} (o rosto do nó
## aponta para +Z, como os modelos dos NPCs). Nó escondido não vê.
static func witnesses(observers: Array[Dictionary], target: Vector3, crouching: bool) -> Array[String]:
	var sight: float = Weather.sight(GameState.weather(), GameState.daylight())
	var reach: float = sight_range(sight, crouching, int(GameState.skills.get(&"furtividade", 0)))
	var out: Array[String] = []
	for o: Dictionary in observers:
		var n: Node3D = o["node"]
		if n == null or not n.is_visible_in_tree():
			continue
		var fwd: Vector3 = n.global_transform.basis.z
		if sees(n.global_position, fwd, target, reach, crouching):
			out.append(String(o["id"]))
	return out


static func fine_for(value: int) -> int:
	return FINE_BASE + value * 2


## Pego roubando: aplica a pena. Retorna {"text", "fine" (cobres pagos), "lashed" (bool)}.
## Quem leva as chibatadas é o lutador do jogador (fighter pode ser null nos testes).
static func punish(witness_ids: Array[String], value: int, fighter: Fighter) -> Dictionary:
	var fine: int = fine_for(value)
	var lashed: bool = GameState.coins < fine
	var text: String = ""
	if lashed:
		if fighter != null:
			var dmg: int = int(fighter.max_health * LASH_DAMAGE)
			fighter.health = maxf(1.0, fighter.health - dmg)
			fighter.health_changed.emit(fighter.health, fighter.max_health)
			var w: Dictionary = Wounds.make(CombatRules.DmgType.BLUNT, dmg, &"tronco", fighter.max_health)
			if not w.is_empty():
				w["grave"] = false
				fighter.wounds.add(w)
		text = "Sem dinheiro para a multa: dez chibatadas no pátio, na frente de todos."
		Factions.change(&"companhia", -2)
	else:
		GameState.add_coins(-fine)
		text = "Multa de %s, paga ali mesmo ao Guarda Orrin." % CharacterOptions.money_text(fine)
	Factions.change(&"povo", -8)
	Factions.change(&"valdoria", -4)
	GameState.add_merit(-2)
	GameState.add_honor(-10)
	GameState.change_relation(&"gunilde", -3)
	for id: String in witness_ids:
		GameState.remember(StringName(id), "crime")
	GameState.remember(&"gunilde", "ladrao")
	GameState.set_flag(&"pego_roubando", int(GameState.get_flag(&"pego_roubando", 0)) + 1)
	return {"text": text, "fine": 0 if lashed else fine, "lashed": lashed}
