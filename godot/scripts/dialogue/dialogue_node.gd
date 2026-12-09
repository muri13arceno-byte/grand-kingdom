class_name DialogueNode
extends Resource
## Um momento da conversa: o NPC fala e o jogador escolhe uma de 4 falas.

@export var id: String = ""
## Quem fala (vazio = o dono da conversa).
@export var speaker: String = ""
@export_multiline var text: String = ""
@export var alt: Dictionary = {}
@export var choices: Array[DialogueChoice] = []
