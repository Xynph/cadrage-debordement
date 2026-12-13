extends SceneTree
## Formation › Centre › onglet « Centres » (choix 47 du 07/12/2026), carrière Monde préparée par
## tests/godot-centre-centres.cjs, parcours activés par la vraie commande. À 2560 × 1440, 1920 × 1080 et 1280 × 720 :
## onglet entier dans la fenêtre, textes ≥ 11 px, commandes ≥ 24 px, carte en points (glisser, zoom, recentrer,
## mini-carte), une pastille et un bandeau par pays, clic sur une pastille = sa liste ouverte, liste d'un nombre entier
## de lignes. Puis le vrai geste : observer un centre depuis sa ligne (dépense confirmée), ses candidats apparaissent
## sous la carte et l'enveloppe baisse. Captures en affichage graphique (CD_CENTRES_OUTPUT).
var app: Control
var sortie := OS.get_environment("CD_CENTRES_OUTPUT")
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
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func activer() -> void:
	app._navigate("Centre"); await poser(12)
	await load("res://qa_runner.gd").settle_club_meetings(app, self, verifier)
	var contexte: Dictionary = app.model.clubLife.academyPathways.get("context", {}).duplicate()
	contexte.confirmed = true
	app._command("academy_activate", contexte)
	await attendre_moteur()
	verifier(app.model.clubLife.academyPathways.get("active", false), "parcours activés par la vraie commande")

func ouvrir_onglet() -> Control:
	app._navigate("Centre"); await poser(16)
	var b := app.find_child("CentreOnglet_Centres", true, false) as Button
	verifier(b != null, "onglet Centres")
	if b == null: return null
	b.pressed.emit(); await poser(14)
	return app.find_child("CentreVisuel", true, false) as Control

func carte() -> Control:
	return app.find_child("CentresCarte", true, false) as Control

func plus_petits(noeud: Node) -> Dictionary:
	var texte := [INF, ""]
	var cible := [INF, ""]
	for n: Node in noeud.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var t := float(l.get_theme_font_size("font_size")) * l.get_global_transform().get_scale().y
		if t < texte[0]: texte = [t, l.text.left(30)]
	for n: Node in noeud.find_children("*", "BaseButton", true, false):
		var b := n as Control
		if not b.is_visible_in_tree(): continue
		var r := b.get_global_rect()
		# Ligne de liste masquée par le défilement : hors de la zone visible de sa liste.
		var defile := b.get_parent().get_parent() as ScrollContainer if b.get_parent() != null else null
		if defile != null and not defile.get_global_rect().grow(1).encloses(r): continue
		var cote := minf(r.size.x, r.size.y)
		if cote < cible[0]: cible = [cote, str(b.name)]
	return {"texte": texte, "cible": cible}

## Textes qui ne tiennent pas dans leur boîte, points de suspension compris (un « … » est un texte coupé).
func coupes(noeud: Node) -> Array[String]:
	var l: Array[String] = []
	for n: Node in noeud.find_children("*", "Label", true, false):
		var t := n as Label
		if not t.is_visible_in_tree() or t.text.is_empty(): continue
		# Ligne masquée par le défilement de sa liste : hors de la vue.
		var defile := t.get_parent().get_parent().get_parent() as ScrollContainer if t.get_parent() != null and t.get_parent().get_parent() != null else null
		if defile != null and not defile.get_global_rect().grow(1).encloses(t.get_global_rect()): continue
		var w := t.get_theme_font("font").get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t.get_theme_font_size("font_size")).x
		if w > t.size.x + 1.0: l.append("%s (%d/%d)" % [t.text.left(24), int(w), int(t.size.x)])
	return l

func glisser(c: Control, de: Vector2, vers: Vector2) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = de
	c._gui_input(b)
	for i in 6:
		var m := InputEventMouseMotion.new()
		m.position = de.lerp(vers, (i + 1) / 6.0)
		c._gui_input(m)
	var f := InputEventMouseButton.new()
	f.button_index = MOUSE_BUTTON_LEFT
	f.pressed = false
	f.position = vers
	c._gui_input(f)

