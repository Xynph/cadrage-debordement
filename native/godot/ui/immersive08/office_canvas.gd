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
const PREMIERS_PAS_H := 60.0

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

## Le Bureau tient sur une page, quelle que soit la résolution (consigne de Léo du 30/11/2026) : la page est calée sur
## la place réelle de la zone de contenu (hauteur et largeur), la carte du prochain match d'abord, puis les trois
## colonnes qui se partagent la hauteur restante. Aucun défilement : quand la place baisse, tailles et interlignes
## descendent jusqu'au plancher de 12 px réels, puis les éléments les moins importants s'effacent dans l'ordre (Gabi,
## vignettes du courrier, lettres au-delà de 3, jauges de finances, joueurs en forme, infirmerie détaillée, lignes du
## classement, résultats de la bande) ; tout reste accessible par les liens des blocs.
static func build(app: Control) -> Control:
	var page := Control.new()
	page.name = "ImmersiveOffice"
	C.fill(page, true)
	var place := _place_estimee(app)
	_composer(page, app, place)
	# La place exacte n'est connue qu'après la mise en page de la coque (première image) : une seule recomposition si
	# l'estimation déborde ou laisse un vide ; les redimensionnements suivants gardent les mêmes contrôles (mise à l'échelle).
	var scroll: Variant = app.get("body_scroll")
	if scroll is ScrollContainer:
		# Référence faible : la page est détruite à chaque changement d'écran alors que le défilement de la coque reste ;
		# une lambda qui capture la page elle-même lèverait « Lambda capture was freed » au redimensionnement suivant.
		var page_faible: WeakRef = weakref(page)
		var ajuster := func():
			var cible := page_faible.get_ref() as Control
			if cible == null or cible.get_meta("place_mesuree", false) or not is_instance_valid(scroll): return
			var mesure := Vector2(scroll.size) / maxf(.1, C.density)
			if mesure.y < 200.0: return
			cible.set_meta("place_mesuree", true)
			_PLACES[_cle_place(app)] = mesure.y
			if mesure.y < place.y - 1.0 or mesure.y > place.y + 24.0:
				for enfant in cible.get_children():
					cible.remove_child(enfant)
					enfant.queue_free()
				_composer(cible, app, mesure)
		scroll.resized.connect(ajuster, CONNECT_DEFERRED)
		# La page partie, la lambda ne reste pas branchée sur le défilement (une par visite sinon).
		page.tree_exiting.connect(func(): if is_instance_valid(scroll) and scroll.resized.is_connected(ajuster): scroll.resized.disconnect(ajuster))
	return page

## Corrections mesurées de l'estimation (unités), par taille de fenêtre : la 2e visite tombe juste du premier coup.
static var _PLACES := {}

static func _cle_place(app: Control) -> String:
	return str(app.get_window().size) if app.is_inside_tree() and app.get_window() != null else ""

## Place de la page (unités) déduite de la coque : hauteur du gabarit moins barre du haut, titre et pied de page.
static func _place_estimee(app: Control) -> Vector2:
	var d := maxf(.1, C.density)
	var layout: Control = app.root_content.get_node_or_null("ImmersiveLayout") if is_instance_valid(app.get("root_content")) else null
	var facteur := layout.scale.y if layout != null and layout.scale.y > 0.0 else 1.0
	var haut_u := layout.size.y / d if layout != null and layout.size.y > 0.0 else 1440.0
	var h := (haut_u - 189.0) / .9736 - 58.0 / (d * facteur) - 10.0
	if _PLACES.has(_cle_place(app)): h = float(_PLACES[_cle_place(app)])
	return Vector2(PAGE_WIDTH, maxf(700.0, h))

