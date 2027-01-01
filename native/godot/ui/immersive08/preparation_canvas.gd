extends "res://ui/immersive08/preparation_xv.gd"
const RepriseEcran = preload("res://ui/reprise_ecran.gd")
const Ferme = preload("res://ui/ferme.gd")
const Prochain = preload("res://ui/immersive08/prochain_match.gd")
## Dossier adverse, consignes et entraînement.
## Fichier public de l'écran (construction, compact, bandeau, onglets, dossier, restauration) ; le reste vit dans la chaîne
## preparation_socle.gd ← preparation_dossier.gd ← preparation_xv.gd ; rapport adverse : preparation_rapport.gd.

static func build(application: Control, canvas: Control) -> void:
	var page := new()
	page.name = "ImmersivePreparation"
	page.app = application
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, 0, 2248, 1230))
	page._build()

static func compact(app: Control) -> Control:
	var dossier: Control = app.SquadViews.preparation(app)
	var next: Variant = app.model.get("next")
	if not SeasonPreparation.is_japan(app.model.meta):
		var context: Control
		if next is Dictionary and not next.is_empty():
			context = _compact_fixture(app,next)
		else:
			var upcoming := _upcoming_preparation_note(app.model.meta)
			if not upcoming.is_empty():
				context = C.wrap(upcoming,26,C.GOLD,true,700)
				if SeasonPreparation.is_champ(app.model.meta):
					var summary := C.v(4)
					summary.add_child(context)
					summary.add_child(C.wrap(CHAMP_DOSSIER_PENDING,20,C.MUTED))
					context = summary
		if context != null:
			dossier.add_child(context)
			# Sous la bannière de la page, au-dessus de la barre d'onglets.
			var banner := dossier.get_node_or_null("PreparationBanner")
			dossier.move_child(context,banner.get_index() + 1 if banner != null else 0)
		if next is Dictionary and not next.is_empty() and app._live().is_empty(): dossier.add_child(BarreQuiMene.creer(app, next, Callable(), BarreQuiMene.lien_reglages(app)))
		return dossier
	var preparation := SeasonPreparation.data(app.model.meta)
	if preparation.is_empty() and not next is Dictionary: return dossier
	var page := C.v(10)
	C.fill(page,true)
	var card := C.card()
	page.add_child(card)
	var row := C.h(20)
	C.content(card).add_child(row)
	var summary := C.v(4)
	C.fill(summary)
	row.add_child(summary)
	summary.add_child(C.wrap(("PRÉPARATION · " + World.name_for(app.model, str(app.model.meta.get("leagueId", "jlo-d1")))).to_upper(),30,C.GOLD,true,700))
	if not preparation.is_empty():
		summary.add_child(C.wrap(World.preparation_note(preparation),29,C.IVORY))
		var advance := C.button(app.primary_text(),app.primary_action,false,app.accent)
		advance.name = "JapanPreparationDossierAdvance"
		advance.disabled = app.waiting
		row.add_child(advance)
	else:
		summary.add_child(_compact_fixture(app,next,true))
	page.add_child(dossier)
	return page

static func _upcoming_preparation_note(meta: Dictionary) -> String:
	if meta.get("leagueId") not in ["srp", "champ"]: return ""
	var preparation := SeasonPreparation.data(meta)
	return "" if preparation.is_empty() else World.preparation_note(preparation)

static func _fixture_position(app: Control, next: Dictionary, show_date: bool) -> String:
	var position := P.fixture_position(next,app.model.club.get("id"))
	var date := P.fixture_date(next,true) if show_date else ""
	return position if date.is_empty() else position+"  ·  "+date

static func _compact_fixture(app: Control, next: Dictionary, show_date: bool = false) -> HBoxContainer:
	var row := C.h(16)
	var position := C.label(_fixture_position(app,next,show_date),26,C.GOLD,true,700)
	position.name = "PreparationFixturePosition"
	row.add_child(position)
	var venue_name := P.fixture_venue(next,false)
	if not venue_name.is_empty():
		var venue := C.wrap(venue_name,26,C.IVORY,true,600)
		venue.name = "PreparationFixtureVenue"
		C.fill(venue)
		row.add_child(venue)
	return row


## ---- Construction -----------------------------------------------------------------------------------

