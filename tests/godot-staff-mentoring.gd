extends SceneTree
## Entrée « Mentorat des jeunes » du Staff et vie du choix de l'atelier : un refus le garde, une affectation acceptée le
## vide. L'écran lui-même est vérifié par godot-mentorat-ecran.gd.
const Career = preload("res://ui/staff_career_view.gd")
const Pages = preload("res://ui/immersive08/club_pages.gd")
class App extends Control:
	var model := {}
	var management_ui := {}
	var route := "Staff"
	func _navigate(cible: String, _a: bool = false, _b: bool = false) -> void: route = cible
	var root_content: Control = self
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var app := App.new()
	root.add_child(app)
	app.model = {"clubLife": {"staffMentoring": {"available": true, "enabled": true, "assignments": [{}]}}}
	var parent := VBoxContainer.new()
	app.add_child(parent)
	Career._mentoring(app, parent)
	var open: Button = parent.find_child("StaffMentoringOpen", true, false)
	assert(open != null and open.text.contains("1 duo"))
	open.pressed.emit()
	assert(Pages.actuelle(app) == "mentorat")
	app.management_ui.club_page.merge({"staffId": "mentor:test", "playerId": "young:test"})
	assert(Pages.actuelle(app) == "mentorat" and app.management_ui.club_page.staffId == "mentor:test")
	assert(Pages.apres_affectation(app))
	assert(not app.management_ui.club_page.has("staffId") and not app.management_ui.club_page.has("playerId"))
	app.route = "Bureau"
	assert(not Pages.apres_affectation(app))
	print("STAFF_MENTORING_UI_PASS: entrée, page et choix vidé après acceptation")
	app.free()
	quit(0)
