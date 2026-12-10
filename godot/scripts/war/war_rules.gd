class_name WarRules
extends RefCounted
## Regras da guerra (M9), sem nós: formações, ordens, moral, flechas, nível de
## detalhe (LOD) por distância da câmera, o cerco por fases e a conta rápida de
## quem ganha quando a batalha termina sem você.
## Tudo aqui é puro (testável sem cena).

enum Formation { LINHA, PAREDE, SOLTA, COLUNA, CUNHA }
enum Order { SEGURAR, CARREGAR, SEGUIR, RECUAR, AVANCAR }
enum Kind { INFANTARIA, ARQUEIROS, CAVALARIA, ARIETE }

const FORMATION_LABELS: Dictionary[int, String] = {
	Formation.LINHA: "Linha", Formation.PAREDE: "Parede de escudos", Formation.SOLTA: "Solta",
	Formation.COLUNA: "Coluna", Formation.CUNHA: "Cunha",
}
const ORDER_LABELS: Dictionary[int, String] = {
	Order.SEGURAR: "Segurar posição", Order.CARREGAR: "Carregar", Order.SEGUIR: "Seguir você",
	Order.RECUAR: "Recuar", Order.AVANCAR: "Avançar",
}
const KIND_LABELS: Dictionary[int, String] = {
	Kind.INFANTARIA: "Infantaria", Kind.ARQUEIROS: "Arqueiros", Kind.CAVALARIA: "Cavalaria", Kind.ARIETE: "Aríete",
}
## Ordem em que a tecla de formação troca (cada tipo usa as que fazem sentido).
const FORMATIONS_FOR: Dictionary[int, Array] = {
	Kind.INFANTARIA: [Formation.LINHA, Formation.PAREDE, Formation.SOLTA, Formation.COLUNA],
	Kind.ARQUEIROS: [Formation.LINHA, Formation.SOLTA, Formation.COLUNA],
	Kind.CAVALARIA: [Formation.CUNHA, Formation.LINHA, Formation.COLUNA],
	Kind.ARIETE: [Formation.COLUNA],
}

# ---------------------------------------------------------------- formações

## Fileiras da linha (quantos de fundo).
const LINE_RANKS: int = 3
## Espaço entre vizinhos (lado, fundo), em metros, a pé.
const SPACING: Dictionary[int, Vector2] = {
	Formation.LINHA: Vector2(1.5, 1.7),
	Formation.PAREDE: Vector2(1.0, 1.25),
	Formation.SOLTA: Vector2(3.2, 3.0),
	Formation.COLUNA: Vector2(1.4, 1.5),
	Formation.CUNHA: Vector2(1.6, 1.8),
}
## Cavalo ocupa mais espaço.
const MOUNTED_SPACING: float = 2.1
## Velocidade de marcha do esquadrão (m/s) por formação (a pé).
const MARCH_SPEED: Dictionary[int, float] = {
	Formation.LINHA: 2.0, Formation.PAREDE: 1.1, Formation.SOLTA: 2.3, Formation.COLUNA: 2.4, Formation.CUNHA: 2.2,
}
const CAVALRY_TROT: float = 4.2
const CAVALRY_CHARGE: float = 8.0
## Quanto mais rápido que a marcha o soldado anda para alcançar o seu lugar.
const CATCH_UP: float = 1.6
const RUN_SPEED: float = 4.2


