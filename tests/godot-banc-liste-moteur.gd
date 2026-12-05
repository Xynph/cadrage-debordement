extends SceneTree
## La projection de la même carrière Monde est enregistrée en jeu puis en pause par le lanceur Node.
const EntreDeux = preload("res://ui/contextual/match_between.gd")
const FenetreEquipe = preload("res://ui/contextual/match_equipe.gd")

class Application extends Control:
	var model: Dictionary = {}
	var waiting := false
	# Lus par match_equipe.gd (_process) depuis la reprise après coupure (#1533), comme main.gd.
	var closing := false
	var connection_error := false

	func _command(_nom: String, _charge: Dictionary = {}) -> bool:
		return false

var echecs: Array[String] = []

func _initialize() -> void:
	call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	if not ok:
		echecs.append(message)
		printerr(message)

func executer() -> void:
	var projections: Variant = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_BANC_LISTE")))
	if not projections is Dictionary or not projections.has("enJeu") or not projections.has("enPause"):
		printerr("Projections Monde en jeu et en pause absentes.")
		quit(1)
		return

	var app := Application.new()
	root.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var entre_deux := EntreDeux.new()
	app.add_child(entre_deux)
	entre_deux.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var equipe := FenetreEquipe.new()
	equipe.app = app
	app.add_child(equipe)
	# La pause ouvre les commandes. La même liste de joueurs doit déjà être lisible dans le direct en cours.
	var autorises: Array = projections.enPause.substitutions[0].inIds
	for phase: String in ["enJeu", "enPause"]:
		var direct: Dictionary = projections[phase]
		app.model = {"live": direct}
		entre_deux.update_frame({}, direct, direct.get("direct", {}), func(_couleur): pass)
		equipe.update_frame(app.model)
		equipe.ouvrir("composition", 0)
		verifier(entre_deux.changement_poste == 0, phase + " : le n° 1 fatigué est désigné comme sortant")
		for i in direct.reserves.size():
			var id := str(direct.reserves[i].id)
			var autorise := autorises.has(id)
			var ligne := entre_deux.banc.find_child("MatchBetweenBench%d" % (16 + i), true, false) as Button
			var tuile := equipe.tuiles.get(id) as Button
			verifier(ligne != null and ligne.get_meta("player_id") == id and bool(ligne.get_meta("indisponible", false)) == not autorise, "%s : banc 2D du n° 1, %s" % [phase, id])
			# En jeu, la disponibilité reste lisible (`disabled`), mais la tuile n'est en clair qu'en pause, comme main
			# (godot-career-final-fixes : « Running match disables selected vacant entrant »).
			var en_clair := autorise and phase == "enPause"
			verifier(tuile != null and tuile.disabled == not autorise and bool(tuile.get_meta("eligible")) == en_clair, "%s : fenêtre Équipe au n° 1, %s" % [phase, id])

	if echecs.is_empty(): print("BANC_LISTE_MOTEUR OK")
	quit(0 if echecs.is_empty() else 1)
