extends RefCounted
## Bertram, 52 anos, cavalariço da Companhia do Vau. Baixo, largo, careca com
## coroa de cabelo grisalho e barba cheia, cheira a feno e a couro. Fala mais
## com os cavalos do que com gente, e gosta mais deles também. Foi escudeiro de
## um cavaleiro que morreu em Tornemor; ficou com os cavalos e com as manias.

const DATA: Dictionary = {
	"id": "bertram", "npc": "bertram", "speaker": "Bertram",
	"entries": [
		{"if": ["quest:licoes_de_sela=feita"], "node": "amigo"},
		{"if": ["quest:licoes_de_sela@relatar"], "node": "relatar"},
		{"if": ["quest:licoes_de_sela=ativa"], "node": "treino"},
		{"if": ["!flag:alistado"], "node": "civil"},
		{"node": "oferta"},
	],
	"memories": {
		"preco": "Te disse quanto custa um cavalo e riu da sua cara.",
		"montador": "Sabe que você já montava antes de chegar.",
		"medo": "Sabe que você tem medo de cavalo, e achou honesto.",
		"castanho": "Te contou a história do Castanho.",
		"quebrou": "Lembra da lança que você quebrou.",
	},
	"nodes": {
		"civil": {
			"text": "(Escovando um cavalo castanho, sem olhar) Cavalo da companhia é para quem está no livro do frei. Paisano não encosta nem no rabo.",
			"choices": [
				{"text": "\"E onde fica esse livro?\"", "reply": "Na mesa do toldo azul. O frei escreve, você assina com o nome ou com um risco. Depois volta aqui."},
				{"text": "\"Bonito animal.\"", "effects": [["rel", "bertram", 1]],
					"reply": "(Para de escovar) É. É sim. O nome dele é Castanho. Não tem imaginação quem deu, mas o cavalo é bom."},
				{"text": "\"Quanto custa um cavalo desses?\"", "effects": [["mem", "bertram", "preco"]],
					"reply": "Mais do que você vale, rapaz. Duas pratas um rocim bom. Esse aqui, nem por três."},
				{"text": "Ir embora."},
			],
		},
		"oferta": {
			"text": "Recruta. O sargento quer gente que saiba ficar em cima de um cavalo sem cair na primeira poça. Eu tenho o cavalo. Você tem o traseiro?",
			"alt": {"nobre": "Ora, um fidalgo. Aposto que tinha cavalariço em casa. Aqui o cavalariço sou eu, e eu não limpo bota de ninguém. Mas o cavalo eu empresto, se souber tratar dele.",
				"graumark": "Sotaque do leste. Em Graumark vocês montam bem, eu sei, vi de perto. Aqui o cavalo é de Valdória, então trata direito."},
			"choices": [
				{"text": "\"Quero aprender a montar e a lutar a cavalo.\"", "requires": ["cabe:lanca_freixo"],
					"effects": [["missao", "licoes_de_sela", "comeca"], ["flag", "cavalo_emprestado", true], ["item", "lanca_freixo", 1], ["rel", "bertram", 1]],
					"reply": "Assim que eu gosto. Esse é o Castanho. Toma a lança. W pede mais, S pede menos, as rédeas fazem o resto. No campo da liça tem a quintana e as argolas. Três em cheio na quintana, três argolas na lança, e a gente conversa."},
				{"text": "\"Eu monto desde criança.\"", "requires": ["skill:montaria>=10", "cabe:lanca_freixo"],
					"effects": [["missao", "licoes_de_sela", "comeca"], ["flag", "cavalo_emprestado", true], ["item", "lanca_freixo", 1], ["mem", "bertram", "montador"], ["rel", "bertram", 1], ["merito", "", 1]],
					"reply": "Monta, é? Então mostra. O Castanho, a lança, o campo da liça. Quintana em cheio três vezes e as três argolas. Se cair, eu conto pro pátio inteiro."},
				{"text": "\"Tenho medo de cavalo, para falar a verdade.\"", "requires": ["cabe:lanca_freixo"],
					"effects": [["missao", "licoes_de_sela", "comeca"], ["flag", "cavalo_emprestado", true], ["item", "lanca_freixo", 1], ["mem", "bertram", "medo"], ["rel", "bertram", 2]],
					"reply": "(Ri pela primeira vez) Bom. Quem não tem medo cai mais. O Castanho é manso. Começa no passo, só depois galopa. A lança e a quintana ficam para quando você parar de tremer."},
				{"text": "\"Agora não.\"", "reply": "O cavalo não vai a lugar nenhum. Eu também não."},
			],
		},
		"treino": {
			"text": "E aí? O Castanho ainda tem as quatro patas? Quintana em cheio e as argolas, é isso que eu quero ver.",
			"choices": [
				{"text": "\"Como acerto a quintana em cheio?\"",
					"reply": "A galope, vindo da estrebaria para o fundo. Botão direito abaixa a lança; o mouse leva a ponta para os lados. Bate no meio do alvo. Bateu torto, o braço gira rápido e o saco vem nas tuas costas. Devagar demais, também."},
				{"text": "\"E as argolas?\"",
					"reply": "Na outra pista. Lança abaixada a passada inteira, a ponta dentro da argola. Não precisa levantar entre uma e outra. Quem vai rápido demais erra; quem vai devagar demais cansa o braço."},
				{"text": "\"Quebrei a lança. Tem outra?\"", "requires": ["flag:lanca_quebrada", "coins>=2", "cabe:lanca_freixo"], "why": "Sua lança está inteira, faltam 2 cobres ou ela não cabe na mochila",
					"effects": [["moedas", "", -2], ["item", "lanca_freixo", 1], ["flag", "lanca_quebrada", false], ["mem", "bertram", "quebrou"]],
					"reply": "Freixo não dá em árvore. Quer dizer, dá, mas dá trabalho. Dois cobres. E tenta quebrar na quintana, não no meu portão."},
				{"text": "Ir embora."},
			],
		},
		"relatar": {
			"text": "Eu vi da cerca. Três em cheio e as argolas. Não ficou bonito, mas ficou.",
			"alt": {"esquentado": "Eu vi da cerca. Você monta como quem briga em taverna. Mas acertou. Três em cheio e as argolas."},
			"choices": [
				{"text": "\"O Castanho obedece bem.\"", "effects": [["missao", "licoes_de_sela", "feita"], ["merito", "", 1], ["rel", "bertram", 1], ["rep", "companhia", 2]],
					"reply": "Obedece quem sabe pedir. Fica com ele para treinar. Continua da companhia, mas agora ele te conhece."},
				{"text": "\"Fui eu que fiz tudo, ele só correu.\"", "effects": [["missao", "licoes_de_sela", "feita"], ["merito", "", 1], ["rel", "bertram", -1]],
					"reply": "Sei. Na guerra, quando ele levar a flechada no teu lugar, você me diz isso de novo. Fica com ele. Trata bem."},
				{"text": "\"Quero aprender mais.\"", "effects": [["missao", "licoes_de_sela", "feita"], ["merito", "", 1], ["rel", "bertram", 2], ["mem", "bertram", "castanho"]],
					"reply": "Então escuta: o Castanho era do Sir Aldo. Aldo caiu em Tornemor, o cavalo trouxe o corpo sozinho de volta. Cavalo bom lembra o caminho de casa. Fica com ele."},
				{"text": "Ir embora.", "reply": "Volta quando quiser contar."},
			],
		},
		"amigo": {
			"text": "(Passando sebo numa sela) O Castanho comeu bem hoje. E você?",
			"choices": [
				{"text": "\"Me conta do Castanho.\"", "effects": [["mem", "bertram", "castanho"]],
					"reply": "Era do Sir Aldo. Aldo caiu em Tornemor, e o cavalo voltou sozinho com o corpo atravessado na sela. Três dias de estrada. Cavalo bom lembra o caminho de casa."},
				{"text": "\"Quebrei a lança. Tem outra?\"", "requires": ["flag:lanca_quebrada", "coins>=2", "cabe:lanca_freixo"], "why": "Sua lança está inteira, faltam 2 cobres ou ela não cabe na mochila",
					"effects": [["moedas", "", -2], ["item", "lanca_freixo", 1], ["flag", "lanca_quebrada", false], ["mem", "bertram", "quebrou"]],
					"reply": "De novo? Dois cobres. Eu devia cobrar três."},
				{"text": "\"Quanto custa um cavalo meu?\"", "effects": [["mem", "bertram", "preco"]],
					"reply": "Duas pratas, um rocim. Em Tornemor, com a guerra, vão pedir quatro. Junta soldo e reza."},
				{"text": "Ir embora."},
			],
		},
	},
}
