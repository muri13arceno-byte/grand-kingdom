extends RefCounted
## Sir Edric Vane, cavaleiro-capitão da Companhia do Vau. Frio, justo,
## reservado. Promove por mérito comprovado. Bastardo de barão, sagrado em
## batalha: os nobres o desprezam por isso.

const DATA: Dictionary = {
	"id": "edric", "npc": "edric", "speaker": "Sir Edric Vane",
	"entries": [
		{"if": ["rank>=1"], "node": "soldado"},
		{"node": "recruta"},
	],
	"memories": {
		"cavalaria": "Lembra que você perguntou como se chega a cavaleiro.",
		"informou": "Sabe que foi você quem contou das listas do frei.",
		"ambicioso": "Lembra que você quer ser cavaleiro.",
		"insolente": "Lembra que você perguntou quanto ele ganha.",
		"respeitoso": "Lembra que você se ajoelhou sem dizer nada.",
		"devoto": "Lembra que você rezou pela companhia.",
	},
	"nodes": {
		"recruta": {
			"text": "Recruta. Fale, se for importante. Se não for, o pátio é ali.",
			"choices": [
				{"text": "\"Como se chega a cavaleiro, senhor?\"",
					"alt": {"sonho": "\"Eu vou ser cavaleir{o|a}, senhor. Como se chega lá?\""},
					"effects": [["mem", "edric", "cavalaria"]],
					"reply": "Fazendo, diante de nobres, algo que eles não conseguem ignorar. E sobrevivendo. A segunda parte é a difícil."},
				{"text": "\"O Frei Odo vende listas de nomes ao Cabo Tibald.\"",
					"requires": ["flag:viu_lista", "!mem:edric:informou"], "why": "Você não sabe de nada que interesse a ele",
					"effects": [["mem", "edric", "informou"], ["merito", "", 2], ["rel", "edric", 1], ["depois", "odo_investigado", 0], ["mem", "frei_odo", "dedurou"]],
					"reply": "...Listas. Interessante que você saiba ler, recruta. Vou olhar isso. Não fale disso com mais ninguém."},
				{"text": "\"Que a Chama guarde a companhia, senhor.\"", "requires": ["faith:devoto"],
					"effects": [["fe", "", 1], ["rel", "edric", 1], ["mem", "edric", "devoto"]],
					"reply": "Que guarde. E que o escudo guarde o que a Chama esquecer."},
				{"text": "\"Nada, senhor.\"", "reply": "Então não me faça perder o dia."},
			],
		},
		"soldado": {
			"text": "Soldado. Gamell diz que você ainda está vivo. Bom começo.",
			"choices": [
				{"text": "\"O que espera da gente em Tornemor, senhor?\"",
					"reply": "Que fiquem de pé quando a cavalaria de Graumark vier. Uma vez. Depois a gente conversa."},
				{"text": "\"O Frei Odo vende listas de nomes ao Cabo Tibald.\"",
					"requires": ["flag:viu_lista", "!mem:edric:informou"], "why": "Você não sabe de nada que interesse a ele",
					"effects": [["mem", "edric", "informou"], ["merito", "", 2], ["rel", "edric", 1], ["depois", "odo_investigado", 0], ["mem", "frei_odo", "dedurou"]],
					"reply": "Listas. Vou olhar isso. Bom trabalho, soldado."},
				{"text": "\"Por que o senhor me escolheu?\"",
					"reply": "Não escolhi. Você não fugiu. Nesta companhia, isso basta para começar."},
				{"text": "Bater o punho no peito e sair.", "effects": [["rel", "edric", 1]]},
			],
		},
	},
}