## Ouvre une sous-page pleine page de la Préparation (« reprise », « reperes », « conseils », « xv »), depuis
## n'importe quel écran : retour par « ← Retour » ou Échap, une étape d'historique (Précédent / Suivant).
static func ouvrir_sous_page(application: Control, sous_page: String) -> void:
	if not application.management_ui.get("preparation") is Dictionary:
		application.management_ui.preparation = {"tab":0,"outer":[0,0,0],"attack":0,"defense":0,"focus":["","",""]}
	if application.route != "Préparation": application._navigate("Préparation")
	var etat: Dictionary = application.management_ui.preparation
	etat.tab = 0
	etat.sub = sous_page
	etat.erase("reprise_onglet")
	etat.outer[0] = 0
	application._render()
	if is_instance_valid(application.navigation_controller): application.navigation_controller.observe("Préparation")

## Échap ferme la sous-page ouverte (règle unique : fenêtre, puis sous-écran, puis menu).
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and active_tab == 1 and bool(state.get("match", false)):
		get_viewport().set_input_as_handled()
		montrer_consignes_match(false)
		return
	if not event.is_action_pressed("ui_cancel") or active_tab != 0 or str(state.get("sub", "")).is_empty(): return
	get_viewport().set_input_as_handled()
	_ouvrir_sous("")

## Haut du contenu sous le bandeau et la barre d'onglets (unités du gabarit 2248 × 1230).
const HAUT := 224.0
## Haut du contenu des « Conseils détaillés » (titre sur deux lignes au lieu du bandeau).
const HAUT_CONSEILS := 140.0
const ONGLETS := [["Dossier adverse", 236.0], ["Consignes", 178.0], ["Entraînement", 208.0]]

func _build() -> void:
	if not app.management_ui.get("preparation") is Dictionary:
		app.management_ui.preparation = {"tab":0,"outer":[0,0,0],"attack":0,"defense":0,"focus":["","",""]}
	state = app.management_ui.preparation
	active_tab = clampi(int(state.tab), 0, 1)
	reports = app.model.get("decisions", {}).get("preparation") if app.model.get("decisions", {}).get("preparation") is Dictionary else {}
	fixture = app.model.get("next") if app.model.get("next") is Dictionary else {}
	# Un amical avant la prochaine rencontre officielle : c'est lui qu'on prépare (il n'est pas dans model.next
	# avant son jour, et le dossier du moteur ne porte que sur les rencontres officielles).
	var amical := Amicaux.prochain(app.model)
	if not amical.is_empty() and not Amicaux.est(fixture):
		fixture = amical
		reports = {}
	supplement = _place_en_plus()
	_heading()
	var hauteur := 1230.0
	if active_tab == 0: hauteur = maxf(hauteur, _dossier())
	else: _consignes()
	var conteneur := get_parent() as Control
	size.y = C.px(hauteur)
	if conteneur != null: conteneur.custom_minimum_size.y = maxf(conteneur.custom_minimum_size.y, C.px(hauteur))
	add_child(match_context)
	match_context.bind(app)
	app.bridge.model_changed.connect(_refresh_briefing)
	_observe(self)
	if app.body_scroll != null:
		app.body_scroll.get_v_scroll_bar().value_changed.connect(func(value: float):
			if focus_ready: state.outer[active_tab] = int(value))
	_restore.call_deferred()

func _refresh_briefing(model: Dictionary) -> void:
	# Ticks update the live-state wording without rebuilding the focused page.
	var titre := find_child("PreparationBriefingTitle_live", true, false) as Label
	if titre == null: return
	for check: Dictionary in Briefing.project(model).checks:
		if check.id != "live": continue
		titre.text = _repere_court(check)
		var bouton := find_child("PreparationBriefing_live", true, false) as Button
		if bouton == null: return
		bouton.tooltip_text = check.detail + "\n" + check.caption
		bouton.accessibility_name = check.title + " · " + check.detail

## ---- En-tête : bandeau des deux clubs, onglets et liens (maquettes du 07/12/2026) ---------------------

func _heading() -> void:
	var sous := str(state.get("sub", "")) if active_tab == 0 else ""
	if sous == "reprise": return
	if sous == "conseils" and not reports.is_empty():
		_entete_conseils()
		return
	_bandeau(sous)
	var barre := _barre_onglets(Rect2(0, 158, 2248, 54), 0.0, sous)
	_liens(barre, 2248.0, 27.0)

## « J2 », ou le nom du tour hors championnat.
func _journee() -> String:
	if not Amicaux.hors_championnat(fixture) and str(fixture.get("phase", "")) == "league" and _nombre(fixture.get("round")): return "J%d" % (int(fixture.round) + 1)
	var morceaux := str(fixture.get("label", "")).split(" · ", false)
	return morceaux[morceaux.size() - 1] if not morceaux.is_empty() else ""

