extends RefCounted
const G = preload("res://ui/carnet_skin.gd")
const Ferme = preload("res://ui/ferme.gd")

static func population(app: Control, parent: Container) -> void:
	var data: Dictionary = app.model.get("meta", {}).get("population", {})
	if data.is_empty(): return
	var card := G.card(parent)
	card.name = "PopulationOverview"
	card.add_child(G.section("Le vivier de joueurs"))
	if data.get("active", false):
		card.add_child(G.wrap("Sorties des centres de formation et jeunes issus de petits clubs rejoignent durablement le recrutement.", 13))
		if data.get("knownAccessible") != null: card.add_child(G.wrap("%s joueurs en activité ou disponibles dans le circuit professionnel." % G.n(data.knownAccessible), 12))
	elif data.get("canEnable", false):
		card.add_child(G.wrap("Ton ancienne partie peut adopter le renouvellement durable des effectifs et les carrières du staff. Les joueurs actuels sont conservés.", 13))
		var activate := G.button("ACTIVER LE RENOUVELLEMENT", func():
			var payload := {"confirmed":true,"context":{"season":int(app.model.meta.season),"week":int(app.model.meta.get("week", app.model.meta.get("round", 0))),"club":int(app.model.club.id)}}
			app.confirm("Renouveler les effectifs", "Les prochains départs seront compensés par les centres de formation et le vivier de petits clubs. Les membres du staff pourront aussi changer de poste et prendre leur retraite. Confirmer ?", func(): app._command("population_enable", payload)))
		activate.name = "EnablePopulation"
		card.add_child(activate)

static func dossier_summary(app: Control, parent: Container) -> void:
	var data: Variant = app.model.get("decisions", {}).get("preparation")
	if not data is Dictionary: return
	var card := G.panel(parent)
	var row := G.h(16)
	card.add_child(row)
	var title := G.section("Préparer " + str(data.opponent.name), "Projection du XV adverse · une aide, pas une feuille confirmée")
	G.fill(title)
	row.add_child(title)
	var open := G.button("LIRE LE DOSSIER →", func(): dossier(app))
	open.name = "OpenOppositionDossier"
	row.add_child(open)
	var metrics := G.h(18)
	card.add_child(metrics)
	for sector: Dictionary in data.get("domains", []):
		var c := G.v(1)
		G.fill(c)
		metrics.add_child(c)
		c.add_child(G.label("%s / %s" % [G.n(sector.own), G.n(sector.opponent)], 24, G.GOOD if sector.own >= sector.opponent else G.ALERT, true))
		c.add_child(G.wrap(sector.label, 11))
	card.add_child(G.wrap("Ton XV / projection adverse · évaluations sur 100, ajustées à la condition.", 11))

static func dialog(app: Control, title: String, id: String, width: int = 880) -> Array:
	app._clear_dialogs()
	var d := AcceptDialog.new()
	d.name = id
	d.title = title
	app._prepare_dialog(d, width)
	d.get_ok_button().text = "FERMER"
	var content := G.v(10)
	content.custom_minimum_size = Vector2(width - 70, 450)
	d.add_child(content)
	var list := G.scroll(content)
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	app.add_child(d)
	return [d, list]

## Conseils détaillés du dossier adverse : sous-page de la Préparation (jamais une fenêtre).
static func dossier(app: Control) -> void:
	if not app.model.get("decisions", {}).get("preparation") is Dictionary: return
	load("res://ui/immersive08/preparation_canvas.gd").ouvrir_sous_page(app, "conseils")

## Préparation spécifique : mots et flèches, jamais l'effet chiffré (le moteur garde ses valeurs).
static func _mots_preparation(id: String) -> String:
	match id:
		"conquete": return "charge ▲ · conservation ▲▲"
		"defence": return "charge ▲ · avancée adverse ▼"
		"pied": return "charge ▲ · dégagement ▲"
	return "aucune charge en plus"

