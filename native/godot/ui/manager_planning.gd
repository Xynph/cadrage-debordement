extends Control
## Effectif › Planificateur › « Tester un contrat » : prolonger, recruter ou promouvoir pour voir, sans rien signer ni payer.
## À gauche l'essai (joueur, salaire, coût, durée), à droite ce qu'il donne maintenant, en fin de saison et la saison
## suivante. Venu de l'ancien écran « Préparer la suite » de la Préparation, retiré du jeu (décision de Léo du 31/12/2026). Une seule
## commande : manager_plan_scenario. Ouvert dans la petite fenêtre du Planificateur (planificateur.gd, CLE_ESSAI).
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const OPERATION_KINDS := ["renew", "recruit", "promote"]
const META_HYPOTHESE_ENVOYEE := "planning_hypothese_envoyee"
var app: Control
var content: VBoxContainer
var essai: VBoxContainer
var effet: VBoxContainer
var data: Dictionary
var horizon_index := 2
var kind_index := 0
var candidate_id := ""
var search_text := ""
var show_horizon_players := false
var candidate_rows: Array = []
var player_choice: OptionButton
var salary: SpinBox
var fee: SpinBox
var years: SpinBox

## Construit l'essai dans `parent` (un Control déjà placé).
static func embed(application: Control, parent: Control) -> Control:
	var panel = load("res://ui/manager_planning.gd").new()
	panel.app = application
	parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel._build()
	return panel

func _build() -> void:
	name = "PlanEssais"
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", C.px(32))
	add_child(rangee)
	rangee.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	essai = _colonne(rangee, "PlannerScroll", 1.0)
	effet = _colonne(rangee, "PlannerScrollEffet", 1.15)
	app.bridge.model_changed.connect(_model_changed)
	# La coque redessine la page à chaque modèle reçu : horizon, joueur et recherche sont gardés.
	var garde: Variant = app.management_ui.get("planning_ui")
	if garde is Dictionary:
		horizon_index = int(garde.get("horizon", 2))
		kind_index = int(garde.get("kind", 0))
		candidate_id = str(garde.get("candidate", ""))
		search_text = str(garde.get("search", ""))
		show_horizon_players = bool(garde.get("horizon_players", false))
	_refresh()

