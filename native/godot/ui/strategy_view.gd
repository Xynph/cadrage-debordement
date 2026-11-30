extends RefCounted
## Club › Direction (« Les moyens de tes ambitions »), choix de Léo du 21/11/2026 sur la revue visuelle n° 2 :
## Finances = règle à trois crans pour la relève + tuiles des partenaires avec mini-histogramme semaine / avance /
## victoire ; Projet sportif = plan des dirigeants sur 5 saisons en tableau + tuiles d'offre des projets ; Supporters =
## les tribunes (anneau de l'humeur unique des supporters, une ligne par groupe ; supporters_camembert.gd, option B de
## Léo du 23/11/2026), billetterie (affluence prévue, abonnés, effet de l'humeur sur le public, prix) puis tuiles des
## actions, appliquées au clic. Explications derrière un « i » ; chaque chiffre ou jauge ouvre son écran ou une petite
## fenêtre visuelle ; chaque tuile agit comme sa pilule.
## Ossature de la charte (30/11/2026) : titre Anton « STRATÉGIE », trois onglets en pilules (actif = aplat crème), panneaux
## rayon 18 sans bordure avec ombre ; plus de carnet papier ni de rhabillage à l'exécution. Décisions en CLIC DIRECT
## (accord de Léo via le directeur, 30/11) : le coût est lisible dans la tuile avant le clic, aucun bloc Confirmer / Annuler.
const Copy = preload("res://ui/management_copy.gd")
const Champs = preload("res://ui/immersive08/champs_charte.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const Tuile = preload("res://ui/tuile_choix.gd")
const LienZone = preload("res://ui/lien_zone.gd")
const Visuel = preload("res://ui/strategy_visuals.gd")
const JaugeAnneau = preload("res://ui/jauge_anneau.gd")
const Supporters = preload("res://ui/supporters_camembert.gd")
const Billetterie = preload("res://ui/billetterie_vue.gd")

const PRIX := {"accessible":"Accessible", "equilibree":"Équilibrée", "premium":"Premium"}
const STATUTS := {"pending":["À suivre", "clock", Charte.GRIS_VERT], "met":["Atteint", "check", Charte.V], "missed":["Manqué", "warning", Charte.D], "unverified":["Non vérifiable", "info", Charte.GRIS_VERT]}

## Clic direct : la commande part tout de suite. `engage` : décision d'argent, le moteur la reçoit déjà acceptée
## (le coût était affiché dans la tuile ou la pilule avant le clic).
static func _appliquer(app: Control, command: String, payload: Dictionary, engage: bool = false) -> void:
	var values := payload.duplicate(true)
	values.context = app.model.clubLife.clubStrategy.context.duplicate(true)
	if engage: values.confirmed = true
	app._command(command, values)

## Ancien envoi avec confirmation en place : gardé tel quel pour Club > Installations (club_histoire.gd, « Examiner le
## devis »), qui n'est pas l'écran Stratégie. Stratégie n'appelle plus que `_appliquer`.
static func _send(app: Control, command: String, payload: Dictionary, confirmation: String = "") -> void:
	if confirmation.is_empty():
		_appliquer(app, command, payload)
		return
	var values := payload.duplicate(true)
	values.context = app.model.clubLife.clubStrategy.context.duplicate(true)
	values.confirmed = true
	app.confirm_decision(command, values, "Engager le club", confirmation, func(): app._command(command, values))

## Panneau de la charte : PANNEAU, rayon 18, sans bordure, ombre 4 px ; renvoie la colonne de contenu.
static func _panneau(parent: Node) -> VBoxContainer:
	var cadre := PanelContainer.new()
	C.fill(cadre)
	cadre.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 22))
	parent.add_child(cadre)
	var colonne := C.v(14)
	cadre.add_child(colonne)
	return colonne

