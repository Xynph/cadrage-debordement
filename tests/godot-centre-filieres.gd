extends SceneTree
## Formation › Centre › onglet « Filières » (choix 51 du 07/12/2026), carrière Monde préparée par
## tests/godot-centre-filieres.cjs, parcours activés par la vraie commande. À 2560 × 1440, 1920 × 1080 et 1280 × 720 :
## onglet entier dans la fenêtre, textes ≥ 11 px et non coupés, commandes ≥ 24 px, une carte par région sans
## chevauchement, clic sur une région = son panneau, panneau repliable en 1280. Puis les vrais gestes : observer la
## région, observer un jeune, essai, partenariat avec un club formateur ; filtres et tri. Captures en affichage
## graphique (CD_FILIERES_OUTPUT).
var app: Control
var sortie := OS.get_environment("CD_FILIERES_OUTPUT")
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

## Textes du registre et des étiquettes qui ne tiennent pas dans leur boîte (points de suspension exceptés).
func coupes(noeud: Node) -> Array[String]:
	var l: Array[String] = []
	for n: Node in noeud.find_children("*", "Label", true, false):
		var t := n as Label
		if not t.is_visible_in_tree() or t.text.is_empty() or t.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS: continue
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

func trouver_confirmer() -> BaseButton:
	for n: Node in root.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.is_visible_in_tree() and b is Button and (b as Button).text.strip_edges().to_upper() == "CONFIRMER": return b
	return null

func ouvrir_onglet() -> Control:
	app._navigate("Centre"); await poser(16)
	var b := app.find_child("CentreOnglet_Filières", true, false) as Button
	verifier(b != null, "onglet Filières")
	if b == null: return null
	b.pressed.emit(); await poser(14)
	return app.find_child("CentreVisuel", true, false) as Control

func carte() -> Control:
	return app.find_child("FilieresCarte", true, false) as Control

func tailler(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(4)

func capture(nom: String) -> void:
	await poser(40)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "capture " + nom)

func appuyer(nom: String) -> void:
	var b := app.find_child(nom, true, false) as Button
	verifier(b != null and not b.disabled, "commande " + nom)
	if b == null or b.disabled: return
	b.pressed.emit(); await poser(10)

## Commande payante : clic, confirmation de la dépense, réponse du moteur.
func payer(nom: String) -> void:
	await appuyer(nom)
	var ok := trouver_confirmer()
	verifier(ok != null, "confirmation de la dépense (%s)" % nom)
	if ok == null: return
	ok.pressed.emit()
	await attendre_moteur(); await poser(14)

func filieres() -> Dictionary:
	return app.model.clubLife.academyPathways

## Textes qui débordent de leur boîte (les noms ellipsés des lignes comptent aussi : rien ne doit être coupé).
func debordements(noeud: Node) -> Array[String]:
	var l: Array[String] = []
	for n: Node in noeud.find_children("*", "Label", true, false):
		var t := n as Label
		if not t.is_visible_in_tree() or t.text.is_empty(): continue
		var w := t.get_theme_font("font").get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t.get_theme_font_size("font_size")).x
		if w > t.size.x + 1.5: l.append("%s (%d/%d)" % [t.text.left(24), int(w), int(t.size.x)])
	return l