## Nom de club du bandeau : fiche au clic, corps réduit jusqu'à tenir (jamais coupé tant que 26 suffit).
func _nom_bandeau(parent: Control, rectangle: Rect2, club: Dictionary, id: String, a_droite: bool, taille: int) -> void:
	var nom := G.club_name(club).to_upper()
	while taille > 26 and R.largeur(nom, taille, 800) > rectangle.size.x - 12.0: taille -= 2
	var lien := Link.name_link(app, parent, C.reach_rect(rectangle), "club", str(int(club.get("id", -1))) if club.get("id") != null else "", nom, taille, Charte.IVOIRE, id)
	lien.add_theme_font_override("font", Charte.TITRE_EXTRA)
	if not a_droite: return
	if lien is Button: (lien as Button).alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else: (lien as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _bandeau(sous: String) -> void:
	var hero := Control.new()
	hero.name = "PreparationHero"
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hero)
	D.place(hero, Rect2(0, 0, 2248, 146))
	var japan := SeasonPreparation.is_japan(app.model.meta)
	var preparation := SeasonPreparation.data(app.model.meta) if japan else {}
	var eux := _opponent()
	var nous: Dictionary = app.model.club
	var affiche := preparation.is_empty() and not fixture.is_empty() and not eux.is_empty()
	var fond: Color = Charte.PANNEAU
	var teinte_nous := Charte.club_trait(app.accent)
	var couleur := _couleur_club(eux, false) if not eux.is_empty() else Color(0, 0, 0, 0)
	var teinte_eux := Charte.club_trait(couleur if couleur.a > 0.0 else Charte.CLUB)
	_degrade(hero, Rect2(0, 0, 2248, 146), [[0.0, fond.lerp(teinte_nous, .55)], [.36, fond.lerp(teinte_nous, .1)], [.5, fond], [.64, fond.lerp(teinte_eux, .1)], [1.0, fond.lerp(teinte_eux, .55) if affiche else fond]])
	var ligne: Label
	if not affiche:
		var titre := ("Préparer la saison · " + World.name_for(app.model, str(app.model.meta.get("leagueId", "jlo-d1")))) if not preparation.is_empty() else "Préparation"
		app.heading = D.text(hero, 34, 76, titre.to_upper(), 50, Charte.IVOIRE, 800, 1700)
		app.heading.add_theme_font_override("font", Charte.TITRE_FICHE)
		var legende := World.preparation_note(preparation) if not preparation.is_empty() else _upcoming_preparation_note(app.model.meta)
		if legende.is_empty(): legende = P.next_fixture_caption(app.model, "Aucune rencontre annoncée")
		ligne = D.text(hero, 34, 118, legende, 22, Charte.IVOIRE, 500, 1740, HORIZONTAL_ALIGNMENT_LEFT, true)
		if not preparation.is_empty():
			var avancer := _bouton(hero, Rect2(1800, 46, 420, 54), app.primary_text().trim_suffix("  →"), app.primary_action, "ivoire", app.continue_icon(), "JapanPreparationDossierAdvance")
			avancer.disabled = app.waiting
	else:
		var titre := "PRÉPARATION · RAPPORT ADVERSE" if sous == "adversaire" else "PRÉPARATION"
		app.heading = D.text(hero, 1124, 31, titre, 21, Charte.IVOIRE_2, 800, 640, HORIZONTAL_ALIGNMENT_CENTER)
		var heure := str(fixture.get("kickoffLocal", ""))
		var jour := P.fixture_date({"date":fixture.get("date")})
		var grand := D.text(hero, 1124, 98, heure if not heure.is_empty() else jour, 66, Charte.IVOIRE, 800, 640, HORIZONTAL_ALIGNMENT_CENTER)
		grand.add_theme_font_override("font", Charte.TITRE_EXTRA)
		var morceaux := PackedStringArray()
		for morceau: String in [_journee(), jour if not heure.is_empty() else "", P.fixture_venue(fixture, false)]:
			if not morceau.is_empty(): morceaux.append(morceau)
		ligne = D.text(hero, 1124, 130, " · ".join(morceaux), 19, Charte.IVOIRE_2, 500, 700, HORIZONTAL_ALIGNMENT_CENTER, true)
		ligne.name = "PreparationFixtureVenue"
		if P.is_derby(app.model): D.derby_chip(hero, Rect2(1450, 12, 98, 30))
		for i in 2:
			var club: Dictionary = nous if i == 0 else eux
			var x_blason := 28.0 if i == 0 else 2248.0 - 112.0
			if club.get("id") != null and Link.available(app, "club", str(int(club.get("id")))):
				var zone := _zone(hero, Rect2(x_blason - 4, 24, 92, 98), _ouvrir_club.bind(club), "PreparationCrest" + ("Us" if i == 0 else "Them"), "Ouvrir la fiche · " + G.club_name(club))
				zone.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .1), Color.TRANSPARENT, 12, 0))
			_crest(hero, club, Rect2(x_blason, 28, 84, 90))
		var identifiant_eux := "RapportAdverseClub" if sous == "adversaire" else "PreparationContextClubOpponent"
		_nom_bandeau(hero, Rect2(128, 24, 660, 56), nous, "PreparationContextClubOwn", false, 48)
		_nom_bandeau(hero, Rect2(2248 - 128 - 660, 24, 660, 56), eux, identifiant_eux, true, 48)
		var x := 132.0
		var classement := _classement_court(nous)
		if not classement.is_empty(): x += _pill(hero, x, 107, classement.to_upper(), NOUS, "", "PreparationRankUs", 19) + 12.0
		_pill(hero, x, 107, _position_courte().to_upper(), Charte.IVOIRE, "bus" if _position_courte() == "Extérieur" else "home", "PreparationFixturePosition", 19)
		# À droite : leurs derniers résultats puis leur rang.
		var droite := 2248.0 - 132.0
		var rang_eux := _classement_court(eux)
		if not rang_eux.is_empty():
			droite -= _largeur_pill(rang_eux.to_upper(), "", 19)
			_pill(hero, droite, 107, rang_eux.to_upper(), EUX, "", "PreparationRankThem", 19)
			droite -= 12.0
		var recent: Array = reports.get("recent", [])
		for i in mini(5, recent.size()):
			var issue := _issue(recent[i])
			if issue.is_empty(): continue
			droite -= 40.0
			var rond := D.rect(hero, Rect2(droite, 90, 34, 34), Color(_couleur_issue(issue), .22), 999)
			rond.name = "PreparationHeroForm%d" % i
			rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
			D.text(rond, 17, 24, issue, 18, _couleur_issue(issue), 800, 34, HORIZONTAL_ALIGNMENT_CENTER)
	if active_tab == 1:
		ligne.name = "PreparationLiveContext"
		match_context.live_context = ligne
		app.heading.name = "PreparationContextHeading"
		match_context.live_heading = app.heading

