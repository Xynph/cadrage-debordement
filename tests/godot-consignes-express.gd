extends SceneTree
## Consignes en un clic (bouton « Express » du direct, choix B de Léo du 07/12/2026) : allumer, changer, recliquer,
## réglage changé à la main jamais écrasé, commandes `set_consignes` reçues par le moteur (en place ou au prochain arrêt),
## match qui défile, liste fermée par ✕ / clic à côté / Échap, une seule liste avec « Cris », Espace et T inchangés,
## temps fort 3D, mi-temps, nouveau match. Un seul match préparé (godot-consignes-express.cjs), niveau « aucun » temps
## fort sauf pour le contrôle 3D, plus petite fenêtre du jeu (1280x720) sauf pour la mise en page : chaque attente porte sur un état, jamais sur
## une durée de jeu (la CI dessine en logiciel, très lentement).
## Taille minimale du jeu (project.godot) : en dessous, la bande dépasse de l'écran et un clic tombe à côté.
const PETIT := Vector2i(1280, 720)
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_CAPTURES_EXPRESS")
var carrieres := OS.get_environment("CD_EXPRESS_CARRIERES")
## Cran de chaque consigne en direct au coup d'envoi.
var depart := {}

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

func express() -> Node:
	var b := between()
	return b.get_node_or_null("MatchExpress") if b != null else null

func banc() -> Node:
	var b := between()
	return b.get_node_or_null("MatchFmBanc") if b != null else null

func bouton(nom: String) -> Button:
	return root.find_child(nom, true, false) as Button

func direct_pret() -> bool:
	var e := express()
	return e != null and is_instance_valid(e.bouton) and e.bouton.is_visible_in_tree()

func vue_2d() -> bool:
	var r := regie()
	return r != null and r.etat == r.INTER and between() != null and between().is_visible_in_tree() and direct_pret()

func temps_fort_3d() -> bool:
	var r := regie()
	return r != null and r.etat != r.INTER and r.etat != r.SORTIE and between() != null and not between().is_visible_in_tree()

func causerie() -> void:
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})

## Arrêt de jeu qui attend le joueur (carton, blessure) : « Reprendre le match », comme lui.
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
	await wait_command()
	await settle(6)

## Vrai clic de souris au milieu d'un contrôle (un bouton grisé ou couvert ne réagit pas).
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
	check(b != null and b.is_visible_in_tree() and not b.disabled and Rect2(Vector2.ZERO, Vector2(root.content_scale_size)).has_point(b.get_global_rect().get_center()), "« %s » cliquable" % nom)
	if b != null: await clic_a(b.get_global_rect().get_center())

# ------------------------------------------------------------------ crans

## Cran demandé au moteur : file du prochain arrêt, sinon en place (lu hors de l'interface testée).
func moteur(axe: String) -> String:
	var Pilotage: Script = load("res://ui/contextual/match_consignes.gd")
	var Fenetre: Script = load("res://ui/contextual/match_consignes_fenetre.gd")
	var p: Dictionary = Pilotage.pilotage(live())
	var attente: String = Fenetre.en_attente(p, axe)
	if not attente.is_empty(): return attente
	for a: Variant in Pilotage.axes(p):
		if a is Dictionary and str(a.get("id", "")) == axe: return Pilotage.cran(p, a)
	return ""

func relever() -> Dictionary:
	var crans := {}
	for c: Array in express().CONSIGNES:
		for axe: String in c[4]: crans[axe] = moteur(axe)
	return crans

func reglages(id: String) -> Dictionary:
	for c: Array in express().CONSIGNES:
		if c[0] == id: return c[4]
	return {}

func avec(base: Dictionary, ajout: Dictionary) -> Dictionary:
	var d := base.duplicate()
	for k: String in ajout: d[k] = ajout[k]
	return d

func en_envoi() -> bool:
	return express() != null and not express()._memoire().envois.is_empty()

func chrono(etape: String) -> void:
	print("CONSIGNES_EXPRESS %s fini à %d s" % [etape, Time.get_ticks_msec() / 1000])

func envoye() -> void:
	check(await until(func(): return express() != null and not en_envoi() and express()._memoire().aEnvoyer.is_empty() and str(express()._memoire().enRoute).is_empty() and not app.waiting, 120000), "consignes toutes envoyées")
	await settle(3)

