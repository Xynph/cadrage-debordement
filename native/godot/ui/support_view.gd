extends RefCounted
## Travail du club : « Ta semaine en 5 gestes » (ui/immersive08/travail_semaine.gd), puis les deux pages de détail,
## Médical (ui/immersive08/cellule_medicale.gd) et Agents (devis de prolongation, accords, mandats), ouvertes par ses liens.
const Ferme = preload("res://ui/ferme.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Cc = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Tuile = preload("res://ui/tuile_choix.gd")
const Etat = preload("res://ui/management_state.gd")
const Semaine = preload("res://ui/immersive08/travail_semaine.gd")
const Cellule = preload("res://ui/immersive08/cellule_medicale.gd")
const TAB_KEY := "immersive08_support_tab"

static func build(app: Control) -> Control:
	var page := Control.new()
	page.name = "CarnetSupport"
	G.fill(page, true)
	var data: Dictionary = app.model.get("clubLife", {}).get("clubSupport", {})
	if data.is_empty():
		page.add_child(G.wrap("Crée une carrière pour réunir ton staff.", 18))
		return page
	var taille := Vector2(Semaine.W, Semaine.H) * Cc.density
	var stage := Control.new()
	stage.name = "SupportStage"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size = taille
	page.add_child(stage)
	# Fenêtre plus étroite que le gabarit (repli compact) : la page entière se réduit, sans défilement.
	page.custom_minimum_size.y = taille.y
	page.resized.connect(func():
		var facteur := minf(1.0, page.size.x / maxf(1.0, taille.x))
		stage.scale = Vector2(facteur, facteur)
		page.custom_minimum_size.y = taille.y * facteur)
	var tabs := TabContainer.new()
	tabs.name = "SupportTabs"
	tabs.tabs_visible = false
	tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	stage.add_child(tabs)
	tabs.size = taille
	var semaine := Control.new()
	semaine.name = "Staff"
	semaine.mouse_filter = Control.MOUSE_FILTER_PASS
	tabs.add_child(semaine)
	var aller := func(index: int):
		app.management_ui[TAB_KEY] = index
		tabs.current_tab = index
	Semaine.build(app, semaine, data, {
		"medical": aller.bind(1), "agents": aller.bind(2),
		"groupes": _vers_groupes.bind(app),
		"dossier": func(): app.Immersive.open_preparation(app, 0),
		"signer": func(talk: Dictionary): _confirm(app, data, talk),
	})
	Tuile.proteger(semaine)
	var dessiner_medical := _medical(tabs, app, data, aller.bind(0))
	_agents(tabs, app, data, aller.bind(0))
	tabs.current_tab = clampi(int(app.management_ui.get(TAB_KEY, 0)), 0, 2)
	if tabs.current_tab == 1: dessiner_medical.call()
	tabs.tab_changed.connect(func(index: int):
		app.management_ui[TAB_KEY] = index
		if index == 1: dessiner_medical.call())
	return page

static func _name(app: Control, id: Variant) -> String:
	for p: Dictionary in app.model.get("squad", []):
		if p.id == id: return str(p.name)
	return str(id)

## Page de détail : panneau de la charte, retour à la semaine et titre, puis la liste (seule à défiler).
static func _tab(tabs: TabContainer, app: Control, title: String, retour: Callable, notice: String = "") -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.name = title
	var style := Charte.style_panneau()
	for cote in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]: style.set_content_margin(cote, Cc.px(24))
	cadre.add_theme_stylebox_override("panel", style)
	tabs.add_child(cadre)
	var tab := G.v(12)
	cadre.add_child(tab)
	var tete := G.h(16)
	tab.add_child(tete)
	var bouton := Tuile.pilule("← Ta semaine", "SupportRetour" + title.replace("é", "e"), true, "", retour)
	tete.add_child(bouton)
	tete.add_child(Tuile.titre_bloc(title, notice))
	Tuile.proteger(tete)
	return G.scroll(tab)

static func _action(parent: Node, label: String, name: String, enabled: bool, callback: Callable) -> Button:
	var button := G.button(label, callback)
	button.name = name.replace(":", "_")
	button.disabled = not enabled
	parent.add_child(button)
	return button

static func _vers_groupes(app: Control) -> void:
	if not app.management_ui.get("immersive_training") is Dictionary: app.management_ui.immersive_training = {}
	app.management_ui.immersive_training.tab = 1
	app.Immersive.open_training(app)

