extends SceneTree
## Lisibilité lot 2 (éclairage du 14/12/2026, constats 3, 5, 9, 10) : en 1280 × 720 dans le vrai jeu (carrière Monde),
## aucun texte coupé ni sous 11 px affichés sur Effectif › Contrats, la mini-fiche, Classements (archives, « Dans le
## monde ») et la fiche joueur › progression ; les noms de la Tactique › Entraînement.
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0
var mesures: Array[String] = []

func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty():
		quit(2)
		return
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	await create_timer(0.15).timeout
	for frame in 10: await process_frame
	var limite := Time.get_ticks_msec() + 20000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame

func wait_model(id: String) -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	check(not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok, "Réponse du vrai moteur " + id)
	await settle()

## Texte plus large que sa place (points de suspension, coupe ou lignes masquées).
static func coupe(c: Control) -> bool:
	if c.size.x < 4.0: return false
	if c is Label:
		var l: Label = c
		var texte := l.text.to_upper() if l.uppercase else l.text
		if texte.strip_edges().is_empty(): return false
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF: return l.get_line_count() > l.get_visible_line_count()
		if not l.clip_text and l.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING: return false
		var police: Font = l.get_theme_font("font")
		if police == null: return false
		var style: StyleBox = l.get_theme_stylebox("normal")
		var marge := style.get_minimum_size().x if style != null else 0.0
		return police.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x - marge
	if c is Button:
		var b: Button = c
		if b.text.strip_edges().is_empty() or b.autowrap_mode != TextServer.AUTOWRAP_OFF: return false
		if not b.clip_text and b.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING: return false
		var police: Font = b.get_theme_font("font")
		if police == null: return false
		var style: StyleBox = b.get_theme_stylebox("normal")
		var marge := style.get_minimum_size().x if style != null else 0.0
		# Liste déroulante : la flèche et son écart prennent aussi de la place sur la ligne.
		if b is OptionButton: marge += b.get_theme_icon("arrow").get_width() + b.get_theme_constant("h_separation") + b.get_theme_constant("arrow_margin")
		return police.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x > b.size.x - marge
	return false

## Textes coupés et textes sous 11 px affichés sous `racine` (noms de contrôles et de textes).
func scanner(nom: String, racine: Node) -> Dictionary:
	var coupes: Array[String] = []
	var petits: Array[String] = []
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or c.size.y < 1.0: continue
		var texte := ""
		var px := 0.0
		if c is Label: texte = (c as Label).text
		elif c is Button: texte = (c as Button).text
		else: continue
		if texte.strip_edges().is_empty(): continue
		px = c.get_theme_font_size("font_size") * c.get_global_transform_with_canvas().get_scale().y
		var police: Font = c.get_theme_font("font")
		if police != null and c.size.x > 4.0 and not coupe(c) and not (c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF) and not (c is Button and (c as Button).autowrap_mode != TextServer.AUTOWRAP_OFF):
			var large := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
			if large > c.size.x: coupes.append("%s « %s » DÉBORDE %.0f > %.0f" % [c.name, texte.left(30), large, c.size.x])
		if coupe(c): coupes.append("%s « %s » %.0f/%.0f px" % [c.name, texte.left(40), c.size.x, 0.0])
		if px < 10.95: petits.append("%s « %s » %.1f px" % [c.name, texte.left(30), px])
	mesures.append("MESURE %s : %d coupés, %d petits ; coupés %s" % [nom, coupes.size(), petits.size(), str(coupes.slice(0, 12))])
	return {"coupes": coupes, "petits": petits}