func controler(taille: Vector2i) -> void:
	await tailler(taille)
	var cle := "%dx%d" % [taille.x, taille.y]
	if app.management_ui.get("immersive_centre") is Dictionary: app.management_ui.immersive_centre.erase("region")
	var v := await ouvrir_onglet()
	verifier(v != null and str(v.get_meta("onglet", "")) == "Filières", cle + " : onglet Filières ouvert")
	if v == null: return
	var mesure := {}
	verifier(Rect2(Vector2.ZERO, Vector2(taille)).grow(1).encloses(v.get_global_rect()), cle + " : onglet entier dans la fenêtre")
	var p := plus_petits(v)
	mesure.texte = snappedf(p.texte[0], .1)
	mesure.cible = snappedf(p.cible[0], .1)
	verifier(p.texte[0] >= 11.0, "%s : texte de %s px « %s »" % [cle, snappedf(p.texte[0], .1), p.texte[1]])
	verifier(p.cible[0] >= 24.0, "%s : commande de %s px (%s)" % [cle, snappedf(p.cible[0], .1), p.cible[1]])
	var c := debordements(v)
	verifier(c.is_empty(), cle + " : textes coupés : " + ", ".join(c))
	var k: Variant = carte()
	verifier(k != null and k.is_visible_in_tree(), cle + " : carte du monde")
	if k == null: return
	var cartes: Array = k.find_children("FilieresRegion_*", "", true, false)
	var visibles: Array = cartes.filter(func(e: Control): return e.visible)
	mesure.regions = visibles.size()
	verifier(cartes.size() == 6 and visibles.size() == 6, "%s : %d cartes de région visibles sur %d" % [cle, visibles.size(), cartes.size()])
	for i in visibles.size():
		for j in range(i + 1, visibles.size()):
			verifier(not (visibles[i] as Control).get_global_rect().intersects((visibles[j] as Control).get_global_rect()), cle + " : cartes superposées")
	for e: Control in visibles:
		verifier(k.get_global_rect().grow(1).encloses(e.get_global_rect()), cle + " : carte %s hors de la carte du monde" % e.name)
	var panneau := v.find_child("FilieresPanneau", true, false) as Control
	verifier(panneau != null, cle + " : panneau de la région")
	if panneau == null: return
	var commandes: Array = panneau.find_children("*", "BaseButton", true, false)
	for n: Control in commandes:
		var defile: Node = n
		while defile != panneau and not defile is ScrollContainer: defile = defile.get_parent()
		if defile == panneau: verifier(panneau.get_global_rect().grow(2).encloses(n.get_global_rect()), cle + " : %s hors du panneau" % n.name)
	var liste := panneau.find_child("FilieresListe", true, false) as ScrollContainer
	verifier(liste != null and liste.get_global_rect().size.y >= 120, cle + " : liste des jeunes")
	verifier(panneau.find_child("FilieresAction_watch", true, false) != null and panneau.find_child("FilieresAction_trial", true, false) != null and panneau.find_child("FilieresAction_recruit", true, false) != null, cle + " : actions du jeune choisi")
	# Clic sur la carte d'une autre région : son panneau.
	var cible: Control = null
	for e: Control in visibles:
		if str(e.name) != "FilieresRegion_" + str(app.management_ui.immersive_centre.get("region", "")).validate_node_name() and str(e.name).contains("Océanie"): cible = e
	verifier(cible != null, cle + " : carte Océanie")
	if cible != null:
		var point: Vector2 = cible.get_global_rect().get_center() - k.get_global_rect().position
		glisser(k, point, point)
		await poser(14)
		verifier(str(app.management_ui.immersive_centre.get("region", "")) == "Océanie", cle + " : clic sur Océanie = sa liste")
		verifier(app.find_children("FilieresJeune_*", "Button", true, false).size() >= 4, cle + " : jeunes de la région")
		verifier(app.find_children("FilieresFormateur_*", "Button", true, false).size() == 3, cle + " : trois clubs formateurs en Océanie")
		var autres := debordements(app.find_child("CentreVisuel", true, false))
		verifier(autres.is_empty(), cle + " : textes coupés (Océanie) : " + ", ".join(autres))
	# Toutes régions : tous les jeunes, puis retour.
	await appuyer("FilieresToutes")
	verifier(app.find_children("FilieresJeune_*", "Button", true, false).size() == (filieres().prospects as Array).size(), cle + " : tous les jeunes de toutes les régions")
	var tout := debordements(app.find_child("CentreVisuel", true, false))
	verifier(tout.is_empty(), cle + " : textes coupés (toutes régions) : " + ", ".join(tout))
	await capture("filieres-toutes-" + cle)
	await appuyer("FilieresToutes")
	# Club formateur de chaque jeune : écrit sur la ligne, au survol de l'écusson en 1280.
	var rangs := app.find_children("FilieresJeune_*", "Button", true, false)
	for n: Node in rangs:
		var survol := n.find_child("FilieresClubSurvol", true, false) as Control
		verifier(survol != null and survol.tooltip_text == str((n.get_meta("element") as Dictionary).clubName), cle + " : club formateur au survol de l'écusson")
		verifier((n.find_child("FilieresClubJeune", true, false) != null) == (taille.x > 1280), cle + " : club formateur écrit sur la ligne")
	var repli := app.find_child("FilieresReplier", true, false) as Button
	verifier((repli != null) == (taille.x <= 1280), cle + " : panneau repliable seulement en 1280")
	if repli != null:
		var avant: float = carte().size.x
		repli.pressed.emit(); await poser(14)
		verifier(carte().size.x > avant * 1.2 and app.find_child("FilieresPanneau", true, false) == null, cle + " : panneau replié, carte élargie")
		await capture("filieres-replie-" + cle)
		await appuyer("FilieresDeplier")
		verifier(app.find_child("FilieresPanneau", true, false) != null, cle + " : panneau rouvert")
	mesures[cle] = mesure

