extends SceneTree
## Plan de jeu (maquette A du 07/12/2026) : le terrain à quatre bandes et les palettes du plan principal, à 1280 × 720,
## 1920 × 1080 et 2560 × 1440 : ni défilement ni texte coupé, un clic choisit (zone : playbook_set ; plan principal :
## set_tactics) et l'écran le montre. Godot réel + worker réel, carrière Monde.
const Flow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const ZONES := ["sortie", "construction", "pression", "marque"]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_PLAN_DE_JEU_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 10) -> void:
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func capture(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(.8).timeout
	DirAccess.make_dir_recursive_absolute(captures)
	root.get_texture().get_image().save_png(captures.path_join(nom + ".png"))

func noeud(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func carnet() -> Dictionary:
	return app.model.get("clubLife", {}).get("playbook", {})

func zone(id: String) -> Dictionary:
	for z: Dictionary in carnet().get("zones", []):
		if str(z.id) == id: return z
	return {}

func rect_ecran(c: Control) -> Rect2:
	return c.get_global_transform() * Rect2(Vector2.ZERO, c.size)

## Vrai clic de souris au centre du contrôle : une bande ou un voile posé par-dessus le ferait échouer.
func cliquer(c: Control) -> void:
	var point := rect_ecran(c).get_center()
	var survol := InputEventMouseMotion.new()
	survol.position = point
	root.push_input(survol, true)
	await process_frame
	for presse in [true, false]:
		var evenement := InputEventMouseButton.new()
		evenement.button_index = MOUSE_BUTTON_LEFT
		evenement.position = point
		evenement.pressed = presse
		root.push_input(evenement, true)
		await process_frame
	await wait_engine()

## Choisit dans la liste ouverte sous une pastille.
func choisir(menu_nom: String, options: Array, valeur: String) -> void:
	var liste := app.find_child(menu_nom, true, false) as PopupMenu
	check(liste != null and liste.visible, "La liste %s s'ouvre sous la pastille" % menu_nom)
	if liste == null: return
	check(liste.item_count == options.size(), "%s : %d choix" % [menu_nom, options.size()])
	for k in options.size():
		if str(options[k].id) == valeur: liste.id_pressed.emit(k)
	liste.hide()
	await wait_engine()

func mise_en_page(titre: String) -> void:
	var vue := noeud("ImmersivePlaybook")
	check(vue != null and vue.is_visible_in_tree(), titre + " : page immersive")
	if vue == null: return
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value <= barre.page + 1 and app.body.size.x <= app.body_scroll.size.x + 1, "%s : sans défilement (%s / %s)" % [titre, barre.max_value, barre.page])
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	var onglets := noeud("PlaybookTabs") as TabContainer
	for item: Node in vue.find_children("*", "Control", true, false):
		var c := item as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button): continue
		# Lecture du match : la colonne de l'adjoint défile dans son panneau (contenu variable en match).
		var texte: String = c.text if c is Label else (c as Button).text
		if onglets.current_tab == 2 and noeud("PlaybookAdviceAnalysis").is_ancestor_of(c): continue
		check(fenetre.encloses(rect_ecran(c)), "%s : %s « %s » dans la fenêtre %s" % [titre, c.name, texte, rect_ecran(c)])
		if c is Button:
			check(minf(rect_ecran(c).size.x, rect_ecran(c).size.y) >= 23.5, "%s : %s « %s » cliquable sur %s" % [titre, c.name, texte, rect_ecran(c).size])
		if texte.strip_edges().is_empty(): continue
		check(c.get_theme_font_size("font_size") >= 12, "%s : « %s » à 12 px au moins" % [titre, texte])
		if c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			var besoin := c.get_theme_font("font").get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
			check(c.size.x + 1.0 >= besoin, "%s : « %s » entier (%.0f / %.0f)" % [titre, texte, c.size.x, besoin])
		if c is Button:
			check(c.size.x + 1.0 >= c.get_combined_minimum_size().x, "%s : bouton « %s » entier" % [titre, texte])

