extends RefCounted
## Championnats suivis « comme Football Manager » : chaque championnat du Monde est en
## « Détail complet » (moteur de match complet) ou en « Consultation » (résultats et
## classements), avec la « Vitesse de jeu estimée » en 5 étoiles pour cette machine. Le
## moteur fournit le banc d'essai, le tableau des coûts et le choix automatique ;
## l'interface additionne seulement ce tableau quand on coche ou décoche.
const G = preload("res://ui/carnet_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const Club = preload("res://ui/club_views.gd")
const SELECTION := "creation_detailed_leagues"
const REQUESTED := "league_benchmark_requested"
const REFUSED := "league_benchmark_refused"
const CACHE := "league_benchmark"
# Borne du protocole league_benchmark dans native/engine/worker.cjs.
const MACHINE_MAX := 4096
const ORDER := ["elite", "accession", "nationale", "prem", "champ", "urc", "srp", "jlo-d1", "jlo-d2"]

## Machine : cœurs logiques et mémoire physique (Go), lus par Godot au lancement.
static func machine() -> Dictionary:
	var result := {"cores": OS.get_processor_count()}
	var physical := float(OS.get_memory_info().get("physical", -1))
	if physical > 0: result["memoryGb"] = snappedf(physical / 1073741824.0, 0.1)
	return result

## Dernier banc d'essai reçu du moteur (mis en cache côté moteur dans le profil).
static func benchmark(app: Control) -> Dictionary:
	if app.waiting and app.last_command == "league_benchmark": return {}
	var bench: Variant = app.model.get("meta", {}).get("leagueBenchmark")
	if bench is Dictionary and bench.get("costs") is Dictionary: app.management_ui[CACHE] = bench.duplicate(true)
	var cached: Variant = app.management_ui.get(CACHE, {})
	return cached if cached is Dictionary else {}

static func request_benchmark(app: Control, refresh: bool = false) -> void:
	# Une page construite pendant une autre commande redemandera la mesure au prochain rendu.
	if app.waiting or app.connection_error: return
	if not refresh and (bool(app.management_ui.get(REQUESTED, false)) or not benchmark(app).is_empty()): return
	app.management_ui[REQUESTED] = true
	var payload := machine()
	if refresh:
		payload["refresh"] = true
		_send_benchmark(app.get_instance_id(), payload)
	else:
		# Jamais pendant la construction de la page : la réponse la reconstruit.
		_send_benchmark.call_deferred(app.get_instance_id(), payload)

static func _send_benchmark(app_id: int, payload: Dictionary) -> void:
	var app := instance_from_id(app_id) as Control
	if app != null and not app.is_queued_for_deletion() and app.is_inside_tree():
		payload["cores"] = clampi(int(payload["cores"]), 0, MACHINE_MAX)
		if payload.has("memoryGb"):
			payload["memoryGb"] = clampf(float(payload["memoryGb"]), 0.0, float(MACHINE_MAX))
		if not app._command("league_benchmark", payload): app.management_ui.erase(REQUESTED)

## Les fenêtres et les Réglages du direct peuvent rester en place après la réponse.
static func watch_benchmark(app: Control, owner: Node, refresh: Callable) -> void:
	var bridge: NativeEngineBridge = app.bridge
	if not is_instance_valid(bridge): return
	var update := func(model: Dictionary):
		if model.get("meta", {}).has("leagueBenchmark"): refresh.call()
		else: request_benchmark(app)
	bridge.model_changed.connect(update)
	owner.tree_exiting.connect(func():
		if is_instance_valid(bridge) and bridge.model_changed.is_connected(update): bridge.model_changed.disconnect(update), CONNECT_ONE_SHOT)

static func league_name(app: Control, id: String) -> String:
	var identity: Dictionary = app.pack_manager.competition(id, "creation") if app.pack_manager.has_method("competition") else {}
	return str(identity.get("name", Club.competition_name(id)))

## Championnats du Monde présents dans le catalogue de création, dans l'ordre du jeu.
static func leagues(app: Control, catalogue: Array) -> Array:
	var counts := {}
	for club: Dictionary in catalogue:
		var division := str(club.get("division", ""))
		if not division.is_empty(): counts[division] = int(counts.get(division, 0)) + 1
	var result: Array = []
	for id: String in ORDER:
		if counts.has(id): result.append({"id":id, "clubs":counts[id], "name":league_name(app, id)})
	return result

static func ordered(ids: Array, all: Array) -> Array:
	var result: Array = []
	for league: Dictionary in all:
		if league.id in ids: result.append(league.id)
	return result

## Choix automatique selon la machine (calculé par le moteur, league-detail.cjs autoChoice) :
## le championnat du club, puis ceux de son pays, puis les autres, tant que la vitesse
## estimée garde la cible d'étoiles (4). Sans mesure : le championnat du club seul.
static func auto_for(own: String, all: Array, costs: Dictionary) -> Array:
	var auto: Variant = costs.get("auto", {}).get(own) if costs.get("auto") is Dictionary else null
	var ids: Array = auto if auto is Array else []
	return ordered(ids + [own], all)

static func selected(app: Control, club: Dictionary, all: Array) -> Array:
	# Une carrière de sélectionneur seul n'a pas de club à présélectionner.
	if club.is_empty() and not app.management_ui.has(SELECTION):
		return auto_for("", all, benchmark(app).get("costs", {}))
	var ids: Array = app.management_ui.get(SELECTION, club.get("defaultDetailedLeagues", []))
	return ordered(ids + [str(club.get("division", ""))], all)

## Estimation : coût fixe de la saison plus le surcoût de chaque championnat détaillé.
## `stars` : premier cran (5 étoiles d'abord) dont la semaine reste sous le seuil.
static func estimate(costs: Dictionary, ids: Array) -> Dictionary:
	if costs.is_empty(): return {}
	var season := float(costs.get("baseSeasonMs", 0))
	var table: Dictionary = costs.get("leagues", {})
	for id: String in table:
		if id in ids: season += float(table[id].get("extraDetailedMs", 0))
	var weeks := maxi(1, int(costs.get("weeks", 46)))
	var week := season / weeks
	var levels: Array = costs.get("levels", [])
	var level: Dictionary = {}
	for candidate: Dictionary in levels:
		level = candidate
		var limit: Variant = candidate.get("belowWeekMs")
		if limit == null or week < float(limit): break
	return {"level":level, "stars":int(level.get("stars", 0))}

## Couleur d'état du carnet (succès, alerte, danger) : aucune couleur propre à la jauge.
## `dark` : mêmes états aux couleurs du thème sombre (écran Options de carrière).
static func state_color(level: Dictionary, dark: bool = false) -> Color:
	match str(level.get("state", "")):
		"succes": return C.MINT if dark else G.GOOD
		"alerte": return C.GOLD if dark else G.GOLD
		"danger": return C.ALERT if dark else G.ALERT
	return C.MUTED if dark else G.MUTED

## Le titre et les cinq emplacements restent en place avant et après le résultat.
static func gauge(parent: Node, app: Control, ids: Array, dark: bool = false, compact: bool = false, caption: Label = null) -> Callable:
	var single_line := dark and compact
	var block: BoxContainer = C.h(10) if single_line else (C.v(6) if dark else G.v(5))
	block.name = "LeagueDetailGauge"
	parent.add_child(block)
	if caption == null:
		if single_line:
			caption = C.label("Vitesse estimée", 19, C.GOLD, true, 700)
		else:
			caption = C.label("Vitesse de jeu estimée", 20, C.GOLD, true, 700) if dark else G.label("VITESSE DE JEU ESTIMÉE", 11, G.MUTED)
	if single_line:
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	block.add_child(caption)
	var row := C.h(1 if single_line else 3) if dark else G.h(2)
	row.name = "LeagueDetailStars"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(row)
	var muted := Color(C.MUTED, .55) if dark else G.LINE
	for i in 5:
		var star := C.label("☆", 26 if single_line else 38, muted, true, 700) if dark else G.label("☆", 24, muted, true)
		star.name = "Star%d" % (i + 1)
		star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var font := star.get_theme_font("font")
		var size := star.get_theme_font_size("font_size")
		var full_width := font.get_string_size("★", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var empty_width := font.get_string_size("☆", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		star.custom_minimum_size.x = ceilf(maxf(full_width, empty_width))
		row.add_child(star)
	var refresh := func():
		var result := estimate(benchmark(app).get("costs", {}), ids)
		var stars := int(result.get("stars", 0))
		var tint := state_color(result.get("level", {}), dark)
		row.set_meta("stars", stars)
		for star: Label in row.get_children():
			var filled := star.get_index() < stars
			star.text = "★" if filled else "☆"
			star.add_theme_color_override("font_color", tint if filled else muted)
	refresh.call()
	return refresh

## Encart de la page de création : résumé, jauge et accès au choix détaillé.
## `dark` : contenu posé directement dans `parent` (section sombre de l'écran Options de carrière),
## textes du thème sombre ; le bouton rend la main à l'appelant pour son style.
static func summary(app: Control, parent: Node, club: Dictionary, catalogue: Array, dark: bool = false) -> Button:
	var all := leagues(app, catalogue)
	if all.size() < 2: return null
	request_benchmark(app)
	var ids := selected(app, club, all)
	if dark:
		var names := PackedStringArray()
		for league: Dictionary in all:
			if league.id in ids: names.append(str(league.name))
		var count := C.label("%d en détail complet sur %d · les autres en consultation" % [ids.size(), all.size()], 22, C.IVORY, false, 600)
		count.name = "CreationLeagueDetailCount"
		parent.add_child(count)
		var followed := C.wrap("En détail : " + ", ".join(names) + ".", 19, C.MUTED)
		followed.name = "CreationLeagueDetailNames"
		parent.add_child(followed)
		gauge(parent, app, ids, true)
		var choose := G.button("Choisir les championnats…", func(): open(app, club, catalogue))
		choose.name = "CreationLeagueDetailOpen"
		choose.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		parent.add_child(choose)
		return choose
	var box := G.card(parent, G.GOLD)
	box.name = "CreationLeagueDetail"
	box.add_child(G.label("CHAMPIONNATS SUIVIS", 11, G.MUTED))
	box.add_child(G.wrap("%d en détail complet sur %d · les autres en consultation." % [ids.size(), all.size()], 13, G.INK))
	gauge(box, app, ids)
	var open_button := G.button("Choisir les championnats…", func(): open(app, club, catalogue))
	open_button.name = "CreationLeagueDetailOpen"
	box.add_child(open_button)
	return open_button

## Écran Options de carrière : bascule un championnat entre détail complet et consultation
## (le championnat du club reste toujours en détail), puis reconstruit la page.
static func toggle(app: Control, club: Dictionary, catalogue: Array, id: String) -> void:
	if id == club.get("division"): return
	var all := leagues(app, catalogue)
	var ids := selected(app, club, all)
	if id in ids: ids.erase(id)
	else: ids.append(id)
	app.management_ui[SELECTION] = ordered(ids, all)
	app._render(false)

## Raccourcis de l'écran Options : « auto » (choix selon le PC), « all » (tout en détail), « own » (seulement le club).
static func preset(app: Control, own: String, catalogue: Array, kind: String) -> void:
	var all := leagues(app, catalogue)
	if kind == "auto":
		app.management_ui[SELECTION] = auto_for(own, all, benchmark(app).get("costs", {}))
	else:
		app.management_ui[SELECTION] = all.map(func(league: Dictionary): return str(league.id)) if kind == "all" else ([own] if not own.is_empty() else [])
	app._render(false)

## Liste envoyée à new_career (le moteur ajoute de toute façon le championnat du club).
static func payload(app: Control, club: Dictionary, catalogue: Array) -> Array:
	return selected(app, club, leagues(app, catalogue))

## Fenêtre de choix. `career` : la carrière existe déjà (Paramètres), le choix vaut à partir
## de la semaine suivante.
static func open(app: Control, club: Dictionary, catalogue: Array, career: Dictionary = {}) -> void:
	var existing := app.get_node_or_null("LeagueDetailDialog")
	if existing != null:
		app.remove_child(existing)
		existing.queue_free()
	var all: Array = []
	var chosen: Array = []
	var own := str(club.get("division", "")) if career.is_empty() else str(career.get("own", ""))
	if career.is_empty():
		all = leagues(app, catalogue)
		chosen = selected(app, club, all)
	else:
		for league: Dictionary in career.get("leagues", []):
			all.append({"id":str(league.id), "clubs":int(league.get("clubs", 0)), "name":str(league.get("name", league.id))})
			if bool(league.get("next", league.get("detailed", true))): chosen.append(str(league.id))
	var dialog := AcceptDialog.new()
	dialog.name = "LeagueDetailDialog"
	dialog.title = "Championnats suivis"
	app._prepare_dialog(dialog, 760)
	dialog.get_ok_button().text = "Valider" if career.is_empty() else "Appliquer dès la semaine prochaine"
	var body := G.panel(dialog)
	body.add_child(G.label("SUIVI DU RUGBY MONDIAL", 11, G.MUTED))
	body.add_child(G.wrap("En détail complet, ta cellule d’analyse décortique chaque rencontre : statistiques et notes des joueurs, équipe-type, feuilles de match complètes. En consultation, tu reçois les scores, les classements, les blessures et l’évolution des joueurs, sans notes individuelles ni feuilles de match : le monde avance bien plus vite.", 13, G.INK))
	body.add_child(G.wrap("Toujours en détail complet : ton championnat, tes coupes d’Europe, les phases finales et les clubs des joueurs que tu suis au recrutement.", 13, G.GOLD))
	if not career.is_empty():
		body.add_child(G.wrap("Le changement prend effet à partir de la semaine prochaine. Un championnat passé en consultation garde ses résultats, mais ses notes de joueurs s’arrêtent là.", 13, G.GOLD))
	var gauge_box := G.v(4)
	body.add_child(gauge_box)
	request_benchmark(app)
	var refresh := gauge(gauge_box, app, chosen, true)
	body.add_child(G.separator())
	var list := G.v(2)
	list.name = "LeagueDetailList"
	body.add_child(list)
	var checks := {}
	for league: Dictionary in all:
		var row := G.h(10)
		list.add_child(row)
		var check := CheckBox.new()
		check.name = "LeagueDetail_" + str(league.id)
		check.text = "%s · %d clubs" % [league.name, int(league.clubs)]
		check.button_pressed = league.id in chosen
		check.disabled = league.id == own
		check.add_theme_font_size_override("font_size", 14)
		# Couleurs du thème de la fenêtre (encre claire, grisé pour le championnat verrouillé) :
		# une encre forcée ici restait sombre sur le fond sombre des fenêtres du jeu.
		G.fill(check)
		row.add_child(check)
		var tag := G.label("", 11, G.MUTED)
		row.add_child(tag)
		var paint := func(on: bool):
			tag.text = "TON CHAMPIONNAT" if league.id == own else ("DÉTAIL COMPLET" if on else "CONSULTATION")
			tag.add_theme_color_override("font_color", G.GOOD if on else G.MUTED)
		paint.call(check.button_pressed)
		checks[league.id] = check
		check.toggled.connect(func(on: bool):
			if on and league.id not in chosen: chosen.append(league.id)
			elif not on: chosen.erase(league.id)
			var sorted := ordered(chosen, all)
			chosen.clear()
			chosen.append_array(sorted)
			paint.call(on)
			refresh.call())
	var shortcuts := G.h(8)
	body.add_child(shortcuts)
	var set_all := func(on: bool):
		for id: String in checks:
			if id != own: checks[id].button_pressed = on
	var auto := G.button("Choix automatique selon ton PC", func():
		var target := auto_for(own, all, benchmark(app).get("costs", {}))
		for id: String in checks:
			if id != own: checks[id].button_pressed = id in target)
	auto.name = "LeagueDetailAuto"
	shortcuts.add_child(auto)
	shortcuts.add_child(G.button("Tout en détail", set_all.bind(true)))
	shortcuts.add_child(G.button("Seulement mon championnat", set_all.bind(false)))
	var spacer := Control.new()
	G.fill(spacer)
	shortcuts.add_child(spacer)
	var measure := Button.new()
	measure.text = "Mesurer à nouveau"
	measure.name = "LeagueDetailMeasure"
	shortcuts.add_child(measure)
	var update_measure := func():
		auto.disabled = benchmark(app).get("costs", {}).is_empty()
		measure.disabled = app.waiting and app.last_command == "league_benchmark"
		refresh.call()
	measure.pressed.connect(func():
		request_benchmark(app, true)
		update_measure.call())
	update_measure.call()
	watch_benchmark(app, dialog, update_measure)
	dialog.confirmed.connect(func():
		var final := ordered(chosen, all)
		dialog.queue_free()
		if career.is_empty():
			app.management_ui[SELECTION] = final
			app._render(false)
		else:
			app._command("league_detail_set", {"detailed":final}))
	dialog.canceled.connect(dialog.queue_free)
	app.add_child(dialog)
	dialog.popup_centered(Vector2i(760, 640))

## En carrière (Paramètres) : ouvre le choix pour la saison suivante.
static func open_career(app: Control) -> void:
	var projection: Variant = app.model.get("clubLife", {}).get("leagueDetail", {})
	if not projection is Dictionary or not bool(projection.get("available", false)): return
	open(app, {}, [], projection)
