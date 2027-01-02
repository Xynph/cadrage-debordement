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

func run() -> void:
	await demarrer()
	Memoire.forcer = true
	await taille(Vector2i(1920, 1080))
	for genre: String in INSTANTS:
		var v := await ouvrir(genre, "i:" + genre, 0)
		v.set_process(false)
		for t: float in INSTANTS[genre]:
			v.temps = t
			v._peindre(t)
			await image("%s-%.2f" % [genre, t])
		v._poser()
		await settle(35)
		await image(genre + "-souvenir")
		await fermer()
		v = await ouvrir(genre, "t:" + genre, 1, true)
		v.set_process(false)
		if genre == "titre":
			v._peindre(4.4)
			await image("titre-tour2-long")
		v._poser()
		await settle(35)
		await image(genre + "-souvenir-long")
		await fermer()
	await taille(Vector2i(1280, 720))
	for genre: String in INSTANTS:
		var v := await ouvrir(genre, "p:" + genre, 2)
		v._poser()
		await settle(35)
		await image(genre + "-souvenir-720")
		await fermer()
	if OS.get_environment("CD_MOMENTS_FILM") == "1":
		for genre: String in INSTANTS:
			DirAccess.make_dir_recursive_absolute(sortie.path_join("film-" + genre))
			var v := await ouvrir(genre, "f:" + genre, 0)
			v.temps = 0.0
			var n := int((float(Vue.FIN[genre]) + 1.6) * 30.0)
			for i in n:
				await process_frame
				RenderingServer.force_draw(false)
				root.get_texture().get_image().save_jpg(sortie.path_join("film-%s/%04d.jpg" % [genre, i]), .93)
			await fermer()
	print("FILM FIN")
	app.closing = true
	app.bridge.stop()
	quit(0)
