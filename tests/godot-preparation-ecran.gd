extends SceneTree
## Écran « Préparation » (dossier adverse, revue DA du 19/11/2026) : tout ce qui a l'air cliquable change d'écran ou de
## sous-page, aucune petite fenêtre ouverte par un clic (hors « Préparer la suite » et « La reprise », partagées),
## aucun or hors Continuer, remarque de l'adjoint lue dans le staff. Carrière world-champ préparée par le .cjs.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const ClubSheet = preload("res://ui/immersive08/club_sheet_canvas.gd")
const Notation = preload("res://ui/notation_staff.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var proof := OS.get_environment("CD_PREPARATION_ARTIFACTS")

func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: " + message)
func settle() -> void:
	for i in 12: await process_frame
func worker() -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await settle()
func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await worker()
	check(app.bridge.last_response_ok, "Worker réel " + id + " : " + app.last_error)
func named(id: String) -> Control: return app.body.find_child(id, true, false)

## Fenêtres visibles (AcceptDialog, popup, Window) sous la racine, hors fenêtre principale.
func open_windows() -> Array[String]:
	var found: Array[String] = []
	for node: Node in root.find_children("*", "Window", true, false):
		if (node as Window).visible: found.append(str(node.name))
	return found

func reset() -> void:
	app._clear_dialogs()
	app.management_ui.preparation = {"tab":0,"outer":[0,0,0],"attack":0,"defense":0,"focus":["","",""],"sub":""}
	app._navigate("Bureau")
	await settle()
	app._navigate("Préparation")
	await settle()

## Presse la commande et renvoie un résumé « route|onglet|sous-page » après le clic.
func press(button: Button) -> String:
	button.pressed.emit()
	await settle()
	var prep: Dictionary = app.management_ui.get("preparation", {})
	return "%s|%s|%s" % [app.route, str(prep.get("tab", 0)), str(prep.get("sub", ""))]

## Maquettes du 07/12/2026 : « Adopter » le plan du staff est le seul aplat doré permis sur la Préparation.
const ADOPTER := ["PreparationAdoptPlan", "AdoptDossierPlan"]

func gold_used(node: Node) -> int:
	var count := 0
	for control: Node in node.find_children("*", "Control", true, false):
		if str(control.name) in ADOPTER: continue
		# Barre « Qui mène le match ? » : contour doré de la maquette choisie par Léo (10/12/2026), sans aplat.
		if str(control.name) == "QuiMeneBarre" or (control as Control).find_parent("QuiMeneBarre") != null: continue
		# Charte finale : le doré de l'adversaire dans une comparaison (barres du rapport de force) n'est pas une action.
		if str(control.name).begins_with("PreparationBarreAdverse"): continue
		# Charte finale : un texte doré (attention, toujours avec un mot) est permis ; seul l'aplat doré est réservé à Continuer.
		for style_name: String in ["panel", "normal", "hover", "pressed", "focus"]:
			var style := (control as Control).get_theme_stylebox(style_name) as StyleBoxFlat
			if style != null and (style.bg_color.is_equal_approx(Charte.OR) or style.bg_color.is_equal_approx(Charte.OR_VIF) or style.border_color.is_equal_approx(Charte.OR)): count += 1
	return count

func ouvrir_consignes() -> void:
	await reset()
	await press(named("PreparationTabConsignes") as Button)

## Consignes (option A de la revue du 21/11) : chaque tuile a son schéma et ses pastilles, et la tuile entière choisit
## l'intention (vraie commande set_tactics), sans toucher l'autre côté ; aucune phrase d'aide visible.
func consignes_tuiles() -> void:
	await ouvrir_consignes()
	for cote: Array in [["attack", "attacks", "Attack", "defense"], ["defense", "defenses", "Defense", "attack"]]:
		var options: Array = app.model.tactics.get(cote[1], [])
		check(options.size() >= 2, "Intentions disponibles : " + str(cote[0]))
		for option: Dictionary in options:
			await ouvrir_consignes()
			var id := "Preparation%s_%s" % [cote[2], str(option.id)]
			var tuile := named(id) as Button
			check(tuile != null and tuile.has_meta("tactic_id"), "Tuile cliquable " + id)
			check(named("Schema_" + str(option.id)) != null, "Schéma de terrain dessiné pour " + id)
			var parent := tuile.get_parent() if tuile != null else null
			var effets := 0
			if parent != null:
				for enfant: Node in parent.get_children():
					if str(enfant.name).begins_with("Effet_"): effets += 1
			check(effets >= 2, "Au moins deux pastilles d'effet sur " + id)
			if tuile == null or tuile.disabled: continue
			var autre: String = app.model.tactics.get(cote[3])
			tuile.pressed.emit()
			await worker()
			check(str(app.model.tactics.get(cote[0])) == str(option.id) and str(app.model.tactics.get(cote[3])) == autre, "Clic sur %s : intention choisie, l'autre côté conservé" % id)
			check(named("Preparation%s_%s" % [cote[2], str(option.id)]) != null and named("PreparationChoix" + str(cote[2])) != null, "Pastille du choix affichée après " + id)
	var phrases: Array[String] = []
	for label: Node in named("PreparationConsignes").find_children("*", "Label", true, false):
		if (label as Label).is_visible_in_tree() and (label as Label).text.split(" ").size() >= 7: phrases.append((label as Label).text)
	check(phrases.is_empty(), "Aucune phrase d'aide à l'écran des consignes : " + str(phrases))
	for id in ["PreparationIntentInfoAttack", "PreparationIntentInfoDefense", "PreparationZonesInfo"]:
		check(named(id) != null and not (named(id) as Control).tooltip_text.is_empty(), "Explication rangée dans le « i » " + id)
	var zones := named("PreparationOpenZones") as Button
	if zones != null:
		var resume := await press(zones)
		check(app.route == "Plan de jeu", "Consignes par zone : ouvre le carnet de jeu (%s)" % resume)

## Match en direct : la pastille d'état et « Mettre en pause » tiennent dans l'en-tête, sans chevaucher titre, choix ni « i ».
func consignes_direct() -> void:
	await ouvrir_consignes()
	var page := app.find_child("ImmersivePreparation", true, false)
	check(page != null, "Page de préparation présente")
	if page == null: return
	var contexte = page.match_context
	var faux: Dictionary = app.model.duplicate()
	for etat: Array in [[{"minute": 23, "teams": [], "score": [3, 0]}, "En direct", true], [{"minute": 41, "paused": true}, "En pause", false], [{"minute": 40, "atBreak": true}, "Mi-temps", false]]:
		faux.live = etat[0]
		contexte._on_model_changed(faux)
		var rangee = named("PreparationMatchStateRow")
		rangee.maj()
		await settle()
		var pastille := rangee.find_child("PreparationMatchStatePastille", true, false) as Control
		check(pastille != null and pastille.is_visible_in_tree(), "Pastille d'état « %s » visible" % etat[1])
		var mot: Array = pastille.find_children("*", "Label", true, false) if pastille != null else []
		check(not mot.is_empty() and (mot[0] as Label).text == etat[1], "Mot de l'état : " + str(etat[1]))
		check(pastille != null and not pastille.tooltip_text.is_empty(), "Phrase complète de l'état en infobulle")
		var pause := named("PreparationPauseMatch") as Control
		check(pause.visible == etat[2], "Bouton pause visible seulement en direct (%s)" % etat[1])
		var zones: Array[Control] = [pastille, named("PreparationChoixAttack"), named("PreparationIntentInfoAttack"), named("PreparationAttackScroll")]
		if pause.visible: zones.append(pause)
		var titre := named("PreparationAttack").find_child("CardTitle", true, false) as Control
		if titre != null: zones.append(titre)
		for i in zones.size():
			for j in range(i + 1, zones.size()):
				if zones[i] == null or zones[j] == null: continue
				# Le titre de carte occupe toute la largeur : seule sa partie écrite compte.
				var a := zones[i].get_global_rect()
				var b := zones[j].get_global_rect()
				if zones[i] == titre or zones[j] == titre: continue
				check(not a.grow(-1).intersects(b.grow(-1)), "En-tête en direct sans chevauchement : %s / %s" % [zones[i].name, zones[j].name])
		var carte := named("PreparationAttack") as Control
		check(carte.get_global_rect().grow(1).encloses(pastille.get_global_rect()) and carte.get_global_rect().grow(1).encloses(pause.get_global_rect()), "État et pause dans la carte (%s)" % etat[1])
		if etat[1] == "En direct" and not DisplayServer.get_name() == "headless" and not proof.is_empty():
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(proof.path_join("preparation-consignes-direct-1920.png")) == OK, "Capture des consignes en direct")
	contexte._on_model_changed(app.model)
	named("PreparationMatchStateRow").call("maj")
	await settle()
	check(not (named("PreparationMatchStateRow") as Control).visible and not named("PreparationPauseMatch").visible, "Avant le match : ni état ni pause")

