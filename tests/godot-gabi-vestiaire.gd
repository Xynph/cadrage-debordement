extends SceneTree
## Premier contact avec Gabi (choix de Léo du 08/12, « A puis B »), sur de vraies carrières Monde :
## - la toute première partie créée par l'écran ouvre le vestiaire, devant tout ; le guide se tait ;
## - une réponse puis « Allons-y » (vrais clics) : le Bureau, Gabi en grand sur le premier pas ;
## - une carrière suivante, ou une carrière existante rechargée : jamais de vestiaire ;
## - « Je connais la maison » : les premiers pas sont masqués.
const Entree = preload("res://ui/entry_screens.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
const PremiersPas = preload("res://guide/gabi_premiers_pas.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func settle(n := 10) -> void:
	for i in n: await process_frame
	await create_timer(.5).timeout
	for i in n: await process_frame

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

func vestiaire() -> Control:
	var scene := app.get_node_or_null("GabiVestiaire") as Control
	return scene if scene != null and not scene.is_queued_for_deletion() else null

func cliquer(nom: String) -> void:
	var noeud := app.find_child(nom, true, false) as Control
	check(noeud != null, "Bouton « %s »" % nom)
	if noeud == null: return
	var t := noeud.get_global_transform_with_canvas()
	var point: Vector2 = t * (noeud.size / 2.0)
	for appui: bool in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appui
		clic.position = point
		clic.global_position = point
		root.push_input(clic)
		await process_frame
	await settle()

func dia(t: String) -> void:
	var c: Control = app.coach
	print("DIA ", t, " route=", app.route, " vus=", c.Accueil.etat(c.profile.data), " bulle=", c._bulle.visible, " ", c._contenu.get("titre", ""), " attendu=", c._bureau_attendu, " vest=", c.vestiaire_a_l_ecran(), " pas=", c.premiers_pas_visibles(), " expanded=", c.expanded, " adj=", c._adjoint_actif(), " dialog=", c._has_dialog(app), " dit=", c.Accueil.a_dire(str(app.route), app.model, c.profile.data).get("titre", ""), " reunion=", app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene") is Dictionary, " dir=", app.contextual_director.active())

func creer() -> void:
	Entree._create(app, {"id": 0}, "world-champ")
	# Une carrière en place demande confirmation : la commande est alors jouée par la boîte.
	for enfant: Node in app.get_children():
		if enfant is ConfirmationDialog and (enfant as ConfirmationDialog).visible:
			(enfant as ConfirmationDialog).confirmed.emit(); (enfant as ConfirmationDialog).hide()
	await wait_model(); await settle()

func run() -> void:
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	root.size = Vector2i(1920, 1080); DisplayServer.window_set_size(root.size); await settle()
	check(not app._has_career() and not app.coach.profile.data.has(PremiersPas.CLE), "Profil neuf")
	await creer()
	var scene := vestiaire()
	check(scene != null, "Première partie : Gabi accueille au vestiaire")
	if scene == null:
		fin(); return
	check(scene.get_index() == app.get_child_count() - 1, "La scène est devant tout")
	var guide := app.get_node_or_null("GabiGuidage") as Control
	check(guide == null or not guide.visible, "Le guide se tait pendant la scène")
	check(not app.coach._bulle.visible and "Réception" not in app.coach.Accueil.etat(app.coach.profile.data).get("vus", []), "Aucune explication perdue sous la scène")
	await cliquer("GabiVestiaire_voyons")
	dia("avant suite")
	app.find_child("GabiVestiaire_suite", true, false).pressed.emit()
	for i in 6: dia("suite+%d" % i); await process_frame
	await settle(); dia("suite fin")
	check(vestiaire() == null, "La scène se retire")
	await ContextualFlow.settle_club_meetings(app, self, check)
	await settle()
	check(str(app.route) == "Bureau", "Rendez-vous d'arrivée finis : le Bureau, sans rien demander (" + str(app.route) + ")")
	check(not app.coach.expanded and not app.coach._bulle.visible, "Pas de second accueil de Gabi")
	guide = app.get_node_or_null("GabiGuidage") as Control
	check(guide != null and guide.visible and guide.grand, "Gabi en grand montre le premier pas")
	# L'explication du courrier n'a pas été dépensée sous la scène : elle vient à la première visite de la Réception.
	dia("avant reception"); app._navigate("Réception"); await settle(); dia("reception"); await settle(30); dia("reception2")
	var limite := Time.get_ticks_msec() + 4000
	while not app.coach._bulle.visible and Time.get_ticks_msec() < limite: await process_frame
	check(app.coach._bulle.visible and str(app.coach._contenu.get("titre", "")) == "GABI · LE COURRIER", "Après la scène, Gabi explique le courrier")
	app._navigate("Bureau"); await settle()
	app._render(); await settle()
	check(vestiaire() == null, "Jamais deux fois")
	await creer()
	check(vestiaire() == null, "Carrière suivante : pas de vestiaire")
	await ContextualFlow.settle_club_meetings(app, self, check)
	app._navigate("Bureau"); await settle()
	# « Je connais la maison » : rejoué par la scène seule.
	app.set_meta("gabi_vestiaire", true)
	app.coach.profile.data.erase(PremiersPas.CLE)
	app.coach.rencontre_au_vestiaire(); await settle()
	await cliquer("GabiVestiaire_connais")
	await cliquer("GabiVestiaire_suite")
	check(PremiersPas.etat(app.coach.profile.data).fin == "masque", "Je connais la maison : premiers pas masqués")
	guide = app.get_node_or_null("GabiGuidage") as Control
	check(guide == null or not guide.visible, "… plus de guide au Bureau")
	# Carrière existante rechargée, profil du guide vide : jamais.
	app._command("save"); await wait_model()
	app.bridge.stop()
	var until := Time.get_ticks_msec() + 6000
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < until: await process_frame
	app.queue_free(); await process_frame
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	app.coach.profile.data.erase(PremiersPas.CLE)
	app.coach.profile.data.erase("accueil")
	app._navigate("Bureau"); await settle(); await settle()
	app.coach.rencontre_au_vestiaire(); await settle()
	check(vestiaire() == null, "Ancienne carrière : pas de vestiaire")
	fin()

func fin() -> void:
	print("GABI_VESTIAIRE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)
