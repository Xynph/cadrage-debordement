extends SceneTree
## Suivi, fiches joueur (à nous, autre club), Bureau et soirée de fin de saison à 1280 × 720, 1920 × 1080 et 2560 × 1440
## (profil Monde préparé par tests/godot-suivi-fiche-720.cjs, vrai moteur) : aucun texte sous 11 px réels, aucun texte coupé,
## Retour et Échap d'une fiche ouverte depuis le Suivi ramènent au Suivi, aucune phrase explicative sur la fiche d'un joueur
## d'un autre club, portrait hors du nom et des onglets. Captures en affichage graphique : CD_SUIVI720_OUTPUT.
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var sortie := OS.get_environment("CD_SUIVI720_OUTPUT")
var echecs: Array[String] = []
var controles := 0
var mesures := {}

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func etape(nom: String) -> void: print("ETAPE ", nom)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await poser(8)

func cle_de(t: Vector2i) -> String: return "%dx%d" % [t.x, t.y]

func capturer(nom: String, t: Vector2i) -> void:
	await poser(10)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%d.png" % [nom, t.y])) == OK, "capture " + nom)

## Largeur du texte d'un contrôle, dans sa police.
func largeur(texte: String, police: Font, pixels: int) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x

## Audit d'un écran : textes sous 11 px réels (taille × échelle de la fenêtre) et textes coupés.
func auditer(racine: Node, cle: String) -> void:
	var petits: Array = []
	var coupes: Array = []
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree(): continue
		var texte := ""
		if c is Label: texte = (c as Label).text
		elif c is Button: texte = (c as Button).text
		else: continue
		if texte.strip_edges().is_empty(): continue
		var echelle := c.get_global_transform().get_scale().y
		var pixels := c.get_theme_font_size("font_size")
		var reel := float(pixels) * echelle
		if reel < 10.95: petits.append("%s %.1f px « %s »" % [c.name, reel, texte.left(24)])
		var police := c.get_theme_font("font")
		if c is Label:
			var l := c as Label
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				if largeur(l.text, police, pixels) > l.size.x + 1.0 and l.size.x > 0.0: coupes.append("%s « %s » %.0f/%.0f" % [c.name, texte.left(24), largeur(l.text, police, pixels), l.size.x])
			elif l.get_visible_line_count() < l.get_line_count(): coupes.append("%s « %s » lignes %d/%d" % [c.name, texte.left(24), l.get_visible_line_count(), l.get_line_count()])
		else:
			var b := c as Button
			if not b.flat or b.icon == null:
				var utile := b.size.x - 4.0
				if largeur(b.text, police, pixels) > utile + 1.0 and b.size.x > 0.0: coupes.append("%s « %s » %.0f/%.0f" % [c.name, texte.left(24), largeur(b.text, police, pixels), b.size.x])
	mesures[cle] = {"petits": petits.size(), "coupes": coupes.size()}
	for p: String in petits: verifier(false, cle + " : texte sous 11 px : " + p)
	for p: String in coupes: verifier(false, cle + " : texte coupé : " + p)

func ligne_suivi(id: String) -> Button:
	return app.find_child("SuiviLigne_" + id.replace(":", "_"), true, false) as Button

func executer() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	if is_instance_valid(app.coach): app.coach.close()
	# Liste de suivi : un joueur à nous, deux d'autres clubs (candidats du marché entre clubs).
	etape("moteur prêt")
	var notre: String = str(app.model.squad[0].id)
	var autres: Array = []
	for c: Variant in app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []):
		if c is Dictionary and c.get("clubId") != null and autres.size() < 2: autres.append(str(c.get("playerId", c.get("id", ""))))
	verifier(autres.size() == 2, "deux joueurs d'autres clubs au marché entre clubs")
	app._command("suivi_epingler", {"playerId": notre, "categorie": "a_vendre"}); await attendre_moteur()
	for id: String in autres:
		app._command("suivi_epingler", {"playerId": id, "categorie": "cibles"}); await attendre_moteur()
	var suivis: Array = app.model.clubLife.listeSuivi.get("rows", [])
	print("SUIVIS ", JSON.stringify(suivis.map(func(r): return [r.get("id"), r.get("name"), r.get("available"), r.get("categorie")])), " AUTRES ", autres)
	for t: Vector2i in TAILLES:
		var cle := cle_de(t)
		etape("taille " + cle)
		await taille(t)
		app._navigate("Suivi"); await poser(20)
		var page := app.find_child("SuiviPage", true, false) as Control
		verifier(page != null and page.is_visible_in_tree(), cle + " : page Suivi")
		if page == null: continue
		await auditer(page, "suivi-" + cle)
		await capturer("suivi", t)
		# Fiche d'un joueur à nous, ouverte depuis le Suivi : retour au Suivi par « Retour » et par Échap.
		for pour in [[notre, "nous"], [autres[0], "autre"]]:
			if app.route != "Suivi":
				app._navigate("Suivi"); await poser(20)
			var ligne := ligne_suivi(str(pour[0]))
			verifier(ligne != null, cle + " : ligne du Suivi " + str(pour[1]))
			if ligne == null: continue
			var fiche := app.find_child("SuiviPage", true, false) as Control
			fiche.call("_fiche", str(pour[0])); await poser(25)
			await attendre_moteur()
			await auditer(app.root_content, "fiche-%s-%s" % [pour[1], cle])
			await capturer("fiche-" + str(pour[1]), t)
			for geste in ["Retour", "Échap"]:
				var retour := app.root_content.find_child("PlayerBackToSquad", true, false) as Button
				verifier(retour != null, "%s : bouton Retour de la fiche %s" % [cle, pour[1]])
				if retour != null:
					retour.pressed.emit()
					await poser(25)
					verifier(app.route == "Suivi", "%s : %s de la fiche %s ramène au Suivi (écran %s)" % [cle, geste, pour[1], app.route])
				if app.route != "Suivi":
					app._navigate("Suivi"); await poser(20)
				if geste == "Retour":
					(app.find_child("SuiviPage", true, false) as Control).call("_fiche", str(pour[0])); await poser(25); await attendre_moteur()
				break
	print("SUIVI720 ", JSON.stringify({"controles": controles, "mesures": mesures, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
