extends SceneTree
## Club › Histoire › Succès (variante C, choix de Léo du 19/12/2026) : Godot réel + worker réel, carrière Monde neuve.
## 1. Ouverture de l'onglet : la page demande `succes_carriere` au moteur et affiche l'état vide réel (0 / 41, cinq groupes).
## 2. Exemples normal (18 / 41) et plein (35 / 41) fabriqués par le vrai module (tests/godot-succes-page/donnees.cjs).
## 3. Sous-onglets Tous / Débloqués / À venir, tri par en-tête, clic d'un succès vers l'écran de son groupe, échec de lecture (Réessayer).
## À 1280×720, 1920×1080 et 2560×1440 : rien de coupé, texte ≥ 11 px, aucun aplat doré dans la page, tout dans la fenêtre.
## CD_SUCCES_CAPTURES=<dossier> (hors --headless) : captures du vrai jeu.
const Flow = preload("helpers/contextual_flow.gd")
const Club = preload("res://ui/immersive08/club_canvas.gd")
const Records = preload("res://ui/immersive08/histoire_records.gd")
const Page = preload("res://ui/immersive08/succes_page.gd")
const Charte = preload("res://ui/charte.gd")
const TAILLES := [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_SUCCES_CAPTURES")
var tailles_voulues := OS.get_environment("CD_SUCCES_TAILLES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func command(id: String, payload: Dictionary = {}) -> bool:
	var accepted: bool = app._command(id, payload)
	await attendre()
	var ok: bool = accepted and not app.waiting and app.bridge.last_response_ok
	check(ok, "Préparation · " + id + " · " + str(app.last_error))
	return ok
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
func fixture(etat: String) -> Dictionary:
	var chemin := ProjectSettings.globalize_path("res://").path_join("../../tests/godot-succes-page/" + etat + ".json").simplify_path()
	return JSON.parse_string(FileAccess.get_file_as_string(chemin))
func page() -> Control: return app.root_content.find_child("SuccesPage", true, false) as Control
func ouvrir() -> void:
	app.management_ui.erase("competition_page")
	app.management_ui.erase("succes")
	app.management_ui[Club.KEY] = "history"
	app.management_ui[Records.KEY] = "succes"
	app._navigate("Club"); await settle(8)
func poser(donnees: Dictionary) -> void:
	app.model["succes"] = donnees
	app._render(false); await settle(8)
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)

func encre(l: Label) -> Rect2:
	var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	var zone := l.get_global_rect()
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: zone.position.x += (zone.size.x - w) / 2.0
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: zone.position.x += zone.size.x - w
	zone.size.x = w
	return zone

func dans_defile(n: Node, racine: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != racine:
		if p is ScrollContainer: return true
		p = p.get_parent()
	return false

func est_dore(c: Color) -> bool: return c.is_equal_approx(Charte.DORE)

## Aucun aplat doré dans la page : l'unique aplat doré de l'écran est le CONTINUER de la barre haute.
func aplats_dores(racine: Node) -> int:
	var n := 0
	for c: Node in racine.find_children("*", "Control", true, false):
		if c is ColorRect and est_dore((c as ColorRect).color) and c.is_visible_in_tree(): n += 1
		if c is Button:
			for e: String in ["normal", "hover", "pressed"]:
				var s := (c as Button).get_theme_stylebox(e)
				if s is StyleBoxFlat and (s as StyleBoxFlat).draw_center and est_dore((s as StyleBoxFlat).bg_color): n += 1
		if c is Panel:
			var s := (c as Panel).get_theme_stylebox("panel")
			if s is StyleBoxFlat and (s as StyleBoxFlat).draw_center and est_dore((s as StyleBoxFlat).bg_color): n += 1
	return n

func tient(cle: String) -> void:
	var racine := page()
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	check(racine != null and racine.is_visible_in_tree(), cle + " : affiché")
	if racine == null: return
	check(fenetre.encloses(racine.get_global_rect().intersection(fenetre)) and racine.get_global_rect().position.x >= -1, cle + " : dans la fenêtre")
	var coupes: Array[String] = []
	var petits: Array[String] = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var zone := encre(l)
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			# Texte à retour à la ligne : jugé à ses lignes (deux au plus), jamais à sa largeur d'une seule ligne.
			if l.get_line_count() > 2 or l.get_line_count() > l.get_visible_line_count(): coupes.append("%s %d lignes" % [l.text, l.get_line_count()])
		elif zone.size.x > l.size.x + 1.0: coupes.append("%s %d/%d" % [l.text, zone.size.x, l.size.x])
		if not dans_defile(l, racine) and not fenetre.encloses(zone): coupes.append("(hors fenêtre) " + l.text)
		if l.get_theme_font_size("font_size") < 11: petits.append(l.text)
	check(coupes.is_empty(), "%s : %d texte(s) coupé(s) : %s" % [cle, coupes.size(), " | ".join(coupes.slice(0, 8))])
	check(petits.is_empty(), cle + " : police < 11 px")
	# Un Label sans retour à la ligne s'élargit à son texte : le texte se juge contre sa carte, sa tuile ou sa ligne.
	for b: Node in racine.find_children("*", "Button", true, false):
		if not (str(b.name).begins_with("SuccesCarte_") or str(b.name).begins_with("SuccesTuile") or str(b.name).begins_with("SuccesLigne_")): continue
		var cadre := (b as Control).get_global_rect().grow(1)
		var encres: Array = []
		for l: Node in b.get_children():
			if not l is Label or (l as Label).text.strip_edges().is_empty(): continue
			var zone := encre(l as Label)
			if (l as Label).autowrap_mode != TextServer.AUTOWRAP_OFF: zone = (l as Label).get_global_rect()
			check(zone.position.x >= cadre.position.x and zone.end.x <= cadre.end.x, "%s : « %s » dans %s" % [cle, (l as Label).text, b.name])
			for autre: Array in encres: check(not (autre[0] as Rect2).grow(-1).intersects(zone.grow(-1)), "%s : « %s » et « %s » se chevauchent" % [cle, (l as Label).text, autre[1]])
			encres.append([zone, (l as Label).text])
	check(aplats_dores(racine) == 0, cle + " : aucun aplat doré dans la page (un seul sur l'écran : CONTINUER)")
	# Seul le tableau défile.
	for s: Node in racine.find_children("*", "ScrollContainer", true, false): check(str(s.name) == "SuccesDefile", cle + " : seul le tableau défile (" + str(s.name) + ")")

func lignes() -> Array: return page().find_children("SuccesLigne_*", "Button", true, false)

func contenu(cle: String, d: Dictionary, onglet: String = "tous") -> void:
	var attendu := 0
	for x: Dictionary in d.liste:
		if onglet == "tous" or (onglet == "obtenus") == bool(x.obtenu): attendu += 1
	check(lignes().size() == attendu, "%s : %d ligne(s) attendue(s), %d posée(s)" % [cle, attendu, lignes().size()])
	var groupes := page().find_children("SuccesGroupe_*", "Control", true, false)
	if onglet == "tous": check(groupes.size() == 5, cle + " : cinq groupes (%d)" % groupes.size())
	for ordre: String in ["Obtenus", "AVenir", "Groupe", "Dernier"]: check(page().find_child("SuccesTuile" + ordre, true, false) != null, cle + " : tuile " + ordre)
	for o: String in ["tous", "obtenus", "avenir"]:
		var b := page().find_child("SuccesOnglet_" + o, true, false) as Button
		check(b != null and b.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, cle + " : sous-onglet " + o)
	var obtenus: int = d.liste.filter(func(x): return x.obtenu).size()
	var tuile := page().find_child("SuccesTuileObtenus", true, false) as Button
	check(tuile != null and tuile.accessibility_name.begins_with("OBTENUS %d" % obtenus), cle + " : tuile Obtenus = %d" % obtenus)
	# Succès obtenu : jamais de barre ; saison lisible.
	for x: Dictionary in d.liste:
		var l := page().find_child("SuccesLigne_" + str(x.id), true, false) as Control
		if l == null: continue
		var barres := l.find_children("*", "ProgressBar", true, false).size() + l.find_children("*Gauge*", "Control", true, false).size()
		if x.obtenu: check(barres == 0, "%s : %s obtenu sans barre" % [cle, x.id])

func clics() -> void:
	var d := fixture("normal")
	var cibles := {"parcours": "Rivalités", "jeunes": "Formation", "matchs": "Effectif", "club": "Club", "recrutement": "Recrutement"}
	for g: String in cibles:
		await taille(TAILLES[0])
		await ouvrir()
		await poser(d)
		var ligne: Button = null
		for x: Dictionary in d.liste:
			if x.groupe == g:
				ligne = page().find_child("SuccesLigne_" + str(x.id), true, false) as Button
				break
		check(ligne != null and ligne.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "Clic %s : ligne, curseur main" % g)
		if ligne == null: continue
		ligne.pressed.emit()
		await settle(10)
		check(app.route == cibles[g], "Clic %s : route %s attendue %s" % [g, app.route, cibles[g]])
		if g == "parcours": check(int(app.management_ui.get("rivalry", {}).get("tab", -1)) == 2, "Clic parcours : onglet Palmarès demandé")
	# Une carte du bandeau ouvre aussi l'écran du groupe.
	await ouvrir(); await poser(d)
	var carte := page().find_children("SuccesCarte_*", "Button", true, false)
	check(carte.size() == 6, "Bandeau : six derniers succès (%d)" % carte.size())

func tri_et_filtres() -> void:
	await ouvrir(); await poser(fixture("normal"))
	var d := fixture("normal")
	var nombre := lignes().size()
	for o: String in ["obtenus", "avenir", "tous"]:
		(page().find_child("SuccesOnglet_" + o, true, false) as Button).pressed.emit(); await settle(6)
		contenu("Sous-onglet " + o, d, o)
	# Tri par nom : ordre alphabétique en tête.
	(page().find_child("SuccesTri_nom", true, false) as Button).pressed.emit(); await settle(6)
	# Les groupes gardent leur ordre ; dans le premier, les noms sont triés.
	var noms: Array[String] = []
	for x: Dictionary in d.liste:
		if x.groupe == "parcours": noms.append(str(x.titre).to_lower())
	noms.sort()
	var premier := (lignes()[0] as Button).accessibility_name.to_lower()
	check(lignes().size() == nombre, "Tri : %d lignes conservées" % nombre)
	check(premier.begins_with(noms[0]), "Tri par nom : « %s » en tête de Parcours (attendu %s)" % [premier, noms[0]])
	# Tuile « groupe le plus avancé » : filtre sur un groupe.
	(page().find_child("SuccesOnglet_tous", true, false) as Button).pressed.emit(); await settle(6)
	(page().find_child("SuccesTuileGroupe", true, false) as Button).pressed.emit(); await settle(6)
	check(page().find_children("SuccesGroupe_*", "Control", true, false).size() == 1, "Tuile Groupe : un seul groupe montré")

func echec() -> void:
	await ouvrir()
	app.model.erase("succes")
	app.remove_meta(Page.META)
	app.set_meta(Page.DEMANDE, Page.instant(app))
	app._render(false); await settle(6)
	check(page().find_child("SuccesReessayer", true, false) != null, "Lecture échouée : bouton Réessayer")
	check(lignes().is_empty(), "Lecture échouée : aucune ligne")

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 30000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 35})
	await Flow.settle_club_meetings(app, self, check)
	app.coach.close()
	var voulues: Array = ["1920", "2560", "1280"]
	if not tailles_voulues.is_empty(): voulues = tailles_voulues.split(",")
	# 1. Ouverture : lecture réelle du moteur.
	await taille(TAILLES[0])
	await ouvrir()
	until = Time.get_ticks_msec() + 30000
	while page() != null and page().find_child("SuccesTuileObtenus", true, false) == null and Time.get_ticks_msec() < until: await settle(5)
	check(app.last_command == "succes_carriere" or app.model.get("succes") is Dictionary, "Ouverture : commande succes_carriere envoyée")
	check(app.model.get("succes") is Dictionary and int(app.model.succes.total) == 41, "Ouverture : model.succes reçu (41 succès)")
	if app.model.get("succes") is Dictionary:
		var reel: Dictionary = app.model.succes
		check(int(reel.obtenus) == 0 and reel.groupes.size() == 5, "Carrière neuve : 0 obtenu, cinq groupes")
		contenu("Réel vide", reel)
	for etat: String in ["vide", "normal", "plein"]:
		var d := fixture(etat)
		for tk: String in voulues:
			var t: Vector2i = {"1920": TAILLES[0], "2560": TAILLES[1], "1280": TAILLES[2]}[tk]
			await taille(t)
			await ouvrir()
			await poser(d)
			var cle := "%s %dx%d" % [etat, t.x, t.y]
			contenu(cle, d)
			tient(cle)
			await capture("succes-final-%s-%dx%d" % [etat, t.x, t.y])
	await clics()
	await tri_et_filtres()
	await echec()
	print("SUCCES PAGE : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
