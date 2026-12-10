extends RefCounted
## Corvin, 44 anos, estalajadeiro do Pouso do Marco Velho. Baixo, largo,
## barba por fazer e um avental que já foi branco. Paga pedágio ao Dente-Podre
## para não queimarem a estalagem, e não gosta de falar disso.

const DATA: Dictionary = {
	"id": "corvin", "npc": "corvin", "speaker": "Corvin",
	"entries": [
		{"node": "porta"},
	],
	"memories": {
		"dente_podre": "Sabe que você perguntou do Dente-Podre.",
		"marco": "Te contou a história do marco velho.",
	},
	"nodes": {
		"porta": {
			"text": "Entra, que a mata lá fora não é lugar de ficar parado. Cerveja, pão, cama com pulga só de um lado. O que vai ser?",
			"alt": {"nobre": "Senhor{|a}! Raro ver gente fina por aqui. A melhor cama é sua. Quer dizer, a menos pior."},
			"choices": [
				{"text": "\"Ver o que tem para vender.\"", "effects": [["abrir", "loja:corvin", 0]]},
				{"text": "\"E o Dente-Podre? Ele aparece por aqui?\"", "effects": [["mem", "corvin", "dente_podre"]],
					"reply": "(Baixa a voz) Aparece quando quer. Eu pago, ele não queima a casa. Quem anda sozinho na mata paga de outro jeito. Vai em grupo, ou vai a cavalo."},
				{"text": "\"Que pedra é aquela na estrada?\"", "requires": ["!mem:corvin:marco"], "why": "Ele já contou",
					"effects": [["mem", "corvin", "marco"], ["rel", "corvin", 1]],
					"reply": "O marco velho. Do tempo das estradas de pedra, antes de Valdória ter nome. Diz quantas léguas faltam para uma cidade que ninguém lembra. A estalagem tem o nome dele."},
				{"text": "Ir embora.", "reply": "A porta fica aberta. A cama, só pagando."},
			],
		},
	},
}
