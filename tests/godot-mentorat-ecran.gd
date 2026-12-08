extends SceneTree
## Club › Staff › Mentorat des jeunes (maquette A) : vrais clics, vrais cliqués-déposés et vraie touche Échap ; états vide,
## chargé (six duos, vingt mentors, quarante jeunes, trente duos terminés) et verrouillé ; à 1280 × 720, 1920 × 1080 et
## 2560 × 1440 : aucun défilement de page, aucun texte coupé, rien hors de l'écran.
const Mentorat = preload("res://ui/immersive08/mentorat_ecran.gd")
const Pages = preload("res://ui/immersive08/club_pages.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const C = preload("res://ui/immersive08/components.gd")
var checks := 0
var souris := Vector2.ZERO
var failures: Array[String] = []

class Navigation extends Node:
	var opened: Array = []
	func entity_available(_target: Dictionary) -> bool: return true
	func open_entity(target: Dictionary, _source: Window = null) -> bool:
		opened.append(target.duplicate(true))
		return true

class Host extends Control:
	var model: Dictionary = {}
	var management_ui: Dictionary = {"club_page": {"kind": "mentorat"}}
	var navigation_controller: Node
	var selected_player := ""
	var waiting := false
	var route := "Staff"
	var sent: Array = []
	var canvas: Control
	func _command(nom: String, payload: Dictionary) -> bool:
		sent.append([nom, payload.duplicate(true)])
		return true
	func _navigate(cible: String, _a: bool = false, _b: bool = false) -> void: route = cible
	func _render() -> void:
		if is_instance_valid(canvas): remove_child(canvas); canvas.queue_free()
		canvas = Control.new()
		canvas.name = "ImmersiveClub"
		add_child(canvas)
		canvas.size = Vector2(2248, 1244) * C.density
		Mentorat.build(self, canvas)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle() -> void:
	for frame in 4: await process_frame

const QUALITES := [["scrum", "Mêlée"], ["lineout", "Touche"], ["tackle", "Plaquage"], ["pass", "Passe"], ["kick", "Jeu au pied"], ["power", "Puissance"], ["discipline", "Discipline"], ["stamina", "Endurance"]]

func sample(nb_duos: int, nb_mentors: int, nb_jeunes: int, nb_finis: int) -> Dictionary:
	var squad: Array = []
	var academie: Array = []
	var membres: Array = []
	var mentors: Array = []
	var jeunes: Array = []
	var options: Array = QUALITES.map(func(q: Array): return {"key": q[0], "label": q[1]})
	for i in nb_mentors:
		var id := "staff:%d" % i
		var fonction: Array = [["coach", "Entraîneur de la défense"], ["formation", "Responsable de la formation"], ["coach", "Entraîneur principal"], ["assistant", "Entraîneur adjoint"], ["coach", "Responsable des phases de conquête"]][i % 5]
		membres.append({"id": id, "name": "Maximilien VANDERMEULEN-OSTROWSKI %d" % i, "role": fonction[0], "roleLabel": fonction[1], "level": 45 + (i * 7) % 40})
		mentors.append({"id": id, "name": "Maximilien VANDERMEULEN-OSTROWSKI %d" % i, "role": fonction[0], "converted": i % 2 == 0, "observedSessions": i % 9})
	for i in nb_jeunes:
		var id := "jeune:%d" % i
		var fiche := {"id": id, "name": "Barthélémy DELACROIX-MONTGOMERY %d" % i, "pos": "Troisième ligne aile", "age": 16 + i % 9, "potentialRange": {"min": 60 + i % 20, "max": 70 + i % 20}, "rating": 55, "portraitIndex": i}
		if i % 2 == 0: academie.append(fiche)
		else: squad.append(fiche)
		jeunes.append({"id": id, "name": fiche.name, "pos": fiche.pos, "age": fiche.age, "blesse": i == 2, "planPrioritaire": i == 7, "focus": "tackle" if i < 8 else "equilibre", "acquisEnCours": i in [0, 6], "focusOptions": options})
	var duos: Array = []
	for i in nb_duos:
		duos.append({"staffId": "staff:%d" % i, "playerId": "jeune:%d" % i, "focus": "tackle", "focusLabel": "Plaquage", "staffName": mentors[i].name, "playerName": jeunes[i].name,
			"sessions": [5, 8, 3, 0, 6, 8][i], "targetShare": .5 if i == 1 else .25, "active": i != 2 and i != 4, "reason": "Plan individuel prioritaire" if i == 2 else ("Qualité individuelle modifiée" if i == 4 else ""), "blesse": i == 2,
			"courbe": [] if i == 3 else [.5, .55, .6, .62, .7], "tendance": null if i == 3 else [1, 1, -1, 0, 1, 0][i], "observations": []})
	var finis: Array = []
	for i in nb_finis:
		finis.append({"staffId": "staff:%d" % (i % nb_mentors), "staffName": mentors[i % nb_mentors].name, "playerId": "jeune:%d" % (i % nb_jeunes), "playerName": jeunes[i % nb_jeunes].name,
			"focus": "lineout", "focusLabel": "Lancer en touche", "saison": 2 - i % 2, "seances": null if i == 4 else 12, "motif": ["libere", "remplace", "qualite", "jeune", "age", "mentor", "club"][i % 7], "evolution": null if i == 4 else [1, 0, -1][i % 3]})
	return {"club": {"id": 0}, "meta": {"season": 2, "phase": "league"}, "squad": squad, "decisions": {"development": {"academy": academie}},
		"staff": {"teams": [{"id": 0, "members": membres}]},
		"clubLife": {"staffMentoring": {"available": true, "enabled": true, "canEnable": false, "locked": false, "context": {"season": 2, "week": 4, "club": 0}, "maxAssignments": 6,
			"dormantAssignments": 0, "dormantAutres": 0, "mentors": mentors, "players": jeunes, "assignments": duos, "termines": finis}}}

func noeud(host: Host, nom: String) -> Control:
	return host.find_child(nom, true, false) as Control

func bouge(position: Vector2, appuye: bool) -> void:
	var e := InputEventMouseMotion.new()
	e.position = position
	e.global_position = position
	e.relative = position - souris
	souris = position
	if appuye: e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)

