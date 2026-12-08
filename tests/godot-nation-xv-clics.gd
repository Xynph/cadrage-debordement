extends SceneTree
## Sélectionneur seul de la France, « Le staff complète » : de vrais clics sur les 15 maillots de « Mon XV ». Chacun
## ouvre la fiche du joueur dans Sélections, y compris ceux qui figurent aussi dans l'effectif du club (écran Effectif
## interdit à ce rôle), et le retour nomme l'écran où il ramène. Même cas sur la Feuille de match (Maj+Entrée).

const Parcours = preload("helpers/contextual_flow.gd")

var app: Control
var controles := 0
var echecs := 0

func _initialize() -> void:
	call_deferred("run")

func verifier(condition: bool, message: String) -> void:
	controles += 1
	if condition: return
	echecs += 1
	printerr(message)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var limite := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	await tester()
	print("NATION_XV_CLICS %d controles, %d echec" % [controles, echecs])
	app.closing = true
	app.bridge.stop()
	quit(1 if echecs else 0)

func noeud(nom: String) -> Control:
	var n := app.find_child(nom, true, false) as Control
	return n if n != null and not n.is_queued_for_deletion() and n.is_visible_in_tree() else null

func calme() -> void:
	for i in 8: await process_frame
	var limite := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	for i in 8: await process_frame

func ouvrir_nation() -> bool:
	app.navigation_controller.open_entity({"kind": "nation", "id": "FRA"})
	var limite := Time.get_ticks_msec() + 60000
	while (app.waiting or noeud("NationMaillot_1") == null) and Time.get_ticks_msec() < limite: await process_frame
	await calme()
	return noeud("NationMaillot_1") != null

func clic(c: Control) -> void:
	var point := c.get_global_transform_with_canvas() * (c.size / 2.0)
	var bouge := InputEventMouseMotion.new()
	bouge.position = point
	bouge.global_position = point
	root.push_input(bouge, true)
	await process_frame
	for appui in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appui
		e.position = point
		e.global_position = point
		root.push_input(e, true)
		await process_frame
	await calme()

func fiche_ouverte(id: String) -> bool:
	var cible: Variant = app.management_ui.get("fiche_joueur")
	var page := noeud("ImmersivePlayerFull")
	return app.route == "Sélections" and cible is Dictionary and str(cible.get("id", "")) == id and str(cible.get("source", "")) == "selection" and page != null and str(page.get_meta("player_id", "")) == id

func texte_retour() -> String:
	var bouton := noeud("PlayerBackToSquad") as Button
	return "<absent>" if bouton == null else bouton.text

func tester() -> void:
	if not await Parcours.command_wait(app, self, verifier, "new_career", {"mode": "world-champ", "club": 102, "nationalRole": "nation", "nation": "FRA"}): return
	if not await Parcours.command_wait(app, self, verifier, "national_set_feuille_mode", {"mode": "vides"}): return
	await calme()
	if not await ouvrir_nation():
		verifier(false, "Fiche de la France ouverte")
		return
	var ids: Array[String] = []
	for numero in range(1, 16):
		var maillot := noeud("NationMaillot_%d" % numero)
		var liens := maillot.find_children("NationXVJoueur_*", "Button", true, false) if maillot != null else []
		ids.append("" if liens.is_empty() else str(liens[0].get_meta("entity_id", "")))
	verifier(ids.count("") == 0, "Les 15 maillots sont cliquables (%d sans lien)" % ids.count(""))
	var du_club := ids.filter(func(id: String): return Array(app.model.get("squad", [])).any(func(p: Variant): return p is Dictionary and str(p.get("id", "")) == id))
	verifier(du_club.size() >= 2, "Cas couvert : des joueurs du XV sont aussi dans l'effectif du club (%s)" % str(du_club))
	for numero in range(1, 16):
		var id := ids[numero - 1]
		if id.is_empty(): continue
		if not await ouvrir_nation():
			verifier(false, "Retour sur la fiche de la France avant le n° %d" % numero)
			return
		var lien := noeud("NationXVJoueur_" + id.validate_node_name())
		verifier(lien != null, "N° %d : maillot présent" % numero)
		if lien == null: continue
		await clic(lien)
		verifier(fiche_ouverte(id), "N° %d (%s) : un clic ouvre sa fiche (%s)" % [numero, id, app.route])
		if numero == 1:
			verifier(texte_retour() == "← Retour à la sélection", "Retour nommé depuis la fiche de la nation (%s)" % texte_retour())
			var retour := noeud("PlayerBackToSquad")
			if retour != null: await clic(retour)
			verifier(noeud("NationMaillot_1") != null, "Le retour ramène à la fiche de la nation")
		else:
			app.set_meta("immersive08_full_player", false)
			app.management_ui.erase("fiche_joueur")
	# Feuille de match : même cas, un joueur aussi dans l'effectif du club.
	if du_club.is_empty(): return
	app.set_meta("immersive08_full_player", false)
	app.management_ui.erase("fiche_joueur")
	var id := str(du_club[0])
	var place := ids.find(id) + 1
	# Posé à sa place sur la feuille (en « Le staff complète », elle reste vide jusqu'au match).
	var xv: Array = []
	var banc: Array = []
	for i in 15: xv.append(id if i == place - 1 else null)
	for i in 8: banc.append(null)
	if not await Parcours.command_wait(app, self, verifier, "national_set_sheet", {"lineup": xv, "reserves": banc}): return
	app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "sheet"})
	await calme()
	var case_xv := noeud("LineupSlot%02d" % place) as Button
	verifier(case_xv != null, "Feuille de match ouverte")
	if case_xv == null: return
	case_xv.grab_focus()
	await process_frame
	for appui in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ENTER
		e.shift_pressed = true
		e.pressed = appui
		root.push_input(e, true)
		await process_frame
	await calme()
	verifier(fiche_ouverte(id), "Feuille de match, n° %d (%s) : sa fiche s'ouvre (%s)" % [place, id, app.route])
	verifier(texte_retour() == "← Retour à la feuille de match", "Retour nommé depuis la feuille (%s)" % texte_retour())
