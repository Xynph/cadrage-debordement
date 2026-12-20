extends SceneTree
## Tableau « Carrière au club » (onglet Parcours de la fiche, 20/12/2026), vrai Godot : faits posés dans le modèle comme le moteur
## les rend (`model.parcoursClub`) et notes de match (`clubLife.matchNotes`). Vétéran (onze saisons, trois compétitions cette
## saison), jeune (débuts), recrue (arrivée seule : une ligne), nouveau (rien : aucun tableau).
## Contrôles : une ligne par saison dans l'ordre, ligne Total, saison en cours choisie puis clic sur une autre saison, aucun
## Niveau ni lettre, aucune phrase, aucune infobulle, texte ≥ 11 px, colonnes sans donnée retirées.
## CD_PARCOURS_CAPTURES=<dossier> : captures 1080p, 1440p et 720p.
const Flow = preload("helpers/contextual_flow.gd")
const Frise = preload("res://ui/immersive08/fiche_frise.gd")
const Parcours = preload("res://ui/immersive08/fiche_parcours.gd")
const G = preload("res://ui/game_skin.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_PARCOURS_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(8)
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
func vers_frise() -> void:
	var f := found("PlayerFrise")
	var sc: Node = f
	while sc != null and not (sc is ScrollContainer): sc = sc.get_parent()
	if sc == null: return
	(sc as ScrollContainer).scroll_vertical = int(f.global_position.y - (sc as Control).global_position.y + (sc as ScrollContainer).scroll_vertical - 12.0)
	await settle(6)

func vers_bas() -> void:
	var sc: Node = found("PlayerFrise")
	while sc != null and not (sc is ScrollContainer): sc = sc.get_parent()
	if sc == null: return
	(sc as ScrollContainer).scroll_vertical = 100000
	await settle(6)

func ouvrir(id: String) -> void:
	app.management_ui.immersive_player_tab = Parcours.ONGLET
	app._navigate("Effectif")
	await settle(6)
	app.navigation_controller.open_entity({"kind": "player", "id": id, "section": "parcours"})
	await settle(30)

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await attendre()
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var ids: Array = app.model.squad.map(func(p: Dictionary) -> String: return str(p.id))
	var veteran := str(ids[0])
	var jeune := str(ids[1])
	var nouveau := str(ids[2])
	var recrue := str(ids[3])
	var mon_club := int(app.model.club.id)
	var autre := mon_club
	for division: Dictionary in app.model.get("leagues", []):
		for club: Dictionary in division.get("rows", []):
			if int(club.get("id", mon_club)) != mon_club: autre = int(club.id)
	# Saison en cours : la onzième.
	app.model["meta"]["season"] = 11
	# Faits comme le moteur les rend : [saison, semaine|-1, genre, a, b, c, d] (aucun Niveau).
	var faits_v: Array = [
		[1, 3, "arrivee", "transfert", null, null, null], [1, 8, "debut", 2, null, null, null],
		[2, 12, "blessure", 6, null, null, null], [2, 18, "retour", 6, null, null, null],
		[3, 2, "prolongation", 5, null, null, null], [3, -1, "titre", 1, null, null, null],
		[4, 5, "pret", 7, null, null, null], [4, 20, "finpret", null, null, null, null],
		[5, -1, "capitaine", null, null, null, null], [5, -1, "titre", 2, null, null, null],
		[6, 9, "blessure", 12, null, null, null], [6, 21, "retour", 12, null, null, null],
		[8, 1, "prolongation", 9, null, null, null], [11, 14, "blessure", 3, null, null, null]]
	for s in range(1, 12): faits_v.append([s, -1, "bilan", 14, 2, 1000 + s * 40, null])
	var faits_j: Array = [
		[1, 0, "arrivee", "formation", null, null, null], [1, 4, "debut", 1, null, null, null], [1, 9, "debut", 2, null, null, null],
		[1, 9, "debut", 3, null, null, null], [1, -1, "bilan", 8, 2, 520, null]]
	app.model["parcoursClub"] = {veteran: faits_v, jeune: faits_j, recrue: [[8, 3, "arrivee", "libre", null, null, null]]}
	# Notes de match : huit saisons passées (3 à 10, la moitié dans un autre club), saison en cours avec trois compétitions.
	var passees: Array = []
	for s in range(3, 11): passees.append({"saison": s, "clubId": autre if s < 6 else mon_club, "club": "", "matchs": 10 + s, "moyenne": 6.0 + float(s % 4) * 0.5,
		"essais": s % 5, "hommeDuMatch": s % 3, "plaquages": 20 + s * 3, "metres": 100 + s * 11})
	var historique: Array = []
	var comps := ["Championnat", "Championnat", "Coupe", "Championnat", "Coupe d'Europe", "Championnat"]
	for i in comps.size(): historique.append({"semaine": 6 - i, "competition": comps[i], "minutes": 80, "note": 6.0 + float(i) * 0.4, "essais": i % 2, "plaquages": 8 + i, "metres": 30 + i * 4, "hommeDuMatch": i == 4})
	var vie: Dictionary = app.model.get("clubLife", {})
	var notes: Dictionary = vie.get("matchNotes", {})
	var joueurs: Dictionary = notes.get("joueurs", {})
	joueurs[veteran] = {"matchs": 6, "moyenne": 6.8, "minutes": 480, "essais": 3, "plaquages": 57, "metres": 210, "hommeDuMatch": 1, "saisons": passees, "historique": historique, "forme": [6.5]}
	notes["joueurs"] = joueurs
	vie["matchNotes"] = notes
	app.model["clubLife"] = vie
	for combo: Array in [[Vector2i(1920, 1080), "1080"], [Vector2i(2560, 1440), "1440"], [Vector2i(1280, 720), "720"]]:
		await taille(combo[0])
		var cle := str(combo[1])
		await ouvrir(veteran)
		var frise := found("PlayerFrise")
		check(frise != null, cle + " : tableau du vétéran")
		if frise == null: continue
		for s in range(1, 12): check(frise.find_child("FriseLigne%d" % s, true, false) != null, cle + " : ligne de la saison %d" % s)
		check(found("FriseTotal") != null, cle + " : ligne Total")
		# La note du Total est la moyenne des notes des lignes, pondérée par les matchs : jamais au-dessus de la meilleure ligne, la même à toute taille d'écran.
		var notes_lignes: Array[float] = []
		for s in range(1, 12):
			var ligne := frise.find_child("FriseLigne%d" % s, true, false)
			if ligne != null and ligne.has_meta("note") and float(ligne.get_meta("note")) >= 0.0: notes_lignes.append(float(ligne.get_meta("note")))
		var note_total := float(frise.get_meta("note_total", -1.0))
		check(note_total >= 0.0 and note_total <= notes_lignes.max() + 0.001 and note_total >= notes_lignes.min() - 0.001, cle + " : note du Total entre la plus basse et la plus haute ligne (%.2f)" % note_total)
		check(absf(note_total - 6.7) < 0.06, cle + " : note du Total identique à toute taille (6,7) : %.2f" % note_total)
		check(found("PlayerParcoursNiveau") == null and found("PlayerParcoursMatchs") != null and found("PlayerParcoursMinutes") != null, cle + " : trois tuiles, plus de tuile Niveau")
		check(found("FriseFait") != null, cle + " : des infos en pastilles")
		check(found("FriseNote") != null, cle + " : note moyenne de match en pastille")
		var textes: Array[String] = []
		for etiquette: Label in frise.find_children("*", "Label", true, false):
			textes.append(etiquette.text)
			if not etiquette.is_visible_in_tree(): continue # initiales d'un écusson trop petit : masquées par le jeu
			check(etiquette.tooltip_text.is_empty(), cle + " : aucune infobulle (%s)" % etiquette.text)
			check(etiquette.get_theme_font_size("font_size") >= 11, cle + " : texte ≥ 11 px (%s)" % etiquette.text)
			check((etiquette.text == etiquette.text.to_upper() or not etiquette.text.contains(". ")) and etiquette.text.length() < 40, cle + " : aucune phrase (%s)" % etiquette.text)
		# Aucun Niveau, aucune lettre, aucun palier : la seule note est la note de match.
		check(not textes.has("NIVEAU") and not textes.has("Palier") and textes.has("NOTE"), cle + " : ni colonne Niveau ni palier")
		for p: Node in frise.find_children("*", "Control", true, false):
			check(not p.has_meta("lettre") and not str(p.name).begins_with("FrisePalier"), cle + " : aucune pastille de lettre (%s)" % p.name)
		# Saison en cours choisie : une ligne par compétition + Total club ; clic sur une saison passée : Total club seulement.
		check(found("FriseSelecteur11").get_node("FrisePoint").visible and not found("FriseSelecteur5").get_node("FrisePoint").visible, cle + " : saison en cours choisie")
		check(found("FriseCompetition2") != null and found("FriseCompetition3") != null and (found("FriseCompetition3") as Label).text == "Total club", cle + " : trois compétitions puis Total club")
		await vers_frise()
		await capture("tableau-%s-veteran" % cle)
		await vers_bas()
		await capture("tableau-%s-veteran-stats-saison-en-cours" % cle)
		var sur_avant := (found("FriseSurlignage") as Control).position.y
		var haut_avant := (found("PlayerFrise") as Control).size.y
		(found("FriseLigne5") as Button).pressed.emit()
		await settle(4)
		check(found("FriseSelecteur5").get_node("FrisePoint").visible and not found("FriseSelecteur11").get_node("FrisePoint").visible, cle + " : clic = saison 5 choisie")
		check((found("FriseSurlignage") as Control).position.y < sur_avant, cle + " : le surlignage suit la saison choisie")
		check((found("PlayerFrise") as Control).size.y < haut_avant, cle + " : le panneau se resserre sur une saison passée")
		check((found("FriseBlocTitre") as Label).text.contains(G.season_label(5)), cle + " : statistiques de la saison choisie")
		check((found("FriseCompetition0") as Label).text == "Total club" and found("FriseCompetition1") == null, cle + " : saison passée = Total club seul")
		await vers_bas()
		await capture("tableau-%s-veteran-stats-saison-passee" % cle)
		await ouvrir(jeune)
		check(found("PlayerFrise") != null and found("PlayerFrise").find_children("FriseFait*", "Control", true, false).size() >= 4, cle + " : tableau du jeune (arrivée, trois premières)")
		await vers_frise()
		await capture("tableau-%s-jeune" % cle)
		await ouvrir(recrue)
		check(found("PlayerFrise") != null and found("FriseClub") != null and found("FriseSaison8") != null and found("FriseTotal") != null, cle + " : recrue, même grille que le vétéran (colonnes en « — », Total)")
		await vers_frise()
		await capture("tableau-%s-recrue" % cle)
		await ouvrir(nouveau)
		check(found("PlayerFrise") == null, cle + " : fiche vide pour un nouveau joueur, aucun tableau")
		check(found("PlayerParcoursRail") != null, cle + " : le reste de l'onglet est là")
	# Ordre : le moteur rend du plus ancien au plus récent ; les lignes de l'écran gardent cet ordre.
	var fiche_v: Dictionary = app.model.squad.filter(func(p: Dictionary) -> bool: return str(p.id) == veteran)[0]
	var rangs := Frise.rangees(app, fiche_v)
	var derniere := -1
	for x: Dictionary in rangs:
		check(int(x.saison) > derniere, "Ordre des saisons")
		derniere = int(x.saison)
	check(rangs.size() == 11 and rangs.back().courant and int(rangs.back().matchs) == 6, "Onze saisons, la dernière est en cours")
	check(int(rangs[0].matchs) == 14 and float(rangs[0].note) < 0.0, "Saison sans note de match : matchs du moteur, note inconnue (—)")
	var fiche_j: Dictionary = app.model.squad.filter(func(p: Dictionary) -> bool: return str(p.id) == jeune)[0]
	var total_j := Frise._total(Frise.rangees(app, fiche_j))
	check(int(total_j.matchs) == 8 and int(total_j.plaquages) == -1 and int(total_j.hdm) == -1 and float(total_j.note) < 0.0, "Total : valeur inconnue = « — », jamais un zéro inventé")
	var l := Frise.lignes(app, fiche_v)
	check(l.any(func(x: Dictionary) -> bool: return x.genre == "blessure") and l.any(func(x: Dictionary) -> bool: return x.genre == "titre"), "Blessure et titre au parcours")
	check(not l.any(func(x: Dictionary) -> bool: return x.genre == "palier"), "Aucun palier ni Niveau dans les faits")
	finish()

func finish() -> void:
	print("PARCOURS JOUEUR : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
