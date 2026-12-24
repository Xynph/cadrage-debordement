extends SceneTree
## Fenêtre d'un Espoir ouverte depuis Centre › Parcours (profil Monde préparé par godot-centre-parcours-fenetre.cjs).
const NOM := "CentreVisuelParcours"
var app: Control
var sortie := OS.get_environment("CD_PARCOURS_OUTPUT")
var echecs: Array[String] = []
var controles := 0
var cible := ""

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(12)

func donnees() -> Dictionary:
	return app.model.clubLife.academyPathways

func joueur() -> Dictionary:
	for p: Dictionary in donnees().players:
		if str(p.id) == cible: return p
	return {}

func noeud(nom: String) -> Control:
	var calque := app.find_child(NOM, true, false)
	return calque.find_child(nom, true, false) as Control if calque != null else null

func choisi(nom: String) -> bool:
	var b := noeud(nom) as Button
	return b != null and b.accessibility_name.ends_with("· choisi")

## Ouvre la fenêtre de l'Espoir `cible` par sa ligne de la liste Parcours.
func ouvrir() -> void:
	app._navigate("Centre"); await poser(10)
	(app.find_child("CentreOnglet_Parcours", true, false) as Button).pressed.emit(); await poser(10)
	for ligne: Node in app.find_children("CentreVisuelJoueur*", "Button", true, false):
		if str((ligne.get_meta("element", {}) as Dictionary).get("id", "")) != cible: continue
		(ligne as Button).pressed.emit()
		break
	await poser(10)
	verifier(app.find_child(NOM, true, false) != null, "fenêtre ouverte depuis la ligne de l'Espoir")

func capture(nom: String) -> void:
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	await poser(30)
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "capture " + nom)

## Fenêtre dans l'écran, textes entiers (12 px au moins) et dans leur cadre, commandes d'au moins 24 px sans recouvrement.
func mesurer(cle: String) -> void:
	var panneau := noeud(NOM + "Panneau")
	verifier(panneau != null, cle + " : panneau")
	if panneau == null: return
	var cadre := panneau.get_global_rect()
	verifier(Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(cadre), "%s : fenêtre entière dans l'écran (%s)" % [cle, cadre])
	for n: Node in panneau.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		verifier(large <= l.size.x + 1.0, "%s : « %s » coupé (%d pour %d)" % [cle, l.text, large, l.size.x])
		verifier(l.get_theme_font_size("font_size") >= 12, "%s : « %s » sous 12 px" % [cle, l.text])
		var parent := l.get_parent() as Control
		var x := l.global_position.x + (0.0 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT else (l.size.x - large) * (.5 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 1.0))
		verifier(x >= parent.global_position.x - 1.5 and x + large <= parent.get_global_rect().end.x + 1.5, "%s : « %s » déborde de %s" % [cle, l.text, parent.name])
	var boutons := panneau.find_children("*", "Button", true, false).filter(func(b: Button): return b.is_visible_in_tree())
	for i in boutons.size():
		var a := (boutons[i] as Button).get_global_rect()
		verifier(cadre.grow(1).encloses(a), "%s : %s hors de la fenêtre" % [cle, boutons[i].name])
		verifier(a.size.y >= 23.5, "%s : %s haut de %d px" % [cle, boutons[i].name, a.size.y])
		for j in range(i + 1, boutons.size()):
			var b := (boutons[j] as Button).get_global_rect()
			verifier(not a.grow(-1).intersects(b.grow(-1)), "%s : %s recouvre %s" % [cle, boutons[i].name, boutons[j].name])
	for id in [NOM + "Minutes", "CVObjectif_regularite", "CVCharge_intensive", "CVSpecialisation_technique", "CVAccompagnement_physique", "CVEngagement_3", "CVPro_3", "CVAutres_u20", "CVEntretien_refuser", "CVAmbition_pret", NOM + "Fiche", NOM + "Fermer"]:
		verifier(noeud(id) != null, cle + " : commande " + id)
	for motif in ["CVTrajectoire_*", "CVMinutes_*"]:
		verifier(panneau.find_children(motif, "", true, false).is_empty(), cle + " : réglage sans effet retiré " + motif)

## Signes des vrais choix dans la fenêtre ouverte : [qualités, coût du stage, convoité / protégé, cadenas des contrats].
func signes() -> Array:
	var panneau := noeud(NOM + "Panneau")
	return [panneau.find_children("Qualite_*", "Label", true, false).size(), noeud(NOM + "StageCout"), noeud(NOM + "Convoite"), panneau.find_children("Cadenas", "", true, false).size()]

