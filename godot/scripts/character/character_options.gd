class_name CharacterOptions
extends RefCounted
## Catálogo e regras da criação de personagem (M2).
## - STEPS: as 11 etapas e os campos de cada uma.
## - FIELDS_UI: como cada campo aparece na tela (escolha, barra, cor, texto).
## - Listas de opções com rótulo, descrição e efeitos.
## - derive(): o que a ficha dá (atributos, habilidades, moedas, itens,
##   reputação inicial, missão pessoal) e story(): a frase de história.
## Textos da lore seguem docs/lore/enciclopedia.md.

const SKILLS: Array[StringName] = [&"esgrima", &"montaria", &"arco", &"lideranca",
		&"fala", &"comercio", &"medicina", &"furtividade"]
const SKILL_LABELS: Dictionary[StringName, String] = {
	&"esgrima": "Esgrima", &"montaria": "Montaria", &"arco": "Arco", &"lideranca": "Liderança",
	&"fala": "Fala", &"comercio": "Comércio", &"medicina": "Medicina", &"furtividade": "Furtividade",
}
const ATTRIBUTES: Array[StringName] = [&"forca", &"vigor", &"agilidade", &"astucia"]
const ATTRIBUTE_LABELS: Dictionary[StringName, String] = {
	&"forca": "Força", &"vigor": "Vigor", &"agilidade": "Agilidade", &"astucia": "Astúcia",
}
const ATTRIBUTE_BASE: int = 5

# ---------------------------------------------------------------- etapas

const STEPS: Array[Dictionary] = [
	{"title": "Corpo", "subtitle": "Quem chega ao Pátio das Levas?",
		"fields": [&"sex", &"height", &"build", &"age"]},
	{"title": "Rosto", "subtitle": "O rosto que a guerra ainda não marcou (ou já marcou).",
		"fields": [&"skin", &"face_shape", &"eye_shape", &"eye_color", &"brows",
			&"nose_width", &"nose_length", &"mouth_width", &"ear_size", &"marks"]},
	{"title": "Cabelo e barba", "subtitle": "Cortado a faca na véspera da partida, ou não.",
		"fields": [&"hair_style", &"hair_color", &"beard"]},
	{"title": "Origem", "subtitle": "De onde você vem muda como o mundo te trata.",
		"fields": [&"kingdom", &"social_class", &"parents", &"siblings", &"reason"]},
	{"title": "Aptidões", "subtitle": "O que suas mãos já sabem fazer.",
		"fields": [&"craft", &"fight_exp", &"horse_exp"]},
	{"title": "Fé", "subtitle": "Afeta o que o clero e os devotos esperam de você.",
		"fields": [&"faith"]},
	{"title": "Temperamento", "subtitle": "Afeta as falas que você pode escolher.",
		"fields": [&"temperament"]},
	{"title": "Segredo", "subtitle": "Um peso que ninguém mais conhece. Vira uma missão pessoal.",
		"fields": [&"secret"]},
	{"title": "Pertences", "subtitle": "O que a origem te deu, e uma coisa que é só sua.",
		"fields": [&"keepsake"]},
	{"title": "Nome", "subtitle": "Para a nobreza você é ninguém. Para os seus, tem nome.",
		"fields": [&"first_name", &"family_name", &"family_origin"]},
	{"title": "Ficha", "subtitle": "Confira tudo antes de partir.", "fields": []},
]