static func training(app: Control, parent: Container, show_advice: bool) -> void:
	var data: Dictionary = app.model.get("decisions", {})
	var training: Dictionary = data.get("training", {})
	if show_advice: parent.add_child(G.wrap(training.get("advice", ""), 13, G.GOLD))
	var collective: Dictionary = training.get("collective", {})
	parent.add_child(G.separator())
	parent.add_child(G.label("PRÉPARATION SPÉCIFIQUE", 13, G.MUTED))
	var choice := OptionButton.new()
	choice.name = "CollectiveFocus"
	choice.custom_minimum_size.y = 38
	Ferme.si(choice, not collective.get("available", false), Ferme.periode(app), "", Ferme.ECRAN)
	if choice.disabled: Ferme.etiquette(parent, Rect2(), Ferme.periode(app), "CollectiveFocusFerme")
	for option: Dictionary in collective.get("options", []):
		choice.add_item(option.label)
		choice.set_item_metadata(choice.item_count - 1, option.id)
		if option.id == collective.get("selected"):
			choice.select(choice.item_count - 1)
			parent.add_child(G.wrap(option.description + " · " + _mots_preparation(str(option.id)), 12))
	choice.item_selected.connect(func(index: int): app._command("set_collective_focus", {"focus":choice.get_item_metadata(index)}))
	parent.add_child(choice)
	var difficulty: Dictionary = data.get("difficulty", {})
	parent.add_child(G.label("COMPORTEMENT DES ENTRAÎNEURS ADVERSES", 13, G.MUTED))
	var level := OptionButton.new()
	level.name = "OpponentLevel"
	level.custom_minimum_size.y = 38
	Ferme.si(level, not difficulty.get("available", false), Ferme.periode(app), "", Ferme.ECRAN)
	if level.disabled and not choice.disabled: Ferme.etiquette(parent, Rect2(), Ferme.periode(app), "OpponentLevelFerme")
	for option: Dictionary in difficulty.get("options", []):
		level.add_item(option.label)
		level.set_item_metadata(level.item_count - 1, option.id)
		if option.id == difficulty.get("selected"):
			level.select(level.item_count - 1)
			parent.add_child(G.wrap(option.description, 12))
	level.item_selected.connect(func(index: int): app._command("set_opponent_level", {"level":level.get_item_metadata(index)}))
	parent.add_child(level)

static func recruitment_summary(app: Control, parent: Container) -> void:
	var data: Dictionary = app.model.get("decisions", {}).get("recruitment", {})
	var row := G.h(12)
	parent.add_child(row)
	var info := G.wrap("%d / %d professionnels · %d place(s) · %d échéance(s) cette saison" % [app.model.get("squad", []).size(), data.get("capacity", 42), data.get("places", 0), data.get("expiring", []).size()], 13)
	G.fill(info)
	row.add_child(info)
	# Accord de Léo via le directeur, 30/11 : la page « Besoins, missions et rapports » est supprimée ; le bouton ouvre la Recherche ciblée.
	var button := G.button("RECHERCHE CIBLÉE", func(): load("res://ui/immersive08/recherche_ciblee.gd").demander(app))
	button.name = "OpenRecruitmentNeeds"
	row.add_child(button)

static func market_watch(app: Control) -> Dictionary:
	var needs: Array = app.model.get("decisions", {}).get("recruitment", {}).get("needs", [])
	if needs.is_empty(): return {}
	var position: Variant = needs[0].get("pos")
	if not position is String or position.strip_edges().is_empty(): return {}
	var stock: int = app.model.get("market", []).filter(func(p: Dictionary): return p.get("pos") == position).size()
	var caption := "Aucune piste sur le marché"
	if stock > 0:
		caption = "%d piste%s sur le marché" % [stock, "s" if stock > 1 else ""]
	return {
		"position": position,
		"heading": "Priorité de recrutement" if needs[0].get("need", false) else "Poste à surveiller",
		"caption": caption,
	}

static func select_market_position(picker: OptionButton, index: int) -> void:
	picker.select(index)
	picker.item_selected.emit(index)

static func open_market_position(app: Control, position: String) -> void:
	var filters: Dictionary = app.management_ui.market
	filters.merge({
		"position": position,
		"immersive_tab": 1,
		"followed": false,
		"search": "",
		"navigation_id": "",
		"available": "Tous",
		"age_filter": "Tous",
		"budget_filter": "Toutes",
		"page": 0,
		"scroll": 0,
		"focus": "MarketSearch",
		"caret": 0,
		"selection_from": -1,
		"selection_to": -1
	}, true)
	app.management_ui.market_tab = 0
	app._navigate("Recrutement", false)