## Le moteur a bien tous les crans voulus (commandes reçues).
func verifier(voulu: Dictionary, message: String) -> void:
	var ecarts: Array[String] = []
	for axe: String in voulu:
		if moteur(axe) != str(voulu[axe]): ecarts.append("%s=%s au lieu de %s" % [axe, moteur(axe), voulu[axe]])
	check(ecarts.is_empty(), "%s %s" % [message, str(ecarts)])

func ouvrir_liste() -> void:
	if not express().liste_ouverte(): await clic("MatchExpressBouton")
	await settle(10)

func fermer_liste() -> void:
	if express() != null and express().liste_ouverte(): express().fermer_liste()
	await settle(4)

## Un clic sur une ligne de la liste, sans attendre l'envoi.
func choisir(id: String) -> void:
	await ouvrir_liste()
	await clic("MatchExpress_" + id)

## Un clic sur une ligne de la liste, puis les commandes parties.
func cliquer(id: String) -> void:
	await choisir(id)
	await envoye()

## Lignes allumées de la liste ouverte.
func allumees() -> Array:
	var ids := []
	for c: Array in express().CONSIGNES:
		var ligne := bouton("MatchExpress_" + str(c[0]))
		if ligne != null and bool(ligne.get_meta("allume", false)): ids.append(c[0])
	return ids

func allumee_est(id: String, message: String) -> void:
	await ouvrir_liste()
	var voulu := [] if id.is_empty() else [id]
	check(express().allumee() == id and allumees() == voulu and str(express().bouton.get_meta("consigne", "?")) == id,
		"%s : allumée « %s », lignes %s, bouton « %s »" % [message, express().allumee(), str(allumees()), str(express().bouton.get_meta("consigne", "?"))])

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
		check(false, "le direct s'ouvre (%s)" % fichier)
		return false
	await pause(false)
	if not await until(vue_2d, 240000):
		check(false, "écran 2D du direct avec « Express » (%s)" % fichier)
		return false
	return true

## Match en pause sur l'écran 2D (sans temps fort, il y reste).
func pause_en_2d() -> bool:
	for essai in 10:
		if vue_2d() and bool(live().get("paused", false)) and regie().arret.is_empty() and not app.waiting: return true
		await causerie()
		await pause(false)
		await reprendre_arret()
		if not await until(vue_2d, 240000): break
		await pause(true)
		await settle(4)
	check(false, "écran 2D en pause (minute %d)" % int(live().get("minute", 0)))
	return false

func run() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	root.size = PETIT
	root.content_scale_size = PETIT
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	if not await lancer("monde.json"):
		finir()
		return
	chrono("coup d'envoi")
	for etape: Callable in [clics_et_liste, pendant_envoi, ordre_et_refus, arret_de_jeu, touches, trois_d, mi_temps, nouveau_match, fenetre_en_attente]:
		await etape.call()
		chrono(etape.get_method())
	finir()

