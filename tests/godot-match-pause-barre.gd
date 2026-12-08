extends SceneTree
## Barre de pause du match (choix C de Léo, 08/12/2026) dans le vrai direct 2D, avec de vraies entrées (touches et clics
## poussés dans la fenêtre, jamais `pressed.emit()`) : Échap met en pause et ouvre « PAUSE » + sept boutons dans l'ordre
## (Reprendre doré, Équipe, Consignes, Cris, Vitesse, Réglages, Quitter rouge « ↺ coup d'envoi ») sur fond anthracite
## satiné ; Espace et Échap reprennent ; T et « Équipe » ouvrent la fenêtre Équipe ; « Consignes » et « Cris » ouvrent
## leurs fenêtres, match en pause ; ← → passent d'un bouton à l'autre, ↑ ↓ règlent la vitesse ; ◂ ▸ et le bouton
## Vitesse ; Réglages puis retour à la barre ; Quitter s'arme sans fermer ; clic à côté = reprise ; « Confier la fin »
## dans la même barre ; 2560, 1920, 1280 : rien de coupé, barre en bas dans l'écran, « PAUSE » au-dessus.
const PETIT := Vector2i(1280, 720)
const ConsignesFenetre = preload("res://ui/contextual/match_consignes_fenetre.gd")
const Satin = preload("res://ui/contextual/match_menu_joueur.gd")
const Charte = preload("res://ui/charte.gd")
const ORDRE := ["MatchMenuReprendre", "MatchMenuEquipe", "MatchMenuConsignes", "MatchMenuCris", "MatchMenuVitesse", "MatchMenuReglages", "MatchMenuQuitter"]
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_CAPTURES_PAUSE")
var carrieres := OS.get_environment("CD_PAUSE_CARRIERES")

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

func vue() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null

func live() -> Dictionary:
	var l: Variant = app.model.get("live")
	return l if l is Dictionary else {}

func en_pause() -> bool:
	return bool(live().get("paused", false))

func regie() -> Node:
	var v := vue()
	return v.regie if is_instance_valid(v) else null

func vue_2d() -> bool:
	var r := regie()
	return r != null and r.etat == r.INTER and is_instance_valid(r.between) and r.between.is_visible_in_tree()

func menu() -> Control:
	var v := vue()
	return v.menu if v != null and is_instance_valid(v.menu) else null

func menu_ouvert() -> bool:
	return menu() != null and menu().visible

func bouton(nom: String) -> Button:
	return root.find_child(nom, true, false) as Button

func causerie() -> void:
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})

func reprendre_arret() -> void:
	var r := regie()
	if r == null or r.arret.is_empty() or app.waiting or not en_pause(): return
	var reprendre: Button = r.between.find_child("MatchBetweenStopResume", true, false)
	if reprendre == null or not reprendre.is_visible_in_tree() or reprendre.disabled: return
	await clic_a(reprendre.get_global_rect().get_center())
	await wait_command()

func pause(valeur: bool) -> void:
	if en_pause() != valeur: await command("pause", {"paused": valeur})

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
	# Comme un joueur : la réponse du jeu en cours arrive avant le clic (les commandes sont grisées pendant ce temps).
	await wait_command()
	var b := bouton(nom)
	check(b != null and b.is_visible_in_tree() and not b.disabled and Rect2(Vector2.ZERO, Vector2(root.content_scale_size)).has_point(b.get_global_rect().get_center()),
		"« %s » cliquable (%s)" % [nom, "absent" if b == null else "visible %s, grisé %s, zone %s" % [b.is_visible_in_tree(), b.disabled, str(b.get_global_rect())]])
	if b != null: await clic_a(b.get_global_rect().get_center())
	await settle(6)

