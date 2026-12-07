extends SceneTree
## Ancien direct (projection du vrai moteur, tests/godot-equipe-ancien-direct.cjs) : la fenêtre Équipe estompe le banc
## comme main (origin/main, match_equipe_composition.gd, _banc) : une tuile n'est en clair que si le moteur l'autorise
## au poste choisi (`inIds`) et qu'elle peut entrer. Hors pause, `inIds` est vide : tout le banc est estompé.
const FenetreEquipe = preload("res://ui/contextual/match_equipe.gd")
const Pastilles = preload("res://ui/contextual/match_banc_pastilles.gd")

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
	var projections: Variant = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_EQUIPE_ANCIEN")))
	if not projections is Dictionary or not projections.has("enJeu") or not projections.has("enPause"):
		printerr("Projections de l'ancien direct absentes.")
		quit(1)
		return
	var app := Application.new()
	root.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var equipe := FenetreEquipe.new()
	equipe.app = app
	app.add_child(equipe)
	equipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var estompes_pause := 0
	var clairs_pause := 0
	for phase: String in ["enJeu", "enPause"]:
		var direct: Dictionary = projections[phase]
		verifier(bool(direct.get("ancienBanc", false)), phase + " : ancien direct signalé")
		app.model = {"live": direct}
		equipe.update_frame(app.model)
		equipe.ouvrir("composition", 1)  # poste de talonneur choisi
		var autorises: Array = []
		for option: Variant in direct.substitutions:
			if int(option.slot) == 1: autorises = option.inIds
		for joueur: Dictionary in direct.reserves:
			var id := str(joueur.id)
			var tuile := equipe.tuiles.get(id) as Button
			verifier(tuile != null, "%s : tuile %s" % [phase, id])
			if tuile == null: continue
			# Règle de main : autorisé au poste choisi par le moteur ET peut entrer.
			var attendu := autorises.any(func(x: Variant) -> bool: return str(x) == id) and bool(Pastilles.etat_dispo(joueur, direct).peut_entrer)
			verifier(bool(tuile.get_meta("eligible")) == attendu, "%s : %s %s comme sur main" % [phase, id, "en clair" if attendu else "estompé"])
			verifier(is_equal_approx(tuile.modulate.a, 1.0 if attendu else 0.4), "%s : opacité de %s (%.2f) comme sur main" % [phase, id, tuile.modulate.a])
			if phase == "enPause" and str(joueur.get("dispo", "dispo")) == "dispo":
				if attendu: clairs_pause += 1
				else: estompes_pause += 1
	verifier(clairs_pause > 0 and estompes_pause > 0, "en pause : remplaçants prêts en clair (%d) et prêts hors poste estompés (%d)" % [clairs_pause, estompes_pause])
	if echecs.is_empty(): print("EQUIPE_ANCIEN_DIRECT OK")
	quit(0 if echecs.is_empty() else 1)
