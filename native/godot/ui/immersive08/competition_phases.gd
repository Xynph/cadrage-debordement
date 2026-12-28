extends RefCounted
## Compétitions › Phases finales (maquette A « Tableau projeté », choix de Léo du 07/12/2026) : l'arbre toujours affiché,
## rempli avec le classement du jour (pointillés tant que l'affiche n'est pas publiée), puis avec les affiches, les
## scores et le champion ; dessous, la règle des places par zone et l'écart en points ; en bas, derniers résultats,
## meilleure attaque et meilleure défense. Le tableau vient du moteur (league.bracket, world-phases.cjs) : rien n'est
## calculé ici. La colonne de droite est celle des autres onglets (competition_colonne.gd).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const S = preload("res://ui/data_semantics.gd")
const Charte = preload("res://ui/charte.gd")
const Link = preload("res://ui/entity_link.gd")
const Survol = preload("res://ui/survol_ligne.gd")

## Gabarit (coordonnées 2560 × 1440) : le bas s'aligne sur la colonne de droite (150 + 1118).
const ARBRE := 800.0
const BAS := 294.0
## Noms des tours : [titre de colonne, mot pour « Vainq. … 1 »].
const TOURS := {"r16": ["HUITIÈMES", "8e"], "quarter": ["QUARTS", "quart"], "barrage": ["BARRAGES", "barrage"],
	"elimination": ["BARRAGES", "barrage"], "semi": ["DEMIES", "demie"], "final": ["FINALE", "finale"]}
const PALIERS := {"r16": "8es", "quarter": "Quarts", "barrage": "Barrages", "elimination": "Barrages", "semi": "Demies"}

## Contour en pointillés d'une affiche encore projetée (StyleBoxFlat ne sait pas en tracer).
class Pointille extends Control:
	var teinte := Color(1, 1, 1, .2)
	var rayon := 12.0
	func _draw() -> void:
		var r := minf(rayon, minf(size.x, size.y) / 2.0)
		var trait_px := maxf(1.0, 1.5 * C.density)
		var tiret := maxf(3.0, 8.0 * C.density)
		for bord: Array in [[Vector2(r, 0), Vector2(size.x - r, 0)], [Vector2(size.x, r), Vector2(size.x, size.y - r)],
				[Vector2(size.x - r, size.y), Vector2(r, size.y)], [Vector2(0, size.y - r), Vector2(0, r)]]:
			draw_dashed_line(bord[0], bord[1], teinte, trait_px, tiret)
		for coin: Array in [[Vector2(r, r), PI], [Vector2(size.x - r, r), PI * 1.5], [Vector2(size.x - r, size.y - r), 0.0], [Vector2(r, size.y - r), PI * .5]]:
			draw_arc(coin[0], r, coin[1], coin[1] + PI * .5, 6, teinte, trait_px)

static func construire(page: Control) -> void:
	var league: Dictionary = page.league
	var tableau: Dictionary = league.get("bracket") if league.get("bracket") is Dictionary else {}
	for club: Variant in tableau.get("clubs", []):
		if club is Dictionary and not page.identities.has(club.id): page.identities[club.id] = club
	var panel: Panel = page._panel(page, Rect2(0, page.TOP, page.LEFT, ARBRE), "", "trophy", "CompetitionPlayoffsPanel")
	_entete(page, panel, tableau)
	var tours: Array = tableau.get("stages", [])
	var liens: Array = tableau.get("ties", [])
	if tours.is_empty() and liens.is_empty():
		D.text(panel, page.LEFT / 2.0, ARBRE / 2.0, "—", 44, C.MUTED, 700, 200, HORIZONTAL_ALIGNMENT_CENTER)
	elif tours.is_empty(): _barrages_seuls(page, panel, tableau)
	else: _arbre(page, panel, tableau)
	_regle(page, panel, tableau)
	_bas(page)
	page.left_bottom = page.TOP + ARBRE + page.GAP + BAS
	# En dernier : le menu déroulé passe au-dessus de l'arbre.
	page._division_menu(panel, page.LEFT - 24 - 400, 16, 400)

## Nom qui tient : les derniers mots (« XV », « Rugby ») tombent avant toute coupure ; le nom entier reste au clic.
static func _nom_court(nom: String, largeur: float, taille: int, poids: int) -> String:
	var mots := nom.split(" ", false)
	while mots.size() > 1 and preload("res://ui/immersive08/reperes.gd").largeur(" ".join(mots), taille, poids) > largeur:
		mots.remove_at(mots.size() - 1)
	return " ".join(mots)

## Nom de club jamais coupé dans l'arbre : sans les derniers mots, puis sans la seconde moitié d'un nom composé, sinon le sigle.
static func _nom_tient(club: Dictionary, largeur: float, taille: int, poids: int) -> String:
	var Reperes := preload("res://ui/immersive08/reperes.gd")
	var court := _nom_court(G.club_name(club), largeur, taille, poids)
	if Reperes.largeur(court, taille, poids) <= largeur: return court
	var tete := court.get_slice("-", 0)
	if tete.length() > 3 and tete not in ["Saint", "Sainte"] and Reperes.largeur(tete, taille, poids) <= largeur: return tete
	return G.club_abbr(club)

