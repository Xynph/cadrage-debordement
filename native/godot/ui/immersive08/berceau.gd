extends RefCounted
## Berceau et premier club amateur d'un jeune né dans la carrière (native/engine/berceaux.cjs, 22/12/2026) : bandeau de la
## fiche joueur et début de la frise « Carrière au club ». Données : `playerFacts.berceau`, `clubFormateur`,
## `clubFormateurArticle`, `premiersPas`, `centreEntree`, `centreClub` ; un joueur sans berceau n'affiche rien.
## Emplacement (décision de Léo, 22/12/2026 : « à un endroit spécifique comme le fait FM ») : un bloc « Origines » à
## libellés et valeurs alignés dans l'onglet Parcours, jamais dans la ligne d'identité. Trois présentations
## (captures/origines-joueurs/lot1-bloc), choisies par `style` :
##   "1" : carte Origines à gauche des tuiles Matchs / Essais / Minutes (par défaut : revue DA du 22/12/2026, la plus
##         cohérente avec les tuiles ; valeurs alignées à gauche près des libellés) ;
##   "2" : bande Origines pleine largeur entre les tuiles et la frise, quatre colonnes libellé sur valeur ;
##   "3" : tableau Origines en tête de l'onglet, au-dessus du rail de la saison.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const SeasonLabel = preload("res://ui/season_label.gd")

static var style := "1"

const Competition = preload("res://ui/immersive08/competition_socle.gd")
const LARGEUR := 2248.0
const ECART := 24.0
const LARGEUR_CARTE := 860.0
const HAUT_BANDE := 170.0
const HAUT_TABLEAU := 176.0

static func a_berceau(facts: Dictionary) -> bool:
	return facts.get("berceau") is String and facts.get("clubFormateur") is String and not str(facts.berceau).is_empty()

static func _facts(player: Dictionary) -> Dictionary:
	var f: Variant = player.get("playerFacts", {})
	return f if f is Dictionary and a_berceau(f) else {}

## Lignes du bloc : [libellé, valeur, nom du nœud].
static func lignes(app: Control, player: Dictionary) -> Array:
	var f := _facts(player)
	if f.is_empty(): return []
	var sortie: Array = [["Bassin", str(f.berceau), "PlayerBerceauFact"], ["Premier club", str(f.clubFormateur), "PlayerClubFormateurFact"]]
	var centre := Competition._target_club(app, str(int(f.get("centreClub", -1)))) if (f.get("centreClub") is int or f.get("centreClub") is float) else {}
	if not str(centre.get("name", "")).is_empty(): sortie.append(["Centre de formation", str(centre.name), "PlayerCentreFact"])
	if f.get("centreEntree") is int or f.get("centreEntree") is float:
		var entree := int(f.centreEntree)
		var texte := saison(entree)
		var age: Variant = player.get("age")
		if age is int or age is float:
			var courante := int(app.model.get("meta", {}).get("season", entree))
			texte += " · %d ans" % (int(age) - maxi(0, courante - entree))
		sortie.append(["Arrivée au centre", texte, "PlayerCentreArriveeFact"])
	return sortie

## Hauteur ajoutée à l'onglet Parcours par le bloc (0 : le bloc prend une place existante, ou pas de berceau).
static func hauteur(player: Dictionary) -> float:
	if _facts(player).is_empty(): return 0.0
	match style:
		"2": return HAUT_BANDE + ECART
		"3": return HAUT_TABLEAU + ECART
	return 0.0

## Largeur que la carte (style 1) prend sur la rangée des tuiles, écart compris.
static func largeur_tuiles(player: Dictionary) -> float:
	return LARGEUR_CARTE + ECART if style == "1" and not _facts(player).is_empty() else 0.0

static func _libelle(parent: Node, x: float, y: float, texte: String, taille: int, couleur: Color, poids: int, largeur: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, y, texte, taille, couleur, poids, largeur, align)
	l.tooltip_text = ""
	return l

## Pose le bloc dans la zone : style 1 carte (Rect2 de la carte), 2 bande, 3 tableau.
static func bloc(page: Control, app: Control, player: Dictionary, zone: Rect2) -> Panel:
	var rangs := lignes(app, player)
	if rangs.is_empty(): return null
	var carte := D.panel(page, zone, "Origines", "home", "", "PlayerOrigines")
	carte.set_meta("style", style)
	var l := zone.size.x
	match style:
		"1":
			for i in rangs.size():
				var y := 112.0 + i * 50.0
				_libelle(carte, 28, y, str(rangs[i][0]), 22, Charte.IVOIRE_2, 500, 262)
				_libelle(carte, 300, y, str(rangs[i][1]), 22, Charte.IVOIRE, 600, l - 328).name = str(rangs[i][2])
				if i < rangs.size() - 1: D.line(carte, Vector2(24, y + 18), Vector2(l - 24, y + 18), Color(Charte.FILET, 0.9))
		"2":
			var colonne := (l - 56.0) / float(rangs.size())
			for i in rangs.size():
				var x := 28.0 + i * colonne
				_libelle(carte, x, 104, str(rangs[i][0]).to_upper(), 18, Charte.IVOIRE_3, 700, colonne - 24)
				_libelle(carte, x, 146, str(rangs[i][1]), 26, Charte.IVOIRE, 600, colonne - 24).name = str(rangs[i][2])
				if i > 0: D.line(carte, Vector2(x - 20, 80), Vector2(x - 20, 152), Color(Charte.FILET, 0.9))
		_:
			var moitie := (l - 56.0 - 48.0) / 2.0
			for i in rangs.size():
				var x := 28.0 + (i % 2) * (moitie + 48.0)
				var y := 108.0 + (i / 2) * 46.0
				_libelle(carte, x, y, str(rangs[i][0]), 22, Charte.IVOIRE_2, 500, 320)
				_libelle(carte, x + moitie, y, str(rangs[i][1]), 22, Charte.IVOIRE, 600, moitie - 340, HORIZONTAL_ALIGNMENT_RIGHT).name = str(rangs[i][2])
				if i < 2 and rangs.size() > 2: D.line(carte, Vector2(x, y + 18), Vector2(x + moitie, y + 18), Color(Charte.FILET, 0.9))
	return carte

## Frise : faits d'avant le club (premiers pas au club amateur, entrée au centre) au format de fiche_frise.lignes().
static func faits_frise(facts: Dictionary) -> Array[Dictionary]:
	var sortie: Array[Dictionary] = []
	if not a_berceau(facts): return sortie
	if facts.get("premiersPas") is float or facts.get("premiersPas") is int:
		var texte := "Premiers pas"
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
