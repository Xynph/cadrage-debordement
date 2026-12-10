extends SceneTree
## Sept gênes d'affichage de gestion (nuit du 10/12), vrai jeu. Imprime NUIT10_GESTION {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_NUIT10_CAPTURES")
var taille := OS.get_environment("CD_NUIT10_TAILLE")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 10) -> void:
	for frame in frames: await process_frame
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	for frame in frames: await process_frame

func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

func capture(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(captures)
	if is_instance_valid(app.coach): app.coach.close()
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures.path_join("%s-%s.png" % [nom, taille.get_slice("x", 0)]))

## Largeur réelle du texte d'une étiquette contre la place qu'elle a (une ligne).
func entier(l: Label) -> bool:
	return l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x <= l.size.x + 1.5

func run() -> void:
	root.size = Vector2i(int(taille.get_slice("x", 0)), int(taille.get_slice("x", 1)))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		app.coach.profile.data.enabled = false
		app.coach.close()
	await bilan_recrue()
	await club_a_cote_de_l_agent()
	await phases_arretees()
	selections()
	await adversaire_entrainement()
	await noms_mc()
	await suivi_des_jeunes()
	print("NUIT10_GESTION ", JSON.stringify({"checks": checks, "failures": failures}))
	root.remove_child(app)
	app.free()
	quit(0 if failures.is_empty() else 1)

# 1
func bilan_recrue() -> void:
	var affaire := T.affaire(app, OS.get_environment("CD_NUIT10_AFFAIRE"))
	check(not affaire.is_empty(), "1 · dossier signé présent")
	if affaire.is_empty(): return
	T.ouvrir_affaire(app, affaire, {"kind": "affaires"})
	await settle()
	var recap := noeud("Transfert_accord_recap")
	var bouton := noeud("Transfert_bilan_ouvrir")
	check(recap != null and bouton != null and bool(recap.get_meta("libre", false)), "1 · accord conclu d'un joueur libre")
	if recap == null or bouton == null: return
	check(not recap.get_global_rect().intersects(bouton.get_global_rect()), "1 · le bouton du bilan chevauche le récapitulatif")
	for autre: String in ["Transfert_accord_retour", "Transfert_accord_fiche", "Transfert_accord_recrutement"]:
		var c := noeud(autre)
		check(c != null and not c.get_global_rect().intersects(bouton.get_global_rect()), "1 · bouton du bilan à côté de " + autre)
	await capture("1-accord-libre")

# 2
func club_a_cote_de_l_agent() -> void:
	var cadre := Control.new()
	cadre.name = "Nuit10Cadre"
	app.root_content.add_child(cadre)
	var fond := ColorRect.new()
	fond.color = Color("101616")
	cadre.add_child(fond)
	var D: Script = load("res://ui/immersive08/primitives.gd")
	D.place(fond, Rect2(0, 0, 1500, 150))
	var joueur := {"nom": "Ilan Bourdon", "poste": "Troisième ligne", "age": 24}
	load("res://ui/immersive08/discussion_contrat.gd").entete(app, cadre, fond, 1500, joueur, "nuit10", {"libre": false, "id": -5, "nom": "Toulouse Capitole XV"},
		{"fiche": {}, "visage": {}, "nom": "Guillaume Belmont", "reaction": "agace"})
	for i in 6: await process_frame
	var lien := cadre.find_child("Transfert_commun_club", true, false) as Button
	var agent := cadre.find_child("Transfert_contrat_agent", true, false) as Control
	check(lien != null and agent != null, "2 · club et agent dans l'en-tête")
	if lien != null and agent != null:
		var r := lien.get_global_rect()
		check(r.end.x <= agent.get_global_rect().position.x, "2 · le nom du club passe sous le portrait de l'agent (%s / %s)" % [r, agent.get_global_rect()])
		check(lien.text == "Toulouse Capitole XV" and fond.get_global_rect().grow(1).encloses(r), "2 · nom du club entier dans l'en-tête")
	await capture("2-contrat-entete")
	cadre.queue_free()
	await process_frame

# 3
func phases_arretees() -> void:
	var K: Script = load("res://ui/immersive08/tactics_combinaisons.gd")
	app._clear_dialogs()
	app._navigate("Composition")
	await settle()
	load("res://ui/immersive08/tactics_onglets.gd").choisir_onglet(app, 2)
	await settle()
	for phase: Array in [["lineout", "attaque"], ["lineout", "defense"], ["scrum", "defense"], ["penalty", "defense"], ["kickoff", "attaque"], ["kickoff", "defense"]]:
		K.choisir_phase(app, phase[0])
		await settle(4)
		K.choisir_scenario(app, phase[1])
		await settle(4)
		var ligne := noeud("CombiLigneB0")
		check(ligne != null, "3 · combinaisons %s %s" % phase)
		if ligne == null: continue
		var vus := 0
		var fautes: Array[String] = []
		var effets: Array[Label] = []
		var titre: Label
		for l: Label in ligne.find_children("*", "Label", true, false):
			if l.text.left(1) in ["▲", "▼", "="]:
				vus += 1
				effets.append(l)
				if l.text.ends_with(".") or not entier(l): fautes.append(l.text)
			elif titre == null and l.text == l.text.to_upper() and l.text.length() > 2: titre = l
		check(vus > 0 and fautes.is_empty(), "3 · effets en mots entiers %s %s : %s" % [phase[0], phase[1], ", ".join(fautes)])
		for l: Label in effets:
			check(ligne.get_global_rect().encloses(l.get_global_rect()) and (titre == null or not titre.get_global_rect().intersects(l.get_global_rect())), "3 · effet à côté du nom · " + l.text)
		for pastille: Control in ligne.find_children("CombiResume0_*", "Control", true, false):
			if pastille is Label: continue
			for l: Label in effets: check(not pastille.get_global_rect().intersects(l.get_global_rect()), "3 · effet sur une pastille de choix %s %s · %s" % [phase[0], phase[1], l.text])
		# Le nom de chaque combinaison tient en entier à côté des effets en toutes lettres.
		var i := 0
		while noeud("CombiLigneB%d" % i) != null:
			for l: Label in noeud("CombiLigneB%d" % i).find_children("*", "Label", true, false):
				if l.text.length() > 2 and l.text == l.text.to_upper() and not l.text.left(1) in ["▲", "▼", "="]:
					var tient := entier(l) if l.autowrap_mode == TextServer.AUTOWRAP_OFF else l.get_line_count() == l.get_visible_line_count()
					check(tient, "3 · nom coupé %s %s : %s (%d px pour %d)" % [phase[0], phase[1], l.text, int(l.size.x), int(l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)])
					break
			i += 1
		if phase[0] == "scrum": await capture("3-melee-defense")
		if phase[0] == "lineout" and phase[1] == "attaque": await capture("3-phases")