## kind: choice (botões), multi (vários), color (amostras), slider (-1..1 ou 0..1),
## int (número inteiro), text (texto livre).
const FIELDS_UI: Dictionary[StringName, Dictionary] = {
	&"sex": {"label": "Sexo", "kind": "choice", "list": "SEXES"},
	&"height": {"label": "Altura", "kind": "slider", "min": 0.0, "max": 1.0},
	&"build": {"label": "Porte", "kind": "choice", "list": "BUILDS"},
	&"age": {"label": "Idade aparente", "kind": "int", "min": 15, "max": 50},
	&"skin": {"label": "Pele", "kind": "color", "list": "SKINS"},
	&"face_shape": {"label": "Formato do rosto", "kind": "choice", "list": "FACE_SHAPES"},
	&"eye_shape": {"label": "Olhos", "kind": "choice", "list": "EYE_SHAPES"},
	&"eye_color": {"label": "Cor dos olhos", "kind": "color", "list": "EYE_COLORS"},
	&"brows": {"label": "Sobrancelhas", "kind": "choice", "list": "BROWS"},
	&"nose_width": {"label": "Nariz: fino ↔ largo", "kind": "slider", "min": -1.0, "max": 1.0},
	&"nose_length": {"label": "Nariz: curto ↔ comprido", "kind": "slider", "min": -1.0, "max": 1.0},
	&"mouth_width": {"label": "Boca: estreita ↔ larga", "kind": "slider", "min": -1.0, "max": 1.0},
	&"ear_size": {"label": "Orelhas: pequenas ↔ grandes", "kind": "slider", "min": -1.0, "max": 1.0},
	&"marks": {"label": "Marcas", "kind": "multi", "list": "MARKS"},
	&"hair_style": {"label": "Cabelo", "kind": "choice", "list": "HAIR_STYLES"},
	&"hair_color": {"label": "Cor do cabelo", "kind": "color", "list": "HAIR_COLORS"},
	&"beard": {"label": "Barba", "kind": "choice", "list": "BEARDS"},
	&"kingdom": {"label": "Reino natal", "kind": "choice", "list": "KINGDOMS"},
	&"social_class": {"label": "Classe social", "kind": "choice", "list": "CLASSES"},
	&"parents": {"label": "Pais", "kind": "choice", "list": "PARENTS"},
	&"siblings": {"label": "Irmãos", "kind": "int", "min": 0, "max": 6},
	&"reason": {"label": "Por que deixou o lar", "kind": "choice", "list": "REASONS"},
	&"craft": {"label": "Ofício", "kind": "choice", "list": "CRAFTS"},
	&"fight_exp": {"label": "Experiência de luta", "kind": "choice", "list": "FIGHT_EXP"},
	&"horse_exp": {"label": "Experiência com cavalos", "kind": "choice", "list": "HORSE_EXP"},
	&"faith": {"label": "Fé", "kind": "choice", "list": "FAITHS"},
	&"temperament": {"label": "Temperamento", "kind": "choice", "list": "TEMPERAMENTS"},
	&"secret": {"label": "Segredo ou peso", "kind": "choice", "list": "SECRETS"},
	&"keepsake": {"label": "Objeto sentimental", "kind": "choice", "list": "KEEPSAKES"},
	&"first_name": {"label": "Nome", "kind": "text", "max": 18},
	&"family_name": {"label": "Apelido de família", "kind": "text", "max": 18},
	&"family_origin": {"label": "De onde vem o apelido (opcional)", "kind": "text", "max": 160},
}

# ---------------------------------------------------------------- 1. corpo

const SEXES: Array[Dictionary] = [
	{"id": &"masculino", "label": "Homem", "desc": "A tropa é feita de homens; ninguém vai estranhar você na fila."},
	{"id": &"feminino", "label": "Mulher",
		"desc": "Mulher armada é rara e desprezada em Valdória: \"mulher na tropa traz azar\". Vão duvidar de você até provar o contrário com sangue."},
]

const BUILDS: Array[Dictionary] = [
	{"id": &"magro", "label": "Magro", "label_f": "Magra", "desc": "Ossudo e seco. Mais ágil, menos força.",
		"attr": {&"agilidade": 1, &"forca": -1}},
	{"id": &"medio", "label": "Médio", "label_f": "Média", "desc": "Nem forte nem fraco.", "attr": {}},
	{"id": &"forte", "label": "Forte", "desc": "Ombros largos e braço pesado.", "attr": {&"forca": 2, &"agilidade": -1}},
	{"id": &"atarracado", "label": "Atarracado", "label_f": "Atarracada", "desc": "Baixo, largo e difícil de derrubar.",
		"attr": {&"forca": 1, &"vigor": 1, &"agilidade": -1}},
]

# ---------------------------------------------------------------- 2. rosto

const SKINS: Array[Dictionary] = [
	{"id": &"muito_clara", "label": "Muito clara", "color": Color("#EBC6AA")},
	{"id": &"clara", "label": "Clara", "color": Color("#DFB28E")},
	{"id": &"rosada", "label": "Rosada", "color": Color("#DCA387")},
	{"id": &"trigueira", "label": "Trigueira", "color": Color("#D7A279")},
	{"id": &"morena", "label": "Morena (de sol)", "color": Color("#C98E62")},
	{"id": &"oliva", "label": "Oliva", "color": Color("#B98A5A")},
	{"id": &"morena_escura", "label": "Morena escura", "color": Color("#9C6A44")},
	{"id": &"parda", "label": "Parda", "color": Color("#865636")},
	{"id": &"escura", "label": "Escura", "color": Color("#6A422B")},
	{"id": &"muito_escura", "label": "Muito escura", "color": Color("#4F3121")},
]

const FACE_SHAPES: Array[Dictionary] = [
	{"id": &"oval", "label": "Oval", "desc": "Rosto equilibrado."},
	{"id": &"quadrado", "label": "Quadrado", "desc": "Mandíbula larga e marcada."},
	{"id": &"fino", "label": "Fino", "desc": "Rosto estreito e comprido."},
	{"id": &"redondo", "label": "Redondo", "desc": "Bochechas cheias e queixo curto."},
]

const EYE_SHAPES: Array[Dictionary] = [
	{"id": &"amendoado", "label": "Amendoados"},
	{"id": &"redondo", "label": "Redondos"},
	{"id": &"estreito", "label": "Estreitos"},
	{"id": &"grande", "label": "Grandes"},
]