## Lugar do membro i (de n) na formação: x para a direita, y para trás,
## relativo ao líder do esquadrão (que fica no meio da primeira fileira).
static func slot_offset(formation: int, i: int, n: int, mounted: bool = false) -> Vector2:
	var sp: Vector2 = SPACING.get(formation, SPACING[Formation.LINHA])
	if mounted:
		sp *= MOUNTED_SPACING
	n = maxi(n, 1)
	match formation:
		Formation.COLUNA:
			var cols: int = mini(3, n)
			var row: int = i / cols
			var col: int = center_out(i % cols, mini(cols, n - row * cols))
			var in_row1: int = mini(cols, n - row * cols)
			return Vector2((col - (in_row1 - 1) * 0.5) * sp.x, row * sp.y)
		Formation.CUNHA:
			# Fileira r tem 2r+1 cavaleiros: a ponta na frente.
			var r: int = 0
			var start: int = 0
			while start + 2 * r + 1 <= i:
				start += 2 * r + 1
				r += 1
			var k: int = i - start
			return Vector2((k - r) * sp.x, r * sp.y)
		_:
			var ranks: int = 2 if formation == Formation.SOLTA else LINE_RANKS
			ranks = mini(ranks, n)
			var cols2: int = ceili(float(n) / float(ranks))
			var row2: int = i / cols2
			# A última fileira, incompleta, fica no meio.
			var in_row: int = mini(cols2, n - row2 * cols2)
			# Cada fileira enche do meio para as pontas: o 0 (o líder) fica no meio da frente.
			var col2: int = center_out(i % cols2, in_row)
			return Vector2((col2 - (in_row - 1) * 0.5) * sp.x, row2 * sp.y)


## A k-ésima coluna de uma fileira de w, do meio para as pontas (meio, direita, esquerda...).
static func center_out(k: int, w: int) -> int:
	var m: int = (w - 1) / 2
	if k == 0:
		return m
	return m + (k + 1) / 2 if k % 2 == 1 else m - k / 2


## Largura da frente da formação (m).
static func front_width(formation: int, n: int, mounted: bool = false) -> float:
	var lo: float = 0.0
	var hi: float = 0.0
	for i: int in n:
		var o: Vector2 = slot_offset(formation, i, n, mounted)
		lo = minf(lo, o.x)
		hi = maxf(hi, o.x)
	return hi - lo


## Velocidade de marcha do esquadrão.
static func march_speed(formation: int, kind: int, charging: bool = false) -> float:
	if kind == Kind.CAVALARIA:
		return CAVALRY_CHARGE if charging else CAVALRY_TROT
	var s: float = MARCH_SPEED.get(formation, 2.0)
	return s * (1.6 if charging and formation != Formation.PAREDE else 1.0)


## Próxima formação na troca (tecla 6).
static func next_formation(kind: int, current: int) -> int:
	var list: Array = FORMATIONS_FOR.get(kind, FORMATIONS_FOR[Kind.INFANTARIA])
	var at: int = list.find(current)
	return int(list[(at + 1) % list.size()])


# ---------------------------------------------------------------- moral

const MORALE_START: float = 100.0
## Abaixo disso o esquadrão foge.
const ROUT_AT: float = 20.0
## Quanto da moral some se o esquadrão inteiro morresse (dividido por cabeça).
const LOSS_WEIGHT: float = 70.0
const LEADER_LOSS: float = 10.0
## Esquadrão amigo fugiu perto / inimigo fugiu.
const ALLY_ROUT: float = -5.0
const ENEMY_ROUT: float = 8.0
## Você perto (15 m) segura a moral: perdas pesam menos (mais com Liderança).
const PRESENCE_RADIUS: float = 15.0


## Moral depois de perder `lost` de um esquadrão de `size` (presença 0..1).
static func morale_after_loss(morale: float, size: int, lost: int, presence: float = 0.0) -> float:
	var per: float = LOSS_WEIGHT / float(maxi(size, 1))
	var mult: float = 1.0 - 0.35 * clampf(presence, 0.0, 1.0)
	return clampf(morale - per * lost * mult, 0.0, 100.0)


## Presença do jogador (0..1): perto e com Liderança.
static func presence(distance: float, lideranca: int) -> float:
	if distance > PRESENCE_RADIUS:
		return 0.0
	return clampf(0.5 + lideranca / 200.0, 0.0, 1.0)


static func routs(morale: float) -> bool:
	return morale < ROUT_AT


# ---------------------------------------------------------------- flechas

