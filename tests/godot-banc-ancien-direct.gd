extends SceneTree
## Ancien direct en pause (projection du vrai moteur, tests/godot-banc-ancien-direct.cjs) : pilier désigné, chaque
## remplaçant prêt garde sa ligne active et son lien de fiche, comme sur main.
const EntreDeux = preload("res://ui/contextual/match_between.gd")

class Application extends Control:
	var model: Dictionary = {}
	var waiting := false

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
	if not projections is Dictionary or not projections.has("enPause"):
		printerr("Projection de l'ancien direct absente.")
		quit(1)
		return
	var app := Application.new()
	root.add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var entre_deux := EntreDeux.new()
	app.add_child(entre_deux)
	entre_deux.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var direct: Dictionary = projections.enPause
	app.model = {"live": direct}
	entre_deux.update_frame({}, direct, direct.get("direct", {}), func(_couleur): pass)
	verifier(entre_deux.changement_poste == 0, "le n° 1 fatigué est désigné comme sortant")
	var pretes := 0
	for i in direct.reserves.size():
		var joueur: Dictionary = direct.reserves[i]
		if str(joueur.get("dispo", "dispo")) != "dispo": continue
		pretes += 1
		var id := str(joueur.id)
		var ligne := entre_deux.banc.find_child("MatchBetweenBench%d" % (16 + i), true, false) as Button
		verifier(ligne != null and ligne.get_meta("player_id") == id, "ligne du banc %s" % id)
		if ligne == null: continue
		verifier(str(ligne.get_meta("etat_dispo", "")) != "non_qualifie", "%s : pas d'état « Pas 1re ligne » en ancien direct" % id)
		verifier(not bool(ligne.get_meta("indisponible", false)), "%s : remplaçant prêt non estompé" % id)
		verifier(not ligne.disabled and ligne.mouse_behavior_recursive != Control.MOUSE_BEHAVIOR_DISABLED, "%s : ligne et lien de fiche actifs" % id)
	verifier(pretes > 3, "remplaçants prêts sur le banc")
	if echecs.is_empty(): print("BANC_ANCIEN_DIRECT OK")
	quit(0 if echecs.is_empty() else 1)