## Jauge de la charte : légende, chiffre, rail PANNEAU_3 et remplissage en pilule.
static func _jauge(parent: Node, caption: String, value: float, maximum: float, color: Color) -> Control:
	var bloc := C.v(6)
	C.fill(bloc)
	parent.add_child(bloc)
	var ligne := C.h(10)
	bloc.add_child(ligne)
	ligne.add_child(C.fill(C.label(caption.to_upper(), 17, Charte.IVOIRE_2, true, 600)))
	ligne.add_child(C.label("%s / %s" % [G.n(value), G.n(maximum)], 22, color, true, 700))
	var barre := ProgressBar.new()
	barre.show_percentage = false
	barre.max_value = maxf(1, maximum)
	barre.value = value
	barre.custom_minimum_size.y = C.px(12)
	barre.add_theme_stylebox_override("background", Charte.sans_ombre(C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)))
	barre.add_theme_stylebox_override("fill", Charte.sans_ombre(C.box(color, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)))
	bloc.add_child(barre)
	return bloc

## Chiffre clé (gros chiffre, légende) ; `open` : ce qu'ouvre un clic (écran ou petite fenêtre), sinon apparence neutre.
static func _amount(parent: Container, label: String, value: String, color: Color = Charte.IVOIRE, name: String = "", destination: String = "", open: Callable = Callable()) -> VBoxContainer:
	var column := C.v(2)
	C.fill(column)
	parent.add_child(column)
	column.add_child(C.label(value, 40, color, true, 700))
	column.add_child(C.label(label, 17, Charte.IVOIRE_2, true, 600))
	if open.is_valid(): LienZone.relier(column, name, destination, open)
	return column

static func _go(app: Control, route: String) -> Callable:
	return func(): app._navigate(route)

## Pilule d'une décision du club (charte : contour, texte crème). Grisée : la raison connue passe en info-bulle.
static func _choice(app: Control, command: String, payload: Dictionary, blocked: bool, engage: bool = false, text: String = "Choisir", reason: String = "") -> Button:
	var name := command + "_" + str(payload.get("key", payload.get("kind", payload.get("amount", "action"))))
	return Tuile.pilule(text, name, not blocked, reason, func(): _appliquer(app, command, payload, engage))

## Pastille « Trésorerie insuffisante » : ouvre l'écran Finances.
static func _short(app: Control, name: String) -> Control:
	return LienZone.relier(Tuile.pastille("Trésorerie insuffisante", Visuel.ORANGE, "warning"), name, "Finances", _go(app, "Finances"))

## Choix exclusif (cap du club, politique de prix) : pilule de la charte, le choix courant en aplat crème avec une coche.
static func _toggle(text: String, callback: Callable, chosen: bool) -> Button:
	var button := C.button(text, callback)
	button.set_meta("style_charte", true)
	if chosen:
		for state in ["normal", "hover", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state, C.box(Charte.IVOIRE, Color.TRANSPARENT, Charte.RAYON_PILULE, 18))
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(key, Charte.PANNEAU)
		button.icon = Visuel.picto_texture("check", Charte.PANNEAU)
		button.add_theme_constant_override("icon_max_width", C.px(24))
	return button

const ONGLETS := ["Finances", "Projet sportif", "Supporters"]

## Page d'un onglet : défilement vertical, marge pour l'ombre des panneaux ; seule la page de l'onglet actif est visible.
static func _tab(pages: Control, name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	C.fill(scroll, true)
	pages.add_child(scroll)
	var marge := MarginContainer.new()
	C.fill(marge)
	for cote in ["left", "right", "top", "bottom"]: marge.add_theme_constant_override("margin_" + cote, C.px(8))
	scroll.add_child(marge)
	var page := C.v(22)
	C.fill(page)
	marge.add_child(page)
	return page

## Onglet en pilule (même style que le Recrutement) : actif = aplat crème, texte PANNEAU ; jamais doré.
static func _style_onglet(bouton: Button, choisi: bool) -> void:
	bouton.add_theme_font_override("font", Charte.TITRE_GRAS if choisi else Charte.TITRE)
	bouton.add_theme_font_size_override("font_size", maxi(12, C.px(21)))
	var fonds := {"normal": Charte.IVOIRE if choisi else Color.TRANSPARENT, "hover": Charte.IVOIRE if choisi else Charte.PANNEAU_2,
		"pressed": Charte.IVOIRE if choisi else Charte.PANNEAU_3, "hover_pressed": Charte.IVOIRE if choisi else Charte.PANNEAU_3}
	for etat: String in fonds:
		var style := Charte.sans_ombre(C.box(fonds[etat], Color.TRANSPARENT if choisi else Charte.FILET, Charte.RAYON_PILULE, 22))
		style.content_margin_top = C.px(8)
		style.content_margin_bottom = C.px(8)
		bouton.add_theme_stylebox_override(etat, style)
	var focus := Charte.sans_ombre(C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 22))
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	for cle in ["font_color", "font_focus_color"]: bouton.add_theme_color_override(cle, Charte.PANNEAU if choisi else Charte.IVOIRE_2)
	for cle in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: bouton.add_theme_color_override(cle, Charte.PANNEAU if choisi else Charte.IVOIRE)
	bouton.button_pressed = choisi