## Plan du staff : intention, lignes du rapport de force et pastilles d'effet mènent toutes quelque part.
func plan_du_staff() -> void:
	await reset()
	await press(named("OpenOppositionDossier") as Button)
	check(named("PreparationAdvice") != null, "Plan du staff ouvert")
	var ids: Array[String] = []
	for pattern in ["PreparationAdviceIntent_*", "PreparationAdviceSector_*", "PreparationAdviceCondition", "PreparationAdviceEffect_*Zone"]:
		for button: Node in app.find_children(pattern, "Button", true, false): ids.append(str(button.name))
	check(ids.filter(func(i: String): return i.begins_with("PreparationAdviceIntent_")).size() == 2, "Deux intentions conseillées cliquables")
	check(ids.filter(func(i: String): return i.begins_with("PreparationAdviceEffect_")).size() >= 4, "Pastilles d'effet du plan cliquables")
	check(ids.filter(func(i: String): return i.begins_with("PreparationAdviceSector_")).size() >= 1, "Barres du rapport de force cliquables")
	for id in ids:
		await reset()
		await press(named("OpenOppositionDossier") as Button)
		var button := named(id) as Button
		if button == null:
			check(false, "Commande retrouvée : " + id)
			continue
		var resume := await press(button)
		check(resume != "Préparation|0|conseils", "« %s » mène ailleurs (%s)" % [id, resume])
		if id.begins_with("PreparationAdviceIntent_") or id.begins_with("PreparationAdviceEffect_"):
			check(resume == "Préparation|1|", "« %s » ouvre l'onglet Consignes (%s)" % [id, resume])
	var phrases: Array[String] = []
	await reset()
	await press(named("OpenOppositionDossier") as Button)
	for label: Node in named("PreparationAdvice").find_children("*", "Label", true, false):
		if (label as Label).is_visible_in_tree() and (label as Label).text.split(" ").size() >= 7: phrases.append((label as Label).text)
	check(phrases.is_empty(), "Aucune phrase dans le plan du staff : " + str(phrases))
	var adopter := named("AdoptDossierPlan") as Button
	check(adopter != null, "Adopter ce plan présent")
	if adopter != null and not adopter.disabled:
		var conseil: Dictionary = app.model.decisions.preparation.get("advice", {})
		adopter.pressed.emit()
		await worker()
		check(app.model.tactics.attack == conseil.get("attack") and app.model.tactics.defense == conseil.get("defence"), "Adopter ce plan applique les deux intentions")

## Souris brute (appui, déplacement, relâchement séparés) : le clic peut ainsi chevaucher la réponse du moteur.
func pointeur(point: Vector2, appui: Variant, maintenu: bool = false) -> void:
	var event: InputEventMouse
	if appui == null: event = InputEventMouseMotion.new()
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = appui
	event.position = point
	event.global_position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if appui == true or maintenu else 0
	root.push_input(event, true)

## 1re ouverture rejouée : fiche du club adverse oubliée, la Préparation la redemande au moteur (« Leur XV probable »).
func ouvrir_comme_la_premiere_fois() -> void:
	app._navigate("Bureau")
	await command("snapshot")
	for meta: String in ["club_sheet_cache", "club_sheet_requested"]:
		if app.has_meta(meta): app.remove_meta(meta)
	app.management_ui.preparation = {"tab":0,"outer":[0,0,0],"attack":0,"defense":0,"focus":["","",""],"sub":""}
	app._navigate("Préparation")
	await process_frame

## Bug du 02/12/2026 : à la 1re ouverture, la réponse « club_sheet » redessinait l'écran entre l'appui et le
## relâchement, le bouton enfoncé disparaissait et le clic était perdu. Rien n'est chronométré : on appuie, on attend
## l'état « réponse reçue », on relâche.
func clic_pendant_la_reponse() -> void:
	root.size = Vector2i(1280, 800)
	DisplayServer.window_set_size(root.size)
	await settle()
	# [bouton, « route|onglet|sous-page » attendu ; "" : relâché hors du bouton ; "set_tactics" : commande envoyée]
	for cas: Array in [["PreparationTabConsignes", "Préparation|1|"], ["PreparationTabEntrainement", "Préparation|2|"], ["PreparationComposition", "Composition|0|"], ["PreparationOpenPlaybook", "Plan de jeu|0|"], ["PreparationManagerPlanning", "Préparation|0|planning"], ["OpenOppositionDossier", "Préparation|0|conseils"], ["PreparationTabConsignes", ""], ["PreparationAdoptPlan", "set_tactics"]]:
		var id: String = cas[0]
		var attendu: String = cas[1]
		await ouvrir_comme_la_premiere_fois()
		var bouton := named(id) as Button
		check(bouton != null and not bouton.disabled, "1re ouverture : bouton présent " + id)
		if bouton == null or bouton.disabled: continue
		var recu := [false]
		bouton.button_down.connect(func(): recu[0] = true)
		var point: Vector2 = bouton.get_global_transform() * (bouton.size * .5)
		var envois: int = app.bridge.sent_commands.count("set_tactics")
		pointeur(point, null)
		pointeur(point, true)
		check(recu[0] and app.waiting and app.last_command == "club_sheet", "Appui reçu avant la réponse du moteur : " + id)
		await worker()
		check(app.model.get("clubSheet") is Dictionary, "Réponse du moteur arrivée bouton enfoncé : " + id)
		if attendu.is_empty():
			var ailleurs := Vector2(point.x, root.size.y - 4)
			pointeur(ailleurs, null, true)
			pointeur(ailleurs, false)
		else: pointeur(point, false)
		await worker()
		var prep: Dictionary = app.management_ui.get("preparation", {})
		var resume := "%s|%s|%s" % [app.route, str(prep.get("tab", 0)), str(prep.get("sub", ""))]
		if attendu == "set_tactics":
			check(app.bridge.sent_commands.count("set_tactics") == envois + 1, "Clic gardé à la 1re ouverture : %s envoie la consigne" % id)
		elif attendu.is_empty():
			# Clic annulé : rien ne s'ouvre, et l'écran se met quand même à jour une fois le bouton relâché.
			check(resume == "Préparation|0|", "Relâché ailleurs : rien ne s'ouvre (%s)" % resume)
			check(app.find_children("PreparationTheirXIName_*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion()).size() == 15, "Relâché ailleurs : leur XV probable s'affiche ensuite")
		else:
			check(resume == attendu, "Clic gardé à la 1re ouverture : %s (%s)" % [id, resume])
		app._clear_dialogs()
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	await settle()

## Textes visibles d'un bloc qui ne tiennent pas dans leur case, ou posés hors de la zone de page : liste vide attendue.
func coupes(racine: Node) -> Array[String]:
	var trouvees: Array[String] = []
	var cadre: Rect2 = (app.body_scroll as Control).get_global_rect().grow(1.5)
	for noeud: Node in racine.find_children("*", "Control", true, false):
		if not (noeud is Label or noeud is Button) or not (noeud as Control).is_visible_in_tree() or noeud.is_queued_for_deletion(): continue
		var control := noeud as Control
		var texte: String = control.get("text")
		if texte.is_empty(): continue
		if not cadre.encloses(control.get_global_rect()): trouvees.append("hors page %s « %s » %s" % [control.name, texte, str(control.get_global_rect())])
		var police := control.get_theme_font("font")
		var large := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x
		var dispo := control.size.x
		if control is Button:
			var style := control.get_theme_stylebox("normal")
			dispo -= style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)
			if (control as Button).icon != null: dispo -= minf(float((control as Button).icon.get_width()), float(control.get_theme_constant("icon_max_width")))
		elif (control as Label).autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		if large > dispo + 1.5: trouvees.append("coupé %s « %s » %.0f > %.0f" % [control.name, texte, large, dispo])
	return trouvees

## Le terrain titré « probable » montre la composition probable du moteur, pas le XV habituel. La fiche lue est
## modifiée le temps du contrôle : maillots 1 et 2 habituels inversés, maillot 3 tenu par un habituel blessé.
## Attendu : le terrain suit le probable aux maillots 1, 2 et 3 ; l'habituel blessé n'est qu'à droite, remplacé par lui.
func verifier_xv_probable() -> void:
	var fiche: Dictionary = ClubSheet.cached(app, int(app.model.get("decisions", {}).get("preparation", {}).get("opponent", {}).get("id", -1)))
	var effectif := {}
	for joueur: Dictionary in fiche.get("squad", []): effectif[str(joueur.get("id", ""))] = joueur
	var places := {}
	for emplacement: Dictionary in fiche.get("xv", {}).get("slots", []): places[int(emplacement.get("jersey", 0))] = emplacement
	var probable: Array = fiche.get("rapport", {}).get("probable", [])
	var libre: Dictionary = {}
	for joueur: Dictionary in fiche.get("squad", []):
		if not probable.has(str(joueur.get("id", ""))) and int(joueur.get("injury", 0)) == 0:
			libre = joueur
			break
	var complete := places.size() == 15 and probable.size() >= 15 and not probable.slice(0, 3).has(null) and not libre.is_empty()
	check(complete, "Fiche adverse complète pour le contrôle du XV probable")
	if not complete: return
	var avant: Array = [places[1].id, places[2].id, places[3].id, libre.get("injury", 0)]
	places[1].id = probable[1]
	places[2].id = probable[0]
	places[3].id = str(libre.get("id", ""))
	libre["injury"] = 3
	app._render()
	await settle()
	for attendu: Array in [["PreparationTheirXIName_1", probable[0]], ["PreparationTheirXIName_2", probable[1]], ["PreparationTheirXIName_3", probable[2]], ["PreparationAbsent0", libre.get("id", "")], ["PreparationRemplacant0", probable[2]]]:
		var lien := named(attendu[0])
		var mots := str(effectif.get(str(attendu[1]), {}).get("name", "")).to_upper().split(" ", false)
		var texte := "" if lien == null else str(lien.get("text")).to_upper()
		check(not mots.is_empty() and texte.contains(mots[mots.size() - 1].left(4)), "XV probable : %s montre « %s », attendu %s" % [attendu[0], texte, " ".join(mots)])
	for n in range(1, 16):
		var pose := named("PreparationTheirXIName_%d" % n)
		check(pose == null or str(pose.get_meta("entity_id", "")) != str(libre.get("id", "")), "XV probable : l'absent n'est pas sur le terrain (maillot %d)" % n)
	# Le tableau détaillé liste le même XV que le terrain.
	app.management_ui.preparation.sub = "xv"
	app._render()
	await settle()
	var signale := named("PreparationTheirAbsent0")
	check(signale != null and str(signale.get_meta("entity_id", "")) == str(libre.get("id", "")), "Tableau détaillé : l'habituel blessé est signalé parmi les absents")
	for attendu: Array in [[1, probable[0]], [2, probable[1]], [3, probable[2]]]:
		var lien := named("PreparationTheirXIName_%d" % attendu[0])
		var nom := str(effectif.get(str(attendu[1]), {}).get("name", "")).to_upper()
		var texte := "" if lien == null else str(lien.get("text")).to_upper()
		check(not nom.is_empty() and texte == nom, "Tableau détaillé : maillot %d « %s », attendu %s" % [attendu[0], texte, nom])
	app.management_ui.preparation.sub = ""
	places[1].id = avant[0]
	places[2].id = avant[1]
	places[3].id = avant[2]
	libre["injury"] = avant[3]
	app._render()
	await settle()

## Commandes visibles dont le plus petit côté affiché passe sous 24 px.
func petites_cibles(racines: Array) -> Array[String]:
	var trouvees: Array[String] = []
	for racine: Node in racines:
		if racine == null: continue
		for noeud: Node in racine.find_children("*", "BaseButton", true, false):
			var control := noeud as Control
			if not control.is_visible_in_tree() or noeud.is_queued_for_deletion(): continue
			var bornes := control.get_global_rect()
			if minf(bornes.size.x, bornes.size.y) < 23.9: trouvees.append("%s %.1f×%.1f" % [control.name, bornes.size.x, bornes.size.y])
	return trouvees

func sans_defilement() -> bool:
	if app.body_scroll == null: return true
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	return barre.max_value <= app.body_scroll.size.y + 1.5

## Les quatre vues des maquettes du 07/12/2026, aux trois tailles : ni défilement, ni texte coupé ; blocs en place.
func maquettes_du_07_12() -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		root.size = taille
		DisplayServer.window_set_size(taille)
		await settle()
		for vue: Array in [["", ["PreparationComparison", "PreparationPlanStaff", "PreparationRecommendation", "PreparationRecent", "PreparationTheirXI", "PreparationThreats"]],
				["adversaire", ["RapportAdverseAttaque", "RapportAdverseXV", "RapportAdverseDefense", "RapportAdverseZonesContre", "RapportAdverseTempsContre"]],
				["conseils", ["PreparationAdvice", "PreparationAdviceCard_attack", "PreparationAdviceCard_defense", "PreparationObservations", "AdoptDossierPlan"]],
				["reperes", ["PreparationAllChecks", "PreparationCountdown", "PreparationAllChecksCount", "PreparationSubBack", "PreparationComparison"]]]:
			var nom: String = vue[0] if not str(vue[0]).is_empty() else "dossier"
			var titre := "%s %dx%d" % [nom, taille.x, taille.y]
			await reset()
			if not str(vue[0]).is_empty():
				app.management_ui.preparation.sub = vue[0]
				app._render()
				await settle()
			for i in 240:
				if named(str(vue[1][1])) != null: break
				await process_frame
			await settle()
			for id: String in vue[1]:
				var bloc := app.find_child(id, true, false) as Control
				check(bloc != null and bloc.is_visible_in_tree(), "%s : bloc %s" % [titre, id])
			check(sans_defilement() and not (app.body_scroll as ScrollContainer).get_v_scroll_bar().visible, titre + " : aucun défilement de page, aucune barre")
			# Les panneaux descendent jusqu'au bas de la zone de travail (comme le Bureau), sans bande vide.
			if vue[0] != "reperes":
				var fond: float = (app.body_scroll as Control).get_global_rect().end.y
				var bas := 0.0
				for id: String in vue[1]:
					var bloc := app.find_child(id, true, false) as Control
					if bloc != null: bas = maxf(bas, bloc.get_global_rect().end.y)
				var panneau := app.find_child({"": "PreparationTheirXI", "adversaire": "RapportAdverseAttaque", "conseils": "PreparationAdvice"}[vue[0]], true, false) as Control
				bas = panneau.get_global_rect().end.y if panneau != null else bas
				# Le dossier finit par la barre « Qui mène le match ? », sous le XV.
				if vue[0] == "" and named("QuiMeneBarre") != null: bas = (named("QuiMeneBarre") as Control).get_global_rect().end.y
				check(fond - bas >= -1.0 and fond - bas <= taille.y * .008, "%s : panneaux jusqu'en bas (reste %.0f px)" % [titre, fond - bas])
			var page := app.find_child("ImmersivePreparation", true, false)
			var mauvais := coupes(page) if page != null else ["page absente"]
			check(mauvais.is_empty(), "%s : textes entiers et dans la page %s" % [titre, str(mauvais)])
			if taille.x == 1280:
				var petites := petites_cibles([page, app.find_child("PreparationAllChecks", true, false)])
				check(petites.is_empty(), "%s : commandes d’au moins 24 px %s" % [titre, str(petites)])
			var adopter := app.find_child("AdoptDossierPlan" if vue[0] == "conseils" else "PreparationAdoptPlan", true, false) as Button
			if adopter != null and not adopter.disabled:
				var style := adopter.get_theme_stylebox("normal") as StyleBoxFlat
				check(style != null and style.bg_color.is_equal_approx(Charte.OR), titre + " : « Adopter » doré tant que le plan n'est pas adopté")
			if not DisplayServer.get_name() == "headless" and not proof.is_empty():
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png(proof.path_join("preparation-%s-%d.png" % [nom, taille.x])) == OK, "Capture " + titre)

