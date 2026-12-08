extends SceneTree
## Sélections › Compétitions › Rencontres (liste compacte, choix de Léo du 03/12/2026) : regroupement par journée et par
## tour, vainqueur et « (t.a.b.) », match à venir, nos matchs, filtres, clic vers la petite fenêtre du match, ouverture
## sans ligne coupée en haut de la liste. Carrière Monde (sélectionneur de la France) ; édition fictive injectée.

const Charte = preload("res://ui/charte.gd")

var app: Control
var checks := 0
var failures: Array[String] = []
var viewport_size: Vector2i
var output := OS.get_environment("QA_OUTPUT")
var evidence: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)
	return condition

func settle() -> void:
	await create_timer(0.2).timeout
	for index in 6:
		await process_frame

func ready_for_input() -> bool:
	var deadline := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline:
		await process_frame
	await settle()
	return check(not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok,
		"Réponse du moteur : " + str(app.last_command) + " " + str(app.last_error))

func click(id: String) -> bool:
	var button := app.find_child(id, true, false) as Button
	if not check(button != null and button.is_visible_in_tree() and not button.disabled, "Bouton utilisable : " + id):
		return false
	var ancestor := button.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(button)
		ancestor = ancestor.get_parent()
	await settle()
	var point := button.get_global_rect().get_center()
	if not check(root.get_visible_rect().has_point(point), "Bouton dans la fenêtre : " + id):
		return false
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await settle()
	return true

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(output.path_join(name + ".png")) == OK, "Capture enregistrée : " + name)
	evidence.append({"image":name, "route":app.route})