func controler(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(4)
	var cle := "%dx%d" % [taille.x, taille.y]
	var v := await ouvrir_onglet()
	verifier(v != null and str(v.get_meta("onglet", "")) == "Centres", cle + " : onglet Centres ouvert")
	if v == null: return
	var mesure := {}
	verifier(Rect2(Vector2.ZERO, Vector2(taille)).grow(1).encloses(v.get_global_rect()), cle + " : onglet entier dans la fenêtre")
	var p := plus_petits(v)
	mesure.texte = snappedf(p.texte[0], .1)
	mesure.cible = snappedf(p.cible[0], .1)
	verifier(p.texte[0] >= 11.0, "%s : texte de %s px « %s »" % [cle, snappedf(p.texte[0], .1), p.texte[1]])
	verifier(p.cible[0] >= 24.0, "%s : commande de %s px (%s)" % [cle, snappedf(p.cible[0], .1), p.cible[1]])
	var reg := v.find_child("CentresRegistre", true, false) as Control
	verifier(reg != null, cle + " : registre")
	if reg != null:
		var c := coupes(reg)
		verifier(c.is_empty(), cle + " : textes coupés dans le registre : " + ", ".join(c))
	var k: Variant = carte()
	verifier(k != null and k.is_visible_in_tree(), cle + " : carte du monde")
	if k == null: return
	verifier(k.find_child("CarteMini", true, false) != null, cle + " : mini-carte")
	var pastilles: Array = k.find_children("CentresEtiquette_*", "", true, false)
	var bandeaux := reg.find_children("CentresPays_*", "Panel", true, false) if reg != null else []
	mesure.pays = pastilles.size()
	verifier(pastilles.size() >= 6 and pastilles.size() == bandeaux.size(), "%s : %d pastilles pour %d bandeaux de pays" % [cle, pastilles.size(), bandeaux.size()])
	var visibles: Array = pastilles.filter(func(e: Control): return e.visible)
	verifier(visibles.size() >= 4, cle + " : étiquettes visibles sur la carte (%d)" % visibles.size())
	var c2 := coupes(k)
	verifier(c2.is_empty(), cle + " : textes coupés sur la carte : " + ", ".join(c2))
	for i in visibles.size():
		for j in range(i + 1, visibles.size()):
			verifier(not (visibles[i] as Control).get_global_rect().intersects((visibles[j] as Control).get_global_rect()), cle + " : étiquettes superposées")
	# Glisser déplace la vue ; + zoome ; recentrer revient à la vue d'ensemble.
	var avant: Dictionary = k.cam.duplicate()
	var centre: Vector2 = k.size / 2.0
	glisser(k, centre, centre + Vector2(-k.size.x * .2, k.size.y * .1))
	await poser(3)
	verifier(absf(float(k.cam.x) - float(avant.x)) > 1.0, cle + " : glisser déplace la carte (%s → %s)" % [avant.x, k.cam.x])
	var zplus := k.find_child("CartePlus", true, false) as Button
	verifier(zplus != null and zplus.get_global_rect().size.y >= 24.0, cle + " : bouton +")
	if zplus != null:
		var k0 := float(k.cam.k)
		zplus.pressed.emit(); await poser(3)
		verifier(float(k.cam.k) > k0 * 1.2, cle + " : + zoome")
	var recentrer := k.find_child("CarteRecentrer", true, false) as Button
	if recentrer != null:
		recentrer.pressed.emit()
		await create_timer(.7).timeout
		verifier(absf(float(k.cam.k) - float(avant.k)) < .5, cle + " : recentrer rend la vue d'ensemble")
	# Clic sur une pastille (sans glisser) : la liste de ce pays s'ouvre.
	var cible := ""
	for e: Control in visibles:
		var id := str(e.name).trim_prefix("CentresEtiquette_")
		if reg.find_child("CentresPays_%sOuvrir" % id, true, false) != null:
			cible = id
			break
	verifier(not cible.is_empty(), cle + " : une pastille d'un pays fermé")
	if not cible.is_empty():
		var e := k.find_child("CentresEtiquette_" + cible, true, false) as Control
		var point: Vector2 = e.get_global_rect().get_center() - k.get_global_rect().position
		glisser(k, point, point)
		await poser(14)
		var bandeau := app.find_child("CentresPays_" + cible, true, false) as Control
		verifier(bandeau != null and bandeau.find_child("CentresPays_%sOuvrir" % cible, true, false) == null, cle + " : clic sur la pastille %s = sa liste ouverte" % cible)
		var liste := app.find_child("CentresListe", true, false) as ScrollContainer
		verifier(liste != null, cle + " : liste du pays ouvert")
		if liste != null:
			var h := liste.size.y
			var ligne := liste.get_child(0).get_child(0) as Control
			var n := h / ligne.size.y
			mesure.lignes = snappedf(n, .01)
			verifier(absf(n - roundf(n)) < .05 and n >= 4, cle + " : liste d'un nombre entier de lignes (%s)" % snappedf(n, .01))
			# Molette : la liste s'arrête sur une ligne entière (jamais une ligne coupée en haut).
			var barre := liste.get_v_scroll_bar()
			if barre.max_value - barre.page > ligne.size.y * 2:
				barre.value = ligne.size.y * 1.3
				await poser(2)
				var r := float(liste.scroll_vertical) / ligne.size.y
				verifier(absf(r - roundf(r)) < .06, cle + " : défilement arrêté sur une ligne entière (%s)" % snappedf(r, .01))
				barre.value = 0
				await poser(2)
	await poser(30)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join("centres-%s.png" % cle)) == OK, "capture " + cle)
	mesures[cle] = mesure

func trouver_confirmer() -> BaseButton:
	for n: Node in root.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.is_visible_in_tree() and b is Button and (b as Button).text.strip_edges().to_upper() == "CONFIRMER": return b
	return null

