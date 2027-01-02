extends SceneTree
## Voir godot-grands-moments.cjs. Imprime une ligne MOMENTS {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const Vue = preload("res://ui/contextual/grand_moment_view.gd")
const Memoire = preload("res://ui/contextual/grand_moment_memoire.gd")
const Tableau = preload("res://ui/contextual/grand_moment_tableau.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(n := 6) -> void:
	for i in n: await process_frame

func attendre() -> void:
	var fin := Time.get_ticks_msec() + 180000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await settle(4)

func vue() -> Control:
	return app.contextual_director.view if app.contextual_director.kind == "moment" else null

func touche(code: Key) -> void:
	for appui in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = appui
		root.push_input(e)
	await process_frame

func clic(ou: Vector2) -> void:
	for appui in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appui
		e.position = ou
		e.global_position = ou
		root.push_input(e)
	await process_frame

func centre(c: Control) -> Vector2: return c.get_global_transform_with_canvas() * (c.size / 2.0)

## Textes coupés, trop petits ou sortis de la fenêtre, à l'instant affiché.
func defauts(bloc: Control) -> Array:
	var sortie: Array = []
	var cadre := Rect2(Vector2.ZERO, bloc.size).grow(2.0)
	for n: Node in bloc.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or l.get_viewport() != bloc.get_viewport(): continue
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if l.get_line_count() > l.get_visible_line_count() or l.get_minimum_size().y > l.size.y + 2.0: sortie.append("haut : " + l.text)
		elif l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append("coupé : " + l.text)
		if l.get_theme_font_size("font_size") < 12: sortie.append("petit : " + l.text)
		if not cadre.encloses(l.get_global_rect()): sortie.append("hors écran : " + l.text)
	return sortie

func clubs(n: int) -> Dictionary:
	var c: Dictionary = app.catalogue[n]
	return {"id": int(c.id), "nom": str(c.name)}

func competition(id: String) -> Dictionary: return {"id": id, "nom": id}

## Une fiche complète de chaque genre, avec les vrais joueurs du club.
func fiche(genre: String, long := false) -> Dictionary:
	var e: Array = app.model.squad
	var j := func(i: int, extra: Dictionary) -> Dictionary: return {"id": str(e[i].id), "nom": "Christophe-Alexandre Vaea-Tuipulotu" if long else str(e[i].name)}.merged(extra)
	var jour := str(app.model.meta.calendarToday).left(10)
	var adv := {"id": 9999, "nom": "Saint-Germain-en-Laye Rugby Club"} if long else clubs(5)
	var f := {"cle": genre + ":1:elite", "genre": genre, "saison": 1, "date": jour, "competition": competition("accession"), "adversaire": adv, "pour": 27, "contre": 24, "tour": 0,
		"bilan": {"v": 21, "n": 1, "d": 6}, "capitaine": j.call(0, {"n": 24}), "buteur": j.call(1, {"n": 214}), "marqueur": j.call(2, {"n": 13}), "jeune": j.call(3, {"age": 20, "n": 17, "revelation": true}),
		"chemin": [{"phase": "barrage", "adversaire": clubs(2), "pour": 31, "contre": 13, "gagne": true}, {"phase": "semi", "adversaire": clubs(7) if not long else adv, "pour": 22, "contre": 19, "gagne": true}]}
	match genre:
		"titre":
			f.chemin.append({"phase": "final", "adversaire": adv, "pour": 27, "contre": 24, "gagne": true})
			f.merge({"depart": competition("accession"), "arrivee": competition("elite")})
		"montee":
			f.chemin.append({"phase": "access", "adversaire": adv, "pour": 27, "contre": 24, "gagne": true})
			f.merge({"depart": competition("accession"), "arrivee": competition("elite"), "competition": competition("elite")}, true)
		"finale":
			var m: Dictionary = app.model.calendar[-1]
			f.merge({"pour": null, "contre": null, "rencontre": {"id": str(m.id), "date": str(m.date)}}, true)
		"finale_perdue":
			f.merge({"pour": 18, "contre": 21}, true)
			f.chemin.append({"phase": "final", "adversaire": adv, "pour": 18, "contre": 21, "gagne": false})
	return f

func poser(actuels: Array, passes: Array = []) -> void:
	app.model.grandsMoments = {"actuels": actuels, "passes": passes}

func fermer() -> void:
	app.contextual_director.moment = {}
	app.model.grandsMoments = null
	app.contextual_director.sync()
	await settle(2)

func demarrer() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var fin := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 29, "start": "veille"})
	await attendre()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
		app.coach.visible = false

