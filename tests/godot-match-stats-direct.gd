extends SceneTree
## Statistiques détaillées pendant le match (présentation B, tout sur une page) : lien « Stats » de la barre du match 2D
## cliqué à la souris pendant que le match joue puis en pause vers la mi-temps ; le match n'est pas bloqué ; aucun
## arrêt-décision sous la fenêtre ; chiffres affichés = relevé des faits déjà montrés par le terrain 2D (jamais en
## avance), et relevé des faits = compteurs du moteur (mêlées, touches, pas droits, fautes au ruck) ; chiffres qui
## suivent l'image et ne reculent jamais ; un fait attribué ne change plus et reste au joueur présent ; clic sur un nom des
## deux équipes = mini-fiche ; Échap ferme la mini-fiche puis la fenêtre, sans ouvrir le menu ; même résultat après
## réouverture ; pastille « Décision » quand un choix attend ; trois largeurs sans débord.
## Un match préparé par godot-match-stats-direct.cjs, sans temps fort (le match reste en 2D).
const PETIT := Vector2i(1280, 720)
const Stats = preload("res://ui/contextual/match_stats_detail.gd")
const MiniFiche = preload("res://ui/immersive08/mini_fiche.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_CAPTURES_STATS")
var carrieres := OS.get_environment("CD_STATS_CARRIERES")
## Moments où le moteur avait des faits pas encore montrés qui auraient changé les chiffres (preuve de la borne).
var en_avance := 0
var comparaisons := 0
var redessins := 0
var pastilles := 0
## Plus haute valeur vue de chaque chiffre, et répartitions déjà faites.
var deja := {}
var attributions := {}

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("ECHEC : ", message)

func settle(frames: int = 8) -> void:
	for i in frames: await process_frame

func wait_command(limit_ms: int = 60000) -> void:
	var deadline := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle(3)

func command(id: String, payload: Dictionary = {}) -> void:
	await wait_command()
	app._command(id, payload)
	await wait_command()

func until(condition: Callable, limit_ms: int) -> bool:
	var deadline := Time.get_ticks_msec() + limit_ms
	while not condition.call() and Time.get_ticks_msec() < deadline: await process_frame
	return condition.call()

func surface() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null

func live() -> Dictionary:
	var l: Variant = app.model.get("live")
	return l if l is Dictionary else {}

func regie() -> Node:
	var v := surface()
	return v.regie if is_instance_valid(v) else null

func between() -> Control:
	var r := regie()
	return r.between if r != null and is_instance_valid(r.between) else null

func bouton(nom: String) -> Button:
	return root.find_child(nom, true, false) as Button

func vue_2d() -> bool:
	var r := regie()
	var lien := bouton("MatchBetweenStatsDetail")
	return r != null and r.etat == r.INTER and between() != null and between().is_visible_in_tree() and lien != null and lien.is_visible_in_tree()

func causerie() -> void:
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})

func reprendre_arret() -> void:
	var r := regie()
	if r == null or r.arret.is_empty() or app.waiting or not bool(live().get("paused", false)): return
	var reprendre: Button = r.between.find_child("MatchBetweenStopResume", true, false)
	if reprendre == null or not reprendre.is_visible_in_tree() or reprendre.disabled: return
	await clic_a(reprendre.get_global_rect().get_center())
	await wait_command()

func pause(valeur: bool) -> void:
	if bool(live().get("paused", false)) != valeur: await command("pause", {"paused": valeur})