const ARROW_SPEED: float = 42.0
const ARROW_GRAVITY: float = 9.8
const BOW_MIN_RANGE: float = 12.0
const BOW_RANGE: float = 80.0
const ARROW_DAMAGE: float = 26.0
const SHOT_TIME: Vector2 = Vector2(3.6, 5.2)
## Raio em que a flecha pega alguém (m).
const ARROW_HIT_RADIUS: float = 0.42
## Cerco: chance de a ameia segurar a flecha em quem defende a muralha.
const MERLON_COVER: float = 0.45


## Velocidade inicial para acertar `to` saindo de `from` (tiro baixo).
## Longe demais: o maior alcance, na direção do alvo.
static func arrow_velocity(from: Vector3, to: Vector3, speed: float = ARROW_SPEED) -> Vector3:
	var flat: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	var d: float = flat.length()
	if d < 0.01:
		return Vector3(0, speed, 0)
	var dir: Vector3 = flat / d
	var h: float = to.y - from.y
	var g: float = ARROW_GRAVITY
	var v2: float = speed * speed
	var root: float = v2 * v2 - g * (g * d * d + 2.0 * h * v2)
	var angle: float = PI * 0.25
	if root >= 0.0:
		angle = atan((v2 - sqrt(root)) / (g * d))
	return dir * cos(angle) * speed + Vector3(0, sin(angle) * speed, 0)


## Erro de mira (raio em m) pela distância e pela habilidade de Arco (0..100).
static func arrow_spread(distance: float, arco: int) -> float:
	return (0.3 + distance * 0.026) * (1.0 - clampf(arco, 0, 100) / 160.0)


## Chance de a flecha pegar em quem está na formação (solta espalha).
static func formation_arrow_mult(formation: int) -> float:
	match formation:
		Formation.SOLTA:
			return 0.45
		Formation.PAREDE:
			return 0.8
		_:
			return 1.0


## O escudo segura a flecha? Precisa estar virado para quem atirou, e levantado
## (ou na parede de escudos, que anda com eles erguidos).
static func shield_stops_arrow(facing: Vector3, to_shooter: Vector3, raised: bool) -> bool:
	if not raised:
		return false
	var f: Vector2 = Vector2(facing.x, facing.z).normalized()
	var s: Vector2 = Vector2(to_shooter.x, to_shooter.z).normalized()
	return f.dot(s) > 0.3


## Parte do corpo que a flecha pega (roll 0..1).
static func arrow_part(roll: float) -> StringName:
	if roll < 0.14:
		return &"cabeca"
	if roll < 0.6:
		return &"tronco"
	if roll < 0.8:
		return &"braco"
	return &"perna"


# ---------------------------------------------------------------- LOD

## Até onde (m) o soldado é "perto": animação todo quadro, sombra de verdade,
## braço por IK e contorno. Depois: "meio" e "longe".
const LOD_NEAR: float = 22.0
const LOD_FAR: float = 50.0
## No máximo tantos soldados com o detalhe cheio de uma vez (os mais perto).
const NEAR_CAP: int = 14
## Folga para não ficar trocando de nível na borda.
const LOD_HYSTERESIS: float = 3.0
## De quantos em quantos quadros a animação anda em cada nível.
const ANIM_EVERY: Array[int] = [1, 4, 10]
## De quantos em quantos quadros o soldado pensa (escolhe alvo, decide golpe).
const THINK_EVERY: Array[int] = [2, 3, 6]
## Contorno em tela na batalha: some entre essas distâncias.
const OUTLINE_FADE: Vector2 = Vector2(LOD_NEAR, LOD_FAR - 8.0)


## Nível de detalhe pela distância (0 perto, 1 meio, 2 longe), com folga
## para quem já estava num nível.
static func lod_tier(distance: float, current: int = -1) -> int:
	var near: float = LOD_NEAR
	var far: float = LOD_FAR
	if current == 0:
		near += LOD_HYSTERESIS
	elif current == 1:
		near -= LOD_HYSTERESIS
		far += LOD_HYSTERESIS
	elif current == 2:
		far -= LOD_HYSTERESIS
	if distance <= near:
		return 0
	if distance <= far:
		return 1
	return 2


static func anim_every(tier: int) -> int:
	return ANIM_EVERY[clampi(tier, 0, 2)]


