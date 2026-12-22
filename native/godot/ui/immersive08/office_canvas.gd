extends "res://ui/immersive08/office_bureau_droite.gd"
## Bureau « C2 Grand terrain » (choix de Léo du 08/12/2026, avec l'image de fond) : rangée d'accès en haut, puis quatre
## colonnes — messages, actualités, budget | mon XV sur un grand terrain | classement, calendrier, mes joueurs |
## prochain adversaire, infirmerie, entraînement, le club. Aucune action sur place : tout mène à son écran.
## Blocs : office_bureau_gauche.gd, office_bureau_terrain.gd, office_bureau_droite.gd (socle : office_bureau_socle.gd).
## Historique : refonte du 30/11/2026 ci-dessous (ses blocs restent pour les écrans et tests qui les lisent).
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
const Precedemment = preload("res://ui/immersive08/office_precedemment.gd")
const Frise = preload("res://ui/immersive08/office_frise.gd")
const Carte = preload("res://ui/immersive08/carte_reprise.gd")
const Reprise = preload("res://ui/immersive08/carte_reprise_bureau.gd")
const Defi = preload("res://ui/immersive08/office_defi.gd")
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
	var largeur := minf(PAGE_WIDTH, place.x)
	var hauteur := floorf(place.y)
	# Échelle réelle de la zone de contenu (inset × gabarit) et plancher des corps : 12 px réels à l'écran.
	var layout: Control = app.root_content.get_node_or_null("ImmersiveLayout") if is_instance_valid(app.get("root_content")) else null
	Socle.echelle = (layout.scale.y if layout != null and layout.scale.y > 0.0 else 1.0) * .9736
	var plancher_avant := C.plancher
	C.plancher = maxi(12, ceili(12.0 / Socle.echelle - .02))
	var coach: Variant = app.get("coach")
	var y := 0.0
	var premiers_pas := false
	var defi_affiche := false
	# Frise de la saison (maquette B, 14/12/2026) : bandeau fixe tout en haut, présent même sans « Premiers pas » ; ceux-ci,
	# tant qu'ils existent, se posent dessous (une seule constante à changer pour les en retirer).
	if Frise.visible(app.model):
		var frise_h := Frise.frise_h()
		Frise.frise(page, app, Rect2(0, y, largeur, frise_h))
		y += frise_h + GAP * .5
	# Défi du conseil (variante A) : une ligne sous la frise.
	if Defi.visible(app.model):
		# Le classement garde toute la ligue : le bandeau passe sur une ligne quand la fenêtre est petite, puis s'efface
		# (le défi reste au Club › Conseil et dans le courrier du président).
		var autres := acces_h() + GAP + (PREMIERS_PAS_H + GAP * .5 if is_instance_valid(coach) and coach.has_method("premiers_pas_visibles") and coach.premiers_pas_visibles() else 0.0)
		var besoin := classement_h(lignes_ligue(app.model).size()) + GAP + tete_h() + entete_tableau() + pas_calendrier() + 6.0
		var compact := hauteur - (y + Defi.defi_h(app.model) + GAP * .5 + autres) < besoin
		var defi_h := Defi.defi_h(app.model, compact)
		if compact and hauteur - (y + defi_h + GAP * .5 + autres) < besoin: defi_h = 0.0
		if defi_h > 0.0:
			Defi.bandeau(page, app, Rect2(0, y, largeur, defi_h), Defi.lignes(app.model), compact)
			defi_affiche = true
			y += defi_h + GAP * .5
	# Premiers pas de Gabi (début de carrière) : bandeau pleine largeur en tête, ses cibles restent sur la page.
	if is_instance_valid(coach) and coach.has_method("premiers_pas_visibles") and coach.premiers_pas_visibles():
		premiers_pas = true
		# Petites fenêtres : le plancher des corps grossit les deux lignes de la carte ; elle grandit plutôt que de les couper.
		# Même plancher que la carte (14 px réels au moins, coach_bureau.carte_premiers_pas) : libellé, puis le pas en cours.
		var corps := C.BODY.get_height(maxi(maxi(C.plancher, 14), C.px(19))) / C.density
		var haut_libelle := maxf(5.0, float(maxi(maxi(C.plancher, 14), C.px(18))) / C.density * .85 - 15.0)
		# Arrondie à l'unité : le bloc du pied ne glisse pas d'un demi-pixel quand la carte va et vient.
		var carte_h := maxf(PREMIERS_PAS_H, ceilf(haut_libelle + 24.0 + corps + 2.0 + 4.0))
		coach.carte_premiers_pas(page, Rect2(0, y, largeur, carte_h))
		y += carte_h + GAP * .5
	# « Précédemment » (14/12/2026) : une ligne au-dessus de la rangée d'accès, à la reprise seulement ; hauteur prise sur les colonnes.
	var msg := messages_essentiels(app)
	# Bande « Reprise » : prend la place de « Précédemment » à la reprise. Priorité des bandeaux : Premiers pas > Défi du conseil > Reprise.
	var reprise := {}
	if not premiers_pas and not defi_affiche and Precedemment.visible(app): reprise = Carte.resume(app)
	if not reprise.is_empty() and not Carte.vide(reprise):
		var bande_h := Reprise.hauteur(reprise)
		Reprise.bande(page, app, Rect2(0, y, largeur, bande_h), reprise)
		y += bande_h + GAP * .5
	elif Precedemment.visible(app):
		var fige := Precedemment.figer(app, msg.a_faire.size())
		if not fige.is_empty():
			var prec_h := Precedemment.precedemment_h(fige)
			Precedemment.precedemment(page, app, Rect2(0, y, largeur, prec_h), fige)
			y += prec_h + GAP * .5
	_acces(page, app, Rect2(0, y, largeur, acces_h()))
	y += acces_h() + GAP * .5
	var hc := floorf(hauteur - y)
	var dispo := largeur - GAP * 3
	var parts := [1.08, 1.52, 1.04, .92]
	var somme := 4.56
	var cols: Array = []
	for p: float in parts: cols.append(floorf(dispo * p / somme))
	var x := 0.0
	# 1. Messages, actualités, budget.
	var w0: float = cols[0]
	var budget := lignes_budget(app.model)
	var budget_h := tete_h() + budget.size() * pas_budget() + 8.0 if not budget.is_empty() else 0.0
	var actus: Array = articles(app.model).filter(func(a: Dictionary): return lignes_titre(str(a.get("titre", "")), 19, w0 - 42.0) <= 2)
	var msg_min := tete_h() + pas_message() * 3.0 + 8.0
	var actus_h := 0.0
	if not actus.is_empty():
		var n_actus := clampi(int((hc - budget_h - GAP * 2 - msg_min - tete_h() - 8.0) / pas_actu()), 0, mini(3, actus.size()))
		if n_actus > 0: actus_h = tete_h() + n_actus * pas_actu() + 8.0
	var msg_h := hc - (budget_h + GAP if budget_h > 0.0 else 0.0) - (actus_h + GAP if actus_h > 0.0 else 0.0)
	var a_faire: int = msg.a_faire.size()
	var c := _bloc(page, Rect2(x, y, w0, msg_h), "Messages", "OfficeJournal", "Réception", func(): app._navigate("Réception"), ("%d à répondre" % a_faire) if a_faire > 0 else "", ROUGE)
	_messages(c, app, w0, msg_h, msg)
	var yy := y + msg_h + GAP
	if actus_h > 0.0:
		_actualites(_bloc(page, Rect2(x, yy, w0, actus_h), "Actualités", "OfficeActualites", "Presse", func(): ouvrir_revue(app)), app, w0, actus_h, actus)
		yy += actus_h + GAP
	if budget_h > 0.0:
		_budget(_bloc(page, Rect2(x, yy, w0, budget_h), "Budget", "OfficeBudget", "Finances", func(): app._navigate("Finances")), app, w0, budget_h, budget)
	x += w0 + GAP
	# 2. Mon XV.
	var w1: float = cols[1]
	# Jour du match de la sélection : XV et banc de sa feuille (tactics_nation.modele, comme l'avant-match), lien vers elle.
	var feuille_xv := feuille_du_jour(app)
	var places := feuille(feuille_xv)
	var remplacer := a_remplacer(places)
	var vers_compo := func(): app._navigate("Composition")
	if not is_same(feuille_xv, app.model): vers_compo = func(): app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "sheet"})
	_xv(_bloc(page, Rect2(x, y, w1, hc), titre_xv(app.model), "OfficeXv", "Composition", vers_compo, ("%d à remplacer" % remplacer) if remplacer > 0 else "", ROUGE), app, w1, hc, places)
	x += w1 + GAP
	# 3. Classement complet, calendrier, mes joueurs.
	var w2: float = cols[2]
	var clubs := lignes_ligue(app.model).size()
	var cal_min := tete_h() + entete_tableau() + 3.0 * pas_calendrier() + 6.0
	var stats := meilleurs(app.model)
	var class_h := minf(classement_h(clubs), hc - cal_min - GAP)
	# La frise de la saison prend deux lignes de hauteur en haut de page : le classement garde toute la ligue, c'est le calendrier
	# qui cède ses lignes (une au moins) avant que le moindre club ne disparaisse sans « … +N ».
	if class_h < classement_h(clubs):
		class_h = minf(classement_h(clubs), hc - (tete_h() + entete_tableau() + pas_calendrier() + 6.0) - GAP)
	var reste := hc - class_h - GAP
	var stats_h := 0.0
	if not stats.is_empty():
		var n_stats := clampi(int((reste - cal_min - GAP - tete_h() - 6.0) / pas_stat()), 0, mini(5, stats.size()))
		var n_cal := int((reste - tete_h() - entete_tableau() - 6.0) / pas_calendrier())
		# Le calendrier garde au plus 7 rencontres ; le reste va aux joueurs.
		n_stats = clampi(maxi(n_stats, int((reste - (tete_h() + entete_tableau() + mini(7, n_cal) * pas_calendrier() + 6.0) - GAP - tete_h() - 6.0) / pas_stat())), 0, mini(5, stats.size()))
		if n_stats > 0: stats_h = tete_h() + n_stats * pas_stat() + 6.0
	var cal_h := reste - (stats_h + GAP if stats_h > 0.0 else 0.0)
	_classement(_bloc(page, Rect2(x, y, w2, class_h), "Classement", "OfficeStandings", "Complet", func(): Office.open_current_standings(app)), app, w2, class_h)
	_calendrier(_bloc(page, Rect2(x, y + class_h + GAP, w2, cal_h), "Calendrier", "OfficeCalendar", "Saison", func(): app._navigate("Calendrier")), app, w2, cal_h)
	if stats_h > 0.0:
		_mes_joueurs(_bloc(page, Rect2(x, y + class_h + GAP + cal_h + GAP, w2, stats_h), "Mes joueurs", "OfficeMesJoueurs", "Effectif", func(): app._navigate("Effectif")), app, w2, stats_h, stats)
	x += w2 + GAP
	# 4. Prochain adversaire, infirmerie, entraînement, le club.
	var w3: float = largeur - x
	var adv_h := adversaire_h()
	var jours := semaine(app.model)
	var ent_h := entrainement_h() if not jours.is_empty() else 0.0
	var club := lignes_club(app)
	var club_h := tete_h() + club.size() * pas_club() + 8.0
	var inf_h := hc - adv_h - GAP - (ent_h + GAP if ent_h > 0.0 else 0.0) - club_h - GAP
	# Au moins un nom ET « +N » quand l'infirmerie est plus longue (la ligne « Précédemment » ne doit pas les faire disparaître) :
	# le bloc « Le club » perd ses dernières lignes avant.
	var inf_min := tete_h() + pas_infirmerie() * float(clampi(infirmerie(app.model).size(), 1, 2)) + 8.0
	if inf_h < inf_min:
		# Petite fenêtre : le club perd ses dernières lignes entières avant l'infirmerie.
		var manque := inf_min - inf_h
		var retirees := ceili(manque / pas_club())
		club = club.slice(0, maxi(0, club.size() - retirees))
		club_h = tete_h() + club.size() * pas_club() + 8.0
		inf_h = hc - adv_h - GAP - (ent_h + GAP if ent_h > 0.0 else 0.0) - club_h - GAP
	var yd := y
	var fixture := _bloc(page, Rect2(x, yd, w3, adv_h), "Prochain adversaire", "OfficeFixture", "Calendrier", func(): app._navigate("Calendrier"))
	_adversaire(fixture, app, w3, adv_h)
	yd += adv_h + GAP
	var inf := infirmerie(app.model)
	var blesses := inf.filter(func(p: Dictionary): return etat_joueur(p) == "blesse").size()
	_bloc_infirmerie(_bloc(page, Rect2(x, yd, w3, inf_h), "Infirmerie", "OfficeGroup", "Effectif", func(): app._navigate("Effectif"), ("%d absent%s" % [blesses, "s" if blesses > 1 else ""]) if blesses > 0 else "", ROUGE), app, w3, inf_h, inf)
	yd += inf_h + GAP
	if ent_h > 0.0:
		_entrainement(_bloc(page, Rect2(x, yd, w3, ent_h), "Entraînement", "OfficeTraining", "Programme", func(): ouvrir_entrainement(app)), app, w3, ent_h, jours)
		yd += ent_h + GAP
	if not club.is_empty():
		_club(_bloc(page, Rect2(x, yd, w3, club_h), "Le club", "OfficeClub", "Club", func(): app._navigate("Club")), app, w3, club_h, club)
	# Gabi : plus de zone en pied au Bureau C2 ; ses premiers pas et son suivi restent branchés.
	if is_instance_valid(coach) and coach.has_method("bureau_sans_zone"): coach.bureau_sans_zone()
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