static func _titre(parent: Node, x: float, y: float, texte: String, taille: int, teinte: Color) -> Label:
	var label := D.text(parent, x, y, texte, taille, teinte, 800, 0)
	label.add_theme_font_override("font", Charte.TITRE_GRAS)
	return label

static func _pastille(parent: Node, x: float, y: float, texte: String, teinte: Color, fond: Color, id: String, zone: String = "") -> float:
	var marge := 34.0 if not zone.is_empty() else 14.0
	var largeur: float = marge + 14.0 + preload("res://ui/immersive08/reperes.gd").largeur(texte, 20, 800)
	var boite := D.rect(parent, Rect2(x, y, largeur, 38), fond, 19)
	boite.name = id
	if not zone.is_empty(): preload("res://ui/immersive08/standings_zones.gd").mark(boite, zone, Rect2(12, 12, 14, 14), teinte)
	D.text(boite, marge, 26, texte, 20, teinte, 800, largeur - marge - 8)
	return largeur

## Titre, zones qualificatives et état du tableau ; le menu de compétition est posé à droite.
static func _entete(page: Control, panel: Control, tableau: Dictionary) -> void:
	var base := str(tableau.get("basis", "none"))
	var titre := _titre(panel, 24, 46, "TABLEAU PROJETÉ" if base in ["none", "projected"] else "TABLEAU FINAL", 32, C.IVORY)
	titre.name = "CardTitle"
	var x: float = 24 + titre.size.x / C.density + 22
	var tours: Array = tableau.get("stages", [])
	for zone: Dictionary in page.league.get("zones", []):
		var genre := str(zone.get("kind", ""))
		if genre not in ["bye", "playoff", "promotion-playoff"] or tours.is_empty() and genre != "promotion-playoff": continue
		var direct := genre == "bye"
		var mot := "Demie directe" if direct else str(PALIERS.get(str(tours[0].phase), "")) if not tours.is_empty() else "Barrage de montée"
		if str(page.league.id) in ["champions", "challenge"]:
			x += _pastille(panel, x, 18, "%d qualifiés" % int(tableau.get("count", 16)), Charte.GAIN, Charte.VOILE_VERT, "PlayoffZone_playoff", genre) + 10
			break
		x += _pastille(panel, x, 18, "%s · %s" % [preload("res://ui/immersive08/standings_zones.gd").span_text(zone), mot],
			Charte.OR if direct else Charte.GAIN, Charte.VOILE_DORE if direct else Charte.VOILE_VERT, "PlayoffZone_" + genre, genre) + 10
	var journee := 0
	for row: Dictionary in page.league.get("rows", []): journee = maxi(journee, int(row.get("played", 0)))
	var etat := "Après J%d" % journee if base == "projected" else "Avant J1" if base == "none" and journee == 0 else "Qualifiés" if base == "qualified" else "Terminé" if base == "done" else ""
	var droite := D.text(panel, page.LEFT - 24 - 416, 44, etat, 20, C.MUTED, 600, 190, HORIZONTAL_ALIGNMENT_RIGHT)
	droite.name = "PlayoffBasis"

static func _date_courte(valeur: Variant) -> String:
	var brut := str(valeur) if valeur is String else ""
	if brut.length() < 10: return ""
	return "%s/%s" % [brut.substr(8, 2), brut.substr(5, 2)]

## Ordre d'affichage de chaque tour : les affiches qui se rejoignent restent côte à côte.
static func _ordres(tours: Array) -> Array:
	var ordres: Array = []
	ordres.resize(tours.size())
	ordres[tours.size() - 1] = range(tours[tours.size() - 1].matches.size())
	for k in range(tours.size() - 2, -1, -1):
		var ordre: Array = []
		for i: int in ordres[k + 1]:
			var sources: Array = []
			for camp: Dictionary in tours[k + 1].matches[i].sides:
				if camp.get("from") != null: sources.append(int(camp.from))
			sources.sort()
			ordre.append_array(sources)
		for i in tours[k].matches.size():
			if i not in ordre: ordre.append(i)
		ordres[k] = ordre
	return ordres

