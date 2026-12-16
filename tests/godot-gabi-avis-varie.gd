extends SceneTree
## Retour d'un testeur (16/12/2026) : « Gabi a toujours le même avis ». Sur un vrai modèle de carrière Monde
## (godot-gabi-avis-varie.cjs), même alerte de fatigue : le conseil change d'une semaine à l'autre et selon la
## situation, et il arrive à Gabi de dire le contraire (garder un titulaire avant un gros match).
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

## Deux titulaires à `forme` % sur la feuille, prochain match dans `jours` jours, semaine `semaine`.
func _cas(base: Dictionary, semaine: int, jours: int, forme: int = 58, age: int = 27, rang: int = 9) -> Dictionary:
	var model := base.duplicate(true)
	model.meta.week = semaine
	model.meta.calendarToday = "2026-11-02"
	model.meta.calendarCadence = {"matchReady": jours == 0}
	model.finance.cash = 400000
	var own: Variant = model.club.id
	var next: Dictionary = model.next
	next.date = "2026-11-%02d" % (2 + jours)
	for cote in ["home", "away"]:
		if next[cote].id != own:
			next[cote].rank = rang
			next[cote].standingsOpen = true
			next[cote].played = 10
	var starters: Array = []
	var changes: Array = []
	for slot in [0, 1]:
		var out_id := str(model.selection.slots[slot].playerId)
		var in_id := str(model.selection.slots[15 + slot].playerId)
		for person: Dictionary in model.squad:
			if str(person.id) == out_id:
				person.condition = float(forme)
				person.age = age
		starters.append({"slot": slot, "playerId": out_id, "condition": forme})
		changes.append({"slot": slot, "playerId": in_id, "sortant": out_id, "condition": forme, "entrantCondition": 96})
	model.selection.fatigue = {"threshold": 70, "count": 2, "starters": starters, "changes": changes}
	return model

## Un seul titulaire fatigué dans un groupe frais.
func _seul(base: Dictionary, semaine: int, forme: int, age: int) -> Dictionary:
	var model := _cas(base, semaine, 6)
	var cible := str(model.selection.slots[0].playerId)
	for person: Dictionary in model.squad:
		person.injury = 0
		person.condition = 96.0
		if str(person.id) == cible:
			person.condition = float(forme)
			person.age = age
	return model