func capture(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func taille(t: Vector2i, attente: int = 30) -> void:
	root.size = t
	root.content_scale_size = t
	await settle(attente)

func touche(code: Key) -> void:
	for presse: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = presse
		root.push_input(e)
		await settle(2)
	await settle(6)

## Vrai clic de souris (un bouton grisé ou couvert ne réagit pas).
func clic_a(p: Vector2) -> void:
	var bouge := InputEventMouseMotion.new()
	bouge.position = p
	bouge.global_position = p
	root.push_input(bouge, true)
	for presse: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = presse
		e.position = p
		e.global_position = p
		root.push_input(e, true)
	await settle(2)

func clic(nom: String) -> void:
	var b := bouton(nom)
	check(b != null and b.is_visible_in_tree() and not b.disabled and Rect2(Vector2.ZERO, Vector2(root.content_scale_size)).has_point(b.get_global_rect().get_center()),
		"« %s » cliquable (%s)" % [nom, "absent" if b == null else "visible %s, grisé %s, zone %s, écran %s" % [b.is_visible_in_tree(), b.disabled, str(b.get_global_rect()), str(root.content_scale_size)]])
	if b != null: await clic_a(b.get_global_rect().get_center())
	await settle(6)

func fenetre() -> Panel:
	var v := surface()
	if v == null or not v.fenetre_ouverte(): return null
	var corps: Node = v.fenetre_hote.find_child(Stats.NOM + "Corps", true, false)
	return corps.get_parent() as Panel if corps != null else null

func texte(nom: String) -> String:
	var f := fenetre()
	var l: Label = f.find_child(nom, true, false) as Label if f != null else null
	return l.text if l != null else "<absent>"

# ------------------------------------------------------------------ chiffres

func camp_nous() -> int:
	var c := int(live().get("direct", {}).get("camp", 0))
	return c if c in [0, 1] else 0

## Relevé du journal ENTIER (le moteur, en avance sur l'image) comparé à ses propres compteurs.
func verifier_moteur(moment: String) -> void:
	var l := live()
	var events: Array = l.get("events", [])
	var stats: Array = l.get("stats", [])
	if stats.size() < 2: return
	var nous := camp_nous()
	var r := Stats.releve(events, nous)
	for k in 2:
		var s: Dictionary = stats[nous if k == 0 else 1 - nous]
		var attendu := [[int(s.get("scrums", 0)), int(s.get("scrumsWon", 0))], [int(s.get("lineouts", 0)), int(s.get("lineoutsWon", 0))], int(s.get("lineoutNotStraight", 0))]
		var lu := [[int(r.melee.total[k][0]), int(r.melee.total[k][1])], [int(r.touche.total[k][0]), int(r.touche.total[k][1])], int(r.touche.lanceur[k][2])]
		check(lu == attendu, "%s, camp %d : mêlées, touches, pas droits du journal %s = compteurs du moteur %s" % [moment, k, str(lu), str(attendu)])
		var causes: Dictionary = s.get("penaltyCauses", {}) if s.get("penaltyCauses") is Dictionary else {}
		for i in Stats.FAUTES_RUCK.size():
			var cle: String = Stats.FAUTES_RUCK[i][0]
			check(int(r.rucks.fautes[i][1 + k]) == int(causes.get(cle, 0)), "%s, camp %d : fautes « %s » %d = moteur %d" % [moment, k, cle, int(r.rucks.fautes[i][1 + k]), int(causes.get(cle, 0))])
		var pen := 0
		for e: Variant in events:
			if e is Dictionary and e.get("scene") is Dictionary and str(e.scene.get("kind", "")) == "penalty" and str(e.scene.get("cause", "")) == "scrum" and int(e.scene.get("team", -1)) == (nous if k == 0 else 1 - nous): pen += 1
		check(int(r.melee.pen[k]) == pen, "%s, camp %d : pénalités de mêlée obtenues %d = journal %d" % [moment, k, int(r.melee.pen[k]), pen])
		var cote: int = int(r.melee.gauche[0 if k == 0 else 1]) + int(r.melee.droite[0 if k == 0 else 1])
		check(cote == int(r.melee.pen[k]), "%s : gauche + droite = pénalités de mêlée (%d / %d)" % [moment, cote, int(r.melee.pen[k])])
		var sauts := 0
		for s2: Array in r.touche.sauteurs[k]: sauts += int(s2[1]) + int(s2[2])
		check(sauts == int(r.touche.total[k][0]) - int(r.touche.lanceur[k][2]) - _touches_sans_issue(events, nous, k), "%s, camp %d : ballons des sauteurs = touches disputées" % [moment, k])

## Touches d'un camp suivies d'une pénalité ou d'un coup franc (ni prises ni perdues par un sauteur).
func _touches_sans_issue(events: Array, nous: int, k: int) -> int:
	var n := 0
	var t := nous if k == 0 else 1 - nous
	for i in events.size() - 1:
		var e: Variant = events[i]
		if not e is Dictionary or not e.get("scene") is Dictionary: continue
		if str(e.scene.get("kind", "")) != "lineout" or str(e.get("type", "")) != "setup" or int(e.scene.get("team", -1)) != t: continue
		for j in range(i + 1, events.size()):
			var f: Variant = events[j]
			if not f is Dictionary or not f.get("scene") is Dictionary: break
			var kind := str(f.scene.get("kind", ""))
			if kind in Stats.NEUTRES or (kind == "message" and str(f.scene.get("loi", "")).is_empty()): continue
			if kind == "penalty" or str(f.get("type", "")) == "penalty" or str(f.scene.get("loi", "")) == "coup-franc": n += 1
			break
	return n

## Tous les chiffres d'une fenêtre, sauteurs et lanceurs par joueur.
func chiffres(d: Dictionary) -> Dictionary:
	var c := {"faits": int(d.limite), "pied": (d.pied as Array).size()}
	for k in 2:
		c["melee%d" % k] = int(d.melee.total[k][0])
		c["melee_gagnees%d" % k] = int(d.melee.total[k][1])
		c["touche%d" % k] = int(d.touche.total[k][0])
		c["touche_gagnees%d" % k] = int(d.touche.total[k][1])
		c["gauche%d" % k] = int(d.melee.gauche[k])
		c["droite%d" % k] = int(d.melee.droite[k])
		for s: Array in d.touche.sauteurs[k]:
			for q in [1, 2, 3]:
				if int(s[q]) > 0: c["sauteur %d %s col %d" % [k, str(s[4]), q]] = int(s[q])
		for id: String in d.touche.lanceurs[k]: c["lancers %d %s" % [k, id]] = int(d.touche.lanceurs[k][id][1])
		for z in 4: c["contact%d_%d" % [k, z]] = int(d.rucks.contacts[k][z])
		for i in Stats.FAUTES_RUCK.size(): c["faute%d_%d" % [i, k]] = int(d.rucks.fautes[i][1 + k])
	return c

## Aucun chiffre ne recule d'un dessin à l'autre (fenêtre fermée et rouverte comprise) ; une répartition faite reste.
func verifier_jamais_recul(moment: String, d: Dictionary) -> void:
	var c := chiffres(d)
	var reculs: Array[String] = []
	for cle: String in deja:
		if int(c.get(cle, 0)) < int(deja[cle]): reculs.append("%s : %d → %d" % [cle, int(deja[cle]), int(c.get(cle, 0))])
	check(reculs.is_empty(), "%s : aucun chiffre ne recule %s" % [moment, str(reculs)])
	deja = c
	var faites: Dictionary = app.get_meta("match_stats_memoire", {}).get("attribues", {})
	var changees: Array[String] = []
	for cle: String in attributions:
		if str(faites.get(cle, "")) != str(attributions[cle]): changees.append("%s : %s → %s" % [cle, str(attributions[cle]), str(faites.get(cle, ""))])
	check(changees.is_empty(), "%s : un fait attribué ne change pas %s" % [moment, str(changees)])
	attributions = faites.duplicate(true)

## Ce que la fenêtre affiche = relevé des faits montrés ; ces faits ne dépassent pas ce que le terrain 2D a joué.
func verifier_affichage(moment: String) -> void:
	var f := fenetre()
	if f == null or surface() == null or not f.has_meta("stats"): return
	var d: Dictionary = f.get_meta("stats")
	var limite := int(d.limite)
	var r2 := regie()
	if r2 != null and r2.etat == r2.INTER and between() != null:
		var terrain: Control = between().terrain
		var vus: int = terrain.prochain_i() if terrain.en_retard() else int(terrain.joue_i) + 1
		check(limite <= vus, "%s : faits comptés (%d) ≤ faits montrés par le terrain 2D (%d)" % [moment, limite, vus])
	verifier_jamais_recul(moment, d)
	var events: Array = (live().get("events", []) as Array).slice(0, limite)
	# La fenêtre range les deux équipes dans l'ordre du bandeau : le camp 0 du moteur en premier.
	var r := Stats.releve(events, 0)
	var lu: Array = []
	var attendu: Array = []
	for k in 2:
		var sien: Array = r.touche.lanceurs[k].get(str(d.ids[k][1]), [0, 0])
		lu.append_array([texte(Stats.NOM + "Melee_%d" % k), texte(Stats.NOM + "Touche_%d" % k), texte(Stats.NOM + "Lancers_%d" % k).get_slice(" ", 0), texte(Stats.NOM + "Pied_%d" % k)])
		attendu.append_array(["%d/%d" % [r.melee.total[k][1], r.melee.total[k][0]], "%d/%d" % [r.touche.total[k][1], r.touche.total[k][0]],
			"%d/%d" % sien, str((r.pied as Array).filter(func(p: Array) -> bool: return int(p[0]) == k).size())])
		for z in 4:
			lu.append(texte(Stats.NOM + "Ruck_%d_%d" % [k, z]))
			attendu.append(str(r.rucks.contacts[k][z]))
		for i in Stats.FAUTES_RUCK.size():
			lu.append(texte(Stats.NOM + "Faute_%d_%d" % [i, k]))
			attendu.append(str(r.rucks.fautes[i][1 + k]))
	var gauche := int(texte(Stats.NOM + "Cote_gauche_0")) + int(texte(Stats.NOM + "Cote_droite_0"))
	var droite := int(texte(Stats.NOM + "Cote_gauche_1")) + int(texte(Stats.NOM + "Cote_droite_1"))
	lu.append_array([gauche, droite])
	attendu.append_array([int(r.melee.pen[0]), int(r.melee.pen[1])])
	comparaisons += 1
	check(lu == attendu, "%s : affiché %s = relevé des faits montrés %s" % [moment, str(lu), str(attendu)])
	# Le moteur a de l'avance : le relevé de tout le journal aurait d'autres chiffres (la fenêtre ne les montre pas).
	var tout := Stats.releve(live().get("events", []), 0)
	if JSON.stringify([tout.melee.total, tout.touche.total, tout.pied.size(), tout.rucks.contacts, tout.rucks.fautes]) != JSON.stringify([r.melee.total, r.touche.total, r.pied.size(), r.rucks.contacts, r.rucks.fautes]): en_avance += 1

# ------------------------------------------------------------------ répartitions (faits écrits à la main)

func _fait(kind: String, on: Array, type: String = "play", team: int = 0, cause: String = "") -> Dictionary:
	return {"type": type, "min": 10, "scene": {"kind": kind, "team": team, "on": on, "cause": cause, "from": {"x": 40}, "to": {"x": 45}}}

## Remplacement, exclusion et qualités changées : les ballons et les côtés déjà attribués ne bougent pas.
func verifier_repartition() -> void:
	var xv := func(base: int) -> Array: return range(base, base + 15)
	var a: Array = [xv.call(100), xv.call(200)]
	var b: Array = a.duplicate(true)
	b[0][3] = 119
	b[0][0] = 118
	var valeurs := {"103": {"saut": 80.0, "melee": 60.0}, "119": {"saut": 40.0, "melee": 60.0}, "100": {"saut": 60.0, "melee": 90.0}}
	var avant: Array = []
	for i in 3:
		avant.append_array([_fait("lineout", a, "setup"), _fait("setpiece-win", a)])
	avant.append_array([_fait("scrum", a, "setup"), _fait("penalty", a, "penalty", 0, "scrum")])
	var faites := {}
	var r1 := Stats.releve(avant, 0, valeurs, faites)
	var apres: Array = avant.duplicate()
	for i in 3:
		apres.append_array([_fait("lineout", b, "setup"), _fait("setpiece-win", b)])
	var exclu: Array = b.duplicate(true)
	exclu[0][4] = null
	apres.append_array([_fait("break", exclu), _fait("card", exclu)])
	# Les qualités changeraient (notes, fatigue) : ce qui est attribué reste.
	var r2 := Stats.releve(apres, 0, {"104": {"saut": 99.0, "melee": 99.0}, "102": {"saut": 60.0, "melee": 99.0}}, faites)
	var balles := func(r: Dictionary, id: String) -> int:
		for s: Array in r.touche.sauteurs[0]:
			if str(s[4]) == id: return int(s[1])
		return 0
	check(balles.call(r1, "103") > 0 and balles.call(r2, "103") == balles.call(r1, "103"), "le sorti garde ses ballons (%d → %d)" % [balles.call(r1, "103"), balles.call(r2, "103")])
	check(balles.call(r2, "119") <= 3, "le remplaçant n'hérite pas des ballons du numéro (%d)" % balles.call(r2, "119"))
	check(r2.melee.gauche == r1.melee.gauche and r2.melee.droite == r1.melee.droite, "le côté d'une pénalité de mêlée ne change pas")
	var cinq: Array = (r2.touche.sauteurs[0] as Array).filter(func(s: Array) -> bool: return str(s[4]) == "104")
	check(cinq.size() == 1 and not bool(cinq[0][5]) and str(r2.postes[0][4]) == "104", "l'exclu garde sa ligne et son nom, marqué sorti")

## Fenêtre posée dans l'écran, contenu dans la fenêtre (pas de coupe, pas de défilement).
func verifier_mise_en_page(largeur: int) -> void:
	var f := fenetre()
	check(f != null, "%d : fenêtre ouverte" % largeur)
	if f == null: return
	var ecran := Rect2(Vector2.ZERO, Vector2(root.content_scale_size))
	var cadre := f.get_global_rect()
	check(ecran.grow(1).encloses(cadre), "%d : fenêtre %s dans l'écran %s" % [largeur, str(cadre), str(ecran)])
	var debords: Array[String] = []
	for noeud: Node in f.find_children("*", "Label", true, false):
		var l := noeud as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		if not cadre.grow(2).encloses(l.get_global_rect()): debords.append(l.text)
	check(debords.is_empty(), "%d : textes hors de la fenêtre %s" % [largeur, str(debords)])
	check(f.find_children("*", "ScrollContainer", true, false).is_empty(), "%d : aucun défilement" % largeur)

# ------------------------------------------------------------------ parcours

func lancer(fichier: String) -> bool:
	Engine.time_scale = 1.0
	await command("import", {"text": FileAccess.get_file_as_string(carrieres.path_join(fichier))})
	await command("begin_match")
	var limite := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < limite and (regie() == null or live().is_empty()):
		await causerie()
		await settle(2)
	if regie() == null:
		check(false, "le direct s'ouvre")
		return false
	await pause(false)
	if not await until(vue_2d, 240000):
		check(false, "écran 2D du direct avec « Stats »")
		return false
	return true

## Le match joue jusqu'à la minute `m` (arrêts repris comme le joueur).
func jouer_jusqua(m: int) -> void:
	var limite := Time.get_ticks_msec() + 420000
	Engine.time_scale = 8.0
	while Time.get_ticks_msec() < limite and int(live().get("minute", 0)) < m and not live().get("finished", false):
		await causerie()
		await pause(false)
		await reprendre_arret()
		await settle(2)
	Engine.time_scale = 1.0
	await until(vue_2d, 120000)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	root.size = PETIT
	root.content_scale_size = PETIT
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	verifier_repartition()
	if not await lancer("monde.json"):
		finir()
		return
	await jouer_jusqua(10)
	await reprendre_arret()
	await pause(false)
	await settle(6)
	# 1) Pendant que le match joue : un clic sur « Stats ».
	check(not bool(live().get("paused", false)), "le match joue avant l'ouverture (minute %d)" % int(live().get("minute", 0)))
	await clic("MatchBetweenStatsDetail")
	check(fenetre() != null, "« Stats » ouvre la fenêtre des statistiques pendant le match")
	var f := fenetre()
	if f != null:
		var satin: StyleBox = load("res://ui/contextual/match_menu_joueur.gd").style_satin(true)
		var style := f.get_theme_stylebox("panel")
		check(style != null and style.get_script() == satin.get_script() and style.get("bg_color") == satin.get("bg_color"), "fond anthracite satiné des fenêtres du match")
		check(f.find_child("MatchStatsDetailVeille", true, false) != null, "veille de mise à jour")
		check(texte(Stats.NOM + "AuContact") == "AU CONTACT", "bloc « Au contact »")
	var depart := (live().get("events", []) as Array).size()
	var sig_depart := str(f.get_meta("signature", "")) if f != null else ""
	var minute_depart := int(live().get("minute", 0))
	Engine.time_scale = 8.0
	var fin := Time.get_ticks_msec() + 90000
	var arret_sous := false
	while Time.get_ticks_msec() < fin and fenetre() != null:
		await settle(10)
		if fenetre() == null:
			print("MATCH_STATS_DIRECT fenêtre disparue : minute %d, faits %d, vue %s, état %s, en pause %s" % [int(live().get("minute", 0)), (live().get("events", []) as Array).size(), str(surface()), str(regie().etat if regie() != null else -1), str(live().get("paused", false))])
			break
		verifier_affichage("match en cours")
		await par_la_pastille()
		if fenetre() == null: break
		if regie() != null and not regie().arret.is_empty(): arret_sous = true
		var sig := str(fenetre().get_meta("signature", "")) if fenetre() != null else sig_depart
		if sig != sig_depart:
			redessins += 1
			sig_depart = sig
		if (redessins >= 3 and comparaisons >= 3 and (live().get("events", []) as Array).size() > depart + 12) or int(live().get("minute", 0)) >= 28: break
	Engine.time_scale = 1.0
	check(not arret_sous, "aucun arrêt-décision ouvert sous la fenêtre")
	check(fenetre() != null, "la fenêtre reste ouverte pendant que le match joue")
	check((live().get("events", []) as Array).size() > depart or regie()._pause_d_office(), "le match avance derrière la fenêtre (%d → %d faits, minute %d → %d)" % [depart, (live().get("events", []) as Array).size(), minute_depart, int(live().get("minute", 0))])
	check(redessins > 0, "les chiffres suivent l'image (fenêtre redessinée)")
	check(comparaisons > 0, "chiffres comparés au moins une fois")
	verifier_moteur("en cours")
	# 2) Clic sur un nom : la mini-fiche ; second clic : elle se ferme.
	var nom := bouton(Stats.NOM + "Nom_0_2")
	check(nom != null, "nom du talonneur cliquable")
	if nom != null:
		await clic_a(nom.get_global_rect().get_center())
		await settle(6)
		check(MiniFiche.actuelle(app) != null, "clic sur un nom : mini-fiche")
		nom = bouton(Stats.NOM + "Nom_0_2")
		if nom != null and MiniFiche.actuelle(app) != null:
			await clic_a(nom.get_global_rect().get_center())
			await settle(6)
			check(MiniFiche.actuelle(app) == null, "second clic : mini-fiche fermée")
	# 3) Nom adverse : la mini-fiche aussi ; Échap ferme la fiche seule, puis la fenêtre, sans le menu du match.
	for adverse: String in ["Nom_1_2", "Nom_1_4"]:
		var b := bouton(Stats.NOM + adverse)
		check(b != null, "%s : nom adverse cliquable" % adverse)
		if b == null: continue
		var id := str(b.get_meta("player_id", ""))
		await clic_a(b.get_global_rect().get_center())
		await settle(12)
		check(MiniFiche.actuelle(app) != null, "%s : clic sur un nom adverse, une mini-fiche" % adverse)
		# La fiche du club adverse arrive (lecture) : la mini-fiche se complète.
		await until(func() -> bool: return MiniFiche.actuelle(app) != null and not MiniFiche.actuelle(app).has_meta("repli"), 30000)
		var fiche: Control = MiniFiche.actuelle(app)
		check(fiche != null and str(fiche.get_meta("player_id", "")) == id, "%s : clic sur un nom adverse, sa mini-fiche" % adverse)
		check(fiche != null and not fiche.has_meta("repli"), "%s : mini-fiche tirée de la fiche du club adverse" % adverse)
		if adverse == "Nom_1_2": await capture("mini-fiche-adverse")
	await touche(KEY_ESCAPE)
	check(MiniFiche.actuelle(app) == null and fenetre() != null, "premier Échap : la mini-fiche seule se ferme")
	await touche(KEY_ESCAPE)
	var v := surface()
	check(fenetre() == null and MiniFiche.actuelle(app) == null, "second Échap ferme la fenêtre")
	check(v != null and not (is_instance_valid(v.menu) and v.menu.visible), "Échap n'ouvre pas le menu du match")
	# La croix emporte la mini-fiche avec la fenêtre.
	await clic("MatchBetweenStatsDetail")
	var porteur := bouton(Stats.NOM + "Nom_0_2")
	if porteur != null:
		await clic_a(porteur.get_global_rect().get_center())
		await settle(12)
		var croix := bouton(Stats.NOM + "Fermer")
		var fiche2: Control = MiniFiche.actuelle(app)
		check(croix != null and fiche2 != null, "mini-fiche ouverte avant ✕")
		if croix != null and fiche2 != null and not fiche2.get_global_rect().has_point(croix.get_global_rect().get_center()):
			await clic(Stats.NOM + "Fermer")
			check(fenetre() == null and MiniFiche.actuelle(app) == null, "✕ : fenêtre et mini-fiche fermées (fenêtre %s, fiche %s)" % [fenetre() != null, MiniFiche.actuelle(app) != null])
	while fenetre() != null: await touche(KEY_ESCAPE)
	# 4) Vers la mi-temps, fenêtre ouverte : toujours aucun recul.
	await jouer_jusqua(22)
	await clic("MatchBetweenStatsDetail")
	var long := Time.get_ticks_msec() + 150000
	Engine.time_scale = 8.0
	while Time.get_ticks_msec() < long and fenetre() != null and int(live().get("minute", 0)) < 36 and not bool(live().get("atBreak", false)):
		await settle(10)
		verifier_affichage("fenêtre ouverte, minute %d" % int(live().get("minute", 0)))
		await par_la_pastille()
	Engine.time_scale = 1.0
	while fenetre() != null: await touche(KEY_ESCAPE)
	await jouer_jusqua(36)
	await pause(true)
	await settle(10)
	verifier_moteur("minute %d" % int(live().get("minute", 0)))
	# 5) Fermée puis rouverte : mêmes chiffres, et le même résultat qu'un relevé refait de zéro.
	await clic("MatchBetweenStatsDetail")
	await settle(30)
	if fenetre() != null:
		verifier_affichage("avant fermeture")
		var avant := chiffres(fenetre().get_meta("stats"))
		await touche(KEY_ESCAPE)
		await settle(30)
		await clic("MatchBetweenStatsDetail")
		await settle(30)
		var d: Dictionary = fenetre().get_meta("stats")
		check(chiffres(d) == avant, "fermée puis rouverte : mêmes chiffres %s / %s" % [str(avant), str(chiffres(d))])
		var memoire: Dictionary = app.get_meta("match_stats_memoire", {})
		check(bool(memoire.get("pret", false)) and (memoire.get("valeurs", {}) as Dictionary).has(str(d.ids[0][3])) and (memoire.get("valeurs", {}) as Dictionary).has(str(d.ids[1][3])), "qualités d'avant-match des deux clubs lues")
		var neuf := d.duplicate()
		neuf.merge(Stats.releve((live().events as Array).slice(0, int(d.limite)), 0, memoire.valeurs), true)
		neuf.limite = d.limite
		check(chiffres(neuf) == chiffres(d), "relevé refait de zéro = mêmes répartitions %s / %s" % [str(chiffres(neuf)), str(chiffres(d))])
		await touche(KEY_ESCAPE)
	for t: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), PETIT]:
		await taille(t)
		if fenetre() == null: await clic("MatchBetweenStatsDetail")
		await settle(20)
		verifier_affichage("%d" % t.x)
		verifier_mise_en_page(t.x)
		await capture("final-%d" % t.x)
		await touche(KEY_ESCAPE)
		check(fenetre() == null, "%d : Échap ferme" % t.x)
	# La minute de la fenêtre est celle du bandeau : un arrêt de jeu ne la bloque pas (« 401’ » en 2e mi-temps).
	# La régie réécrit le bandeau à chaque image : elle est mise en veille le temps d’y écrire à sa place, sinon une
	# machine lente laisse passer le rafraîchissement de la fenêtre (0,2 s), qui reprend la vraie minute.
	await wait_command()
	var ecrivain := regie()
	ecrivain.set_process(false)
	for h: Array in [["40+1:15", "40+1’"], ["57:00", "57’"]]:
		surface().clock.text = h[0]
		await clic("MatchBetweenStatsDetail")
		check(texte(Stats.NOM + "Minute") == h[1], "bandeau « %s » : la fenêtre dit « %s » (%s)" % [h[0], h[1], texte(Stats.NOM + "Minute")])
		await touche(KEY_ESCAPE)
	# Fenêtre déjà ouverte : elle suit le bandeau qui change.
	surface().clock.text = "40+1:15"
	await clic("MatchBetweenStatsDetail")
	surface().clock.text = "57:00"
	check(await until(func() -> bool: return texte(Stats.NOM + "Minute") == "57’", 20000), "fenêtre ouverte : elle suit le bandeau (%s, bandeau %s)" % [texte(Stats.NOM + "Minute"), surface().clock.text])
	await touche(KEY_ESCAPE)
	ecrivain.set_process(true)
	print("MATCH_STATS_DIRECT comparaisons=%d en_avance=%d redessins=%d pastilles=%d attributions=%d minute=%d" % [comparaisons, en_avance, redessins, pastilles, attributions.size(), int(live().get("minute", 0))])
	finir()

## Un choix attend derrière la fenêtre : la pastille « Décision » la ferme et le panneau apparaît.
func par_la_pastille() -> void:
	var p := bouton(Stats.NOM + "Decision")
	if p == null or not p.is_visible_in_tree(): return
	pastilles += 1
	await clic_a(p.get_global_rect().get_center())
	await settle(8)
	check(fenetre() == null, "« Décision » ferme la fenêtre")
	check(await until(func() -> bool: return regie() != null and not regie().arret.is_empty(), 60000), "« Décision » : le panneau de choix apparaît")
	await reprendre_arret()
	await pause(false)
	await until(vue_2d, 60000)
	await clic("MatchBetweenStatsDetail")

func finir() -> void:
	Engine.time_scale = 1.0
	print("MATCH_STATS_DIRECT checks=%d failures=%d" % [checks, failures.size()])
	for f in failures: print("  - ", f)
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