## Observer un centre depuis sa ligne : dépense confirmée, centre observé, enveloppe baissée, candidats sous la carte.
func observer() -> void:
	var v := await ouvrir_onglet()
	if v == null: return
	var ap: Dictionary = app.model.clubLife.academyPathways
	var budget := int(ap.get("recruitBudget", 0))
	var ligne: Button = null
	for n: Node in v.find_children("CentreLigne_*", "Button", true, false):
		var b := n as Button
		var id := str(b.name).trim_prefix("CentreLigne_")
		for c: Dictionary in ap.centers:
			if str(c.id).validate_node_name() == id and not c.scouted and (c.get("candidates", []) as Array).is_empty():
				ligne = b
		if ligne != null: break
	verifier(ligne != null, "une ligne de centre à observer")
	if ligne == null: return
	ligne.pressed.emit(); await poser(6)
	var ok := trouver_confirmer()
	verifier(ok != null, "confirmation de la dépense d'observation")
	if ok == null: return
	ok.pressed.emit()
	await attendre_moteur(); await poser(10)
	ap = app.model.clubLife.academyPathways
	var vus := (ap.centers as Array).filter(func(c: Dictionary): return c.scouted)
	verifier(vus.size() == 1, "un centre observé (%d)" % vus.size())
	verifier(int(ap.recruitBudget) < budget, "enveloppe baissée (%d → %d)" % [budget, int(ap.recruitBudget)])
	var candidats: Array = vus[0].get("candidates", []) if not vus.is_empty() else []
	if not candidats.is_empty():
		verifier(app.find_child("CentresCandidat0", true, false) != null, "candidats du centre observé sous la carte")
	var tab := app.find_child("CentreVisuel", true, false) as Control
	verifier(tab != null and str(tab.get_meta("onglet", "")) == "Centres", "on reste sur l'onglet Centres après l'observation")

## Candidats sous la carte et leur petite fenêtre : rien de coupé, le poste visible, « + n » centré.
func controler_candidats(cle: String) -> void:
	var v := app.find_child("CentreVisuel", true, false) as Control
	var cartes: Array = v.find_children("CentresCandidat*", "Button", true, false) if v != null else []
	verifier(not cartes.is_empty(), cle + " : cartes des candidats")
	for b: Control in cartes:
		var c := coupes(b)
		verifier(c.is_empty(), "%s : texte coupé sur %s : %s" % [cle, b.name, ", ".join(c)])
		if str(b.name) == "CentresCandidatsTous":
			var t := b.find_children("*", "Label", true, false)[0] as Label
			verifier(absf(t.get_global_rect().get_center().x - b.get_global_rect().get_center().x) < 3.0, cle + " : « + n » centré")
		else:
			var poste := b.find_child("CentresCandidatPoste", true, false) as Label
			verifier(poste != null and not poste.text.strip_edges().is_empty(), cle + " : poste du candidat sur " + str(b.name))
	# Petite fenêtre : tous les candidats si « + n », sinon ceux du centre observé (clic sur sa ligne).
	var ouvrir: Button = v.find_child("CentresCandidatsTous", true, false) as Button
	if ouvrir == null:
		for n: Node in v.find_children("CentreLigne_*", "Button", true, false):
			for c: Dictionary in app.model.clubLife.academyPathways.centers:
				if c.scouted and str(c.id).validate_node_name() == str(n.name).trim_prefix("CentreLigne_"): ouvrir = n
	verifier(ouvrir != null, cle + " : accès à la fenêtre des candidats")
	if ouvrir == null: return
	ouvrir.pressed.emit(); await poser(8)
	var f := app.find_child("CentresCandidatsFenetre", true, false) as Control
	verifier(f != null, cle + " : fenêtre des candidats")
	if f == null: return
	verifier(Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(f.get_global_rect()), cle + " : fenêtre entière à l'écran")
	var c2 := coupes(f)
	verifier(c2.is_empty(), cle + " : textes coupés dans la fenêtre des candidats : " + ", ".join(c2))
	verifier(f.find_child("CandidatPoste", true, false) != null and f.find_child("CandidatPotentiel", true, false) != null and f.find_child("CandidatPrix", true, false) != null, cle + " : poste, potentiel et prix dans la fenêtre")
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		root.get_texture().get_image().save_png(sortie.path_join("centres-fenetre-%s.png" % cle))
	load("res://ui/immersive08/fenetre_visuelle.gd").fermer(app, "CentresCandidatsFenetre")
	await poser(6)

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	await activer()
	for taille in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]: await controler(taille)
	await observer()
	for taille in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await poser(4)
		await ouvrir_onglet(); await poser(30)
		if DisplayServer.get_name() != "headless" and not sortie.is_empty():
			root.get_texture().get_image().save_png(sortie.path_join("centres-observe-%dx%d.png" % [taille.x, taille.y]))
		await controler_candidats("%dx%d" % [taille.x, taille.y])
	print("CENTRES ", JSON.stringify({"controles": controles, "mesures": mesures, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