## Affiche la page `index` (0 Finances, 1 Projet sportif, 2 Supporters) et retient l'onglet pour le prochain rendu.
static func montrer(app: Control, page: Control, index: int) -> void:
	app.management_ui.immersive08_strategy_tab = index
	var pages := page.find_child("StrategyPages", true, false)
	for i in ONGLETS.size():
		var onglet := page.find_child("StrategyTab_%d" % i, true, false) as Button
		if onglet != null: _style_onglet(onglet, i == index)
		if pages != null and i < pages.get_child_count(): (pages.get_child(i) as Control).visible = i == index

static func build(app: Control) -> Control:
	var page := C.v(18)
	page.name = "CarnetStrategie"
	C.fill(page, true)
	var data: Dictionary = app.model.get("clubLife", {}).get("clubStrategy", {})
	var entete := C.h(16)
	page.add_child(entete)
	var titre := C.label("STRATÉGIE", 44, Charte.IVOIRE, true, 700)
	titre.name = "StrategieTitre"
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	entete.add_child(C.fill(titre))
	if data.is_empty():
		entete.add_child(Tuile.pastille("Carrière fermée", Charte.GRIS_VERT, "info"))
		return page
	# Trésorerie en pastille (pièces + chiffre, couleur gain / perte) : un clic ouvre les Finances.
	var cash: float = float(data.finance.cash)
	var tresorerie := Tuile.pastille(G.euros(cash), Charte.GAIN if cash >= 0 else Charte.PERTE, "money")
	entete.add_child(LienZone.relier(tresorerie, "ClubDirectionFinance", "Finances", _go(app, "Finances")))
	var onglets := C.h(10)
	onglets.name = "StrategyTabs"
	page.add_child(onglets)
	var pages := VBoxContainer.new()
	pages.name = "StrategyPages"
	C.fill(pages, true)
	pages.custom_minimum_size.y = C.px(380)
	page.add_child(pages)
	var actuel := clampi(int(app.management_ui.get("immersive08_strategy_tab", 1)), 0, ONGLETS.size() - 1)
	for i in ONGLETS.size():
		var bouton := Button.new()
		bouton.name = "StrategyTab_%d" % i
		bouton.text = ONGLETS[i]
		bouton.toggle_mode = true
		bouton.focus_mode = Control.FOCUS_ALL
		bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bouton.custom_minimum_size.y = maxf(28.0, float(C.px(48)))
		bouton.set_meta("style_charte", true)
		bouton.set_meta("immersive_style_applied", true)
		bouton.pressed.connect(func(): montrer(app, page, i))
		onglets.add_child(bouton)
	var finance := _tab(pages, "Finances")
	var board := _tab(pages, "Projet sportif")
	var fans := _tab(pages, "Supporters")
	var locked: bool = not bool(data.available) or app.waiting
	_finance(app, finance, data, locked)
	_board(app, board, data, locked)
	_fans(app, fans, data, locked)
	montrer(app, page, actuel)
	return page

