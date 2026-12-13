extends SceneTree
## Renforts d'urgence : LineupCover.confirm ouvre la confirmation, « Confirmer » signe le devis (moteur Node réel).
const Cover = preload("res://ui/lineup_cover.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

func buttons(node: Node, out: Array) -> void:
	if node is Button and node.is_visible_in_tree() and (node as Button).text.strip_edges().to_upper() == "CONFIRMER": out.append(node)
	for child in node.get_children(true): buttons(child, out)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_RENFORTS_SAUVEGARDE"))}); await wait_model()
	var quote: Dictionary = Cover.data(app)
	var slots: Array = quote.get("slots", [])
	check(slots.size() >= 1 and int(quote.get("places", 0)) >= slots.size(), "Devis de renforts dans le modèle du jeu")
	var avant := {}
	for p: Dictionary in app.model.squad: avant[str(p.id)] = true
	var masse_avant := int(app.model.finance.wage)
	Cover.confirm(app, quote)
	for i in 10: await process_frame
	var found: Array = []
	buttons(root, found)
	check(found.size() == 1, "Une confirmation « Confirmer » ouverte (%d)" % found.size())
	if found.size() == 1:
		(found[0] as Button).pressed.emit()
		for i in 5: await process_frame
		await wait_model()
		var nouveaux: Array = []
		for p: Dictionary in app.model.squad:
			if not avant.has(str(p.id)): nouveaux.append(p)
		check(nouveaux.size() == slots.size(), "Contrats signés : %d pour %d places" % [nouveaux.size(), slots.size()])
		var total := int(app.model.finance.wage) - masse_avant
		check(total == int(quote.totalWeeklySalary), "Salaires signés = devis (%d / %d)" % [total, int(quote.totalWeeklySalary)])
	print("RENFORTS_SIGNATURE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.closing = true
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)