func signe_liste(id: String) -> String:
	for ligne: Node in app.find_children("CentreVisuelJoueur*", "Button", true, false):
		if str((ligne.get_meta("element", {}) as Dictionary).get("id", "")) != id: continue
		var s := ligne.find_child("CentreConvoite", true, false)
		return str(s.get_meta("etat")) if s != null else ""
	return "?"

## Carrière à vrais choix : ce que chaque choix change est à l'écran avant le clic, sans phrase ni bulle.
func vrais_choix() -> void:
	var regles: Dictionary = donnees().get("vraisChoix", {})
	verifier(not regles.is_empty() and regles.convoites.size() >= 2, "vrais choix : le moteur annonce des jeunes convoités")
	if regles.is_empty() or regles.convoites.is_empty(): return
	var ids: Array = regles.convoites.map(func(c: Dictionary): return str(c.id))
	var sains: Array = donnees().players.filter(func(p: Dictionary): return ids.has(str(p.id)) and int(p.get("injury", 0)) == 0)
	cible = str(sains[0].id) if not sains.is_empty() else str(ids[0])
	var Choix: Script = load("res://ui/immersive08/centre_vrais_choix.gd")
	for taille in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await dimensionner(taille)
		await ouvrir()
		var cle := "vrais choix %dx%d" % [taille.x, taille.y]
		verifier(signe_liste(cible) == "convoite", cle + " : œil « convoité » sur la ligne du Parcours")
		mesurer(cle)
		for def: Array in [["CVSpecialisation", "specialisation", ["puissance", "vitesse", "endurance", "technique"]], ["CVAccompagnement", "accompagnement", ["technique", "mental", "physique"]]]:
			for choix: String in def[2]:
				var b := noeud("%s_%s" % [def[0], choix])
				var attendues: Array = Choix.qualites(donnees(), str(def[1]), choix)
				var affichees: Array = b.find_children("Qualite_*", "Label", true, false).map(func(l: Label): return l.text) if b != null else []
				verifier(attendues.size() == (regles[def[1]][choix] as Array).size() and affichees == attendues, "%s : qualités visées par %s %s (%s)" % [cle, def[1], choix, affichees])
				for l: Label in (b.find_children("Qualite_*", "Label", true, false) if b != null else []):
					verifier(b.get_global_rect().grow(1).encloses(l.get_global_rect()), "%s : « %s » dans son bouton" % [cle, l.text])
		var etat := signes()
		var cout := etat[1] as Control
		verifier(cout != null and (cout.find_child("Valeur_condition", true, false) as Label).text == "−%d" % int(regles.stage.condition) and int(regles.stage.condition) == 25, cle + " : coût du stage chiffré (condition)")
		verifier(cout != null and cout.find_child("Valeur_fatigue", true, false) != null and cout.find_child("Valeur_expérience", true, false) != null, cle + " : fatigue et expérience du stage")
		verifier(cout != null and noeud(NOM + "Bloc_Son avenir").get_global_rect().encloses(cout.get_global_rect()) and cout.get_global_rect().position.y >= noeud("CVAutres_u20").get_global_rect().end.y - 1.0, cle + " : coût sous le bouton du stage")
		verifier(etat[2] != null and str((etat[2] as Control).get_meta("etat")) == "convoite", cle + " : signe « convoité » dans la fenêtre")
		verifier((noeud(NOM + "ConvoiteClub") != null) == (not Choix.club(donnees(), cible).is_empty()), cle + " : club nommé seulement s'il est connu")
		verifier(noeud("CVEngagement_1").find_child("Cadenas", true, false) == null and noeud("CVEngagement_2").find_child("Cadenas", true, false) != null and noeud("CVEngagement_3").find_child("Cadenas", true, false) != null, cle + " : cadenas sur les contrats de deux et trois ans seulement")
		for n: Node in noeud(NOM + "Panneau").find_children("*", "Control", true, false):
			if str(n.name).begins_with("Qualite_") or n == cout or n == etat[2]: verifier((n as Control).tooltip_text.is_empty(), cle + " : aucune bulle sur " + str(n.name))
		await capture("vrais-choix-" + ("%dx%d" % [taille.x, taille.y]))
		load("res://ui/petite_fenetre.gd").fermer_derniere(self)
		await poser(8)
	# Un contrat d'un an finit avec la saison : toujours convoité. Fidélisé : protégé, dans la fenêtre et dans la liste.
	await dimensionner(Vector2i(1920, 1080))
	await ouvrir()
	await cliquer("CVEngagement_1", true)
	verifier(str((signes()[2] as Control).get_meta("etat")) == "convoite", "contrat d'un an : toujours convoité")
	await cliquer("CVAutres_fideliser", true)
	verifier(choisi("CVAutres_fideliser") and str((signes()[2] as Control).get_meta("etat")) == "protege", "fidélisé : signe « protégé »")
	await capture("vrais-choix-protege-1920x1080")
	load("res://ui/petite_fenetre.gd").fermer_derniere(self)
	await poser(8)
	verifier(signe_liste(cible) == "protege", "fidélisé : cadenas sur la ligne du Parcours")
	# Un autre convoité, engagé deux ans : protégé lui aussi.
	var autre := ""
	for id: String in ids:
		if id != cible and autre.is_empty() and not bool(V_joueur(id).get("sansContrat", false)): autre = id
	if not autre.is_empty():
		cible = autre
		await ouvrir()
		await cliquer("CVEngagement_2", true)
		verifier(str((signes()[2] as Control).get_meta("etat")) == "protege", "contrat de deux ans : signe « protégé »")
		load("res://ui/petite_fenetre.gd").fermer_derniere(self)
		await poser(8)
		verifier(signe_liste(cible) == "protege", "contrat de deux ans : cadenas sur la ligne du Parcours")

