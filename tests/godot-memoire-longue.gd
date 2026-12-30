extends SceneTree
## Mémoire longue du club : Godot réel + worker réel, partie préparée par tests/godot-memoire-longue.cjs.
## CD_SOUVENIR_CAPTURES=<dossier> (hors --headless) : captures.
const Flow = preload("helpers/contextual_flow.gd")
const Page = preload("res://ui/immersive08/histoire_souvenirs.gd")
const Carte = preload("res://ui/immersive08/carte_reprise.gd")
const Mail = preload("res://ui/club_mail.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_SOUVENIR_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
func ouvrir_courrier(id: String) -> void:
	app._reset_reception(id)
	app._navigate("Réception")
	await settle(20)

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var courriers: Array = Mail.mails(app.model).filter(func(m: Dictionary) -> bool: return str(m.get("type", "")) == "souvenir")
	check(courriers.size() == 8, "Huit lettres souvenir reçues (%d)" % courriers.size())
	# Bande Reprise : la lettre de la semaine, en quelques mots.
	check(str(Carte.resume(app).get("souvenir", "")).begins_with("Il y a "), "Reprise : le souvenir de la semaine")
	# Bilans des saisons passées pour la rangée « il y a … → aujourd'hui » (la vraie carrière n'a qu'une saison).
	var memoire: Dictionary = app.model.clubLife.memoireClub
	memoire["saisons"] = [{"saison": 1, "bilan": {"v": 14, "n": 1, "d": 9}}]
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(t)
		for m: Dictionary in courriers:
			var sorte := str(m.souvenir.get("sorte", ""))
			await ouvrir_courrier(str(m.id))
			var bloc := found("InboxSouvenir")
			check(bloc != null, sorte + " : carte affichée")
			if bloc == null: continue
			var textes := textes_de(bloc)
			check(textes.has(str(m.souvenir.temps).to_lower()), sorte + " : le bon délai")
			check(found("SouvenirSujet") != null and found("SouvenirMot0") != null, sorte + " : le mot de l'expéditeur")
			for cle: String in ["competition", "joueur", "nation", "valeur"]:
				if not str(m.souvenir.get(cle, "")).is_empty(): check(textes.has(str(m.souvenir[cle]).to_lower()), "%s : %s affiché" % [sorte, cle])
			check(tronques(bloc).is_empty(), sorte + " : aucun texte coupé %s" % [tronques(bloc)])
			for l: Node in bloc.find_children("*", "Label", true, false): check((l as Label).get_theme_font_size("font_size") >= 11, sorte + " : texte lisible")
			await capture("lettre-%s-%d" % [sorte, t.x])
		Page.viser(app)
		app._navigate("Club")
		await settle(20)
		var page := found("ClubSouvenirs")
		check(page != null, "%d : page Souvenirs" % t.x)
		if page == null: continue
		var vus := textes_de(page)
		check(vus.has("beaux moments") and vus.has("8") and vus.has("9"), "%d : huit beaux moments, neuf souvenirs" % t.x)
		check(found("SouvenirLigne7") != null and vus.has("lourde"), "%d : la défaite garde sa ligne" % t.x)
		check(found("SouvenirsPanneau").get_global_rect().grow(1).encloses(found("SouvenirLigne7").get_global_rect()), "%d : la dernière ligne est entière" % t.x)
		check(tronques(page).is_empty(), "%d : aucun texte coupé %s" % [t.x, tronques(page)])
		# Le neuvième souvenir (le titre, le plus ancien) s'atteint en faisant défiler.
		var defile := found("SouvenirsDefile") as ScrollContainer
		check(defile != null and found("SouvenirLigne8") != null, "%d : tous les souvenirs sont dans la liste" % t.x)
		if defile != null and found("SouvenirLigne8") != null:
			defile.scroll_vertical = 100000
			await settle(4)
			check(defile.get_global_rect().grow(1).encloses(found("SouvenirLigne8").get_global_rect()), "%d : le plus ancien s'atteint en défilant" % t.x)
			await capture("page-souvenirs-bas-%d" % t.x)
			defile.scroll_vertical = 0
			await settle(4)
		await capture("page-souvenirs-%d" % t.x)
	finish()

func textes_de(n: Node) -> Array:
	var out: Array = []
	if n is Label: out.append((n as Label).text.to_lower())
	for c: Node in n.get_children(): out.append_array(textes_de(c))
	return out

## Étiquettes dont le texte ne tient pas dans leur largeur (donc coupées par « … »).
func tronques(n: Node) -> Array:
	var out: Array = []
	if n is Label:
		var l := n as Label
		var police := l.get_theme_font("font")
		if police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 2.0: out.append(l.text)
	for c: Node in n.get_children(): out.append_array(tronques(c))
	return out

func finish() -> void:
	print("MÉMOIRE LONGUE : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	quit(0 if failures.is_empty() else 1)
