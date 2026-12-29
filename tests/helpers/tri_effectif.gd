extends SceneTree
## Socle commun des deux suites du tri de l'Effectif : règles de tri sans carrière (godot-effectif-tri-regles) et vrai
## tableau en carrière Monde (godot-squad-column-sort). Lanceur : tests/helpers/tri-effectif.cjs.
const Squad = preload("res://ui/immersive08/squad_canvas.gd")
const U = preload("res://ui/management_state.gd")
var checks := 0
var failures: Array[String] = []
var labels: Array[String] = []
var output := OS.get_environment("CD_SQUAD_SORT_OUTPUT")

func _initialize() -> void: call_deferred("run")
func run() -> void: pass
func check(value: bool,message: String) -> void:
	checks += 1
	labels.append(message)
	if not value: failures.append(message); printerr("FAIL: ",message)

func write_report(extra: Dictionary = {}) -> void:
	var report := {"checks":checks,"failures":failures,"labels":labels,"display":DisplayServer.get_name()}
	report.merge(extra)
	var file := FileAccess.open(output.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "));file.close()
	print("EFFECTIF TRI : %d contrôles ; %d échecs" % [checks,failures.size()])
