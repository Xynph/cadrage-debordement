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

func creer() -> void:
	Entree._create(app, {"id": 0}, "world-champ")
	# Une carrière en place demande confirmation : la commande est alors jouée par la boîte.
	for enfant: Node in app.get_children():
		if enfant is ConfirmationDialog and (enfant as ConfirmationDialog).visible:
			(enfant as ConfirmationDialog).confirmed.emit(); (enfant as ConfirmationDialog).hide()
	await wait_model(); await settle()

func photo(nom: String) -> void:
	var dossier := OS.get_environment("CD_TMP_CAP")
	if dossier.is_empty(): return
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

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
	await cliquer("GabiVestiaire_suite")
	check(vestiaire() == null, "La scène se retire")
	await ContextualFlow.settle_club_meetings(app, self, check)
	await settle()
	check(str(app.route) == "Bureau", "Rendez-vous d'arrivée finis : le Bureau, sans rien demander (" + str(app.route) + ")")
	check(not app.coach.expanded and not app.coach._bulle.visible, "Pas de second accueil de Gabi")
	guide = app.get_node_or_null("GabiGuidage") as Control
	check(guide != null and guide.visible and guide.grand, "Gabi en grand montre le premier pas")
	# L'explication du courrier n'a pas été dépensée sous la scène : elle vient à la première visite de la Réception.
	app._navigate("Réception")
	var limite := Time.get_ticks_msec() + 4000
	while not app.coach._bulle.visible and Time.get_ticks_msec() < limite: await process_frame
	check(app.coach._bulle.visible and str(app.coach._contenu.get("titre", "")) == "GABI · LE COURRIER", "Après la scène, Gabi explique le courrier")
	# La flèche vers « Club » attend que cette explication (« Messages ») soit fermée.
	await create_timer(0.5).timeout
	guide = app.get_node_or_null("GabiGuidage") as Control
	check(guide != null and not guide.visible, "Aide du courrier ouverte : pas de flèche vers Club")
	await photo("aide-ouverte")
	app.coach.fermer_bulle()
	await create_timer(0.5).timeout
	check(guide != null and guide.visible and str(guide.nom_cible) == "Nav_Club" and guide.spot_visible(), "Aide fermée : la flèche montre Club (" + str(guide.nom_cible if guide != null else "") + ")")
	await photo("aide-fermee")
	var boite: Dictionary = app.model.clubLife.clubMail
	var garde: Array = boite.mails.duplicate(true)
	boite.mails = [{"id": "mail-990300", "type": "ds_staff", "categorie": "staff", "categorieLabel": "Staff", "date": str(app.model.meta.calendarToday), "status": "nouveau", "arret": false, "facultative": true, "nature": "action", "classe": "decision",
		"expediteur": "Le directeur sportif", "sujet": "Le staff : ce que j’ai réglé", "corps": "Coach, comme convenu, je me suis occupé des contrats du staff.", "ecran": "Club", "joueur": null,
		"reponses": [{"id": "ok", "libelle": "Bien reçu", "disponible": true, "effets": ""}, {"id": "econome", "libelle": "Consigne : sois plus économe", "disponible": true, "effets": ""}]}]
	app._navigate("Réception"); app._render(); await settle(20)
	app.coach.fermer_bulle()
	for message: Dictionary in load("res://ui/immersive08/reception_canvas.gd").display_order(app):
		if str(message.get("club_mail", {}).get("id", "")) == "mail-990300":
			load("res://ui/immersive08/reception_canvas.gd").ouvrir_non_lu(app, message)
	await settle(30)
	await photo("lettre-staff")
	for taille: Vector2i in [Vector2i(1280, 720)]:
		root.size = taille; DisplayServer.window_set_size(taille); app._render(); await settle(30)
		app.coach.fermer_bulle(); await settle(10)
		await photo("lettre-staff-720")
		root.size = Vector2i(1920, 1080); DisplayServer.window_set_size(root.size); await settle(20)
	boite.mails = garde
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