## Le match joue dans l'écran 2D, sans arrêt-décision ni fenêtre : prêt pour Échap.
func pret() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < limite:
		var v := vue()
		if v != null and v.fenetre_ouverte(): await touche(KEY_ESCAPE)
		if v != null and is_instance_valid(v.equipe) and v.equipe.visible: v.equipe.fermer()
		if v != null and menu_ouvert(): v.fermer_menu(true)
		await causerie()
		await reprendre_arret()
		await pause(false)
		await settle(4)
		if vue_2d() and not en_pause() and regie().arret.is_empty() and not menu_ouvert() and not app.waiting: return
	check(false, "le match rejoue dans l'écran 2D (minute %d)" % int(live().get("minute", 0)))

## Échap au clavier : la barre s'ouvre, match en pause.
func ouvrir_par_echap(moment: String) -> bool:
	await pret()
	await touche(KEY_ESCAPE)
	var ok := await until(func() -> bool: return menu_ouvert() and en_pause() and not app.waiting, 20000)
	await settle(4)
	check(ok, "%s : Échap ouvre la barre de pause, match en pause (menu %s, pause %s)" % [moment, menu_ouvert(), en_pause()])
	return ok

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
		check(false, "écran 2D du direct")
		return false
	return true

func jouer_jusqua(m: int) -> void:
	var limite := Time.get_ticks_msec() + 300000
	Engine.time_scale = 8.0
	while Time.get_ticks_msec() < limite and int(live().get("minute", 0)) < m and not live().get("finished", false):
		await causerie()
		await pause(false)
		await reprendre_arret()
		await settle(2)
	Engine.time_scale = 1.0
	await until(vue_2d, 120000)

# ------------------------------------------------------------------ contrôles de la barre

func verifier_barre(moment: String) -> void:
	var m := menu()
	if m == null: return
	var v := vue()
	var rangee: Control = m.find_child("MatchMenuColumn", true, false)
	var noms: Array = rangee.get_children().map(func(n: Node) -> String: return str(n.name)) if rangee != null else []
	check(noms == ORDRE, "%s : sept boutons dans l'ordre %s" % [moment, str(noms)])
	var titre: Label = m.find_child("MatchMenuTitle", true, false)
	check(titre != null and titre.text == "PAUSE", "%s : « PAUSE » en titre" % moment)
	var rappel: Label = m.find_child("MatchMenuMinute", true, false)
	check(rappel != null and rappel.text.contains("’") and rappel.text.contains("mi-temps"), "%s : minute et période sous « PAUSE » (%s)" % [moment, rappel.text if rappel != null else "absent"])
	check(m.find_child("MatchMenuAide", true, false) != null, "%s : « ? » des raccourcis" % moment)
	var panneau: Control = v.get("_menu_panneau")
	var satin := Satin.style_satin(true)
	var style := panneau.get_theme_stylebox("panel")
	check(style != null and style.get_script() == satin.get_script() and style.get("bg_color") == satin.get("bg_color"), "%s : fond anthracite satiné des fenêtres du match" % moment)
	var reprendre := bouton("MatchMenuReprendre")
	var fond_or := reprendre.get_theme_stylebox("normal") as StyleBoxFlat if reprendre != null else null
	check(fond_or != null and fond_or.bg_color == Charte.OR, "%s : Reprendre doré" % moment)
	var quitter := bouton("MatchMenuQuitter")
	var mot: Label = quitter.find_child("Libelle", true, false) if quitter != null else null
	var sous: Label = quitter.find_child("Precision", true, false) if quitter != null else null
	check(mot != null and mot.get_theme_color("font_color") == Charte.ROUGE, "%s : Quitter en rouge" % moment)
	check(sous != null and (sous.text.contains("coup d’envoi") or sous.text.contains("minute enregistrée")) and sous.text.begins_with("↺"), "%s : Quitter dit « ↺ coup d'envoi » (%s)" % [moment, sous.text if sous != null else "absent"])
	for nom: String in ORDRE:
		var b := bouton(nom)
		check(b != null and b.get_node_or_null("Pile/Icone") != null, "%s : « %s » a son icône" % [moment, nom])
	var vitesse := bouton("MatchMenuVitesse")
	check(vitesse != null and vitesse.find_child("MatchMenuVitesseMoins", true, false) != null and vitesse.find_child("MatchMenuVitessePlus", true, false) != null, "%s : ◂ ▸ sous Vitesse" % moment)