func bouton_souris(position: Vector2, appuye: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = appuye
	e.position = position
	e.global_position = position
	if appuye: e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)

## Une rangée sous le bord d'une liste est d'abord amenée à l'écran.
func montrer(c: Control) -> void:
	var parent := c.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			(parent as ScrollContainer).ensure_control_visible(c)
			await settle()
			return
		parent = parent.get_parent()

## Vrai clic au centre d'un contrôle (décalé à gauche pour une rangée, loin du (i) et des pastilles).
func cliquer(host: Host, nom: String) -> bool:
	var c := noeud(host, nom)
	check(c != null and c.is_visible_in_tree(), "Commande présente : " + nom)
	if c == null: return false
	await montrer(c)
	var zone := c.get_global_rect()
	var ou := zone.position + Vector2(minf(zone.size.x / 2.0, 30 * C.density), zone.size.y / 2.0) if zone.size.x > zone.size.y * 6 else zone.get_center()
	bouge(ou, false)
	var sous := root.gui_get_hovered_control()
	check(sous != null and (sous == c or c.is_ancestor_of(sous)), "Rien ne couvre %s en %s : %s" % [nom, ou, sous])
	bouton_souris(ou, true)
	bouton_souris(ou, false)
	await settle()
	return true

func glisser(host: Host, de: String, vers: String, decalage: Vector2 = Vector2.ZERO) -> void:
	var a := noeud(host, de)
	var b := noeud(host, vers)
	check(a != null and b != null, "Glisser %s vers %s : présents" % [de, vers])
	if a == null or b == null: return
	await montrer(a)
	await montrer(b)
	var depart := a.get_global_rect().position + Vector2(40, a.get_global_rect().size.y / 2.0 / C.density) * C.density
	var arrivee := (b.get_global_rect().get_center() if decalage == Vector2.ZERO else b.get_global_rect().position + decalage * C.density)
	bouge(depart, false)
	bouton_souris(depart, true)
	await process_frame
	bouge(depart + Vector2(30, 6), true)
	await process_frame
	bouge(arrivee, true)
	await process_frame
	bouge(arrivee + Vector2(2, 1), true)
	await process_frame
	check(root.gui_get_drag_data() is Dictionary, "Le glisser démarre depuis " + de)
	bouton_souris(arrivee, false)
	await settle()