func run() -> void:
	var dimensions := OS.get_environment("QA_RESOLUTION").split("x")
	viewport_size = Vector2i(int(dimensions[0]), int(dimensions[1]))
	root.mode = Window.MODE_WINDOWED
	root.size = viewport_size
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await settle()
	root.size = viewport_size
	if await ready_for_input():
		app._command("new_career", {"mode":"world-champ", "nationalRole":"nation", "nation":"FRA"})
		if await ready_for_input(): await scenario()
	var file := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"display":DisplayServer.get_name(), "checks":checks, "failures":failures, "captures":evidence}, "  "))
		file.close()
	print("SÉLECTIONS RENCONTRES : ", checks, " contrôles ; ", failures.size(), " échecs")
	await app._close(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- édition fictive

## [id, date, domicile, extérieur, phase, poule, journée, score domicile, score extérieur] ; score null = à jouer.
const MATCHS := [
	["a1", "2027-09-04", "FRA", "ITA", "pool", "A", 1, 35, 10], ["a2", "2027-09-04", "ENG", "JPN", "pool", "A", 1, 30, 12],
	["b1", "2027-09-05", "NZL", "SCO", "pool", "B", 1, 40, 15], ["b2", "2027-09-05", "IRE", "ARG", "pool", "B", 1, 20, 20],
	["c1", "2027-09-06", "RSA", "FIJ", "pool", "C", 1, 38, 14], ["c2", "2027-09-06", "AUS", "WAL", "pool", "C", 1, 22, 26],
	["a3", "2027-09-11", "FRA", "JPN", "pool", "A", 2, 41, 7], ["a4", "2027-09-11", "ENG", "ITA", "pool", "A", 2, 28, 14],
	["b3", "2027-09-12", "NZL", "ARG", "pool", "B", 2, 33, 20], ["b4", "2027-09-12", "IRE", "SCO", "pool", "B", 2, 25, 18],
	["c3", "2027-09-13", "RSA", "WAL", "pool", "C", 2, 30, 13], ["c4", "2027-09-13", "AUS", "FIJ", "pool", "C", 2, 27, 24],
	["a5", "2027-09-18", "FRA", "ENG", "pool", "A", 3, 22, 25], ["a6", "2027-09-18", "ITA", "JPN", "pool", "A", 3, 20, 17],
	["b5", "2027-09-19", "NZL", "IRE", "pool", "B", 3, 30, 24], ["b6", "2027-09-19", "ARG", "SCO", "pool", "B", 3, 19, 16],
	["c5", "2027-09-20", "RSA", "AUS", "pool", "C", 3, 31, 20], ["c6", "2027-09-20", "WAL", "FIJ", "pool", "C", 3, 20, 23],
	["qf-1", "2027-10-09", "ENG", "ARG", "quarter-final", null, null, 27, 20], ["qf-2", "2027-10-09", "NZL", "FRA", "quarter-final", null, null, 18, 21],
	["qf-3", "2027-10-10", "RSA", "IRE", "quarter-final", null, null, 26, 23], ["qf-4", "2027-10-10", "WAL", "AUS", "quarter-final", null, null, 15, 22],
	["sf-1", "2027-10-16", "RSA", "NZL", "semi-final", null, null, 30, 30], ["sf-2", "2027-10-17", "FRA", "AUS", "semi-final", null, null, null, null],
	["bronze-final", "2027-10-23", "RSA", null, "bronze-final", null, null, null, null], ["final", "2027-10-30", "NZL", null, "final", null, null, null, null],
]
const EDITION := "qa-coupe-2027"

func edition() -> Dictionary:
	var fixtures: Array = []
	for m: Array in MATCHS:
		var f := {"id":"qa-" + str(m[0]), "date":m[1], "homeId":m[2], "awayId":m[3], "phase":m[4], "pool":m[5], "round":m[6],
			"kickoffLocal":"21:00", "venue":"Stade de recette", "neutralVenue":true, "result":null}
		if m[7] != null:
			var h: int = m[7]
			var a: int = m[8]
			f.result = {"home":h, "away":a, "homeTries":int(h / 7.0), "awayTries":int(a / 7.0)}
			if h != a: f.result.winnerId = m[2] if h > a else m[3]
		fixtures.append(f)
	# Demi-finale nulle départagée aux tirs au but par la Nouvelle-Zélande (à l'extérieur).
	fixtures[22].result.winnerId = "NZL"
	fixtures[22].result.decidedBy = "kicking-competition"
	return {"id":EDITION, "name":"Coupe de recette 2027", "year":2027, "fixtures":fixtures, "tables":[
		{"pool":"A", "rows":[{"teamId":"ENG","rank":1,"played":3,"points":14}, {"teamId":"FRA","rank":2,"played":3,"points":11}]},
		{"pool":"B", "rows":[{"teamId":"NZL","rank":1,"played":3,"points":14}]},
		{"pool":"C", "rows":[{"teamId":"RSA","rank":1,"played":3,"points":14}]}]}

func rangees() -> Array:
	return app.find_children("InternationalFixture_*", "Button", true, false)

func rangee(id: String) -> Button:
	for b: Button in rangees():
		if str(b.get_meta("fixture_id", "")) == "qa-" + id: return b
	return null

func textes(node: Node) -> String:
	if node == null: return ""
	return " | ".join(node.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))

func noms_de(b: Button) -> Array:
	return b.find_children("Nom", "Label", true, false) if b != null else []

# ---------------------------------------------------------------- scénario

func scenario() -> void:
	var international: Dictionary = app.model.international
	international.editions = [edition()]
	international.currentManagedFixture = null
	international.nextManagedFixture = null
	app.management_ui.international_section = "editions"
	app.management_ui.international_editions = {"year":2027, "edition":EDITION, "mode":1}
	# Lien ciblé : le menu rouvre la vue générale, ce test veut les éditions posées.
	app._navigate("Sélections")
	await settle()
	await settle()
	var mode := app.find_child("InternationalEditionMode", true, false) as OptionButton
	check(mode != null and mode.get_item_text(mode.selected) == "Rencontres", "La vue Rencontres est ouverte, sélecteur gardé")
	var defile := app.find_child("InternationalFixtureScroll", true, false) as ScrollContainer
	var corps := app.find_child("InternationalFixtureRows", true, false) as Control
	if not check(defile != null and corps != null, "Liste des rencontres défilante"): return
	verifier_ouverture(defile, corps)
	await capture("rencontres-final-" + str(viewport_size.x))
	verifier_groupes(corps)
	verifier_vainqueurs()
	verifier_a_venir_et_nous()
	await verifier_fenetre()
	await verifier_filtres()