## Valeurs d'un champ dans l'ordre des lignes affichées.
func ordre(champ: String) -> Array:
	return app.find_children("FilieresJeune_*", "Button", true, false).map(func(n: Node): return str((n.get_meta("element") as Dictionary)[champ]))

func gestes() -> void:
	await tailler(Vector2i(1920, 1080))
	await ouvrir_onglet()
	app.management_ui.immersive_centre.region = "Océanie"
	app.management_ui.immersive_centre.erase("filiere_jeune")
	await ouvrir_onglet()
	var avant := int(filieres().cash)
	var tresor := (app.find_child("FilieresTresorerie", true, false) as Label).text
	var rang: int = (filieres().regions as Array).find("Océanie")
	await payer("FilieresDetecter%d" % rang)
	var vus := (filieres().prospects as Array).filter(func(p: Dictionary): return p.region == "Océanie" and int(p.scouted) > 0)
	verifier(vus.size() == 3 and int(filieres().regionScouts) == 1, "observation de la région : %d jeunes, %s session" % [vus.size(), filieres().get("regionScouts")])
	verifier(int(filieres().cash) < avant, "observation payée")
	verifier((app.find_child("FilieresTresorerie", true, false) as Label).text != tresor, "la trésorerie affichée baisse")
	if vus.is_empty(): return
	var id := str(vus[0].id)
	await appuyer("FilieresJeune_" + id.validate_node_name())
	await payer("FilieresAction_watch")
	await payer("FilieresAction_trial")
	verifier(not app.find_children("FilieresLettre", "", true, false).is_empty(), "lettre estimée après observation du jeune")
	var jeune: Dictionary = (filieres().prospects as Array).filter(func(p: Dictionary): return str(p.id) == id)[0]
	verifier(int(jeune.scouted) == 2 and bool(jeune.trial), "jeune observé deux fois et essayé (%s, %s)" % [jeune.scouted, jeune.trial])
	var projet := app.find_child("FilieresAction_recruit", true, false) as Button
	verifier(projet != null and projet.disabled == (int(jeune.age) < 16), "projet proposable après essai")
	var club: String = (filieres().feeders as Array).filter(func(f: Dictionary): return f.region == "Océanie")[0].id
	await payer("FilieresFormateur_" + club.validate_node_name())
	verifier((filieres().partners as Array).has(club), "partenariat conclu")
	await appuyer("FilieresFiltre_essai")
	verifier(app.find_children("FilieresJeune_*", "Button", true, false).size() == 1, "filtre « Essai fait »")
	await appuyer("FilieresFiltre_")
	for tri: Array in [["club", "clubName"], ["essai", "trial"], ["nom", "name"]]:
		await appuyer("FilieresTri")
		await appuyer("FilieresTriPar_" + str(tri[0]))
		var avant_sens := ordre(str(tri[1]))
		await appuyer("FilieresTriSens")
		var apres_sens := ordre(str(tri[1]))
		var inverse := apres_sens.duplicate()
		inverse.reverse()
		verifier(avant_sens == inverse and avant_sens != apres_sens, "tri %s puis inversé : %s / %s" % [tri[0], avant_sens, apres_sens])
	await appuyer("FilieresTri")
	await appuyer("FilieresTriPar_suivi")
	verifier(app.find_children("FilieresAnneau", "", true, false).size() >= 4, "anneau « observé » sur les visages (cartes et liste)")
	# Deux autres régions, pour les captures : la quatrième observation de région est fermée.
	for region: String in ["France", "Japon"]:
		app.management_ui.immersive_centre.region = region
		app.management_ui.immersive_centre.erase("filiere_jeune")
		await ouvrir_onglet()
		await payer("FilieresDetecter%d" % (filieres().regions as Array).find(region))
	var ferme := app.find_child("FilieresDetecter%d" % (filieres().regions as Array).find("Japon"), true, false) as Button
	verifier(ferme != null and ferme.disabled, "quatrième observation de région fermée")
	app.management_ui.immersive_centre.region = "Océanie"
	app.management_ui.immersive_centre.filiere_jeune = id

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	await activer()
	for taille in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await controler(taille)
		await capture("filieres-depart-%dx%d" % [taille.x, taille.y])
	await gestes()
	for taille in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(2560, 1440)]:
		await tailler(taille)
		await ouvrir_onglet()
		var c := debordements(app.find_child("CentreVisuel", true, false))
		verifier(c.is_empty(), "%s observé : textes coupés : %s" % [taille, ", ".join(c)])
		await capture("filieres-observe-%dx%d" % [taille.x, taille.y])
	print("FILIERES ", JSON.stringify({"controles": controles, "mesures": mesures, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