static func _composer(page: Control, app: Control, place: Vector2) -> void:
	var gabi: bool = is_instance_valid(app.get("coach")) and app.coach.has_method("bureau_disponible") and app.coach.bureau_disponible()
	var largeur := int(minf(PAGE_WIDTH, place.x))
	var hauteur := floorf(place.y)
	# Premiers pas de Gabi (pré-saison) : bandeau pleine largeur en tête de page, pris sur la hauteur de la carte du match
	# (les colonnes, Gabi compris, gardent leur place ; jamais de défilement) ; il est posé à toutes les tailles, y compris 1280×720.
	var pas_h := PREMIERS_PAS_H if is_instance_valid(app.get("coach")) and app.coach.has_method("premiers_pas_visibles") and app.coach.premiers_pas_visibles() else 0.0
	# Échelle réelle de la zone de contenu (inset × gabarit) et plancher des corps : 12 px réels à l'écran.
	var layout: Control = app.root_content.get_node_or_null("ImmersiveLayout") if is_instance_valid(app.get("root_content")) else null
	Socle.echelle = (layout.scale.y if layout != null and layout.scale.y > 0.0 else 1.0) * .9736
	var plancher_avant := C.plancher
	C.plancher = maxi(12, ceili(12.0 / Socle.echelle - .02))
	# Carte du prochain match : un tiers de la hauteur (430 à 500 unités).
	Socle.fixture_h = clampf(roundf(hauteur * .34), 400.0, float(FIXTURE_H))
	var y := 0.0
	Socle.forme_vide = bande_vide(app)
	Affiche.sombre = Affiche.est_sombre(app)
	# Petite densité : le classement s'élargit (noms entiers au plancher de 12 px), le milieu et le courrier se resserrent.
	var cols: Array = ([860, 690, 666] if C.density < .6 else [820, 700, 696]) if C.density < .7 else COL_W
	# Toute la ligue au classement avant tout : si elle ne tient pas, la carte du match cède de sa hauteur (jusqu'à
	# l'échelle minimale de son haut) ; ce qui manque encore passe en « … +N », jamais un club de zone.
	var manque: float = Bas.classement_complet_h(app.model, float(cols[0])) + 1.0 - (hauteur - carte_h() - GAP)
	if manque > 0.0: Socle.fixture_h = maxf(minf(Socle.fixture_h, Affiche.fixture_h_min()), Socle.fixture_h - manque)
	if pas_h > 0.0:
		# Le guide est toujours posé, y compris en petite fenêtre : la carte du match cède sa hauteur jusqu'à son minimum,
		# le reste vient des colonnes du dessous (le classement montre alors quelques lignes de moins, « … +N »).
		if Socle.forme_vide:
			# Sans bande des résultats, la part rendue à la page suit `fixture_h` : on retire le bandeau à la carte
			# réellement dessinée, pour que les colonnes (Gabi, tuiles Saison) ne bougent pas avec ou sans le guide.
			var minimum := Affiche.fixture_h_min() - Affiche._forme_h_pleine()
			Socle.fixture_h = Affiche.fixture_h_pour(maxf(carte_h() - pas_h - GAP, minf(carte_h(), minimum)))
		else:
			Socle.fixture_h = maxf(Socle.fixture_h - pas_h - GAP, minf(Socle.fixture_h, Affiche.fixture_h_min()))
	var carte_h := carte_h()
	if pas_h > 0.0:
		app.coach.carte_premiers_pas(page, Rect2(0, y, largeur, pas_h))
		y += pas_h + GAP
	var fixture := _plate(page, Rect2(0, y, largeur, carte_h), "OfficeFixture")
	_fixture(fixture, app, largeur)
	y += carte_h + GAP
	var hc := floorf(hauteur - y)
	var x := 0
	_standings(_titree(page, Rect2(x, y, cols[0], hc), "CLASSEMENT", "OfficeStandings"), app, cols[0], int(hc))
	x += int(cols[0]) + GAP
	# Milieu : ACTION À FAIRE (trois lignes, deux si la place manque) puis LE GROUPE.
	var pas_action := atteinte(56.0 if C.density >= .75 else 52.0)
	var actions_h := 76.0 + pas_action * (3 if hc - (76.0 + pas_action * 3) - GAP >= _groupe_min() else 2)
	_actions(_titree(page, Rect2(x, y, cols[1], actions_h), "ACTION À FAIRE", "OfficeDecisions"), app, cols[1], actions_h)
	var groupe_h := hc - actions_h - GAP
	_group(_titree(page, Rect2(x, y + actions_h + GAP, cols[1], groupe_h), "LE GROUPE", "OfficeGroup"), app, cols[1], int(groupe_h))
	x += int(cols[1]) + GAP
	# Droite : COURRIER puis SAISON (Gabi en petite zone dessous s'il reste sa place, sinon il s'efface le premier).
	var droite: int = cols[2]
	var pas_l := maxf(60.0, pas_lettre(app, droite))
	var saison_min := 200.0 if gabi else 164.0
	var buste_min := 150.0 * (float(app.size.y) / 1080.0) / maxf(.1, C.density * Socle.echelle) + 2.0
	var saison_gabi := 176.0 + buste_min
	var lettres_max := 5
	# Gabi garde sa place si son buste tient sous le bilan avec cinq lettres, sinon quatre, sinon trois (un seul Gabi,
	# choix de Léo du 02/12 : une fois les premiers pas finis ou masqués, Gabi en pied reste ; à 1280 × 720, un objet de
	# lettre sur deux lignes ne le chasse plus, le COURRIER descend à trois lettres) ; la décision ne dépend
	# que de la géométrie (jamais de la longueur de sa phrase). Sans lui, le bilan reste compact et toute la hauteur libre
	# revient au COURRIER (lettres plus aérées, une ou deux de plus) : jamais de grand vide dans le bloc SAISON.
	var bulle_tient := droite - 48.0 - 270.0 * .92 - 20.0 - Charte.decalage(260.0) - 36.0 >= 120.0
	var lettres_gabi := 0
	if gabi and bulle_tient and buste_min <= 270.0:
		for n: int in [lettres_max, lettres_max - 1, 3]:
			if 78.0 + pas_l * n + GAP + saison_gabi <= hc:
				lettres_gabi = n
				break
	var avec_gabi := lettres_gabi > 0
	var lettres := lettres_gabi if avec_gabi else clampi(int((hc - GAP - saison_min - 78.0) / pas_l), 3, lettres_max)
	var journal_h := 78.0 + pas_l * lettres
	if not avec_gabi: journal_h = maxf(journal_h, hc - GAP - saison_min)
	_journal(_titree(page, Rect2(x, y, droite, journal_h), "COURRIER", "OfficeJournal"), app, droite, journal_h)
	var saison := Rect2(x, y + journal_h + GAP, droite, hc - journal_h - GAP)
	if gabi:
		# Gabi en petite zone dans le bloc SAISON : portrait et bulle en bas s'il en a la place (sinon la zone ne garde
		# que le bilan), bilan de saison au-dessus (son carnet de la semaine n'est plus au Bureau).
		var zone := D.panel(page, saison, "", "", "", "GabiBureau")
		zone.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU, maxi(3, C.px(24)), 0))
		zone.clip_contents = true
		zone.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		Charte.ombre_derriere(zone)
		var plancher_saison := C.plancher
		var extra := func(parent: Control, haut: float, large: float) -> float:
			var carnet := parent.get_node_or_null("GabiCarnet")
			if carnet != null:
				parent.remove_child(carnet)
				carnet.queue_free()
			var avant := C.plancher
			C.plancher = plancher_saison
			var bas := _saison(parent, app, large, SAISON_COMPACTE_H, true)
			C.plancher = avant
			# Sans la place du buste (petite fenêtre), Gabi s'efface : le bilan prend toute la zone.
			if not avec_gabi or parent.get_meta("sans_gabi", false): return parent.size.y / C.density
			return bas - haut - 12.0
		app.coach.installer_bureau(zone, extra)
	else:
		_saison(_plate(page, saison, "OfficeSeasonCard"), app, droite, saison.size.y, false)
	C.plancher = plancher_avant
	page.custom_minimum_size = Vector2(largeur, hauteur) * C.density

## Hauteur minimale utile du GROUPE (unités) : titre, tuiles, alertes, une rangée de portraits, en-tête de l'infirmerie.
static func _groupe_min() -> float:
	return 70.0 + 110.0 + 44.0 + 72.0 + 100.0 + atteinte(42.0) + 8.0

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
