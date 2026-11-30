extends "res://ui/immersive08/office_rangee_basse.gd"
## Bureau (refonte du 30/11/2026, maquette « bureau-opt1 » validée par Léo) : en haut la carte du prochain match pleine
## largeur aux couleurs de l'adversaire (bande « nos 5 / dernier duel / leurs 5 » en bas) ; dessous trois colonnes :
## classement complet ; action à faire puis le groupe ; courrier puis le bilan de saison (avec Gabi en petite zone).
## Tout élément ouvre quelque chose (club, joueur, message, match, date). Couleurs et polices : ui/charte.gd uniquement ;
## l'or est réservé à Continuer.
## Découpé sans changement : préloads, constantes et aides dans office_socle.gd, puis affiche, priorités et groupe, rangée du bas (chaîne d’héritage, voir le socle) ; ici `build` et le titre de bloc.
const Socle = preload("res://ui/immersive08/office_socle.gd")
const Affiche = preload("res://ui/immersive08/office_affiche.gd")
const Groupe = preload("res://ui/immersive08/office_priorites_groupe.gd")
const Bas = preload("res://ui/immersive08/office_rangee_basse.gd")
const Saison = preload("res://ui/immersive08/office_saison.gd")
## Hauteur du bilan de saison au-dessus de Gabi (titre + une rangée de jauges) ; Gabi prend le reste du bloc.
const SAISON_COMPACTE_H := 156.0
## Petite fenêtre (largeur physique sous 1600 px) : disposition en deux colonnes.
const COMPACT_MAX_WIDTH := 1600
const ACTIONS_COMPACT_H := 300
const COMPACT_MARGE := 40
const BAS_COMPACT_H := 460

## Disposition compacte (deux colonnes) quand la fenêtre fait moins de 1600 px de large.
static func compacte(app: Control) -> bool:
	return app.is_inside_tree() and app.get_window() != null and app.get_window().size.x < COMPACT_MAX_WIDTH

## Points d’entrée publics (office.gd, coach_bureau.gd, tests) : redéfinis ici, car `has_method` et l’appel dynamique d’un script ne voient pas les statiques hérités.
static func message_ids(messages: Array) -> Array[String]: return Bas.message_ids(messages)
static func open_message(app: Control, id: String) -> void: Bas.open_message(app, id)
static func noms_cliquables(app: Control, parent: Control, zone: Rect2, texte: String, taille: int, police: Font, info: bool = true) -> void: Socle.noms_cliquables(app, parent, zone, texte, taille, police, info)
static func short_rows(rows: Array, own_id: Variant, nombre: int) -> Array: return Socle.short_rows(rows, own_id, nombre)
static func compte_a_rebours(app: Control, fixture: Dictionary) -> String: return Affiche.compte_a_rebours(app, fixture)
static func objective_status(model: Dictionary, rows: Array) -> Dictionary: return Groupe.objective_status(model, rows)
static func _fixture(card: Panel, app: Control, w: int = PAGE_WIDTH) -> void: Affiche._fixture(card, app, w)
## Hauteur négative : celle par défaut du bloc (tests qui posent un bloc seul).
static func _group(card: Panel, app: Control, w: int = 740, h: int = -1) -> void:
	if h > 0: Groupe._group(card, app, w, h)
	else: Groupe._group(card, app, w)
static func _standings(card: Panel, app: Control, w: int = 740, h: int = -1) -> void:
	if h > 0: Bas._standings(card, app, w, h)
	else: Bas._standings(card, app, w)
static func _saison(parent: Control, app: Control, w: float, h: float, compacte: bool) -> float: return Saison._saison(parent, app, w, h, compacte)

# ---------------------------------------------------------------------------------------------------------
# Page
# ---------------------------------------------------------------------------------------------------------