## Rien de coupé : barre et titre dans l'écran, barre en bas, titre au-dessus, chaque texte entier dans son bouton.
func verifier_mise_en_page(largeur: int) -> void:
	var v := vue()
	var m := menu()
	if v == null or m == null: return
	var ecran := Rect2(Vector2.ZERO, Vector2(root.content_scale_size))
	var panneau: Control = v.get("_menu_panneau")
	var titre: Control = v.get("_menu_titre")
	var barre := panneau.get_global_rect()
	check(ecran.encloses(barre), "%d : barre %s dans l'écran %s" % [largeur, str(barre), str(ecran)])
	check(barre.end.y >= ecran.size.y * 0.8, "%d : barre en bas de l'écran (%s)" % [largeur, str(barre)])
	check(absf(barre.get_center().x - ecran.size.x * 0.5) <= 2.0, "%d : barre centrée" % largeur)
	var tete := titre.get_global_rect()
	check(ecran.encloses(tete) and tete.end.y <= barre.position.y, "%d : « PAUSE » dans l'écran, au-dessus de la barre (%s / %s)" % [largeur, str(tete), str(barre)])
	var bandeau: Control = v.get("_coque_score")
	if bandeau != null: check(tete.position.y >= bandeau.get_global_rect().end.y, "%d : « PAUSE » sous le bandeau du score" % largeur)
	var coupes: Array[String] = []
	for nom: String in ORDRE:
		var b := bouton(nom)
		if b == null: continue
		var cadre := b.get_global_rect()
		if not barre.encloses(cadre): coupes.append(nom + " hors de la barre")
		var pile: Control = b.get_node_or_null("Pile")
		if pile != null and pile.get_combined_minimum_size().y > cadre.size.y + 1.0: coupes.append(nom + " trop haut")
		for n: Node in b.find_children("*", "Label", true, false):
			var l := n as Label
			if not l.is_visible_in_tree() or l.text.is_empty(): continue
			if not cadre.grow(1).encloses(l.get_global_rect()): coupes.append("%s : « %s » hors du bouton" % [nom, l.text])
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.get_minimum_size().x > l.size.x + 1.0: coupes.append("%s : « %s » tronqué" % [nom, l.text])
			if l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.get_line_count() > 2: coupes.append("%s : « %s » sur %d lignes" % [nom, l.text, l.get_line_count()])
			if l.get_theme_font_size("font_size") < 12: coupes.append("%s : « %s » sous 12 px" % [nom, l.text])
	check(coupes.is_empty(), "%d : rien de coupé %s" % [largeur, str(coupes)])

# ------------------------------------------------------------------ parcours