func _couleur_issue(issue: String) -> Color:
	return ALERTE if issue == "D" else Charte.IVOIRE_2 if issue == "N" else PRET

## Les trois onglets ; en sous-page (rapport, conseils) une flèche ronde ramène au dossier, comme l'onglet actif.
func _barre_onglets(rectangle: Rect2, gauche: float, sous: String) -> Control:
	var barre := Control.new()
	barre.name = "PreparationTabs"
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(barre)
	D.place(barre, rectangle)
	var x := gauche
	if sous in ["adversaire", "conseils"]:
		var retour := _bouton(barre, Rect2(x, 3, 52, 48), "←", func(): _ouvrir_sous(""), "ivoire", "", "PreparationSubBack")
		retour.alignment = HORIZONTAL_ALIGNMENT_CENTER
		retour.tooltip_text = "Retour au dossier adverse"
		retour.accessibility_name = retour.tooltip_text
		x += 64.0
	for i in TABS.size():
		var large: float = ONGLETS[i][1]
		var bouton := _bouton(barre, Rect2(x, 0, large, 54), ONGLETS[i][0], func(): _choose(i), "onglet", "", "PreparationTab" + TABS[i], i == active_tab)
		bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		x += large + 12.0
		if i == 1: match_context.focus_fallback = bouton
		bouton.toggle_mode = true
		bouton.set_pressed_no_signal(i == active_tab)
		bouton.gui_input.connect(func(event: InputEvent):
			if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT]:
				bouton.accept_event()
				_choose(posmod(i + (1 if event.keycode == KEY_RIGHT else -1), TABS.size())))
	return barre