## Match qui défile : allumer, changer, recliquer, réglage changé à la main, fermetures de la liste, « Cris ».
func clics_et_liste() -> void:
	depart = relever()
	var cris := bouton("MatchBetweenShouts")
	check(cris != null and express().bouton.get_parent() == cris.get_parent() and express().bouton.get_index() == cris.get_index() - 1, "« Express » dans la bande, juste avant « Cris »")
	check(not bool(live().get("paused", false)), "match qui défile")
	await ouvrir_liste()
	check(not bool(live().get("paused", false)), "ouvrir la liste ne met pas en pause")
	check(bool(express().bouton.get_meta("ouvert", false)), "bouton allumé tant que la liste est ouverte")
	await allumee_est("", "coup d'envoi")
	check(not bouton("MatchExpressBouton").disabled, "« Express » jamais grisé par la minute en route")
	await cliquer("bonus")
	check("set_consignes" in app.bridge.sent_commands, "commandes « set_consignes » parties vers le moteur")
	verifier(avec(depart, reglages("bonus")), "« Chercher le bonus » reçu par le moteur")
	await allumee_est("bonus", "après le clic")
	check(express().liste_ouverte(), "la liste reste ouverte après un clic")
	await fermer_liste()
	await pause_en_2d()
	await cliquer("points")
	verifier(avec(depart, reglages("points")), "changer : les réglages d'avant rendus, puis « Prendre les points »")
	await allumee_est("points", "après changement")
	await cliquer("points")
	verifier(depart, "recliquer : réglages d'avant")
	await allumee_est("", "après reclic")
	# Réglage changé à la main : la pastille s'éteint, aucune vieille mémoire ne l'écrase.
	var main_valeur := "moins"
	await cliquer("camp")
	verifier(avec(depart, reglages("camp")), "« Sortir de notre camp »")
	await command("set_consignes", {"axe": "piedJeu", "valeur": main_valeur})
	await settle(10)
	await allumee_est("", "réglage à la main")
	await cliquer("camp")
	verifier(avec(depart, reglages("camp")), "recliquer après le réglage à la main : « camp » de nouveau")
	await cliquer("camp")
	verifier(avec(depart, {"piedJeu": main_valeur}), "puis l'éteindre : le réglage fait à la main revient")
	await cliquer("camp")
	await command("set_consignes", {"axe": "touche", "valeur": "risquee"})
	var a_la_main := moteur("touche")
	check(a_la_main == "risquee", "touche changée à la main (%s)" % a_la_main)
	await settle(10)
	await cliquer("points")
	verifier(avec(depart, avec(reglages("points"), {"touche": a_la_main, "piedJeu": main_valeur})), "changer après un réglage à la main : il reste")
	await cliquer("points")
	verifier(avec(depart, {"touche": a_la_main, "piedJeu": main_valeur}), "éteindre : le réglage à la main reste")
	for axe: String in ["piedJeu", "touche"]:
		await command("set_consignes", {"axe": axe, "valeur": depart[axe]})
	await settle(10)
	verifier(depart, "retour aux réglages du coup d'envoi")
	# Fermetures, comme le menu « Cris ».
	await ouvrir_liste()
	await clic("MatchExpressFermer")
	await settle(6)
	check(not express().liste_ouverte() and not bool(express().bouton.get_meta("ouvert", true)), "✕ ferme la liste")
	await ouvrir_liste()
	await clic_a(Vector2(40, root.size.y - 40))
	await settle(6)
	check(not express().liste_ouverte(), "clic à côté : liste fermée")
	await ouvrir_liste()
	await touche(KEY_ESCAPE)
	var v := surface()
	check(not express().liste_ouverte(), "Échap ferme la liste")
	check(v != null and not (is_instance_valid(v.menu) and v.menu.visible), "Échap n'ouvre pas le menu du match par-dessus")
	await ouvrir_liste()
	# La liste ouverte couvre l'écran : le premier clic sur « Cris » la ferme, comme tout clic à côté.
	bouton("MatchBetweenShouts").pressed.emit()
	await settle(10)
	check(banc().menu_ouvert() and not express().liste_ouverte(), "« Cris » ouvert : la liste « Express » se ferme")
	express().ouvrir_liste()
	await settle(10)
	check(express().liste_ouverte() and not banc().menu_ouvert(), "« Express » ouvert : le menu « Cris » se ferme")
	await fermer_liste()

