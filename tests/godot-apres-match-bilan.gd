extends SceneTree
## Après-match « Bilan en chiffres » dans le vrai jeu (Godot réel + worker réel, carrière Monde ; choix de Léo du
## 08/12/2026 : C avec le grand bandeau du score de B). Premier match joué (fin confiée à l'adjoint), puis, avec de
## vraies entrées (souris et clavier poussés dans la fenêtre, jamais `pressed.emit()`) :
## - grand bandeau : score du moteur ; barres : une par statistique du moteur, valeurs identiques, faiblesse recalculée ;
##   leviers posés ; 3 meilleurs et 3 moins bons recalculés depuis les notes ; une marche par marque ; classement ▲▼ ;
## - clic sur un levier → son écran (résultat pas validé), clic sur Continuer → retour ; clic « Les N notes » → détail
##   avec toutes les notes, clic Retour ; page sans défilement et rien hors de l'écran en 2560, 1920 et 1280 (leviers en
##   puces à 1280) ; Espace valide le résultat.
## CD_APRES_MATCH_BILAN_CAPTURES=<dossier> (rendu fenêtré) : final-1920.png, puis final-<largeur>x<hauteur>.png.
const Flow = preload("helpers/contextual_flow.gd")
const ApresMatch = preload("res://ui/contextual/apres_match.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_APRES_MATCH_BILAN_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 5) -> void:
	for frame in frames: await process_frame

func apres() -> Control:
	var director: Node = app.contextual_director
	if not director.active() or director.kind != "live": return null
	var vue: Variant = director.view.get("apres_match")
	return vue if vue is Control and is_instance_valid(vue) and (vue as Control).is_visible_in_tree() else null

## Attend l'après-match en passant les causeries comme un joueur (au plus `limite_ms`).
func attendre_apres(limite_ms := 240000) -> Control:
	var limite := Time.get_ticks_msec() + limite_ms
	while Time.get_ticks_msec() < limite:
		if apres() != null: return apres()
		var causerie: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if not app.waiting and causerie is Dictionary:
			app._command("match_talk_continue", {"key": causerie.key, "phase": causerie.phase, "skip": true})
		await settle(10)
	return null

## Vrai clic gauche au centre de `cible` (mouvement, appui, relâche poussés dans la fenêtre).
func cliquer(cible: Control) -> void:
	var point := cible.get_global_transform_with_canvas() * (cible.size * .5)
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	await settle()

func touche(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)
	await settle()

func attendre(predicat: Callable, limite_ms := 60000) -> bool:
	var limite := Time.get_ticks_msec() + limite_ms
	while not predicat.call() and Time.get_ticks_msec() < limite: await process_frame
	return bool(predicat.call())

## Page sans défilement et rien hors de l'écran (même règle que tests/godot-apres-match.gd).
func hors_ecran(ecran: Control, taille: Vector2i, marge: float) -> Array[String]:
	var defauts: Array[String] = []
	var vue := Rect2(Vector2.ZERO, Vector2(taille.x, taille.y - marge)).grow(1.0)
	for n: Node in ecran.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree(): continue
		if c is ScrollContainer and not bool(ecran.get("detail")): defauts.append("défilement : " + str(ecran.get_path_to(c)))
		if not (c is BaseButton or c is Label or c is PanelContainer): continue
		var r := c.get_global_rect()
		if r.size.x < 1.0 or r.size.y < 1.0: continue
		if not vue.encloses(r): defauts.append("%s hors de l'écran %s" % [ecran.get_path_to(c), str(r)])
	return defauts

func taille_ecran(t: Vector2i) -> void:
	if not captures.is_empty() and DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_WINDOWED
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(t)
	root.size = t
	await settle(24)

func capture(nom: String, t: Vector2i) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(captures)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and image.get_size() == t, "Capture %s : %s (réel %s)" % [nom, str(t), str(image.get_size()) if image != null else "aucune"])
	if image != null: check(image.save_png(captures.path_join(nom + ".png")) == OK, "Capture enregistrée : " + nom)