## Liens d'organisation alignés à droite : composition, reprise, carnet de jeu, avant-match.
func _liens(parent: Control, droite: float, centre_y: float) -> void:
	var voir_match := MatchContext.match_available(app.model)
	var x := droite
	x -= _lien_entete(parent, x, centre_y, "Carnet de jeu", "folder", func(): app._navigate("Plan de jeu"), "PreparationOpenPlaybook") + 10.0
	if not voir_match and preload("res://ui/reprise_view.gd").relevant(app.model):
		x -= _lien_entete(parent, x, centre_y, "La reprise", "renew", func(): load("res://ui/reprise_dialog.gd").open(app), "PreparationReprise") + 10.0
	x -= _lien_entete(parent, x, centre_y, "Revoir la composition", "people", func(): app._navigate("Composition"), "PreparationComposition") + 10.0
	if voir_match:
		var large := R.largeur("Après-match", 21) + 66.0
		var aller := _bouton(parent, Rect2(x - large, centre_y - 24, large, 48), "Avant-match", match_context.open_match, "ivoire", "arrow", "PreparationGoMatch")
		aller.alignment = HORIZONTAL_ALIGNMENT_CENTER
		match_context.match_button = aller
		_verrou_match(aller)

## Le match n'est pas encore ouvert : cadenas et date d'ouverture en un mot (ui/ferme.gd), jamais la couleur seule.
func _verrou_match(bouton: Button) -> void:
	var live: Variant = app.model.get("live")
	if live is Dictionary and not live.is_empty(): return
	if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false): return
	var date := P.fixture_date(fixture)
	var raison := "S’ouvre le jour du match" + (" · " + date if not date.is_empty() else "")
	var jour := str(fixture.get("date", "")) if fixture.get("date") is String else ""
	Ferme.si(bouton, true, "Dès le %s/%s" % [jour.substr(8, 2), jour.substr(5, 2)] if jour.length() >= 10 and jour[4] == "-" and jour[7] == "-" else "pas_jour", raison)
	bouton.accessibility_name = "Aller au jour de match, verrouillé · " + raison

## En-tête des « Conseils détaillés » : titre, affiche en une ligne, liens et onglets à droite.
func _entete_conseils() -> void:
	var hero := Control.new()
	hero.name = "PreparationHero"
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hero)
	D.place(hero, Rect2(0, 0, 2248, 130))
	app.heading = D.text(hero, 0, 68, "PRÉPARATION", 58, Charte.IVOIRE, 800, _large_police("PRÉPARATION", Charte.TITRE_FICHE, 58) + 12.0)
	app.heading.add_theme_font_override("font", Charte.TITRE_FICHE)
	var x: float = app.heading.get_theme_font("font").get_string_size(app.heading.text, HORIZONTAL_ALIGNMENT_LEFT, -1, app.heading.get_theme_font_size("font_size")).x / C.density + 22.0
	D.text(hero, x, 66, "· CONSEILS DU STAFF", 36, Charte.DORE, 800, 620)
	var eux := _opponent()
	var pose := 0.0
	for i in 2:
		var club: Dictionary = app.model.club if i == 0 else eux
		if club.is_empty(): continue
		_crest(hero, club, Rect2(pose, 84, 34, 36))
		pose += 42.0
		var nom := G.club_name(club).to_upper()
		var large := minf(360.0, R.largeur(nom, 22) + 16.0)
		Link.name_link(app, hero, C.reach_rect(Rect2(pose - 4, 84, large, 36)), "club", str(int(club.get("id", -1))) if club.get("id") != null else "", nom, 22, Charte.IVOIRE, "PreparationContextClub" + ("Own" if i == 0 else "Opponent"))
		pose += large + 8.0
		if i == 0:
			D.text(hero, pose, 110, "—", 22, Charte.IVOIRE_2, 600, 30)
			pose += 34.0
	var morceaux := PackedStringArray()
	if not fixture.is_empty():
		for morceau: String in [_journee(), _position_courte(), P.fixture_date(fixture), P.fixture_venue(fixture, false)]:
			if not morceau.is_empty(): morceaux.append(morceau)
	# La ligne s'arrête avant les onglets : les derniers renseignements tombent plutôt que d'être coupés.
	var corps := maxi(C.plancher, C.px(20))
	var mesure := func(valeur: String) -> float: return C.BODY.get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x / C.density
	var limite := 2248.0 - (64.0 + ONGLETS[0][1] + ONGLETS[1][1] + ONGLETS[2][1] + 24.0) - 20.0
	while not morceaux.is_empty() and pose + mesure.call("·  " + " · ".join(morceaux)) + 14.0 > limite: morceaux.remove_at(morceaux.size() - 1)
	if not morceaux.is_empty():
		var suite := "·  " + " · ".join(morceaux)
		var large_suite: float = mesure.call(suite) + 12.0
		var details := D.text(hero, pose, 109, suite, 20, Charte.IVOIRE_2, 500, large_suite, HORIZONTAL_ALIGNMENT_LEFT, true)
		details.name = "PreparationFixtureVenue"
		pose += large_suite + 8.0
	for i in 2:
		var texte := _classement_court(app.model.club if i == 0 else eux).to_upper()
		if texte.is_empty() or pose + _largeur_pill(texte, "", 18) > limite: continue
		pose += _pill(hero, pose, 102, texte, NOUS if i == 0 else EUX, "", "PreparationRankUs" if i == 0 else "PreparationRankThem", 18) + 12.0
	_liens(hero, 2248.0, 28.0)
	var large_onglets := 64.0 + ONGLETS[0][1] + ONGLETS[1][1] + ONGLETS[2][1] + 24.0
	_barre_onglets(Rect2(2248.0 - large_onglets, 68, large_onglets, 54), 0.0, "conseils")


