extends SceneTree
## Vestiaire › Entretiens et duos, « La carte des liens » (choix C de Léo, 07/12/2026) : à voir, réseau, joueur et duo.
## Chaque visage, lien, réponse, promesse et action de duo envoie sa vraie commande ; aucun effet chiffré avant d'agir ;
## rien ne déborde ni n'est coupé à 1280 × 720, 1920 × 1080 et 2560 × 1440.
const Liens = preload("res://ui/immersive08/locker_liens.gd")
const C = preload("res://ui/immersive08/components.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
var checks := 0
var failures: Array[String] = []

class Navigation extends Node:
	var opened: Array = []
	func entity_available(target: Dictionary) -> bool: return str(target.get("kind", "")) == "player"
	func open_entity(target: Dictionary, _source: Window = null) -> bool:
		opened.append(target.duplicate(true))
		return true
	func nouvelle_navigation() -> void: pass

class Host extends Control:
	var model: Dictionary = {}
	var management_ui: Dictionary = {}
	var navigation_controller: Node
	var waiting := false
	var commands: Array = []
	var canvas: Control
	func _command(name: String, payload: Dictionary) -> void: commands.append([name, payload])
	func _navigate(_route: String) -> void: pass
	func _render() -> void:
		if is_instance_valid(canvas): remove_child(canvas); canvas.queue_free()
		canvas = Control.new()
		canvas.name = "ImmersiveLockerRoom"
		add_child(canvas)
		canvas.size = Vector2(2248, 1244) * C.density
		Liens.build(self, canvas)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle() -> void:
	for frame in 4: await process_frame

const POSTES := ["Pilier gauche", "Talonneur", "Deuxième ligne", "Troisième ligne aile", "Demi de mêlée", "Centre", "Ailier", "Arrière"]

func sample() -> Dictionary:
	var squad: Array = []
	var players: Array = []
	for i in 30:
		var id := "p%d" % i
		var poste: String = POSTES[i % POSTES.size()]
		squad.append({"id": id, "name": "Maximilien VANDERMEULEN%d" % i, "pos": poste, "portraitIndex": i})
		players.append({"id": id, "pos": poste, "score": 30 + (i * 7) % 65, "condition": 61 + i, "injury": 0, "minutes": 80 * i, "conversationAvailable": true, "promiseAvailable": true, "promiseHistory": [],
			"personality": {"trait": "Discret", "leadership": 50 + i}})
	return {"squad": squad, "clubLife": {"conversations": {"sujets": [{"playerId": "p4", "sujet": "temps_jeu"}, {"playerId": "p9", "sujet": "normal"}]},
		"relationships": {"active": true, "available": true, "context": {"season": 1, "week": 1, "club": 29}, "morale": 70, "trust": 80, "players": players, "leaderId": "p3",
		"tensions": {"level": 2, "players": [{"id": "p6", "raisons": ["mecontent"]}, {"id": "p7", "raisons": ["rivalite"]}], "duos": [{"a": "p6", "b": "p7", "score": -20}]},
		"promiseLastJourney": 24, "promiseOptions": [{"id": "rotation", "minutes": 80}, {"id": "titulaire", "minutes": 160}, {"id": "cadre", "minutes": 200}],
		"duoActions": [{"id": "duo", "label": "Construire des automatismes", "detail": "Deux joueurs travaillent ensemble : lien +18, condition −2 chacun."},
			{"id": "mediation", "label": "Désamorcer une rivalité", "detail": "Dialogue encadré : lien +25, confiance de direction −1."},
			{"id": "mentorat", "label": "Confier un relais au leader", "detail": "Le leader accompagne un partenaire : lien +15, condition du leader −2."}], "duoAvailable": true,
		"pairs": [{"a": "p1", "b": "p2", "score": 18}, {"a": "p3", "b": "p5", "score": 0}], "commitments": [{"playerId": "p1", "status": "open", "target": 60, "dueWeek": 3}, {"playerId": "p2", "status": "honored", "target": 80, "dueWeek": 1}],
		"history": [],
		"event": {"key": "event:one", "playerId": "p0", "title": "Une échéance pèse", "context": "Contexte.", "kind": "contrat", "trait": "Loyal", "leadership": 63, "available": true,
			"choices": [{"id": "ecouter", "label": "Écouter", "detail": "Satisfaction +4 ; moral +1."}, {"id": "cadrer", "label": "Rappeler les exigences", "detail": "Satisfaction −3 ; confiance de direction +2 ; moral −1."},
				{"id": "responsabiliser", "label": "Confier un rôle", "detail": "Leadership +2."}]}}}}

func bouton(host: Host, id: String) -> Button:
	return host.find_child(id, true, false) as Button

func effet_chiffre(texte: String) -> bool:
	for i in texte.length() - 1:
		if texte[i] in ["+", "−", "-"] and texte[i + 1].is_valid_int(): return true
	return false

func presser(host: Host, id: String) -> Array:
	var b := bouton(host, id)
	check(b != null and not b.disabled and b.is_visible_in_tree(), "Cliquable : " + id)
	if b == null: return ["", {}]
	host.commands.clear()
	b.pressed.emit()
	return host.commands.back() if not host.commands.is_empty() else ["", {}]

## Rien hors de l'écran, aucun texte coupé (ellipse) dans la page.
func geometrie(host: Host, taille: Vector2i) -> void:
	var ecran := Rect2(Vector2.ZERO, Vector2(taille))
	for b: Button in host.canvas.find_children("*", "Button", true, false):
		if b.is_visible_in_tree(): check(ecran.grow(1).encloses(b.get_global_rect()), "Dans l'écran %s : %s %s" % [taille, b.name, b.get_global_rect()])
	for l: Label in host.canvas.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		var police := l.get_theme_font("font")
		var largeur := police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		check(largeur <= l.size.x + 2, "Texte entier %s : « %s » (%d > %d)" % [taille, l.text, largeur, l.size.x])

## Aucun tracé ne passe sous un visage qui n'en fait pas partie, aucune pastille de lien sous un visage.
func traces_propres(zone: Control, contexte: String) -> void:
	var traces: Array = zone.get_meta("traces", [])
	var places: Dictionary = zone.get_meta("places", {})
	for t: Dictionary in traces:
		for id: String in places:
			if id != t.a and id != t.b: check(Liens.distance_chemin(t.points, places[id]) >= Liens.MARGE_TRAIT - .5, "%s : lien %s · %s sous %s" % [contexte, t.a, t.b, id])
			check(Liens._distance_point(t.pastille, places[id]) >= Liens.MARGE_PASTILLE - .5, "%s : pastille %s · %s sous %s" % [contexte, t.a, t.b, id])

## Carrière à huit duos suivis (cas du vérificateur, 08/12/2026), six joueurs à voir, des échanges passés.
func huit_liens(host: Host) -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		host.size = Vector2(taille)
		C.configure(taille.y, taille.x)
		host.model = sample()
		var rel: Dictionary = host.model.clubLife.relationships
		rel.pairs = [{"a": "p1", "b": "p2", "score": 18}, {"a": "p8", "b": "p3", "score": 4}, {"a": "p10", "b": "p11", "score": 30}, {"a": "p12", "b": "p0", "score": -14},
			{"a": "p13", "b": "p4", "score": 12}, {"a": "p6", "b": "p9", "score": 2}, {"a": "p14", "b": "p1", "score": 22}, {"a": "p9", "b": "p11", "score": -2}]
		host.model.clubLife.conversations.sujets = [{"playerId": "p4", "sujet": "temps_jeu"}, {"playerId": "p1", "sujet": "mecontent"}, {"playerId": "p2", "sujet": "cadre"}]
		rel.conversationHistory = [{"season": 1, "round": 2, "playerId": "p8", "choice": "rassurer", "before": 40, "after": 46}]
		rel.history = [{"key": "e1", "playerId": "p8", "kind": "tension", "title": "Une place qui se discute", "choice": "ecouter", "season": 1, "week": 1}]
		host.management_ui = {}
		host._render(); await settle()
		geometrie(host, taille)
		var zone := host.find_child("VestiaireReseauZone", true, false) as Control
		check(zone.get_meta("traces", []).size() >= 8, "Huit liens tracés à %s : %d" % [taille, zone.get_meta("traces", []).size()])
		traces_propres(zone, "8 liens %s" % taille)
		# Pastilles posées après les visages : rien ne les recouvre.
		var dernier_visage := -1
		for b: Button in zone.find_children("RelationshipPortrait_*", "Button", false, false): dernier_visage = maxi(dernier_visage, b.get_index())
		for b: Button in zone.find_children("LienDuo_*", "Button", false, false): check(b.get_index() > dernier_visage, "Pastille au-dessus des visages : " + b.name)
	# Positions stables : un clic sur un visage ne déplace aucun visage.
	var zone := host.find_child("VestiaireReseauZone", true, false) as Control
	var avant_clic: Dictionary = zone.get_meta("places").duplicate()
	for id: String in ["p13", "p2", "p9"]:
		presser(host, "RelationshipPortrait_" + id); await settle()
		zone = host.find_child("VestiaireReseauZone", true, false) as Control
		check(zone.get_meta("places") == avant_clic, "Visages immobiles après le clic sur " + id)
	# Relais en second dans le duo du moteur : le mentorat part du relais en joueur A.
	presser(host, "LienDuo_p8_p3"); await settle()
	var envoi := presser(host, "DuoAction_mentorat")
	check(envoi[0] == "relationship_duo" and envoi[1].get("a") == "p3" and envoi[1].get("b") == "p8", "Mentorat relais en A : %s" % [envoi])
	# Duo sans relais : mentorat grisé ; lien de 8 ou plus : médiation grisée.
	presser(host, "LienDuo_p10_p11"); await settle()
	check(bouton(host, "DuoAction_mentorat").disabled and bouton(host, "DuoAction_mediation").disabled and not bouton(host, "DuoAction_duo").disabled, "Actions impossibles grisées")
	check(bouton(host, "DuoInfo") != null and "mentorat" in bouton(host, "DuoInfo").tooltip_text, "Règles des duos en infobulle")
	# À voir : six joueurs, le « +N » ouvre la liste entière.
	var plus := bouton(host, "LockerAVoirPlus")
	check(plus != null and plus.text.begins_with("+"), "« +N » des joueurs à voir")
	presser(host, "LockerAVoirPlus"); await settle()
	var fenetre := host.find_child("RelationshipPortraitsWindow", true, false)
	check(fenetre != null and fenetre.find_children("RelationshipPortrait_*", "Button", true, false).size() == 6, "Les six joueurs à voir")
	var p7 := fenetre.find_child("RelationshipPortrait_p7", true, false) as Button if fenetre != null else null
	if p7 != null: p7.pressed.emit()
	await settle()
	check(host.management_ui.relationships.playerId == "p7", "Joueur à voir choisi depuis le « +N »")
	# Nos derniers échanges : petite fenêtre de souvenirs.
	presser(host, "RelationshipPortrait_p8"); await settle()
	presser(host, "RelationshipExchanges"); await settle()
	fenetre = host.find_child("RelationshipExchangesWindow", true, false)
	check(fenetre != null and fenetre.find_child("RelationshipConversationMemory", true, false) != null and fenetre.find_child("RelationshipEventMemory", true, false) != null, "Nos derniers échanges")
	if fenetre != null: fenetre.free()

## Graphes tirés au hasard (graine fixe) : la disposition tient sans trait ni pastille sous un visage tiers.
func tirages() -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 2026
	var ids: Array = []
	for i in 14: ids.append("q%d" % i)
	var rates := 0
	for essai in 40:
		var liens: Array = []
		var vus := {}
		while liens.size() < 8:
			var a: String = ids[hasard.randi_range(0, 13)]
			var b: String = ids[hasard.randi_range(0, 13)]
			if a == b or vus.has(a + b) or vus.has(b + a): continue
			vus[a + b] = true
			liens.append({"a": a, "b": b, "score": 0.0})
		var places := Liens.disposition(ids, liens)
		for l: Dictionary in liens:
			var obstacles: Array = []
			for id: String in ids:
				if id != l.a and id != l.b: obstacles.append(places[id])
			var trace := Liens.chemin(places[l.a], places[l.b], obstacles)
			for c: Vector2 in obstacles:
				if Liens.distance_chemin(trace.points, c) < Liens.MARGE_TRAIT - .5 or Liens._distance_point(trace.pastille, c) < Liens.MARGE_PASTILLE - .5: rates += 1
	check(rates == 0, "Tirages : %d tracés sous un visage tiers" % rates)

func run() -> void:
	var host := Host.new()
	root.add_child(host)
	host.navigation_controller = Navigation.new(); host.add_child(host.navigation_controller)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		host.size = Vector2(taille)
		C.configure(taille.y, taille.x)
		host.model = sample()
		host.management_ui = {}
		host._render(); await settle()
		geometrie(host, taille)
	for nom: String in ["VestiaireAVoir", "VestiaireReseau", "VestiaireJoueur", "VestiaireDuo", "VestiaireReseauZone"]:
		check(host.find_child(nom, true, false) != null, "Bloc : " + nom)
	# À voir : décision de la semaine en tête (dépliée), puis celui qui demande à te voir, puis les tensions ; jamais le sujet « normal ».
	var a_voir := Liens.liste_a_voir(host, host.model.clubLife.relationships)
	check(a_voir.map(func(v): return v.id) == ["p0", "p4", "p6", "p7"], "Ordre des joueurs à voir : %s" % [a_voir.map(func(v): return v.id)])
	check(bouton(host, "LockerAVoir_p9") == null, "Sujet « normal » hors de la liste")
	# Joueur choisi par défaut : le premier à voir.
	check(bouton(host, "RelationshipPlayerLink") != null and bouton(host, "Promise_rotation") != null, "Fiche du joueur choisi et promesses")
	# Aucun effet chiffré avant d'agir.
	for id: String in ["LockerDecision_ecouter", "LockerDecision_cadrer", "LockerDecision_responsabiliser", "DuoAction_duo", "DuoAction_mediation", "DuoAction_mentorat", "Promise_rotation"]:
		var carte := host.find_child(id + "Carte", true, false)
		check(carte != null, "Carte : " + id)
		if carte == null: continue
		for enfant: Node in [carte] + carte.find_children("*", "Control", true, false):
			var lu: String = (enfant as Control).tooltip_text + (" " + (enfant as Label).text if enfant is Label else "")
			check(not effet_chiffre(lu), "Aucun effet chiffré · %s · %s" % [id, lu])
	# Réponses à la décision de la semaine.
	for cle: String in ["ecouter", "cadrer", "responsabiliser"]:
		var envoi := presser(host, "LockerDecision_" + cle)
		check(envoi[0] == "locker_room_decision" and envoi[1].get("choice") == cle and envoi[1].get("eventKey") == "event:one", "Réponse " + cle)
	# Promesse au joueur choisi.
	var envoi := presser(host, "Promise_titulaire")
	check(envoi[0] == "relationship_promise" and envoi[1].get("playerId") == "p0" and envoi[1].get("target") == "titulaire", "Promesse à p0 : %s" % [envoi])
	# Un clic sur un visage du réseau choisit le joueur.
	check(bouton(host, "RelationshipPortrait_p3") != null, "Relais dans le réseau")
	presser(host, "RelationshipPortrait_p5"); await settle()
	check(host.management_ui.relationships.playerId == "p5", "Visage choisi")
	envoi = presser(host, "Promise_rotation")
	check(envoi[1].get("playerId") == "p5", "Promesse au visage choisi")
	# Duo par défaut : le lien du joueur choisi (p3 · p5).
	envoi = presser(host, "DuoAction_mentorat")
	check(envoi[0] == "relationship_duo" and envoi[1].get("mode") == "mentorat" and envoi[1].get("a") == "p3" and envoi[1].get("b") == "p5", "Duo du joueur choisi : %s" % [envoi])
	# Un clic sur un lien choisit le duo ; la rivalité est rouge (tension).
	check(Liens.nature(-20) == "tension" and Liens.nature(18) == "complices" and Liens.nature(0) == "neutre", "Nature des liens")
	host.management_ui.relationships.erase("filtre")
	host._render(); await settle()
	check(bouton(host, "LienDuo_p6_p7") != null and bouton(host, "LienDuo_p1_p2") != null, "Liens suivis et rivalité dans le réseau")
	presser(host, "LienDuo_p6_p7"); await settle()
	envoi = presser(host, "DuoAction_mediation")
	check(envoi[1].get("a") == "p6" and envoi[1].get("b") == "p7", "Lien choisi → duo p6 · p7 : %s" % [envoi])
	# Visage du duo : petite fenêtre du groupe pour changer de partenaire.
	presser(host, "DuoPlayerB"); await settle()
	var fenetre := host.find_child("RelationshipPortraitsWindow", true, false)
	check(fenetre != null, "Petite fenêtre pour changer le partenaire")
	var autre := fenetre.find_child("RelationshipPortrait_p10", true, false) as Button if fenetre != null else null
	if autre != null: autre.pressed.emit()
	await settle()
	envoi = presser(host, "DuoAction_duo")
	check(envoi[1].get("a") == "p6" and envoi[1].get("b") == "p10", "Partenaire changé : %s" % [envoi])
	# Filtres.
	presser(host, "VestiaireFiltre_avants"); await settle()
	var portraits := host.canvas.find_children("RelationshipPortrait_*", "Button", true, false)
	check(not portraits.is_empty(), "Filtre Avants : des visages")
	for b: Button in portraits:
		var p: Dictionary = host.model.clubLife.relationships.players[int(str(b.name).trim_prefix("RelationshipPortrait_p"))]
		check(Liens.avant(str(p.pos)), "Filtre Avants : %s est un avant" % b.name)
	presser(host, "VestiaireFiltre_avoir"); await settle()
	check(host.canvas.find_children("RelationshipPortrait_*", "Button", true, false).size() == 4, "Filtre À voir : quatre visages")
	# Le groupe entier : petite fenêtre, un portrait choisit.
	presser(host, "RelationshipAllPortraits"); await settle()
	fenetre = host.find_child("RelationshipPortraitsWindow", true, false)
	check(fenetre != null and PetiteFenetre.ouverte(self) == fenetre, "Petite fenêtre du groupe")
	var p20 := fenetre.find_child("RelationshipPortrait_p20", true, false) as Button if fenetre != null else null
	if p20 != null: p20.pressed.emit()
	await settle()
	check(host.management_ui.relationships.playerId == "p20" and host.find_child("RelationshipPortraitsWindow", true, false) == null, "Portrait du groupe choisi")
	# Engagement en cours : lien vers la fiche.
	var engagement := bouton(host, "RelationshipCommitmentPlayerLink")
	check(engagement != null and engagement.get_meta("entity_id", "") == "p1", "Engagement → fiche de p1")
	# Joueur blessé : sans promesse possible, tuiles désactivées ; promesse en cours : suivi chiffré.
	host.model.clubLife.relationships.players[20].promise = {"target": "titulaire", "minutes": 95, "completed": 1}
	host._render(); await settle()
	check(bouton(host, "Promise_rotation") == null, "Promesse en cours : plus de choix")
	# Décision indisponible : réponses grisées.
	host.model.clubLife.relationships.event.available = false
	host._render(); await settle()
	check(bouton(host, "LockerDecision_ecouter") != null and bouton(host, "LockerDecision_ecouter").disabled, "Décision indisponible : grisée")
	await huit_liens(host)
	tirages()
	# Vestiaire vide : rien ne casse.
	host.model.clubLife.relationships = {"players": [], "context": {}}
	host._render(); await settle()
	check(host.find_child("VestiaireReseau", true, false) != null, "Vestiaire sans joueur suivi")
	print("VESTIAIRE_LIENS checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