## ---- Contrôle du 07/12/2026 : gros totaux, pastilles d'absence, nombres concordants, une seule lettre ----------

## Rectangle réellement dessiné par un texte (alignement et police comptés), hauteur ramenée à l'encre.
func encre(control: Control) -> Rect2:
	var police := control.get_theme_font("font")
	var corps := control.get_theme_font_size("font_size")
	var large := police.get_string_size(str(control.get("text")), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	var boite := control.get_global_rect()
	var echelle: float = control.get_global_transform().get_scale().x
	large *= echelle
	var aligne: int = control.get("horizontal_alignment") if control is Label else (control as Button).alignment
	var x := boite.position.x
	if aligne == HORIZONTAL_ALIGNMENT_RIGHT: x = boite.end.x - large
	elif aligne == HORIZONTAL_ALIGNMENT_CENTER: x = boite.get_center().x - large / 2.0
	var base: float = boite.position.y + police.get_ascent(corps) * echelle if control is Label else boite.get_center().y + (police.get_ascent(corps) - police.get_descent(corps)) / 2.0 * echelle
	return Rect2(x, base - corps * .7 * echelle, large, corps * .72 * echelle)

## Textes visibles d'un bloc qui se recouvrent : liste vide attendue.
func chevauchements(racine: Node) -> Array[String]:
	var textes: Array[Control] = []
	for noeud: Node in racine.find_children("*", "Control", true, false):
		if not (noeud is Label or noeud is Button) or noeud.is_queued_for_deletion(): continue
		var control := noeud as Control
		if control.is_visible_in_tree() and not str(control.get("text")).strip_edges().is_empty(): textes.append(control)
	var trouves: Array[String] = []
	for i in textes.size():
		for j in range(i + 1, textes.size()):
			if encre(textes[i]).grow(-1).intersects(encre(textes[j]).grow(-1)): trouves.append("« %s » / « %s »" % [textes[i].get("text"), textes[j].get("text")])
	return trouves

func textes_de(racine: Node) -> Array[String]:
	var trouves: Array[String] = []
	if racine == null: return trouves
	for noeud: Node in racine.find_children("*", "Control", true, false):
		if (noeud is Label or noeud is Button) and (noeud as Control).is_visible_in_tree() and not noeud.is_queued_for_deletion(): trouves.append(str(noeud.get("text")))
	return trouves

func entiers(texte: String) -> Array[int]:
	var trouves: Array[int] = []
	for m: RegExMatch in RegEx.create_from_string("\\d+").search_all(texte): trouves.append(int(m.get_string()))
	return trouves

func ouvrir_vue(sous: String) -> void:
	await reset()
	if sous.is_empty(): return
	app.management_ui.preparation.sub = sous
	app._render()
	await settle()

func essais_fictifs(pour: bool, lots: Array) -> Array:
	var liste: Array = []
	for lot: Array in lots:
		for i in int(lot[0]): liste.append({"for": pour, "depth": lot[1], "origin": lot[2], "minute": lot[3], "score": [104, 87], "opponent": app.model.club.get("id")})
	return liste

## Distance entre deux rectangles (0 s'ils se touchent).
func ecart(a: Rect2, b: Rect2) -> float:
	return Vector2(maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x)), maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))).length()