## Fenêtre Équipe : {rempli: axe → cran rempli, marque: axe → cran au sablier, dosages: nom → compte montré}.
func lire_fenetre() -> Dictionary:
	var r := {"rempli": {}, "marque": {}, "dosages": {}}
	var equipe: Control = surface().equipe
	for b: Button in equipe.find_children("Consigne_*_*", "Button", true, false):
		if not b.has_meta("axe"): continue
		var axe := str(b.get_meta("axe"))
		if (b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.a > 0.0: r.rempli[axe] = str(b.get_meta("valeur"))
		if b.get_node_or_null("Attente") != null: r.marque[axe] = str(b.get_meta("valeur"))
	for c: Control in equipe.find_children("*", "Control", true, false):
		if c.has_meta("parts") and c.is_visible_in_tree() and (str(c.name).begins_with("TeamDosage_") or str(c.name) == "TeamRiskBar"): r.dosages[str(c.name)] = c.get_meta("parts")
	return r

func ouvrir_consignes() -> void:
	surface().ouvrir_equipe("consignes")
	await settle(10)

## Vrai clic sur un cran de la fenêtre Équipe, puis la réponse du moteur.
func cran(axe: String, valeur: String) -> void:
	await clic("Consigne_%s_%s" % [axe, valeur])
	await wait_command()
	await settle(6)

## En attente dans le moteur, par axe.
func file_moteur() -> Dictionary:
	var Pilotage: Script = load("res://ui/contextual/match_consignes.gd")
	var d := {}
	for e: Variant in Pilotage.file_arret(Pilotage.pilotage(live())):
		if e is Dictionary and str(e.get("type", "")) == "consigne": d[str(e.axe)] = str(e.valeur)
	return d

## Cran appliqué sur le terrain (sans la file), pour tous les axes.
func en_place() -> Dictionary:
	var Pilotage: Script = load("res://ui/contextual/match_consignes.gd")
	var p: Dictionary = Pilotage.pilotage(live())
	var d := {}
	for a: Variant in Pilotage.axes(p):
		if a is Dictionary: d[str(a.id)] = Pilotage.cran(p, a)
	return d

## Pendant le jeu, un changement attend l'arrêt : la fenêtre Équipe le marque (sablier) après « Express » comme après un
## clic, le cran rempli et les dosages restent à ce qui est en place, recliquer le cran en place annule.
func fenetre_en_attente() -> void:
	# Coup d'envoi passé (avant, tout s'applique tout de suite), match en pause, rien en attente.
	if int(live().get("minute", 0)) <= 0:
		await causerie()
		await pause(false)
		Engine.time_scale = 4.0
		await until(func(): return int(live().get("minute", 0)) > 0, 120000)
		Engine.time_scale = 1.0
	await pause_en_2d()
	var base := en_place()
	for axe: String in file_moteur(): await command("set_consignes", {"axe": axe, "valeur": base[axe]})
	await settle(10)
	express()._memoire().id = ""
	express().rafraichir(true)
	check(int(live().get("minute", 0)) > 0 and file_moteur().is_empty(), "jeu commencé, rien en attente (%d, %s)" % [int(live().get("minute", 0)), str(file_moteur())])
	await ouvrir_consignes()
	var avant := lire_fenetre()
	check(avant.marque.is_empty() and avant.rempli.size() >= 6 and avant.dosages.size() == 5, "sans attente : aucun sablier (%s)" % str(avant.marque))
	surface().equipe.fermer(false)
	await settle(6)
	await cliquer("bonus")
	await fermer_liste()
	var voulu := {}
	for axe: String in reglages("bonus"):
		if str(reglages("bonus")[axe]) != str(base[axe]): voulu[axe] = str(reglages("bonus")[axe])
	check(voulu.has("rythme") and voulu.size() >= 3 and file_moteur() == voulu, "« Express » : %d changements en file (%s / %s)" % [voulu.size(), str(file_moteur()), str(voulu)])
	await ouvrir_consignes()
	var vu := lire_fenetre()
	check(vu.marque == voulu, "après « Express » : un sablier sur chaque cran en attente (%s / %s)" % [str(vu.marque), str(voulu)])
	check(vu.rempli == avant.rempli and vu.dosages == avant.dosages, "après « Express » : crans remplis et dosages inchangés (%s)" % str(vu.dosages))
	for t: Vector2i in [PETIT, Vector2i(1920, 1080)]:
		await taille(t, 12)
		root.gui_release_focus()
		await settle(6)
		await capture("final-attente-express-%d" % t.x)
	await taille(PETIT, 12)
	# Recliquer le cran en place : le moteur retire l'attente, le sablier part.
	await cran("rythme", base.rythme)
	var sans: Dictionary = voulu.duplicate()
	sans.erase("rythme")
	vu = lire_fenetre()
	check(file_moteur() == sans and vu.marque == sans, "recliquer le cran en place annule l'attente (%s / %s)" % [str(file_moteur()), str(vu.marque)])
	# Nouveau clic : de nouveau en attente ; recliquer le cran au sablier n'envoie rien.
	app.bridge.sent_commands.clear()
	await cran("rythme", "rapide")
	check(app.bridge.sent_commands.has("set_consignes"), "le clic en jeu part au moteur")
	vu = lire_fenetre()
	check(file_moteur() == voulu and vu.marque == voulu and vu.rempli == avant.rempli and vu.dosages == avant.dosages, "un clic en jeu : sablier, cran en place toujours rempli (%s)" % str(vu.marque))
	app.bridge.sent_commands.clear()
	await cran("rythme", "rapide")
	check(not app.bridge.sent_commands.has("set_consignes") and file_moteur() == voulu, "recliquer le cran en attente : rien ne part")
	for t: Vector2i in [Vector2i(1920, 1080), PETIT]:
		await taille(t, 12)
		await capture("final-attente-clic-%d" % t.x)
	# Tout annuler par la fenêtre, un clic par cran en place.
	for axe: String in voulu: await cran(axe, base[axe])
	vu = lire_fenetre()
	check(file_moteur().is_empty() and vu.marque.is_empty() and vu.rempli == avant.rempli, "tout annulé : aucun sablier (%s / %s)" % [str(file_moteur()), str(vu.marque)])
	surface().equipe.fermer(false)
	await settle(6)

## Commandes de la bande que l'envoi ne doit jamais griser.
func grisees() -> Array:
	var r := []
	for nom: String in ["MatchExpressBouton", "MatchBetweenShouts", "MatchBetweenConsignes", "MatchBetweenTeam", "MatchBetweenSettings", "MatchBetweenMore", "MatchPauseButton"]:
		var b := bouton(nom)
		if b != null and b.disabled: r.append(nom)
	return r

func remettre() -> void:
	await envoye()
	for axe: String in depart:
		if moteur(axe) != str(depart[axe]): await command("set_consignes", {"axe": axe, "valeur": depart[axe]})
	await settle(10)
	express()._memoire().id = ""
	express().rafraichir(true)
	verifier(depart, "réglages du coup d'envoi remis")

## Pendant l'envoi des consignes (match en pause, aucune minute en route) : rien de grisé, pastille immédiate, dernier
## clic gagnant, T, « Cris » et « Reprendre » utilisables, aucun refus, la main gagne.
func pendant_envoi() -> void:
	await pause_en_2d()
	await remettre()
	await choisir("bonus")
	check(en_envoi() and not app.waiting, "envoi en cours sans occuper le jeu")
	check(express().allumee() == "bonus" and allumees() == ["bonus"], "pastille allumée tout de suite (%s)" % str(allumees()))
	var vues := {}
	var images := 0
	while en_envoi() and images < 600:
		for nom: String in grisees(): vues[nom] = true
		images += 1
		await process_frame
	check(images > 10 and vues.is_empty(), "la bande ne se grise pas pendant l'envoi (%d images, %s)" % [images, str(vues.keys())])
	await envoye()
	verifier(avec(depart, reglages("bonus")), "envoi complet")
	await remettre()
	# Second clic pendant l'envoi : le dernier gagne.
	await choisir("bonus")
	check(en_envoi(), "premier envoi en cours")
	await choisir("points")
	check(express().allumee() == "points", "second clic pris tout de suite (%s)" % express().allumee())
	await envoye()
	verifier(avec(depart, reglages("points")), "le dernier clic « Express » gagne")
	await remettre()
	# Réglage à la main pendant l'envoi (menu « Cris », « Jouer au pied », même axe) : la main gagne.
	await choisir("bonus")
	await clic("MatchExpressFermer")
	await clic("MatchBetweenShouts")
	await settle(6)
	check(banc().menu_ouvert() and en_envoi(), "« Cris » s'ouvre pendant l'envoi")
	await clic("FmAjust_pied")
	await envoye()
	await settle(30)
	verifier(avec(depart, avec(reglages("bonus"), {"piedJeu": "plus"})), "la main gagne sur l'axe touché, le reste suit")
	check(str(app.last_error).is_empty(), "aucun refus (%s)" % str(app.last_error))
	await touche(KEY_ESCAPE)
	await remettre()
	# T pendant l'envoi.
	await choisir("bonus")
	await clic("MatchExpressFermer")
	var v := surface()
	var parti := en_envoi()
	for presse: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_T
		e.physical_keycode = KEY_T
		e.pressed = presse
		root.push_input(e)
		await settle(2)
	check(parti and v != null and v.equipe.visible, "T ouvre la fenêtre Équipe pendant l'envoi")
	await envoye()
	await touche(KEY_ESCAPE)
	check(v != null and not v.equipe.visible, "Échap la referme")
	verifier(avec(depart, reglages("bonus")), "envoi complet, fenêtre Équipe ouverte")
	await pause_en_2d()
	await remettre()
	# « Reprendre » pendant l'envoi.
	await choisir("ballon")
	await clic("MatchExpressFermer")
	check(en_envoi(), "envoi en cours au moment de reprendre")
	await clic("MatchPauseButton")
	check(await until(func(): return not bool(live().get("paused", true)), 60000), "« Reprendre » pris pendant l'envoi")
	await envoye()
	check(str(app.last_error).is_empty(), "aucun refus à la reprise (%s)" % str(app.last_error))
	verifier(avec(depart, reglages("ballon")), "envoi complet après la reprise")
	await pause_en_2d()
	await remettre()

## Minute en route : une consigne réglée à la main attend derrière elle, puis un choix « Express ». L'ordre des clics est
## respecté (le plus récent gagne), et un refus du moteur se voit.
func ordre_et_refus() -> void:
	await pause_en_2d()
	await remettre()
	for cas: Array in [["bonus", "piedJeu", "plus"], ["camp", "touche", "risquee"]]:
		var id: String = cas[0]
		if id == "camp":
			# Le cran voulu par « Express » est déjà en place : la consigne manuelle en file ne doit pas l'emporter.
			await command("set_consignes", {"axe": "touche", "valeur": "sure"})
		app._command("tick", {"minute": true, "temps_forts": "aucun"})
		app._command("set_consignes", {"axe": cas[1], "valeur": cas[2]})
		check(str(app.queued_action.get("command", "")) == "set_consignes", "%s : consigne à la main en file derrière la minute" % id)
		express().choisir(id)
		await envoye()
		check(moteur(cas[1]) == str(reglages(id)[cas[1]]), "%s : le choix « Express », plus récent, gagne (%s=%s)" % [id, cas[1], moteur(cas[1])])
		await remettre()
	# Refus du moteur : message habituel, pastille éteinte, réponses du jeu intactes.
	var m: Dictionary = express()._memoire()
	var vu: bool = app.bridge.last_response_ok
	var mesure: Dictionary = app.bridge.last_timing.duplicate()
	m.aEnvoyer.append(["touche", "inconnu"])
	m.envois["touche"] = "inconnu"
	await envoye()
	check(not str(app.last_error).is_empty(), "refus du moteur affiché (%s)" % str(app.last_error))
	check(app.bridge.last_response_ok == vu and app.bridge.last_timing == mesure, "la réponse discrète ne touche pas aux repères du jeu")
	await allumee_est("", "après un refus")
	await fermer_liste()
	await command("pause", {"paused": true})
	app.last_error = ""

## Au prochain arrêt de jeu le moteur applique : la pastille reste juste, sans « ⧗ ».
func arret_de_jeu() -> void:
	await cliquer("ballon")
	await fermer_liste()
	Engine.time_scale = 16.0
	var fin := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < fin and express() != null and express()._en_attente("ballon") and not live().get("finished", false):
		await causerie()
		await pause(false)
		await reprendre_arret()
		await settle(4)
	Engine.time_scale = 1.0
	if not await until(func(): return direct_pret(), 60000):
		check(false, "direct toujours là après l'arrêt de jeu")
		return
	check(not express()._en_attente("ballon"), "appliqué au prochain arrêt de jeu")
	await allumee_est("ballon", "après l'arrêt de jeu")
	check(not bool(express().bouton.get_meta("attente", true)), "plus de sablier sur le bouton")
	await fermer_liste()

## La pause demandée au clavier peut attendre la minute en cours : la réponse du moteur est attendue.
func en_pause(valeur: bool) -> bool:
	return await until(func(): return bool(live().get("paused", not valeur)) == valeur, 120000)

## Fonds DESSINÉS de la bande : la case de l'état ne passe jamais sous celle des commandes, son texte y tient entier.
func verifier_fonds(contexte: String) -> void:
	var etat: Label = between().phase
	var fonds: Array = express().bouton.get_parent().get_meta("fonds", [])
	if not etat.visible:
		check(fonds.size() == 1, "%s : état retiré, un seul fond (%s)" % [contexte, str(fonds)])
		return
	var texte := etat.get_theme_font("font").get_string_size(etat.text, HORIZONTAL_ALIGNMENT_LEFT, -1, etat.get_theme_font_size("font_size")).x
	var fin := etat.position.x + etat.get_theme_stylebox("normal").get_margin(SIDE_LEFT) + texte
	check(fonds.size() == 2 and fonds[0].end.x <= fonds[1].position.x and fin <= fonds[0].end.x,
		"%s : fonds séparés, « %s » entier (fonds %s, fin du texte %d)" % [contexte, etat.text, str(fonds), int(fin)])
	print("CONSIGNES_EXPRESS %s : état « %s », fonds %s" % [contexte, etat.text, str(fonds)])

## Espace et T gardent leur rôle, liste fermée comme ouverte ; captures liste fermée / ouverte.
func touches() -> void:
	await pause_en_2d()
	if not vue_2d():
		check(false, "écran 2D pour les touches")
		return
	root.gui_release_focus()
	await touche(KEY_SPACE)
	check(await en_pause(false), "Espace relance le match")
	await touche(KEY_SPACE)
	check(await en_pause(true), "Espace le met en pause")
	await pause_en_2d()
	await ouvrir_liste()
	await touche(KEY_SPACE)
	check(await en_pause(false) and express().liste_ouverte(), "liste ouverte : Espace relance, la liste reste")
	await touche(KEY_SPACE)
	await en_pause(true)
	await pause_en_2d()
	for t: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille(t, 12)
		await pause_en_2d()
		await fermer_liste()
		root.gui_release_focus()
		await settle(6)
		await capture("final-fermee-%d" % t.x)
		verifier_fonds("%d, consigne allumée" % t.x)
		var lien: Button = bouton("MatchBetweenShouts")
		check(express().bouton.get_theme_stylebox("normal").get_margin(SIDE_LEFT) == lien.get_theme_stylebox("normal").get_margin(SIDE_LEFT), "%d : liste fermée, « Express » habillé comme « Cris »" % t.x)
		await ouvrir_liste()
		await settle(10)
		var liste := root.find_child("MatchExpressListe", true, false) as Control
		var r: Rect2 = express().bouton.get_global_rect()
		check(liste != null and Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0).encloses(liste.get_global_rect()) and liste.get_global_rect().position.y >= r.end.y and liste.get_global_rect().position.y - r.end.y < 24.0,
			"%d : liste entière, juste sous son bouton (%s / %s)" % [t.x, str(liste.get_global_rect()) if liste != null else "?", str(r)])
		await capture("final-ouverte-%d" % t.x)
	# La bande ne bouge pas : même largeur de bouton et même état du jeu sans consigne, allumée, en attente d'envoi.
	await fermer_liste()
	var largeur: float = express().bouton.size.x
	var etat_vu: bool = between().phase.visible
	express().choisir("ballon")
	await settle(3)
	check(express().allumee().is_empty() and express().bouton.size.x == largeur and between().phase.visible == etat_vu, "éteint : bande inchangée (%d / %d)" % [int(express().bouton.size.x), int(largeur)])
	await envoye()
	express().choisir("bonus")
	await settle(3)
	check(bool(express().bouton.get_meta("attente", false)) and express().bouton.size.x == largeur and between().phase.visible == etat_vu, "en attente : bande inchangée (%d / %d, état %s)" % [int(express().bouton.size.x), int(largeur), between().phase.visible])
	verifier_fonds("2560, en attente")
	await envoye()
	express().choisir("ballon")
	await envoye()
	await taille(PETIT, 8)
	await pause_en_2d()
	await fermer_liste()
	await touche(KEY_T)
	var v := surface()
	check(v != null and v.equipe.visible, "T ouvre la fenêtre Équipe")
	await touche(KEY_ESCAPE)
	check(v != null and not v.equipe.visible, "Échap la referme")

