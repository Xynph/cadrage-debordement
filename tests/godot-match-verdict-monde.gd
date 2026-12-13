extends SceneTree

const ApresMatch = preload("res://ui/contextual/apres_match.gd")
var echecs := 0

func _initialize() -> void:
	call_deferred("_tester")

func verifier(ok: bool, raison: String) -> void:
	if not ok:
		echecs += 1
		printerr(raison)

func _verifier_phrase(bilan: ApresMatch, attendue: String, contexte: String) -> void:
	var phrase := bilan.find_child("ApresMatchGabiPhrase", true, false) as Label
	verifier(phrase != null and phrase.text == attendue,
		"Gabi (%s) : attendu « %s », reçu %s" % [contexte, attendue, phrase.text if phrase != null else "aucune bulle"])

## Variantes de projection pour éprouver la bulle, indépendamment du calendrier et du moteur de match.
func _projection_gabi(base: Dictionary, phase: String, gagne: bool) -> Dictionary:
	var projection := base.duplicate(true)
	var live: Dictionary = projection["live"]
	var paire: Array = live["pair"]
	var camp := paire.find(projection["club"]["id"])
	var camp_gagnant := camp if gagne else 1 - camp
	projection["next"]["phase"] = phase
	live["score"] = [12, 9] if camp_gagnant == 0 else [9, 12]
	live["decision"] = {"kind": "score", "winner": paire[camp_gagnant]}
	live["direct"]["hommeDuMatch"] = null
	live["direct"]["pourquoi"]["issue"] = "victoire" if gagne else "defaite"
	live["direct"]["pourquoi"]["raisons"] = []
	return projection

func _tester_gabi(bilan: ApresMatch, fin: Dictionary, gagne_aux_tirs: bool) -> void:
	var quart := fin.duplicate(true)
	quart["next"]["phase"] = "quarter"
	bilan.update_frame(quart)
	_verifier_phrase(bilan, "On passe au tour suivant." if gagne_aux_tirs else "On sort de la course au titre.", "quart aux tirs au but")
	# Écran « Bilan en chiffres » (08/12/2026) : le chantier de Gabi tient en une puce ; sans raison du moteur, rien d'alarmant.
	var championnat := "Rien d’alarmant"
	var cas: Array = [
		["barrage", false, "On sort de la course au titre."],
		["r16", true, "On passe au tour suivant."],
		["quarter", false, "On sort de la course au titre."],
		["elimination", true, "On passe au tour suivant."],
		["semi", true, "On passe au tour suivant."],
		["final", true, "On l’a fait. Le titre est à nous !"],
		["final", false, "Le titre nous échappe. Ça fait mal."],
		["league", false, championnat],
		["pool", false, championnat],
		["third-place", true, "On finit troisièmes."],
		["third-place", false, "La troisième place nous échappe."],
		["access", true, "On monte. Le groupe l’a mérité !", "access", "accession"],
		["access", false, "La montée nous échappe.", "access-nationale", "nationale"],
		["access", true, "On a tenu. On reste dans la division.", "access-nationale", "accession"],
		["access", false, "On perd le barrage. On descend.", "access", "elite"],
	]
	for ligne: Array in cas:
		var projection := _projection_gabi(fin, str(ligne[0]), bool(ligne[1]))
		if ligne.size() == 5:
			projection["next"]["competitionId"] = ligne[3]
			projection["meta"]["leagueId"] = ligne[4]
		bilan.update_frame(projection)
		_verifier_phrase(bilan, str(ligne[2]), "%s, victoire %s" % [ligne[0], ligne[1]])
	var japon := _projection_gabi(fin, "promotion", false)
	japon["next"]["competitionId"] = "jlo-d1-d2"
	japon["meta"]["leagueId"] = "jlo-d2"
	japon["next"]["round"] = 0
	bilan.update_frame(japon)
	_verifier_phrase(bilan, "On a encore le retour à jouer.", "barrage japonais aller")
	japon["next"]["round"] = 1
	bilan.update_frame(japon)
	_verifier_phrase(bilan, "Le barrage est terminé.", "retour japonais en l’absence du vainqueur du barrage")
	japon["live"]["promotionWinner"] = japon["club"]["id"]
	bilan.update_frame(japon)
	_verifier_phrase(bilan, "On monte. Le groupe l’a mérité !", "barrage japonais gagné malgré la manche retour perdue")

func _tester() -> void:
	var fin: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_MATCH_TEST_VERDICT")))
	var bilan := ApresMatch.new()
	root.add_child(bilan)
	bilan.update_frame(fin)
	var verdict := bilan.find_child("ApresMatchVerdict", true, false) as Label
	var titre := bilan.find_child("ApresMatchDepartage", true, false) as Label
	var gagne: bool = fin.live.decision.winner == fin.club.id
	verifier(verdict != null and verdict.text == ("VICTOIRE" if gagne else "DÉFAITE"), "Issue du club au bandeau")
	verifier(titre != null and titre.text.contains("TIRS AU BUT"), "Motif du départage dans le bilan")
	_tester_gabi(bilan, fin, gagne)
	# Tour à élimination : qualification ou élimination ; finale : le verdict du bandeau suffit, le départage dit le motif.
	for cas_titre: Array in [["quarter", "QUALIFICATION " if gagne else "ÉLIMINATION "], ["final", ""]]:
		var projection := fin.duplicate(true)
		projection["next"]["phase"] = cas_titre[0]
		bilan.update_frame(projection)
		var intitule := bilan.find_child("ApresMatchDepartage", true, false) as Label
		var tour_ecrit: bool = intitule != null and (intitule.text.begins_with("QUALIFICATION") or intitule.text.begins_with("ÉLIMINATION"))
		verifier(intitule != null and intitule.text.begins_with(cas_titre[1]) and intitule.text.contains("TIRS AU BUT") and tour_ecrit != str(cas_titre[1]).is_empty(),
			"Titre du départage (%s) : attendu « %s… », reçu %s" % [cas_titre[0], cas_titre[1], intitule.text if intitule != null else "aucun titre"])
	bilan.free()
	if echecs == 0: print("Verdict du bilan Godot PASS")
	quit(0 if echecs == 0 else 1)