## La pastille d'absence ne recouvre aucun visage, nom, repère ou autre pastille, et reste sur le terrain.
func pastilles_absence(prefixe: String, titre: String, attendues: Array) -> void:
	var cases: Array[Control] = []
	for n in range(1, 16):
		var case := app.find_child(prefixe + str(n), true, false) as Control
		if case != null and not case.is_queued_for_deletion(): cases.append(case)
	check(cases.size() == 15, "%s : quinze maillots (%d)" % [titre, cases.size()])
	var pelouse := (cases[0].get_parent().find_child("Pelouse", false, false) if not cases.is_empty() else null) as Control
	if pelouse == null and not cases.is_empty(): pelouse = cases[0].get_parent().get_parent().find_child("Pelouse", false, false) as Control
	var recouvrements: Array[String] = []
	for case in cases:
		var pastille := case.get_node_or_null(str(case.name) + "Absence") as Control
		if pastille == null or not pastille.is_visible_in_tree(): continue
		var rect := pastille.get_global_rect().grow(-1)
		if pelouse != null and not pelouse.get_global_rect().grow(2).encloses(rect): recouvrements.append("%s hors terrain" % pastille.name)
		for autre in cases:
			for enfant: Node in autre.get_children():
				if enfant == pastille or not enfant is Control or not (enfant as Control).is_visible_in_tree(): continue
				if rect.intersects((enfant as Control).get_global_rect().grow(-1)): recouvrements.append("%s sur %s/%s" % [pastille.name, autre.name, enfant.name])
	check(recouvrements.is_empty(), "%s : aucune pastille d'absence sur un voisin %s" % [titre, str(recouvrements)])
	# Chaque pastille est plus près du visage de son joueur que de tout autre visage (jamais posée « sur la tête » d'un voisin).
	var egarees: Array[String] = []
	for case in cases:
		var pastille := case.get_node_or_null(str(case.name) + "Absence") as Control
		if pastille == null: continue
		var chez_lui := ecart(pastille.get_global_rect(), (case.get_child(0) as Control).get_global_rect())
		for autre in cases:
			if autre != case and ecart(pastille.get_global_rect(), (autre.get_child(0) as Control).get_global_rect()) < chez_lui + 2.0: egarees.append("%s près de %s" % [pastille.name, autre.name])
	check(egarees.is_empty(), "%s : chaque pastille reste auprès de son joueur %s" % [titre, str(egarees)])
	for numero: int in attendues:
		var pastille := app.find_child(prefixe + str(numero) + "Absence", true, false) as Control
		check(pastille != null and pastille.is_visible_in_tree() and not textes_de(pastille).is_empty(), "%s : absence écrite au maillot %d" % [titre, numero])

## Terrain du XV probable (dossier ou rapport) : à chaque maillot le joueur probable disponible, sinon un maillot vide
## numéroté ; aucun absent, aucune pastille d'absence. Un joueur à surveiller posé porte son losange.
func terrain_probable(titre: String, case: String, nom: String, probable: Array, effectif: Dictionary, designes: Array) -> void:
	var ecarts: Array[String] = []
	for n in range(1, 16):
		var id := "" if probable[n - 1] == null else str(probable[n - 1])
		var joueur: Dictionary = effectif.get(id, {})
		if bool(joueur.get("onInternationalDuty", false)) or int(joueur.get("injury", 0)) > 0 or int(joueur.get("suspension", 0)) > 0: id = ""
		var cellule := named(case + str(n)) as Control
		var lien := named(nom + str(n))
		var pose := "" if lien == null else str(lien.get_meta("entity_id", ""))
		if cellule == null: ecarts.append("%d sans maillot" % n)
		elif pose != id: ecarts.append("%d : %s au lieu de %s" % [n, pose, id])
		elif cellule.has_meta("absence") or named(case + str(n) + "Absence") != null: ecarts.append("%d marqué absent" % n)
		elif id.is_empty() and not textes_de(cellule).has(str(n)): ecarts.append("%d vide sans numéro" % n)
		elif (named(case + str(n) + "Losange") != null) != designes.has(id): ecarts.append("%d losange" % n)
	check(ecarts.is_empty(), "%s : joueurs probables seulement, aucun absent %s" % [titre, str(ecarts)])

## À droite, tous les absents dans l'ordre des maillots : nom entier, cliquable, avec son (i) et son numéro, dans le panneau.
func absents_listes(titre: String, ids: Array, numeros: Array) -> void:
	var panneau := named("PreparationThreats") as Control
	var ecarts: Array[String] = []
	for i in ids.size():
		var lien := named("PreparationAbsent%d" % i) as Button
		if lien == null:
			ecarts.append("%d non listé" % i)
			continue
		var large := lien.get_theme_font("font").get_string_size(lien.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lien.get_theme_font_size("font_size")).x
		if str(lien.get_meta("entity_id", "")) != str(ids[i]): ecarts.append("%d autre joueur" % i)
		if lien.text.contains("…") or large > lien.size.x + 1.0: ecarts.append("%d coupé « %s »" % [i, lien.text])
		if not panneau.get_global_rect().grow(1).encloses(lien.get_global_rect()): ecarts.append("%d hors panneau" % i)
		if lien.find_children("CarteJoueurInfo_*", "", false, false).is_empty(): ecarts.append("%d sans (i)" % i)
		if not textes_de(named("PreparationAbsentNumero%d" % i)).has(str(numeros[i])): ecarts.append("%d numéro" % i)
		if named("PreparationAbsentDuree%d" % i) == null: ecarts.append("%d sans motif" % i)
	check(ecarts.is_empty() and named("PreparationAbsent%d" % ids.size()) == null, "%s : les %d absents listés %s" % [titre, ids.size(), str(ecarts)])
	colonne_alignee(titre)
	var compte := named("PreparationTheirXIAbsentsTexte") as Label
	check(compte != null and entiers(compte.text) == [ids.size()], "%s : en-tête = %d absents (%s)" % [titre, ids.size(), compte.text if compte != null else "absent"])
	check(chevauchements(panneau).is_empty(), "%s : colonne sans chevauchement %s" % [titre, str(chevauchements(panneau))])
	check(sans_defilement() and coupes(app.find_child("ImmersivePreparation", true, false)).is_empty(), "%s : ni défilement ni texte coupé %s" % [titre, str(coupes(app.find_child("ImmersivePreparation", true, false)))])
	var petites := petites_cibles([app.find_child("ImmersivePreparation", true, false)])
	if root.size.x == 1280: check(petites.is_empty(), "%s : commandes d’au moins 24 px %s" % [titre, str(petites)])

## Reconstruit la vue sur place (sans repasser par le Bureau) : la suite reste sous la limite de la CI.
func vue(sous: String) -> void:
	app.management_ui.preparation.sub = sous
	app._render()
	await settle()

## Rectangle d'un contrôle à l'écran, échelle du gabarit comprise.
func a_l_ecran(controle: Control) -> Rect2:
	return controle.get_global_transform() * Rect2(Vector2.ZERO, controle.size)

## Colonne de droite : chaque (i) à côté de son nom (centré, sans mordre sur les lettres) ; toutes les lignes de
## remplaçants alignées pareil, nom entier au même départ et lettre à droite, à la même place.
func colonne_alignee(titre: String) -> void:
	var panneau := named("PreparationThreats") as Control
	var ecarts: Array[String] = []
	var departs: Array = []
	var lettres: Array = []
	for prefixe: String in ["PreparationThreatName", "PreparationAbsent", "PreparationRemplacant"]:
		for i in 15:
			var lien := named(prefixe + str(i)) as Button
			if lien == null: continue
			var infos := lien.find_children("CarteJoueurInfo_*", "", false, false)
			if infos.is_empty():
				ecarts.append("%s%d sans (i)" % [prefixe, i])
				continue
			var cadre := a_l_ecran(lien)
			var echelle := cadre.size.x / maxf(1.0, lien.size.x)
			var marge := lien.get_theme_stylebox("normal").get_margin(SIDE_LEFT)
			var large := lien.get_theme_font("font").get_string_size(lien.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lien.get_theme_font_size("font_size")).x
			var fin := cadre.position.x + (marge + large) * echelle
			var info := a_l_ecran(infos[0] as Control)
			if info.position.x < fin - .5: ecarts.append("(i) sur « %s » (%.1f)" % [lien.text, fin - info.position.x])
			if absf(info.get_center().y - cadre.get_center().y) > 2.0: ecarts.append("(i) pas à côté de « %s » (%.1f)" % [lien.text, info.get_center().y - cadre.get_center().y])
			if not a_l_ecran(panneau).grow(1).encloses(info): ecarts.append("(i) de « %s » hors panneau" % lien.text)
			if prefixe != "PreparationRemplacant": continue
			if lien.text.contains("…") or large > lien.size.x + 1.0: ecarts.append("remplaçant coupé « %s »" % lien.text)
			departs.append(snappedf(cadre.position.x, 1.0))
			var niveau := named("PreparationRemplacantNiveau%d" % i) as Control
			if niveau == null: continue
			var pastille := a_l_ecran(niveau)
			lettres.append(snappedf(pastille.position.x, 1.0))
			if absf(pastille.get_center().y - cadre.get_center().y) > 3.0 or pastille.position.x < info.end.x - .5: ecarts.append("lettre de « %s » pas à droite sur sa ligne" % lien.text)
	for liste: Array in [departs, lettres]:
		if not liste.is_empty() and liste.max() - liste.min() > 1.0: ecarts.append("lignes désalignées %s" % str(liste))
	check(ecarts.is_empty(), "%s : colonne de droite alignée, (i) à côté des noms %s" % [titre, str(ecarts)])