static func build(app: Control) -> Control:
	var page := Control.new()
	page.name = "ImmersiveOffice"
	C.fill(page, true)
	var gabi: bool = is_instance_valid(app.get("coach")) and app.coach.has_method("bureau_disponible") and app.coach.bureau_disponible()
	var compact := compacte(app)
	# Petite fenêtre : la page laisse la place de la barre de défilement (rien de rogné à droite).
	var largeur := PAGE_WIDTH - COMPACT_MARGE if compact else PAGE_WIDTH
	var y := TOP
	var fixture := _plate(page, Rect2(0, y, largeur, FIXTURE_H), "OfficeFixture")
	_fixture(fixture, app, largeur)
	y += FIXTURE_H + GAP
	# Classement complet : une ligne par club, assez haute pour rester une cible de 24 px en petite fenêtre.
	var ligne_h := maxf(STANDING_ROW_H, C.reach(34.0) + 2.0)
	var h := maxi(COL_H, 150 + int(_clubs_de_la_ligue(app.model) * ligne_h))
	var saison: Rect2
	if compact:
		# Petite fenêtre (moins de 1600 px de large) : deux colonnes larges au lieu de trois (textes plus grands, rien de
		# serré) : CLASSEMENT | ACTION À FAIRE + LE GROUPE, puis COURRIER | SAISON ; la page défile (un seul défilement).
		var demi := (largeur - GAP) / 2
		var actions_h := ACTIONS_COMPACT_H
		_standings(_titree(page, Rect2(0, y, demi, h), "CLASSEMENT", "OfficeStandings"), app, demi, h)
		_actions(_titree(page, Rect2(demi + GAP, y, demi, actions_h), "ACTION À FAIRE", "OfficeDecisions"), app, demi, actions_h)
		_group(_titree(page, Rect2(demi + GAP, y + actions_h + GAP, demi, h - actions_h - GAP), "LE GROUPE", "OfficeGroup"), app, demi, h - actions_h - GAP)
		y += h + GAP
		_journal(_titree(page, Rect2(0, y, demi, BAS_COMPACT_H), "COURRIER", "OfficeJournal"), app, demi, BAS_COMPACT_H)
		saison = Rect2(demi + GAP, y, demi, BAS_COMPACT_H)
		h = BAS_COMPACT_H
	else:
		# Trois colonnes de même hauteur ; le classement complet fixe la hauteur dans les grandes ligues.
		var x := 0
		var gauche: int = COL_W[0]
		_standings(_titree(page, Rect2(x, y, gauche, h), "CLASSEMENT", "OfficeStandings"), app, gauche, h)
		x += gauche + GAP
		var milieu: int = COL_W[1]
		_actions(_titree(page, Rect2(x, y, milieu, ACTIONS_H), "ACTION À FAIRE", "OfficeDecisions"), app, milieu, ACTIONS_H)
		var groupe_h := h - ACTIONS_H - GAP
		_group(_titree(page, Rect2(x, y + ACTIONS_H + GAP, milieu, groupe_h), "LE GROUPE", "OfficeGroup"), app, milieu, groupe_h)
		x += milieu + GAP
		var droite: int = COL_W[2]
		_journal(_titree(page, Rect2(x, y, droite, JOURNAL_H), "COURRIER", "OfficeJournal"), app, droite, JOURNAL_H)
		saison = Rect2(x, y + JOURNAL_H + GAP, droite, h - JOURNAL_H - GAP)
	var droite := int(saison.size.x)
	if gabi:
		# Gabi en petite zone dans le bloc SAISON : portrait et bulle en bas, bilan de saison au-dessus (son carnet de la
		# semaine n'est plus au Bureau : `extra` le retire et place le bilan à la place).
		var zone := D.panel(page, saison, "", "", "", "GabiBureau")
		zone.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU, maxi(3, C.px(24)), 0))
		zone.clip_contents = true
		zone.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		Charte.ombre_derriere(zone)
		var extra := func(parent: Control, haut: float, large: float) -> float:
			var carnet := parent.get_node_or_null("GabiCarnet")
			if carnet != null:
				parent.remove_child(carnet)
				carnet.queue_free()
			var bas := _saison(parent, app, large, SAISON_COMPACTE_H, true)
			return bas - haut - 12.0
		app.coach.installer_bureau(zone, extra)
	else:
		_saison(_plate(page, saison, "OfficeSeason"), app, droite, saison.size.y, false)
	y += h + GAP
	# Premiers pas de Gabi (début de carrière) : carte pleine largeur sous les trois colonnes, sans chevauchement.
	if gabi and app.coach.has_method("carte_premiers_pas"):
		var haut: float = app.coach.carte_premiers_pas(page, Rect2(0, y, largeur, 128))
		if haut > 0.0: y += int(haut) + GAP
	page.custom_minimum_size = Vector2(largeur, y) * C.density
	return page

## Nombre de clubs de notre ligue (lignes du classement complet).
static func _clubs_de_la_ligue(model: Dictionary) -> int:
	for league: Dictionary in model.get("leagues", []):
		if league.get("id") == model.get("meta", {}).get("leagueId"): return league.get("rows", []).size()
	return model.get("league", []).size()

## Bloc à titre (Panel plat + titre italique + filet) aux coordonnées de la page.
static func _titree(page: Control, rectangle: Rect2, titre: String, id: String) -> Panel:
	var card := _plate(page, rectangle, id)
	_titre(card, titre)
	return card