static func _finance(app: Control, page: Container, data: Dictionary, locked: bool) -> void:
	var f: Dictionary = data.finance
	var card := _panneau(page)
	var amounts := C.h(20)
	card.add_child(amounts)
	_amount(amounts, "TRÉSORERIE DISPONIBLE", G.euros(f.cash), Charte.GAIN if f.cash >= 0 else Charte.PERTE, "DirectionLien_Tresorerie", "Finances", _go(app, "Finances"))
	_amount(amounts, "SALAIRES "+G.salary_period(true).to_upper(), G.salary_amount(f.weeklyWages), Charte.IVOIRE, "DirectionLien_Salaires", "Finances", _go(app, "Finances"))
	_amount(amounts, "PROJECTION DES ENGAGEMENTS", G.euros(f.baseForecast), Charte.MORAL, "DirectionLien_Projection", "Finances", _go(app, "Finances"))
	_amount(amounts, "SEMAINES RESTANTES", "%d / %d" % [f.remainingWeeks, f.weeksPerSeason], Charte.IVOIRE, "DirectionLien_Semaines", "Calendrier", _go(app, "Calendrier"))
	amounts.add_child(Tuile.info(Copy.notice("strategy", f.notice)))
	if not f.facility is Dictionary:
		card.add_child(Tuile.pastille("Installations · aucun devis", Charte.GRIS_VERT, "settings"))
	var columns := C.h(16)
	page.add_child(columns)
	var investments := C.v(14)
	C.fill(investments)
	columns.add_child(investments)
	var partners := C.v(14)
	C.fill(partners)
	columns.add_child(partners)
	var trained: bool = app.model.meta.trained
	var academy := _panneau(investments)
	academy.add_child(Tuile.titre_bloc("Financer la relève", "L’engagement est prélevé à la séance ; il développe les Espoirs."))
	var notches: Array = []
	var pills: Array = []
	for amount in [0, 4000, 12000]:
		var current: bool = f.academyInvestment == amount
		notches.append({"valeur":amount, "actuel":current})
		pills.append(_choice(app, "club_academy_investment", {"amount":amount}, locked or trained or current, true, "%s / semaine" % G.euros(amount), "Montant actuel" if current else ""))
	var ruler := Visuel.Regle.new(notches, pills)
	ruler.name = "StrategieRegleReleve"
	academy.add_child(ruler)
	_amount(academy, "DÉJÀ INVESTI CETTE SAISON", G.euros(f.academySpent), Charte.IVOIRE, "DirectionLien_Releve", "Formation", _go(app, "Formation"))
	if f.facility is Dictionary:
		var q: Dictionary = f.facility
		var facility := _panneau(investments)
		var blocked: bool = locked or trained or q.used or not q.affordable
		var reason := "Une amélioration par saison" if q.used else "Trésorerie insuffisante" if not q.affordable else ""
		var row := C.h(12)
		facility.add_child(row)
		var tile := Visuel.tuile_offre(row, "settings", "Installations", G.euros(q.cost), "niveau %d / 10" % q.level, _choice(app, "club_facility_upgrade", {"cost":q.cost,"level":q.level}, blocked, true, "Choisir", reason), _short(app, "DirectionLien_InstallationsTresorerie") if not q.affordable and not q.used else null, null, "Entretien du prochain niveau indiqué au devis. Une amélioration par saison.")
		# Grille de trois places comme les partenaires (colonnes de même largeur) : la tuile prend la place du milieu,
		# même largeur que les tuiles d'en face, jamais étirée seule sur toute la colonne.
		for side in [0, 2]:
			var slot := Control.new()
			slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(slot)
			row.move_child(slot, side)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sponsors := _panneau(partners)
	sponsors.add_child(Tuile.titre_bloc("Choisir son partenaire", "Une signature par saison, avant la cinquième journée."))
	var best := {"weekly":1.0, "signing":1.0, "win":1.0}
	for offer: Dictionary in data.sponsors:
		for key in best: best[key] = maxf(best[key], float(offer[key]))
	var cards := C.h(12)
	sponsors.add_child(cards)
	for offer: Dictionary in data.sponsors:
		var chart := Visuel.Histogramme.new([
			{"valeur":offer.weekly, "maximum":best.weekly, "montant":G.euros(offer.weekly), "critere":"semaine"},
			{"valeur":offer.signing, "maximum":best.signing, "montant":G.euros(offer.signing), "critere":"avance"},
			{"valeur":offer.win, "maximum":best.win, "montant":G.euros(offer.win), "critere":"victoire"}])
		Visuel.tuile_offre(cards, "poignee", offer.label, G.euros(offer.weekly), "par semaine", _choice(app, "club_sponsor_sign", {"key":offer.id}, locked or not offer.available, true, "Choisir", "Partenaire signé" if offer.selected else ""), Tuile.pastille("Signé", Charte.V, "check") if offer.selected else null, chart)