## Contrôles de données à la taille courante : tout ce qui est montré vient du moteur.
func verifier_donnees(ecran: Control) -> void:
	var live: Dictionary = app.model.get("live", {})
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	var score: Array = live.get("score", [0, 0])
	var chiffres := ecran.find_child("ApresMatchScoreChiffres", true, false) as Label
	check(chiffres != null and chiffres.text == "%d – %d" % [int(score[0]), int(score[1])], "Score géant = score du moteur : " + (chiffres.text if chiffres != null else "absent"))
	var paire: Array = live.get("pair", [])
	var camp := paire.find(app.model.get("club", {}).get("id"))
	check(camp in [0, 1], "Notre camp lu dans la paire du moteur")
	var lignes: Array = direct.get("statsRows", []) if direct.get("statsRows") is Array and not (direct.get("statsRows") as Array).is_empty() else live.get("statsRows", [])
	var montrees := 0
	var absentes: Array[String] = []
	for regle: Dictionary in ApresMatch.STATS:
		var r: Dictionary = {}
		for x: Variant in lignes:
			if x is Dictionary and str(x.get("label", "")) == str(regle.label): r = x
		var a := ApresMatch.valeur_stat(r.get("home")) if not r.is_empty() else {}
		var b := ApresMatch.valeur_stat(r.get("away")) if not r.is_empty() else {}
		var noeud := ecran.find_child("ApresMatchStat_" + str(regle.cle), true, false)
		if a.is_empty() or b.is_empty():
			absentes.append(str(regle.label))
			check(noeud == null, "Statistique absente du moteur, aucune barre inventée : " + str(regle.label))
			continue
		montrees += 1
		check(noeud != null, "Barre de %s" % regle.label)
		if noeud == null: continue
		var textes: Array = noeud.find_children("*", "Label", true, false).filter(func(l: Label): return l.name in ["Valeur0", "Valeur1", "ApresMatchToucheMesure"]).map(func(l: Label): return l.text)
		check(textes == [a.texte, b.texte], "%s : valeurs du moteur %s (lu %s)" % [regle.label, str([a.texte, b.texte]), str(textes)])
		var nous := float(a.comparable) if camp == 0 else float(b.comparable)
		var eux := float(b.comparable) if camp == 0 else float(a.comparable)
		var faible: bool = nous >= 0.0 and eux >= 0.0 and int(regle.sens) * (nous - eux) < 0.0
		check(bool(noeud.get_meta("faible", false)) == faible, "%s : faiblesse recalculée (%s)" % [regle.label, str(faible)])
		if regle.has("levier"):
			var leviers: Array = noeud.find_children("ApresMatch*", "Button", true, false).filter(func(x: Button): return str(x.name).begins_with("ApresMatchStatLevier_") or x.name == "ApresMatchAtelierTouche")
			check(leviers.size() == 1 and leviers[0].is_visible_in_tree(), "%s : son bouton de levier" % regle.label)
	print("APRES_MATCH_BILAN barres %d/7 · absentes du moteur : %s" % [montrees, str(absentes)])
	check(montrees >= 5, "Au moins cinq des sept statistiques fournies par le moteur (%d)" % montrees)
	# Notes : trois meilleurs et trois moins bons recalculés.
	var ids: Array = []
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary: ids.append(str(p.get("id", "")))
	var notes: Array = []
	var donnees: Variant = direct.get("notes")
	if donnees is Dictionary:
		for id: Variant in donnees:
			var n: Variant = donnees[id]
			if n is Dictionary and int(n.get("cote", camp)) == camp and str(id) in ids and (n.get("note") is float or n.get("note") is int): notes.append([str(id), float(n.note)])
	notes.sort_custom(func(x: Array, y: Array): return x[1] > y[1] or (x[1] == y[1] and x[0] < y[0]))
	var meilleurs: Array = ecran.find_children("ApresMatchNote_*", "Button", true, false).filter(func(x: Button): return x.get_meta("groupe") == "meilleur").map(func(x: Button): return str(x.name).trim_prefix("ApresMatchNote_"))
	check(notes.size() >= 3 and meilleurs == notes.slice(0, 3).map(func(x: Array): return str(x[0]).validate_node_name()), "Trois meilleurs recalculés : %s" % str(meilleurs))
	var moins: Array = ecran.find_children("ApresMatchNote_*", "Button", true, false).filter(func(x: Button): return x.get_meta("groupe") == "moins").map(func(x: Button): return str(x.name).trim_prefix("ApresMatchNote_"))
	check(moins == notes.slice(maxi(3, notes.size() - 3)).map(func(x: Array): return str(x[0]).validate_node_name()), "Trois moins bons recalculés : %s" % str(moins))
	var toutes := ecran.find_child("ApresMatchToutesNotes", true, false) as Button
	check(toutes != null and toutes.text == "Les %d notes →" % notes.size(), "Lien vers les %d notes" % notes.size())
	# Fil du score : une marche par marque.
	var marques: Array = (direct.get("marques", []) as Array).filter(func(m: Variant): return m is Dictionary and m.get("score") is Array and int(m.get("equipe", -1)) in [0, 1]) if direct.get("marques") is Array else []
	check(ecran.find_children("ApresMatchMarque*", "Control", true, false).size() == marques.size(), "Une marche par marque du moteur (%d)" % marques.size())
	# Classement : variation ▲▼ du moteur.
	var classement: Array = direct.get("journee", {}).get("classement", []) if direct.get("journee") is Dictionary else []
	for r: Variant in classement:
		if not r is Dictionary or not (r.get("rangOfficiel") is float or r.get("rangOfficiel") is int): continue
		var ligne := ecran.find_child("ApresMatchLigne%d" % int(r.rang), true, false)
		if ligne == null: continue
		var delta := ligne.find_child("Delta", true, false)
		check(delta != null and int(delta.get_meta("delta", 0)) == int(r.get("delta", 0)), "Variation du %s : %d" % [str(r.get("nom", r.rang)), int(r.get("delta", 0))])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if not captures.is_empty():
		for signal_fenetre: Signal in [root.size_changed, root.focus_entered]:
			if app.has_method("_keep_filled_display") and signal_fenetre.is_connected(app._keep_filled_display): signal_fenetre.disconnect(app._keep_filled_display)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"}), "Carrière Monde créée")
	if is_instance_valid(app.coach): app.coach.close()
	if not await Flow.prepare_match_day(app, self, check): return finish()
	if not await Flow.command_wait(app, self, check, "auto_lineup"): return finish()
	if not await Flow.command_wait(app, self, check, "begin_match"): return finish()
	await Flow._skip_scene_talk(app, self, check)
	app._command("delegate", {})
	var ecran := await attendre_apres()
	check(ecran != null, "L'après-match s'affiche après le match")
	if ecran == null: return finish()
	await taille_ecran(Vector2i(1920, 1080))
	ecran = apres()
	verifier_donnees(ecran)
	var defauts := hors_ecran(ecran, Vector2i(1920, 1080), 16.0)
	check(defauts.is_empty(), "1920×1080 : page sans défilement, rien hors de l'écran : " + str(defauts))
	var classement: Array = app.model.get("live", {}).get("direct", {}).get("journee", {}).get("classement", [])
	for r: Variant in classement: check(ecran.find_child("ApresMatchLigne%d" % int(r.get("rang", 0)), true, false) != null, "1920 : ligne du classement n° %d" % int(r.get("rang", 0)))
	await capture("final-1920", Vector2i(1920, 1080))
	# Vrai clic sur un levier : son écran s'ouvre, le résultat reste à valider ; vrai clic sur Continuer : retour.
	var levier: Button = null
	for nom: String in ["ApresMatchStatLevier_territoire", "ApresMatchStatLevier_plaquages", "ApresMatchStatLevier_melees"]:
		if levier == null: levier = ecran.find_child(nom, true, false) as Button
	check(levier != null and not levier.disabled, "Un levier vers un écran du jeu")
	if levier == null: return finish()
	var route := str(levier.get_meta("cible", {}).get("route", ""))
	var libelle_levier := levier.text
	await cliquer(levier)
	await attendre(func(): return not app.waiting and not app.contextual_director.active(), 30000)
	check(not app.contextual_director.active() and app.route == route, "Clic sur « %s » : écran %s ouvert (route %s)" % [libelle_levier, route, app.route])
	check(app.model.get("live") is Dictionary and bool(app.model.live.get("finished", false)), "Résultat toujours à valider")
	await settle(10)
	check(app.primary_button != null and app.primary_button.is_visible_in_tree(), "Bouton Continuer visible")
	if app.primary_button != null: await cliquer(app.primary_button)
	check(await attendre(func(): return apres() != null, 30000), "Clic sur Continuer : retour à l'après-match")
	if apres() == null: return finish()
	ecran = apres()
	await settle(10)
	# Vrai clic sur « Les N notes » : le détail montre toutes les notes ; vrai clic sur Retour.
	var toutes := ecran.find_child("ApresMatchToutesNotes", true, false) as Button
	check(toutes != null, "Lien vers toutes les notes")
	if toutes != null:
		# Le clic reconstruit l'écran (le bouton cliqué est libéré) : son libellé se lit avant.
		var libelle := toutes.text
		await cliquer(toutes)
		await settle(6)
		var defile := ecran.find_child("ApresMatchNotesDefile", true, false)
		var n_notes := defile.find_children("ApresMatchJoueur_*", "Button", true, false).size() if defile != null else -1
		check(ecran.find_child("ApresMatchDetailTitre", true, false) != null and libelle == "Les %d notes →" % n_notes, "Détail : toutes les notes (%d)" % n_notes)
		check(ecran.find_child("ApresMatchJournal", true, false) != null and ecran.find_child("ApresMatchStatsDefile", true, false) != null, "Détail : statistiques complètes et journal")
		var lien_notes := ecran.find_child("ApresMatchToutesNotes", true, false) as Button
		check(lien_notes != null and not lien_notes.visible, "Détail ouvert : le lien vers les notes, sans effet, est retiré")
		var decimale := RegEx.create_from_string("^\\d+\\.0(′|$)")
		var decimales: Array = ecran.find_children("*", "Label", true, false).filter(func(l: Label): return decimale.search(l.text) != null).map(func(l: Label): return l.text.left(20))
		check(decimales.is_empty(), "Détail : statistiques et minutes en entiers %s" % str(decimales.slice(0, 5)))
		await capture("detail-1920", Vector2i(1920, 1080))
		var retour := ecran.find_child("ApresMatchRetour", true, false) as Button
		if retour != null: await cliquer(retour)
		await settle(6)
		check(ecran.find_child("ApresMatchBilan", true, false) != null, "Retour au bilan en chiffres")
	# 2560, 1280 et les 16:10 : rien hors de l'écran ; à 1280 les leviers passent en puces sous leur libellé.
	for t: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1200), Vector2i(1440, 900), Vector2i(1280, 720)]:
		await taille_ecran(t)
		ecran = apres()
		if ecran == null:
			check(false, "Après-match présent en %s" % str(t))
			continue
		var marge := 16.0 if t.y >= 1080 else 12.0
		var d := hors_ecran(ecran, t, marge)
		check(d.is_empty(), "%d×%d : page sans défilement, rien hors de l'écran : %s" % [t.x, t.y, str(d)])
		var petits := ecran.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree() and l.get_theme_font_size("font_size") < 12)
		check(petits.is_empty(), "%d×%d : aucun texte sous 12 px (%d)" % [t.x, t.y, petits.size()])
		var boutons_levier: Array = ecran.find_children("ApresMatch*", "Button", true, false).filter(func(x: Button): return str(x.name).begins_with("ApresMatchStatLevier_") or x.name == "ApresMatchAtelierTouche")
		check(not boutons_levier.is_empty() and boutons_levier.all(func(x: Button): return x.is_visible_in_tree() and (x.get_parent() is VBoxContainer) == (t.x < 1500)), "%d×%d : leviers %s" % [t.x, t.y, "en puces" if t.x < 1500 else "en colonne"])
		var valider_t := ecran.find_child("ApresMatchValider", true, false) as Control
		check(valider_t != null and valider_t.get_global_rect().end.y <= t.y - marge, "%d×%d : Valider le résultat dans l'écran" % [t.x, t.y])
		var infos := ecran.find_child("ApresMatchInfos", true, false) as Control
		var seuls: Array[String] = []
		for i in range(1, infos.get_child_count() - 1) if infos != null else []:
			var point := infos.get_child(i) as Label
			if point == null or point.self_modulate.a < 0.5: continue
			for voisin: Control in [infos.get_child(i - 1), infos.get_child(i + 1)]:
				if absf(voisin.get_rect().get_center().y - point.get_rect().get_center().y) > point.size.y * 0.5: seuls.append(str(point.name))
		check(infos != null and seuls.is_empty(), "%d×%d : aucun « · » en bout de ligne %s" % [t.x, t.y, str(seuls)])
		await capture("final-%dx%d" % [t.x, t.y], t)
	await taille_ecran(Vector2i(1920, 1080))
	ecran = apres()
	if ecran == null: return finish()
	# Espace valide le résultat (Valider a le focus à l'ouverture).
	var valider := ecran.find_child("ApresMatchValider", true, false) as Button
	check(valider != null and valider.has_focus(), "Valider le résultat a le focus (Espace)")
	await touche(KEY_SPACE)
	await attendre(func(): return not app.waiting and not app.model.get("live") is Dictionary, 120000)
	await settle(10)
	check(not app.model.get("live") is Dictionary, "Espace : journée validée, le direct est clos")
	finish()

func finish() -> void:
	if failures.is_empty(): print("Après-match bilan Godot · %d contrôles réussis" % checks)
	else: printerr("Après-match bilan Godot · %d échec(s) sur %d" % [failures.size(), checks])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