const EYE_COLORS: Array[Dictionary] = [
	{"id": &"castanho_escuro", "label": "Castanho-escuro", "color": Color("#4A2E1E")},
	{"id": &"castanho", "label": "Castanho", "color": Color("#7A4A2A")},
	{"id": &"mel", "label": "Mel", "color": Color("#B07A30")},
	{"id": &"verde", "label": "Verde", "color": Color("#4F7A3A")},
	{"id": &"azul", "label": "Azul", "color": Color("#3E6E9E")},
	{"id": &"cinza", "label": "Cinza", "color": Color("#7D8790")},
]

const BROWS: Array[Dictionary] = [
	{"id": &"fina", "label": "Finas"},
	{"id": &"reta", "label": "Retas"},
	{"id": &"grossa", "label": "Grossas"},
	{"id": &"arqueada", "label": "Arqueadas"},
]

const MARKS: Array[Dictionary] = [
	{"id": &"sardas", "label": "Sardas", "desc": "Pintinhas de sol no nariz e nas bochechas."},
	{"id": &"cicatriz_bochecha", "label": "Cicatriz na bochecha", "desc": "Um corte antigo, de briga ou de foice."},
	{"id": &"cicatriz_sobrancelha", "label": "Sobrancelha cortada", "desc": "Uma risca que divide a sobrancelha."},
	{"id": &"pinta", "label": "Pinta", "desc": "Uma pinta escura perto da boca."},
]

# ---------------------------------------------------------------- 3. cabelo

## model: arquivo em assets/characters/base; for: corpo em que foi modelado.
const HAIR_STYLES: Array[Dictionary] = [
	{"id": &"curto", "label": "Curto", "model": "Hair_SimpleParted", "for": &"masculino", "spec": 0.12},
	{"id": &"raspado", "label": "Raspado", "model": "Hair_Buzzed", "model_f": "Hair_BuzzedFemale", "for": &"masculino", "for_f": &"feminino", "spec": 0.06},
	{"id": &"longo", "label": "Longo", "model": "Hair_Long", "for": &"feminino"},
	{"id": &"coque", "label": "Coque", "model": "Hair_Buns", "for": &"feminino"},
	{"id": &"careca", "label": "Careca", "model": ""},
]

const HAIR_COLORS: Array[Dictionary] = [
	{"id": &"preto", "label": "Preto", "color": Color("#2A2326")},
	{"id": &"castanho_escuro", "label": "Castanho-escuro", "color": Color("#4A3226")},
	{"id": &"castanho", "label": "Castanho", "color": Color("#6E4A30")},
	{"id": &"ruivo", "label": "Ruivo", "color": Color("#A4482A")},
	{"id": &"loiro_palha", "label": "Loiro-palha", "color": Color("#C9A25E")},
	{"id": &"loiro_claro", "label": "Loiro-claro", "color": Color("#E2C98E")},
	{"id": &"grisalho", "label": "Grisalho", "color": Color("#8C8A88")},
	{"id": &"branco", "label": "Branco", "color": Color("#DEDAD2")},
]

const BEARDS: Array[Dictionary] = [
	{"id": &"nenhuma", "label": "Sem barba"},
	{"id": &"por_fazer", "label": "Por fazer"},
	{"id": &"cheia", "label": "Cheia", "model": "Hair_Beard"},
]

# ---------------------------------------------------------------- 4. origem

## rep: reputação inicial com Valdória (onde o jogo começa).
const KINGDOMS: Array[Dictionary] = [
	{"id": &"valdoria", "label": "Valdória", "place": "Valdória", "people": "valdoriano", "rep": 0, "god": "a Chama",
		"desc": "Reino do trigo e dos rios, em guerra contra Graumark. Aqui você é só mais um camponês na fila."},
	{"id": &"graumark", "label": "Graumark", "place": "Graumark", "people": "graumarkiano", "rep": -40, "god": "a Chama dos Purificados",
		"desc": "O invasor. Em Valdória vão te olhar como espião; um sotaque errado pode te levar à forca."},
	{"id": &"skalheim", "label": "Skalheim", "place": "Skalheim", "people": "skalheimês", "rep": -15, "god": "os Velhos Deuses",
		"desc": "Do norte gelado. Seus parentes vendem espadas a quem paga e saqueiam o norte de Valdória."},
	{"id": &"lorvain", "label": "Lorvain", "place": "Lorvain", "people": "lorvanês", "rep": -5, "god": "a Chama",
		"desc": "Aliado por tratado, mas ainda não mandou um único cavaleiro. Te recebem com um sorriso torto."},
	{"id": &"miranza", "label": "Miranza", "place": "Miranza", "people": "miranzês", "rep": -10, "god": "a Chama",
		"desc": "Do litoral sul, terra de banqueiros. O Banco das Sete Chaves empresta a todos, e ninguém gosta de credor."},
	{"id": &"sacra_aurelia", "label": "Sacra Aurélia", "place": "Sacra Aurélia", "people": "aureliano", "rep": 0, "god": "a Chama",
		"desc": "Das montanhas brancas, sede da Igreja. O clero confia em você; os soldados, nem tanto."},
	{"id": &"sarkhan", "label": "Sarkhan", "place": "Sarkhan", "people": "sarkhano", "rep": -20, "god": "o Céu Azul",
		"desc": "Das estepes do sudeste. Em Valdória você é estrangeiro de verdade: roupa, fé e língua diferentes."},
]