# 4
func selections() -> void:
	var I: Script = load("res://ui/player_identity.gd")
	for cas: Array in [[0, "0 sélection XV"], [1, "1 sélection XV"], [2, "2 sélections XV"]]:
		var parts: Array = I.identity_parts({"seniorCaps": cas[0]})
		check(parts.size() == 1 and str(parts[0].text) == cas[1], "4 · %s attendu : %s" % [cas[1], str(parts)])

# 5
func adversaire_entrainement() -> void:
	app.Immersive.open_training(app)
	await settle()
	var vue := noeud("TrainingCalendar")
	check(vue != null, "5 · calendrier d'entraînement")
	if vue == null: return
	await capture("5-entrainement")
	var rang := 0
	for nom: String in ["Trentwood Archers", "Hawthorn College XV", "Saint-Vincent Bordebasse Rugby"]:
		rang += 1
		var id := "nuit10-%d" % rang
		var fixtures: Array = app.model.calendarPlanning.get("fixtures", [])
		fixtures.append({"id": id, "away": {"name": nom}})
		app.model.calendarPlanning["fixtures"] = fixtures
		# Même largeur qu'une colonne de jour du calendrier.
		vue._match(vue, Rect2((rang - 1) * 300, 0, vue.L_JOUR, 330), {"fixtureId": id, "domicile": true}, id)
		await process_frame
		var case_match := vue.find_child("TrainingMatch_" + id, false, false) as Control
		var trouve := false
		for l: Label in case_match.find_children("*", "Label", true, false):
			if l.text.replace("\n", " ") != nom.to_upper(): continue
			trouve = true
			# Une ligne : le texte tient en largeur ; sinon deux lignes coupées aux mots, entières.
			var tient := false
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF: tient = entier(l)
			else: tient = load("res://ui/immersive08/primitives.gd").title_lines(l.get_theme_font("font"), l.text, l.get_theme_font_size("font_size"), l.size.x) <= 2 and l.get_line_count() <= 2
			check(tient, "5 · adversaire coupé : " + nom)
		check(trouve, "5 · adversaire écrit : " + nom)
	await capture("5-adversaires-longs")

# 6
func noms_mc() -> void:
	var Kit: Script = load("res://ui/immersive08/tactics_kit.gd")
	for cas: Array in [["Angus MCCULLOCH", false, "Angus McCulloch"], ["Angus Mcculloch", true, "A. McCulloch"], ["Ewan MCKAY-MCRAE", false, "Ewan McKay-McRae"],
			["Paul DUPONT", false, "Paul Dupont"], ["Léo Machenaud", true, "L. Machenaud"], ["Tom O'BRIEN", false, "Tom O'Brien"], ["Ana MC", false, "Ana Mc"]]:
		check(Kit.casse(cas[0], cas[1]) == cas[2], "6 · %s → %s (obtenu %s)" % [cas[0], cas[2], Kit.casse(cas[0], cas[1])])
	app._navigate("Composition")
	await settle()
	load("res://ui/immersive08/tactics_onglets.gd").choisir_onglet(app, 0)
	await settle()
	await capture("6-composition")
	if not captures.is_empty():
		app.navigation_controller.open_entity({"kind": "player", "id": str(app.model.squad[0].id), "section": ""})
		await settle()
		await capture("4-fiche-joueur")

# 7
func suivi_des_jeunes() -> void:
	app._navigate("Suivi des jeunes")
	await settle()
	var page := noeud("CarnetAcademyFollowUp")
	check(page != null, "7 · Suivi des jeunes affiché")
	if page == null: return
	var titres := 0
	for l: Label in page.find_children("*", "Label", true, false):
		if not l.text in ["Centre de formation", "Les Juniors", "Les Espoirs"]: continue
		var rangee := l.get_parent().get_parent()
		if not rangee is HBoxContainer: continue
		titres += 1
		var numeros: Array = []
		for n: Label in rangee.find_children("*", "Label", true, false):
			if n.is_visible_in_tree() and n.text.is_valid_int(): numeros.append(n.text)
		check(numeros.is_empty(), "7 · numéro de maquette devant « %s » : %s" % [l.text, str(numeros)])
	check(titres == 2, "7 · deux titres trouvés (%d)" % titres)
	await capture("7-suivi-des-jeunes")
