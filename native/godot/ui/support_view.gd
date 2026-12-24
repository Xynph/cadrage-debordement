extends RefCounted
## Travail du club : « Ta semaine en 5 gestes » (ui/immersive08/travail_semaine.gd), puis les deux pages de détail,
## Médical (cellule, commotions, antécédents) et Agents (devis de prolongation, accords, mandats), ouvertes par ses liens.
const Copy = preload("res://ui/management_copy.gd")
const Ferme = preload("res://ui/ferme.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Cc = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Tuile = preload("res://ui/tuile_choix.gd")
const Etat = preload("res://ui/management_state.gd")
const Semaine = preload("res://ui/immersive08/travail_semaine.gd")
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
	_medical(tabs, app, data, aller.bind(0))
	_agents(tabs, app, data, aller.bind(0))
	tabs.current_tab = clampi(int(app.management_ui.get(TAB_KEY, 0)), 0, 2)
	tabs.tab_changed.connect(func(index: int): app.management_ui[TAB_KEY] = index)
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

static func _medical(tabs: TabContainer, app: Control, data: Dictionary, vers_semaine: Callable) -> void:
	var list := _tab(tabs, app, "Médical", vers_semaine, Copy.notice("support", data.notice))
	_concussions(list, app, data.medical)
	list.add_child(G.section("Disponibilité et retour", "Suivi des autres blessures : les protocoles agissent à la prochaine séance."))
	# Suivis et reprises fermés : la raison est dite une fois, en tête de la liste ; les commandes gardent leur nom.
	if not bool(data.medical.available) and not app.waiting and not data.medical.players.is_empty():
		Ferme.entete(list, Rect2(), Ferme.apres_seance(app), "MedicalClosed").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if data.medical.players.is_empty(): list.add_child(G.wrap("Aucun joueur à suivre actuellement.", 18))
	for p: Dictionary in data.medical.players:
		var identity: Dictionary = p
		for candidate: Dictionary in app.model.squad:
			if candidate.id == p.id: identity = candidate; break
		G.person(list, identity, _name(app, p.id), "Suivi médical du joueur", 48)
		list.add_child(G.section(_name(app, p.id), "%d semaine(s) d’indisponibilité · condition %.0f · charge %.0f" % [p.injury, p.condition, p.fatigue]))
		if p.injury > 0:
			# Un clic sur le suivi le choisit et le valide (règle de Léo du 23/11 : plus de bouton Confirmer) ; la description reste en infobulle.
			var suivis := Cc.h(10)
			list.add_child(suivis)
			for protocol: Dictionary in data.medical.protocols:
				var cle := str(protocol.key)
				var en_cours := cle == str(p.protocol)
				var suivi := Tuile.pilule(("✓ " if en_cours else "") + str(protocol.label), "MedicalProtocol_" + str(p.id) + "_" + cle, bool(data.medical.available), "Suivi indisponible cette semaine", func(): app._command("medical_protocol", {"context":data.context,"id":p.id,"protocol":cle}))
				if bool(data.medical.available): suivi.tooltip_text = str(protocol.description)
				if en_cours: suivi.add_theme_color_override("font_color", Charte.GAIN)
				suivi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				suivis.add_child(suivi)
		else:
			var retours := Cc.h(10)
			list.add_child(retours)
			var progressif := Tuile.pilule("Reprise progressive", "MedicalReturnProgressive_" + str(p.id), bool(data.medical.available), "Retour indisponible cette semaine", func(): app._command("medical_return", {"context":data.context,"id":p.id,"choice":"progressif"}))
			var complet := Tuile.pilule("Retour complet à risque", "MedicalReturnFull_" + str(p.id), bool(data.medical.available), "Retour indisponible cette semaine", func(): app._command("medical_return", {"context":data.context,"id":p.id,"choice":"complet"}))
			for retour: Button in [progressif, complet]:
				retour.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				retours.add_child(retour)
		list.add_child(G.separator())

## Protocole commotion (fédération internationale) : décision du médecin, sans choix du staff ; antécédents de l'effectif.
static func _date(iso: Variant) -> String:
	var text := str(iso)
	return text.substr(8, 2) + "/" + text.substr(5, 2) if text.length() == 10 else text

static func _concussions(list: VBoxContainer, app: Control, medical: Dictionary) -> void:
	var cases: Array = medical.get("commotions", [])
	var history: Array = medical.get("antecedents", [])
	if cases.is_empty() and history.is_empty(): return
	list.add_child(G.section("Protocole commotion", "Règle de la fédération internationale : 12 jours de repos au moins, 7 jours seulement sans antécédent et avec l’avis favorable d’un spécialiste indépendant. Décision médicale."))
	for c: Dictionary in cases:
		var card := G.card(list, G.ALERT)
		card.name = "Concussion_" + str(c.id).replace(":", "_")
		var left: Variant = c.get("joursRestants")
		var remaining := (" · encore %d jour%s" % [int(left), "s" if int(left) > 1 else ""]) if left != null and int(left) > 0 and int(left) < int(c.jours) else ""
		card.add_child(G.section(_name(app, c.id), "Commotion du %s · %s" % [_date(c.date), str(c.motif)]))
		card.add_child(G.wrap("Retour possible le %s (%d jour(s))%s" % [_date(c.retour), int(c.jours), remaining], 16, G.INK))
		var exception := {"possible":"Exception à 7 jours possible : avis du spécialiste à demander depuis le courrier du médecin.", "accordee":"Avis favorable du spécialiste indépendant : retour au 7e jour.", "refusee":"Avis défavorable du spécialiste indépendant : 12 jours.", "non":"Antécédent ou signes évidents : 12 jours, sans exception." if c.get("antecedent", false) or int(c.get("critere", 0)) == 1 else "Pas de retour à la normale au contrôle du lendemain : 12 jours, sans exception."}
		card.add_child(G.wrap(str(exception.get(str(c.exception), "")), 14))
	if not history.is_empty():
		var lines := PackedStringArray()
		for h: Dictionary in history:
			lines.append("%s : %d commotion%s, dernière le %s%s" % [_name(app, h.id), int(h.commotions), "s" if int(h.commotions) > 1 else "", _date(h.derniere), " (en protocole)" if h.get("enCours", false) else ""])
		list.add_child(G.section("Antécédents de commotion", "\n".join(lines)))
	list.add_child(G.separator())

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