const CLASSES: Array[Dictionary] = [
	{"id": &"campones", "label": "Camponês", "label_f": "Camponesa", "people": "filho de camponeses", "people_f": "filha de camponeses",
		"desc": "Servo de um senhor de terras. Pouco dinheiro, muita resistência.",
		"coins": 7, "attr": {&"vigor": 1},
		"items": ["Faca de cortar pão", "Um dia de pão duro", "Cobertor de lã velho", "Odre de água"]},
	{"id": &"ferreiro", "label": "Filho de ferreiro", "label_f": "Filha de ferreiro", "people": "filho de ferreiro", "people_f": "filha de ferreiro",
		"desc": "Cresceu na forja. Braço forte e olho para metal bom.",
		"coins": 15, "attr": {&"forca": 1},
		"items": ["Martelo pequeno", "Faca bem afiada", "Avental de couro", "Odre de água"]},
	{"id": &"cacador", "label": "Caçador", "label_f": "Caçadora", "people": "caçador", "people_f": "caçadora",
		"desc": "Vive do mato. Sabe andar quieto e acertar de longe.",
		"coins": 10, "attr": {&"agilidade": 1}, "skills": {&"arco": 15, &"furtividade": 10},
		"items": ["Arco curto velho", "10 flechas", "Faca de esfolar", "Odre de água"]},
	{"id": &"mercador", "label": "Filho de mercador", "label_f": "Filha de mercador", "people": "filho de mercador", "people_f": "filha de mercador",
		"desc": "Cresceu contando moedas e pechinchando na feira.",
		"coins": 60, "attr": {&"astucia": 1}, "skills": {&"comercio": 15, &"fala": 10},
		"items": ["Balança pequena", "Bolsa de couro boa", "Faca de cinto", "Odre de água"]},
	{"id": &"nobre", "label": "Nobre menor", "people": "filho caçula de nobre menor", "people_f": "filha caçula de nobre menor",
		"desc": "Sangue nobre sem herança. Os nobres te aceitam à mesa; os plebeus desconfiam.",
		"coins": 150, "attr": {&"astucia": 1}, "skills": {&"esgrima": 10, &"montaria": 10, &"lideranca": 5},
		"items": ["Espada velha da família", "Gibão de boa lã", "Anel com o brasão da casa"]},
	{"id": &"orfao", "label": "Órfão", "label_f": "Órfã", "people": "órfão", "people_f": "órfã",
		"desc": "Sem pais nem casa. Aprendeu a se virar, e a se esconder.",
		"coins": 2, "attr": {&"agilidade": 1}, "skills": {&"furtividade": 15, &"fala": 5},
		"items": ["Faca enferrujada", "Manta de trapos"]},
]

const PARENTS: Array[Dictionary] = [
	{"id": &"vivos", "label": "Os dois vivos"},
	{"id": &"pai_morto", "label": "Pai morto"},
	{"id": &"mae_morta", "label": "Mãe morta"},
	{"id": &"ambos_mortos", "label": "Os dois mortos"},
]

const REASONS: Array[Dictionary] = [
	{"id": &"divida", "label": "Dívida", "desc": "Uma dívida com o senhor das terras. O soldo ajuda a pagar.",
		"phrase": "deixou o lar por causa de uma dívida que não era sua"},
	{"id": &"sonho", "label": "Sonho", "desc": "Desde criança sonha em vestir armadura e ser sagrado cavaleiro.",
		"phrase": "deixou o lar para correr atrás do sonho de ser cavaleiro",
		"phrase_f": "deixou o lar para correr atrás do sonho de ser cavaleira"},
	{"id": &"fuga", "label": "Fuga", "desc": "Precisava sumir de onde estava. Melhor não perguntarem.",
		"phrase": "fugiu de casa antes que o passado o alcançasse", "phrase_f": "fugiu de casa antes que o passado a alcançasse"},
	{"id": &"fome", "label": "Fome", "desc": "Não havia mais comida. Vendeu quase tudo no caminho.",
		"phrase": "deixou o lar porque não havia mais pão na mesa", "coins_mult": 0.5},
	{"id": &"vinganca", "label": "Vingança", "desc": "Alguém tirou algo de você. A guerra é o caminho até essa pessoa.",
		"phrase": "deixou o lar com uma vingança atravessada na garganta", "items": ["Faca bem cuidada"]},
]

# ---------------------------------------------------------------- 5. aptidões

const CRAFTS: Array[Dictionary] = [
	{"id": &"arar", "label": "Arar", "desc": "Arar com bois, rachar lenha, carregar peso. Resistência de lavoura.", "attr": {&"vigor": 1}},
	{"id": &"caca", "label": "Caça", "desc": "Armadilhas, rastros e arco.", "skills": {&"arco": 10, &"furtividade": 5}},
	{"id": &"ferraria", "label": "Ferraria", "desc": "Conserta ferramenta e lâmina.", "attr": {&"forca": 1}},
	{"id": &"comercio", "label": "Comércio", "desc": "Sabe o preço das coisas.", "skills": {&"comercio": 10}},
	{"id": &"montaria", "label": "Montaria", "desc": "Lida com cavalos desde cedo.", "skills": {&"montaria": 15}},
	{"id": &"leitura", "label": "Leitura", "desc": "Sabe ler e escrever, coisa rara fora do clero e da nobreza.",
		"skills": {&"fala": 5, &"medicina": 5}, "attr": {&"astucia": 1}},
]

