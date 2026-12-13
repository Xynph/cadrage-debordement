extends RefCounted

const Equipe = preload("res://ui/contextual/match_equipe.gd")
const Terrain = preload("res://ui/contextual/match_between_outils.gd")
const Banc = preload("res://ui/contextual/match_banc_fm.gd")

# Le pont retient sa réponse jusqu'à ce que le test lui rende l'état suivant.
class Pont extends Node:
	var waiting := false
	var closing := false
	var connection_error := false
	var last_error := ""
	var model: Dictionary
	var envois: Array = []

	func _command(nom: String, charge: Dictionary) -> bool:
		if waiting: return false
		envois.append([nom, charge])
		waiting = true
		return true

static func verifier(suite: SceneTree, model: Dictionary) -> void:
	var pont := Pont.new()
	pont.model = model.duplicate(true)
	var live: Dictionary = pont.model.live
	var equipe := Equipe.new()
	equipe.app = pont
	equipe.update_frame(pont.model)
	# Chaque cas ferme Équipe avant que la réponse à sa pause arrive.
	for arret: String in ["aucun", "atBreak", "finished"]:
		pont.envois.clear()
		pont.waiting = false
		live.merge({"paused": false, "finished": false, "atBreak": false}, true)
		equipe.ouvrir()
		equipe._process(0.0)
		equipe.fermer()
		equipe._process(0.0)
		suite.check(pont.envois == [["pause", {"paused": true}]], "Équipe attend la réponse à la pause")
		live.paused = true
		if arret != "aucun": live[arret] = true
		pont.waiting = false
		equipe.update_frame(pont.model)
		equipe._process(0.0)
		var attendu := [["pause", {"paused": true}]]
		if arret == "aucun": attendu.append(["pause", {"paused": false}])
		suite.check(pont.envois == attendu, "Reprise après fermeture rapide d’Équipe · " + arret)

	live.finished = false
	live.atBreak = false
	pont.waiting = false
	var p: Dictionary = live.pilotage
	var ordre := {"type": "consigne", "axe": "rythme", "valeur": "rapide", "auteur": "adjoint"}
	p.arrets.file = []
	p.consignes.rythme = "normal"
	equipe.appliquer_staff()
	suite.check(pont.waiting and pont.envois.back()[0] == "appliquer_staff", "L’avis a été envoyé au moteur")
	p.arrets.file = [ordre]
	pont.waiting = false
	equipe.update_frame(pont.model)
	equipe._process(0.0)
	var pied := HBoxContainer.new()
	equipe._pied_consignes(pied)
	var message := (pied.get_child(0) as Label).text
	suite.check(message.contains("prochain arrêt") and not message.contains("appliquées"), "Équipe annonce le prochain arrêt tant que l’ordre attend")
	pied.free()
	p.arrets.file = []
	p.consignes.rythme = "rapide"
	equipe.update_frame(pont.model)
	pied = HBoxContainer.new()
	equipe._pied_consignes(pied)
	suite.check(not (pied.get_child(0) as Label).text.contains("prochain arrêt"), "L’attente disparaît après application")
	pied.free()
	equipe.free()

	var terrain := Terrain.new()
	terrain.app_commandes = pont
	terrain._dernier = [pont.model, live]
	terrain._pilotage = p
	suite.root.add_child(terrain)
	var banc := Banc.new()
	banc.between = terrain
	terrain.add_child(banc)
	banc.bouton_banc = Button.new()
	banc.bouton_banc.size = Vector2(90, 36)
	terrain.add_child(banc.bouton_banc)
	p.consignes.rythme = "normal"
	banc.ouvrir_menu(true)
	var accelerer := terrain.find_child("FmAjust_accelerer", true, false) as Button
	accelerer.pressed.emit()
	suite.check(pont.envois.back() == ["set_consignes", {"axe": "rythme", "valeur": "rapide"}], "Accélérer demande le rythme rapide")
	pont.waiting = false
	p.arrets.file = [ordre.merged({"auteur": "manager"}, true)]
	banc.rafraichir()
	suite.check(bool(accelerer.get_meta("allume")), "Accélérer est coché dans la file du moteur")
	p.arrets.file = [] # Rythme → Normal : le moteur annule la demande.
	banc.rafraichir()
	suite.check(not bool(accelerer.get_meta("allume")), "Retour à Normal depuis Consignes : Accélérer s’éteint")
	var ailes := terrain.find_child("FmAjust_ailes", true, false) as Button
	var bravo := terrain.find_child("FmCriJoueur_11_bravo", true, false) as Button
	suite.check(bravo != null and not bravo.disabled and not ailes.disabled, "L’ailier présent reçoit les deux ordres")
	live.lineup[10].dispo = "carton"
	banc.rafraichir()
	suite.check(bravo != null and bravo.disabled and ailes.disabled, "Jaune : ni cri à l’ailier ni permutation")
	live.lineup[10].dispo = "dispo"
	banc.rafraichir()
	suite.check(bravo != null and not bravo.disabled and not ailes.disabled, "Retour de jaune : cri et permutation disponibles")
	live.lineup[13] = null
	banc.rafraichir()
	suite.check(ailes.disabled, "Expulsion du 14 : permutation indisponible")
	terrain.free()
	pont.free()