func _observe(node: Node) -> void:
	if node is BaseButton and node.focus_mode != Control.FOCUS_NONE and node != match_context.pause_button:
		node.focus_entered.connect(func():
			if focus_ready: state.focus[active_tab] = str(node.name))
	for child in node.get_children(): _observe(child)

func _restore() -> void:
	if not is_inside_tree(): return
	var tree := get_tree()
	await tree.process_frame
	if not is_inside_tree(): return
	await tree.process_frame
	if not is_inside_tree(): return
	for pair: Array in [["PreparationAttackScroll", "attack"], ["PreparationDefenseScroll", "defense"]]:
		var scroll := find_child(pair[0], true, false) as ScrollContainer
		if scroll != null: scroll.scroll_vertical = int(state.get(pair[1], 0))
	if app.body_scroll != null: app.body_scroll.scroll_vertical = int(state.outer[active_tab])
	focus_ready = true
	# Les repères sont une petite fenêtre : le focus reste dedans (sa croix le prend à l'ouverture).
	if active_tab == 0 and str(state.get("sub", "")) == "reperes": return
	var focus_id := str(state.focus[active_tab])
	if focus_id.is_empty(): return
	var previous := find_child(focus_id, true, false) as BaseButton
	if previous != null and previous.is_visible_in_tree():
		# Consigne grisée le temps que le moteur réponde (commande suivante, sauvegarde) : le focus l'attend
		# au lieu de retomber sur l'onglet, sauf si le joueur l'a posé ailleurs entre-temps.
		var frames := 0
		while previous.disabled and match_context != null and match_context._engine_busy() and frames < 240:
			await tree.process_frame
			frames += 1
			if not is_inside_tree() or not is_instance_valid(previous): return
			if get_viewport().gui_get_focus_owner() != null: return
		if previous.disabled: previous = find_child("PreparationTab" + TABS[active_tab], true, false) as BaseButton
		if previous != null: previous.grab_focus()

## ---- Onglet « Dossier adverse » ---------------------------------------------------------------------

