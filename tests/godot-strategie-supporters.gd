extends SceneTree
## Stratégie · Supporters « Le stade vu d'en haut » (profil préparé par tests/godot-strategie-supporters.cjs, vrai moteur) :
## à 1920×1080, 1280×720 et 2560×1440, rien ne défile et rien ne sort de l'écran ; plan du stade à la proportion réelle,
## six groupes, neuf actions, avis du staff en mots (aucune flèche sur les prix) ; clics réels sur une place et une action.
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
var app: Control
var sortie := OS.get_environment("CD_SUPPORTERS_OUTPUT")
var echecs: Array[String] = []
var controles := 0
var coupes := {}

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func trouver(nom: String) -> Control:
	return app.body.find_child(nom, true, false) as Control

func onglet() -> void:
	app._navigate("Stratégie")
	await poser(12)
	var pilule := trouver("StrategyTab_2") as Button
	verifier(pilule != null, "onglets de la Stratégie")
	if pilule == null: return
	pilule.pressed.emit()
	await poser(16)

func cliquer(point: Vector2) -> void:
	var survol := InputEventMouseMotion.new()
	survol.position = point
	root.push_input(survol, true)
	await process_frame
	for appui in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.position = point
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appui
		root.push_input(clic, true)
		await process_frame
	await poser(6)

## Rien ne défile ni ne sort : la page tient dans sa zone, chaque contrôle visible reste dedans.
func mesurer(taille: Vector2i) -> void:
	var nom := "%d×%d" % [taille.x, taille.y]
	var pages := trouver("StrategyPages")
	verifier(pages != null and pages.get_child_count() == 3, "pages de la Stratégie " + nom)
	if pages == null or pages.get_child_count() < 3: return
	var zone := pages.get_child(2) as ScrollContainer
	var contenu := zone.get_child(0) as Control
	verifier(contenu.get_combined_minimum_size().y <= zone.size.y + 1.0, "aucun défilement %s : %.0f pour %.0f" % [nom, contenu.get_combined_minimum_size().y, zone.size.y])
	verifier(contenu.get_combined_minimum_size().x <= zone.size.x + 1.0, "largeur tenue %s : %.0f pour %.0f" % [nom, contenu.get_combined_minimum_size().x, zone.size.x])
	var cadre := zone.get_global_rect().grow(2.0)
	var ecran := root.get_visible_rect().grow(2.0)
	verifier(ecran.encloses(zone.get_global_rect()), "la page est dans la fenêtre %s : %s / %s" % [nom, str(zone.get_global_rect()), str(ecran)])
	for controle: Control in zone.find_children("*", "Control", true, false):
		if not controle.is_visible_in_tree() or controle is ScrollBar: continue
		if controle is Label or controle is Button:
			verifier(cadre.encloses(controle.get_global_rect()), "dans la page %s : %s %s" % [nom, controle.name, str(controle.get_global_rect())])
		if controle is Label and (controle as Label).clip_text:
			var l := controle as Label
			var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			if largeur > l.size.x + 1.0:
				if not coupes.has(nom): coupes[nom] = []
				coupes[nom].append(l.text)

func capturer(nom: String) -> void:
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	await RenderingServer.frame_post_draw
	verifier(root.get_texture().get_image().save_png(sortie.path_join(nom)) == OK, "capture " + nom)

func redimensionner(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(12)
	await onglet()

func executer() -> void:
	AudioServer.set_bus_mute(0, true)
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(2560, 1440)]:
		await redimensionner(taille)
		mesurer(taille)
		await capturer("supporters-%d.png" % taille.x)
	await redimensionner(Vector2i(1920, 1080))
	var fans: Dictionary = app.model.clubLife.clubStrategy.fans
	var profil: Dictionary = fans.get("supporters", {})
	verifier(app.body.find_children("SupportersGroupe_*", "Button", true, false).size() == 6, "six groupes en lignes")
	verifier(app.body.find_children("StrategieOffre_*", "Button", true, false).size() == 9, "neuf actions en trois colonnes")
	verifier(trouver("BilletterieVisage") is TextureRect, "visage du responsable")
	# Plan : 150 places dessinées, occupées à la proportion de l'affluence, chaque groupe présent.
	var plan := trouver("BilletterieStade")
	verifier(plan != null, "plan du stade")
	if plan != null:
		var capacite := float(fans.ticketing.capacity)
		var attendues := clampi(roundi(150.0 * float(profil.crowd) / maxf(1.0, capacite)), 0, 150)
		var occupees := 0
		for s: Dictionary in profil.segments:
			var places: int = plan.call("compte", str(s.id))
			verifier(places > 0, "groupe dessiné : " + str(s.id))
			occupees += places
		verifier(occupees == attendues and plan.call("compte", "vide") == 150 - attendues, "places occupées %d (attendues %d)" % [occupees, attendues])
		var premier := str(profil.segments[0].id)
		await cliquer(plan.global_position + plan.call("centre_place", premier))
		var fenetre := PetiteFenetre.ouverte(self)
		verifier(fenetre != null and str(fenetre.name) == "SupportersFenetreGroupe", "clic sur une place : la fenêtre du groupe")
		await capturer("supporters-fenetre-groupe.png")
		if fenetre != null: PetiteFenetre.fermer_derniere(self)
		await poser(6)
	# Billetterie : un avis en mots, aucune flèche.
	for kind in ["base", "abonnement", "affiche"]:
		var avis := trouver("BilletAvis_" + kind) as Label
		verifier(avis != null and avis.text.length() > 2, "avis du staff en mots : " + kind)
		var ligne := trouver("Billetterie_" + kind)
		if ligne != null:
			for l: Label in ligne.find_children("*", "Label", true, false):
				verifier(not l.text.contains("▲") and not l.text.contains("▼"), "aucune flèche sur la ligne " + kind)
	# Une action : clic sur la carte = appliqué, débité une fois.
	var carte := trouver("StrategieOffre_community_ecoles")
	verifier(carte != null, "carte « Rencontre des écoles »")
	if carte != null:
		var avant: float = app.model.finance.cash
		await cliquer(carte.get_global_rect().position + Vector2(24, 12))
		await poser(4); await attendre_moteur()
		verifier(app.model.finance.cash == avant - 1500, "action débitée une fois : %s -> %s %s" % [avant, app.model.finance.cash, app.last_error])
	await onglet()
	mesurer(Vector2i(1920, 1080))
	await capturer("supporters-1920-apres-action.png")
	verifier(not coupes.has("1920×1080") and not coupes.has("2560×1440"), "aucun texte coupé en 1920 et 2560 : " + str(coupes))
	print("SUPPORTERS_STADE ", JSON.stringify({"controles": controles, "failures": echecs, "coupes": coupes}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