func run() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	await taille(Vector2i(1920, 1080), 2)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	if not await lancer("monde.json"):
		finir()
		return
	await jouer_jusqua(4)
	var v := vue()
	# 1) Échap : la barre, le match en pause, focus sur Reprendre ; Espace reprend.
	if not await ouvrir_par_echap("Échap"):
		finir()
		return
	check(app.find_child("ImmersivePauseMenu", true, false) == null, "Échap n'ouvre pas le menu de la carrière")
	verifier_barre("1920")
	check(v.get_viewport().gui_get_focus_owner() == bouton("MatchMenuReprendre"), "focus sur Reprendre")
	await touche(KEY_SPACE)
	check(await until(func() -> bool: return not menu_ouvert() and not en_pause() and not app.waiting, 20000), "Espace referme la barre et le match repart")
	# 2) Échap referme la barre ; clic Reprendre aussi ; clic à côté aussi.
	if await ouvrir_par_echap("Échap 2"):
		await touche(KEY_ESCAPE)
		check(await until(func() -> bool: return not menu_ouvert() and not en_pause() and not app.waiting, 20000), "Échap referme la barre et le match repart")
	if await ouvrir_par_echap("Reprendre"):
		await clic("MatchMenuReprendre")
		check(await until(func() -> bool: return not menu_ouvert() and not en_pause() and not app.waiting, 20000), "Reprendre : barre fermée, le match repart")
	if await ouvrir_par_echap("Clic à côté"):
		var barre: Rect2 = (v.get("_menu_panneau") as Control).get_global_rect()
		await clic_a(Vector2(barre.position.x * 0.5, barre.get_center().y))
		check(await until(func() -> bool: return not menu_ouvert() and not en_pause() and not app.waiting, 20000), "clic à côté de la barre : fermée, le match repart")
	# 3) T, puis le bouton Équipe : la fenêtre Équipe, match en pause.
	if await ouvrir_par_echap("T"):
		await touche(KEY_T)
		await settle(8)
		check(v.equipe.visible and not menu_ouvert() and en_pause(), "T depuis la barre : fenêtre Équipe, match en pause")
		await touche(KEY_ESCAPE)
		check(await until(func() -> bool: return not v.equipe.visible, 20000), "Échap ferme la fenêtre Équipe")
	if await ouvrir_par_echap("Équipe"):
		await clic("MatchMenuEquipe")
		check(v.equipe.visible and not menu_ouvert() and en_pause(), "clic Équipe : fenêtre Équipe, match en pause")
		await touche(KEY_ESCAPE)
		await until(func() -> bool: return not v.equipe.visible, 20000)
	# 4) Consignes et Cris : leurs fenêtres, match en pause.
	if await ouvrir_par_echap("Consignes"):
		await clic("MatchMenuConsignes")
		var consignes: bool = v.fenetre_ouverte() and v.fenetre_hote.find_child(ConsignesFenetre.NOM + "*", true, false) != null
		check(consignes and not menu_ouvert() and en_pause(), "clic Consignes : fenêtre des consignes, match en pause")
		await touche(KEY_ESCAPE)
		check(not v.fenetre_ouverte(), "Échap ferme les consignes")
	if await ouvrir_par_echap("Cris"):
		var banc: Node = regie().between.get_node_or_null("MatchFmBanc")
		check(banc != null and not bouton("MatchMenuCris").disabled, "Cris actif dans l'écran 2D")
		await clic("MatchMenuCris")
		check(banc != null and banc.menu_ouvert() and not menu_ouvert() and en_pause(), "clic Cris : menu des cris ouvert, match en pause")
		await touche(KEY_ESCAPE)
		check(banc == null or not banc.menu_ouvert(), "Échap ferme le menu des cris")
	# 5) Vitesse : ← → jusqu'à Vitesse, ↑ accélère, ↓ ralentit ; clic sur le bouton, ◂ et ▸.
	if await ouvrir_par_echap("Vitesse"):
		var ordre := ["lente", "normale", "rapide", "eclair"]
		for i in 4: await touche(KEY_RIGHT)
		check(v.get_viewport().gui_get_focus_owner() == bouton("MatchMenuVitesse"), "→ quatre fois : focus sur Vitesse (%s)" % str(v.get_viewport().gui_get_focus_owner()))
		await touche(KEY_LEFT)
		check(v.get_viewport().gui_get_focus_owner() == bouton("MatchMenuCris"), "← : retour sur Cris")
		await touche(KEY_RIGHT)
		var depart := str(regie().horloge)
		await touche(KEY_UP)
		check(ordre.find(str(regie().horloge)) == wrapi(ordre.find(depart) + 1, 0, 4), "↑ sur Vitesse : plus rapide (%s → %s)" % [depart, str(regie().horloge)])
		await touche(KEY_DOWN)
		check(str(regie().horloge) == depart, "↓ sur Vitesse : plus lent (%s)" % str(regie().horloge))
		check(menu_ouvert() and en_pause(), "les flèches ne ferment pas la barre")
		var valeur: Label = bouton("MatchMenuVitesse").find_child("Valeur", true, false)
		await clic("MatchMenuVitesse")
		var apres := str(regie().horloge)
		check(ordre.find(apres) == wrapi(ordre.find(depart) + 1, 0, 4), "clic Vitesse : un cran (%s → %s)" % [depart, apres])
		valeur = bouton("MatchMenuVitesse").find_child("Valeur", true, false)
		check(valeur != null and valeur.text == str(preload("res://ui/contextual/live_view_constantes.gd").VITESSES_LIBELLES.get(apres, "")), "Vitesse affichée : %s" % (valeur.text if valeur != null else "absent"))
		await clic("MatchMenuVitesseMoins")
		check(str(regie().horloge) == depart, "◂ ralentit (%s)" % str(regie().horloge))
		await clic("MatchMenuVitessePlus")
		check(str(regie().horloge) == apres, "▸ accélère (%s)" % str(regie().horloge))
		await clic("MatchMenuVitesseMoins")
		check(menu_ouvert() and en_pause(), "Vitesse ne ferme pas la barre")
		# 6) Réglages, puis retour à la barre (Échap).
		await clic("MatchMenuReglages")
		var page: Control = v.get("page")
		check(page != null and page.visible and page.find_child("MatchReglages", true, false) != null and not menu_ouvert(), "Réglages : fenêtre des réglages")
		await touche(KEY_ESCAPE)
		await settle(6)
		check(menu_ouvert() and en_pause() and not page.visible, "Échap dans les réglages : retour à la barre")
		# 7) Quitter : un premier clic arme, rien ne se ferme.
		await clic("MatchMenuQuitter")
		var sous: Label = bouton("MatchMenuQuitter").find_child("Precision", true, false)
		check(sous != null and sous.text.begins_with("Appuie encore") and not app.closing, "Quitter : un premier clic prévient, le jeu reste ouvert")
		await touche(KEY_ESCAPE)
		check(await until(func() -> bool: return not menu_ouvert() and not en_pause() and not app.waiting, 20000), "Échap après Quitter armé : la barre se ferme, le match repart")
	# 8) « Confier la fin » : la même barre, Confirmer et Annuler.
	await pret()
	v.confier_fin()
	await until(func() -> bool: return menu_ouvert() and en_pause() and not app.waiting, 20000)
	await settle(4)
	var noms_deleguer: Array = menu().find_child("MatchMenuColumn", true, false).get_children().map(func(n: Node) -> String: return str(n.name))
	check(noms_deleguer == ["MatchMenuConfirmer", "MatchMenuAnnuler"], "Confier la fin : Confirmer et Annuler dans la barre %s" % str(noms_deleguer))
	await touche(KEY_T)
	check(menu_ouvert() and not v.equipe.visible, "T ne quitte pas la confirmation")
	await clic("MatchMenuAnnuler")
	check(await until(func() -> bool: return not menu_ouvert() and not en_pause() and not app.waiting, 20000) and not live().get("finished", false), "Annuler : rien n'est confié, le match repart")
	# 9) Trois largeurs : rien de coupé, la barre rétrécit à 1280.
	var largeurs := {}
	for t: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), PETIT]:
		await pret()
		await taille(t)
		if not await ouvrir_par_echap("%d" % t.x): continue
		await settle(10)
		verifier_barre("%d" % t.x)
		verifier_mise_en_page(t.x)
		largeurs[t.x] = (v.get("_menu_panneau") as Control).size.x
		await capture("final-%d" % t.x)
		await touche(KEY_ESCAPE)
		check(await until(func() -> bool: return not menu_ouvert(), 20000), "%d : Échap ferme la barre" % t.x)
	check(largeurs.size() == 3 and float(largeurs[1280]) < float(largeurs[1920]) and float(largeurs[1920]) < float(largeurs[2560]), "la barre suit l'écran (%s)" % str(largeurs))
	print("MATCH_PAUSE_BARRE minute=%d largeurs=%s" % [int(live().get("minute", 0)), str(largeurs)])
	finir()

func finir() -> void:
	Engine.time_scale = 1.0
	print("MATCH_PAUSE_BARRE checks=%d failures=%d" % [checks, failures.size()])
	for f in failures: print("  - ", f)
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