static func _arbre(page: Control, panel: Control, tableau: Dictionary) -> void:
	var tours: Array = tableau.stages
	var n := tours.size()
	# À quatre tours (16 qualifiés), marges resserrées : « Clermont-Ferrand » doit tenir à 1280 × 720.
	var petit: bool = n >= 4 and C.dense()
	var champion_l := 182.0 if petit else 176.0 if n >= 4 else 210.0
	var entre := 14.0 if petit else 16.0 if n >= 4 else 52.0
	var carte_l: float = minf(430.0, (page.LEFT - (14.0 if petit else 24.0 if n >= 4 else 48.0) - champion_l - entre * n) / n)
	var x0: float = (page.LEFT - (carte_l * n + entre * n + champion_l)) / 2.0
	var haut := 112.0
	var bas := ARBRE - 112.0
	var serre: bool = tours[0].matches.size() > 4
	var rang := 28.0 if serre else 44.0
	var carte_h := rang * 2 + (8.0 if serre else 14.0)
	var ordres := _ordres(tours)
	var centres: Array = []
	for k in n:
		var colonne := {}
		var nombre: int = tours[k].matches.size()
		for position in nombre:
			var i: int = ordres[k][position]
			if k == 0: colonne[i] = haut + (bas - haut) * (position + .5) / nombre
			else:
				var somme := 0.0
				var compte := 0
				for camp: Dictionary in tours[k].matches[i].sides:
					if camp.get("from") != null:
						somme += float(centres[k - 1][int(camp.from)])
						compte += 1
				colonne[i] = somme / compte if compte > 0 else haut + (bas - haut) * (position + .5) / nombre
		centres.append(colonne)
	# Raccords d'abord : les cartes passent dessus.
	for k in range(1, n):
		var xa := x0 + (k - 1) * (carte_l + entre) + carte_l
		var xb := xa + entre
		for i in tours[k].matches.size():
			var camps: Array = tours[k].matches[i].sides
			for j in camps.size():
				if camps[j].get("from") == null: continue
				var de := Vector2(xa, centres[k - 1][int(camps[j].from)])
				var vers := Vector2(xb, centres[k][i] + (-rang / 2.0 - 2 if j == 0 else rang / 2.0 + 2))
				_coude(panel, de, vers, Charte.IVOIRE_3)
	for k in n:
		var x := x0 + k * (carte_l + entre)
		var tour: Dictionary = tours[k]
		var date := _date_courte(tour.matches[0].get("date")) if not tour.matches.is_empty() else ""
		var entete := _titre(panel, x, 92, str(TOURS.get(str(tour.phase), [str(tour.phase).to_upper()])[0]), 20, Charte.IVOIRE_2)
		entete.name = "PlayoffStage_%d" % k
		if not date.is_empty(): _titre(panel, x + entete.size.x / C.density + 12, 92, date, 20, Charte.OR).name = "PlayoffStageDate_%d" % k
		for i in tour.matches.size():
			_affiche(page, panel, tableau, ordres, k, i, Rect2(x, centres[k][i] - carte_h / 2.0, carte_l, carte_h), rang)
	var finale: Dictionary = tours[n - 1].matches[0]
	var centre: float = centres[n - 1][ordres[n - 1][0]]
	var xc := x0 + n * (carte_l + entre)
	D.line(panel, Vector2(xc - entre, centre), Vector2(xc, centre), Charte.OR)
	# Barrages entre divisions et petite finale : sous la finale, hors de l'arbre. À trois (D1 japonaise), le bloc du
	# champion remonte pour leur laisser la place.
	var liens: Array = tableau.get("ties", [])
	var pas := 78.0
	var y := ARBRE - 112.0 - pas * liens.size() + 6
	_champion(page, panel, tableau, finale, Rect2(xc, minf(centre - 108, y - 226) if not liens.is_empty() else centre - 108, champion_l, 216))
	if liens.is_empty(): return
	var largeur: float = minf(carte_l + entre + champion_l, 520.0)
	for index in liens.size():
		_lien_hors_arbre(page, panel, liens[index], index, Rect2(page.LEFT - 24 - largeur, y + index * pas, largeur, 72))

static func _coude(parent: Control, de: Vector2, vers: Vector2, teinte: Color) -> void:
	var ligne := Line2D.new()
	var milieu := (de.x + vers.x) / 2.0
	for point: Vector2 in [de, Vector2(milieu, de.y), Vector2(milieu, vers.y), vers]: ligne.add_point(point * C.density)
	ligne.width = maxf(1.0, 2.0 * C.density)
	ligne.default_color = Color(teinte, .55)
	parent.add_child(ligne)

## Teinte d'un numéro de tête de série : doré pour les exemptés du premier tour, vert pour les autres qualifiés.
static func _teinte_rang(page: Control, rang: int) -> Color:
	for zone: Dictionary in page.league.get("zones", []):
		if str(zone.get("kind", "")) == "bye" and rang <= int(zone.get("to", 0)): return Charte.OR
	return Charte.GAIN

## Ce qu'on sait d'un camp sans club : sa place, ou l'affiche d'où il viendra.
static func _attente(page: Control, tableau: Dictionary, ordres: Array, k: int, camp: Dictionary) -> String:
	if camp.get("reseed") != null: return "Vainq. mieux classé" if str(camp.reseed) == "best" else "Vainq. moins classé"
	if k > 0 and camp.get("from") != null:
		var source: Dictionary = tableau.stages[k - 1].matches[int(camp.from)]
		var places: Array = source.sides.map(func(c: Dictionary): return c.get("seed"))
		if places[0] != null and places[1] != null: return "Vainq. %d / %d" % [int(places[0]), int(places[1])]
		return "Vainq. %s %d" % [str(TOURS.get(str(tableau.stages[k - 1].phase), ["", "match"])[1]), ordres[k - 1].find(int(camp.from)) + 1]
	if camp.get("seed") == null: return "À venir"
	if str(page.league.id) in ["champions", "challenge"]: return "Qualifié n° %d" % int(camp.seed)
	return page._ordinal(int(camp.seed)) + " du classement"