const FIGHT_EXP: Array[Dictionary] = [
	{"id": &"nenhuma", "label": "Nenhuma", "desc": "Nunca brigou de verdade."},
	{"id": &"brigas", "label": "Brigas de vila", "desc": "Socos em festa. Nunca segurou uma espada."},
	{"id": &"milicia", "label": "Milícia", "desc": "Treinou lança e escudo com a milícia da vila.", "skills": {&"esgrima": 10, &"lideranca": 5}},
	{"id": &"veterano", "label": "Já lutou numa guerra", "desc": "Viu sangue de verdade e voltou.", "skills": {&"esgrima": 20, &"lideranca": 10, &"medicina": 5},
		"min_age": 20},
]

const HORSE_EXP: Array[Dictionary] = [
	{"id": &"nenhuma", "label": "Nenhuma", "desc": "Nunca subiu num cavalo."},
	{"id": &"carga", "label": "Cavalo de carga", "desc": "Guiou cavalo de arado e montou sem sela, mas nunca galopou."},
	{"id": &"sela", "label": "Monta com sela", "desc": "Sabe montar e galopar.", "skills": {&"montaria": 10}},
]

# ---------------------------------------------------------------- 6 a 8

const FAITHS: Array[Dictionary] = [
	{"id": &"devoto", "label": "Devoto", "label_f": "Devota", "desc": "Reza com fervor e respeita o clero. O clero gosta de você.", "clero": 10},
	{"id": &"habito", "label": "Por hábito", "desc": "Reza antes de dormir, mas desconfia dos padres.", "clero": 0},
	{"id": &"descrente", "label": "Descrente", "desc": "Não acredita em nada disso. Melhor não dizer em voz alta.", "clero": -10},
]

const TEMPERAMENTS: Array[Dictionary] = [
	{"id": &"calmo", "label": "Calmo", "label_f": "Calma", "desc": "Pensa antes de agir. Mais falas de negociação."},
	{"id": &"esquentado", "label": "Esquentado", "label_f": "Esquentada", "desc": "A raiva aparece rápido. Mais falas duras e de briga."},
	{"id": &"simpatico", "label": "Simpático", "label_f": "Simpática", "desc": "Faz amizade fácil. Mais falas amigáveis."},
	{"id": &"teimoso", "label": "Teimoso", "label_f": "Teimosa", "desc": "Não abaixa a cabeça. Mais falas de recusa."},
]

## quest: missão pessoal que o segredo gera (títulos e textos usam a origem).
const SECRETS: Array[Dictionary] = [
	{"id": &"mentira", "label": "Mentiu para a família",
		"desc": "Disse que a dívida foi perdoada. Não foi. Se não mandar 2 pratas até a Primavera, sua família perde a casa.",
		"quest": "Mandar 2 pratas para casa antes da Primavera"},
	{"id": &"crime", "label": "Um crime",
		"desc": "Matou alguém lá em casa. Ninguém sabe que foi você... ainda.",
		"quest": "Descobrir se alguém está procurando o culpado"},
	{"id": &"bastardo", "label": "Sangue bastardo",
		"desc": "Sua mãe nunca disse, mas você sabe quem é seu pai de verdade: um nobre.",
		"quest": "Encontrar o pai nobre que nunca te reconheceu"},
	{"id": &"divida_perigosa", "label": "Deve a gente perigosa",
		"desc": "Pegou dinheiro com quem não perdoa. Eles sabem onde a tropa vai acampar.",
		"quest": "Pagar ou fugir de quem te emprestou dinheiro"},
	{"id": &"juramento", "label": "Um juramento",
		"desc": "Jurou diante da Chama vingar alguém. O culpado está no exército.",
		"quest": "Achar no exército quem você jurou vingar"},
	{"id": &"letrado", "label": "Sabe ler e esconde",
		"desc": "Aprendeu a ler escondido. Soldado letrado vira escrivão... ou suspeito.",
		"quest": "Decidir em quem confiar o que você sabe ler", "needs_craft": &"leitura"},
]