static func _goal_label(goal: Dictionary) -> String:
	var target := G.n(goal.target)
	match str(goal.type):
		"wins": target = "Victoires ≥ " + target
		"points": target = "Points ≥ " + target
		"rank": target = "Classement ≤ " + target
		"cash": target = "Trésorerie ≥ " + G.euros(goal.target)
		_: target = str(goal.type) + " · " + target
	return "%s · S%d" % [target, int(goal.deadline)]

static func _board(app: Control, page: Container, data: Dictionary, locked: bool) -> void:
	var b: Dictionary = data.board
	var card := _panneau(page)
	card.add_child(Tuile.titre_bloc("Donner un cap", "Une priorité claire pour arbitrer les décisions.\n\n" + Copy.notice("strategy", b.notice)))
	var row := C.h(10)
	card.add_child(row)
	for key: String in ["performance", "stabilite", "finances", "effectif"]:
		var names := {"performance":"Résultats", "stabilite":"Stabilité", "finances":"Finances", "effectif":"Effectif"}
		var button := _toggle(names[key], func(): _appliquer(app, "club_board_priority", {"key":key}), b.priority == key)
		button.name = "BoardPriority_" + key
		button.disabled = locked
		row.add_child(button)
	var health := C.h(18)
	card.add_child(health)
	_amount(health, "JOUEURS DISPONIBLES", G.n(b.readiness.available), Charte.IVOIRE, "DirectionLien_Disponibles", "Effectif", _go(app, "Effectif"))
	_amount(health, "CONDITION SATISFAISANTE", "%d %%" % b.readiness.coverage, Charte.IVOIRE, "DirectionLien_Condition", "Effectif", _go(app, "Effectif"))
	_amount(health, "ORGANISATION", "%d / 100" % b.organizationScore, Charte.REPOS, "DirectionLien_Organisation", "Organisation du club", func(): _organisation(app, b))
	_jauge(card, "Disponibilité du groupe", float(b.readiness.coverage), 100, Charte.CONDITION)
	LienZone.relier(card.get_child(card.get_child_count() - 1), "DirectionLien_Jauge", "Effectif", _go(app, "Effectif"))
	var projects := _panneau(page)
	projects.add_child(Tuile.titre_bloc("Structurer le club", "Projets d’organisation, sans bonus de match automatique."))
	var cards := C.h(12)
	projects.add_child(cards)
	for project: Dictionary in b.projectOptions:
		var short: bool = data.finance.cash < project.cost
		var state: Control = Tuile.pastille("Engagé", Charte.V, "check") if project.used else _short(app, "DirectionLien_Projet_" + str(project.id)) if short else null
		Visuel.tuile_offre(cards, {"video":"video", "medical":"croix", "logistique":"camion"}.get(project.id, "settings"), project.label, G.euros(project.cost), "paiement unique", _choice(app, "club_board_project", {"kind":project.id}, locked or project.used or short, true, "Choisir", "Déjà engagé" if project.used else "Trésorerie insuffisante" if short else ""), state)
	var objectives := _panneau(page)
	var empty := "Fixe un premier jalon. Les objectifs servent au suivi du projet ; la confiance du président dépend du bilan du club."
	var plan: Array = b.get("plan", [])
	if plan.is_empty(): objectives.add_child(Tuile.titre_bloc("Les rendez-vous du conseil", "Objectifs suivis depuis les résultats de ta carrière." + ("\n\n" + empty if b.objectives.is_empty() else "")))
	else:
		objectives.add_child(Tuile.titre_bloc("Plan sur 5 ans", "Saison en cours : jalons du conseil. Saisons suivantes : projection vers l’objectif du club."))
		Supporters.plan_cinq_ans(app, objectives, plan)
		# Plan des dirigeants en tête de l'onglet (planche FM27 n° 15).
		var racine: Node = objectives
		while racine.get_parent() != page: racine = racine.get_parent()
		page.move_child(racine, 0)
	for goal: Dictionary in ([] if not plan.is_empty() else b.objectives):
		var line := C.h(12)
		objectives.add_child(line)
		var text := C.label(_goal_label(goal), 22, Charte.IVOIRE, true, 600)
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(text)
		var status: Array = STATUTS.get(str(goal.status), [str(goal.status), "info", Charte.GRIS_VERT])
		line.add_child(Tuile.pastille(status[0], status[2], status[1]))
		Tuile.proteger(line)
	var goal_row := C.h(10)
	objectives.add_child(goal_row)
	var kind := OptionButton.new()
	for label in ["Victoires", "Points", "Place au classement", "Trésorerie"]: kind.add_item(label)
	Champs.liste(kind)
	goal_row.add_child(kind)
	var target := SpinBox.new()
	target.min_value = 0
	target.max_value = 1000000000
	target.value = 10
	target.custom_minimum_size.x = C.px(190)
	Champs.champ(target.get_line_edit())
	goal_row.add_child(target)
	var deadline := SpinBox.new()
	deadline.min_value = minf(float(data.context.week + 1), float(data.finance.weeksPerSeason))
	deadline.max_value = data.finance.weeksPerSeason
	deadline.value = data.finance.weeksPerSeason
	deadline.prefix = "Sem. "
	deadline.custom_minimum_size.x = C.px(170)
	Champs.champ(deadline.get_line_edit())
	goal_row.add_child(deadline)
	var season_over: bool = data.context.week >= data.finance.weeksPerSeason
	var add := Tuile.pilule("Fixer le jalon", "BoardObjectiveAdd", not (locked or season_over), "Saison terminée" if season_over else "", func(): _appliquer(app, "club_board_objective", {"type":["wins","points","rank","cash"][kind.selected],"target":target.value,"deadline":int(deadline.value)}))
	goal_row.add_child(add)

