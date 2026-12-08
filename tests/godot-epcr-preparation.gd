extends SceneTree
## Page « Préparer l'Europe » (maquette B du 08/12/2026) : tableau en neuf colonnes par poste, un clic inscrit ou
## retire, 42 au plus, « Valider la liste » enregistre dans la carrière. Godot réel + worker réel, carrière Monde.
## CD_EUROPE_CAPTURES=<dossier> : captures europe-<état>-<largeur>.png (rendu fenêtré).
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Europe = preload("res://ui/immersive08/europe_canvas.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_EUROPE_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 90000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func page() -> Control:
	return app.find_child("EpcrPreparationDialog", true, false) as Control
func found(id: String) -> Control:
	return app.find_child(id, true, false) as Control
func press(id: String) -> bool:
	var control := found(id) as Button
	check(control != null and control.is_visible_in_tree() and not control.disabled, "Bouton présent · " + id)
	if control == null or control.disabled: return false
	control.pressed.emit()
	await settle(12)
	return true
func clavier(control: Control, code := KEY_ENTER) -> void:
	control.grab_focus()
	await settle()
	check(control.has_focus(), "Focus clavier : " + str(control.name))
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await settle(12)
func windows(node: Node) -> Array:
	var sortie: Array = []
	for child in node.get_children():
		if child is Window and child.visible and not child.is_queued_for_deletion(): sortie.append(child)
		sortie.append_array(windows(child))
	return sortie
func carte(inscrite: bool, colonne := -1) -> Button:
	for c: Button in page().cards:
		var id := str(c.get_meta("player_id"))
		if page().selected.has(id) != inscrite: continue
		if colonne >= 0 and Europe.colonne_de(joueur(id)) != colonne: continue
		return c
	return null
func joueur(id: String) -> Dictionary:
	for p: Dictionary in app.model.squad:
		if str(p.id) == id: return p
	return {}
func statut() -> String:
	return (found("EpcrStatutTexte") as Label).text
func validee() -> Variant:
	return app.model.epcrPreparation.get("validated")
func pris(k: int) -> int:
	return page().selected.keys().filter(func(id: String): return Europe.colonne_de(joueur(id)) == k).size()
## Inscrits des autres postes que k, triés.
func hors_colonne(k: int) -> Array:
	var ids: Array = page().selected.keys().filter(func(id: String): return Europe.colonne_de(joueur(id)) != k)
	ids.sort()
	return ids
func textes() -> String:
	var tout: Array[String] = []
	for n: Node in page().find_children("*", "", true, false):
		if n is Label: tout.append((n as Label).text)
		elif n is Button: tout.append((n as Button).text)
	return " | ".join(tout).to_lower()

## Aux trois tailles : tout dans l'écran sans défilement, cartes dans leur colonne, aucun nom coupé, bouton énorme.
func geometrie(contexte: String) -> void:
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0)
	check(page().find_children("*", "ScrollContainer", true, false).is_empty(), contexte + " : aucune zone défilante")
	check(app.body.get_combined_minimum_size().y <= app.body_scroll.size.y + 1.0, contexte + " : page sans défilement")
	var dehors: Array = []
	var coupes: Array = []
	for c: Button in page().cards:
		var zone := c.get_global_rect()
		var colonne := (c.get_parent() as Control).get_global_rect()
		var avis := found("EpcrStaffColumn%d" % Europe.colonne_de(joueur(str(c.get_meta("player_id"))))).get_global_rect()
		if not ecran.encloses(zone) or not colonne.grow(1.0).encloses(zone) or zone.intersects(avis): dehors.append(c.name)
		var nom := c.find_child("EpcrNom", true, false) as Label
		if nom.get_theme_font("font").get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x > nom.size.x + 1.5: coupes.append(nom.text)
	check(dehors.is_empty(), "%s : cartes dans leur colonne (%s)" % [contexte, str(dehors.slice(0, 5))])
	check(coupes.is_empty(), "%s : aucun nom coupé (%s)" % [contexte, str(coupes.slice(0, 8))])
	var chevauches: Array = page().cards.filter(func(c: Button):
		var age := c.find_child("EpcrAge", true, false) as Label
		if age == null: return false
		var icone := c.find_child("EpcrFiche_*", true, false).get_child(0) as Control
		return age.get_global_rect().grow(-1.0).intersects(icone.get_global_rect()))
	check(chevauches.is_empty(), "%s : le (i) ne recouvre pas l’âge (%d)" % [contexte, chevauches.size()])
	if is_instance_valid(app.coach) and app.coach.is_visible_in_tree() and not app.coach.expanded:
		var gabi: Rect2 = app.coach.get_global_rect()
		var couvertes: Array = page().cards.filter(func(c: Button): return c.get_global_rect().intersects(gabi))
		check(couvertes.is_empty(), "%s : le bouton de Gabi ne couvre aucun joueur (%s)" % [contexte, gabi])
	var bouton := found("EpcrValidate").get_global_rect()
	check(ecran.encloses(bouton) and bouton.size.x >= root.size.x * .17 and bouton.size.y >= root.size.y * .065, "%s : grand bouton de validation (%s)" % [contexte, bouton.size])
	for id: String in ["EuropeRetour", "EpcrStaffProposal", "EpcrSelectNone", "EuropeEffectif", "EpcrStaffColumn8", "EpcrStatut"]:
		check(found(id) != null and ecran.encloses(found(id).get_global_rect()), contexte + " : visible · " + id)

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	root.gui_release_focus()
	await settle(20)
	await create_timer(1.5).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("europe-%s-%d.png" % [nom, image.get_width()]))

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(16)