## Cellule médicale : la page (ui/immersive08/cellule_medicale.gd) ne se dessine qu'à sa première ouverture, la semaine
## s'affiche donc sans attendre les visages du groupe. Ici, seulement les commandes et la raison d'une fermeture.
static func _medical(tabs: TabContainer, app: Control, data: Dictionary, vers_semaine: Callable) -> Callable:
	var page := Control.new()
	page.name = "Médical"
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	tabs.add_child(page)
	return func():
		if page.get_child_count() > 0: return
		var retour := Tuile.pilule("← Ta semaine", "SupportRetourMedical", true, "", vers_semaine)
		# Suivis et reprises fermés : la raison est dite une fois, en tête de page ; les commandes gardent leur nom.
		var ferme: Control = null
		if not bool(data.medical.available) and not app.waiting and not data.medical.players.is_empty():
			ferme = Ferme.entete(page, Rect2(), Ferme.apres_seance(app), "MedicalClosed")
			page.remove_child(ferme)
		Cellule.construire(app, page, data, {"retour": retour, "ferme": ferme, "charges": _vers_groupes.bind(app), "soins": _soins.bind(app, data)})
		Tuile.proteger(page)

## Un clic sur le suivi le choisit et le valide (règle de Léo du 23/11 : plus de bouton Confirmer). « ✓ » : en place ;
## « ★ » : ce que le médecin conseille.
static func _soins(p: Dictionary, app: Control, data: Dictionary) -> Array:
	var boutons: Array = []
	var ouvert := bool(data.medical.available)
	var avis: Dictionary = data.get("advice", {})
	if p.injury > 0:
		for protocol: Dictionary in data.medical.protocols:
			var cle := str(protocol.key)
			var en_cours := cle == str(p.protocol)
			var marque := "✓ " if en_cours else "★ " if cle == str(avis.get("medical", "")) else ""
			var suivi := Tuile.pilule(marque + str(protocol.label), "MedicalProtocol_" + str(p.id) + "_" + cle, ouvert, "Suivi indisponible cette semaine", func(): app._command("medical_protocol", {"context":data.context,"id":p.id,"protocol":cle}))
			if ouvert: suivi.tooltip_text = str(protocol.description)
			suivi.accessibility_description = str(protocol.description)
			_serrer(suivi, Charte.GAIN if en_cours else Charte.OR if not marque.is_empty() else Charte.IVOIRE)
			boutons.append(suivi)
		return boutons
	var conseil := str(avis.get("medicalReturn", ""))
	var progressif := Tuile.pilule(("★ " if conseil == "progressif" else "") + "Reprise progressive", "MedicalReturnProgressive_" + str(p.id), ouvert, "Retour indisponible cette semaine", func(): app._command("medical_return", {"context":data.context,"id":p.id,"choice":"progressif"}))
	var complet := Tuile.pilule(("★ " if conseil == "complet" else "") + "Retour complet à risque", "MedicalReturnFull_" + str(p.id), ouvert, "Retour indisponible cette semaine", func(): app._command("medical_return", {"context":data.context,"id":p.id,"choice":"complet"}))
	_serrer(progressif, Charte.OR if conseil == "progressif" else Charte.IVOIRE)
	_serrer(complet, Charte.PERTE)
	return [progressif, complet]

## Libellé entier à 1280 × 720 : marges réduites, et la couleur du choix sur le texte et le contour.
static func _serrer(b: Button, couleur: Color) -> void:
	for etat: String in ["normal", "hover", "pressed", "disabled", "hover_pressed", "focus"]:
		var style := b.get_theme_stylebox("hover" if etat == "hover_pressed" else etat).duplicate() as StyleBoxFlat
		if style == null: continue
		style.content_margin_left = Cc.px(4)
		style.content_margin_right = Cc.px(4)
		if couleur != Charte.IVOIRE and etat != "focus": style.border_color = Color(couleur, .6)
		b.add_theme_stylebox_override(etat, style)
	b.add_theme_font_size_override("font_size", Cc.font_px(19))
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.clip_text = true
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(etat, couleur)