func _colonne(parent: Control, nom: String, part: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = nom
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = part
	parent.add_child(scroll)
	var pile := VBoxContainer.new()
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pile.add_theme_constant_override("separation", C.px(12))
	scroll.add_child(pile)
	return pile

func _model_changed(_model: Dictionary) -> void:
	_refresh.call_deferred()

func _text(value: String, color := Charte.IVOIRE) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", C.font_px(20))
	label.add_theme_color_override("font_color", color)
	content.add_child(label)
	return label

## Corps des boutons et des menus : jamais sous 12 px réels (la coque réduit le gabarit de quelques pour cent).
func _corps_bouton() -> int:
	return maxi(13, maxi(C.plancher, int(load("res://ui/immersive08/shell_outils.gd")._coque_floor)))

func _button(caption: String, callback: Callable, id: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.name = id
	button.custom_minimum_size.y = 34
	button.add_theme_font_size_override("font_size", _corps_bouton())
	button.pressed.connect(callback)
	content.add_child(button)
	return button

func _select(id: String, labels: Array, selected: int, callback: Callable) -> OptionButton:
	var choice := OptionButton.new()
	choice.name = id
	choice.clip_text = true
	choice.custom_minimum_size.y = 34
	choice.add_theme_font_size_override("font_size", _corps_bouton())
	choice.get_popup().add_theme_font_size_override("font_size", _corps_bouton())
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label in labels: choice.add_item(str(label))
	if choice.item_count: choice.select(clampi(selected, 0, choice.item_count - 1))
	choice.item_selected.connect(callback)
	content.add_child(choice)
	return choice

func _number(id: String, caption: String, value: float, maximum: float, step: float = 1, minimum: float = 0) -> SpinBox:
	_text(caption)
	var input := SpinBox.new()
	input.name = id
	input.min_value = minimum
	input.max_value = maximum
	input.step = step
	input.value = value
	input.custom_minimum_size.y = 34
	input.get_line_edit().add_theme_font_size_override("font_size", _corps_bouton())
	content.add_child(input)
	return input

func _send(command: String, payload: Dictionary) -> bool:
	payload["context"] = data.get("context", {}).duplicate(true)
	# Un hôte peut ne rien répondre : seul un « envoyé » franc compte.
	var envoye: Variant = app._command(command, payload)
	return envoye is bool and envoye

func _titre(value: String) -> void:
	var label := C.label(value.to_upper(), 26, Charte.IVOIRE, true, 700)
	label.add_theme_font_override("font", Charte.TITRE_GRAS)
	content.add_child(label)

func _refresh() -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	app.management_ui.planning_ui = {"horizon":horizon_index, "kind":kind_index, "candidate":candidate_id, "search":search_text, "horizon_players":show_horizon_players}
	for colonne: VBoxContainer in [essai, effet]:
		for child in colonne.get_children():
			colonne.remove_child(child)
			child.queue_free()
	data = app.model.get("managerPlanning", {})
	content = essai
	if not data.get("available", false):
		_text("Rien à tester pour l’instant.", Charte.IVOIRE_2)
		return
	if not data.get("editable", false): Ferme.entete(content, Rect2(), Ferme.periode(app), "PlannerClosed", "Consultation seule pendant le match ou à la clôture de saison.").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_essai()
	content = effet
	_effet()

func _sources() -> Array:
	if kind_index == 0:
		var incoming: Array = app.model.get("clubLife", {}).get("managerPlanning", {}).get("loans", []).filter(func(loan: Dictionary): return loan.get("to") == app.model.club.id and loan.get("from") != app.model.club.id).map(func(loan: Dictionary): return loan.id)
		return app.model.get("squad", []).filter(func(player: Dictionary): return player.id not in incoming)
	if kind_index == 2: return data.get("academy", [])
	var rows: Array = app.model.get("market", []).duplicate()
	rows.append_array(app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []))
	var seen := {}
	var unique: Array = []
	for player: Dictionary in rows:
		if seen.has(player.id): continue
		seen[player.id] = true
		unique.append(player)
	return unique

## Ce que donnent les essais : effectif, salaires et contrats à la date choisie.
func _effet() -> void:
	var scenario: Dictionary = data.scenario
	_titre("Ton effectif avec ces essais")
	_text("Coût de départ : %s · salaires : %s" % [G.euros(scenario.upFront), "à confirmer" if scenario.weeklyWages == null else G.salary(scenario.weeklyWages)])
	_text("Total à payer sur la durée des contrats : %s" % ("à confirmer" if scenario.totalCommitment == null else G.euros(scenario.totalCommitment)))
	_text("Rien n’est signé ni payé. Reste à obtenir l’accord du joueur.", Charte.IVOIRE_2)
	_select("PlannerHorizon", data.horizons.map(func(h: Dictionary): return h.label), horizon_index, func(index: int):
		horizon_index = index
		_refresh())
	var horizon: Dictionary = data.horizons[horizon_index]
	_text("%s : %d joueurs%s" % [horizon.label, horizon.players.size(), " · %d fin%s de contrat à confirmer" % [horizon.unknownContracts, "s" if horizon.unknownContracts > 1 else ""] if horizon.unknownContracts > 0 else ""])
	_text("%d fin%s de contrat cette saison · salaires : %s" % [horizon.get("expiring", 0), "s" if int(horizon.get("expiring", 0)) > 1 else "", "à confirmer" if horizon.get("weeklyWages") == null else G.salary(horizon.weeklyWages)])
	_text(" · ".join(horizon.positions.map(func(position: Dictionary): return "%s : %d" % [position.pos, position.count])))
	_button("Masquer les joueurs" if show_horizon_players else "Voir les joueurs et leurs contrats", func():
		show_horizon_players = not show_horizon_players
		_refresh(), "PlannerHorizonPlayers")
	if show_horizon_players:
		for player: Dictionary in horizon.players:
			_text("%s · %s · %s · contrat %s%s" % [player.name, player.pos, G.salary(player.get("salary")) if player.get("salary") != null else "salaire inconnu", "échéance inconnue" if player.get("contractEnd") == null else "fin " + G.season_label(player.contractEnd), " · retour de prêt" if player.get("loanReturn", false) else ""])
	for operation: Dictionary in scenario.operations:
		_text("%s · %s · %s · %s%s" % [{"renew":"Prolongation","recruit":"Recrutement","promote":"Promotion"}.get(operation.kind, operation.kind), operation.player.name if operation.player is Dictionary else operation.playerId, G.salary(operation.salary), "%d saison%s" % [operation.years, "s" if operation.years > 1 else ""], " · joueur plus disponible, pas compté" if not operation.available else ""])
		Ferme.si(_button("Retirer cet essai", func():
			var ops: Array = data.settings.get("scenario", []).filter(func(o: Dictionary): return o.playerId != operation.playerId)
			_send("manager_plan_scenario", {"operations":ops}), "PlannerRemoveScenario"), not data.get("editable", false), Ferme.periode(app), "", Ferme.ECRAN)
## L’essai lui-même : quoi, qui, combien, combien de temps.
func _essai() -> void:
	_select("PlannerOperationKind", ["Prolonger un joueur", "Recruter un joueur", "Promouvoir un jeune du centre"], kind_index, func(index: int):
		kind_index = index
		candidate_id = ""
		_refresh())
	var search := LineEdit.new()
	search.name = "PlannerCandidateSearch"
	search.placeholder_text = "Chercher un joueur par nom ou poste"
	search.text = search_text
	search.add_theme_font_size_override("font_size", _corps_bouton())
	content.add_child(search)
	search.text_changed.connect(func(text: String):
		search_text = text
		app.management_ui.planning_ui.search = text
		_update_candidates())
	player_choice = _select("PlannerCandidate", [], 0, func(index: int):
		if index < candidate_rows.size():
			candidate_id = str(candidate_rows[index].id)
			app.management_ui.planning_ui.candidate = candidate_id
			_quote_candidate())
	salary = _number("PlannerSalary", "Salaire testé · € par semaine", 1000, 1000000, 100)
	fee = _number("PlannerFee", "Coût de départ testé · indemnité et primes, en €", 0, 1000000000, 1000)
	years = _number("PlannerYears", "Durée testée · saisons", 1, 3, 1, 1)
	_update_candidates()
	for field: SpinBox in [salary, fee, years]:
		field.value_changed.connect(func(_value: float):
			if not field.is_inside_tree() or candidate_id.is_empty(): return
			var drafts: Dictionary = app.management_ui.get_or_add("planning_scenario_drafts", {})
			drafts[_draft_key(OPERATION_KINDS[kind_index], candidate_id)] = _candidate_terms())
	var soumettre := func() -> void:
		if candidate_id.is_empty(): return
		var ops: Array = data.settings.get("scenario", []).filter(func(o: Dictionary): return o.playerId != candidate_id)
		ops = ops.duplicate(true)
		var operation := _candidate_terms()
		operation.merge({"kind":OPERATION_KINDS[kind_index], "playerId":candidate_id})
		ops.append(operation)
		if _send("manager_plan_scenario", {"operations":ops}):
			app.set_meta(META_HYPOTHESE_ENVOYEE, operation)
	var add := _button("Tester ce contrat", soumettre, "PlannerScenarioAdd")
	Ferme.si(add, not data.get("editable", false), Ferme.periode(app), "", Ferme.ECRAN)

func _update_candidates() -> void:
	candidate_rows = _sources().filter(func(p: Dictionary): return search_text.is_empty() or (str(p.get("name", "")) + " " + str(p.get("pos", ""))).to_lower().contains(search_text.to_lower())).slice(0, 60)
	player_choice.clear()
	var selected := 0
	for index in candidate_rows.size():
		var player: Dictionary = candidate_rows[index]
		player_choice.add_item("%s · %s" % [player.name, player.pos])
		if player.id == candidate_id: selected = index
	if candidate_rows.is_empty(): candidate_id = ""
	else:
		player_choice.select(selected)
		candidate_id = str(candidate_rows[selected].id)
		_quote_candidate()
	app.management_ui.planning_ui.candidate = candidate_id
	player_choice.tooltip_text = "Au plus 60 résultats ; précise la recherche pour les autres joueurs."

func _quote_candidate() -> void:
	var rows := candidate_rows.filter(func(p: Dictionary): return p.id == candidate_id)
	if rows.is_empty() or salary == null: return
	var player: Dictionary = rows[0]
	var quote: Dictionary = player.get("renewal", {}) if kind_index == 0 else player
	var draft: Dictionary = app.management_ui.get("planning_scenario_drafts", {}).get(_draft_key(OPERATION_KINDS[kind_index], candidate_id), {})
	salary.set_value_no_signal(float(draft.get("salary", quote.get("salary", 1000))))
	fee.set_value_no_signal(float(draft.get("fee", quote.get("fee", 0))))
	# A planning hypothesis is bounded to three seasons. An unavailable real
	# renewal quote can require four years; it must not expand this control.
	years.min_value = 1.0
	years.max_value = 3.0
	# Sans brouillon, la durée affichée reste : jamais un retour silencieux à une saison.
	years.set_value_no_signal(clampf(float(draft.get("years", years.value)), 1.0, 3.0))

func _candidate_terms() -> Dictionary:
	return {"years":int(years.value), "salary":int(salary.value), "fee":int(fee.value)}

static func _draft_key(kind: String, player_id: String) -> String:
	return kind + ":" + player_id

static func solder_hypothese(application: Control, acceptee: bool) -> void:
	var operation: Dictionary = application.get_meta(META_HYPOTHESE_ENVOYEE, {})
	if operation.is_empty(): return
	application.remove_meta(META_HYPOTHESE_ENVOYEE)
	if not acceptee: return
	var drafts: Dictionary = application.management_ui.get("planning_scenario_drafts", {})
	var key := _draft_key(str(operation.kind), str(operation.playerId))
	var draft: Dictionary = drafts.get(key, {})
	if not draft.is_empty() and draft.years == operation.years and draft.salary == operation.salary and draft.fee == operation.fee:
		drafts.erase(key)
