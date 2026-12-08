extends SceneTree
## Centre › Générations (la rivière), vrai moteur, profil préparé par tests/godot-centre-generations.cjs.
var app: Control
var sortie := OS.get_environment("CD_CENTRE_GEN_CAPTURES")
var reelle := OS.get_environment("CD_CENTRE_GEN_REELLE") == "1"
var echecs: Array[String] = []
var controles := 0
var mesures := {}

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func page() -> Control:
	return app.find_child("CentreVisuel", true, false) as Control

func ouvrir_onglet() -> void:
	app._navigate("Effectif"); await poser(8)
	app._navigate("Centre"); await poser(12)
	var b := app.find_child("CentreOnglet_Générations".validate_node_name(), true, false) as Button
	verifier(b != null, "onglet Générations")
	if b != null: b.pressed.emit()
	await poser(14)
	verifier(page() != null and str(page().get_meta("onglet", "")) == "Générations", "onglet Générations ouvert")

func capturer(nom: String) -> void:
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	await poser(20)
	verifier(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "capture " + nom)

## Rien de coupé, textes d'au moins 11 px, commandes d'au moins 24 px, tout dans la fenêtre et dans son panneau.
func controler(zone: Control, cle: String) -> void:
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	var petit_texte := INF
	var petite_cible := INF
	for n: Node in zone.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var police := l.get_theme_font("font")
		var pixels := l.get_theme_font_size("font_size")
		var large := police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		verifier(large <= l.size.x + 1.0, "%s : « %s » coupé (%.0f px pour %.0f)" % [cle, l.text, large, l.size.x])
		var depart := l.get_global_rect().position.x
		if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: depart += (l.size.x - large) / 2.0
		elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: depart += l.size.x - large
		var encre := Rect2(depart, l.get_global_rect().position.y, large, l.size.y)
		verifier(fenetre.encloses(encre), "%s : « %s » hors de la fenêtre %s" % [cle, l.text, encre])
		petit_texte = minf(petit_texte, float(pixels))
	for n: Node in zone.find_children("*", "BaseButton", true, false):
		var b := n as Control
		if not b.is_visible_in_tree(): continue
		var r := b.get_global_rect()
		petite_cible = minf(petite_cible, minf(r.size.x, r.size.y))
	verifier(petit_texte >= 11.0, "%s : texte de %.0f px" % [cle, petit_texte])
	verifier(petite_cible >= 24.0, "%s : commande de %.1f px" % [cle, petite_cible])
	mesures[cle] = {"texte": petit_texte, "cible": snappedf(petite_cible, .1)}

## Les textes de la rivière ne se recouvrent pas.
func sans_chevauchement(cle: String) -> void:
	var riviere := page().find_child("GenerationsFrise", true, false) as Control
	var zones: Array = []
	for n: Node in riviere.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		var r := l.get_global_rect()
		r.size.x = large
		r = r.grow_individual(0, -r.size.y * .18, 0, -r.size.y * .18)
		for autre: Array in zones:
			verifier(not r.intersects(autre[0]), "%s : « %s » recouvre « %s »" % [cle, l.text, autre[1]])
		zones.append([r, l.text])

func a_chaque_taille(nom: String) -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await poser(6)
		await ouvrir_onglet()
		if page() == null: return
		var cle := "%s-%dx%d" % [nom, taille.x, taille.y]
		var riviere := page().find_child("GenerationsFrise", true, false) as Control
		var panneau := page().find_child("GenerationsPanneau", true, false) as Control
		verifier(riviere != null and panneau != null, cle + " : rivière et panneau")
		if riviere == null or panneau == null: continue
		controler(riviere, cle + " rivière")
		controler(panneau, cle + " panneau")
		sans_chevauchement(cle)
		for n: Node in panneau.find_children("*", "Control", true, false):
			var c := n as Control
			if c.is_visible_in_tree() and (c is BaseButton or c is Label): verifier(panneau.get_global_rect().grow(2).encloses(c.get_global_rect()) or c is Label, "%s : %s hors du panneau" % [cle, c.name])
		verifier(page().find_children("*", "ScrollContainer", true, false).is_empty(), cle + " : aucun défilement")
		await capturer(cle)