func echap() -> void:
	for appuye in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.pressed = appuye
		root.push_input(e)
	await settle()

func geometrie(host: Host, taille: Vector2i, etat: String) -> void:
	var ecran := Rect2(Vector2.ZERO, Vector2(taille))
	for c: Control in host.canvas.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.size.x <= 0: continue
		var dans_liste := false
		var parent := c.get_parent()
		while parent != null and parent != host.canvas:
			if parent is ScrollContainer: dans_liste = true
			parent = parent.get_parent()
		if not dans_liste: check(ecran.grow(1).encloses(c.get_global_rect()), "Dans l'écran %s %s : %s %s" % [etat, taille, c.name, c.get_global_rect()])
	for l: Label in host.canvas.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty() or l.size.x <= 0: continue
		var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		check(largeur <= l.size.x + 1.5, "Texte entier %s %s : « %s » (%d > %d)" % [etat, taille, l.text, largeur, l.size.x])
		check(not l.text.contains("…"), "Pas de points de suspension %s %s : %s" % [etat, taille, l.text])
	var listes := host.canvas.find_children("*", "ScrollContainer", true, false).map(func(s: Node): return str(s.name))
	for nom: String in listes: check(nom in ["MentoratMentors", "MentoratJeunes", "MentoratTermines"], "Seules les longues listes défilent %s : %s" % [etat, nom])
	for i in 6:
		var part := noeud(host, "MentoratPart_%d" % i)
		var fiche := noeud(host, "MentoratFiche_%d" % i)
		if part != null and fiche != null: check(part.get_global_rect().end.x <= fiche.get_global_rect().position.x, "La pastille ne mord pas sur « Fiche » %s %s : duo %d" % [etat, taille, i])
	var atelier := noeud(host, "MentoratAtelier")
	for q: Control in atelier.find_children("MentoratQualite_*", "Button", true, false):
		check(atelier.get_global_rect().encloses(q.get_global_rect()), "Qualité dans l'atelier %s %s : %s" % [etat, taille, q.name])

func nouveau(host: Host, modele: Dictionary) -> void:
	host.model = modele
	host.management_ui = {"club_page": {"kind": "mentorat"}}
	host.sent.clear()
	host._render()
	await settle()