func navigue(route: String) -> void:
	app.management_ui.erase("competition_page")
	app._navigate(route)
	await settle()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_model("snapshot initial")
	check(app._command("new_career", {"club": 102, "mode": "world-champ"}), "Commande publique new_career")
	await wait_model("new_career")
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED
	await ContextualFlow.settle_club_meetings(app, self, check)
	root.size = Vector2i(1280, 720)
	await settle()
	var effectif: Array = app.model.get("squad", [])
	check(not effectif.is_empty(), "Effectif présent")
	# Constat 3 : Effectif › Contrats.
	app.management_ui.roster.immersive_tab = 2
	await navigue("Effectif")
	var tailles_noms := {}
	for lien: Button in app.root_content.find_children("ContractNameLink_*", "Button", true, false):
		for l: Label in lien.find_children("*", "Label", true, false):
			tailles_noms[l.get_theme_font_size("font_size")] = int(tailles_noms.get(l.get_theme_font_size("font_size"), 0)) + 1
	mesures.append("MESURE Contrats : tailles des noms (px de police : nombre) %s" % str(tailles_noms))
	var c3 := scanner("Contrats", app.root_content)
	check(c3.coupes.is_empty(), "Contrats : aucun texte coupé %s" % str(c3.coupes.slice(0, 8)))
	check(c3.petits.is_empty(), "Contrats : aucun texte sous 11 px %s" % str(c3.petits.slice(0, 8)))
	# Constat 5 : mini-fiche.
	app.management_ui.roster.immersive_tab = 0
	await navigue("Effectif")
	var liens: Array = app.root_content.find_children("SquadOpenPlayer_*", "Button", true, false)
	check(not liens.is_empty(), "Noms de joueurs cliquables")
	if not liens.is_empty():
		var lien: Button = liens[mini(3, liens.size() - 1)]
		var fiche: Control = load("res://ui/immersive08/mini_fiche.gd").montrer(app, str(lien.get_meta("entity_id", "")), "squad", lien)
		await settle()
		check(fiche != null and is_instance_valid(fiche), "Mini-fiche affichée")
		if fiche != null and is_instance_valid(fiche):
			var c5 := scanner("Mini-fiche", fiche)
			check(c5.coupes.is_empty(), "Mini-fiche : aucun texte coupé %s" % str(c5.coupes.slice(0, 8)))
			check(c5.petits.is_empty(), "Mini-fiche : aucun texte sous 11 px %s" % str(c5.petits.slice(0, 8)))
		load("res://ui/immersive08/mini_fiche.gd").cacher(app)
	# Constat 9 : Classements (archives, Dans le monde).
	if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
	app.management_ui.competition.tab = "monde"
	await navigue("Classements")
	var c9a := scanner("Dans le monde", app.root_content)
	check(c9a.coupes.is_empty(), "Dans le monde : aucun texte coupé %s" % str(c9a.coupes.slice(0, 8)))
	app.management_ui.competition.tab = "standings"
	await navigue("Classements")
	var c9b := scanner("Classements", app.root_content)
	check(c9b.coupes.is_empty(), "Classements : aucun texte coupé %s" % str(c9b.coupes.slice(0, 8)))
	var archives := app.find_child("OpenArchives", true, false) as Button
	if archives != null:
		archives.pressed.emit()
		await settle()
		var c9c := scanner("Archives", app.root_content)
		check(c9c.coupes.is_empty(), "Archives : aucun texte coupé %s" % str(c9c.coupes.slice(0, 8)))
	# Constat 10 : fiche joueur › progression et Tactique › Entraînement.
	app.management_ui.erase("competition_page")
	app.management_ui.erase("progression")
	app.management_ui.immersive_player_tab = 4
	await navigue("Effectif")
	if not effectif.is_empty():
		var jeune: Dictionary = effectif[0]
		for p: Dictionary in effectif:
			if p.get("attributesV2") is Dictionary and int(p.get("age", 99)) < int(jeune.get("age", 99)) and int(p.get("age", 0)) >= 21: jeune = p
		app.navigation_controller.open_entity({"kind": "player", "id": jeune.get("id")})
		await settle()
		var c10a := scanner("Progression", app.root_content)
		check(c10a.coupes.is_empty(), "Fiche › progression : aucun texte coupé %s" % str(c10a.coupes.slice(0, 8)))
	await navigue("Composition")
	var onglet := app.find_child("TacticsTab4", true, false) as Button
	if onglet != null:
		onglet.pressed.emit()
		await settle()
		var plaques: Array = app.root_content.find_children("TacticsTabFormePlaque*", "Control", true, false)
		var chevauchent: Array[String] = []
		for i in plaques.size():
			for j in range(i + 1, plaques.size()):
				if (plaques[i] as Control).get_global_rect().intersects((plaques[j] as Control).get_global_rect()): chevauchent.append("%s/%s" % [plaques[i].name, plaques[j].name])
		check(chevauchent.is_empty(), "Tactique › Entraînement : deux plaques de noms ne se chevauchent pas %s" % str(chevauchent))
		# L'icône ⓘ d'un joueur ne se pose ni sur la plaque ni sur le nom d'un autre joueur.
		var sur_voisin: Array[String] = []
		var noms: Array = app.root_content.find_children("TacticsTabFormeNom*", "Button", true, false)
		for nom_bouton: Button in noms:
			var num := str(nom_bouton.name).trim_prefix("TacticsTabFormeNom")
			for icone: Node in nom_bouton.find_children("CarteJoueurInfo_*", "Control", false, false):
				var zone := (icone as Control).get_global_rect()
				for autre: Node in plaques + app.root_content.find_children("TacticsTabFormeCond*", "Control", true, false):
					if str(autre.name).trim_prefix("TacticsTabFormePlaque").trim_prefix("TacticsTabFormeCond") != num and zone.intersects((autre as Control).get_global_rect()): sur_voisin.append("%s sur %s" % [icone.name, autre.name])
		check(not noms.is_empty() and sur_voisin.is_empty(), "Tactique › Entraînement : l'icône ⓘ ne se pose pas sur le nom d'un voisin (%d noms) %s" % [noms.size(), str(sur_voisin)])
		var c10b := scanner("Tactique Entraînement", app.root_content)
		check(c10b.coupes.is_empty(), "Tactique › Entraînement : aucun texte coupé %s" % str(c10b.coupes.slice(0, 8)))
	for m in mesures: print(m)
	print("TEXTES COUPES LOT2 : %d vérifications, %d échecs" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