static func _fans(app: Control, page: Container, data: Dictionary, locked: bool) -> void:
	var f: Dictionary = data.fans
	var profil: Dictionary = f.get("supporters", {})
	if not profil.is_empty(): Supporters.tribunes(app, page, profil, func(): _public(app, f))
	_photo(page, app.model.club, "Le territoire", "Une ville derrière toi", C.px(190))
	var card := _panneau(page)
	card.name = "SupportersBilletterie"
	var open := func(): _public(app, f)
	# Billetterie réelle (choix de Léo du 23/11/2026) : stade rempli, trois prix au curseur, responsable de la billetterie
	# (billetterie_vue.gd) ; estimations ≈ seulement. Sans budget de saison : l'ancienne politique de prix.
	if f.has("ticketing"):
		card.add_child(Tuile.titre_bloc("Billetterie"))
		Billetterie.construire(card, f, locked, func(commande: String, donnees: Dictionary): _appliquer(app, commande, donnees), open)
	else:
		card.add_child(Tuile.titre_bloc("Billetterie", "L’humeur des supporters fait varier le public de chaque match à domicile.

" + Copy.notice("strategy", f.notice)))
		# Trois cellules de même largeur sur toute la carte, contenu centré : espacement régulier, milieux alignés.
		var metrics := C.h(0)
		card.add_child(metrics)
		var cell := func() -> CenterContainer:
			var box := CenterContainer.new()
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.size_flags_stretch_ratio = 1.0
			metrics.add_child(box)
			Tuile.proteger(box)
			return box
		LienZone.relier(Visuel.chiffre_picto(cell.call(), "people", G.n(f.expectedAttendance), "AFFLUENCE PRÉVUE"), "DirectionLien_Affluence", "Le public", open)
		LienZone.relier(Visuel.chiffre_picto(cell.call(), "heart", _pourcent(int(f.get("humeurPublic", 0))), "PUBLIC · HUMEUR"), "DirectionLien_Humeur", "Le public", open)
		LienZone.relier(Visuel.chiffre_picto(cell.call(), "star", G.n(f.subscribers), "ABONNÉS"), "DirectionLien_Abonnes", "Le public", open)
		var price_row := C.h(10)
		card.add_child(price_row)
		for price: Dictionary in f.prices:
			var button := _toggle("%s · %s" % [PRIX.get(price.id, str(price.id).capitalize()), G.euros(price.price)], func(): _appliquer(app, "club_fans_price", {"key":price.id}), f.policy == price.id)
			button.name = "FansPrice_" + str(price.id)
			button.disabled = locked
			price_row.add_child(button)
	for category: Dictionary in [{"title":"Faire venir","key":"campaigns","command":"club_fans_campaign","icon":"people"},{"title":"Tisser des liens","key":"community","command":"club_fans_community","icon":"heart"},{"title":"Accueillir au stade","key":"services","command":"club_fans_service","icon":"home"}]:
		var actions := _panneau(page)
		actions.add_child(Tuile.titre_bloc(category.title, "Dépenses prévues, sans nouvelle recette automatique."))
		var cards := C.h(12)
		actions.add_child(cards)
		for option: Dictionary in f[category.key]:
			var short: bool = data.finance.cash < option.cost
			var state: Control = Tuile.pastille("Déjà engagé", Charte.V, "check") if option.used else _short(app, "DirectionLien_%s_%s" % [category.key, option.id]) if short else null
			# Clic = appliqué (règle de Léo du 23/11/2026) : ni confirmation ni bouton Valider.
			Visuel.tuile_offre(cards, category.icon, option.label, G.euros(option.cost), "", _choice(app, category.command, {"key":option.id, "confirmed":true}, locked or option.used or short, true, "Choisir", "Déjà engagé" if option.used else "Trésorerie insuffisante" if short else ""), state)

## Photo d'ambiance du territoire (même contenu que l'ancienne note papier ; surtitre crème 2, jamais doré, tailles
## passées par C.px). Le contenu de ce bloc (retrait ou tuile cliquable) reste à trancher (S8).
static func _photo(page: Container, club: Dictionary, title: String, subtitle: String, height: int) -> void:
	var photo := G.club_picture(club, "city")
	photo.custom_minimum_size.y = height
	page.add_child(photo)
	var content: VBoxContainer = photo.get_meta("content")
	content.add_theme_constant_override("separation", C.px(4))
	for edge in ["left", "right", "top", "bottom"]: content.get_parent().add_theme_constant_override("margin_" + edge, C.px(14))
	content.add_child(C.label(title.to_upper(), 17, Charte.IVOIRE_2, true, 700))
	var vide := Control.new()
	C.fill(vide, true)
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(vide)
	content.add_child(C.label(subtitle, 30, Charte.IVOIRE, true, 700))

## Saison lisible d'une entrée d'historique (saison, sinon semaine).
static func _when(entry: Dictionary) -> String:
	if entry.has("season"): return G.season_label(entry.season)
	return "S%d" % int(entry.get("week", 0))

## Effet en pour cent, signé (« +6 % », « −4 % », « = »).
static func _pourcent(valeur: int) -> String:
	if valeur > 0: return "+%d %%" % valeur
	if valeur < 0: return "−%d %%" % absi(valeur)
	return "="

## Petite fenêtre « Le public » : humeur des supporters (la seule, celle des tribunes) et son effet sur le public,
## affluence et capacité, demande, billet, recette prévue, abonnés, et l'évolution des saisons passées.
static func _public(app: Control, f: Dictionary) -> void:
	var humeur: Variant = f.get("humeur")
	var ton: Array = Supporters.reaction(humeur)
	var ring := JaugeAnneau.new(float(humeur) if humeur != null else 0.0, "Humeur", ton[1], 100.0, "heart")
	ring.name = "PublicHumeur"
	var capacity: Variant = f.get("capacity")
	var estime := f.has("ticketing")
	var first: Array = [ring, Visuel.tuile_chiffre("heart", _pourcent(int(f.get("humeurPublic", 0))), "Public · humeur"), Visuel.tuile_chiffre("people", ("≈ " if estime else "") + G.n(f.expectedAttendance) + ("" if capacity == null else " / " + G.n(capacity)), ("Affluence estimée" if estime else "Affluence prévue") + ("" if capacity == null else " / places"))]
	if f.has("demand"): first.append(Visuel.tuile_chiffre("target", "%d %%" % int(f.demand), "Demande"))
	var second: Array = []
	if estime:
		var t: Dictionary = f.ticketing
		second.append(Visuel.tuile_chiffre("money", G.euros(f.price), "Grosse affiche" if t.get("bigMatch", false) else "Billet"))
		second.append(Visuel.tuile_chiffre("money", "≈ " + G.euros(f.expectedTicketRevenue), "Recette estimée · prochain match"))
		second.append(Visuel.tuile_chiffre("star", "≈ " + G.n(t.get("expectedSubscribers", f.subscribers)), "Abonnés"))
	else:
		if f.has("price"): second.append(Visuel.tuile_chiffre("money", G.euros(f.price), "Billet · " + str(PRIX.get(f.policy, f.policy))))
		if f.has("expectedTicketRevenue"): second.append(Visuel.tuile_chiffre("money", G.euros(f.expectedTicketRevenue), "Recette prévue par match"))
		second.append(Visuel.tuile_chiffre("star", G.n(f.subscribers), "Abonnés"))
	var blocks: Array = [Visuel.rangee(first), Visuel.rangee(second)]
	var history: Array = f.get("history", [])
	if not history.is_empty():
		var moods: Array = []
		var subs: Array = []
		var top := 1.0
		for entry: Dictionary in history: top = maxf(top, float(entry.get("subscribers", 0)))
		for i in range(history.size() - 1, -1, -1):
			var entry: Dictionary = history[i]
			var h: Variant = entry.get("humeur", entry.get("sentiment", 0))
			moods.append({"valeur":h, "maximum":100, "montant":str(int(h)), "critere":_when(entry), "couleur":Supporters.reaction(h)[1]})
			subs.append({"valeur":entry.get("subscribers", 0), "maximum":top, "montant":G.n(entry.get("subscribers", 0)), "critere":_when(entry), "couleur":Visuel.VIOLET})
		blocks.append(Tuile.titre_bloc("Humeur des saisons passées"))
		blocks.append(Visuel.Histogramme.new(moods, 140))
		blocks.append(Tuile.titre_bloc("Abonnés des saisons passées"))
		blocks.append(Visuel.Histogramme.new(subs, 140))
	Visuel.petite_fenetre(app, "DirectionFenetrePublic", "Le public", blocks)

## Petite fenêtre « Organisation du club » : score, projets, missions et risques suivis, bilans passés s'il y en a.
static func _organisation(app: Control, b: Dictionary) -> void:
	var ring := JaugeAnneau.new(float(b.organizationScore), "Organisation", Charte.REPOS, 100.0, "target")
	var blocks: Array = [Visuel.rangee([ring,
		Visuel.tuile_chiffre("target", G.n((b.get("projects", []) as Array).size()), "Projets engagés"),
		Visuel.tuile_chiffre("check", G.n((b.get("missions", []) as Array).size()), "Missions"),
		Visuel.tuile_chiffre("warning", G.n((b.get("risks", []) as Array).size()), "Risques suivis")])]
	var history: Array = b.get("history", [])
	if not history.is_empty():
		var bars: Array = []
		for entry: Dictionary in history:
			var value := float(entry.get("score", entry.get("trust", entry.get("confidence", 0))))
			bars.append({"valeur":value, "maximum":100, "montant":str(int(value)), "critere":_when(entry), "couleur":Charte.REPOS})
		blocks.append(Tuile.titre_bloc("Bilans passés"))
		blocks.append(Visuel.Histogramme.new(bars, 140))
	Visuel.petite_fenetre(app, "DirectionFenetreOrganisation", "Organisation du club", blocks)