## Choix B de Léo (07/12/2026) à 6, 10, 12 et 15 absents avec trois joueurs à surveiller, aux trois tailles.
func absents_nombreux(fiche: Dictionary, preparation: Dictionary, effectif: Dictionary, maillot: Dictionary, libres: Array) -> void:
	check(libres.size() >= 17, "Carrière d'essai : assez de joueurs hors XV (%d)" % libres.size())
	if libres.size() < 17: return
	var longs := ["Maxime BAUDOUIN", "Pierre TAOFIFENUA", "Wandile VAN DER MERWE", "Luc DELACROIX"]
	var noms := {}
	for i in longs.size():
		noms[i] = effectif[maillot[i + 1]].get("name", "")
		effectif[maillot[i + 1]]["name"] = longs[i]
	# Remplaçants aux noms longs (vu en jeu à 1280 : la lettre de « JACQUEMIN » passait dessous).
	var noms_remplacants: Array = [effectif[libres[0]].get("name", ""), effectif[libres[5]].get("name", "")]
	effectif[libres[0]]["name"] = "Émile JACQUEMIN"
	effectif[libres[5]]["name"] = "Hugo TAOFIFENUA"
	for nombre: int in [6, 10, 12, 15]:
		var absents: Array = [1, 2, 3, 4, 6, 10, 5, 7, 8, 9, 11, 13, 12, 14, 15].slice(0, nombre)
		absents.sort()
		var probable: Array = []
		for n in range(1, 16):
			probable.append(libres[n - 1] if absents.has(n) else maillot[n])
			effectif[maillot[n]]["onInternationalDuty"] = absents.has(n) and n != 2 and n != 3
			effectif[maillot[n]]["injury"] = 12 if absents.has(n) and n == 2 else 0
			effectif[maillot[n]]["suspension"] = 1 if absents.has(n) and n == 3 else 0
		fiche.rapport["probable"] = probable
		var designes: Array = [probable[9], probable[11], libres[16]]
		for i in 3:
			preparation.threats[i]["id"] = designes[i]
			preparation.threats[i]["name"] = effectif[designes[i]].get("name", "")
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
			root.size = taille
			DisplayServer.window_set_size(taille)
			await settle()
			var t := "%dx%d %d absents" % [taille.x, taille.y, nombre]
			await vue("")
			terrain_probable(t + " dossier", "PreparationTheirXICell", "PreparationTheirXIName_", probable, effectif, designes)
			absents_listes(t, absents.map(func(n: int): return maillot[n]), absents)
			var surveilles := named("PreparationTheirXIWatchTexte") as Label
			check(surveilles != null and entiers(surveilles.text) == [2, 1], "%s : 2 à surveiller posés, 1 hors XV (%s)" % [t, surveilles.text if surveilles != null else "absent"])
			for i in 3:
				var carte := named("PreparationThreat%d" % i) as Control
				check(carte != null and (named("PreparationThreats") as Control).get_global_rect().grow(1).encloses(carte.get_global_rect()) and named("PreparationThreatName%d" % i) != null, "%s : carte à surveiller %d dans le panneau" % [t, i])
			check(textes_de(named("PreparationThreat2")).any(func(v: String): return v.to_lower().contains("hors xv")), "%s : « hors XV » écrit sur sa carte %s" % [t, str(textes_de(named("PreparationThreat2")))])
			if not DisplayServer.get_name() == "headless" and not proof.is_empty():
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png(proof.path_join("preparation-%d-absents-%d.png" % [nombre, taille.x])) == OK, "Capture " + t)
			preload("res://ui/immersive08/preparation_adversaire.gd").mode_xv = "probable"
			await vue("adversaire")
			terrain_probable(t + " rapport probable", "RapportAdverseCase", "RapportAdverseNom", probable, effectif, designes)
			check(named("RapportAdverseAbsents") == null, "%s : « Probable » ne compte aucun absent" % t)
			(named("RapportAdverseXVModeLien_habituel") as Button).pressed.emit()
			await settle()
			var marques := named("RapportAdverseAbsents") as Label
			check(marques != null and entiers(marques.text) == [nombre], "%s : « Habituel » garde ses %d absents marqués (%s)" % [t, nombre, marques.text if marques != null else "absent"])
	# Maillot sans joueur disponible : vide et numéroté, l'absent reste listé.
	var trou: Array = fiche.rapport.probable.duplicate()
	trou[0] = null
	trou[1] = maillot[2]
	fiche.rapport["probable"] = trou
	await vue("")
	terrain_probable("Maillots sans joueur disponible", "PreparationTheirXICell", "PreparationTheirXIName_", trou, effectif, [trou[9], trou[11]])
	check(named("PreparationRemplacant0") == null, "Maillot vide : aucun remplaçant inventé")
	effectif[libres[0]]["name"] = noms_remplacants[0]
	effectif[libres[5]]["name"] = noms_remplacants[1]
	for i in longs.size(): effectif[maillot[i + 1]]["name"] = noms[i]