const KEEPSAKES: Array[Dictionary] = [
	{"id": &"pingente_chama", "label": "Pingente de chama", "item": "Pingente de chama de ferro num cordão de couro", "story": "o pingente de chama de ferro",
		"desc": "Vale pouco e significa muito."},
	{"id": &"anel_latao", "label": "Anel de latão", "item": "Anel de latão da mãe", "story": "o anel de latão da mãe", "desc": "Apertado no dedo mindinho."},
	{"id": &"fita", "label": "Fita da irmã", "item": "Fita de cabelo da irmã mais nova", "story": "a fita de cabelo da irmã", "desc": "Amarrada no punho.",
		"needs_siblings": true},
	{"id": &"dente_lobo", "label": "Dente de lobo", "item": "Dente de lobo num cordão", "story": "um dente de lobo", "desc": "Amuleto contra a morte, dizem."},
	{"id": &"carta", "label": "Carta lacrada", "item": "Carta lacrada que você nunca abriu", "story": "uma carta lacrada que nunca abriu", "desc": "Ninguém disse de quem é."},
	{"id": &"moeda", "label": "Moeda estrangeira", "item": "Moeda estrangeira furada", "story": "uma moeda estrangeira furada", "desc": "Para pagar o barqueiro, se for preciso."},
]

# ---------------------------------------------------------------- nomes

const NAMES_M: Array[String] = ["Murilo", "Aldo", "Tomé", "Ewan", "Joran", "Dario", "Lucan", "Osmar", "Teo",
		"Rurik", "Benno", "Caio", "Fennick", "Gaspar", "Ivo", "Lauro", "Matias", "Nuno", "Otto", "Pietro"]
const NAMES_F: Array[String] = ["Ada", "Brida", "Ilsa", "Maren", "Tilda", "Odile", "Greta", "Lia", "Noemi",
		"Rosalind", "Selma", "Tessa", "Vera", "Yolanda", "Edda", "Frida", "Ione", "Liesel", "Nadia", "Petra"]
const FAMILY_NAMES: Array[String] = ["Corvaz", "Moleiro", "Cardo", "Ferrão", "Brasa", "Lobato", "Trigueiro",
		"Pedregal", "Vaudez", "Toco", "Cinzeiro", "Marrão", "Garça", "Espinho", "Coelhal", "Ruivão"]

const SKIN_SHADOW_FACTOR: Color = Color(0.88, 0.79, 0.86)


# ---------------------------------------------------------------- consultas

static func options(field: StringName) -> Array[Dictionary]:
	var ui: Dictionary = FIELDS_UI.get(field, {})
	if not ui.has("list"):
		return []
	match String(ui["list"]):
		"SEXES": return SEXES
		"BUILDS": return BUILDS
		"SKINS": return SKINS
		"FACE_SHAPES": return FACE_SHAPES
		"EYE_SHAPES": return EYE_SHAPES
		"EYE_COLORS": return EYE_COLORS
		"BROWS": return BROWS
		"MARKS": return MARKS
		"HAIR_STYLES": return HAIR_STYLES
		"HAIR_COLORS": return HAIR_COLORS
		"BEARDS": return BEARDS
		"KINGDOMS": return KINGDOMS
		"CLASSES": return CLASSES
		"PARENTS": return PARENTS
		"REASONS": return REASONS
		"CRAFTS": return CRAFTS
		"FIGHT_EXP": return FIGHT_EXP
		"HORSE_EXP": return HORSE_EXP
		"FAITHS": return FAITHS
		"TEMPERAMENTS": return TEMPERAMENTS
		"SECRETS": return SECRETS
		"KEEPSAKES": return KEEPSAKES
	return []


static func find(field: StringName, id: StringName) -> Dictionary:
	for opt: Dictionary in options(field):
		if opt["id"] == id:
			return opt
	return {}


## Rótulo no gênero do personagem.
static func label(opt: Dictionary, sheet: CharacterSheet) -> String:
	if sheet != null and sheet.is_female() and opt.has("label_f"):
		return opt["label_f"]
	return opt.get("label", "")


static func color_of(field: StringName, id: StringName) -> Color:
	return find(field, id).get("color", Color.WHITE)


## Altura em metros (mulheres um pouco mais baixas, como no corpo base).
static func height_m(sheet: CharacterSheet) -> float:
	var lo: float = 1.50 if sheet.is_female() else 1.58
	var hi: float = 1.82 if sheet.is_female() else 1.95
	var h: float = lerpf(lo, hi, clampf(sheet.height, 0.0, 1.0))
	if sheet.build == &"atarracado":
		h -= 0.06
	return h


## Por que uma opção não pode ser escolhida agora ("" = pode).
static func lock_reason(sheet: CharacterSheet, field: StringName, id: StringName) -> String:
	var opt: Dictionary = find(field, id)
	match field:
		&"beard":
			if sheet.is_female() and id != &"nenhuma":
				return "O corpo escolhido não tem barba"
		&"fight_exp":
			if sheet.age < int(opt.get("min_age", 0)):
				return "Exige %d anos ou mais" % int(opt["min_age"])
		&"parents":
			if sheet.social_class == &"orfao" and id != &"ambos_mortos":
				return "Órfãos não têm pais vivos"
		&"keepsake":
			if opt.get("needs_siblings", false) and sheet.siblings == 0:
				return "Exige ter irmãos"
		&"secret":
			if opt.has("needs_craft") and sheet.craft != opt["needs_craft"]:
				return "Exige o ofício %s" % label(find(&"craft", opt["needs_craft"]), sheet)
	return ""


