extends SceneTree
# Fenêtre de détail d'une rencontre (choix 45 de Léo) montée seule, sans carrière : rien d'inventé (pas de frise sans
# essais datés, pas de score au fil du match s'il ne se déduit pas), tout tient dans la fenêtre et à l'écran, aucun texte
# coupé à 1280 × 720, 1920 × 1080 et 2560 × 1440, essais empilés sans se recouvrir.
var Fenetre: GDScript  # chargé après le démarrage du moteur, comme les autres suites
var failures: Array[String] = []
var checks := 0
var app: Control
var fermetures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func stats(goals: int, conversions: int, essais: int) -> Dictionary:
	return {"conversions": conversions, "conversionAttempts": essais, "goals": goals, "goalAttempts": goals,
		"scrumsWon": 6, "scrums": 7, "lineoutsWon": 11, "lineouts": 13, "penalties": 9, "yellows": 1}

## Match joué : sept essais, dont des minutes voisines, avec ou sans marqueurs connus.
func donnees(noms: bool, buts: int = 0) -> Dictionary:
	var essais: Array = []
	var camps := [0, 1, 0, 0, 1, 0, 0]
	var minutes := [9, 14, 21, 23, 55, 72, 79]
	for i in camps.size():
		var nom := "Damien Arakawa-Delmas" if noms else ""
		essais.append({"minute": minutes[i], "side": camps[i], "nom": nom,
			"joueur": {"id": "p%d" % i, "name": nom, "age": 24} if noms else {}})
	return {"calque": "EssaiFenetre", "cadre": "EssaiCadre", "croix": "EssaiCroix", "fermer": func(): fermetures += 1,
		"comp_nom": "Championnat du Japon, première division", "phase": "Journée 12",
		"dom": {"nom": "Union Sportive des Grandes Vallées", "brut": {}, "lieu": "Domicile", "rang": "3e"},
		"ext": {"nom": "Club Athlétique du Littoral", "brut": {}, "lieu": "Extérieur", "rang": "11e"},
		"joue": true, "score": [35 + buts * 3, 14], "code": "V", "tries": [5, 2],
		"stats": [stats(buts, 5, 5), stats(0, 2, 2)], "essais": essais,
		"date": "samedi 12 décembre 2026", "lieu": "Stade des Grandes Vallées"}

func dans(zone: Rect2, controle: Control) -> bool:
	return zone.grow(2.0).encloses(controle.get_global_rect())

func verifier(label: String, calque: Control) -> void:
	var ecran := Rect2(Vector2.ZERO, app.get_viewport_rect().size)
	var cadre := calque.find_child("EssaiCadre", true, false) as Control
	check(cadre != null and dans(ecran, cadre), label + " : la fenêtre tient à l'écran " + str(cadre.get_global_rect() if cadre != null else null))
	if cadre == null: return
	var zone := cadre.get_global_rect()
	var dehors: Array[String] = []
	var coupes: Array[String] = []
	for texte: Label in cadre.find_children("*", "Label", true, false):
		if not texte.is_visible_in_tree(): continue
		if not dans(zone, texte): dehors.append(texte.text)
		var police := texte.get_theme_font("font")
		var large := police.get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, texte.get_theme_font_size("font_size")).x
		if large > texte.size.x + 1.5: coupes.append("%s (%d > %d)" % [texte.text, large, texte.size.x])
	check(dehors.is_empty(), label + " : aucun texte hors de la fenêtre " + str(dehors))
	check(coupes.is_empty(), label + " : aucun texte coupé " + str(coupes))
	for bouton: Button in cadre.find_children("*", "Button", true, false):
		check(dans(zone, bouton), label + " : bouton dans la fenêtre " + str(bouton.name))
	var frise := cadre.find_child("RencontreFrise", true, false)
	if frise == null: return
	var pieces: Array = frise.find_children("RencontreM*", "", true, false) + frise.find_children("RencontreVisage*", "", true, false) + frise.find_children("RencontreScoreFil*", "", true, false)
	var recouvrements: Array[String] = []
	for i in pieces.size():
		for j in range(i + 1, pieces.size()):
			var a: Rect2 = (pieces[i] as Control).get_global_rect()
			var b: Rect2 = (pieces[j] as Control).get_global_rect()
			# Les noms dépassent de 3 unités de chaque côté de leur colonne : seule une vraie superposition compte.
			if a.grow_individual(-4, -2, -4, -2).intersects(b.grow_individual(-4, -2, -4, -2)): recouvrements.append("%s / %s" % [pieces[i].name, pieces[j].name])
	check(recouvrements.is_empty(), label + " : les essais ne se recouvrent pas " + str(recouvrements))

