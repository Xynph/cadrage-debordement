extends SceneTree
## Courrier « Il y a un an » : Godot réel + worker réel, partie préparée par tests/godot-souvenir-an.cjs. La Réception montre le
## courrier ; le bouton ouvre Club › Histoire (plus large victoire) ou la fiche du joueur (essai d'un jeune), sans phrase d'aide.
## À 1280×720 et 1920×1080. CD_SOUVENIR_CAPTURES=<dossier> (hors --headless) : captures.
const Flow = preload("helpers/contextual_flow.gd")
const Souvenir = preload("res://ui/immersive08/reception_souvenir.gd")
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
	check(courriers.size() == 4, "Quatre courriers « Il y a un an » reçus")
	if courriers.size() != 4: finish(); return
	var fiche: Dictionary = courriers.filter(func(m: Dictionary) -> bool: return str(m.ecran) == "parcours")[0] if courriers.any(func(m: Dictionary) -> bool: return str(m.ecran) == "parcours") else {}
	var histoire: Dictionary = courriers.filter(func(m: Dictionary) -> bool: return str(m.ecran) == "histoire")[0] if courriers.any(func(m: Dictionary) -> bool: return str(m.ecran) == "histoire") else {}
	check(not fiche.is_empty() and not histoire.is_empty(), "Un lien vers la fiche, un lien vers l'Histoire")
	if fiche.is_empty() or histoire.is_empty(): finish(); return
	check(str(histoire.corps).contains("45-7") and not str(histoire.corps).contains("{"), "Texte de la victoire : score réel")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var cle := "%d" % t.x
		await taille(t)
		# Plus large victoire : le bouton mène à Club › Histoire.
		await ouvrir_courrier(str(histoire.id))
		check(found("InboxSouvenir") != null, cle + " : carte-photo « Il y a un an » affichée")
		var bouton := found("InboxClubMailOpen") as Button
		check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, cle + " : bouton du courrier de victoire")
		if bouton == null: continue
		check(bouton.text.contains("Histoire"), cle + " : « Ouvrir · Histoire du club » (%s)" % bouton.text)
		check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(bouton.get_global_rect()), cle + " : bouton dans la fenêtre")
		await capture("souvenir-victoire-" + cle)
		bouton.pressed.emit()
		await settle(30)
		check(app.route == "Club" and found("ClubHistoryVisual") != null, cle + " : le bouton ouvre Club › Histoire")
		await capture("souvenir-histoire-" + cle)
		# Essai d'un jeune du club : le bouton mène à sa fiche.
		await ouvrir_courrier(str(fiche.id))
		var lien := found("InboxClubMailOpen") as Button
		check(lien != null and lien.text.contains("Parcours"), cle + " : « Ouvrir · Parcours du joueur »")
		await capture("souvenir-joueur-" + cle)
	# Données au format réel du moteur : chaque genre montre son fait (nom du joueur, minute, motif), sans texte coupé.
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(t)
		for genre: String in ["victoire", "debut", "arrivee", "depart"]:
			var mails := courriers.filter(func(m: Dictionary) -> bool: return str(m.souvenir.get("genre", "")) == genre)
			check(mails.size() == 1, "Un courrier de genre " + genre)
			if mails.is_empty(): continue
			var m: Dictionary = mails[0]
			await ouvrir_courrier(str(m.id))
			var bloc := found("InboxSouvenir")
			check(bloc != null, genre + " : carte affichée")
			if bloc == null: continue
			var textes := textes_de(bloc)
			if genre == "victoire":
				check(tronques(bloc).is_empty(), "victoire : aucun texte coupé")
				await capture("souvenir-victoire-%d" % t.x)
				continue
			check(textes.has(str(m.souvenir.joueur).to_lower()), genre + " : le nom du joueur est affiché (%s)" % str(m.souvenir.joueur))
			if genre == "debut" and int(m.souvenir.minute) >= 0: check(textes.has("%d′" % int(m.souvenir.minute)), "debut : la minute est affichée")
			if genre == "depart": check(textes.has(str(m.souvenir.motif).to_lower()), "depart : le motif est gardé")
			check(tronques(bloc).is_empty(), genre + " : aucun texte coupé")
			await capture("souvenir-%s-%d" % [genre, t.x])
	# Nom d'adversaire très long : réduit ou sur deux lignes, jamais tronqué.
	var long_mail := {"type": "souvenir", "joueur": "", "souvenir": {"genre": "victoire", "pour": 45, "contre": 7, "adv": 3, "adversaire": "Association Sportive Montferrandaise Clermont Auvergne Rugby", "semaine": 10, "saison": 1}}
	var long_bloc := Souvenir.bloc_mail(app, long_mail, 900.0, "x")
	check(long_bloc != null, "Bloc de victoire à nom très long construit")
	if long_bloc != null:
		app.add_child(long_bloc)
		await settle(4)
		check(tronques(long_bloc).is_empty(), "Nom d'adversaire très long : jamais tronqué")
		long_bloc.queue_free()
	check(Mail.prepare(app, "histoire", "", false) == "Club", "Ouverture directe : route Club")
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
	print("SOUVENIR AN : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	quit(0 if failures.is_empty() else 1)