## Troca escolhas que ficaram bloqueadas (ex.: mudou a idade) pela primeira
## permitida. Retorna os campos que mudaram.
static func fix(sheet: CharacterSheet) -> Array[StringName]:
	var changed: Array[StringName] = []
	for field: StringName in [&"beard", &"fight_exp", &"parents", &"keepsake", &"secret"]:
		var current: StringName = sheet.get(field)
		if lock_reason(sheet, field, current) == "":
			continue
		for opt: Dictionary in options(field):
			if lock_reason(sheet, field, opt["id"]) == "":
				sheet.set(field, opt["id"])
				changed.append(field)
				break
	return changed


## Erros que impedem salvar a ficha (lista vazia = ok).
static func validate(sheet: CharacterSheet) -> PackedStringArray:
	var errors: PackedStringArray = []
	if sheet.first_name.strip_edges().is_empty():
		errors.append("Falta o nome.")
	if sheet.family_name.strip_edges().is_empty():
		errors.append("Falta o apelido de família.")
	for field: StringName in FIELDS_UI:
		var ui: Dictionary = FIELDS_UI[field]
		match String(ui["kind"]):
			"choice", "color":
				var id: StringName = sheet.get(field)
				if find(field, id).is_empty():
					errors.append("Escolha inválida em %s." % ui["label"])
				elif lock_reason(sheet, field, id) != "":
					errors.append("%s: %s." % [ui["label"], lock_reason(sheet, field, id)])
			"multi":
				for id: StringName in sheet.get(field):
					if find(field, id).is_empty():
						errors.append("Escolha inválida em %s." % ui["label"])
			"int":
				var n: int = sheet.get(field)
				if n < int(ui["min"]) or n > int(ui["max"]):
					errors.append("%s fora do limite." % ui["label"])
	return errors


# ---------------------------------------------------------------- resultado

## Tudo o que a ficha dá no começo do jogo.
static func derive(sheet: CharacterSheet) -> Dictionary:
	var attr: Dictionary[StringName, int] = {}
	for a: StringName in ATTRIBUTES:
		attr[a] = ATTRIBUTE_BASE
	var skills: Dictionary[StringName, int] = {}
	for s: StringName in SKILLS:
		skills[s] = 0
	var cls: Dictionary = find(&"social_class", sheet.social_class)
	var items: Array[String] = []
	var coins: int = int(cls.get("coins", 0))
	for pair: Array in [[&"build", sheet.build], [&"social_class", sheet.social_class], [&"craft", sheet.craft],
			[&"fight_exp", sheet.fight_exp], [&"horse_exp", sheet.horse_exp], [&"reason", sheet.reason]]:
		var opt: Dictionary = find(pair[0], pair[1])
		for a: StringName in opt.get("attr", {}):
			attr[a] = clampi(attr[a] + int(opt["attr"][a]), 1, 10)
		for s: StringName in opt.get("skills", {}):
			skills[s] = clampi(skills[s] + int(opt["skills"][s]), 0, 100)
		for item: String in opt.get("items", []):
			if not items.has(item):
				items.append(item)
		coins = int(coins * float(opt.get("coins_mult", 1.0)))
	# Idade: jovens têm mais fôlego, os mais velhos mais astúcia.
	if sheet.age >= 30:
		attr[&"astucia"] = mini(attr[&"astucia"] + 1, 10)
	if sheet.age >= 40:
		attr[&"vigor"] = maxi(attr[&"vigor"] - 1, 1)
	var keepsake: Dictionary = find(&"keepsake", sheet.keepsake)
	if keepsake.has("item"):
		items.append(keepsake["item"])
	var kingdom: Dictionary = find(&"kingdom", sheet.kingdom)
	var faith: Dictionary = find(&"faith", sheet.faith)
	var rep_valdoria: int = int(kingdom.get("rep", 0))
	var rep_clero: int = int(faith.get("clero", 0))
	if sheet.kingdom == &"sacra_aurelia":
		rep_clero += 10
	if sheet.is_female():
		rep_valdoria -= 5  # "mulher na tropa traz azar"
	var secret: Dictionary = find(&"secret", sheet.secret)
	return {
		"attributes": attr,
		"skills": skills,
		"coins": coins,
		"items": items,
		"reputation": {&"valdoria": rep_valdoria, &"clero": rep_clero},
		"can_read": sheet.craft == &"leitura",
		"quest": {"id": StringName("pessoal_%s" % sheet.secret), "title": secret.get("quest", ""),
			"desc": secret.get("desc", "")},
	}


## Moedas em cobre como texto ("7 cobres", "1 prata e 50 cobres").
static func money_text(copper: int) -> String:
	var silver: int = copper / 100
	var rest: int = copper % 100
	var parts: PackedStringArray = []
	if silver > 0:
		parts.append("%d prata%s" % [silver, "" if silver == 1 else "s"])
	if rest > 0 or silver == 0:
		parts.append("%d cobre%s" % [rest, "" if rest == 1 else "s"])
	return " e ".join(parts)


static func _g(sheet: CharacterSheet, male: String, female: String) -> String:
	return female if sheet.is_female() else male


