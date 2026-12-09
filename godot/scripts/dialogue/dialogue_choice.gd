class_name DialogueChoice
extends Resource
## Uma fala que o jogador pode escolher (sempre 4 por ponto de escolha: GDD,
## "Diálogo"). Os ícones de impacto saem de `effects` (DialogueEffects.icons),
## nunca escritos à mão.

## Texto padrão e variações por traço da ficha (temperamento, fé, classe,
## reino, motivo, sexo): {"esquentado": "...", "devoto": "..."}.
@export_multiline var text: String = ""
@export var alt: Dictionary = {}
## Efeitos: {"tipo", "alvo", "valor"} (tipos em DialogueEffects.TYPES).
@export var effects: Array[Dictionary] = []
## Condições para poder escolher (DialogueCond). Falhou = fala apagada com cadeado.
@export var requires: PackedStringArray = []
## Motivo do cadeado quando a condição não tem texto automático.
@export var why: String = ""
## Próximo ponto: id do nó, "" para encerrar, ou lista [{"if": [...], "node": id}]
## (o primeiro que passar; sem "if" = sempre).
var next: Variant = ""
## Teste de habilidade: {"skill": "fala", "dc": 25, "fail": id_do_no}. Pode falhar.
@export var check: Dictionary = {}
## Efeitos se o teste falhar (no lugar de `effects`).
@export var fail_effects: Array[Dictionary] = []
## Resposta curta do NPC quando a conversa acaba nesta fala.
@export var reply: String = ""