## Ouverture : la liste part sur le groupe du prochain match (demi-finales) et son haut tombe sur le haut d'une ligne
## ou d'un bandeau, jamais au milieu d'une ligne.
func verifier_ouverture(defile: ScrollContainer, corps: Control) -> void:
	var haut := defile.scroll_vertical
	var bord := -1.0
	for enfant: Node in corps.get_children():
		if enfant is Control and (enfant as Control).visible and absf((enfant as Control).position.y - haut) <= 1.0:
			bord = (enfant as Control).position.y
	if corps.size.y > defile.size.y + 1.0:
		check(haut > 0, "La liste s'ouvre déroulée vers le prochain match (défilement %d)" % haut)
	check(bord >= 0.0, "Aucune ligne coupée en haut de la liste à l'ouverture (défilement %d)" % haut)
	var bandeau := corps.find_child("InternationalFixtureGroup_TDEMI-FINALES", false, false) as Control
	var vue := defile.get_global_rect().grow(1.0)
	check(bandeau != null and vue.encloses(bandeau.get_global_rect()), "Le bandeau des demi-finales est visible en entier")
	var prochaine := rangee("sf-2")
	check(prochaine != null and vue.encloses(prochaine.get_global_rect()), "Le prochain match est visible en entier à l'ouverture")

## Regroupement : une bande par journée de poule puis par tour, chaque bande suivie de ses rencontres et de leur nombre.
func verifier_groupes(corps: Control) -> void:
	var attendus := {"J1":["a1","a2","b1","b2","c1","c2"], "J2":["a3","a4","b3","b4","c3","c4"], "J3":["a5","a6","b5","b6","c5","c6"],
		"TQUARTS DE FINALE":["qf-1","qf-2","qf-3","qf-4"], "TDEMI-FINALES":["sf-1","sf-2"], "TFINALES":["bronze-final","final"]}
	var ordre: Array = []
	var contenu := {}
	var courant := ""
	for enfant: Node in corps.get_children():
		if enfant.name.begins_with("InternationalFixtureGroup_"):
			courant = enfant.name.trim_prefix("InternationalFixtureGroup_")
			ordre.append(courant)
			contenu[courant] = []
			var labels: Array = enfant.find_children("*", "Label", true, false)
			check(labels.size() >= 2 and labels[1].text == str((attendus.get(courant, []) as Array).size()),
				"Bande %s : nombre de rencontres affiché" % courant)
		elif enfant is Button and not courant.is_empty():
			contenu[courant].append(str(enfant.get_meta("fixture_id", "")).trim_prefix("qa-"))
	check(ordre == attendus.keys(), "Bandes dans l'ordre : journées puis tours (%s)" % ", ".join(ordre))
	for cle: String in attendus:
		var obtenu: Array = contenu.get(cle, [])
		var voulu: Array = attendus[cle]
		check(obtenu.size() == voulu.size() and voulu.all(func(id: String) -> bool: return obtenu.has(id)), "Bande %s : ses rencontres" % cle)
	check(rangees().size() == MATCHS.size(), "Toutes les rencontres listées (%d)" % rangees().size())

## Vainqueur en crème, perdant estompé ; « (t.a.b.) » une seule fois, accolé au vainqueur de la demi-finale nulle.
func verifier_vainqueurs() -> void:
	var tab: Array = app.find_children("InternationalFixtureTab", "Label", true, false)
	check(tab.size() == 1 and tab[0].text == "(t.a.b.)", "Une seule mention (t.a.b.)")
	var demie := rangee("sf-1")
	if not check(demie != null and tab.size() == 1 and demie.is_ancestor_of(tab[0]), "La mention est sur la demi-finale départagée"): return
	var cote_tab: Node = tab[0].get_parent()
	var nom_tab := cote_tab.find_child("Nom", false, false) as Label
	check(nom_tab != null and nom_tab.get_theme_color("font_color") == Charte.IVOIRE, "(t.a.b.) accolé au nom du vainqueur, en crème")
	check(tab[0].get_theme_color("font_color") == Charte.GAIN, "(t.a.b.) en vert")
	var noms := noms_de(demie)
	check(noms.size() == 2 and noms[0] != nom_tab and noms[0].get_theme_color("font_color") == Charte.IVOIRE_3, "Le perdant aux tirs au but est estompé")
	var simple := noms_de(rangee("a5"))
	check(simple.size() == 2 and simple[0].get_theme_color("font_color") == Charte.IVOIRE_3 and simple[1].get_theme_color("font_color") == Charte.IVOIRE,
		"Victoire de l'extérieur : vainqueur en crème, perdant estompé")
	var nul := noms_de(rangee("b2"))
	check(nul.size() == 2 and nul[0].get_theme_color("font_color") == nul[1].get_theme_color("font_color"), "Match nul : aucun vainqueur mis en avant")
	check(textes(rangee("sf-1").find_child("Score", true, false)).contains("30"), "Score de la demi-finale affiché")