func ouvrir(d: Dictionary) -> Control:
	var calque: Control = Fenetre.construire(app, d)
	await settle()
	return calque

func compte(calque: Control, motif: String) -> int:
	return calque.find_children(motif, "", true, false).size()

## Sous le nom du club : chaque essai garde sa minute, ou compte dans le « +N ».
func minutes_en_tete(label: String, calque: Control, attendu: int) -> void:
	var total := 0
	var sans_minute: Array[String] = []
	for ligne: Label in calque.find_children("RencontreEssai_*", "", true, false):
		if ligne.text.begins_with("+"): total += int(ligne.text)
		elif ligne.text.ends_with("'"): total += 1
		else: sans_minute.append(ligne.text)
	check(total == attendu and sans_minute.is_empty(), label + " : %d essais comptés sur %d sous le club, sans minute : %s" % [total, attendu, sans_minute])

func taille_ecran(taille: Vector2i) -> void:
	root.size = taille
	root.content_scale_size = taille
	await settle(8)

## Écran redimensionné fenêtre ouverte : recomposée à la bonne taille, ou refermée si l'appelant ne sait pas la refaire.
func redimensionnement() -> void:
	await taille_ecran(Vector2i(1920, 1080))
	var d := donnees(true)
	d.refaire = func(): Fenetre.construire(app, d)
	await ouvrir(d)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		await taille_ecran(taille)
		var calque := app.get_node_or_null("EssaiFenetre") as Control
		var label := "redimensionnée en %d × %d" % [taille.x, taille.y]
		check(calque != null, label + " : toujours ouverte")
		if calque == null: return
		verifier(label, calque)
		var cadre := (calque.find_child("EssaiCadre", true, false) as Control).get_global_rect()
		check(cadre.get_center().distance_to(app.get_viewport_rect().size / 2.0) < 30.0 and cadre.size.x > taille.x * .55, label + " : centrée et à sa taille " + str(cadre))
	d.erase("refaire")
	await ouvrir(d)
	fermetures = 0
	await taille_ecran(Vector2i(1920, 1080))
	check(fermetures == 1, "Sans recomposition possible, l'écran redimensionné la ferme")
	# Lien cliqué dans la fenêtre : la page d'origine part avant le retour du clavier (aucune erreur du moteur).
	Fenetre.retirer(app, "EssaiFenetre")
	var origine := Button.new()
	app.add_child(origine)
	origine.grab_focus()
	await ouvrir(donnees(true))
	Fenetre.retirer(app, "EssaiFenetre")
	app.remove_child(origine)
	await settle()
	origine.free()