## Frase de história gerada das escolhas (resumo da ficha).
static func story(sheet: CharacterSheet) -> String:
	var cls: Dictionary = find(&"social_class", sheet.social_class)
	var kingdom: Dictionary = find(&"kingdom", sheet.kingdom)
	var reason: Dictionary = find(&"reason", sheet.reason)
	var temper: Dictionary = find(&"temperament", sheet.temperament)
	var keepsake: Dictionary = find(&"keepsake", sheet.keepsake)
	var people: String = cls.get("people_f" if sheet.is_female() else "people", "")
	var name: String = sheet.full_name() if not sheet.full_name().is_empty() else _g(sheet, "Um sem-nome", "Uma sem-nome")
	var phrase: String = reason.get("phrase_f" if sheet.is_female() and reason.has("phrase_f") else "phrase", "")
	var faith_text: String = ""
	var god: String = kingdom.get("god", "a Chama")
	match sheet.faith:
		&"devoto":
			faith_text = "reza para %s com fervor" % god
		&"habito":
			faith_text = "reza para %s por hábito" % god
		_:
			faith_text = "não reza para ninguém"
	var keep_item: String = keepsake.get("story", "pouca coisa")
	var weight: String = "e um segredo que ninguém mais conhece"
	if sheet.secret == &"mentira":
		weight = "e uma mentira que ninguém mais conhece"
	elif sheet.secret == &"juramento":
		weight = "e um juramento que ainda não cumpriu"
	return "%s, %d anos, %s de %s, %s. %s, %s e leva consigo %s %s." % [
		name, sheet.age, people, kingdom.get("place", ""), phrase,
		label(temper, sheet), faith_text, keep_item, weight]


# ---------------------------------------------------------------- aleatório

## Sorteia os campos de uma etapa (0 a 10), respeitando os bloqueios.
static func randomize_step(sheet: CharacterSheet, step: int, rng: RandomNumberGenerator) -> void:
	if step < 0 or step >= STEPS.size():
		return
	for field: StringName in STEPS[step]["fields"]:
		randomize_field(sheet, field, rng)
	fix(sheet)


static func randomize_all(sheet: CharacterSheet, rng: RandomNumberGenerator) -> void:
	for step: int in STEPS.size():
		randomize_step(sheet, step, rng)
	fix(sheet)


## Sorteia um campo só (o botão "Sortear" do nome usa isto).
static func randomize_field(sheet: CharacterSheet, field: StringName, rng: RandomNumberGenerator) -> void:
	var ui: Dictionary = FIELDS_UI[field]
	match String(ui["kind"]):
		"choice", "color":
			var allowed: Array[StringName] = []
			for opt: Dictionary in options(field):
				if lock_reason(sheet, field, opt["id"]) == "":
					allowed.append(opt["id"])
			if not allowed.is_empty():
				sheet.set(field, allowed[rng.randi_range(0, allowed.size() - 1)])
		"multi":
			var picked: Array[StringName] = []
			for opt: Dictionary in options(field):
				if rng.randf() < 0.2:
					picked.append(opt["id"])
			sheet.set(field, picked)
		"slider":
			sheet.set(field, snappedf(rng.randf_range(float(ui["min"]), float(ui["max"])), 0.05))
		"int":
			if field == &"age":
				# Recrutas são quase todos jovens.
				sheet.age = clampi(int(15 + absf(rng.randfn(0.0, 7.0))), 15, 50)
			else:
				sheet.set(field, rng.randi_range(int(ui["min"]), int(ui["max"])))
		"text":
			match field:
				&"first_name":
					var names: Array[String] = NAMES_F if sheet.is_female() else NAMES_M
					sheet.first_name = names[rng.randi_range(0, names.size() - 1)]
				&"family_name":
					sheet.family_name = FAMILY_NAMES[rng.randi_range(0, FAMILY_NAMES.size() - 1)]
				&"family_origin":
					sheet.family_origin = ""


## Murilo Corvaz, a ficha de exemplo (docs/lore/ficha-murilo-corvaz.md).
## Também salva em res://data/characters/murilo_corvaz.tres.
static func murilo() -> CharacterSheet:
	var s: CharacterSheet = CharacterSheet.new()
	s.sex = &"masculino"
	s.height = 0.75
	s.build = &"magro"
	s.age = 16
	s.skin = &"morena"
	s.eye_color = &"castanho_escuro"
	s.hair_style = &"curto"
	s.hair_color = &"preto"
	s.kingdom = &"valdoria"
	s.social_class = &"campones"
	s.parents = &"pai_morto"
	s.siblings = 2
	s.reason = &"divida"
	s.craft = &"arar"
	s.fight_exp = &"brigas"
	s.horse_exp = &"carga"
	s.faith = &"habito"
	s.temperament = &"teimoso"
	s.secret = &"mentira"
	s.keepsake = &"pingente_chama"
	s.first_name = "Murilo"
	s.family_name = "Corvaz"
	s.family_origin = "\"Os do corvo\": o avô passava os dias espantando corvos do trigal."
	return s