func run() -> void:
	root.size = Vector2i(1280, 720)
	await demarrer()
	var jour := str(app.model.meta.calendarToday)
	# Lancé par --script : rien ne s'ouvre de soi-même.
	poser([fiche("titre")])
	check(not app.contextual_director.sync() and vue() == null, "sans demande, une suite n'est pas interrompue")
	Memoire.forcer = true
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle(3)
		for genre: String in Vue.FIN:
			for long: bool in [false, true]:
				var f := fiche(genre, long)
				f.cle += ":%d:%s" % [taille.x, long]
				poser([f])
				app.contextual_director.sync()
				await settle(3)
				var v := vue()
				var ou := "%s %d%s" % [genre, taille.x, " long" if long else ""]
				check(v != null and v.etat == Vue.SCENE, ou + " : la scène se joue")
				if v == null: continue
				v.set_process(false)
				for i in 9:
					v._peindre(float(Vue.FIN[genre]) * i / 8.0)
					if i in [3, 5, 8]:
						await process_frame
						var d := defauts(v)
						check(d.is_empty(), "%s à %d/8 : %s" % [ou, i, str(d)])
				v._poser()
				await settle(2)
				check(v.etat == Vue.SOUVENIR and v.find_child("MomentContinuer", true, false).is_visible_in_tree() and v.find_child("MomentRevoir", true, false).is_visible_in_tree(), ou + " : écran souvenir et ses deux boutons")
				if genre != "finale": check(v.find_children("MomentHeros_*", "", true, false).size() == 4, ou + " : les quatre visages")
				check(defauts(v).is_empty(), ou + " souvenir : " + str(defauts(v)))
				await fermer()
				check(vue() == null and app.root_content.visible, ou + " : retour au jeu")
	root.size = Vector2i(1280, 720)
	await settle(3)
	# Une seule fois ; coupé d'un clic ; la carrière n'avance pas.
	poser([fiche("titre"), fiche("finale_perdue")])
	app.contextual_director.sync()
	await settle(2)
	var v := vue()
	check(v != null and v.genre == "titre", "le titre d'abord")
	check(app.contextual_director.active_meeting(), "les raccourcis du jeu attendent la fin de la scène")
	await clic(Vector2(400, 300))
	check(v.etat == Vue.SCENE, "un clic de trop à l'ouverture ne coupe rien")
	v._ouvert = 1.0
	await clic(Vector2(400, 300))
	check(v.etat == Vue.SOUVENIR, "un clic coupe et montre l'écran souvenir")
	v._ouvert = 1.0
	await clic(centre(v.find_child("MomentRevoir", true, false)))
	check(v.etat == Vue.SCENE and v.temps < .2, "« Revoir la scène » la rejoue")
	v._ouvert = 1.0
	await touche(KEY_SPACE)
	check(v.etat == Vue.SOUVENIR, "Espace coupe")
	v._ouvert = 1.0
	await touche(KEY_ESCAPE)
	await settle(2)
	check(vue() != null and vue().genre == "finale_perdue", "le moment suivant prend la suite")
	check(vue().find_child("MomentAir", true, false).genre == "pluie", "finale perdue : aucun confetti")
	vue()._ouvert = 1.0
	await touche(KEY_ENTER)
	vue()._ouvert = 1.0
	await clic(centre(vue().find_child("MomentContinuer", true, false)))
	await settle(3)
	check(vue() == null and app.root_content.visible, "« Continuer » rend le jeu")
	check(not app.waiting and str(app.model.meta.calendarToday) == jour, "aucune commande n'est partie")
	app.contextual_director.sync()
	check(vue() == null, "jamais deux fois")
	var vus: Dictionary = Memoire._vus(app)
	vus[fiche("titre").cle] = "2099-01-01"
	check(not Memoire.attend(app).is_empty(), "sauvegarde plus ancienne rechargée : le moment se rejoue")
	Memoire.noter(app, fiche("titre"))
	var vieux := fiche("titre")
	vieux.merge({"cle": "titre:vieux", "date": "2020-06-20"}, true)
	poser([vieux])
	check(Memoire.attend(app).is_empty(), "un titre d'il y a longtemps ne se joue pas tout seul")
	# Une fiche presque vide (ancienne carrière) se dessine quand même.
	for genre: String in Vue.FIN:
		poser([{"cle": "nu:" + genre, "genre": genre, "saison": 1, "date": jour, "competition": competition("elite"), "adversaire": null, "pour": null, "contre": null, "tour": 1, "bilan": null, "capitaine": null, "buteur": null, "marqueur": null, "jeune": null, "chemin": []}])
		app.contextual_director.sync()
		await settle(2)
		check(vue() != null, genre + " sans détail : scène")
		vue()._poser()
		await settle(1)
		check(defauts(vue()).is_empty(), genre + " sans détail : " + str(defauts(vue())))
		await fermer()
	# Animations réduites : droit à l'écran souvenir.
	app.user_preferences.data.reduced_motion = true
	poser([fiche("montee")])
	app.contextual_director.sync()
	await settle(2)
	check(vue() != null and vue().etat == Vue.SOUVENIR, "animations réduites : pas de scène")
	await fermer()
	app.user_preferences.data.reduced_motion = false
	# Club › Histoire › Souvenirs : « Revoir » ouvre l'écran souvenir, sans rejouer la scène.
	var garde := fiche("titre")
	garde.souvenir = {"genre": "titre", "date": "2026-06-20", "info": "accession"}
	app.model.clubLife.memoireClub.moments = [{"saison": 1, "date": "2026-06-20", "genre": "titre", "libelle": "Champions", "adversaire": clubs(5), "pour": 27, "contre": 24, "joueur": null}]
	poser([], [garde])
	load("res://ui/immersive08/histoire_souvenirs.gd").viser(app)
	app._navigate("Club", false)
	app._render()
	await settle(8)
	var b := app.root_content.find_child("SouvenirRevoir0", true, false) as Button
	check(b != null and b.is_visible_in_tree(), "bouton « Revoir » sur la ligne du titre")
	if b != null:
		b.pressed.emit()
		await settle(3)
		check(vue() != null and vue().etat == Vue.SOUVENIR and (vue().find_child("MomentContinuer", true, false) as Button).text == "Fermer", "souvenir ouvert, scène déjà posée")
		vue()._ouvert = 1.0
		await touche(KEY_ESCAPE)
		await settle(3)
		check(vue() == null and app.root_content.find_child("SouvenirRevoir0", true, false) != null, "retour à la page Souvenirs")
	# Le panneau à volets part de l'ancienne division et finit sur la nouvelle.
	var p: Control = Tableau.new()
	p.regler("Division d’accession française", "Élite française")
	var lire := func(t: float) -> String:
		var x := ""
		for i in p._avant.size(): x += str(p.lettre(i, t)[0])
		return " ".join(x.split(" ", false))
	check(lire.call(-1.0) == "DIVISION D’ACCESSION FRANÇAISE", "panneau au départ : " + lire.call(-1.0))
	check(lire.call(p.duree()) == "ÉLITE FRANÇAISE", "panneau à l'arrivée : " + lire.call(p.duree()))
	p.free()
	print("MOMENTS ", JSON.stringify({"checks": checks, "failures": failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