static func _affiche(page: Control, panel: Control, tableau: Dictionary, ordres: Array, k: int, i: int, zone: Rect2, rang: float) -> void:
	var match_: Dictionary = tableau.stages[k].matches[i]
	var publiee: bool = match_.get("fixtureId") != null
	# Égalité tranchée au départage : écrit sur la carte, la couleur du score ne suffit pas.
	var departage: bool = match_.get("played", false) and match_.get("winner") != null and match_.score[0] == match_.score[1]
	var marge := (zone.size.y - rang * 2) / 3.0
	if departage:
		# Huit affiches dans la colonne : les rangs se serrent ; ailleurs la carte s'allonge vers le bas.
		if tableau.stages[k].matches.size() > 4:
			rang = 24.0
			marge = 1.0
			zone = Rect2(zone.position.x, zone.get_center().y - 35.0, zone.size.x, 70.0)
		else: zone.size.y += 22.0
	var carte := D.rect(panel, zone, Charte.PANNEAU_2, 12)
	carte.name = "PlayoffMatch_%d_%d" % [k, i]
	carte.set_meta("projete", not publiee)
	var bye: bool = match_.sides.any(func(c: Dictionary): return c.get("seed") != null and c.get("from") == null and k > 0)
	if not publiee:
		var pointille := Pointille.new()
		pointille.teinte = Color(Charte.OR, .5) if bye else Color(Charte.IVOIRE, .24)
		pointille.rayon = 12.0 * C.density
		pointille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(pointille)
		D.place(pointille, Rect2(Vector2.ZERO, zone.size))
	for j in 2:
		_camp(page, carte, tableau, ordres, match_, k, i, j, Rect2(6, marge + j * (rang + marge), zone.size.x - 12, rang))
	if departage:
		D.text(carte, zone.size.x - 10, zone.size.y - 4, "après départage", 15, Charte.OR, 700, zone.size.x - 24, HORIZONTAL_ALIGNMENT_RIGHT).name = "PlayoffTiebreak_%d_%d" % [k, i]

static func _camp(page: Control, carte: Control, tableau: Dictionary, ordres: Array, match_: Dictionary, k: int, i: int, j: int, zone: Rect2) -> void:
	var camp: Dictionary = match_.sides[j]
	var serre := zone.size.y < 36.0
	var club: Dictionary = page.identities.get(camp.get("clubId"), {}) if camp.get("clubId") != null else {}
	var notre: bool = not club.is_empty() and club.get("id") == page.own.get("id")
	var ligne := D.rect(carte, zone, Charte.SELECTION if notre else Color.TRANSPARENT, 8)
	ligne.name = "PlayoffSide_%d_%d_%d" % [k, i, j]
	ligne.set_meta("club_id", camp.get("clubId"))
	ligne.set_meta("notre", notre)
	var milieu := zone.size.y / 2.0
	var taille := 18 if serre else 24
	var base := milieu + taille * .36
	var cote := 22.0 if serre else 28.0
	# Petite fenêtre, rangs serrés : marges réduites, le nom au plancher de 12 px tient en entier.
	var petit := serre and C.dense()
	var bord := 4.0 if petit else 8.0
	var numero := D.rect(ligne, Rect2(bord, milieu - cote / 2.0, cote, cote), _teinte_rang(page, int(camp.seed)) if camp.get("seed") != null and not club.is_empty() else Charte.PANNEAU_3, 6)
	D.text(numero, cote / 2.0, cote / 2.0 + 6, G.n(camp.seed) if camp.get("seed") != null else "?", 16, Charte.PANNEAU if camp.get("seed") != null and not club.is_empty() else C.MUTED, 800, cote, HORIZONTAL_ALIGNMENT_CENTER)
	var ecart := 4.0 if petit else 6.0 if serre else 10.0
	var x := bord + cote + ecart
	var valeur := ""
	var teinte_valeur := C.MUTED
	if match_.get("played", false):
		valeur = G.n(match_.score[j])
		teinte_valeur = Charte.GAIN if match_.get("winner") == camp.get("clubId") else C.MUTED
	elif str(tableau.get("basis", "")) == "projected" and k == 0 or (str(tableau.get("basis", "")) == "projected" and camp.get("from") == null and not club.is_empty()):
		for row: Dictionary in page.league.get("rows", []):
			if row.id == club.get("id"): valeur = "%s pts" % S.number_text(row.get("points"))
	var valeur_l := 0.0
	if not valeur.is_empty():
		var label := D.text(ligne, zone.size.x - (6 if petit else 10), base, valeur, taille if match_.get("played", false) else 17, teinte_valeur, 800, 76, HORIZONTAL_ALIGNMENT_RIGHT)
		label.name = "PlayoffValue_%d_%d_%d" % [k, i, j]
		valeur_l = 40.0 if match_.get("played", false) else preload("res://ui/immersive08/reperes.gd").largeur(valeur, 17, 800) + (6.0 if petit else 10.0)
	if club.is_empty():
		var attente := D.text(ligne, x, base, _attente(page, tableau, ordres, k, camp), 17 if serre else 21, C.MUTED, 600, zone.size.x - x - 10)
		attente.name = "PlayoffWait_%d_%d_%d" % [k, i, j]
		return
	var ecusson := 22.0 if serre else 30.0
	page._crest(ligne, club, Rect2(x, milieu - ecusson / 2.0, ecusson, ecusson))
	x += ecusson + ecart
	var gagne: bool = match_.get("played", false) and match_.get("winner") == club.get("id")
	var poids := 800 if gagne or notre else 700
	var place_nom := zone.size.x - x - valeur_l - 4
	var nom := D.text(ligne, x, base, _nom_tient(club, place_nom, taille, poids), taille, C.IVORY if not match_.get("played", false) or gagne else C.MUTED, poids, place_nom)
	nom.name = "PlayoffClub_%d_%d_%d" % [k, i, j]
	page._entity_area(ligne, Rect2(0, 0, zone.size.x - valeur_l, zone.size.y), {"kind":"club", "id":str(club.id)}, "PlayoffClubLink_%d_%d_%d" % [k, i, j], "Ouvrir le club · " + G.club_name(club))
	if match_.get("played", false):
		page._entity_area(ligne, Rect2(zone.size.x - valeur_l, 0, valeur_l, zone.size.y), {"kind":"fixture", "id":str(match_.fixtureId)}, "PlayoffFixture_%d_%d_%d" % [k, i, j], "Ouvrir la rencontre")

