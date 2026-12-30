extends SceneTree
## Budget des salaires de la saison d'arrivée (profil préparé par tests/godot-salaires-saison.cjs, vrai moteur) : textes entiers,
## saison nommée, signature fermée hors budget ; à 1280×720 et 1920×1080.
const NegoB = preload("res://ui/immersive08/nego_donnant.gd")
var app: Control
var sortie := OS.get_environment("CD_SALAIRES_SAISON_OUTPUT")
var choix: Dictionary = JSON.parse_string(OS.get_environment("CD_SALAIRES_SAISON_CHOIX"))
var echecs: Array[String] = []
var textes: Array[String] = []
var controles := 0

func _initialize() -> void:
	create_timer(420.0).timeout.connect(func(): quit(2))
	call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok: echecs.append(message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty() or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du moteur : " + str(app.last_error))
	await poser(12)

func trouver(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

## Textes nommés : présents, entiers, dans la fenêtre, sans toucher un autre texte ni une commande de leur carte.
func ecran(capture: String, noms: Array) -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await poser(6)
		app._render(false)
		await poser(30)
		var suffixe := " (%s à %d)" % [capture, taille.x]
		for nom: String in noms:
			var c := trouver(nom)
			verifier(c != null and c.is_visible_in_tree(), nom + " affiché" + suffixe)
			if c == null: continue
			var l := (c if c is Label else c.find_children("*", "Label", true, false)[0]) as Label
			textes.append("%s%s : %s" % [nom, suffixe, l.text])
			var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			verifier(l.size.x + 1.0 >= voulu, "texte entier%s : « %s » (%d / %d)" % [suffixe, l.text, int(l.size.x), int(voulu)])
			verifier(Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0).encloses(l.get_global_rect()), "%s dans la fenêtre%s" % [nom, suffixe])
			if not c is Label: continue
			for autre: Node in c.get_parent().get_children():
				if autre == c or not (autre is Label or autre is Button) or not (autre as Control).is_visible_in_tree(): continue
				var r1 := _encre(l)
				var r2 := _encre(autre as Label) if autre is Label else (autre as Control).get_global_rect()
				verifier(not r1.grow(-1.0).intersects(r2.grow(-1.0)), "%s touche %s%s" % [nom, autre.name, suffixe])
		if DisplayServer.get_name() != "headless" and not sortie.is_empty():
			await poser(40)
			verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [capture, taille.x, taille.y])) == OK, "capture" + suffixe)

## Rectangle réellement écrit d'un texte (sa boîte est souvent plus large).
func _encre(l: Label) -> Rect2:
	var r := l.get_global_rect()
	var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x * l.get_global_transform().get_scale().x
	if large >= r.size.x: return r
	var x := r.position.x
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: x = r.end.x - large
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: x += (r.size.x - large) / 2.0
	return Rect2(x, r.position.y, large, r.size.y)

func texte(nom: String) -> String:
	var l := trouver(nom) as Label
	return l.text if l != null else ""

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre_moteur()
	app._navigate("Recrutement")
	await poser(20)
	# Achat qui tient dans la saison suivante alors que celle en cours est pleine.
	NegoB.ouvrir(app, str(choix.premier.id), "recruit", str(choix.premier.affaire))
	await attendre_moteur()
	await ecran("achat-accepte", ["NegoDonnantSalaires"])
	verifier(texte("NegoDonnantSalaires").contains("il restera"), "ce qui restera : " + texte("NegoDonnantSalaires"))
	var signer := trouver("NegoDonnantSigner") as Button
	verifier(signer != null and not signer.disabled, "signature ouverte")
	# Achat trop cher : refusé, la saison et ce qui manque sont dits.
	NegoB.ouvrir(app, str(choix.second.id), "recruit", str(choix.second.affaire))
	await attendre_moteur()
	await ecran("achat-refuse", ["NegoDonnantSalaires", "NegoDonnantHorsSalaires"])
	verifier(texte("NegoDonnantSalaires").contains("il manque"), "ce qui manque : " + texte("NegoDonnantSalaires"))
	signer = trouver("NegoDonnantSigner") as Button
	verifier(signer != null and signer.disabled, "signature fermée")
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = taille
		app._render(false)
		await poser(30)
		var pastille := trouver("NegoDonnantHorsSalaires")
		var demande := trouver("NegoDonnantRallonge") as Button
		verifier(pastille != null and demande != null, "pastille et demande au conseil à %d" % taille.x)
		if pastille == null or demande == null: continue
		verifier(not pastille.get_global_rect().intersects(demande.get_global_rect()), "pastille et demande séparées à %d : %s / %s" % [taille.x, pastille.get_global_rect(), demande.get_global_rect()])
		textes.append("Demande à %d : %s" % [taille.x, demande.text])
	# Signature du premier : l'accord conclu dit la masse de la saison d'arrivée.
	NegoB.ouvrir(app, str(choix.premier.id), "recruit", str(choix.premier.affaire))
	await attendre_moteur()
	app._command("nego_signer", {"cle": str(choix.premier.cle)})
	await attendre_moteur()
	app.management_ui.erase("nego_donnant")
	app._render(false)
	await poser(10)
	await ecran("recrutement", ["BaseSalairesLibres", "BaseSalairesSuivants"])
	app._navigate("Finances")
	await poser(20)
	load("res://ui/immersive08/finance_canvas.gd")._open_wages(app, false)
	await poser(20)
	await ecran("finances-salaires", ["FinanceWagesBudgetDetail", "FinanceWagesBudgetValue"])
	print("SALAIRES_SAISON " + JSON.stringify({"controls": controles, "failures": echecs, "textes": textes}))
	app._close(0 if echecs.is_empty() else 1)
