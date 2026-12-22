extends RefCounted
## Berceau et premier club amateur d'un jeune né dans la carrière (native/engine/berceaux.cjs, 22/12/2026) : bandeau de la
## fiche joueur et début de la frise « Carrière au club ». Données : `playerFacts.berceau`, `clubFormateur`,
## `clubFormateurArticle`, `premiersPas`, `centreEntree`, `centreClub` ; un joueur sans berceau n'affiche rien.
## Trois présentations proposées à Léo (captures/origines-joueurs/lot1-options) :
##   A : dans la ligne d'identité (bassin après le pays, club formateur en fin de ligne) ;
##   B : dans le surtitre du bandeau, en capitales ;
##   C : une ligne à elle sous l'identité, icône maison.
## Revue DA du 22/12/2026 : A retenue par défaut (même corps que l'identité, la plus lisible à 720p), avec l'icône maison de C
## devant le club formateur, en crème secondaire et sans gras ; B et C écrivaient sous 12 px réels à 720p.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const SeasonLabel = preload("res://ui/season_label.gd")

static var style := "A"

static func a_berceau(facts: Dictionary) -> bool:
	return facts.get("berceau") is String and facts.get("clubFormateur") is String and not str(facts.berceau).is_empty()

## « Formé à l'Entente des Coteaux du Gave ».
static func forme(facts: Dictionary) -> String:
	return "Formé " + str(facts.get("clubFormateurArticle", "à ")) + str(facts.clubFormateur)

static func _largeur(texte: String, taille: int, poids: int = 600) -> float:
	return C.font(poids).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Bandeau de la fiche joueur : pose le berceau selon le style ; rend l'abscisse (unités de maquette) où la ligne des
## « Autres postes » doit commencer (300 sans changement).
static func bandeau(hero: Control, identite: HBoxContainer, facts: Dictionary, taille: int = 22) -> float:
	if not a_berceau(facts): return 300.0
	match style:
		"A":
			var origine := identite.get_node_or_null("PlayerOriginFact")
			var berceau := C.label(str(facts.berceau), taille, Charte.IVOIRE)
			berceau.name = "PlayerBerceauFact"
			var point := C.label("·", taille, Charte.IVOIRE_2)
			identite.add_child(point)
			identite.add_child(berceau)
			if origine != null:
				identite.move_child(point, origine.get_index() + 1)
				identite.move_child(berceau, origine.get_index() + 2)
			identite.add_child(C.label("·", taille, Charte.IVOIRE_2))
			var maison := C.icon("home", taille - 4, Charte.IVOIRE_2)
			maison.name = "PlayerBerceauIcone"
			maison.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			identite.add_child(maison)
			var club := C.label(forme(facts), taille, Charte.IVOIRE_2, true, 500)
			club.name = "PlayerClubFormateurFact"
			identite.add_child(club)
			return 300.0
		"B":
			var haut := hero.get_node_or_null("FullPlayerKicker") as Label
			if haut != null:
				haut.text += " · " + str(facts.berceau).to_upper() + " · " + forme(facts).to_upper()
				haut.set_meta("berceau", true)
			return 300.0
		_:
			var ligne := C.h(8)
			ligne.name = "PlayerBerceauLigne"
			ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var maison := C.icon("home", 20, Charte.IVOIRE_2)
			maison.name = "PlayerBerceauIcone"
			maison.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ligne.add_child(maison)
			var berceau := C.label(str(facts.berceau), 19, Charte.IVOIRE)
			berceau.name = "PlayerBerceauFact"
			ligne.add_child(berceau)
			ligne.add_child(C.label("·", 19, Charte.IVOIRE_2))
			var club := C.label(forme(facts), 19, Charte.IVOIRE_2)
			club.name = "PlayerClubFormateurFact"
			ligne.add_child(club)
			hero.add_child(ligne)
			D.place(ligne, Rect2(300, 142 if C.dense() else 146, 1220, 28))
			var fin := 300.0 + 20.0 + 8.0 + _largeur(str(facts.berceau), 19) + 8.0 + _largeur("·", 19) + 8.0 + _largeur(forme(facts), 19)
			return fin + 14.0

## Frise : faits d'avant le club (premiers pas au club amateur, entrée au centre) au format de fiche_frise.lignes().
static func faits_frise(facts: Dictionary) -> Array[Dictionary]:
	var sortie: Array[Dictionary] = []
	if not a_berceau(facts): return sortie
	if facts.get("premiersPas") is float or facts.get("premiersPas") is int:
		var texte := "Premiers pas · " + str(facts.berceau) if style == "C" else "Premiers pas"
		sortie.append({"saison": int(facts.premiersPas), "semaine": -1, "genre": "premiers", "texte": texte, "ton": "norm",
			"amateur": str(facts.clubFormateur)})
	if facts.get("centreEntree") is float or facts.get("centreEntree") is int:
		sortie.append({"saison": int(facts.centreEntree), "semaine": -1, "genre": "centre", "texte": "Centre de formation", "ton": "norm",
			"centreClub": int(facts.get("centreClub", -1))})
	return sortie

## Initiales d'un club amateur (« Entente des Coteaux du Gave » → « ECG ») : son écusson dans la frise.
static func initiales(nom: String) -> String:
	var s := ""
	for mot: String in nom.replace("'", " ").split(" ", false):
		if mot.length() > 3 and s.length() < 3: s += mot.substr(0, 1).to_upper()
	return s

## Écusson rond d'un club amateur : disque PANNEAU_3 cerclé, initiales.
static func ecusson(parent: Node, x: float, centre_y: float, taille: float, nom: String) -> void:
	var disque := D.rect(parent, Rect2(x, centre_y - taille / 2.0, taille, taille), Charte.PANNEAU_3, int(taille / 2.0), Charte.IVOIRE_3)
	disque.name = "FriseAmateurEcusson"
	disque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lettres := D.text(disque, taille / 2.0, taille / 2.0 + 6.0, initiales(nom), 16, Charte.IVOIRE_2, 700, taille, HORIZONTAL_ALIGNMENT_CENTER)
	lettres.tooltip_text = ""
	lettres.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Libellé d'une saison de la frise, y compris avant la carrière (premiers pas : saison interne 0 ou moins).
static func saison(s: int) -> String:
	if s >= 1: return SeasonLabel.label(s)
	return "%d-%d" % [SeasonLabel.start_year + s - 1, SeasonLabel.start_year + s]