func _run() -> void:
	var Avis: GDScript = load("res://guide/gabi_avis.gd")
	var Semaine: GDScript = load("res://guide/gabi_semaine.gd")
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_GABI_VARIE_MODELE")))

	# Loin du match : huit semaines de suite avec la même alerte, le carnet ne rabâche pas.
	var textes: Array = []
	for semaine in range(10, 18):
		var model := _cas(base, semaine, 6)
		var conseil: Dictionary = Semaine.conseil(model, Semaine.prochain_match(model), 6)
		textes.append(str(conseil.get("texte", "")))
		_check(str(conseil.get("action", {}).get("libelle", "")) == "Suivre le conseil", "Semaine %d : conseil avec action" % semaine)
		_check(textes[-1].length() <= 220, "Semaine %d : assez court pour le carnet (%d) : %s" % [semaine, textes[-1].length(), textes[-1]])
	for i in range(1, textes.size()):
		_check(textes[i] != textes[i - 1], "Carnet : deux semaines de suite le même conseil : " + textes[i])
	var distincts := {}
	for texte: String in textes: distincts[texte] = true
	_check(distincts.size() >= 4, "Carnet : au moins quatre conseils en huit semaines (%d)" % distincts.size())

	# Veille de match : l'avis dépend de qui est fatigué et de l'adversaire.
	var situations := {
		"jeune": _cas(base, 12, 1, 66, 20),
		"ancien": _cas(base, 12, 1, 66, 34),
		"gros match": _cas(base, 12, 1, 66, 27, 2),
		"ordinaire": _cas(base, 12, 1, 66, 27, 9),
		"à plat": _cas(base, 12, 1, 46, 27, 2),
	}
	var avis := {}
	for nom: String in situations:
		avis[nom] = str(Avis.fatigue(situations[nom]).get("texte", ""))
		print("GABI ", nom, " : ", avis[nom], " | ", Semaine.conseil(situations[nom], Semaine.prochain_match(situations[nom]), 1).texte)
	var effectifs := {}
	for nom: String in situations: effectifs[str(Avis.avis("Effectif", situations[nom]).texte)] = nom
	_check(effectifs.size() >= 3, "Effectif : l'avis suit la situation (%d)" % effectifs.size())
	# Contraire : avant un des quatre premiers, il garde deux cadres un peu justes au lieu de les sortir.
	var garde: Dictionary = Avis.fatigue(situations["gros match"])
	_check(garde.get("action", {}).is_empty() and str(garde.texte).contains("garder"), "Gros match : Gabi les garderait : " + str(garde.texte))
	var sorti: Dictionary = Avis.fatigue(situations["ordinaire"])
	_check(not sorti.get("action", {}).is_empty(), "Match ordinaire : il les fait souffler")
	_check(not Avis.fatigue(situations["à plat"]).get("action", {}).is_empty(), "À plat : même avant un gros match, il les fait souffler")
	var carnet: Dictionary = Semaine.conseil(situations["gros match"], Semaine.prochain_match(situations["gros match"]), 1)
	_check(str(carnet.texte).contains("garder") and str(carnet.get("action", {}).get("libelle", "")) == "Suivre le conseil", "Carnet : même avis que la bulle : " + str(carnet.texte))

	# Les autres écrans : la même situation ne redonne pas la même phrase la semaine suivante.
	for route: String in ["Effectif", "Préparation", "Bureau"]:
		var a := str(Avis.avis(route, _cas(base, 12, 6)).get("texte", ""))
		var b := str(Avis.avis(route, _cas(base, 13, 6)).get("texte", ""))
		_check(a != b, "%s : même phrase deux semaines de suite : %s" % [route, a])
	# Très bas en condition : jamais de phrase rassurante, quel que soit l'âge.
	for forme in [39, 48, 52]:
		for age in [20, 27]:
			for semaine in range(10, 18):
				var texte := str(Avis.avis("Effectif", _seul(base, semaine, forme, age)).get("texte", ""))
				for rassure: String in ["Rien d'alarmant", "zèle", "pardonnent", "affolerais", "ça repart vite"]:
					_check(not texte.contains(rassure), "Effectif à %d %% (%d ans) : %s" % [forme, age, texte])
	# Avant un gros match : jamais « qu'il joue » d'un suspendu ni d'un joueur hors du XV, et personne à « garder ».
	for cas: Array in [["Suspendu", 2], ["Suspendu", 0], ["Remplaçant", 0], ["Hors groupe", 0]]:
		var model := _cas(base, 12, 1, 66, 27, 2)
		for person: Dictionary in model.squad:
			if float(person.condition) == 66.0:
				person.status = cas[0]
				if int(cas[1]) > 0: person.suspension = cas[1]
		var effectif := str(Avis.avis("Effectif", model).get("texte", ""))
		_check(not effectif.contains("qu'il joue"), "%s : %s" % [cas[0], effectif])
		_check(not Avis.fatigue(model).get("garder", false), "%s : personne à garder" % cas[0])
	# En sélection : parti aujourd'hui, ou retenu le jour du match (hors des joueurs possibles à son maillot).
	for cas: String in ["aujourd'hui", "le jour du match"]:
		var model := _cas(base, 12, 1, 66, 27, 2)
		var partis: Array = []
		for person: Dictionary in model.squad:
			if float(person.condition) != 66.0: continue
			partis.append(str(person.id))
			if cas == "aujourd'hui": person.playerFacts.onInternationalDuty = true
		if cas == "le jour du match":
			for slot: Dictionary in model.selection.slots:
				slot.eligibleIds = (slot.eligibleIds as Array).filter(func(id: Variant) -> bool: return not partis.has(str(id)))
		var effectif := str(Avis.avis("Effectif", model).get("texte", ""))
		_check(not effectif.contains("qu'il joue"), "En sélection %s : %s" % [cas, effectif])
		var conseil: Dictionary = Avis.fatigue(model)
		var bref := str(Semaine.conseil(model, Semaine.prochain_match(model), 1).texte)
		_check(not conseil.get("garder", false) and not bref.contains("garder"), "En sélection %s, personne à garder : %s | %s" % [cas, conseil.get("texte", ""), bref])
	_check(not FileAccess.get_file_as_string("res://guide/gabi_semaine.gd").contains("Prépare %s dans l'ordre"), "Tournure « Prépare <adversaire> dans l'ordre »")
	print("GABI_AVIS_VARIE %d controles, %d echec%s" % [checks, failures, "s" if failures > 1 else ""])
	quit(1 if failures > 0 else 0)