static func _champion(page: Control, panel: Control, tableau: Dictionary, finale: Dictionary, zone: Rect2) -> void:
	var boite := D.rect(panel, zone, Color(Charte.OR, .10), 18)
	boite.name = "PlayoffChampion"
	var milieu := zone.size.x / 2.0
	var club: Dictionary = page.identities.get(tableau.get("champion"), {}) if tableau.get("champion") != null else {}
	boite.set_meta("club_id", tableau.get("champion"))
	if club.is_empty():
		page._icon(boite, "trophy", Rect2(milieu - 38, 36, 76, 76), Charte.OR)
		_centre(boite, milieu, 150, "CHAMPION", 30, Charte.OR, zone.size.x - 12)
		var date := _date_courte(finale.get("date"))
		_centre(boite, milieu, 184, date, 20, C.MUTED, zone.size.x - 12)
		return
	page._icon(boite, "trophy", Rect2(milieu - 22, 10, 44, 44), Charte.OR)
	page._crest(boite, club, Rect2(milieu - 40, 62, 80, 80))
	_centre(boite, milieu, 170, "CHAMPION", 22, Charte.OR, zone.size.x - 12)
	var nom := _centre(boite, milieu, 202, _nom_tient(club, zone.size.x - 6, 22, 800), 22, C.IVORY, zone.size.x - 6)
	D.fit_title(nom, zone.size.x - 6, 24, 1, 14)
	nom.name = "PlayoffChampionName"
	page._entity_area(boite, Rect2(0, 0, zone.size.x, zone.size.y), {"kind":"club", "id":str(club.id)}, "PlayoffChampionLink", "Ouvrir le club · " + G.club_name(club))