static func scout_report(parent: Container, report: Dictionary) -> void:
	var card := G.card(parent)
	card.name = "ScoutReport_" + str(report.get("id", "archive"))
	card.add_theme_constant_override("separation", 6)
	card.add_child(G.wrap(str(report.get("name", "Joueur non identifié")), 18, G.INK))
	card.add_child(G.wrap(str(report.get("pos", "Poste non conservé")), 12))
	var assessment: Dictionary = report.get("assessment", {})
	var source := G.wrap(assessment.get("source", "Date du rapport non conservée"), 12, G.GOLD)
	source.name = "ScoutSource"
	card.add_child(source)
	var fit := G.wrap(assessment.get("fit", "Besoins actuels à vérifier avant de décider."), 12, G.INK)
	fit.name = "ScoutFit"
	card.add_child(fit)
	var evidence := TabContainer.new()
	evidence.name = "ScoutEvidenceTabs"
	evidence.add_theme_font_size_override("font_size", 12)
	card.add_child(evidence)
	for section: Array in [["ScoutObserved", "Faits relevés", "observed"], ["ScoutEstimates", "Avis", "estimates"], ["ScoutLimits", "À vérifier", "limits"]]:
		var block := G.v(3)
		block.name = section[1]
		evidence.add_child(block)
		var content := G.v(3)
		content.name = section[0]
		block.add_child(content)
		var lines: Array = assessment.get(section[2], [])
		if lines.is_empty(): content.add_child(G.wrap("Information non conservée.", 12))
		for line: String in lines: content.add_child(G.wrap(line, 12))
	card.add_child(G.separator())
	card.add_child(G.wrap(assessment.get("availability", "Disponibilité actuelle non vérifiée."), 13, G.GOLD if assessment.get("available", false) else G.ALERT))
	card.add_child(G.wrap(assessment.get("caution", "Avis daté ; aucune garantie de performance ou de signature."), 12))

static func _last_match_context(report: Dictionary) -> String:
	var teams: Variant = report.get("teams")
	var score: Variant = report.get("score")
	if not teams is Array or teams.size() != 2 or not score is Array or score.size() != 2: return ""
	var names: Array[String] = []
	for team in teams:
		if not team is Dictionary: return ""
		var name := G.club_name(team).strip_edges()
		if name.is_empty() or name == "—": return ""
		names.append(name)
	for points in score:
		if not (points is int or points is float) or points < 0: return ""
	return "%s %s — %s %s" % [names[0], G.n(score[0]), G.n(score[1]), names[1]]

static func match_notes(app: Control, parent: Container, model: Dictionary) -> void:
	var data: Dictionary = model.get("decisions", {})
	var live: Dictionary = model.live if model.get("live") is Dictionary else {}
	var advice: Variant = data.get("liveAdvice")
	if not live.is_empty() and not live.get("finished", false) and advice is Dictionary:
		parent.add_child(G.section("Le regard de l'adjoint"))
		parent.add_child(G.wrap(advice.attackReason, 13))
		parent.add_child(G.wrap(advice.defenceReason, 13))
		var adopt := G.button("APPLIQUER CES CONSIGNES", func(): app._command("set_tactics", {"attack":advice.attack, "defense":advice.defence}))
		adopt.name = "ApplyLiveAdvice"
		var changed: bool = advice.get("attackChanged", false) or advice.get("defenceChanged", false)
		var hors_pause: bool = not advice.get("canAct", false)
		Ferme.si(adopt, hors_pause or not advice.get("defenceAvailable", false) or not changed, "hors_pause" if hors_pause else "indisponible" if not advice.get("defenceAvailable", false) else "deja_fait", "Mise en pause requise" if hors_pause else "")
		parent.add_child(adopt)
	var report: Variant = data.get("report")
	if (live.is_empty() or live.get("finished", false)) and report is Dictionary:
		parent.add_child(G.section("Dernière rencontre · tes choix, les faits" if live.is_empty() else "Tes choix, les faits"))
		if live.is_empty():
			var context := _last_match_context(report)
			if not context.is_empty():
				var cue := G.wrap(context, 14, G.INK)
				cue.name = "LastMatchResultContext"
				parent.add_child(cue)
		for note in report.get("notes", []): parent.add_child(G.wrap(note, 13))
		var plans: Variant = report.get("plans")
		if plans is Dictionary:
			for id in plans.get("attack", {}):
				var p: Dictionary = plans.attack[id]
				if p.get("phases", 0) > 0: parent.add_child(G.wrap("%s · %s phases · %s / %s progressions · %s m · %s erreurs" % [str(id).capitalize(), G.n(p.phases), G.n(p.advances), G.n(p.carries), G.n(p.metres), G.n(p.handErrors)], 12, G.GOLD))
		parent.add_child(G.wrap(report.get("notice", ""), 11))