## Temps fort 3D : la même bande sert, la liste s'y ouvre et un clic compte. Seul moment avec des temps forts.
func trois_d() -> void:
	regie().choisir_niveau("integral")
	var en_3d := false
	for essai in 8:
		if en_3d or regie() == null or live().get("finished", false): break
		await causerie()
		await pause(false)
		await reprendre_arret()
		Engine.time_scale = 8.0
		await until(func(): return temps_fort_3d() or regie() == null or bool(live().get("paused", false)), 90000)
		Engine.time_scale = 1.0
		if not temps_fort_3d(): continue
		await pause(true)
		await settle(4)
		en_3d = temps_fort_3d()
	print("CONSIGNES_EXPRESS temps fort 3D : %s, minute %d" % [en_3d, int(live().get("minute", 0))])
	check(en_3d, "temps fort 3D à l'écran")
	if en_3d:
		check(direct_pret(), "« Express » dans la bande pendant le temps fort 3D")
		await allumee_est("ballon", "en 3D")
		await cliquer("bonus")
		verifier(avec(depart, reglages("bonus")), "en 3D : clic pris en compte")
		await allumee_est("bonus", "en 3D après clic")
		await taille(Vector2i(2560, 1440), 6)
		await capture("final-3d-2560")
		await taille(PETIT, 4)
		await fermer_liste()
	regie().choisir_niveau("aucun")