static func _agents(tabs: TabContainer, app: Control, data: Dictionary, vers_semaine: Callable) -> void:
	var list := _tab(tabs, app, "Agents", vers_semaine)
	list.add_child(G.section("Préparer une prolongation", "Trois propositions par semaine ; aucune prime débitée avant confirmation de signature."))
	if not data.agents.players.is_empty():
		var player := OptionButton.new()
		player.name = "AgentPlayer"
		player.custom_minimum_size.y = 44
		for p: Dictionary in data.agents.players: player.add_item(_name(app, p.id))
		list.add_child(player)
		var choices := G.v(12)
		list.add_child(choices)
		var redraw := func(index: int):
			for child in choices.get_children(): choices.remove_child(child); child.queue_free()
			var p: Dictionary = data.agents.players[index]
			for q: Dictionary in p.quotes:
				var policy: Dictionary = data.agents.policies.filter(func(item: Dictionary): return item.key == q.policy)[0]
				var quote := G.card(choices, G.GOLD)
				quote.add_child(G.section(str(policy.label) + " · " + str(int(q.years)) + " saison(s)", policy.detail))
				var amounts := G.h(16)
				quote.add_child(amounts)
				amounts.add_child(G.metric(G.salary_amount(q.wage), G.salary_period()))
				amounts.add_child(G.metric(G.euros(q.fee), "prime à la signature"))
				quote.add_child(G.wrap("Engagement théorique %s sur %d semaines × %d saison(s)" % [G.euros(q.totalCommitment), q.paidWeeks, q.years], 15))
				quote.add_child(G.wrap(str(q.likely) + " · " + str(int(q.attempts)) + "/3 tentative(s)", 13))
				Ferme.si(_action(quote, "ENVOYER LA PROPOSITION", "AgentPropose_" + str(int(q.years)) + "_" + str(q.policy), q.affordable and q.attempts < 3 and app._live().is_empty(), func(): app._command("agent_negotiate", {"context":data.context,"id":q.id,"years":q.years,"policy":q.policy})), not (q.affordable and q.attempts < 3 and app._live().is_empty()), "match" if not app._live().is_empty() else "quota" if q.attempts >= 3 else "budget")
		player.item_selected.connect(redraw)
		redraw.call(0)
	else: list.add_child(G.wrap("Aucune prolongation possible actuellement.", 16))
	list.add_child(G.separator())
	list.add_child(G.section("Accords à confirmer"))
	for talk: Dictionary in data.agents.talks:
		list.add_child(G.wrap(_name(app, talk.id) + " — " + str(talk.message), 16))
		if talk.status in ["ready", "counter"]:
			Ferme.si(_action(list, "EXAMINER LA SIGNATURE", "AgentConfirm_" + str(talk.id), app._live().is_empty(), func(): _confirm(app, data, talk)), not app._live().is_empty(), "match")
	list.add_child(G.separator())
	list.add_child(G.section("Les derniers mandats", "Historique persistant limité à 24 entrées."))
	for h: Dictionary in data.agents.history:
		var status: String = {"ready":"accord de principe", "counter":"contre-offre", "withdrawn":"retrait", "signed":"signé"}.get(str(h.status), str(h.status))
		list.add_child(G.wrap("%s · semaine %d · %s · %s · %s" % [G.season_label(h.season), int(h.week) + 1, _name(app, h.id), G.salary(h.wage), status], 14))

static func _confirm(app: Control, data: Dictionary, talk: Dictionary) -> void:
	var paid_weeks: int = 34 if int(app.model.meta.get("clubCount", 0)) == 30 else 29
	for p: Dictionary in data.agents.players:
		if p.id == talk.id and not p.quotes.is_empty(): paid_weeks = int(p.quotes[0].paidWeeks)
	var texte := "%s\nPrime immédiate : %s\nSalaire : %s · %d saison(s)\nEngagement théorique : %s (%d semaines payées par saison)." % [_name(app, talk.id), G.euros(talk.fee), G.salary(talk.acceptedSalary), talk.years, G.euros(talk.acceptedSalary * paid_weeks * talk.years + talk.fee), paid_weeks]
	# Confirmation EN PLACE (main.gd : _confirmation_club), jamais une fenêtre.
	app.confirm("Confirmer la prolongation", texte, func(): app._command("agent_confirm", {"context":data.context,"key":talk.key,"confirmed":true,"wage":talk.acceptedSalary,"years":talk.years,"fee":talk.fee}))