func run() -> void:
	var raccourcis := preload("res://ui/raccourcis_clavier.gd")
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = taille
		C.configure(taille.y, taille.x)
		await settle()
		var host := Host.new()
		root.add_child(host)
		host.size = Vector2(taille)
		host.navigation_controller = Navigation.new()
		host.add_child(host.navigation_controller)

		await nouveau(host, sample(0, 3, 4, 0))
		check(noeud(host, "MentoratAucunDuo") != null and noeud(host, "MentoratAucuneCourbe") != null and noeud(host, "MentoratAucunTermine") != null, "États vides sobres " + str(taille))
		geometrie(host, taille, "vide")

		await nouveau(host, sample(6, 20, 40, 30))
		geometrie(host, taille, "chargé")
		check(str(noeud(host, "MentoratNbDuos").get_meta("valeur")) == "6/6" and str(noeud(host, "MentoratNbLibres").get_meta("valeur")) == "14", "Compteurs duos et mentors libres")
		check(str(noeud(host, "MentoratNbSommeil").get_meta("valeur")) == "2" and str(noeud(host, "MentoratNbSeances").get_meta("valeur")) == "30/48", "Compteurs sommeil et séances")
		for i in 6:
			var ligne := noeud(host, "MentoratDuo_%d" % i)
			check(ligne != null and noeud(host, "MentoratSuivi").get_global_rect().encloses(ligne.get_global_rect()), "Duo %d visible sans défiler" % i)

		# Six duos : un septième mentor ne peut pas partir, et on le voit avant le clic.
		await cliquer(host, "MentorChoix_staff:8".validate_node_name())
		await cliquer(host, "JeuneChoix_jeune:24".validate_node_name())
		var plaquage := noeud(host, "MentoratQualite_tackle") as Button
		check(plaquage != null and plaquage.disabled and noeud(host, "MentoratRefus") != null, "Six duos au plus : qualités éteintes")

		# Clic : mentor, jeune, qualité = duo lancé, sans confirmation.
		await nouveau(host, sample(2, 5, 9, 3))
		await cliquer(host, "MentorChoix_staff:4".validate_node_name())
		check(noeud(host, "MentoratQualite_tackle") == null, "Sans jeune, aucune qualité à cliquer")
		await cliquer(host, "JeuneChoix_jeune:6".validate_node_name())
		var risque := noeud(host, "MentoratQualite_scrum") as Button
		check(risque != null and bool(risque.get_meta("risque")), "L'acquis en cours qui serait perdu se voit avant le clic")
		check(not bool(noeud(host, "MentoratQualite_tackle").get_meta("risque")), "La qualité déjà travaillée ne perd rien")
		geometrie(host, taille, "choix")
		await cliquer(host, "MentoratQualite_scrum")
		check(host.sent.size() == 1 and host.sent[0][0] == "staff_mentor_assign" and host.sent[0][1].staffId == "staff:4" and host.sent[0][1].playerId == "jeune:6" and host.sent[0][1].focus == "scrum" and host.sent[0][1].confirmed == true, "Un clic sur la qualité lance le duo")

		# Un mentor déjà en duo choisi pour un autre jeune : ce qui sera rompu se voit.
		await nouveau(host, sample(2, 5, 9, 3))
		await cliquer(host, "MentorChoix_staff:0".validate_node_name())
		await cliquer(host, "JeuneChoix_jeune:7".validate_node_name())
		check(noeud(host, "MentoratRompt") != null and noeud(host, "MentoratPlanPrioritaire") != null and noeud(host, "MentoratVoirPlan") != null, "Duo rompu et plan prioritaire annoncés")
		geometrie(host, taille, "rompt")
		# Un jeune déjà suivi amène son mentor (changement de qualité).
		await nouveau(host, sample(2, 5, 9, 3))
		await cliquer(host, "JeuneChoix_jeune:1".validate_node_name())
		check(str(host.management_ui.club_page.get("staffId", "")) == "staff:1", "Le jeune suivi amène son mentor")

		# Cliqué-déposé : mentor sur jeune, jeune sur mentor, puis l'un vers l'atelier.
		await nouveau(host, sample(2, 5, 9, 3))
		await glisser(host, "MentorChoix_staff:4".validate_node_name(), "JeuneChoix_jeune:6".validate_node_name())
		check(str(host.management_ui.club_page.get("staffId", "")) == "staff:4" and str(host.management_ui.club_page.get("playerId", "")) == "jeune:6", "Glisser un mentor sur un jeune " + str(taille))
		await nouveau(host, sample(2, 5, 9, 3))
		await glisser(host, "JeuneChoix_jeune:6".validate_node_name(), "MentorChoix_staff:4".validate_node_name())
		check(str(host.management_ui.club_page.get("staffId", "")) == "staff:4" and str(host.management_ui.club_page.get("playerId", "")) == "jeune:6", "Glisser un jeune sur un mentor")
		await nouveau(host, sample(2, 5, 9, 3))
		await glisser(host, "MentorChoix_staff:4".validate_node_name(), "MentoratAtelier", Vector2(400, 880))
		check(str(host.management_ui.club_page.get("staffId", "")) == "staff:4", "Glisser un mentor vers l'atelier")
		await glisser(host, "MentoratDuoJeune_1", "MentoratAtelier", Vector2(400, 880))
		check(str(host.management_ui.club_page.get("playerId", "")) == "jeune:1", "Glisser un jeune d'un duo vers l'atelier")
		check(host.sent.is_empty() and host.navigation_controller.opened.is_empty(), "Glisser n'envoie rien et n'ouvre aucune fiche")

		# Actions des duos.
		await nouveau(host, sample(2, 5, 9, 3))
		await cliquer(host, "StaffMentorRemove_1")
		check(host.sent.size() == 1 and host.sent[0][0] == "staff_mentor_remove" and host.sent[0][1].staffId == "staff:1", "Libérer en un clic")
		host.sent.clear()
		host.navigation_controller.opened.clear()
		await cliquer(host, "MentoratFiche_0")
		await cliquer(host, "MentoratFiche_1")
		await cliquer(host, "MentoratDuoMentor_0")
		check(host.navigation_controller.opened.map(func(t: Dictionary): return [t.kind, t.id]) == [["academy", "jeune:0"], ["player", "jeune:1"], ["staff", "staff:0"]], "Fiches : Espoir, professionnel, mentor (%s)" % str(host.navigation_controller.opened))
		await cliquer(host, "MentoratQualiteDuo_0")
		check(noeud(host, "MentoratFenetreQualite") != null and PetiteFenetre.ouverte(self) != null, "Changer la qualité : petite fenêtre")
		check(bool(noeud(host, "MentoratChanger_pass").get_meta("risque")), "Changement : l'acquis perdu se voit")
		geometrie(host, taille, "fenêtre qualité")
		check(PetiteFenetre.fermer_derniere(self), "Échap ferme d'abord la fenêtre")
		await settle()
		check(noeud(host, "MentoratFenetreQualite") == null and host.route == "Staff", "Fenêtre fermée, écran gardé")
		await cliquer(host, "MentoratQualiteDuo_0")
		await cliquer(host, "MentoratChanger_pass")
		check(host.sent.size() == 1 and host.sent[0][1].staffId == "staff:0" and host.sent[0][1].focus == "pass", "Nouvelle qualité en un clic")
		await cliquer(host, "MentoratRegles")
		check(noeud(host, "MentoratFenetreRegles") != null, "Règles en pastilles")
		geometrie(host, taille, "règles")
		PetiteFenetre.fermer_derniere(self)
		await settle()

		# Verrou et carrière sans mentorat.
		var ferme := sample(2, 5, 9, 3)
		ferme.clubLife.staffMentoring.locked = true
		ferme.clubLife.staffMentoring.dormantAutres = 2
		await nouveau(host, ferme)
		check((noeud(host, "StaffMentorRemove_0") as Button).disabled and noeud(host, "MentoratVerrou") != null and noeud(host, "MentoratAutreClub") != null, "Verrou visible")
		geometrie(host, taille, "verrou")
		var neuf := sample(0, 3, 4, 0)
		neuf.clubLife.staffMentoring.enabled = false
		neuf.clubLife.staffMentoring.canEnable = true
		await nouveau(host, neuf)
		geometrie(host, taille, "inactif")
		await cliquer(host, "StaffMentoringEnable")
		check(host.sent.size() == 1 and host.sent[0][0] == "staff_mentoring_enable" and host.sent[0][1].context == {"season": 2, "week": 4, "club": 0}, "Activation en un clic")
		await cliquer(host, "ClubRetour")
		check(not host.management_ui.has("club_page"), "Retour au staff")
		root.remove_child(host)
		host.queue_free()
		await settle()
	print("MENTORAT_ECRAN checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