## La minute ne dit pas la période : la première, arrêts de jeu compris, peut durer jusqu'à « 40+3 » et plus, et la
## causerie de mi-temps arrivait alors au milieu des clics (écran 2D remplacé par le vestiaire).
func en_seconde_periode() -> bool:
	return int(live().get("period", 1)) >= 2 and int(live().get("minute", 0)) >= 42

func mi_temps() -> void:
	var limite := Time.get_ticks_msec() + 420000
	Engine.time_scale = 16.0
	while Time.get_ticks_msec() < limite and not en_seconde_periode() and not live().get("finished", false):
		await causerie()
		await pause(false)
		await reprendre_arret()
		await settle(2)
	Engine.time_scale = 1.0
	if not await until(vue_2d, 240000):
		check(false, "écran 2D après la mi-temps (minute %d)" % int(live().get("minute", 0)))
		return
	await pause_en_2d()
	print("CONSIGNES_EXPRESS seconde mi-temps, minute %d" % int(live().get("minute", 0)))
	check(int(live().get("period", 1)) >= 2 and int(live().get("minute", 0)) >= 40, "seconde mi-temps atteinte")
	await allumee_est("bonus", "après la mi-temps")
	await cliquer("bonus")
	verifier(depart, "après la mi-temps, recliquer rend les réglages d'avant")
	await allumee_est("", "éteinte")
	await cliquer("ballon")
	await fermer_liste()

