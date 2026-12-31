extends SceneTree

class Host extends Control:
	signal model_changed(model: Dictionary)
	var model: Dictionary
	var bridge: Node
	var management_ui: Dictionary = {}
	var calls: Array = []
	func _command(command: String, payload: Dictionary) -> void:
		calls.append({"command":command,"payload":payload})

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if not FileAccess.file_exists("res://ui/manager_planning.gd"):
		push_error("Atelier du manager absent")
		quit(1)
		return
	var host := Host.new()
	host.model = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_MANAGER_PLANNING_MODEL")))
	host.bridge = host
	root.add_child(host)
	root.size = Vector2i(1280, 720)
	host.model.squad[0]["renewal"] = {"salary":9000,"fee":18000,"minYears":4,"maxYears":3,"available":false}
	var before := JSON.stringify(host.model)
	# L'essai des contrats vit dans le Planificateur depuis le 31/12/2026 : on l'embarque directement. Les trois rencontres et
	# l'objectif, refaits, sont contrôlés dans le vrai jeu par tests/godot-preparer-suite.gd.
	var page := Control.new()
	root.add_child(page)
	page.size = Vector2(1180, 700)
	var panel = load("res://ui/manager_planning.gd").embed(host, page)
	await process_frame
	await process_frame
	assert(host.calls.is_empty())
	assert((panel.find_child("PlannerCandidate", true, false) as OptionButton).item_count > 1)
	assert(panel.find_child("PlannerScenarioAdd", true, false) != null)
	assert(panel.find_child("PlannerHorizon", true, false) != null)
	if panel.years.min_value != 1 or panel.years.max_value != 3 or panel.years.value > 3:
		push_error("Une hypothèse reste bornée à trois saisons malgré une prolongation réelle indisponible")
		quit(1)
		return
	(panel.find_child("PlannerScenarioAdd", true, false) as Button).pressed.emit()
	assert(host.calls[-1].command == "manager_plan_scenario")
	assert(host.calls[-1].payload.operations[0].years >= 1 and host.calls[-1].payload.operations[0].years <= 3)
	assert(JSON.stringify(host.model) == before)
	assert(panel.size.x <= root.size.x and panel.size.y <= root.size.y)
	print("Essai des contrats Godot : commande d’intention et lecture pure PASS")
	panel.queue_free()
	host.queue_free()
	await process_frame
	quit(0)
