extends RefCounted
## Ansel de Morvo, 17 anos, bastardo de um cavaleiro pobre. Arrogante, chama
## camponês de "terra" ou "enxada", quer ser escudeiro antes de todos.

const DATA: Dictionary = {
	"id": "ansel", "npc": "ansel", "speaker": "Ansel de Morvo",
	"entries": [
		{"if": ["mem:ansel:apanhou"], "node": "depois_soco"},
		{"if": ["mem:ansel:bateu"], "node": "depois_soco"},
		{"if": ["rank>=1"], "node": "promovido"},
		{"node": "provoca"},
	],
	"memories": {
		"respondeu": "Lembra que você respondeu à altura.",
		"submisso": "Acha que você sabe o seu lugar. Abaixo dele.",
		"apanhou": "Levou um soco seu na frente do pátio inteiro.",
		"bateu": "Te derrubou a socos e conta isso pra todo mundo.",
		"sangue": "Sabe que você também tem sangue nobre.",
		"inveja": "Sabe que você foi promovid{o|a} antes dele. Não perdoa.",
	},
	"nodes": {
		"provoca": {
			"text": "Mais terra pra lança. De onde você saiu, enxada? Do rabo de uma vaca? Não chega perto, que o cheiro de esterco gruda.",
			"alt": {"nobre": "Hm. Sangue bom na lama das levas? De que casa você é? Não, deixa. Se fosse alguém, estaria a cavalo, como eu deveria estar.",
				"graumark": "Ouvi o sotaque. Graumarkiano na Companhia do Vau? Espião ou idiota? Os dois, aposto."},
			"choices": [
				{"text": "\"Da mesma lama que você. Só que sem o nariz empinado.\"",
					"effects": [["rel", "ansel", -2], ["mem", "ansel", "respondeu"], ["depois", "rival_ansel", 0]],
					"reply": "Hah. Vamos ver quem fica de pé no Vau, enxada."},
				{"text": "Dar um soco na cara dele.", "requires": ["temp:esquentado"],
					"effects": [["briga", "ansel", 0], ["crime", "gamell", 1], ["rel", "ansel", -4], ["merito", "", -1]],
					"reply": "Você... você me BATEU? Vem, enxada. Vem!"},
				{"text": "\"Tem razão. Sou só um camponês.\"",
					"alt": {"nobre": "\"Minha casa é tão boa quanto a sua. Talvez melhor.\""},
					"effects": [["rel", "ansel", 1], ["mem", "ansel", "submisso"]],
					"reply": "Pelo menos sabe o seu lugar. Isso já é mais que os outros."},
				{"text": "Ignorar e passar reto.", "reply": "Isso, enxada. Anda."},
			],
		},
		"depois_soco": {
			"text": "Você. Ainda tem gosto de sangue na minha boca. Na frente, eu vou estar ao seu lado. Reza para eu não esquecer o escudo.",
			"choices": [
				{"text": "\"Foi justo. Você pediu.\"", "effects": [["rel", "ansel", -1]], "reply": "Justo. Hah. Justo é o que eu digo que é."},
				{"text": "\"Paz, Ansel. Vamos morrer no mesmo rio.\"", "effects": [["rel", "ansel", 2]],
					"reply": "...Talvez. Mas eu morro primeiro de pé, e você de joelhos."},
				{"text": "\"Quer outra?\"", "requires": ["temp:esquentado"], "effects": [["rel", "ansel", -2]],
					"reply": "Não aqui. O sargento está olhando. Depois."},
				{"text": "Ir embora."},
			],
		},
		"promovido": {
			"text": "Soldado de Linha. Você. Um enxada com divisa. Sir Edric deve estar bebendo com o Gamell. Eu tive aulas de espada desde os oito anos.",
			"choices": [
				{"text": "\"E mesmo assim ficou na fila.\"", "effects": [["rel", "ansel", -2], ["mem", "ansel", "inveja"]],
					"reply": "Por enquanto. Escudeiro não se faz com mingau."},
				{"text": "\"Você vai subir também, Ansel.\"", "effects": [["rel", "ansel", 1]], "reply": "Claro que vou. Antes de você chegar no próximo."},
				{"text": "\"Treina comigo. Você sabe espada, eu sei apanhar.\"", "effects": [["rel", "ansel", 2], ["depois", "treino_ansel", 0]],
					"reply": "...Hah. Talvez. Se você não feder."},
				{"text": "Ignorar."},
			],
		},
	},
}
