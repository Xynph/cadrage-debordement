extends "../tests/godot-grands-moments.gd"
var sortie := OS.get_environment("CD_MOMENTS_CAPTURES")
const INSTANTS := {"titre": [.35, .75, 1.6, 2.7, 3.15, 4.4, 5.7, 5.95, 6.6], "montee": [.9, 1.95, 2.9, 3.4, 4.0, 4.7, 5.6], "finale": [.5, .75, 1.45, 2.3, 3.1, 3.6, 3.9, 4.9], "finale_perdue": [.7, 2.0, 3.5, 5.0]}

func image(nom: String) -> void:
	await settle(2)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(sortie.path_join(nom + ".jpg"), .88)
	print("CAPTURE ", nom)

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = v
	DisplayServer.window_set_size(v)
	await settle(20)

func ouvrir(genre: String, cle: String, tour: int, long := false) -> Control:
	var f := fiche(genre, long)
	f.cle = cle
	f.tour = tour
	poser([f])
	app.contextual_director.sync()
	await settle(4)
	return vue()

## Habille la carrière aux couleurs d'un autre club : un club existant du catalogue, ou un club créé.
func habiller(nom: String) -> void:
	var c: Dictionary = app.model.club
	if nom in ["rouge", "cerceaux-banque"]:
		for x: Dictionary in app.catalogue:
			var col := Color(str(Vue.G.identity(x).get("color", "#ffffff")))
			var ok := col.h < .03 and col.s > .6 and col.v > .5 if nom == "rouge" else Vue.Tenue.motif(x) == "cerceaux" and col.s > .4
			if ok:
				for k: String in x: c[k] = x[k]
				c.presentation = Vue.G.identity(x).duplicate(true)
				print("CLUB ", nom, " ", x.name, " ", Vue.Tenue.motif(x))
				return
		print("FAIL aucun club ", nom)
	var jeux := {"fonce": {"motif": "uni", "c1": "#101216", "c2": "#c9a227", "c3": "#c9a227", "short": "c1", "chaussettes": "revers"},
		"cerceaux": {"motif": "cerceaux", "c1": "#13264d", "c2": "#c8202f", "c3": "#f4f1e8", "short": "c3", "chaussettes": "cerclees"},
		"rayures": {"motif": "rayures", "c1": "#f4f1e8", "c2": "#1c6b3a", "c3": "#1c6b3a", "short": "c2", "chaussettes": "unies"}}
	if not jeux.has(nom): return
	var j: Dictionary = jeux[nom]
	var habit := {"color": j.c1, "color2": j.c2, "maillots": {"domicile": j}}
	c.merge(habit, true)
	if c.get("presentation") is Dictionary: c.presentation.merge(habit, true)

func run() -> void:
	await demarrer()
	Memoire.forcer = true
	var depart: Dictionary = app.model.club.duplicate(true)
	await taille(Vector2i(1920, 1080))
	for nom: String in ["rouge", "cerceaux-banque", "fonce", "cerceaux", "rayures", "blanc"]:
		app.model.club = depart.duplicate(true)
		habiller(nom)
		for x: Array in [["titre", [1.7, 3.6, 7.0]], ["montee", [.9]], ["finale_perdue", [4.2]]]:
			var v := await ouvrir(x[0], "h:%s:%s" % [nom, x[0]], 0)
			v.set_process(false)
			for t: float in x[1]:
				v.temps = t
				v._peindre(t)
				await image("habit-%s-%s-%.1f" % [nom, x[0], t])
			await fermer()
		if nom in ["fonce", "cerceaux"]:
			var v := await ouvrir("titre", "h2:" + nom, 1)
			v.set_process(false)
			v._peindre(.9)
			await image("habit-%s-double-0.9" % nom)
			v._peindre(3.6)
			await image("habit-%s-double-3.6" % nom)
			await fermer()
	app.model.club = depart.duplicate(true)
	habiller("cerceaux")
	for genre: String in INSTANTS:
		for long: bool in [false, true]:
			var v := await ouvrir(genre, "s:%s:%s" % [genre, long], 2 if long else 0, long)
			v._poser()
			await settle(35)
			await image("souvenir-%s%s" % [genre, "-long" if long else ""])
			await fermer()
	await taille(Vector2i(1280, 720))
	for genre: String in INSTANTS:
		var v := await ouvrir(genre, "p:" + genre, 1)
		v._poser()
		await settle(35)
		await image("souvenir-%s-720" % genre)
		await fermer()
	if OS.get_environment("CD_MOMENTS_FILM") == "1":
		await taille(Vector2i(1920, 1080))
		for x: Array in [["titre", "cerceaux"], ["titre", "rouge"], ["montee", "fonce"], ["finale", "rouge"], ["finale", "cerceaux"], ["finale_perdue", "cerceaux"], ["finale_perdue", "fonce"]]:
			var genre: String = x[0]
			app.model.club = depart.duplicate(true)
			habiller(x[1])
			var dossier := "film-%s-%s" % [genre, x[1]]
			DirAccess.make_dir_recursive_absolute(sortie.path_join(dossier))
			var f := fiche(genre)
			f.cle = "f:" + dossier
			if x[1] == "rouge" and genre == "titre":
				f.erase("arrivee")
				f.erase("depart")
			poser([f])
			app.contextual_director.sync()
			await settle(2)
			var v := vue()
			v.temps = 0.0
			for i in int((v.fin() + 1.4) * 30.0):
				await process_frame
				RenderingServer.force_draw(false)
				root.get_texture().get_image().save_jpg(sortie.path_join("%s/%04d.jpg" % [dossier, i]), .93)
			await fermer()
	print("FILM FIN")
	app.closing = true
	app.bridge.stop()
	quit(0)
