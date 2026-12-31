extends RefCounted
## Ce que chaque choix du manager change dans la partie, en mots (étude du 31/12/2026) : un appui, un poids, une durée.
## Chaque ligne dit un effet réel de `native/engine/passe-manager.cjs` ; rien d'autre n'est promis à l'écran.
## Toute règle changée là-bas se change ici (tests/passe-manager-mots.cjs compare les listes).

## passé : [nom masculin, féminin, accroche, appui, poids, à l'arrivée, en saison, appui court, poids court, durée, début de lettre, signature]
const PASSES := {
	"international": ["Ancien international", "Ancienne internationale", "Le vestiaire connaît ton nom",
		"Au premier match, tes causeries portent plus.", "Dès deux défaites de suite, la presse te convoque.",
		"Un jeune du groupe t’écrit.", "Ton nom de joueur revient dans les questions.",
		"Au premier match, tes causeries portent plus", "Deux défaites de suite, et la presse te convoque", "Appui : un match",
		"« Coach, comment on dort la veille d’un match international ? Je pose la question pour un ami. »", "Un jeune du vestiaire"],
	"pro": ["Ancien pro", "Ancienne pro", "Un ami sur un autre banc",
		"Un ancien coéquipier entraîne un club de ton championnat. Tu lis son plan à coup sûr.", "Son équipe se prépare à ton rugby : elle lit plus vite tes consignes.",
		"Il t’écrit le premier jour.", "Tu le retrouves en championnat.",
		"Tu lis à coup sûr le plan d’un entraîneur adverse", "Son équipe lit plus vite tes consignes", "Tant qu’il entraîne",
		"« Huit ans dans le même vestiaire : je sais déjà ce que tu diras à la pause. On se retrouve en championnat. »", "Ton ancien coéquipier"],
	"amateur": ["Du rugby amateur", "Du rugby amateur", "Tout à prouver",
		"Un faux pas devant la presse te coûte deux fois moins de supporters.", "Les cadres te testent à leur premier entretien.",
		"Le capitaine t’écrit, sans te ménager.", "Une fois testé, tu es jugé comme un autre.",
		"Un faux pas devant la presse te coûte moins de supporters", "Les cadres te testent à leur premier entretien", "Poids : un entretien par cadre",
		"« Ici, on ne te connaît pas. Montre-nous un entraînement, un vrai. Ensuite on parlera. »", "Le capitaine"],
	"formateur": ["Formateur", "Formatrice", "Tes jeunes ont grandi",
		"En entretien, les joueurs de 21 ans et moins t’écoutent mieux.", "À 28 ans et plus, on te réclame plus vite du temps de jeu.",
		"Un joueur que tu as formé t’écrit.", "Tu le retrouves en face de toi.",
		"Les 21 ans et moins t’écoutent mieux en entretien", "Les 28 ans et plus réclament plus vite du temps de jeu", "Toute la carrière",
		"« À dix-sept ans, tu m’avais mis sur le banc pour un sac mal rangé. Je le range encore. »", "Un joueur que tu as formé"],
	"preparateur": ["Préparateur physique", "Préparatrice physique", "L’œil sur les corps",
		"Un joueur trop chargé t’est signalé plus tôt.", "Ton préparateur physique prend mal tes reproches.",
		"Ton préparateur physique t’écrit.", "Tu reposes un joueur avant les autres clubs.",
		"Un joueur trop chargé t’est signalé plus tôt", "Ton préparateur physique prend mal tes reproches", "Toute la carrière",
		"« Je te préviendrai plus tôt quand un joueur tire la langue. En échange, laisse-moi écrire mes séances. »", "Ton préparateur physique"],
	"analyste": ["Analyste", "Analyste", "L’adversaire à la loupe",
		"Ton staff se trompe deux fois moins sur le plan de l’adversaire.", "Tes causeries portent moins tant qu’un joueur ne te fait pas confiance.",
		"Ton analyste vidéo t’écrit.", "La confiance se gagne match après match.",
		"Ton staff se trompe deux fois moins sur le plan adverse", "Tes causeries portent moins au début", "Poids : jusqu’à leur confiance",
		"« D’habitude, on me demande la page une. Toi, tu voudras les annexes. »", "Ton analyste vidéo"],
}
## Joueurs du poste (1 à 9), dans la phrase « Tu juges … adverse ».
const JOUEURS := {1: "un pilier", 2: "un talonneur", 3: "un deuxième ligne", 4: "un troisième ligne", 5: "un demi de mêlée",
	6: "un ouvreur", 7: "un centre", 8: "un ailier", 9: "un arrière"}
## [appui, poids, durée]
const RUGBY := {
	"conquete": ["Les avants suivent mieux tes causeries", "Joue autrement, et la presse te le rappelle", "Appui : jusqu’à la trêve"],
	"large": ["Centres, ailiers et arrières suivent mieux tes causeries", "Joue autrement, et la presse te le rappelle", "Appui : jusqu’à la trêve"],
	"occupation": ["Tes demis et tes arrières suivent mieux tes causeries", "Joue autrement, et la presse te le rappelle", "Appui : jusqu’à la trêve"],
	"equilibre": ["La presse ne te reproche jamais ton jeu", "Aucune ligne ne te suit d’avance", "Toute la carrière"],
}
const CARACTERES := {
	"calme": ["Rassurer porte mieux et lasse moins", "Tes colères portent moins", "Toute la carrière"],
	"passionne": ["Tes colères portent mieux et lassent moins", "Ton calme porte moins", "Toute la carrière"],
	"methodique": ["Exiger porte mieux et lasse moins", "Tes encouragements portent moins", "Toute la carrière"],
	"franc": ["Une critique dite en face passe mieux", "Une promesse non tenue se paie plus cher en entretien", "Toute la carrière"],
}
## Diplôme de départ (native/engine/diplomes-manager.cjs) ; le suivant se passe en carrière.
const DIPLOMES := {
	"initial": ["Ton président finance plus volontiers la suite", "Rien de plus à l’entraînement", "Le suivant se passe en carrière"],
	"confirme": ["Ton groupe progresse un peu mieux à l’entraînement", "Il te reste deux diplômes à passer", "Le suivant se passe en carrière"],
	"avance": ["Ton groupe progresse mieux à l’entraînement", "Une conférence ratée te coûte plus cher", "Toute la carrière"],
	"elite": ["Ton groupe progresse encore mieux à l’entraînement", "La presse et les joueurs te passent moins de choses", "Toute la carrière"],
}
## Club de cœur : dirigé ailleurs, ou celui que l'on dirige.
const COEUR := {
	"ailleurs": ["Après une belle saison, il pense à toi en premier", "Perdre contre lui fâche tes supporters", "Toute la carrière"],
	"ici": ["Bien parler à la presse plaît plus aux supporters", "Perdre un derby les fâche davantage", "Tant que tu y es"],
}

static func poste(numero: int) -> Array:
	return ["Tu juges %s adverse dès le premier rapport" % JOUEURS.get(numero, "un joueur"), "Tes remplaçants au poste réclament plus vite", "Toute la carrière"]