func ouvrir() -> void:
	app._navigate("Effectif")
	await settle(12)
	await press("OpenEpcrPreparation")

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 60000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 0, "start": "veille"}), "Carrière Monde")
	await wait_worker()
	# Rendez-vous obligatoire en attente (conférence d'arrivée) : le refus est nommé par une pastille courte.
	app.coach.close()
	check(app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene") is Dictionary, "Nouvelle carrière : un rendez-vous obligatoire attend")
	await ouvrir()
	check(page() != null, "La page s'ouvre pendant le rendez-vous")
	if page() != null:
		await press("EpcrValidate")
		await wait_worker()
		check(page() != null and statut() == "Rendez-vous en attente", "Rendez-vous : pastille (%s)" % (statut() if page() != null else "page fermée"))
		check(validee() == null and app.last_error.is_empty() and windows(app).is_empty(), "Rendez-vous : rien d'enregistré, aucune fenêtre")
		await capture("rendez-vous")
		app.management_ui.erase("europe")
		app._navigate("Effectif")
		await settle(12)
	await ContextualFlow.settle_club_meetings(app, self, check)
	await wait_worker()
	app.coach.close()
	if app.coach.profile != null: app.coach.profile.data.enabled = false
	if not captures.is_empty(): await taille(TAILLES[0])
	await taille(TAILLES[2])
	var feuille: Array = (app.model.lineup + app.model.reserves).duplicate()

	# Ouverture : une page, la proposition du staff (42), rien d'enregistré.
	await ouvrir()
	check(page() != null and app.route == "Préparation Europe" and windows(app).is_empty(), "« Préparer l’Europe → » ouvre un écran, aucune fenêtre")
	if page() == null: await finish(); return
	check(app.model.squad.size() > 42 and page().cards.size() == app.model.squad.size(), "Une carte par joueur de l'effectif (%d)" % page().cards.size())
	check(page().selected.size() == 42, "Ouverture : 42 inscrits au plus (%d)" % page().selected.size())
	check(validee() == null and statut().contains("À valider"), "Rien d'enregistré à l'ouverture (%s)" % statut())
	for k in Europe.COLONNES.size():
		var effectif: int = app.model.squad.filter(func(p: Dictionary): return Europe.colonne_de(p) == k).size()
		check(pris(k) >= mini(effectif, int(Europe.COLONNES[k][2])), "Proposition : besoin couvert · %s (%d)" % [Europe.COLONNES[k][0], pris(k)])
	var somme := 0
	for c: Array in Europe.COLONNES: somme += int(c[2])
	check(somme == 42, "Besoins conseillés : 42")
	var affiche := textes()
	for interdit: String in ["feuille", "qualif", "http", "brouillon", "officiel"]:
		check(not affiche.contains(interdit), "Aucun « %s » à l'écran" % interdit)
	var faux: Array = []
	for c: Button in page().cards:
		var p := joueur(str(c.get_meta("player_id")))
		var pot := c.find_child("EpcrPotentiel", true, false)
		var niv := c.find_child("EpcrNiveau", true, false)
		if pot == null or niv == null or str(pot.get_meta("lettre")) != Notation.texte_champ(p, "potential", true, app.model) or str(niv.get_meta("lettre")) != Notation.texte_champ(p, "rating", true, app.model) or str(pot.get_meta("lettre")) in ["?", ""]: faux.append(p.name)
	check(faux.is_empty(), "Niveau et potentiel : les lettres de l'Effectif (%s)" % str(faux.slice(0, 5)))
	for v: Vector2i in TAILLES:
		await taille(v)
		check(page().selected.size() == 42, "Redimensionnement : brouillon gardé")
		geometrie("%d" % v.x)
		await capture("a-valider")

	# Impossible de dépasser 42.
	var dehors := carte(false)
	dehors.pressed.emit()
	await settle()
	check(page().selected.size() == 42 and statut() == "42 joueurs maximum", "Le 43e clic est refusé (%s)" % statut())
	# Clic et clavier : retirer puis remettre.
	var dedans := carte(true)
	var id := str(dedans.get_meta("player_id"))
	dedans.pressed.emit()
	await settle()
	check(not page().selected.has(id) and page().selected.size() == 41 and (found("EpcrPreparationCount") as Label).text == "41", "Un clic retire")
	await clavier(dedans)
	check(page().selected.has(id) and page().selected.size() == 42, "Entrée remet le joueur")

	# Liste refusée : pastille courte, rien d'enregistré, aucune erreur de carrière.
	await press("EpcrSelectNone")
	check(page().selected.is_empty(), "Vider")
	app.last_error = ""
	await press("EpcrValidate")
	await wait_worker()
	check(page() != null and app.route == "Préparation Europe" and statut() == "10 premières lignes minimum", "Refus des règles en pastille (%s)" % statut())
	check(validee() == null and app.last_error.is_empty() and not app.connection_error and windows(app).is_empty(), "Un refus n'enregistre rien et n'ouvre rien")
	await capture("refus")

	# Avis du staff : chaque poste prend le choix de la proposition sans jamais toucher aux autres.
	var staff: Dictionary = page().proposition()
	check(staff.size() == 42 and staff.keys().filter(func(i: String): return Europe.colonne_de(joueur(i)) < 2).size() >= 10, "Proposition : 42 dont dix premières lignes")
	await press("EpcrStaffColumn0")
	check(page().selected.size() == pris(0) and pris(0) == staff.keys().filter(func(i: String): return Europe.colonne_de(joueur(i)) == 0).size(), "Avis du staff : la colonne seule (%d)" % pris(0))
	# Départ le plus défavorable : 42 inscrits en commençant par les joueurs écartés par le staff.
	await press("EpcrSelectNone")
	var contraires: Array = page().cards.map(func(c: Button): return str(c.get_meta("player_id")))
	contraires.sort_custom(func(x: String, y: String): return int(staff.has(x)) < int(staff.has(y)))
	for i: String in contraires.slice(0, 42): page().basculer(i)
	var plafonne := false
	# Un second passage remplit les postes que le plafond avait écourtés au premier.
	for tour in 2:
		for k in Europe.COLONNES.size():
			var ailleurs := hors_colonne(k)
			await press("EpcrStaffColumn%d" % k)
			plafonne = plafonne or statut() == "42 max"
			check(page().selected.size() <= 42, "Avis du staff : jamais plus de 42")
			check(hors_colonne(k) == ailleurs, "Avis du staff : les autres postes intacts · %s" % Europe.COLONNES[k][0])
	check(plafonne, "Au plafond, la pastille « 42 max »")
	check(page().selected.size() == 42 and page().selected.has_all(staff.keys()), "Deux tours d'avis redonnent la proposition")
	await press("EpcrSelectNone")
	await press("EpcrStaffProposal")
	check(page().selected.size() == 42, "Proposition du staff")
	# Retrait d'un centre puis choix à la main d'un joueur écarté ailleurs : l'avis des centres ne le touche pas.
	var centre := str(carte(true, 6).get_meta("player_id"))
	carte(true, 6).pressed.emit()
	await settle()
	var choisi := str(carte(false, 7).get_meta("player_id"))
	carte(false, 7).pressed.emit()
	await settle()
	var autres := hors_colonne(6)
	await press("EpcrStaffColumn6")
	check(page().selected.has(choisi) and hors_colonne(6) == autres, "Le choix fait à la main ailleurs reste inscrit")
	check(page().selected.size() == 42 and statut() == "42 max" and page().selected.has(centre), "Plafond : le meilleur centre revient, 42 et « 42 max » (%d, %s)" % [page().selected.size(), statut()])
	check(page().selected.keys().all(func(i: String): return Europe.colonne_de(joueur(i)) != 6 or staff.has(i)), "La colonne ne garde que des choix du staff")
	# La place rendue : l'avis remet le joueur retiré, sans pastille.
	var retire: Button = page().cards.filter(func(c: Button): return str(c.get_meta("player_id")) == choisi)[0]
	retire.pressed.emit()
	await settle()
	await press("EpcrStaffColumn6")
	check(page().selected.size() == 42 and page().selected.has_all(staff.keys()) and statut().contains("À valider"), "Avec la place : la proposition, sans pastille (%s)" % statut())

	# Validation : enregistrée, montrée, retrouvée en revenant.
	await clavier(found("EpcrValidate"))
	await wait_worker()
	check(validee() is Dictionary and validee().ids.size() == 42 and statut() == "✓ Validée" and (found("EpcrValidate") as Button).disabled, "La liste est enregistrée (%s)" % statut())
	check(app.model.lineup + app.model.reserves == feuille, "Aucun effet sur la composition")
	for v: Vector2i in TAILLES:
		await taille(v)
		geometrie("validée %d" % v.x)
		await capture("validee")
	var gardee: Dictionary = page().selected.duplicate()
	await press("EuropeRetour")
	check(app.route == "Effectif" and page() == null, "Retour")
	await ouvrir()
	check(page().selected.size() == 42 and page().selected.has_all(gardee.keys()) and statut() == "✓ Validée", "La liste validée revient")
	# Relectures du moteur (sauvegarde Ctrl+S, snapshot) : toujours validée, même sans brouillon gardé.
	for commande: String in ["save", "snapshot"]:
		await press("EuropeRetour")
		app.management_ui.erase("europe")
		check(app._command(commande), "Commande " + commande)
		await wait_worker()
		await ouvrir()
		check(validee() is Dictionary and page().selected.has_all(gardee.keys()) and statut() == "✓ Validée", "Après %s : toujours validée (%s)" % [commande, statut()])

	# Une modification la repasse « à valider ».
	dedans = carte(true)
	dedans.pressed.emit()
	await settle()
	check(statut().contains("À valider") and not (found("EpcrValidate") as Button).disabled and validee().ids.size() == 42, "Modifiée : à valider, l'enregistrée reste")

	# (i) : la fiche, sans toucher à l'inscription ; Précédent ramène au brouillon.
	var avant: int = page().selected.size()
	var fiche := page().cards[0].find_child("EpcrFiche_*", false, false) as Button
	var fiche_id := str(page().cards[0].get_meta("player_id"))
	check(fiche != null, "(i) sur la carte")
	if fiche != null:
		fiche.pressed.emit()
		await settle(20)
		await wait_worker()
		check(app.selected_player == fiche_id and page() == null, "(i) ouvre la fiche")
		app.navigation_controller._travel(-1)
		await settle(20)
		await wait_worker()
		check(page() != null and page().selected.size() == avant, "Retour de la fiche : brouillon gardé")
		# Sortie vers l'Effectif depuis la fiche, puis réouverture : le brouillon non validé est toujours là.
		page().cards[0].find_child("EpcrFiche_*", false, false).pressed.emit()
		await settle(20)
		await wait_worker()
		app._navigate("Effectif")
		await settle(20)
		await ouvrir()
		check(page() != null and page().selected.size() == avant and statut().contains("À valider"), "Brouillon gardé après « Effectif »")

	# Colonne très chargée (synthétique, affichage seul) : toujours sans défilement.
	var effectif: Array = app.model.squad.duplicate()
	var candidats: Array = app.model.epcrPreparation.candidates.duplicate()
	var modele_pilier: Dictionary = effectif.filter(func(p: Dictionary): return Europe.colonne_de(p) == 0)[0]
	var piliers: int = effectif.filter(func(p: Dictionary): return Europe.colonne_de(p) == 0).size()
	for i in maxi(0, 13 - piliers):
		var copie := modele_pilier.duplicate(true)
		copie.id = "synthese-%d" % i
		app.model.squad.append(copie)
		app.model.epcrPreparation.candidates.append({"id": copie.id, "name": copie.name, "pos": copie.pos})
	app.management_ui.erase("europe")
	for v: Vector2i in TAILLES:
		await taille(v)
		geometrie("13 piliers %d" % v.x)
		await capture("charge")
	app.model.squad = effectif
	app.model.epcrPreparation.candidates = candidats
	app.management_ui.erase("europe")

	# Panne du moteur : brouillon gardé, pastille courte, panne signalée globalement.
	await taille(TAILLES[2])
	dedans = carte(true)
	dedans.pressed.emit()
	await settle()
	var brouillon: int = page().selected.size()
	# Vraie panne : le processus est tué (un arrêt demandé par le jeu ne serait pas une panne).
	OS.kill(app.bridge.child_pid)
	var stop := Time.get_ticks_msec() + 3000
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < stop: await process_frame
	await settle()
	await press("EpcrValidate")
	await settle(20)
	check(page() != null and page().selected.size() == brouillon and not page().pending and statut() == "Liste non enregistrée", "Panne : brouillon gardé (%s)" % (statut() if page() != null else "page fermée"))
	check(app.connection_error, "La panne du moteur reste signalée")
	await finish()

func finish() -> void:
	print("EUROPE %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.destroy()
	app.soundscape.dispose()
	app.bridge.stop()
	app.queue_free()
	await create_timer(.3).timeout
	quit(1 if not failures.is_empty() else 0)
