extends SceneTree
## Signe « Gabi a un conseil » (choix de Léo du 30/12/2026) dans le vrai jeu, carrière Monde, au Bureau et sur l'Effectif,
## en 2560 × 1440, 1920 × 1080 et 1280 × 720 :
## - petite bulle à trois points près de la tête du médaillon seulement quand un mot attend, entière dans la barre, sans
##   toucher un texte ni un bouton ;
## - un clic dessus, un clic sur Gabi ou Entrée ouvre CE mot ; il s'éteint à la lecture et le reste sur l'écran suivant ;
## - le mot propre à un écran ne suit pas le coach ailleurs ; à l'avant-match aussi, rien en match, ni pendant la visite, ni Gabi coupé ;
## - les points bougent, sauf si les animations sont réduites.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]
const MOT := "Un mot pour toi, coach : garde des jambes pour samedi."
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

func settle(n: int = 8) -> void:
	for i in n: await process_frame
	var tween: Tween = app.coach._bulle_tween
	var until := Time.get_ticks_msec() + 2000
	while tween != null and tween.is_running() and Time.get_ticks_msec() < until: await process_frame

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_SIGNE_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print("GABI_SIGNE_CAPTURE ", nom, " ", image.get_size())
	# La publication en ligne réduit à 1280 px : deux moitiés gardent les pixels réels.
	var moities := 2 if image.get_width() > 1280 else 1
	var large := image.get_width() / moities
	for i in moities:
		image.get_region(Rect2i(i * large, 0, large, image.get_height())).save_png(dossier.path_join(nom + (["-gauche", "-droite"][i] if moities > 1 else "") + ".png"))

## Zone de Gabi en service : la barre du haut, ou la carte de l'avant-match.
func bandeau() -> Control: return app.coach._bandeau if is_instance_valid(app.coach._bandeau) else null

func signe() -> Control:
	var zone := bandeau()
	return zone.find_child("GabiSigne", true, false) if zone != null else null

func allume() -> bool:
	var s := signe()
	return s != null and s.is_visible_in_tree()

## Mot daté, comme « après le match » : il ne cède pas la place à la réplique de première visite d'un écran.
func mot(partout: bool = true) -> void:
	app.coach._attente = {"genre": "humeur", "titre": "GABI", "texte": MOT, "route": str(app.route), "partout": partout, "categorie": "consigne", "ton": "neutre"}
	app.coach._maj_indice()
	await settle()

func rien() -> void:
	app.coach.fermer_bulle()
	app.coach._attente.clear()
	app.coach._maj_indice()
	await settle()

func aller(route: String) -> void:
	app._navigate(route); await settle(12)
	if app.coach.expanded: app.coach.close()
	app.coach.fermer_bulle(); await settle()

func click_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point; motion.global_position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT; event.pressed = down
		event.position = point; event.global_position = point
		root.push_input(event, true)
		await process_frame
	await settle()