func run() -> void:
	Fenetre = load("res://ui/fenetre_rencontre.gd")
	if Fenetre == null or not Fenetre.can_instantiate():
		printerr("FAIL: la fenêtre ne se charge pas")
		return quit(1)
	app = Control.new()
	root.add_child(app)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.mode = Window.MODE_WINDOWED
		root.size = taille
		root.content_scale_size = taille
		app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await settle()
		var label := "%d × %d" % [taille.x, taille.y]
		var calque: Control = await ouvrir(donnees(true))
		verifier(label + " avec marqueurs", calque)
		check(compte(calque, "RencontreMarque_*") == 7, label + " : une pastille par essai")
		check(compte(calque, "RencontreVisage_*") == 7 and compte(calque, "RencontreMarqueur_*") == 7, label + " : visage et nom de chaque marqueur")
		check(compte(calque, "RencontreScoreFil_*") == 7, label + " : sans pénalité ni drop, le score suit chaque essai")
		check(calque.find_child("RencontreStats", true, false) != null and calque.find_child("CompetitionFixtureResult", true, false) != null, label + " : statistiques et résultat")
		calque = await ouvrir(donnees(false, 2))
		verifier(label + " sans marqueurs", calque)
		check(compte(calque, "RencontreMarque_*") == 7 and compte(calque, "RencontreVisage_*") == 0 and compte(calque, "RencontreMarqueur_*") == 0, label + " : marqueurs inconnus, rien d'inventé")
		check(compte(calque, "RencontreScoreFil_*") == 0, label + " : avec des pénalités, aucun score au fil du match")
		# Essai de pénalité (loi 8) : nommé, sans visage, 7 points à sa ligne et au fil du score ; ses six voisins 5 points.
		var penalite := donnees(true)
		penalite.essais[2].merge({"nom": Fenetre.ESSAI_PENALITE, "joueur": {}, "penalite": true}, true)
		penalite.stats = [stats(0, 1, 5), stats(0, 0, 2)]
		penalite.stats[0]["penaltyTries"] = 1
		penalite.score = [27, 10]
		calque = await ouvrir(penalite)
		verifier(label + " essai de pénalité", calque)
		check(compte(calque, "RencontreMarque_*") == 7 and compte(calque, "RencontreVisage_*") == 6, label + " : essai de pénalité sans visage")
		var textes: Array = calque.find_children("*", "Label", true, false).map(func(l: Label): return l.text)
		check(textes.has("DONT ESSAIS DE PÉNALITÉ") and textes.any(func(x: String): return x.contains("énalité") and x.ends_with("21'")), label + " : essai de pénalité nommé, avec sa minute et sa ligne")
		check(compte(calque, "RencontreScoreFil_*") == 7, label + " : essai de pénalité à 7 points au fil du score")
		# Avec un drop en plus : une ligne de plus, la fenêtre tient toujours.
		penalite.stats[0].merge({"goals": 1, "goalAttempts": 1, "drops": 1, "dropAttempts": 1}, true)
		penalite.score = [30, 10]
		calque = await ouvrir(penalite)
		verifier(label + " essai de pénalité et drop", calque)
		# Treize essais d'un même camp : les noms se raccourcissent sans jamais être coupés.
		var fleuve := donnees(true)
		fleuve.essais = range(13).map(func(i: int): return {"minute": 3 + i * 6, "side": 0, "nom": "Julien Pelletier", "joueur": {"id": "q%d" % i, "name": "Julien Pelletier", "age": 25}})
		calque = await ouvrir(fleuve)
		verifier(label + " treize essais d'un camp", calque)
		minutes_en_tete(label, calque, 13)
		# Nom composé long, 13 essais : jamais coupé ni abrégé, et aucune minute perdue sous le nom du club.
		var compose := "Jean-Baptiste PELLEGRINI-ARNOULD"
		fleuve.essais = range(13).map(func(i: int): return {"minute": 3 + i * 6, "side": 0, "nom": compose, "joueur": {"id": "r%d" % i, "name": compose, "age": 25}})
		calque = await ouvrir(fleuve)
		verifier(label + " treize essais, nom composé", calque)
		minutes_en_tete(label + " nom composé", calque, 13)
		var abreges: Array = calque.find_children("RencontreMarqueur_*", "", true, false).map(func(l: Label): return l.text).filter(func(t: String): return t.ends_with("."))
		check(abreges.is_empty() and calque.z_index >= 10, label + " : nom entier sur la frise, fenêtre au-dessus des (i) " + str(abreges.slice(0, 3)))
		var sans_essais := donnees(false)
		sans_essais.essais = []
		calque = await ouvrir(sans_essais)
		verifier(label + " sans essais datés", calque)
		check(calque.find_child("RencontreFrise", true, false) == null and calque.find_child("RencontreStats", true, false) != null, label + " : sans essais datés, pas de frise")
		var a_jouer := donnees(false)
		a_jouer.merge({"joue": false, "score": [], "code": "", "tries": [], "stats": [], "essais": []}, true)
		var action := Button.new()
		action.name = "EssaiPreparer"
		action.text = "PRÉPARER LE MATCH  →"
		a_jouer.actions = [action]
		calque = await ouvrir(a_jouer)
		verifier(label + " à jouer", calque)
		check(calque.find_child("RencontreAttente", true, false) != null and calque.find_child("EssaiPreparer", true, false) != null and calque.find_child("RencontreStats", true, false) == null, label + " : match à jouer, son action et aucun chiffre")
		(calque.find_child("EssaiCroix", true, false) as Button).pressed.emit()
		Fenetre.retirer(app, "EssaiFenetre")
	check(fermetures == 3, "La croix ferme la fenêtre")
	await redimensionnement()
	print("FENETRE RENCONTRE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	quit(0 if failures.is_empty() else 1)
