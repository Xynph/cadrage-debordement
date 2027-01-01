extends RefCounted
## Carrière › Synthèse « Fiche du manager, façon fiche joueur » (choix 36 A de Léo, 07/12/2026) : à gauche le manager
## (visage, identité, réputation, confiance du conseil), au centre mandats, palmarès et plan sur trois saisons, à droite
## les clubs intéressés et le recrutement. Seulement ce que le moteur mesure.
## Les onglets Plan et Mobilité restent dans career_canvas.gd. Coordonnées en unités du gabarit (toile 2248 × 1244).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Manager = preload("res://ui/manager_career_view.gd")
const Views = preload("res://ui/club_views.gd")
const Link = preload("res://ui/entity_link.gd")
const Visage = preload("res://ui/visage_manager.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Identity = preload("res://ui/player_identity.gd")
const Accord = preload("res://ui/accord_manager.gd")
const Objectif = preload("res://ui/immersive08/office_priorites_groupe.gd")
const Ferme = preload("res://ui/ferme.gd")
const Attributs = preload("res://ui/immersive08/attributs_manager.gd")
const Diplome = preload("res://ui/immersive08/diplome_manager.gd")
const KEY := "immersive08_career_tab"
const PLAN_KEY := "immersive08_career_plan_index"
const LARGEUR := 2248.0
const HAUTEUR := 1244.0
const ENTETE := 62.0
const HAUT := 88.0
## Largeurs des trois colonnes (fiche, centre, droite) et écart.
const COTE := 520.0
const ECART := 16.0

## Couleur franche par donnée (palette commune), toujours avec un chiffre ou un mot.
const OCCUPEES := Charte.MORAL
const LIBRES := Charte.GAIN
const CANDIDATURES := Charte.CONFIANCE
const SUIVIS := Charte.REPOS
const CARNET := Charte.INTENSIF
const SEMAINES := Charte.MORAL

## Divisions d'un même pays, de la plus haute à la plus basse (montée = place plus haute la saison suivante).
const PYRAMIDES := [["elite", "accession", "nationale"], ["prem", "champ"], ["jlo-d1", "jlo-d2", "jlo-d3"]]
const COUPES := ["champions", "challenge"]

## Cadre en pointillés (vitrine vide, mandat à venir).
class Pointilles extends Control:
	var couleur := Color(1, 1, 1, .16)
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var r := Rect2(Vector2.ONE, size - Vector2(2, 2))
		var coins := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4: draw_dashed_line(coins[i], coins[(i + 1) % 4], couleur, 2.0, 7.0)

static func construire(app: Control, canvas: Control, data: Dictionary) -> void:
	_titre(app, canvas)
	var centre_x := COTE + ECART
	var centre_w := LARGEUR - 2.0 * (COTE + ECART)
	_fiche(app, canvas, data, Rect2(0, HAUT, COTE, HAUTEUR - HAUT))
	_mandats(app, canvas, data, Rect2(centre_x, HAUT, centre_w, 324))
	_palmares(app, canvas, data, Rect2(centre_x, HAUT + 344, centre_w, 250))
	_plan(app, canvas, data, Rect2(centre_x, HAUT + 614, centre_w, HAUTEUR - HAUT - 614))
	_interet(app, canvas, data, Rect2(LARGEUR - COTE, HAUT, COTE, 540))
	_recrutement(app, canvas, data, Rect2(LARGEUR - COTE, HAUT + 560, COTE, HAUTEUR - HAUT - 560))
	# Réponse du président à une demande de diplôme : la fenêtre se rouvre sur ce qu'il a décidé.
	if bool(app.management_ui.get(Diplome.ROUVRIR, false)) and not app.waiting:
		app.management_ui.erase(Diplome.ROUVRIR)
		Diplome.ouvrir.call_deferred(app, canvas)

static func _titre(app: Control, canvas: Control) -> void:
	var titre := D.text(canvas, 4, 52, Accord.a(app.model, "LE PARCOURS DU MANAGER", "LE PARCOURS DE LA MANAGER"), 56, Charte.IVOIRE, 700, 1120)
	titre.name = "CareerTitre"
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	# « Tes attributs » (attributs-manager.cjs) : la fiche chiffrée du manager.
	if not Attributs.donnees(app).is_empty():
		var b := D.button(canvas, Rect2(820, 8, 300, 56), "Tes attributs", func(): Attributs.ouvrir(app, canvas), false, "", false, Color("176e49"), "CareerAttributs")
		C.style_bouton_contour(b, 22)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var x := LARGEUR - 1076.0
	for onglet: Array in [["summary", "Synthèse", 240.0], ["plan", "Plan sur trois saisons", 400.0], ["details", "Mobilité et recrutement", 412.0]]:
		var cle: String = onglet[0]
		var id := "CareerTab_" + cle
		U.tab(canvas, Rect2(x, 10, onglet[2], 52), onglet[1], cle == "summary", func(): U.select(app, KEY, cle, id), id)
		x += float(onglet[2]) + 12.0

# --- La fiche du manager ----------------------------------------------------------------------------------------------

static func _identite(app: Control) -> Dictionary:
	var identite: Variant = app.model.get("meta", {}).get("identiteManager")
	return identite if identite is Dictionary else {}

## Âge révolu au jour de la carrière (calendrier du Monde, sinon le 13 juillet de la saison en cours).
static func age(model: Dictionary, naissance: String) -> int:
	if naissance.length() != 10: return 0
	var meta: Dictionary = model.get("meta", {})
	var jour := str(meta.get("calendarToday", ""))
	if jour.length() < 10: jour = "%d-07-13" % (2025 + int(meta.get("season", 1)))
	var ans := int(jour.substr(0, 4)) - int(naissance.substr(0, 4))
	return ans - 1 if jour.substr(5, 5) < naissance.substr(5, 5) else ans

static func _libelle(table: Array, valeur: Variant, colonne: int = 1) -> String:
	for ligne: Array in table:
		if str(ligne[0]) == str(valeur): return str(ligne[colonne])
	return "—"

## Les lignes du parcours choisi à la création : [légende, valeur, couleur].
static func _parcours(app: Control, identite: Dictionary) -> Array:
	var f := 2 if str(identite.get("genre", "")) == "f" else 1
	var lignes: Array = [
		["DIPLÔME", Diplome.nom(Diplome.donnees(app).get("niveau", identite.get("diplome"))), Charte.INTENSIF],
		["PASSÉ", _libelle(Identite.PASSES, identite.get("passe"), f), Charte.MORAL],
		["TON RUGBY", _libelle(Identite.RUGBY, identite.get("rugby")), Charte.GAIN],
		["CARACTÈRE", _libelle(Identite.CARACTERES, identite.get("caractere"), f), Charte.CONFIANCE],
	]
	var poste: Variant = identite.get("poste")
	if poste is int or poste is float:
		for ligne: Array in Identite.POSTES:
			if int(ligne[0]) == int(poste): lignes.append(["ANCIEN POSTE", str(ligne[f]), Charte.REPOS])
	return lignes

static func _fiche(app: Control, canvas: Control, data: Dictionary, zone: Rect2) -> void:
	var p := D.panel(canvas, zone, "", "", "", "CareerManagerFiche")
	var identite := _identite(app)
	var cadre := Panel.new()
	cadre.name = "CareerPortrait"
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.add_theme_stylebox_override("panel", _plat(Charte.PANNEAU_3, Color.TRANSPARENT, 0, 22))
	p.add_child(cadre)
	var nom := "%s %s" % [identite.get("prenom", ""), str(identite.get("nom", "")).to_upper()]
	if nom.strip_edges().is_empty(): nom = "TOI"
	var titre := D.text(p, 40, 522, nom, 52, Charte.IVOIRE, 700, zone.size.x - 64)
	titre.name = "CareerManagerNom"
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	# Nom long (24 + 24 lettres permis) : deux lignes, le portrait rétrécit d'autant ; jamais de « … ».
	var large := titre.get_theme_font("font").get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(40)).x
	D.fit_title(titre, zone.size.x - 64, 70 if large <= C.px(zone.size.x - 64) else 128, 1 if large <= C.px(zone.size.x - 64) else 2, 20)
	var cote := clampf(floorf(titre.position.y / C.density) - 28.0, 340.0, 440.0)
	D.place(cadre, Rect2((zone.size.x - cote) / 2.0, 24, cote, cote))
	var tex := Visage.texture(app.model)
	if tex != null:
		var visage := Visage.vue(tex)
		cadre.add_child(visage)
		D.place(visage, Rect2(0, 0, cote, cote))
	else:
		_icone(cadre, Rect2(cote / 2.0 - 120, cote / 2.0 - 120, 240, 240), "people", Charte.IVOIRE_3)
	if not identite.is_empty():
		var drapeau := ""
		var pays := ""
		for ligne: Array in Identite.NATIONS:
			if ligne[0] == identite.get("nation"):
				drapeau = ligne[1]
				pays = ligne[2]
		var x := 40.0
		var texture := Identity.flag_texture(drapeau)
		if texture != null:
			var image := TextureRect.new()
			image.name = "CareerDrapeau"
			image.texture = texture
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_child(image)
			D.place(image, Rect2(x, 542, 42, 30))
			x += 56.0
		var ans := age(app.model, str(identite.get("naissance", "")))
		_texte(p, x, 566, pays + (" · %d ans" % ans if ans > 0 else ""), 26, Charte.IVOIRE, zone.size.x - x - 24).name = "CareerManagerNation"
	_filet(p, 596, zone.size.x)
	# Réputation (profil lu par les clubs) et confiance du conseil : deux jauges cliquables.
	var vue: Variant = data.get("outlook")
	var reputation: Variant = vue.get("reputation") if vue is Dictionary else null
	if reputation == null:
		for offre: Dictionary in data.get("opportunities", []): reputation = offre.get("reputation")
	_jauge(app, p, Rect2(24, 608, 228, 124), "RÉPUTATION", reputation, Charte.INTENSIF, _vers(app, "details", "CareerTab_details"), "CareerReputation", str(_reputation(app).get("mot", "")))
	_jauge(app, p, Rect2(268, 608, 228, 124), "CONSEIL", app.model.get("meta", {}).get("trust"), Charte.CONFIANCE, func(): app._navigate("Club"), "CareerConfiance")
	_filet(p, 746, zone.size.x)
	if identite.is_empty():
		var ecusson := G.crest(app.model.club, C.px(150))
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(ecusson)
		D.place(ecusson, Rect2(185, 784, 150, 164))
		D.text(p, zone.size.x / 2.0, 996, G.club_name(app.model.club), 32, Charte.IVOIRE, 700, zone.size.x - 48, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var lignes := _parcours(app, identite)
		var coeur: Variant = identite.get("clubCoeur")
		if coeur is int or coeur is float: lignes.append(["CLUB DE CŒUR", Manager._club(app, int(coeur)), Charte.IVOIRE])
		for i in lignes.size():
			var x := 40.0 + (i % 2) * 232.0
			var y := 758.0 + floori(i / 2.0) * 90.0
			_texte(p, x, y + 28, lignes[i][0], 19, Charte.IVOIRE_3, 214, 700, false)
			var valeur := _texte(p, x, y + 66, lignes[i][1], 30, lignes[i][2], 214, 700, false)
			valeur.name = "CareerParcoursValeur" + str(i)
			D.fit_title(valeur, 214, 58, 2, 20)
			# Deux lignes : sous la légende, jamais dessus.
			if int(valeur.get_meta("fit_title_lines")) > 1: valeur.position.y = C.px(y + 33)
			# Le diplôme s'ouvre : le suivant à demander, la formation en cours, ou plus rien à passer.
			if i == 0 and not Diplome.donnees(app).is_empty():
				var zone_d := _ligne(app, p, Rect2(x - 10, y, 226, 82), 0, func(): Diplome.ouvrir(app, canvas), "CareerDiplome", "Ton diplôme : " + str(lignes[i][1]))
				p.move_child(zone_d, valeur.get_index() - 1)
	_filet(p, 1046, zone.size.x)
	_texte(p, 40, 1108, "EN POSTE DEPUIS", 21, Charte.IVOIRE_3, 220, 700, false)
	var depuis := _chiffre(p, zone.size.x - 40 - 240, 1112, G.season_label(_arrivee(data)), 34, Charte.REPOS, 240, HORIZONTAL_ALIGNMENT_LEFT)
	depuis.position.x = C.px(zone.size.x - 40 - 240)
	depuis.size.x = C.px(240)
	depuis.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	depuis.name = "CareerMandatDepuis"

## Réputation et parcours du manager (reputation-manager.cjs) ; vide sans moteur.
static func _reputation(app: Control) -> Dictionary:
	var vie: Variant = app.model.get("clubLife")
	var r: Variant = vie.get("reputationManager") if vie is Dictionary else null
	return r if r is Dictionary else {}

static func _jauge(app: Control, parent: Control, zone: Rect2, legende: String, valeur: Variant, couleur: Color, action: Callable, id: String, mot: String = "") -> void:
	var connue := valeur is int or valeur is float
	var texte := G.n(roundi(float(valeur))) if connue else "—"
	var b := _ligne(app, parent, zone, 0, action, id, "%s %s / 100" % [legende.capitalize(), texte])
	_texte(b, 16, 28, legende, 19, Charte.IVOIRE_3, zone.size.x - 24, 700, false)
	_chiffre(b, 16, 86, texte, 52, couleur, 110)
	if connue:
		var apres := 22.0 + R.largeur(texte, 52, 800)
		# Réputation : son mot (« Reconnu ») tient la place du « / 100 », la barre dit l'échelle.
		if mot.is_empty(): _texte(b, apres, 82, "/ 100", 22, Charte.IVOIRE_3, 90, 500)
		else: _texte(b, apres + 4, 82, mot, 22, Charte.IVOIRE, zone.size.x - apres - 10, 700).name = id + "Mot"
		_barre(b, Rect2(16, 102, zone.size.x - 32, 10), clampf(float(valeur) / 100.0, 0.0, 1.0), couleur)

## Saison d'arrivée au club actuel : dernier changement de club, sinon le début de la carrière.
static func _arrivee(data: Dictionary) -> int:
	var moves: Array = data.get("history", [])
	return int(moves[0].get("arrivalSeason", 1)) if not moves.is_empty() else 1

# --- Mandats ----------------------------------------------------------------------------------------------------------

## Club dirigé pendant une saison (les changements de club sont les seuls moments où il change).
static func club_de_saison(data: Dictionary, club_actuel: int, saison: int) -> int:
	var moves: Array = data.get("history", []).duplicate()
	if moves.is_empty(): return club_actuel
	moves.reverse()
	var club := int(moves[0].get("fromClub", club_actuel))
	for move: Dictionary in moves:
		if saison >= int(move.get("arrivalSeason", 0)): club = int(move.get("toClub", club))
	return club

static func _saisons_archivees(model: Dictionary) -> Array:
	var archives: Dictionary = model.get("archives", {})
	return archives.get("annualResults", []) + archives.get("seasons", [])

## [championnat, rang] du club dans un classement archivé, ou [] s'il n'y figure pas.
static func _place(annee: Dictionary, club: int) -> Array:
	var tables: Dictionary = annee.get("standings", {})
	for ligue: String in tables:
		var table: Array = tables[ligue]
		for i in table.size():
			if int(table[i]) == club: return [ligue, i + 1]
	return []

static func _mandats(app: Control, canvas: Control, data: Dictionary, zone: Rect2) -> void:
	var p := _panneau(canvas, zone, "Mandats", "flag", "CareerMandate")
	var moves: Array = data.get("history", [])
	if moves.is_empty():
		R.pastille(p, 250, 40, "Premier mandat", Charte.INTENSIF, "", "CareerPremierMandat")
	_lien(p, zone.size.x - 24, 13, "Archives →", _vers(app, "details", "CareerTab_details"), "CareerOpenHistoryLien")
	for col: Array in [["CLUB", 34], ["SAISONS", 454], ["BILAN", 682], ["RANG", 896], ["OBJECTIF", 978]]:
		_texte(p, col[1], 90, col[0], 19, Charte.IVOIRE_3, 130, 700, false)
	var lignes := _liste(p, Rect2(14, 104, zone.size.x - 28, 208), "CareerMandat")
	var lw := zone.size.x - 28
	var depuis := _arrivee(data)
	# Mandat en cours.
	var courant := _ligne(app, lignes, Rect2(0, 0, lw, 102), 0, _vers(app, "details", "CareerTab_details"), "CareerMobility", "Dossiers de mobilité")
	D.rect(courant, Rect2(0, 0, 6, 102), app.accent).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ligne_mandat(courant, app.model.club, G.club_name(app.model.club), P.league_name(app.model))
	R.pastille(courant, 454, 58, G.season_label(depuis) + " →", SEMAINES, "calendar", "CareerMandatSaison")
	var rangee: Dictionary = {}
	for ligue: Dictionary in app.model.get("leagues", []):
		if ligue.get("id") != app.model.get("meta", {}).get("leagueId"): continue
		for club: Dictionary in ligue.get("rows", []):
			if club.get("id") == app.model.club.get("id"): rangee = club
	if not rangee.is_empty() and rangee.has("won"):
		var v := int(rangee.get("won", 0))
		var n := int(rangee.get("drawn", 0))
		var d := int(rangee.get("lost", 0))
		var x := 668.0
		for part: Array in [["%d V" % v, Charte.GAIN], ["%d N" % n, Charte.IVOIRE_3], ["%d D" % d, Charte.PERTE]]:
			_chiffre(courant, x, 52, part[0], 28, part[1], 64)
			x += 66.0
		var total := v + n + d
		D.rect(courant, Rect2(668, 68, 190, 10), Charte.PANNEAU_3, Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if total > 0:
			var bx := 668.0
			for part: Array in [[v, Charte.GAIN], [n, Charte.IVOIRE_3], [d, Charte.PERTE]]:
				var larg := 190.0 * float(part[0]) / total
				if larg > 0: D.rect(courant, Rect2(bx, 68, maxf(4.0, larg - 2), 10), part[1], 4).mouse_filter = Control.MOUSE_FILTER_IGNORE
				bx += larg
		var ouvert := P.standings_open(rangee)
		_chiffre(courant, 882, 62, _rang(int(rangee.get("rank", 0))) if ouvert else "—", 32, Charte.IVOIRE, 80).name = "CareerRang"
	var table: Array = []
	for ligue: Dictionary in app.model.get("leagues", []):
		if ligue.get("id") == app.model.get("meta", {}).get("leagueId"): table = ligue.get("rows", [])
	var objectif := Objectif.objective_status(app.model, table)
	if not objectif.is_empty():
		var ton: Array = {"good": [Charte.GAIN, "check"], "warn": [Charte.INTENSIF, "warning"], "bad": [Charte.PERTE, "warning"]}.get(objectif.get("tone"), [Charte.IVOIRE_2, "flag"])
		var pastille := R.pastille(courant, 964, 58, str(objectif.label), ton[0], ton[1], "CareerObjectif")
		courant.accessibility_name = "Dossiers de mobilité · objectif %s, %s" % [objectif.label, objectif.trend]
		pastille.size.x = minf(pastille.size.x, C.px(lw - 968))
		pastille.clip_contents = true
	# Mandat précédent, sinon l'emplacement du suivant en pointillés.
	if moves.is_empty():
		var vide := Pointilles.new()
		vide.name = "CareerMandatVide"
		lignes.add_child(vide)
		D.place(vide, Rect2(16, 126, 62, 62))
		for barre: Array in [[100, 220], [440, 150], [668, 190], [964, 140]]:
			D.rect(lignes, Rect2(barre[0], 152, barre[1], 10), Color(Charte.IVOIRE, .08), Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	var move: Dictionary = moves[0]
	var ancien := int(move.get("fromClub", -1))
	var debut := int(moves[1].get("arrivalSeason", 1)) if moves.size() > 1 else 1
	var fin := int(move.get("departureSeason", debut))
	var place: Array = []
	for annee: Dictionary in _saisons_archivees(app.model):
		if int(annee.get("season", 0)) == fin: place = _place(annee, ancien)
	var avant := _ligne(app, lignes, Rect2(0, 104, lw, 102), 1, _vers(app, "details", "CareerTab_details"), "CareerOpenHistory", "Parcours et archives")
	_ligne_mandat(avant, Manager._identite(app, ancien), Manager._club(app, ancien), Views.competition_name(str(place[0]), app.model) if not place.is_empty() else "")
	R.pastille(avant, 440, 58, "%d → %d" % [2025 + debut, 2026 + fin], CANDIDATURES, "flag", "CareerParcoursSaison0")
	_chiffre(avant, 668, 62, "—", 28, Charte.IVOIRE_3, 64)
	_chiffre(avant, 882, 62, _rang(int(place[1])) if not place.is_empty() else "—", 32, Charte.IVOIRE, 80)

static func _ligne_mandat(ligne: Control, club: Dictionary, nom: String, division: String) -> void:
	if not club.is_empty():
		var ecusson := G.crest(club, C.px(60))
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(ecusson)
		D.place(ecusson, Rect2(16, 16, 60, 66))
	var titre := _texte(ligne, 96, 50, nom, 30, Charte.IVOIRE, 340, 700, false)
	D.fit_title(titre, 340, 38, 1, 20)
	# Corps relevé au plancher (1280 × 720) : la division, plus large, passe sous la pastille des saisons au lieu de la frôler.
	_texte(ligne, 96, 82 if C.px(21) >= C.plancher else 90, division, 21, Charte.IVOIRE_2, 340, 500)

static func _rang(rang: int) -> String:
	return "1er" if rang == 1 else "%de" % rang

# --- Palmarès ---------------------------------------------------------------------------------------------------------

## Palmarès du manager, lu dans les saisons archivées des clubs qu'il dirigeait alors :
## titres de championnat, montées, coupes d'Europe, finales perdues, meilleur rang final.
static func palmares(model: Dictionary, data: Dictionary) -> Dictionary:
	var sortie := {"titres": [], "montees": [], "coupes": [], "finales": [], "meilleur": 0}
	var actuel := int(model.get("club", {}).get("id", -1))
	var annees := _saisons_archivees(model)
	for annee: Dictionary in annees:
		var saison := int(annee.get("season", 0))
		var club := club_de_saison(data, actuel, saison)
		var champions: Variant = annee.get("champions", {})
		var liste: Array = []
		if champions is Array: liste = champions
		else:
			for ligue: String in champions: liste.append({"leagueId": ligue, "clubId": champions[ligue]})
		var titres: Array = []
		for champion: Dictionary in liste:
			if champion.get("clubId") != null and int(champion.clubId) == club: titres.append(str(champion.get("leagueId", "")))
		var europe: Dictionary = annee.get("europe", {})
		var finalistes: Dictionary = annee.get("finalists", {}).duplicate()
		for coupe: String in COUPES:
			if not europe.get(coupe) is Dictionary: continue
			var champion: Variant = europe[coupe].get("champion")
			if champion != null and int(champion) == club and coupe not in titres: titres.append(coupe)
			finalistes[coupe] = europe[coupe].get("finalist", finalistes.get(coupe))
		for ligue: String in titres:
			var mention := [ligue, saison]
			if ligue in COUPES: sortie.coupes.append(mention)
			else: sortie.titres.append(mention)
		for ligue: String in finalistes:
			# En D2 japonaise, l'archive garde le 2e du classement (barrage) : pas une finale.
			if ligue != "jlo-d2" and finalistes[ligue] != null and int(finalistes[ligue]) == club and ligue not in titres:
				sortie.finales.append([ligue, saison])
		var place := _place(annee, club)
		if place.is_empty(): continue
		if int(sortie.meilleur) == 0 or int(place[1]) < int(sortie.meilleur): sortie.meilleur = int(place[1])
		var apres := _division_suivante(model, annees, saison, club)
		for pyramide: Array in PYRAMIDES:
			if place[0] in pyramide and apres in pyramide and pyramide.find(apres) < pyramide.find(place[0]):
				sortie.montees.append([apres, saison])
	return sortie

static func _division_suivante(model: Dictionary, annees: Array, saison: int, club: int) -> String:
	for annee: Dictionary in annees:
		if int(annee.get("season", 0)) == saison + 1:
			var place := _place(annee, club)
			return str(place[0]) if not place.is_empty() else ""
	if int(model.get("meta", {}).get("season", 0)) != saison + 1: return ""
	for ligue: Dictionary in model.get("leagues", []):
		for row: Dictionary in ligue.get("rows", []):
			if int(row.get("id", -1)) == club: return str(ligue.get("id", ""))
	return ""

static func _palmares(app: Control, canvas: Control, data: Dictionary, zone: Rect2) -> void:
	var p := _panneau(canvas, zone, "Palmarès", "trophy", "CareerPalmares")
	var bilan := palmares(app.model, data)
	var total: int = bilan.titres.size() + bilan.coupes.size()
	var tete := _chiffre(p, zone.size.x - 130, 44, str(total), 34, Charte.INTENSIF if total > 0 else Charte.IVOIRE_3, 100, HORIZONTAL_ALIGNMENT_LEFT)
	tete.position.x = C.px(zone.size.x - 130)
	tete.size.x = C.px(100)
	tete.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tete.name = "CareerPalmaresTotal"
	# Ce que le parcours ajoute à la réputation : les trois faits qui pèsent le plus.
	var parcours: Variant = _reputation(app).get("parcours")
	if parcours is Dictionary and not (parcours.get("faits", []) as Array).is_empty():
		var faits: Array[String] = []
		for f: Dictionary in (parcours.faits as Array).slice(0, 3): faits.append("%s %d %s" % [f.texte, int(f.annee), ("+%d" % int(f.points)) if int(f.points) > 0 else "−%d" % absi(int(f.points))])
		var large := zone.size.x - 380.0
		var l := _texte(p, zone.size.x - 150 - large, 42, "", 20, Charte.IVOIRE_2, large, 700)
		# Largeur réelle (la petite fenêtre garde une taille plancher) : un fait de moins plutôt qu'un texte coupé.
		while true:
			l.text = "Réputation : " + " · ".join(faits)
			if faits.size() == 1 or l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x <= C.px(large): break
			faits.pop_back()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.name = "CareerReputationParcours"
	var cases := [["TITRE", bilan.titres], ["MONTÉE", bilan.montees], ["COUPE", bilan.coupes], ["FINALE", bilan.finales]]
	for i in cases.size():
		var mentions: Array = cases[i][1]
		var plein := not mentions.is_empty()
		var rect := Rect2(24 + i * 206.0, 74, 190, 156)
		var fond: Control
		if plein:
			fond = D.rect(p, rect, Color(Charte.INTENSIF, .14), 14)
		else:
			fond = Pointilles.new()
			p.add_child(fond)
			D.place(fond, rect)
		fond.name = "CareerTrophee" + str(i)
		var encre := Charte.INTENSIF if plein else Color(Charte.IVOIRE, .34)
		_icone(fond, Rect2(71, 22, 48, 48), "trophy", Charte.INTENSIF if plein else Charte.IVOIRE)
		if not plein: (fond.get_child(0) as CanvasItem).modulate.a = .28
		D.text(fond, 95, 108, cases[i][0], 23, Charte.IVOIRE if plein else Color(Charte.IVOIRE, .42), 700, 180, HORIZONTAL_ALIGNMENT_CENTER)
		if plein:
			_chiffre(fond, 95, 144, "× %d" % mentions.size(), 30, encre, 180, HORIZONTAL_ALIGNMENT_CENTER)
			var aide: Array[String] = []
			for mention: Array in mentions: aide.append("%s · %s" % [Views.competition_name(str(mention[0]), app.model), G.season_label(mention[1])])
			fond.mouse_filter = Control.MOUSE_FILTER_PASS
			fond.tooltip_text = "\n".join(aide)
	_texte(p, 872, 160, "MEILLEUR RANG", 21, Charte.IVOIRE_3, 270, 700, false)
	var meilleur := int(bilan.meilleur)
	_chiffre(p, 872, 220, _rang(meilleur) if meilleur > 0 else "—", 56, Charte.IVOIRE if meilleur > 0 else Charte.IVOIRE_3, 270).name = "CareerMeilleurRang"

# --- Plan sur trois saisons -------------------------------------------------------------------------------------------

## Une ligne par saison (mène à l'onglet Plan, sur cette saison).
static func _plan(app: Control, canvas: Control, data: Dictionary, zone: Rect2) -> void:
	var p := _panneau(canvas, zone, "Plan sur trois saisons", "tactic", "CareerPlanSummary")
	_lien(p, zone.size.x - 24, 13, "Poste par poste →", _vers(app, "plan", "CareerTab_plan"), "CareerOpenPlan")
	for col: Array in [["SAISON", 38], ["POSTES", 254], ["MASSE", 640], ["CONNUES", 820], ["FRAGILES", 962]]:
		_texte(p, col[1], 90, col[0], 19, Charte.IVOIRE_3, 160, 700, false)
	var plans: Array = data.get("plan", [])
	var lw := zone.size.x - 28
	var h := floorf((zone.size.y - 116.0) / 3.0)
	var lignes := _liste(p, Rect2(14, 104, lw, h * 3), "CareerSaisons")
	for i in mini(3, plans.size()):
		var entry: Dictionary = plans[i]
		var annee := G.n(entry.year)
		var covered := int(entry.get("covered", 0))
		var semaines := int(entry.get("payments", 0))
		var fragiles := int(entry.get("thin", 0))
		var couleur: Color = Charte.GAIN if covered == 15 else Charte.INTENSIF
		var aide := "Salaires connus sur %d %s. Postes avec moins de deux candidats : %d." % [semaines, "semaine" if semaines <= 1 else "semaines", fragiles]
		var index := i
		var ligne := _ligne(app, lignes, Rect2(0, i * h, lw, h - 2), i, func():
			app.management_ui[PLAN_KEY] = index
			U.select(app, KEY, "plan", "CareerTab_plan"), "CareerYear" + annee, aide)
		var base := h / 2.0 + 10.0
		_chiffre(ligne, 24, base, G.season_label(entry.year), 30, Charte.IVOIRE, 215)
		_chiffre(ligne, 240, base + 1, "%d / 15" % covered, 32, couleur, 112)
		_barre(ligne, Rect2(366, h / 2.0 - 6, 240, 10), covered / 15.0, couleur)
		_chiffre(ligne, 626, base, U.amount(entry.get("payroll")), 30, Charte.IVOIRE, 170)
		R.pastille(ligne, 806, base - 3, "%d sem." % semaines, SEMAINES, "", "CareerWeeks" + annee)
		var texte := "%d %s" % [fragiles, "poste" if fragiles <= 1 else "postes"] if fragiles > 0 else "Tous couverts"
		R.pastille(ligne, 948, base - 3, texte, Charte.INTENSIF if fragiles > 0 else Charte.GAIN, "warning" if fragiles > 0 else "check", "CareerThin" + annee)

# --- Intérêt des clubs ------------------------------------------------------------------------------------------------

## Clubs qui diraient oui aujourd'hui (même lecture que l'onglet Mobilité), les plus prestigieux d'abord ;
## null : le moteur n'a pas d'avis à donner (match en cours).
static func interesses(data: Dictionary) -> Variant:
	var vue: Variant = data.get("outlook")
	var clubs: Array = []
	if vue is Dictionary: clubs = vue.get("clubs", [])
	elif data.get("window", false): clubs = data.get("opportunities", [])
	else: return null
	var oui := clubs.filter(func(c): return c is Dictionary and c.get("reason") == "offer")
	oui.sort_custom(func(a, b): return int(a.get("clubReputation", 0)) > int(b.get("clubReputation", 0)))
	return oui

static func _interet(app: Control, canvas: Control, data: Dictionary, zone: Rect2) -> void:
	var p := _panneau(canvas, zone, "Intérêt des clubs", "search", "CareerInteret")
	_lien(p, zone.size.x - 14, 13, "Dossiers →", _vers(app, "details", "CareerTab_details"), "CareerMobilityLien")
	var lu: Variant = interesses(data)
	var clubs: Array = lu if lu is Array else []
	var compte := str(clubs.size()) if lu is Array else "—"
	var couleur: Color = LIBRES if not clubs.is_empty() else Charte.IVOIRE_3
	_chiffre(p, 24, 118, compte, 50, couleur, 100).name = "CareerInteretCompte"
	# Les clubs qui ne refuseraient pas aujourd'hui : « à l'écoute », pas « intéressés ».
	_texte(p, 36 + R.largeur(compte, 50, 800), 114, "club à l’écoute" if clubs.size() <= 1 else "clubs à l’écoute", 23, Charte.IVOIRE_2, 340).name = "CareerInteretLegende"
	var lw := zone.size.x - 28
	var lignes := _liste(p, Rect2(14, 132, lw, 252), "CareerInteretListe")
	for i in 3:
		if i >= clubs.size():
			var vide := Pointilles.new()
			lignes.add_child(vide)
			D.place(vide, Rect2(16, i * 84 + 12, 52, 58))
			D.rect(lignes, Rect2(90, i * 84 + 36, 220, 10), Color(Charte.IVOIRE, .08), Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
			continue
		var id := int(clubs[i].get("clubId", -1))
		var club := Manager._identite(app, id)
		var nom := Manager._club(app, id)
		var ligne := _ligne(app, lignes, Rect2(0, i * 84, lw, 82), i, Callable(), "CareerInteretClub" + str(i), nom)
		if Link.available(app, "club", id): Link.bind(ligne, app, Link.target("club", id), nom)
		else: ligne.pressed.connect(_vers(app, "details", "CareerTab_details"))
		if not club.is_empty():
			var ecusson := G.crest(club, C.px(52))
			ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ligne.add_child(ecusson)
			D.place(ecusson, Rect2(16, 12, 52, 58))
		D.fit_title(_texte(ligne, 90, 38, nom, 28, Charte.IVOIRE, lw - 104, 700, false), lw - 104, 36, 1, 19)
		_texte(ligne, 90, 70, Views.competition_name(str(clubs[i].get("leagueId", "")), app.model), 20, Charte.IVOIRE_2, lw - 104, 500)
	_filet(p, 392, zone.size.x)
	_candidatures(app, p, data, Rect2(14, 396, lw, 134))

## État des candidatures (+ « i »), leur nombre, bouton d'activation si besoin.
static func _candidatures(app: Control, parent: Control, data: Dictionary, zone: Rect2) -> void:
	var active: bool = data.get("active", false)
	var pending: Variant = data.get("pending")
	var ligne := _ligne(app, parent, zone, 0, _vers(app, "details", "CareerTab_details"), "CareerCandidatures", "Candidatures")
	_texte(ligne, 12, 40, "Candidatures", 30, Charte.IVOIRE, 300, 700, false)
	var nombre: int = data.get("applications", []).size()
	var chiffre := _chiffre(ligne, zone.size.x - 130, 44, str(nombre), 38, CANDIDATURES if nombre > 0 else Charte.IVOIRE_3, 118)
	chiffre.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chiffre.name = "CareerCandidaturesNombre"
	var etat := ["À activer", Charte.INTENSIF, "warning"]
	if pending is Dictionary: etat = ["Prochaine saison", Charte.GAIN, "flag"]
	elif data.get("window", false) and active: etat = ["Ouvertes", Charte.GAIN, "check"]
	elif active: etat = ["En fin de saison", SEMAINES, "calendar"]
	var p := R.pastille(ligne, 12, 80, str(etat[0]), etat[1], str(etat[2]), "CareerCandidaturesEtat")
	Pieces.info(ligne, 24 + p.size.x / C.density, 58, "La prise de poste est effective au passage à la saison suivante.", "Mandat")
	if pending is Dictionary:
		var club := _texte(ligne, 12, 122, Manager._club(app, pending.toClub), 28, Charte.IVOIRE, zone.size.x - 24, 700, false)
		club.name = "CareerProchainClub"
		D.fit_title(club, zone.size.x - 24, 36, 1, 19)
	if not active:
		var l := R.largeur("Activer", 22, 700) + 56.0
		var bouton := D.button(ligne, C.reach_rect(Rect2(zone.size.x - l - 8, 52, l, 48)), "Activer", func(): app._command("manager_career_activate", {"context": data.get("context", {})}), false, "", true, U.GREEN, "ManagerCareerActivate")
		C.style_bouton_contour(bouton, 22)
		bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		bouton.accessibility_name = "Activer les candidatures"
		Ferme.si(bouton, not data.get("available", false), Ferme.periode(app))
		Ferme.occupe(bouton, app.waiting)

# --- Recrutement ------------------------------------------------------------------------------------------------------

static func _recrutement(app: Control, canvas: Control, data: Dictionary, zone: Rect2) -> void:
	var p := _panneau(canvas, zone, "Recrutement", "people", "CareerRecruitmentSummary")
	_lien(p, zone.size.x - 14, 13, "Carnet →", _vers(app, "details", "CareerTab_details"), "CareerOpenRecruitmentLien")
	var lw := zone.size.x - 28
	var occupees := int(data.get("occupied", 0))
	var capacite := int(data.get("capacity", 0))
	var bloc := _ligne(app, p, Rect2(14, 66, lw, 108), 0, _vers(app, "details", "CareerTab_details"), "CareerMetricLien0", "Places occupées %d / %d" % [occupees, capacite])
	_texte(bloc, 12, 46, "PLACES OCCUPÉES", 20, Charte.IVOIRE_3, 250, 700, false)
	var suffixe := "/ " + G.n(data.get("capacity", "—"))
	var sw := R.largeur(suffixe, 26, 600)
	_texte(bloc, lw - sw - 12, 50, suffixe, 26, Charte.IVOIRE_3, sw + 8, 600, false)
	var valeur := _chiffre(bloc, lw - sw - 150, 52, G.n(data.get("occupied", "—")), 42, OCCUPEES, 128)
	valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if capacite > 0:
		var pas := (lw - 24.0) / capacite
		for i in capacite:
			D.rect(bloc, Rect2(12 + i * pas, 70, maxf(3.0, pas - 3.0), 18), OCCUPEES if i < occupees else Color(LIBRES, .35), 3).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rangs := [["Places libres", G.n(data.get("places", "—")), LIBRES, "check"],
		["Profils au carnet", str(data.get("recruitment", []).size()), CARNET, "search"],
		["Profils suivis", str(data.get("watch", []).size()), CANDIDATURES, "star"],
		["Rapports datés", str(data.get("reports", []).size()), SUIVIS, "calendar"]]
	var h := floorf((zone.size.y - 184.0) / rangs.size())
	for i in rangs.size():
		var rang: Array = rangs[i]
		var ligne := _ligne(app, p, Rect2(14, 178 + i * h, lw, h - 2), i + 1, _vers(app, "details", "CareerTab_details"), "CareerMetricLien" + str(i + 1), "%s %s" % [rang[0], rang[1]])
		var nul := str(rang[1]) == "0"
		D.rect(ligne, Rect2(12, h / 2.0 - 25, 48, 48), Color(rang[2], .15), 10).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icone(ligne, Rect2(24, h / 2.0 - 15, 28, 28), rang[3], rang[2])
		_texte(ligne, 78, h / 2.0 + 10, rang[0], 28, Charte.IVOIRE, 290, 700, false)
		var n := _chiffre(ligne, lw - 130, h / 2.0 + 13, rang[1], 38, Charte.IVOIRE_3 if nul else rang[2], 118)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

# --- Pièces communes --------------------------------------------------------------------------------------------------

static func _vers(app: Control, onglet: String, id: String) -> Callable:
	return func(): U.select(app, KEY, onglet, id)

static func _plat(fond: Color, bord: Color = Color.TRANSPARENT, epaisseur: int = 0, rayon: int = Charte.RAYON_PETIT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(maxi(epaisseur, C.px(epaisseur)) if epaisseur > 0 else 0)
	s.set_corner_radius_all(999 if rayon >= Charte.RAYON_PILULE else maxi(2, C.px(rayon)))
	s.anti_aliasing = true
	return s

static func _chiffre(parent: Node, x: float, base: float, valeur: Variant, taille: int, couleur: Color, largeur: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, base, valeur, taille, couleur, 800, largeur, align)
	l.add_theme_font_override("font", Charte.TITRE_EXTRA)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func _texte(parent: Node, x: float, base: float, valeur: Variant, taille: int, couleur: Color, largeur: float, graisse: int = 600, corps: bool = true) -> Label:
	var l := D.text(parent, x, base, valeur, taille, couleur, graisse, largeur, HORIZONTAL_ALIGNMENT_LEFT, corps)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func _icone(parent: Node, zone: Rect2, id: String, couleur: Color) -> void:
	var i := C.icon(id, int(zone.size.x), couleur)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(i)
	D.place(i, zone)

static func _filet(parent: Node, y: float, largeur: float) -> void:
	D.rect(parent, Rect2(24, y, largeur - 48, 2), Charte.FILET).mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _barre(parent: Node, zone: Rect2, part: float, couleur: Color) -> void:
	D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if part > 0: D.rect(parent, Rect2(zone.position, Vector2(maxf(zone.size.y, zone.size.x * part), zone.size.y)), couleur, Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE

## Panneau de l'Effectif : fond PANNEAU, pictogramme et titre Anton.
static func _panneau(parent: Control, zone: Rect2, titre: String, icone_id: String, id: String) -> Panel:
	var p := D.panel(parent, zone, "", "", "", id)
	_icone(p, Rect2(24, (ENTETE - 26) / 2.0, 26, 26), icone_id, Charte.IVOIRE_2)
	var t := D.text(p, 58, ENTETE / 2.0 + 12, titre.to_upper(), 30, Charte.IVOIRE, 700, minf(zone.size.x - 220, 420))
	t.add_theme_font_override("font", Charte.TITRE_FICHE)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Lien « … → » en haut à droite d'un panneau (bord droit à `droite`).
static func _lien(parent: Control, droite: float, y: float, texte: String, action: Callable, id: String) -> void:
	var l := R.largeur(texte, 19, 600) + 36.0
	var b := Button.new()
	b.name = id
	b.text = texte
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	C.style_bouton_lien(b, 19)
	parent.add_child(b)
	D.place(b, C.reach_rect(Rect2(droite - l, y, l, 40)))
	b.pressed.connect(action)

static func _liste(parent: Control, zone: Rect2, id: String) -> Control:
	var liste := Control.new()
	liste.name = id
	liste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(liste)
	D.place(liste, zone)
	return liste

## Ligne de liste cliquable : survol commun (bande claire + liseré club), rayure une ligne sur deux, filet bas.
static func _ligne(app: Control, parent: Control, zone: Rect2, rang: int, action: Callable, id: String, aide: String = "") -> Button:
	var ligne := Button.new()
	ligne.name = id
	ligne.clip_contents = true
	ligne.focus_mode = Control.FOCUS_ALL
	ligne.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ligne.tooltip_text = aide
	ligne.accessibility_name = aide
	var fond = load("res://ui/survol_ligne.gd").appliquer(ligne, false, Color.TRANSPARENT, app.accent)
	fond.rang_fixe = rang
	parent.add_child(ligne)
	D.place(ligne, zone)
	if action.is_valid(): ligne.pressed.connect(action)
	return ligne