func touche(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code; ev.physical_keycode = code; ev.pressed = pressed
		root.push_input(ev)
		await process_frame
	await settle()

func lu(comment: String) -> void:
	check(app.coach._bulle.visible and str(app.coach._bulle_texte.text) == MOT, comment + " : le mot qui attendait s'ouvre")
	check(not allume(), comment + " : signe éteint dès la lecture")
	app.coach.fermer_bulle(); await settle()
	check(not allume(), comment + " : signe toujours éteint, bulle refermée")

## Le signe tient dans la barre et ne touche ni texte ni commande (Gabi mis à part).
func place(nom: String) -> void:
	var s := signe()
	if s == null: return
	var cadre := s.get_global_rect()
	# L'avant-match n'a pas la barre du haut : le signe tient alors dans la carte de Gabi.
	var cadre_hote := app.root_content.find_child("TuileGabi" if str(app.route) == "Match" else "ImmersiveTopbar", true, false) as Control
	check(cadre_hote != null, nom + " : barre ou carte de Gabi présente")
	if cadre_hote == null: return
	var barre := cadre_hote.get_global_rect()
	check(barre.encloses(cadre), "%s : signe dans la barre (%s / %s)" % [nom, cadre, barre])
	check(cadre.size.x >= 16.0 and cadre.size.x <= 48.0, "%s : signe petit mais lisible (%s)" % [nom, cadre.size])
	check(cadre.intersects(bandeau().get_global_rect()), "%s : signe contre la tête de Gabi" % nom)
	for n: Node in app.root_content.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or bandeau().is_ancestor_of(c): continue
		if not (c is BaseButton or c is LineEdit or (c is Label and not (c as Label).text.strip_edges().is_empty())): continue
		check(not c.get_global_rect().intersects(cadre), "%s : signe sur %s" % [nom, c.get_path()])

func run() -> void:
	root.size = TAILLES[1]
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	if OS.get_environment("CD_SIGNE_PHASE") == "match":
		await jour_de_match()
		return finir()
	app._command("new_career", {"club": 0, "mode": "world-champ"}); await wait_model()
	await ContextualFlow.settle_club_meetings(app, self, check)
	var coach: Control = app.coach
	load("res://guide/gabi_premiers_pas.gd").masquer(coach.profile)
	await aller("Bureau")
	# Mots que le vrai jeu met en attente sans aide du test (trace et capture, avant toute remise à zéro).
	for route: String in ["Bureau", "Effectif", "Recrutement", "Finances", "Classements"]:
		await aller(route)
		var attend: bool = not coach._attente.is_empty()
		print("GABI_SIGNE_NATUREL ", route, " attend=", attend, " signe=", allume(), " « ", str(coach._attente.get("texte", "")).left(90), " »")
		check(allume() == attend, "%s : signe allumé seulement si un mot attend vraiment" % route)
		if attend: await capture("naturel-" + route.to_lower())
	for taille: Vector2i in TAILLES:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(20)
		for route: String in ["Bureau", "Effectif"]:
			var nom := "%s-%d" % [route.to_lower(), taille.x]
			await aller(route)
			await rien()
			check(not allume(), nom + " : aucun signe sans mot en attente")
			await capture(nom + "-sans")
			await mot()
			check(allume(), nom + " : signe visible quand un mot attend")
			place(nom)
			await capture(nom + "-avec")
			var s := signe()
			if s != null:
				# Clic sur la partie du signe qui dépasse du médaillon.
				await click_at(s.get_global_rect().position + s.get_global_rect().size * Vector2(.2, .4))
				check(coach._bulle.visible, nom + " : clic sur le signe")
				await capture(nom + "-ouvert")
				await lu(nom + ", clic sur le signe")
				await capture(nom + "-lu")
	root.size = TAILLES[1]
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(TAILLES[1])
	await settle(20)
	await aller("Effectif")
	# Clic sur Gabi lui-même, puis clavier.
	await rien(); await mot()
	await click_at(bandeau().get_global_rect().get_center())
	await lu("Clic sur Gabi")
	await mot()
	bandeau().grab_focus(); await settle()
	await touche(KEY_ENTER)
	await lu("Entrée")
	# Lu ici, il ne revient pas ailleurs ; un mot propre à l'écran ne suit pas ; un mot valable partout suit jusqu'à la lecture.
	await aller("Bureau")
	check(str(coach._attente.get("texte", "")) != MOT, "Mot lu : absent de l'écran suivant")
	await rien()
	check(not allume(), "Écran suivant : signe éteint")
	await mot(false)
	check(allume(), "Mot propre au Bureau : signe au Bureau")
	await aller("Effectif")
	check(str(coach._attente.get("texte", "")) != MOT and allume() == (not coach._attente.is_empty()), "Mot propre au Bureau : il ne suit pas à l'Effectif")
	await rien(); await mot()
	await aller("Bureau")
	check(allume() and str(coach._attente.get("texte", "")) == MOT, "Mot valable partout, pas encore lu : le signe suit le coach")
	# Un mot retiré sans passer par l'indice (alerte périmée) éteint aussi le signe.
	coach._attente.clear(); await settle()
	check(not allume(), "Mot périmé : signe éteint")
	await mot()
	# Points vivants, immobiles si les animations sont réduites.
	var point := signe()
	if point != null:
		check(await bouge(point), "Les points bougent")
		app.user_preferences.data["reduced_motion"] = true; await settle()
		check(not await bouge(point), "Animations réduites : points immobiles")
		check(point.is_visible_in_tree(), "Animations réduites : le signe reste visible")
		app.user_preferences.data["reduced_motion"] = false
	# Aide en grand : Gabi parle déjà. Gabi coupé : rien.
	coach.open_help(); await settle()
	check(not allume(), "Aide ouverte en grand : aucun signe")
	coach.close(); await settle()
	coach.disable(); await settle(12)
	check(not allume(), "Gabi coupé : aucun signe")
	finir()

func finir() -> void:
	print("GABI_SIGNE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

## Hauteur des trois points suivie pendant plus d'un cycle.
func bouge(s: Control) -> bool:
	var fin := Time.get_ticks_msec() + 4500
	while Time.get_ticks_msec() < fin:
		await process_frame
		for i in 3: if absf(s.saut(i)) > .05: return true
	return false

## Phase « match » (second lancement, départ la veille du premier match), un vrai jour de match : à l'avant-match, Gabi est dans une carte à côté de liens ; puis le coup d'envoi.
func jour_de_match() -> void:
	if not await ContextualFlow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 102, "start": "veille"}): return
	if app.coach.expanded: app.coach.close()
	load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	if not await ContextualFlow.prepare_match_day(app, self, check): return
	for taille: Vector2i in TAILLES:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(20)
		await aller("Match")
		await create_timer(.8).timeout
		var nom := "avant-match-%d" % taille.x
		await rien()
		check(not allume(), nom + " : aucun signe sans mot en attente")
		await mot()
		print("GABI_SIGNE_AVANT_MATCH ", taille, " zone=", bandeau().get_path() if bandeau() != null else "aucune")
		check(allume(), nom + " : signe visible quand un mot attend")
		place(nom)
		await capture(nom)
		check(await sous_la_souris(nom), nom + " : la souris atteint le signe")
		if allume():
			await click_at(signe().get_global_rect().get_center())
			await lu(nom + ", clic sur le signe")
	# Vrai coup d'envoi, un mot en attente : aucun signe pendant le match.
	await mot()
	if not await ContextualFlow.command_wait(app, self, check, "auto_lineup"): return
	if not await ContextualFlow.command_wait(app, self, check, "begin_match"): return
	await ContextualFlow._skip_scene_talk(app, self, check)
	await settle(20)
	check(not app._live().is_empty(), "Vrai match commencé")
	await mot()
	check(not allume(), "Vrai match : aucun signe, même avec un mot en attente")
	await capture("en-match")

## Page tout juste ouverte (fondu, carte reconstruite) : attend que la souris touche vraiment le signe ; note ce qui la retenait.
func sous_la_souris(nom: String) -> bool:
	var debut := Time.get_ticks_msec()
	var retenue := {}
	while Time.get_ticks_msec() - debut < 10000:
		if allume():
			var motion := InputEventMouseMotion.new()
			motion.position = signe().get_global_rect().get_center(); motion.global_position = motion.position
			root.push_input(motion, true)
			await process_frame
			var vu := root.gui_get_hovered_control()
			if vu != null and vu == signe() and not app.coach._blocked_adjoint():
				print("GABI_SIGNE_PRET ", nom, " ", Time.get_ticks_msec() - debut, " ms, retenue=", retenue.keys())
				return true
			retenue["%s bloque=%s attente=%s" % [vu.name if vu != null else "rien", app.coach._blocked_adjoint(), app.waiting]] = true
		else:
			retenue["signe eteint : mot=%s route=%s direct=%s" % [app.coach._attente.get("genre", ""), app.route, not app._live().is_empty()]] = true
			await process_frame
	print("GABI_SIGNE_PRET ", nom, " jamais, retenue=", retenue.keys())
	return false