static func think_every(tier: int) -> int:
	return THINK_EVERY[clampi(tier, 0, 2)]


## Sombra de verdade só perto; no meio e longe, só a sombra redonda no chão.
static func real_shadow(tier: int) -> bool:
	return tier == 0


# ---------------------------------------------------------------- cerco por fases

enum SiegePhase { APROXIMACAO, PORTAO, PRACA, FIM }
const SIEGE_PHASES: Array[Dictionary] = [
	{"id": &"aproximacao", "title": "1. Até a muralha",
		"goal": "Leve o aríete até o portão debaixo das flechas. A infantaria pode pôr as escadas."},
	{"id": &"portao", "title": "2. O portão",
		"goal": "Proteja o aríete até o portão ceder. Quem subiu as escadas limpa a muralha."},
	{"id": &"praca", "title": "3. A praça",
		"goal": "Tome a praça do mercado: fique nela sem defensores por perto."},
]
const GATE_HP: float = 100.0
const RAM_SPEED: float = 1.2
const RAM_CREW: int = 6
const RAM_SWING_TIME: float = 2.8
const RAM_HIT: float = 7.5
const LADDER_SET_TIME: float = 6.0
const LADDER_CLIMB_TIME: float = 3.0
const CAPTURE_RADIUS: float = 9.0
const CAPTURE_TIME: float = 15.0


## Dano de uma pancada do aríete com `crew` empurrando.
static func ram_damage(crew: int) -> float:
	if crew < 2:
		return 0.0
	return RAM_HIT * clampf(float(crew) / float(RAM_CREW), 0.0, 1.0)


## Velocidade do aríete com `crew` empurrando (menos de 2 não anda).
static func ram_speed(crew: int) -> float:
	if crew < 2:
		return 0.0
	return RAM_SPEED * clampf(0.4 + 0.6 * float(crew) / float(RAM_CREW), 0.0, 1.0)


## Progresso da tomada da praça (0..1). Só sobe sem defensor na praça.
static func capture_step(progress: float, attackers_in: int, defenders_in: int, delta: float) -> float:
	if defenders_in > 0:
		return maxf(progress - delta / CAPTURE_TIME * 0.5, 0.0)
	if attackers_in <= 0:
		return progress
	var rate: float = clampf(0.6 + attackers_in * 0.1, 0.6, 1.5)
	return minf(progress + delta / CAPTURE_TIME * rate, 1.0)


# ---------------------------------------------------------------- conta rápida

## Força de um lado para a conta rápida: soma de vida × arma × moral.
static func side_strength(units: Array[Dictionary]) -> float:
	var s: float = 0.0
	for u: Dictionary in units:
		var mult: float = 1.0
		match int(u.get("kind", Kind.INFANTARIA)):
			Kind.CAVALARIA:
				mult = 2.2
			Kind.ARQUEIROS:
				mult = 0.8
		s += float(u.get("health", 100.0)) / 100.0 * mult * (0.4 + 0.6 * float(u.get("morale", 100.0)) / 100.0)
	return s


## Quem ganha sem você: 0 = Valdória, 1 = Graumark. roll 0..1 decide o
## empate apertado (quem tem mais força tem mais chance).
static func auto_winner(valdoria: float, graumark: float, roll: float) -> int:
	var total: float = valdoria + graumark
	if total <= 0.0:
		return 1
	return 0 if roll < valdoria / total else 1


# ---------------------------------------------------------------- comando

## Oficiais de Valdória por esquadrão: [nome, patente, mérito].
const OFFICERS: Dictionary[StringName, Array] = {
	&"inf": ["Sargento Brunn", 4, 30],
	&"arq": ["Cabo Wessel", 3, 16],
	&"cav": ["Sir Aldric Vane", 6, 40],
	&"ram": ["Cabo Ottmar", 3, 14],
}


## Manda quem tem a patente mais alta; na mesma patente, quem tem mais mérito.
static func outranks(rank: int, merit: int, other_rank: int, other_merit: int) -> bool:
	return rank > other_rank or (rank == other_rank and merit > other_merit)