## Mémoire d'une autre rencontre, puis la même rencontre relancée : les réglages d'avant sont oubliés.
func nouveau_match() -> void:
	var memoire: Dictionary = express()._memoire()
	check(memoire.id == "ballon" and not memoire.avant.is_empty(), "mémoire remplie avant le nouveau match")
	var ancienne := str(memoire.match)
	memoire.match = "autre|rencontre"
	check(str(express()._memoire().id).is_empty() and express()._memoire().avant.is_empty() and str(express()._memoire().match) == ancienne, "autre rencontre : mémoire remise à zéro")
	# Même rencontre redonnée : le coup d'envoi efface la mémoire.
	express()._memoire().id = "ballon"
	express()._memoire().avant = {"rythme": "rapide"}
	if not await lancer("monde.json"): return
	await pause_en_2d()
	memoire = express()._memoire()
	check(str(memoire.id).is_empty() and memoire.avant.is_empty() and memoire.envois.is_empty(), "match relancé : mémoire remise à zéro (%s)" % str(memoire))
	var neuf := relever()
	await cliquer("points")
	verifier(avec(neuf, reglages("points")), "clic au nouveau match")
	await cliquer("points")
	verifier(neuf, "recliquer rend les réglages de ce match")

func finir() -> void:
	Engine.time_scale = 1.0
	print("CONSIGNES_EXPRESS checks=%d failures=%d" % [checks, failures.size()])
	for f in failures: print("  - ", f)
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