## Match à venir : l'heure à la place du score ; nos matchs : marqués et résultat V / D / À jouer.
func verifier_a_venir_et_nous() -> void:
	var prochaine := rangee("sf-2")
	check(prochaine != null and not bool(prochaine.get_meta("joue", true)) and textes(prochaine.find_child("Score", true, false)) == "21:00",
		"Match à venir : l'heure du coup d'envoi")
	var nous: Array = rangees().filter(func(b: Button) -> bool: return bool(b.get_meta("nous", false)))
	var ids: Array = nous.map(func(b: Button) -> String: return str(b.get_meta("fixture_id", "")).trim_prefix("qa-"))
	ids.sort()
	check(ids == ["a1", "a3", "a5", "qf-2", "sf-2"], "Nos matchs marqués (%s)" % ", ".join(ids))
	check(textes(rangee("a1")).contains("V") and textes(rangee("a5")).contains("D") and textes(prochaine).contains("À jouer"),
		"Nos résultats : victoire, défaite, à jouer")
	check(not bool(rangee("b1").get_meta("nous", true)), "Un match des autres n'est pas marqué")

## Clic sur une ligne : la petite fenêtre du match, phase en français et « (t.a.b.) » au vainqueur.
func verifier_fenetre() -> void:
	var demie := rangee("sf-1")
	if not check(demie != null, "Demi-finale listée") or not await click(demie.name): return
	var fenetre := app.find_child("AgendaFenetre", true, false)
	if not check(fenetre != null, "Le clic ouvre la petite fenêtre du match"): return
	var texte := textes(fenetre)
	# La fenêtre écrit la phase en capitales.
	check(texte.to_upper().contains("DEMI-FINALE") and not texte.to_lower().contains("semi-final"),"Phase en français dans la fenêtre : " + texte.left(200))
	check(texte.contains("(t.a.b.)"), "La fenêtre garde « (t.a.b.) » au vainqueur")
	await capture("rencontres-final-fenetre-" + str(viewport_size.x))
	fenetre.get_parent().remove_child(fenetre)
	fenetre.queue_free()
	await settle()
	var ClubViews = load("res://ui/club_views.gd")
	var francais := {"round-of-16":"Huitième de finale", "quarter-final":"Quart de finale", "semi-final":"Demi-finale",
		"bronze-final":"Petite finale", "final":"Finale"}
	for cle: String in francais:
		var nom: String = ClubViews.phase_name(cle)
		check(nom == francais[cle], "Phase %s en français dans l'Agenda : %s" % [cle, nom])

## Filtres : chaque pastille réduit la liste à sa part, « Toutes » la rend entière.
func verifier_filtres() -> void:
	var attendus := {"nous":5, "poules":18, "finales":8, "avenir":3, "tous":MATCHS.size()}
	for cle: String in attendus:
		if not await click("Filtre_rencontres_" + cle): return
		check(rangees().size() == attendus[cle], "Filtre %s : %d rencontres (obtenu %d)" % [cle, attendus[cle], rangees().size()])
		if cle == "nous":
			check(rangees().all(func(b: Button) -> bool: return bool(b.get_meta("nous", false))), "Filtre nous : seulement nos matchs")
			await capture("rencontres-final-nous-" + str(viewport_size.x))
		if cle == "avenir":
			check(rangees().all(func(b: Button) -> bool: return not bool(b.get_meta("joue", true))), "Filtre à jouer : seulement des matchs à venir")