static func _centre(parent: Node, x: float, y: float, texte: String, taille: int, teinte: Color, largeur: float) -> Label:
	var label := D.text(parent, x, y, texte, taille, teinte, 800, largeur, HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_font_override("font", Charte.TITRE_GRAS)
	return label

static func _nom_lien(page: Control, lien: Dictionary) -> String:
	match str(lien.get("kind", "")):
		"access": return "BARRAGE D’ACCESSION"
		"access-nationale": return "BARRAGE DE MAINTIEN" if str(page.league.id) == "accession" else "BARRAGE DE MONTÉE"
		"third-place": return "PETITE FINALE"
	return "BARRAGE D1 / D2"

## Une rencontre hors arbre : les deux camps (club, ou la place d'où il viendra) et le ou les scores.
static func _lien_hors_arbre(page: Control, panel: Control, lien: Dictionary, index: int, zone: Rect2) -> void:
	var manches: Array = lien.get("legs", [])
	var carte := D.rect(panel, zone, Charte.PANNEAU_2, 12)
	carte.name = "PlayoffTie_%d" % index
	if manches.is_empty():
		var pointille := Pointille.new()
		pointille.teinte = Color(Charte.IVOIRE, .24)
		pointille.rayon = 12.0 * C.density
		pointille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(pointille)
		D.place(pointille, Rect2(Vector2.ZERO, zone.size))
	var scores := PackedStringArray()
	var cumul := [0.0, 0.0]
	for manche: Dictionary in manches:
		if manche.get("score") is Array:
			var inverse: bool = manche.get("homeId") != lien.home.get("clubId")
			var points := [manche.score[1 if inverse else 0], manche.score[0 if inverse else 1]]
			scores.append("%s–%s" % [G.n(points[0]), G.n(points[1])])
			cumul = [cumul[0] + float(points[0]), cumul[1] + float(points[1])]
	var departage: bool = lien.get("winner") != null and not scores.is_empty() and cumul[0] == cumul[1]
	var droite_l := 300.0 if departage else 176.0
	D.text(carte, 12, 22, _nom_lien(page, lien), 15, Charte.OR, 800, zone.size.x - droite_l - 14)
	var resume := " · ".join(scores) if not scores.is_empty() else _date_courte(manches[0].get("date")) if not manches.is_empty() else ""
	if departage: resume += " après départage"
	var droite := D.text(carte, zone.size.x - 12, 22, resume, 18, C.IVORY if not scores.is_empty() else C.MUTED, 800, droite_l, HORIZONTAL_ALIGNMENT_RIGHT)
	droite.name = "PlayoffTieScore_%d" % index
	if not scores.is_empty():
		page._entity_area(carte, Rect2(zone.size.x - droite_l - 10, 0, droite_l + 10, 32), {"kind":"fixture", "id":str(manches[-1].get("fixtureId", ""))}, "PlayoffTieFixture_%d" % index, "Ouvrir la rencontre")
	var demi := (zone.size.x - 36.0) / 2.0
	for j in 2:
		var camp: Dictionary = lien[["home", "away"][j]]
		var x := 12.0 + j * (demi + 12.0)
		var club: Dictionary = page.identities.get(camp.get("clubId"), {}) if camp.get("clubId") != null else {}
		var place: String = page._ordinal(int(camp.rank)) if camp.get("rank") != null else ""
		var division: Dictionary = {}
		for ligue: Dictionary in page.leagues:
			if str(ligue.id) == str(camp.get("league", "")): division = ligue
		if club.is_empty():
			var attente := "%s · %s" % [place if not place.is_empty() else "Finaliste", page._league_short(division)]
			D.text(carte, x, 54, attente, 18, C.MUTED, 600, demi)
			continue
		page._crest(carte, club, Rect2(x, 36, 26, 26))
		var gagne: bool = lien.get("winner") == club.get("id")
		var nom := D.text(carte, x + 34, 56, _nom_court((place + " " if not place.is_empty() else "") + G.club_name(club), demi - 34, 20, 700), 20, Charte.GAIN if gagne else C.IVORY, 700, demi - 34)
		nom.name = "PlayoffTieClub_%d_%d" % [index, j]
		page._entity_area(carte, Rect2(x, 32, demi, 38), {"kind":"club", "id":str(club.id)}, "PlayoffTieLink_%d_%d" % [index, j], "Ouvrir le club · " + G.club_name(club))

## Division sans titre à tableau (deuxième division japonaise) : ses barrages de montée en grand.
static func _barrages_seuls(page: Control, panel: Control, tableau: Dictionary) -> void:
	var largeur := 900.0
	var liens: Array = tableau.get("ties", [])
	var haut := 220.0
	# Saison finie : le champion de la division, au-dessus des barrages.
	if tableau.get("champion") != null:
		_champion(page, panel, tableau, {}, Rect2((page.LEFT - 320.0) / 2.0, 96, 320, 216))
		haut = 348.0
	for index in liens.size():
		_lien_hors_arbre(page, panel, liens[index], index, Rect2((page.LEFT - largeur) / 2.0, haut + index * 120, largeur, 78))

# ---------------------------------------------------------------- règle des places

static func _regle(page: Control, panel: Control, tableau: Dictionary) -> void:
	var y := ARBRE - 92.0
	D.line(panel, Vector2(24, y), Vector2(page.LEFT - 24, y), Charte.FILET)
	var rows: Array = page.league.get("rows", [])
	# Coupe : les places de notre poule (ou de la première).
	if page.league.has("pools"):
		var pools: Array = page.league.pools
		rows = pools[0].get("rows", []) if not pools.is_empty() else []
		for pool: Dictionary in pools:
			if pool.get("rows", []).any(func(club: Dictionary): return club.id == page.own.get("id")): rows = pool.rows
	if rows.is_empty(): return
	var ouvert: bool = rows.any(func(row: Dictionary): return P.standings_open(row))
	var notre: Dictionary = {}
	for row: Dictionary in rows:
		if row.id == page.own.get("id"): notre = row
	var regle := Control.new()
	regle.name = "PlayoffLadder"
	regle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(regle)
	D.place(regle, Rect2(0, y, page.LEFT, 92))
	var x := 24.0
	if not notre.is_empty():
		page._crest(regle, page.own, Rect2(24, 22, 48, 48))
		D.text(regle, 82, 44, _nom_court(G.club_name(page.own), 206, 23, 800), 23, C.IVORY, 800, 206)
		var detail: String = "%s · %s pts" % [page._ordinal(int(notre.get("rank", 0))), S.number_text(notre.get("points"))] if ouvert else "—"
		D.text(regle, 82, 68, detail, 17, C.MUTED, 600, 206)
		page._entity_area(regle, Rect2(24, 16, 272, 62), {"kind":"club", "id":str(page.own.id)}, "PlayoffOwnClub", "Ouvrir le club · " + G.club_name(page.own))
		x = 306.0
	var pastilles := _paliers(page, tableau, notre, ouvert)
	var reserve := 0.0
	for pastille: Array in pastilles: reserve += 48.0 + preload("res://ui/immersive08/reperes.gd").largeur(pastille[0], 20, 800)
	var pas: float = minf(62.0, (page.LEFT - 24 - x - reserve - 12) / rows.size())
	for index in rows.size():
		var row: Dictionary = rows[index]
		var rang := index + 1
		var mien: bool = ouvert and row.id == page.own.get("id")
		var fond := Charte.PANNEAU_3
		var encre := C.MUTED
		for zone: Dictionary in page.league.get("zones", []):
			if rang < int(zone.get("from", 0)) or rang > int(zone.get("to", 0)): continue
			var genre := str(zone.get("kind", ""))
			fond = Charte.OR if genre == "bye" else Charte.GAIN if genre in ["playoff", "promotion-playoff"] else Charte.INTENSIF if genre == "relegation-playoff" else Charte.PERTE if genre == "relegation" else fond
			if fond != Charte.PANNEAU_3: encre = Charte.PANNEAU
		if mien and fond == Charte.PANNEAU_3:
			fond = Charte.PERTE
			encre = Charte.PANNEAU
		var case_ := D.rect(regle, Rect2(x + index * pas, 22 if mien else 28, pas - 5, 48 if mien else 38), fond, 8, C.IVORY if mien else Color.TRANSPARENT)
		case_.name = "PlayoffPlace_%d" % rang
		case_.set_meta("notre", mien)
		D.text(case_, (pas - 5) / 2.0, case_.size.y / C.density / 2.0 + 7, str(rang), 17, encre, 800, pas - 5, HORIZONTAL_ALIGNMENT_CENTER)
		if ouvert:
			var lien: Button = page._entity_area(case_, Rect2(0, 0, pas - 5, 48 if mien else 38), {"kind":"club", "id":str(row.id)}, "PlayoffPlaceLink_%d" % rang, "%s · %s · %s pts" % [page._ordinal(rang), G.club_name(row), S.number_text(row.get("points"))])
			if lien != null: lien.tooltip_text = "%s · %s · %s pts" % [page._ordinal(rang), G.club_name(row), S.number_text(row.get("points"))]
	var droite: float = x + rows.size() * pas + 8
	for index in pastilles.size():
		droite += _pastille(regle, droite, 28, pastilles[index][0], pastilles[index][1], pastilles[index][2], "PlayoffMark_%d" % index) + 10

## Pastilles de droite : écart à chaque palier, puis le sort du club une fois les qualifiés connus.
static func _paliers(page: Control, tableau: Dictionary, notre: Dictionary, ouvert: bool) -> Array:
	if notre.is_empty() or not ouvert: return []
	var base := str(tableau.get("basis", ""))
	var seeds: Array = tableau.get("seeds") if tableau.get("seeds") is Array else []
	if base in ["qualified", "done"] and not seeds.is_empty():
		var dedans: bool = page.own.get("id") in seeds
		return [["Qualifié" if dedans else "Non qualifié", Charte.GAIN if dedans else Charte.PERTE, Charte.VOILE_VERT if dedans else Charte.PANNEAU_3]]
	var tours: Array = tableau.get("stages", [])
	var sortie: Array = []
	var marks: Array = tableau.get("marks", [])
	for index in range(marks.size() - 1, -1, -1):
		var mark: Dictionary = marks[index]
		var direct := marks.size() > 1 and index == 0
		var mot := "Demie" if direct else str(PALIERS.get(str(tours[0].phase), "Qualification")) if not tours.is_empty() else "Barrage"
		var points := int(mark.get("points", 0))
		var ecart := "+%d pt%s" % [points, "s" if points > 1 else ""] if mark.get("inside", false) else "à %d pt%s" % [points, "s" if points > 1 else ""]
		sortie.append(["%s %s" % [mot, ecart], Charte.OR if direct else Charte.GAIN, Charte.VOILE_DORE if direct else Charte.VOILE_VERT])
	return sortie

# ---------------------------------------------------------------- bas : résultats, attaque, défense

static func _bas(page: Control) -> void:
	var y: float = page.TOP + ARBRE + page.GAP
	var large: float = (page.LEFT - page.GAP) * .61
	var recent: Panel = page._panel(page, Rect2(0, y, large, BAS), "DERNIERS RÉSULTATS", "", "CompetitionRecentResults")
	var id := str(page.league.id)
	var results: Array = page.season_results.filter(func(result: Dictionary): return page._competition_id(result, id) == id and result.get("pair") is Array and result.get("score") is Array).slice(0, 5)
	var milieu := large / 2.0
	for i in results.size():
		var result: Dictionary = results[i]
		var clubs: Array = page._matchup(result)
		var line := Button.new()
		line.name = "RecentResult_%d" % i
		line.set_meta("immersive_style_applied", true)
		Survol.appliquer(line, false, Color.TRANSPARENT, page.app.accent).rang_fixe = i
		var fixture_id := str(result.get("fixtureId", ""))
		if page.target_available(page.app, "fixture", fixture_id):
			Link.bind(line, page.app, {"kind":"fixture", "id":fixture_id}, "Ouvrir la rencontre · %s %s %s" % [G.club_name(clubs[0]), page._score(result), G.club_name(clubs[1])])
		else:
			line.focus_mode = Control.FOCUS_NONE
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		recent.add_child(line)
		D.place(line, Rect2(8, 60 + i * 44, large - 16, 42))
		var notre: bool = clubs[0].get("id") == page.own.get("id") or clubs[1].get("id") == page.own.get("id")
		if notre: D.rect(line, Rect2(0, 4, 4, 34), Charte.OR, 2)
		D.text(line, milieu - 114, 29, G.club_name(clubs[0]), 21, C.IVORY, 700, milieu - 170, HORIZONTAL_ALIGNMENT_RIGHT)
		page._crest(line, clubs[0], Rect2(milieu - 100, 7, 28, 28))
		D.text(line, milieu - 8, 29, page._score(result), 22, C.IVORY, 800, 112, HORIZONTAL_ALIGNMENT_CENTER)
		page._crest(line, clubs[1], Rect2(milieu + 56, 7, 28, 28))
		D.text(line, milieu + 94, 29, G.club_name(clubs[1]), 21, C.IVORY, 700, milieu - 116)
		page._entity_area(line, Rect2(0, 0, milieu - 66, 42), {"kind":"club", "id":str(clubs[0].get("id", ""))}, "RecentHome_%d" % i, "Ouvrir le club · " + G.club_name(clubs[0]))
		page._entity_area(line, Rect2(milieu + 50, 0, milieu - 66, 42), {"kind":"club", "id":str(clubs[1].get("id", ""))}, "RecentAway_%d" % i, "Ouvrir le club · " + G.club_name(clubs[1]))
	if results.is_empty():
		var ouverture: String = page._date({"date": page.league.get("openingDate"), "kickoffLocal": page.league.get("openingKickoffLocal")})
		D.text(recent, milieu, 150, "Ouverture du championnat" if not ouverture.is_empty() else "—", 22, C.MUTED, 700, large - 40, HORIZONTAL_ALIGNMENT_CENTER)
		if not ouverture.is_empty(): _centre(recent, milieu, 200, ouverture, 34, C.IVORY, large - 40)
	var x: float = large + page.GAP
	var reste: float = page.LEFT - x
	var cadre := D.rect(page, Rect2(x, y, reste, BAS), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	cadre.name = "CompetitionLeaders"
	_leader(page, cadre, Rect2(0, 12, reste, 130), "MEILLEURE ATTAQUE", "pf", "Points marqués", true, Charte.INTENSIF)
	_leader(page, cadre, Rect2(0, 152, reste, 130), "MEILLEURE DÉFENSE", "pa", "Points encaissés", false, Charte.MORAL)

static func _leader(page: Control, parent: Control, zone: Rect2, titre: String, cle: String, legende: String, haut: bool, teinte: Color) -> void:
	var bloc := Control.new()
	bloc.name = "CompetitionLeader_" + cle
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bloc)
	D.place(bloc, zone)
	var best: Dictionary = {}
	var ex := 0
	for club: Dictionary in page.league.get("rows", []):
		if float(club.get("played", 0)) <= 0 or S.count_text(club.get(cle)) == "—": continue
		if best.is_empty() or (float(club[cle]) > float(best[cle]) if haut else float(club[cle]) < float(best[cle])):
			best = club
			ex = 1
		elif club[cle] == best[cle]: ex += 1
	D.text(bloc, 24, 32, titre, 17, teinte, 800, zone.size.x - 48)
	if not best.is_empty(): page._crest(bloc, best, Rect2(24, 50, 52, 52))
	var x := 90.0 if not best.is_empty() else 24.0
	var nom := D.text(bloc, x, 76, "—" if best.is_empty() else G.club_name(best), 25, C.IVORY, 800, zone.size.x - x - 130)
	D.fit_title(nom, zone.size.x - x - 130, 30, 1, 17)
	D.text(bloc, x, 104, legende + (" · %d ex æquo" % ex if ex > 1 else ""), 17, C.MUTED, 500, zone.size.x - x - 130, HORIZONTAL_ALIGNMENT_LEFT, true)
	if best.is_empty(): return
	var valeur := D.text(bloc, zone.size.x - 24, 96, S.count_text(best.get(cle)), 54, teinte, 800, 110, HORIZONTAL_ALIGNMENT_RIGHT)
	valeur.add_theme_font_override("font", Charte.TITRE_EXTRA)
	page._entity_area(bloc, Rect2(16, 44, zone.size.x - 32, 70), {"kind":"club", "id":str(best.id)}, "CompetitionLeaderLink_" + cle, "Ouvrir le club · " + G.club_name(best))