func zones_a_leur_place(titre: String) -> void:
	var terrain := noeud("PlaybookPitch")
	check(terrain != null, titre + " : terrain")
	if terrain == null: return
	var droite := 0.0
	for id: String in ZONES:
		var bande := noeud("PlaybookZoneBande_" + id)
		check(bande != null and bande.is_visible_in_tree(), "%s : bande %s" % [titre, id])
		if bande == null: return
		check(rect_ecran(bande).position.x >= droite - 1.0, "%s : bandes côte à côte (%s)" % [titre, id])
		droite = rect_ecran(bande).end.x
		var titre_zone := noeud("PlaybookZone_" + id)
		check(titre_zone != null and rect_ecran(bande).grow(1).encloses(rect_ecran(titre_zone)), "%s : titre de %s dans sa bande" % [titre, id])
		for cle: String in ["attack", "defence"]:
			var case_zone := noeud("PlaybookSlot_%s_%s" % [id, cle])
			var choix := noeud("Playbook_%s_%s" % [id, cle]) as Button
			var etat := noeud("PlaybookEtat_%s_%s" % [id, cle])
			check(case_zone != null and choix != null and etat != null, "%s : pastille et repère %s %s" % [titre, id, cle])
			if case_zone == null or choix == null or etat == null: continue
			check(rect_ecran(bande).grow(1).encloses(rect_ecran(case_zone)) and rect_ecran(terrain).grow(1).encloses(rect_ecran(case_zone)), "%s : case %s %s dans le terrain" % [titre, id, cle])
			check(rect_ecran(case_zone).grow(1).encloses(rect_ecran(choix)) and rect_ecran(case_zone).grow(1).encloses(rect_ecran(etat)), "%s : contenu de la case %s %s (%s / %s / %s)" % [titre, id, cle, rect_ecran(case_zone), rect_ecran(choix), rect_ecran(etat)])
			check(not rect_ecran(choix).intersects(rect_ecran(etat).grow(-1)), "%s : pastille et repère %s %s sans chevauchement" % [titre, id, cle])
	for cle: String in ["attack", "defence"]:
		var palette := noeud("PlaybookPalette_" + cle)
		var pastilles := palette.find_children("PlaybookMain_*", "Button", true, false) if palette != null else []
		check(pastilles.size() == (4 if cle == "attack" else 3), "%s : palette %s (%d styles)" % [titre, cle, pastilles.size()])
		var retenues := 0
		var haut := INF
		for p: Button in pastilles:
			check(rect_ecran(palette).grow(1).encloses(rect_ecran(p)), "%s : « %s » dans sa palette" % [titre, p.text])
			if haut == INF: haut = rect_ecran(p).position.y
			check(absf(rect_ecran(p).position.y - haut) < 1.0, "%s : palette %s sur une seule ligne" % [titre, cle])
			if p.get_meta("retenu", false): retenues += 1
		check(retenues == 1, "%s : un seul style principal retenu (%s)" % [titre, cle])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
	await wait_engine()
	await Flow.settle_club_meetings(app, self, check)
	var rang := 0
	for taille: Vector2i in TAILLES:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		var titre := "%dx%d" % [taille.x, taille.y]
		app.management_ui.playbook_tab = 0
		app._navigate("Plan de jeu")
		await settle(14)
		mise_en_page(titre + " zones")
		zones_a_leur_place(titre)
		await parcours(titre, ZONES[rang], rang)
		rang += 1
		for onglet in [1, 2, 0]:
			await cliquer(noeud("PlaybookTabButton_%d" % onglet))
			check((noeud("PlaybookTabs") as TabContainer).current_tab == onglet, "%s : pilule d'onglet %d" % [titre, onglet])
			mise_en_page("%s onglet %d" % [titre, onglet])
			await capture("%s-onglet-%d" % [titre, onglet])
	var lien := noeud("PlaybookOpenPreparation")
	await cliquer(lien)
	check(app.route == "Préparation" and app.management_ui.preparation.tab == 1, "« Consignes principales » ouvre les Consignes")
	print("PLAN_DE_JEU ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

## Une zone par taille : choix local, repère, retour au plan principal, puis plan principal par les palettes.
func parcours(titre: String, id: String, rang: int) -> void:
	var principal := str(carnet().general.attack)
	var local := "occupation" if principal != "occupation" else "large"
	await cliquer(noeud("Playbook_%s_attack" % id))
	await capture(titre + "-liste")
	await choisir("PlaybookMenu_%s_attack" % id, carnet().attackOptions, local)
	check(str(zone(id).attack) == local and str(carnet().general.attack) == principal, "%s : playbook_set de la zone %s (%s), plan principal intact" % [titre, id, zone(id).attack])
	var pastille := noeud("Playbook_%s_attack" % id) as Button
	var attendu := ""
	for o: Dictionary in carnet().attackOptions:
		if str(o.id) == local: attendu = str(o.label).to_upper()
	check(pastille != null and pastille.text == attendu, "%s : la bande montre %s" % [titre, attendu])
	check((noeud("PlaybookZoneBande_" + id) as Control).get("style") == local, "%s : la flèche de %s suit le style" % [titre, id])
	var etat := noeud("PlaybookEtat_%s_attack" % id) as Button
	check(etat != null and etat.text == "≠ PLAN PRINCIPAL", titre + " : repère « ≠ plan principal »")
	var compte := noeud("PlaybookDifferencesCount") as Label
	check(compte != null and compte.text == "≠ 1", titre + " : une zone différente (%s)" % (compte.text if compte != null else "absent"))
	mise_en_page(titre + " avec consigne locale")
	zones_a_leur_place(titre + " avec consigne locale")
	if etat != null: await cliquer(etat)
	check(str(zone(id).attack) == "inherit" and not noeud("PlaybookEtat_%s_attack" % id) is Button, titre + " : le repère revient au plan principal")
	# Retour au plan principal par la liste.
	await cliquer(noeud("Playbook_%s_defence" % id))
	await choisir("PlaybookMenu_%s_defence" % id, carnet().defenceOptions, "prudente")
	check(str(zone(id).defence) == "prudente", titre + " : défense locale")
	await cliquer(noeud("Playbook_%s_defence" % id))
	await choisir("PlaybookMenu_%s_defence" % id, carnet().defenceOptions, "inherit")
	check(str(zone(id).defence) == "inherit", titre + " : « Plan principal » dans la liste")
	# Palettes : le plan principal en un clic, sans toucher aux zones.
	var attaque: String = ["large", "conquete", "occupation"][rang]
	var defense: String = ["pression", "prudente", "equilibre"][rang]
	for choix: Array in [["attack", attaque], ["defence", defense]]:
		await cliquer(noeud("PlaybookMain_%s_%s" % choix))
		check(str(carnet().general.get(choix[0])) == choix[1], "%s : set_tactics %s → %s (%s)" % [titre, choix[0], choix[1], carnet().general.get(choix[0])])
		var retenue := noeud("PlaybookMain_%s_%s" % choix) as Button
		check(retenue != null and retenue.get_meta("retenu", false), "%s : palette %s à jour" % [titre, choix[0]])
		var entete := noeud("PlaybookHeader_" + choix[0]) as Button
		check(entete != null and retenue != null and entete.text == retenue.text, "%s : en-tête %s à jour" % [titre, choix[0]])
	check(str(app.model.tactics.attack) == attaque and str(app.model.tactics.defense) == defense, titre + " : consignes de la carrière à jour")
	check(str(zone(id).attack) == "inherit" and str(zone(id).effectiveAttack) == attaque, titre + " : les zones suivent le plan principal")