## Construit le dossier (ou la sous-page demandée) et renvoie le bas de l'écran en unités du gabarit.
func _dossier() -> float:
	var sous := str(state.get("sub", ""))
	if sous == "conseils" and not reports.is_empty():
		return HAUT_CONSEILS + _sous_conseils(_section("PreparationDossier", HAUT_CONSEILS))
	if sous == "reprise":
		RepriseEcran.embed(app, _section("PreparationDossier", 0.0), 1230.0 + supplement)
		return 1230.0 + supplement
	var section := _section("PreparationDossier", HAUT)
	match sous:
		"conseils": return HAUT + _sous_conseils(section)
		"xv": return HAUT + _sous_xv(section)
		"adversaire": return HAUT + Rapport.construire(self, section)
	var opponent := _opponent()
	var suite_seule := false
	if reports.is_empty() and not Prochain.rencontre(app).is_empty() and not SeasonPreparation.is_japan(app.model.meta):
		if opponent.is_empty():
			_match_loin(section)
			if sous == "reperes": _fenetre_reperes()
			return HAUT + 1006.0 + supplement
		# Adversaire connu, pas de dossier du staff (amical) : le bandeau porte déjà l'affiche ; ici les amicaux de la reprise,
		# puis la suite du calendrier à droite (sur toute la colonne quand leur XV n'a aucun absent à montrer).
		if Amicaux.est(fixture) and not Prochain.amicaux(app).is_empty(): _amicaux(section, Rect2(0, 0, 1514, 440), 2, "PreparationUnknownOpponent")
		else: _affiche_attente(section, Rect2(0, 0, 1514, 440), fixture)
		_a_faire(section, Rect2(1532, 0, 716, 232))
		suite_seule = _xv_adverse(int(opponent.get("id", -1))).get("absents", []).is_empty() and not Prochain.suite(app, fixture, 1).is_empty()
		if not suite_seule: _suite(section, Rect2(1532, 246, 716, 194), fixture, 2)
	elif reports.is_empty():
		var vide := _carte(section, Rect2(0, 0, 1514, 440), "PreparationUnknownOpponent")
		if not opponent.is_empty():
			_crest(vide, opponent, Rect2(40, 60, 150, 156))
			# Nom cliquable : fiche du club adverse.
			Link.name_link(app, vide, C.reach_rect(Rect2(222, 80, 1250, 60)), "club", str(int(opponent.get("id", -1))) if opponent.get("id") != null else "", G.club_name(opponent), 48, Charte.IVOIRE, "PreparationKnownOpponent")
		var champ_preparing := fixture.is_empty() and SeasonPreparation.is_champ(app.model.meta) and not SeasonPreparation.data(app.model.meta).is_empty()
		var message := CHAMP_DOSSIER_PENDING if champ_preparing else "Aucun dossier disponible pour cette rencontre."
		if Amicaux.est(fixture): message = str(fixture.get("label", "Amical"))
		_pill(vide, 40 if opponent.is_empty() else 226, 184, message, R.BLEU, "info", "PreparationUnknownState", 21)
		_lien_entete(vide, 340, 396, "Voir le calendrier", "calendar", func(): app._navigate("Calendrier"), "PreparationOpenCalendar", 22, true)
		_a_faire(section, Rect2(1532, 0, 716, 232))
	else:
		_rapport(section, Rect2(0, 0, 1514, 440))
		_a_faire(section, Rect2(1532, 0, 716, 232))
		_forme(section, Rect2(1532, 246, 716, 194))
	# La barre « Qui mène le match ? » prend le bas de la page : le XV et la colonne se resserrent d'autant. Trop
	# d'absents pour la colonne raccourcie (720p) : elle garde sa hauteur et la barre s'arrête sous le XV, rien n'est retiré.
	var pleine := 552.0 + supplement
	var bande := pleine - (BarreQuiMene.HAUTEUR + 14.0 if _qui_mene_visible() else 0.0)
	var colonne := bande
	var large_barre := 2248.0
	if bande < pleine and not opponent.is_empty():
		var absents: int = _xv_adverse(int(opponent.get("id", -1))).get("absents", []).size()
		if not _plan_colonne(mini(3, reports.get("threats", []).size()), absents, bande).tient:
			colonne = pleine
			large_barre = 1514.0
	if not opponent.is_empty():
		_xv_bande(section, Rect2(0, 454, 1514, bande), opponent)
		if suite_seule: _suite(section, Rect2(1532, 246, 716, 208.0 + colonne), fixture, 6)
		else: _surveiller(section, Rect2(1532, 454, 716, colonne))
	_qui_mene(section, large_barre)
	if sous == "reperes": _fenetre_reperes()
	return HAUT + 1006.0 + supplement

## Match encore loin (avant-saison, trêve) : grande affiche et compte à rebours, à faire, suite du calendrier, puis les amicaux
## de la reprise à arrêter ou à venir ; sans amical, les rencontres suivantes prennent leur place.
func _match_loin(section: Control) -> void:
	var rencontre := Prochain.rencontre(app)
	_affiche_attente(section, Rect2(0, 0, 1514, 540), rencontre)
	_a_faire(section, Rect2(1532, 0, 716, 232))
	var bas := Rect2(0, 554, 2248, 1006.0 + supplement - 554.0)
	var joues := Prochain.joues(app, 3)
	if joues.is_empty(): _suite(section, Rect2(1532, 246, 716, 294), rencontre, 3)
	else: _suite(section, Rect2(1532, 246, 716, 294), {}, 0, "Derniers matchs", joues)
	if not Prochain.amicaux(app).is_empty():
		_amicaux(section, bas, 4, "PreparationAmicaux")
		return
	# Trêve : les rencontres suivantes en grandes cartes (après celles de droite avant tout match joué).
	var liste := Prochain.suite(app, rencontre, 4 if not joues.is_empty() else 7).slice(0 if not joues.is_empty() else 3)
	if liste.is_empty(): return
	var panneau := _carte(section, bas, "PreparationEnsuite")
	_intitule(panneau, 24, 50, "La suite" if not joues.is_empty() else "Ensuite")
	Prochain.cartes_suite(app, panneau, Rect2(20, 80, 2208, bas.size.y - 100), liste)