func V_joueur(id: String) -> Dictionary:
	for p: Dictionary in donnees().players:
		if str(p.id) == id: return p
	return {}

func dimensionner(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(10)

func cliquer(nom: String, confirmation := false) -> void:
	var b := noeud(nom) as Button
	verifier(b != null and not b.disabled, "commande disponible : " + nom)
	if b == null or b.disabled: return
	b.pressed.emit()
	await poser(4)
	if confirmation:
		var dialogue: ConfirmationDialog = null
		for d: Node in app.find_children("*", "ConfirmationDialog", true, false):
			if (d as ConfirmationDialog).visible: dialogue = d
		verifier(dialogue != null, "dépense confirmée avant d'être engagée : " + nom)
		if dialogue == null: return
		dialogue.get_ok_button().pressed.emit()
		await poser(2)
	await attendre_moteur()
	verifier(app.find_child(NOM, true, false) != null, "fenêtre rouverte après " + nom)

func ouvrir_sa_fiche() -> void:
	await ouvrir()
	(noeud(NOM + "Fiche") as Button).pressed.emit(); await poser(30)
	verifier(app.find_child(NOM, true, false) == null, "Fiche : la fenêtre se ferme")
	var retour := app.find_child("PlayerBackToSquad", true, false) as Button
	verifier(retour != null and retour.is_visible_in_tree() and "formation" in retour.text, "Fiche : la page du jeune est affichée")
	var nom := str(joueur().name).to_upper()
	var affiches := app.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree() and nom.split(" ")[-1] in l.text.to_upper())
	verifier(not affiches.is_empty(), "Fiche : le nom du jeune est à l'écran (%s)" % nom)

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	await load("res://qa_runner.gd").settle_club_meetings(app, self, verifier)
	app._navigate("Centre"); await poser(12)
	var contexte: Dictionary = donnees().context.duplicate()
	contexte.confirmed = true
	app._command("academy_activate", contexte)
	await attendre_moteur()
	verifier(donnees().get("active", false), "parcours activés par la vraie commande")
	if OS.get_environment("CD_FORMATION_MARQUE") == "1":
		await vrais_choix()
		print("PARCOURS_FENETRE ", JSON.stringify({"controles": controles, "joueur": cible, "failures": echecs}))
		app.closing = true
		app.bridge.stop()
		quit(0 if echecs.is_empty() else 1)
		return
	verifier(not donnees().has("vraisChoix"), "ancienne carrière : le moteur n'annonce aucun vrai choix")
	# L'Espoir le plus complet : d'abord ceux qu'un club courtise et qui ont des mentors à leur poste.
	var meilleur := -1
	for p: Dictionary in donnees().players:
		var note: int = donnees().seniors.filter(func(s: Dictionary): return s.pos == p.pos and int(s.age) >= 23).size()
		note = mini(note, 2) + (10 if donnees().offers.any(func(o: Dictionary): return str(o.id) == str(p.id) and not o.clubs.is_empty()) else 0) + (5 if int(p.age) <= 19 and int(p.get("injury", 0)) == 0 else 0)
		if note > meilleur:
			meilleur = note
			cible = str(p.id)
	for taille in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(1024, 576)]:
		await dimensionner(taille)
		await ouvrir()
		var cle := "%dx%d" % [taille.x, taille.y]
		mesurer(cle)
		# Ancienne carrière : ni qualités visées, ni coût du stage, ni convoité, ni cadenas ; aucune ligne marquée.
		var etat := signes()
		verifier(etat[0] == 0 and etat[1] == null and etat[2] == null and etat[3] == 0, cle + " : aucun signe des vrais choix sans la marque " + str(etat))
		verifier(app.find_children("CentreConvoite", "", true, false).is_empty(), cle + " : aucune ligne « convoité » sans la marque")
		await capture("fenetre-" + cle)
		verifier(load("res://ui/petite_fenetre.gd").fermer_derniere(self), cle + " : Échap ferme la fenêtre")
		await poser(8)
		verifier(app.find_child(NOM, true, false) == null and app.route == "Centre", cle + " : retour au Parcours")
	await dimensionner(Vector2i(1920, 1080))
	await ouvrir()
	await cliquer("CVObjectif_progression")
	verifier(choisi("CVObjectif_progression"), "objectif gardé")
	await cliquer("CVCharge_intensive")
	verifier(str(joueur().load) == "intensive" and choisi("CVCharge_intensive"), "charge gardée")
	await cliquer("CVSpecialisation_vitesse")
	verifier(str(joueur().program) == "vitesse" and choisi("CVSpecialisation_vitesse"), "spécialisation gardée")
	var mentors := app.find_child(NOM, true, false).find_children("CVMentor_*", "Button", true, false)
	if not mentors.is_empty():
		var nom := str(mentors[0].name)
		await cliquer(nom)
		verifier(choisi(nom), "mentor gardé")
	var caisse := float(donnees().cash)
	await cliquer("CVAccompagnement_mental", true)
	verifier(float(donnees().cash) < caisse, "accompagnement débité")
	verifier((noeud("CVAccompagnement_technique") as Button).disabled, "un accompagnement par semaine")
	await cliquer("CVEngagement_2", true)
	verifier(choisi("CVEngagement_2") and (noeud("CVEngagement_1") as Button).disabled and not (noeud("CVEngagement_3") as Button).disabled, "contrat Espoir posé sur deux saisons")
	var textes: Array = noeud("CVEngagement_2").find_children("*", "Label", true, false).map(func(l: Label): return l.text)
	verifier(textes.has("SIGNÉ") and not textes.any(func(t: String): return "€" in t), "contrat en cours marqué « Signé », sans somme : " + str(textes))
	var stage := noeud("CVAutres_u20") as Button
	if stage != null and not stage.disabled:
		await cliquer("CVAutres_u20")
		verifier(choisi("CVAutres_u20"), "stage U20 marqué")
	if noeud("CVAutres_fideliser") != null and not (noeud("CVAutres_fideliser") as Button).disabled:
		await cliquer("CVAutres_fideliser", true)
		verifier(choisi("CVAutres_fideliser"), "fidélisation marquée")
	await cliquer("CVEntretien_minutes")
	verifier(choisi("CVEntretien_minutes"), "entretien gardé")
	await cliquer("CVAmbition_patienter")
	verifier(choisi("CVAmbition_patienter") and (noeud("CVAmbition_accompagner") as Button).disabled, "une réponse à l'ambition par saison")
	for taille in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		await dimensionner(taille)
		await ouvrir()
		var cle := "%dx%d" % [taille.x, taille.y]
		mesurer(cle + " réglé")
		await capture("fenetre-reglee-" + cle)
		load("res://ui/petite_fenetre.gd").fermer_derniere(self)
		await poser(8)
	# La fiche complète du jeune depuis la fenêtre : elle s'affiche à son nom.
	await ouvrir_sa_fiche()
	await capture("fiche-1280x720")
	# Précédent (barre haute) ramène au Centre ; « Retour à la formation » (et Échap) mène à la Formation.
	var precedent: Button = app.navigation_controller._back
	verifier(is_instance_valid(precedent) and not precedent.disabled, "Précédent disponible depuis la fiche")
	if is_instance_valid(precedent): precedent.pressed.emit()
	await poser(30)
	verifier(app.route == "Centre" and app.find_child("PlayerBackToSquad", true, false) == null, "Précédent : retour au Centre (%s)" % app.route)
	await ouvrir_sa_fiche()
	var retour := app.find_child("PlayerBackToSquad", true, false) as Button
	if retour != null: retour.pressed.emit()
	await poser(30)
	verifier(app.route == "Formation" and app.find_child("PlayerBackToSquad", true, false) == null, "« Retour à la formation » : Formation (%s)" % app.route)
	print("PARCOURS_FENETRE ", JSON.stringify({"controles": controles, "joueur": cible, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
