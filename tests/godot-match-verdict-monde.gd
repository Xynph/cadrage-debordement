extends SceneTree

const ApresMatch = preload("res://ui/contextual/apres_match.gd")
var echecs := 0

func _initialize() -> void:
	call_deferred("_tester")

func verifier(ok: bool, raison: String) -> void:
	if not ok:
		echecs += 1
		printerr(raison)

func _tester() -> void:
	var fin: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_MATCH_TEST_VERDICT")))
	var bilan := ApresMatch.new()
	root.add_child(bilan)
	bilan.update_frame(fin)
	var verdict := bilan.find_child("ApresMatchVerdict", true, false) as Label
	var titre := bilan.find_child("ApresMatchPourquoiTitre", true, false) as Label
	var gagne: bool = fin.live.decision.winner == fin.club.id
	verifier(verdict != null and verdict.text == ("VICTOIRE" if gagne else "DÉFAITE"), "Issue du club au bandeau")
	verifier(titre != null and titre.text.contains("TIRS AU BUT"), "Motif du départage dans le bilan")
	bilan.free()
	if echecs == 0: print("Verdict du bilan Godot PASS")
	quit(0 if echecs == 0 else 1)