func controle_du_verificateur() -> void:
	await reset()
	var preparation: Dictionary = app.model.decisions.preparation
	var club_id := int(preparation.get("opponent", {}).get("id", -1))
	for i in 240:
		if not ClubSheet.cached(app, club_id).is_empty(): break
		await process_frame
	var fiche: Dictionary = ClubSheet.cached(app, club_id)
	var places: Array = fiche.get("xv", {}).get("slots", [])
	check(places.size() == 15 and preparation.get("threats", []).size() == 3, "Carrière d'essai : XV adverse complet et trois joueurs à surveiller")
	if places.size() != 15 or preparation.get("threats", []).size() != 3: return
	var fiche_avant: Dictionary = fiche.duplicate(true)
	var preparation_avant: Dictionary = preparation.duplicate(true)
	var effectif := {}
	for joueur: Dictionary in fiche.get("squad", []): effectif[str(joueur.get("id", ""))] = joueur
	var maillot := {}
	for place: Dictionary in places: maillot[int(place.get("jersey", 0))] = str(place.get("id", ""))
	# XV probable = XV habituel, trois joueurs à surveiller dont un hors XV, trois absents (2, 8, 9).
	var libres: Array = []
	for joueur: Dictionary in fiche.get("squad", []):
		joueur["injury"] = 0
		joueur["suspension"] = 0
		joueur["onInternationalDuty"] = false
		# Adversaire observé : sans observation, aucun joueur d'un autre club n'a de lettre à montrer.
		if not joueur.get("niveauCalcule") is Dictionary: joueur["niveauCalcule"] = {"niveau": 72.0}
		if not maillot.values().has(str(joueur.get("id", ""))): libres.append(str(joueur.get("id", "")))
	check(libres.size() >= 4, "Carrière d'essai : remplaçants disponibles")
	var probable: Array = []
	for n in range(1, 16): probable.append(maillot[n])
	probable[1] = libres[0]
	probable[7] = libres[1]
	probable[8] = libres[2]
	fiche.rapport["probable"] = probable
	fiche.rapport["dernier"] = range(1, 16).map(func(n: int): return maillot[n] if n != 10 else libres[3])
	effectif[maillot[2]]["onInternationalDuty"] = true
	effectif[maillot[8]]["injury"] = 1
	effectif[maillot[9]]["onInternationalDuty"] = true
	# Remplaçants aux noms longs (vu en jeu à 1280 : « BAUDO… »).
	effectif[libres[0]]["name"] = "Jean BAUDOUIN"
	effectif[libres[2]]["name"] = "Luc DELACROIX"
	var designes: Array = [maillot[10], maillot[12], libres[3]]
	for i in 3:
		var menace: Dictionary = preparation.threats[i]
		menace["id"] = designes[i]
		menace["name"] = effectif[designes[i]].get("name", "")
		menace.erase("note")
		menace.erase("knowledge")
		menace.erase("scouting")
	# Cas le plus long vu en jeu : poste long, joueur hors XV.
	preparation.threats[2]["pos"] = "Demi d’ouverture"
	preparation.threats[2]["age"] = 21
	# Gros totaux : 104 essais marqués, 29 encaissés ; 29 essais pour le marqueur, 104 plaquages ; scores à 3 chiffres.
	fiche.rapport["essais"] = essais_fictifs(true, [[29, 3, "j", 4], [13, 15, "b", 15], [60, 40, "j", 33], [2, 70, "m", 79]]) + essais_fictifs(false, [[13, 3, "b", 2], [16, 70, "j", 75]])
	fiche.rapport["sheets"] = 29
	effectif[maillot[14]]["tries"] = 104
	effectif[maillot[6]]["tackles"] = 1040
	preparation["recent"] = [{"score": [104, 87], "side": 0, "phase": "league", "round": 28, "opponentId": app.model.club.get("id")}]
	preparation["headToHead"] = preparation.recent.duplicate(true)
	preparation["signals"] = [
		{"kind": "opportunity", "title": "Conquête adverse fragile : mêlée", "evidence": "7 / 18 ballons conservés (39 %) sur 3 matchs documentés.", "advice": "Comparer tes titulaires à ce poste."},
		{"kind": "warning", "title": "Adversaire discipliné", "evidence": "104 pénalités concédées sur 29 matchs (3,6 par match).", "advice": "Ne pas construire le plan sur des pénalités."}]
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		root.size = taille
		DisplayServer.window_set_size(taille)
		await settle()
		var t := "%dx%d" % [taille.x, taille.y]
		# Dossier : nombres concordants, absents tous listés, une seule lettre, pastilles d'absence.
		await ouvrir_vue("")
		var page := app.find_child("ImmersivePreparation", true, false)
		check(coupes(page).is_empty(), "%s dossier gros nombres : textes entiers %s" % [t, str(coupes(page))])
		var entete: Array[Control] = []
		for id in ["PreparationTheirXIAbsentsTexte", "PreparationTheirXIWatchTexte", "PreparationTheirXIAll", "PreparationRapportAdverseLien"]:
			if named(id) != null: entete.append(named(id))
		for i in entete.size():
			for j in range(i + 1, entete.size()): check(not entete[i].get_global_rect().grow(-1).intersects(entete[j].get_global_rect().grow(-1)), "%s : en-tête du XV sans chevauchement %s / %s" % [t, entete[i].name, entete[j].name])
		var compte := named("PreparationTheirXIWatchTexte") as Label
		var nombres := entiers(compte.text) if compte != null else []
		check(nombres == [2, 1], "%s : « à surveiller » = 2 sur le terrain + 1 hors XV = 3 cartes (%s)" % [t, compte.text if compte != null else "absent"])
		check(textes_de(named("PreparationThreat2")).any(func(s: String): return s.to_lower().contains("hors xv")), "%s : la carte du joueur hors XV le dit" % t)
		for numero: int in [2, 8, 9]: check(named("PreparationAbsent%d" % [2, 8, 9].find(numero)) != null, "%s : absent n° %d listé" % [t, numero])
		check(named("PreparationAbsentsPlusTexte") == null, "%s : pas de « +1 » quand la liste tient" % t)
		colonne_alignee(t + " trois absents")
		for ligne in 3:
			var nom := named("PreparationAbsent%d" % ligne) as Control
			if nom != null: check((named("PreparationThreats") as Control).get_global_rect().grow(1).encloses(nom.get_global_rect()), "%s : absent %d dans le panneau" % [t, ligne])
		for ligne in 3:
			var remplacant := named("PreparationRemplacant%d" % ligne) as Button
			var entier := remplacant != null and not remplacant.text.contains("…")
			if entier: entier = remplacant.get_theme_font("font").get_string_size(remplacant.text, HORIZONTAL_ALIGNMENT_LEFT, -1, remplacant.get_theme_font_size("font_size")).x <= remplacant.size.x + 1.0
			check(entier, "%s : nom du remplaçant %d entier (%s)" % [t, ligne, remplacant.text if remplacant != null else "absent"])
		terrain_probable(t + " dossier", "PreparationTheirXICell", "PreparationTheirXIName_", probable, effectif, designes)
		check(chevauchements(named("PreparationThreats")).is_empty(), "%s : cartes et absents sans chevauchement %s" % [t, str(chevauchements(named("PreparationThreats")))])
		var lettres := {}
		for i in 3:
			var attendue := Notation.texte_note(Notation.lettre_champ(effectif[designes[i]], "rating", false, app.model))
			var pastille := named("PreparationThreatLevel%d" % i)
			lettres[i] = attendue
			check(attendue != "?" and pastille != null and str(pastille.get_meta("lettre", "")) == attendue, "%s : carte « à surveiller » %d, lettre %s du terrain (%s)" % [t, i, attendue, str(pastille.get_meta("lettre", "")) if pastille != null else "absente"])
		for numero: int in [10, 12]:
			var terrain := named("PreparationTheirXICell%dLettre" % numero)
			var rang := designes.find(maillot[numero])
			check(terrain != null and str(terrain.get_meta("lettre", "")) == lettres[rang], "%s : lettre du terrain au %d" % [t, numero])
		check(not textes_de(named("PreparationThreats")).any(func(s: String): return s.to_lower().contains("non observé")), "%s : plus de « non observé » quand une lettre existe" % t)
		# Conseils : observations en chiffres courts, rien de coupé, mêmes lettres.
		await ouvrir_vue("conseils")
		page = app.find_child("ImmersivePreparation", true, false)
		check(coupes(page).is_empty(), "%s conseils : textes entiers %s" % [t, str(coupes(page))])
		var observations := textes_de(named("PreparationObservations"))
		check(not observations.any(func(s: String): return s.split(" ", false).size() >= 7), "%s : aucune phrase dans les observations %s" % [t, str(observations)])
		for attendu: String in ["7/18", "39 %", "104", "3,6"]:
			check(observations.any(func(s: String): return s.contains(attendu)), "%s : observation chiffrée « %s »" % [t, attendu])
		check(chevauchements(named("PreparationObservations")).is_empty(), "%s : observations sans chevauchement %s" % [t, str(chevauchements(named("PreparationObservations")))])
		for i in 3:
			var pastille := named("PreparationAdviceThreatLevel%d" % i)
			check(pastille != null and str(pastille.get_meta("lettre", "")) == lettres[i], "%s : conseils, même lettre %s pour le joueur %d" % [t, lettres[i], i])
		# Rapport adverse : totaux entiers, sans chevauchement, au-dessus des barres.
		preload("res://ui/immersive08/preparation_adversaire.gd").mode_xv = "habituel"
		await ouvrir_vue("adversaire")
		page = app.find_child("ImmersivePreparation", true, false)
		check(coupes(page).is_empty(), "%s rapport gros totaux : textes entiers %s" % [t, str(coupes(page))])
		for cas: Array in [["RapportAdversePour", "104"], ["RapportAdverseContre", "29"]]:
			# Le grand chiffre et son mot sont sur la même ligne de base.
			var bases: Array = (named(cas[0]) as Control).find_children("*", "Label", true, false).map(func(l: Label): return l.get_global_rect().position.y + l.get_theme_font("font").get_ascent(l.get_theme_font_size("font_size")) * l.get_global_transform().get_scale().y)
			check(bases.size() == 2 and absf(bases[0] - bases[1]) <= taille.y * .006, "%s : chiffre %s posé sur la ligne de son mot %s" % [t, cas[1], str(bases)])
		for cas: Array in [["RapportAdverseAttaque", "RapportAdversePour", "104", "RapportAdverseZones"], ["RapportAdverseDefense", "RapportAdverseContre", "29", "RapportAdverseZonesContre"]]:
			var bloc := named(cas[1]) as Control
			var grands := bloc.find_children("*", "Label", true, false).filter(func(l: Label): return l.text == cas[2])
			check(grands.size() == 1, "%s : total %s écrit en entier" % [t, cas[2]])
			var colonne := named(cas[0]) as Control
			check(chevauchements(colonne).is_empty(), "%s %s : aucun texte l'un sur l'autre %s" % [t, cas[0], str(chevauchements(colonne))])
			for label: Label in bloc.find_children("*", "Label", true, false):
				check(encre(label).end.y <= (named(cas[3]) as Control).get_global_rect().position.y + 1.0 and colonne.get_global_rect().encloses(encre(label)), "%s : « %s » au-dessus des barres et dans la colonne" % [t, label.text])
		check(chevauchements(named("AdversaireCles")).is_empty(), "%s : hommes clés sans chevauchement %s" % [t, str(chevauchements(named("AdversaireCles")))])
		pastilles_absence("RapportAdverseCase", t + " rapport", [2, 8, 9])
		# Chaque mode : les compteurs du bas suivent le XV montré ; le focus reste rond et visible.
		for mode: String in ["dernier", "probable", "habituel"]:
			(named("RapportAdverseXVModeLien_" + mode) as Button).pressed.emit()
			await settle()
			var surveilles := 0
			var absents := 0
			for n in range(1, 16):
				var nom := named("RapportAdverseNom%d" % n)
				if nom != null and designes.has(str(nom.get_meta("entity_id", ""))): surveilles += 1
				var pastille := app.find_child("RapportAdverseCase%dAbsence" % n, true, false)
				if pastille != null and not pastille.is_queued_for_deletion(): absents += 1
			for compteur: Array in [["RapportAdverseSurveiller", surveilles], ["RapportAdverseAbsents", absents]]:
				var label := named(compteur[0]) as Label
				var lu := entiers(label.text)[0] if label != null else 0
				check(lu == compteur[1], "%s mode %s : %s = %d (affiché %d)" % [t, mode, compteur[0], compteur[1], lu])
			var focus := root.gui_get_focus_owner() as Button
			var style := focus.get_theme_stylebox("focus") as StyleBoxFlat if focus != null else null
			check(style != null and style.corner_radius_top_left >= int(focus.size.y / 2.0) and style.border_width_top >= 2 and style.expand_margin_top >= 1.0, "%s mode %s : focus rond, visible autour de la pastille" % [t, mode])
		# Tous les absents : aucune pastille ne chevauche, quel que soit le texte.
		for n in range(1, 16): effectif[maillot[n]]["onInternationalDuty"] = true
		await ouvrir_vue("")
		terrain_probable(t + " quinze absents dossier", "PreparationTheirXICell", "PreparationTheirXIName_", probable, effectif, designes)
		absents_listes(t + " quinze absents", range(1, 16).map(func(n: int): return maillot[n]), range(1, 16))
		await ouvrir_vue("adversaire")
		pastilles_absence("RapportAdverseCase", t + " quinze absents rapport", [])
		for n in range(1, 16): effectif[maillot[n]]["onInternationalDuty"] = n in [2, 9]
	# Deuxième contrôle : un à surveiller remplace un absent, six absents voisins, forme, focus, « Dernier » sans donnée.
	for n in range(1, 16):
		effectif[maillot[n]]["onInternationalDuty"] = n in [2, 8, 9]
		effectif[maillot[n]]["injury"] = 0
	fiche.rapport["dernier"] = null
	preparation.threats[0]["id"] = libres[0]
	preparation.threats[0]["name"] = effectif[libres[0]].get("name", "")
	preparation["recent"] = []
	for score: Array in [[31, 3], [3, 31], [9, 9]]: preparation.recent.append({"score": score, "side": 0, "phase": "league", "round": 5 - preparation.recent.size(), "opponentId": app.model.club.get("id")})
	effectif[maillot[6]]["average"] = 9.9
	effectif[maillot[6]]["matches"] = 29
	effectif[maillot[6]]["name"] = "Julien DELACROIX"
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		root.size = taille
		DisplayServer.window_set_size(taille)
		await settle()
		var t := "%dx%d" % [taille.x, taille.y]
		for n in range(1, 16): effectif[maillot[n]]["onInternationalDuty"] = n in [2, 8, 9]
		await ouvrir_vue("")
		var compte := named("PreparationTheirXIWatchTexte") as Label
		check(compte != null and entiers(compte.text) == [2, 1], "%s : un remplaçant d'absent compte dans le XV (%s)" % [t, compte.text if compte != null else "absent"])
		var carte := textes_de(named("PreparationThreat0"))
		check(carte.any(func(v: String): return v.to_lower().contains("n° 2")) and not carte.any(func(v: String): return v.to_lower().contains("hors xv")), "%s : sa carte dit son numéro, pas « hors XV » %s" % [t, str(carte)])
		var premier := named("PreparationRemplacant0")
		check(premier != null and str(premier.get_meta("entity_id", "")) == libres[0] and named("PreparationRemplacantLosange0") != null, "%s : son losange est dans les remplaçants" % t)
		for forme: String in ["PreparationOpponentForm", "PreparationHeroForm"]:
			var ronds: Array = range(3).map(func(i: int): return named(forme + str(i)) as Control)
			check(not ronds.has(null) and ronds[0].global_position.x > ronds[1].global_position.x and ronds[1].global_position.x > ronds[2].global_position.x, "%s : %s, le plus récent à droite" % [t, forme])
		for id: String in ["PreparationRapportAdverseLien", "PreparationBriefingAll", "PreparationTheirXIAll"]:
			var lien := named(id) as Button
			var style := lien.get_theme_stylebox("focus") as StyleBoxFlat if lien != null else null
			check(style != null and style.corner_radius_top_left >= 8 and style.border_width_top >= 2, "%s : focus arrondi sur %s" % [t, id])
		var canevas := app.find_child("ImmersivePreparation", true, false)
		check(canevas.has_method("_repere_court") and canevas._repere_court({"id": "international", "detail": "1 joueur retenu"}) == "1 absent" and canevas._repere_court({"id": "international", "detail": "7 joueurs retenus"}) == "7 absents", "%s : « 1 absent » accordé" % t)
		await ouvrir_vue("adversaire")
		var dernier := named("RapportAdverseXVModeLien_dernier") as Button
		check(dernier != null and dernier.disabled, "%s : « Dernier » inactif sans dernier XV" % t)
		(named("RapportAdverseXVModeLien_probable") as Button).pressed.emit()
		await settle()
		var vus := named("RapportAdverseSurveiller") as Label
		check(vus != null and entiers(vus.text) == [2], "%s : « Probable » compte les mêmes 2 à surveiller (%s)" % [t, vus.text if vus != null else "absent"])
		await ouvrir_vue("xv")
		for paire: Array in [[2, libres[0]], [8, libres[1]], [9, libres[2]]]:
			var nom := named("PreparationTheirXIName_%d" % paire[0])
			check(nom != null and str(nom.get_meta("entity_id", "")) == str(paire[1]), "%s tableau : le remplaçant est titulaire au %d" % [t, paire[0]])
		var losanges := app.find_children("PreparationTheirXILosange_*", "", true, false).filter(func(n: Node): return not n.is_queued_for_deletion())
		check(losanges.size() == 2, "%s tableau : 2 losanges comme l'en-tête (%d)" % [t, losanges.size()])
		for i in 3:
			var absent := named("PreparationTheirAbsent%d" % i)
			check(absent != null and str(absent.get_meta("entity_id", "")) == maillot[[2, 8, 9][i]], "%s tableau : absent %d signalé" % [t, i])
		var tableau := named("PreparationTheirXITable")
		check(not textes_de(tableau).any(func(v: String): return v.begins_with("Remarques lues") or v.contains("tirées des statistiques")), "%s tableau : pas de phrase explicative" % t)
		check(coupes(app.find_child("ImmersivePreparation", true, false)).is_empty(), "%s tableau : textes entiers %s" % [t, str(coupes(app.find_child("ImmersivePreparation", true, false)))])
		var mordus: Array[String] = []
		for banc: Node in app.find_children("PreparationTheirBench*", "Button", true, false):
			var bouton := banc as Button
			var infos := bouton.find_children("CarteJoueurInfo_*", "", false, false)
			if infos.is_empty() or bouton.is_queued_for_deletion(): continue
			var fin := bouton.get_theme_stylebox("normal").get_margin(SIDE_LEFT) + bouton.get_theme_font("font").get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bouton.get_theme_font_size("font_size")).x
			if (infos[0] as Control).position.x < fin - 1.0: mordus.append(bouton.text)
		check(mordus.is_empty(), "%s tableau : les (i) du banc ne mordent pas les noms %s" % [t, str(mordus)])
		# Six absents voisins : pastilles auprès de leur joueur ; compteurs du bas jamais recouverts.
		for n in range(1, 16): effectif[maillot[n]]["onInternationalDuty"] = n in [2, 3, 5, 10, 11, 15]
		await ouvrir_vue("")
		terrain_probable(t + " six absents dossier", "PreparationTheirXICell", "PreparationTheirXIName_", probable, effectif, [libres[0], maillot[12]])
		absents_listes(t + " six absents", [2, 3, 5, 10, 11, 15].map(func(n: int): return maillot[n]), [2, 3, 5, 10, 11, 15])
		await ouvrir_vue("adversaire")
		(named("RapportAdverseXVModeLien_habituel") as Button).pressed.emit()
		await settle()
		pastilles_absence("RapportAdverseCase", t + " six absents rapport", [2, 3, 5, 10, 11, 15])
		var meilleure := named("AdversaireCle0") as Control
		check(meilleure != null, "%s : carte de la meilleure note" % t)
		for id: String in ["RapportAdverseMatchs", "RapportAdverseAbsents", "RapportAdverseSurveiller"]:
			var label := named(id) as Control
			var pastille := label.get_parent() as Control if label is Label else label
			check(pastille != null and meilleure != null and not meilleure.get_global_rect().intersects(pastille.get_global_rect()), "%s : %s pas recouvert" % [t, id])
		var sous_la_carte: Array[String] = []
		for n in range(1, 16):
			for enfant: Node in named("RapportAdverseCase%d" % n).get_children():
				if meilleure != null and enfant is Control and (enfant as Control).is_visible_in_tree() and meilleure.get_global_rect().grow(-1).intersects((enfant as Control).get_global_rect().grow(-1)): sous_la_carte.append("%d/%s" % [n, enfant.name])
		check(sous_la_carte.is_empty(), "%s : la carte ne couvre aucun joueur %s" % [t, str(sous_la_carte)])
		if meilleure != null: check(coupes(meilleure).is_empty() and not textes_de(meilleure).any(func(v: String): return v.contains("…")), "%s : meilleure note entière %s" % [t, str(textes_de(meilleure))])
	await absents_nombreux(fiche, preparation, effectif, maillot, libres)
	fiche.clear()
	fiche.merge(fiche_avant)
	preparation.clear()
	preparation.merge(preparation_avant)
	app._render()
	await settle()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await worker()
	await command("import", {"text":FileAccess.get_file_as_string(proof.path_join("career.json"))})
	await ContextualFlow.settle_club_meetings(app, self, check)
	await clic_pendant_la_reponse()
	await reset()
	var dossier := named("PreparationDossier")
	check(dossier != null and dossier.is_visible_in_tree(), "Dossier adverse affiché")
	for id in ["PreparationDanger", "PreparationComparison", "PreparationRecommendation", "PreparationRecent", "PreparationThreats"]:
		check(named(id) != null, "Panneau présent : " + id)
	# Leur XV probable arrive par la lecture seule « club_sheet » : on attend la reconstruction.
	for i in 240:
		if not app.find_children("PreparationTheirXIName_*", "Button", true, false).is_empty(): break
		await process_frame
	check(app.find_children("PreparationTheirXIName_*", "Button", true, false).size() == 15, "Leur XV probable : quinze noms cliquables")
	await verifier_xv_probable()
	var adjoint := {}
	for team: Dictionary in app.model.get("staff", {}).get("teams", []):
		for member: Dictionary in team.get("members", []):
			if str(member.get("role", "")) != "assistant": continue
			if team.get("id") == app.model.club.get("id"): adjoint = member
			elif adjoint.is_empty(): adjoint = member
	# Tableau détaillé de leur XV : sous-page avec la colonne « remarque de ton adjoint » et le nom de l'adjoint lu dans le staff.
	var tableau := named("PreparationTheirXIAll") as Button
	check(tableau != null, "Lien vers le tableau détaillé de leur XV")
	if tableau != null:
		if not adjoint.is_empty(): check(tableau.text.contains(str(adjoint.get("name", ""))), "Le nom de l'adjoint est lu dans le staff du club, jamais figé")
		var ouverture := await press(tableau)
		check(ouverture == "Préparation|0|xv" and named("PreparationTheirXITable") != null and open_windows().is_empty(), "Tableau détaillé : sous-page, pas une fenêtre (%s)" % ouverture)
		for i in 240:
			if not app.find_children("PreparationTheirXIName_*", "Button", true, false).is_empty(): break
			await process_frame
		check(app.find_children("PreparationTheirXIName_*", "Button", true, false).size() == 15, "Tableau détaillé : quinze noms cliquables")
		if not adjoint.is_empty(): check(named("PreparationAdjointLink") != null, "Lien vers la fiche de l'adjoint")
		await press(named("PreparationSubBack") as Button)
	# Rapport adverse (idée n° 10 de la revue FM27) : sous-page, XV habituel en maillots sur un terrain, bandes d'où partent
	# les essais, essais par tranche de 10 min ; un maillot ouvre une petite fenêtre (choix de Léo : visuelle), Échap la ferme.
	await reset()
	for i in 240:
		if named("PreparationRapportAdverseLien") != null: break
		await process_frame
	var lien_rapport := named("PreparationRapportAdverseLien") as Button
	check(lien_rapport != null, "Lien vers le rapport adverse")
	if lien_rapport != null:
		var ouverture := await press(lien_rapport)
		check(ouverture == "Préparation|0|adversaire" and open_windows().is_empty(), "Rapport adverse : sous-page, pas une fenêtre (%s)" % ouverture)
		for id in ["RapportAdverseXV", "RapportAdverseZones", "RapportAdverseTemps", "RapportAdverseMatchs", "RapportAdverseClub"]:
			check(named(id) != null, "Rapport adverse : " + id)
		check(app.body.find_children("RapportAdverseMaillot*", "Button", true, false).size() == 15, "Rapport adverse : quinze maillots cliquables")
		check(app.body.find_children("RapportAdverseTranche*", "Button", true, false).size() == 8, "Rapport adverse : huit tranches de 10 min")
		check(gold_used(named("PreparationDossier")) == 0, "Aucun or dans le rapport adverse")
		var maillot := named("RapportAdverseMaillot1") as Button
		if maillot != null:
			maillot.pressed.emit()
			await settle()
			check(named("RapportAdverseFenetre") != null and open_windows().is_empty(), "Maillot : petite fenêtre visuelle dans la page")
			var fermer := InputEventKey.new()
			fermer.keycode = KEY_ESCAPE
			fermer.pressed = true
			Input.parse_input_event(fermer)
			await settle()
			check(str(app.management_ui.preparation.get("sub", "")) == "adversaire", "Échap ferme d'abord la petite fenêtre, pas la sous-page")
		# Points forts / faibles (idée n° 29, option A) : trois colonnes, entraîneur et style, tout cliquable, plus de variante.
		for id in ["AdversaireForcesForts", "AdversaireForcesFaibles", "AdversaireCles", "AdversaireCoach"]:
			check(named(id) != null, "Points forts / faibles : " + id)
		var source_forces := FileAccess.get_file_as_string("res://ui/immersive08/adversaire_forces.gd")
		check(not source_forces.contains("CD_VARIANTE_VISUELLE") and not source_forces.contains("static func _b("), "Variante B et switch retirés")
		var lignes_cles: Array = app.body.find_children("AdversaireCle*", "Panel", true, false).filter(func(n: Node): return str(n.name).trim_prefix("AdversaireCle").is_valid_int())
		check(app.body.find_children("AdversaireCleLien*", "Button", true, false).size() == lignes_cles.size(), "Chaque homme clé ouvre sa fiche")
		var points: Array = app.body.find_children("AdversairePoint*Lien", "Button", true, false)
		for bouton: Button in points:
			if bouton.tooltip_text.begins_with("Ouvrir"): continue
			bouton.pressed.emit()
			await settle()
			check(named("AdversaireForceFenetre") != null and named("AdversaireForceBarreLigue") != null, "Point : petite fenêtre eux / moyenne du championnat")
			PetiteFenetre.fermer_derniere(app.get_tree())
			await settle()
			break
		var style := named("AdversaireCoachStyleLien") as Button
		if style != null:
			style.pressed.emit()
			await settle()
			check(named("AdversaireStyle_conquete") != null, "Style de l'entraîneur : petite fenêtre des quatre styles")
			PetiteFenetre.fermer_derniere(app.get_tree())
			await settle()
		# Petit terrain : habituel / dernier match / probable, un clic change le XV montré.
		for mode in ["dernier", "probable", "habituel"]:
			var pastille := named("RapportAdverseXVModeLien_" + mode) as Button
			check(pastille != null, "Petit terrain : pastille " + mode)
			if pastille == null: continue
			pastille.pressed.emit()
			await settle()
			check(app.body.find_children("RapportAdverseMaillot*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion()).size() == 15, "Petit terrain %s : quinze maillots" % mode)
		await press(named("PreparationSubBack") as Button)
		check(str(app.management_ui.preparation.get("sub", "")) == "", "Retour du rapport adverse au dossier")
	await reset()
	check(gold_used(named("PreparationDossier")) == 0 and gold_used(named("PreparationTabs")) == 0, "Aucun or dans l'écran (réservé à Continuer)")
	var sector_buttons := app.find_children("PreparationSector_*", "Button", true, false)
	check(sector_buttons.size() >= 1, "Chaque secteur du rapport de force est cliquable")
	var windows_before := open_windows()
	# Rapport de force : chaque ligne change d'écran ou d'onglet.
	for i in sector_buttons.size():
		await reset()
		var button := app.find_children("PreparationSector_*", "Button", true, false)[i] as Button
		var nom := str(button.name)
		var summary := await press(button)
		check(summary != "Préparation|0|", "Ligne du rapport de force « %s » mène ailleurs (%s)" % [nom, summary])
		check(open_windows() == windows_before, "Aucune fenêtre ouverte par « %s » : %s" % [nom, str(open_windows())])
	# Repères : chaque ligne agit sans fenêtre.
	await reset()
	var briefing_ids: Array[String] = []
	for button: Node in app.find_children("PreparationBriefing_*", "Button", true, false): briefing_ids.append(str(button.name))
	check(not briefing_ids.is_empty(), "Repères « À faire avant le match » cliquables")
	for id in briefing_ids:
		await reset()
		var button := named(id) as Button
		if button == null: continue
		var summary := await press(button)
		check(summary != "Préparation|0|" or id == "PreparationBriefing_live", "Repère « %s » mène ailleurs (%s)" % [id, summary])
		check(open_windows() == windows_before, "Aucune fenêtre ouverte par « %s » : %s" % [id, str(open_windows())])
	# Sous-pages : conseils et repères, retour, historique Précédent.
	await reset()
	var conseils := await press(named("OpenOppositionDossier") as Button)
	check(conseils == "Préparation|0|conseils" and named("PreparationAdvice") != null and open_windows() == windows_before, "Conseils détaillés : sous-page, pas une fenêtre")
	check(gold_used(named("PreparationDossier")) == 0, "Aucun or dans les conseils")
	var retour := await press(named("PreparationSubBack") as Button)
	check(retour == "Préparation|0|" and named("PreparationComparison") != null, "Retour au dossier adverse")
	var reperes := await press(named("PreparationBriefingAll") as Button)
	check(reperes == "Préparation|0|reperes" and named("PreparationAllChecks") != null and open_windows() == windows_before, "Tous les repères : petite fenêtre de la page, pas une fenêtre système")
	app.navigation_controller._travel(-1)
	await settle()
	check(str(app.management_ui.preparation.get("sub", "")) == "" and named("PreparationComparison") != null, "Précédent revient du sous-écran au dossier")
	# Planning du manager et reprise : sous-pages pleine page (jamais une fenêtre), Échap ramène au dossier.
	for pair: Array in [["PreparationManagerPlanning", "planning", "ManagerPlanning"], ["PreparationReprise", "reprise", "RepriseDialog"]]:
		await reset()
		var lien := named(pair[0]) as Button
		if lien == null: continue
		var resume := await press(lien)
		check(resume == "Préparation|0|" + str(pair[1]) and named(pair[2]) != null and open_windows() == windows_before, "%s : sous-page pleine page (%s)" % [pair[0], resume])
		check(open_windows().is_empty() and app.find_children("*", "AcceptDialog", true, false).filter(func(w: Node): return (w as Window).visible).is_empty(), "Aucune AcceptDialog pour " + str(pair[0]))
		var echap := InputEventKey.new()
		echap.keycode = KEY_ESCAPE
		echap.pressed = true
		Input.parse_input_event(echap)
		await settle()
		check(str(app.management_ui.preparation.get("sub", "")) == "" and named("PreparationComparison") != null, "Échap ferme la sous-page " + str(pair[1]))
	# Mini-fiche d'un joueur adverse : ce que le jeu connaît (poste, âge, club), attributs « — », jamais une fenêtre.
	await reset()
	for i in 240:
		if named("PreparationTheirXIName_1") != null: break
		await process_frame
	var nom1 := named("PreparationTheirXIName_1")
	check(nom1 != null, "Nom du n° 1 adverse présent")
	if nom1 != null:
		var mini = load("res://ui/immersive08/mini_fiche.gd").montrer(app, str(nom1.get_meta("entity_id", "")), "adverse", nom1)
		await settle()
		check(mini != null and is_instance_valid(mini) and mini.find_child("MiniFichePoste", true, false) != null, "Mini-fiche d'un joueur adverse construite avec les données connues")
		if mini != null: load("res://ui/immersive08/mini_fiche.gd").cacher(app)
	# Noms : joueurs surveillés, XV adverse, clubs -> un écran, jamais une fenêtre.
	var noms: Array[String] = []
	for pattern in ["PreparationThreatName*", "PreparationThreatCard*", "PreparationTheirXIName_1", "PreparationTheirXICellZone*", "PreparationOpponentLink", "PreparationTagZone*", "PreparationFormClub", "PreparationFormRow*", "PreparationOpponentFormZone*", "PreparationContextClubOpponent"]:
		for button: Node in app.find_children(pattern, "Button", true, false): noms.append(str(button.name))
	check(noms.size() >= 3, "Noms cliquables : joueurs, XV adverse, clubs (%d)" % noms.size())
	for id in noms:
		await reset()
		var button := named(id) as Button
		if button == null or button.disabled: continue
		var avant: String = app.route
		var summary := await press(button)
		# Joueur adverse (décision de Léo, 25/11) : le clic ouvre SA fiche = le dossier du marché entre clubs (fenêtre), comme
		# depuis l'effectif de la page club ; clubs et autres noms : un écran, jamais une fenêtre.
		var ouvertes := open_windows()
		var dossier_ouvert := ouvertes.has("ProspectProfile")
		check(dossier_ouvert or app.route != "Préparation" or avant != app.route, "Nom « %s » ouvre un écran ou le dossier du joueur (%s)" % [id, summary])
		var etrangeres := 0
		for fenetre: String in ouvertes:
			if not (fenetre in windows_before) and not (fenetre in ["InterclubMarket", "ProspectProfile"]): etrangeres += 1
		check(etrangeres == 0 and (ouvertes == windows_before or dossier_ouvert), "Seul le dossier du joueur ouvre une fenêtre (« %s » : %s)" % [id, str(ouvertes)])
	# Consignes : or interdit aussi, et onglet Entraînement atteignable.
	await reset()
	await press(named("PreparationTabConsignes") as Button)
	check(gold_used(named("PreparationConsignes")) == 0 and gold_used(named("PreparationTabs")) == 0, "Aucun or dans les consignes")
	await consignes_tuiles()
	await consignes_direct()
	await plan_du_staff()
	await maquettes_du_07_12()
	await controle_du_verificateur()
	if not DisplayServer.get_name() == "headless" and not proof.is_empty():
		await reset()
		await settle()
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(proof.path_join("preparation-1920.png")) == OK, "Capture du dossier")
	print("PREPARATION_ECRAN ", JSON.stringify({"controles":checks, "failures":failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