## La petite fenêtre : toute la liste de la génération choisie, tri conservé, Échap la ferme.
func liste_des_espoirs(attendus: int) -> void:
	var ouvrir := page().find_child("GenerationsOuvrirListe", true, false) as Button
	verifier(ouvrir != null, "bouton de la liste")
	if ouvrir == null: return
	ouvrir.pressed.emit(); await poser(12)
	var fenetre := app.find_child("GenerationsFenetre", true, false) as Control
	verifier(fenetre != null, "petite fenêtre des Espoirs")
	if fenetre == null: return
	var lignes := fenetre.find_children("GenerationsJoueur_*", "Button", true, false)
	verifier(lignes.size() == attendus, "liste : %d lignes pour %d Espoirs" % [lignes.size(), attendus])
	var tri := fenetre.find_child("GenerationsListeTri_age", true, false) as Button
	verifier(tri != null, "tri par âge")
	if tri != null:
		tri.pressed.emit(); await poser(12)
		verifier(app.find_child("GenerationsFenetre", true, false) != null, "le tri garde la fenêtre ouverte")
	await capturer("fenetre-espoirs")
	verifier(load("res://ui/petite_fenetre.gd").fermer_derniere(self), "Échap ferme la liste")
	await poser(6)

## Sept saisons posées dans le modèle d'affichage (le moteur est couvert par centre-generations-riviere.cjs).
func sept_saisons() -> void:
	var ap: Dictionary = app.model.clubLife.academyPathways
	var joueurs: Array = ap.players
	var effectif: Array = app.model.squad
	ap.context.season = 7
	var generations: Array = []
	var promus: Array = []
	var partis: Array = []
	var pros := [4, 3, 2, 5, 3, 2]
	for s in range(6, 0, -1):
		var suivis: Array = []
		for p: Dictionary in joueurs.slice(0, 20): suivis.append({"id": p.id, "name": p.name, "pos": p.pos, "age": p.age, "rating": p.rating, "potential": p.potential, "minutes": 120, "strategy": "equilibre"})
		generations.append({"season": s, "players": suivis, "graduates": pros[s - 1], "reputation": 38 + s})
		if s >= 3:
			var l: Array = []
			for i in pros[s - 1]:
				var p: Dictionary = effectif[(s * 5 + i) % effectif.size()]
				var parti: bool = i == 2
				l.append({"id": "youth-parti-%d" % s if parti else p.id, "name": p.name, "pos": p.pos, "clubId": 3 if parti else app.model.club.id, "minutes": null if parti and s == 4 else (0 if i == 1 else 80 * (i + s)), "selections": 1 if i == 0 and s < 5 else 0})
			promus.append({"season": s, "joueurs": l})
			var d: Array = []
			for i in 6 + s: d.append({"id": "youth-depart-%d-%d" % [s, i], "name": "Parti", "pos": "Pilier", "clubId": (i * 3 + s) % 12 if i % 3 != 0 else null})
			partis.append({"season": s, "joueurs": d})
	promus.append({"season": 7, "joueurs": []})
	ap.generations = generations
	# Saisons 1 et 2 : d'avant le suivi, ni total ni départs.
	ap.riviere = {"promus": promus, "partis": partis, "totaux": [3, 4, 5, 6].map(func(s: int): return {"season": s, "total": 40 + s})}
	app.management_ui.immersive_centre.erase("riviere_saison")

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	await load("res://qa_runner.gd").settle_club_meetings(app, self, verifier)
	app._navigate("Centre"); await poser(12)
	if not app.model.clubLife.academyPathways.get("active", false):
		var contexte: Dictionary = app.model.clubLife.academyPathways.get("context", {}).duplicate()
		contexte.confirmed = true
		app._command("academy_activate", contexte)
		await attendre_moteur()
	verifier(app.model.clubLife.academyPathways.get("active", false), "parcours actifs")
	await a_chaque_taille("reelle" if reelle else "une-generation")
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await ouvrir_onglet()
	if page() == null:
		terminer(); return
	if reelle:
		# Chaque saison gardée se choisit par sa pastille.
		var i := 0
		while page().find_child("GenerationsPuce%d" % i, true, false) != null:
			(page().find_child("GenerationsPuce%d" % i, true, false) as Button).pressed.emit()
			await poser(12)
			await capturer("reelle-saison%d-1920x1080" % (i + 1))
			i += 1
		mesures["saisons"] = i
	else:
		verifier(page().find_child("GenerationsPlaces", true, false) != null, "places pro libres de la saison en cours")
		verifier(page().find_child("GenerationsPartis", true, false) == null, "aucun départ inventé")
		verifier(page().find_child("GenerationsBulle", true, false) != null, "meilleurs potentiels accrochés à la saison en cours")
		verifier(page().find_child("GenerationsPuce1", true, false) == null, "une seule génération")
		await liste_des_espoirs(app.model.clubLife.academyPathways.players.size())
		sept_saisons()
		await a_chaque_taille("sept-generations")
		root.size = Vector2i(1920, 1080)
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
		await ouvrir_onglet()
		verifier(page().find_child("GenerationsPuce6", true, false) != null, "sept saisons en pastilles")
		var puce := page().find_child("GenerationsPuce3", true, false) as Button
		if puce != null:
			var saison := puce.accessibility_name
			puce.pressed.emit(); await poser(12)
			var titre := page().find_child("GenerationsTitre", true, false) as Label
			verifier(titre != null and titre.text == saison, "la pastille choisit la saison")
			verifier(page().find_child("GenerationsPartis", true, false) != null, "départs de la saison choisie")
			verifier(page().find_child("GenerationsPro0", true, false) != null, "passés pro de la saison choisie")
			await capturer("sept-generations-choix-1920x1080")
		(page().find_child("GenerationsSaison0", true, false) as Button).pressed.emit(); await poser(12)
		var ancien := page().find_child("GenerationsFluxPremiere", true, false) as Label
		verifier(ancien != null and ancien.text == "–", "saison trop ancienne : équipe première inconnue, pas estimée")
		verifier((page().find_child("GenerationsFluxCentre", true, false) as Label).text == "–", "saison non suivie : sortis inconnus")
		verifier((page().find_child("GenerationsPartis", true, false) as Label).text == "– partis", "saison non suivie : départs inconnus")
		verifier((page().find_child("GenerationsPartisTotal", true, false) as Label).text == "–", "total des départs inconnu avec une saison non suivie")
		verifier(texte_bouton() == "Les Espoirs", "liste d'une saison sans total : aucun compte")
		await capturer("sept-generations-non-suivie-1920x1080")
		await liste_des_espoirs(20)
		(page().find_child("GenerationsSaison3", true, false) as Button).pressed.emit(); await poser(12)
		verifier((page().find_child("GenerationsFluxPremiere", true, false) as Label).text == "–", "passé pro introuvable : équipe première inconnue")
		verifier(texte_bouton() == "20 des 44 Espoirs", "liste coupée annoncée avec le total du centre : " + texte_bouton())
		(page().find_child("GenerationsSaison4", true, false) as Button).pressed.emit(); await poser(12)
		var morte := page().find_child("GenerationsPro0", true, false) as Control
		verifier(morte != null and not morte is Button, "joueur sans fiche : ligne non cliquable")
		var visages := page().find_child("GenerationsBulle", true, false).find_children("GenerationsVisage*", "Button", true, false).size()
		verifier(visages == 2, "joueur sans fiche : visage non cliquable (%d visages cliquables sur 3)" % visages)
		await capturer("sept-generations-sans-fiche-1920x1080")
	terminer()

func texte_bouton() -> String:
	var textes: Array = page().find_child("GenerationsOuvrirListe", true, false).find_children("*", "Label", true, false)
	return "" if textes.is_empty() else (textes[0] as Label).text

func terminer() -> void:
	print("GENERATIONS " + JSON.stringify({"checks": controles, "failures": echecs, "mesures": mesures}))
	quit(0 if echecs.is_empty() else 1)