## Amicaux de la reprise en cartes ; tant que le programme n'est pas arrêté, le bouton doré mène à « La reprise ».
func _amicaux(section: Control, rectangle: Rect2, par_ligne: int, id: String) -> void:
	var panneau := _carte(section, rectangle, id)
	_intitule(panneau, 24, 50, "Amicaux de la reprise")
	var ouvrir := func(): load("res://ui/reprise_dialog.gd").open(app)
	if Prochain.a_arreter(app):
		_bouton_or(panneau, Rect2(rectangle.size.x - 400, 12, 380, 54), "Choisir les amicaux", ouvrir, "PreparationChoisirAmicaux", false, 24)
	else: _lien_entete(panneau, rectangle.size.x - 12, 38, "Voir le calendrier", "calendar", func(): app._navigate("Calendrier"), "PreparationAmicauxCalendrier", 21, true)
	Prochain.cartes_amicaux(app, panneau, Rect2(20, 80, rectangle.size.x - 40, rectangle.size.y - 100), ouvrir, par_ligne)

## Affiche du prochain match, l'état du dossier et le lien vers le calendrier en pied.
func _affiche_attente(section: Control, rectangle: Rect2, rencontre: Dictionary) -> void:
	var carte := Prochain.affiche(app, section, rectangle, rencontre, "PreparationUnknownOpponent", "PreparationKnownOpponent")
	var pied := rectangle.size.y - 34.0
	if not Amicaux.est(rencontre):
		var voile := D.rect(carte, Rect2(24, pied - 16, _largeur_pill("Dossier adverse la semaine du match", "clock", 19), 32), Color(Charte.NUIT, .8), 8)
		Charte.sans_ombre(voile.get_theme_stylebox("panel"))
		_pill(carte, 24, pied, "Dossier adverse la semaine du match", R.BLEU, "clock", "PreparationUnknownState", 19)
	_lien_entete(carte, rectangle.size.x - 12, pied, "Voir le calendrier", "calendar", func(): app._navigate("Calendrier"), "PreparationOpenCalendar", 21, true)

## « La suite » : les rencontres officielles qui viennent après l'affiche (ou la liste donnée, sous son titre).
func _suite(section: Control, rectangle: Rect2, rencontre: Dictionary, nombre: int, titre: String = "La suite", donnees: Array = []) -> void:
	var liste := donnees if not donnees.is_empty() else Prochain.suite(app, rencontre, nombre)
	if liste.is_empty(): return
	var panneau := _carte(section, rectangle, "PreparationSuite")
	_intitule(panneau, 24, 42, titre, 28)
	Prochain.lignes_suite(app, panneau, Rect2(14, 56, rectangle.size.x - 28, rectangle.size.y - 68), liste)

## ---- Onglet « Consignes » ----------------------------------------------------------------------------

## Une tuile à schéma de terrain par intention (preparation_consignes.gd).
func _consignes() -> void:
	Consignes.consignes(self)
	if _qui_mene_visible(): _qui_mene(_section("PreparationQuiMene", HAUT))

## « Consignes de match » (consignes_brassard.gd) à la place des intentions, et retour.
func montrer_consignes_match(ouvrir: bool) -> void:
	state["match"] = ouvrir
	state.focus[1] = "ConsignesMatchRetour" if ouvrir else "PreparationConsignesMatch"
	app._render()

## Une rencontre à venir, pas encore commencée.
func _qui_mene_visible() -> bool:
	if Amicaux.est(fixture) and not Amicaux.est(app.model.get("next")): return false  # le choix se fait le jour venu
	return not fixture.is_empty() and app._live().is_empty()

## Au même endroit sur le dossier et sur les consignes : en bas de la page.
func _qui_mene(section: Control, largeur: float = 2248.0) -> void:
	if not _qui_mene_visible(): return
	var barre := BarreQuiMene.creer(app, fixture, Callable(), BarreQuiMene.lien_reglages(app) if largeur >= 2248.0 else null)
	# Barre raccourcie (sans lien à droite) : la marge de droite rend sa place à la date.
	if largeur < 2248.0: (barre.find_child("QuiMeneDroite", true, false) as Control).size_flags_horizontal = Control.SIZE_FILL
	section.add_child(barre)
	D.place(barre, Rect2(0, 1006.0 + supplement - BarreQuiMene.HAUTEUR, largeur, BarreQuiMene.HAUTEUR))
