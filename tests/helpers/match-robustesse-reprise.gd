extends RefCounted

const Pages = preload("res://ui/immersive08/avant_match_pages.gd")
const AvantMatch = preload("res://ui/immersive08/match_avant.gd")

static func _dialogue(app: Control, titre: String) -> AcceptDialog:
	for enfant in app.get_children():
		if enfant is AcceptDialog and enfant.visible and enfant.title == titre:
			return enfant
	return null

static func _verifier_panneaux_reconnexion(suite: SceneTree, vue: Control, original: Dictionary) -> void:
	var app: Control = suite.app
	var equipe: Control = vue.equipe
	var regie: Node = vue.regie
	# Une réponse de pause a été perdue. Le profil ancien revient avec le même match en pause.
	app.waiting = true
	equipe.ouvrir()
	equipe.fermer()
	suite.check(equipe._veut_reprise, "Équipe a demandé une reprise pendant l’attente du moteur")
	vue._pause_voulue = -1
	vue._pause_clic = true
	vue._reprise_en_route = true
	vue._reprendre_apres = true
	regie._pause_tiroir = true
	regie._consigne_bonus = {"etape": "reprise", "reprendre": true, "essais": 0}
	var recharge := original.duplicate()
	recharge.live = original.live.duplicate()
	recharge.live.merge({"paused": true, "atBreak": false}, true)
	recharge.meta = original.meta.duplicate()
	recharge.meta.matchResumeNotice = {"kind": "en-match"}
	var commande: String = app.last_command
	var pauses: int = app.bridge.sent_commands.count("pause")
	app.last_command = "snapshot"
	app.set("_reconnexion_en_cours", true)
	await app._receive_model(recharge)
	suite.check(app.contextual_director.view == vue and not app.waiting, "La reconnexion rafraîchit le direct déjà ouvert")
	suite.check(not equipe._veut_reprise, "La réponse de reconnexion efface la reprise différée d’Équipe")
	suite.check(vue._pause_voulue == 0 and not vue._pause_clic and not vue._reprise_en_route and not vue._reprendre_apres,
		"La réponse de reconnexion efface les demandes différées du direct")
	suite.check(not regie._pause_tiroir and regie._consigne_bonus.is_empty(), "La réponse efface les reprises du tiroir et de la consigne bonus")
	regie.tiroir_ferme()
	await suite.process_frame
	await suite.process_frame
	suite.check(app.model.live.paused and app.bridge.sent_commands.count("pause") == pauses,
		"Le match rechargé reste en pause, sans commande automatique")
	app.last_command = commande
	app.model = original
	app.contextual_director.sync()

static func verifier(suite: SceneTree, model: Dictionary) -> void:
	var app: Control = suite.app
	suite.root.gui_embed_subwindows = true
	var ecran := AvantMatch.new()
	var page := Pages.construire(ecran, app, model, "delegation")
	suite.root.add_child(page)
	var verrou := page.find_child("MatchPastille_lock", true, false) as Control
	suite.check(verrou != null and verrou.tooltip_text.contains("valider") and verrou.accessibility_name == verrou.tooltip_text,
		"La délégation annonce quand le résultat devient définitif")
	if verrou != null:
		var libelles := verrou.find_children("*", "Label", true, false)
		suite.check(libelles.any(func(l: Label): return l.text.to_lower().contains("validation")), "La condition est lisible sans survol")
	page.queue_free()
	ecran.free()

	var vue: Control = app.contextual_director.view
	var original: Dictionary = app.model
	for ancien: bool in [true, false]:
		var valeur := original.duplicate()
		valeur.meta = original.meta.duplicate()
		valeur.meta.matchResumeNotice = {"kind": "en-match"} if ancien else null
		app.model = valeur
		vue.ouvrir_menu()
		var quitter := vue.menu.find_child("MatchMenuQuitter", true, false) as Button
		var precision := quitter.find_child("Precision", true, false) as Label if quitter != null else null
		var attendu := "minute enregistrée" if ancien else "coup d’envoi"
		suite.check(precision != null and precision.text.contains(attendu), "Menu du match : " + attendu)
		vue.fermer_menu(false)
		app.request_quit()
		var confirmation := _dialogue(app, "Quitter pendant le match")
		suite.check(confirmation != null and confirmation.dialog_text.contains(attendu), "Fermeture de la fenêtre : " + attendu)
		if confirmation != null:
			confirmation.hide()
			confirmation.canceled.emit()
	app.model = original
	await _verifier_panneaux_reconnexion(suite, vue, original)

	# Rupture du transport du profil isolé : le pont libère son propre processus et signale l'arrêt.
	app.bridge._transport_error("Interruption du moteur pendant le direct")
	var alerte := _dialogue(app, "Ta décision n'a pas été appliquée")
	suite.check(app.connection_error and app.bridge.child_pid <= 0, "Le processus du moteur est arrêté")
	suite.check(app.timer.is_stopped(), "L’horloge du direct est arrêtée avec le moteur")
	suite.check(alerte != null and alerte.get_ok_button().text == "Relancer", "L’alerte du direct propose la reconnexion")
	var erreur: String = app.last_error
	# Une minute est due immédiatement pour les deux modes de présentation du même match.
	var en_jeu := original.duplicate()
	en_jeu.live = original.live.duplicate()
	en_jeu.live.paused = false
	app.model = en_jeu
	var regie: Node = vue.regie
	regie._live = en_jeu.live
	regie.etat = regie.INTER
	regie._retenu = {}
	regie.arret = {}
	regie._tiroir = false
	regie._passer = true
	regie._demande = false
	regie._process(regie.ECHEANCE_ERREUR)
	suite.check(app.last_error == erreur and _dialogue(app, "Ta décision n'a pas été appliquée") == alerte,
		"La régie en temps forts conserve l’alerte quand la minute est due")
	var terrain: Control = app.match_screen
	app.match_screen = null
	app._live_tick()
	app._rythme_ecoule = 4.0
	app._live_tick()
	app.match_screen = terrain
	app.model = original
	suite.check(app.last_error == erreur and _dialogue(app, "Ta décision n'a pas été appliquée") == alerte,
		"L’horloge du direct d’origine conserve l’alerte quand la minute est due")
	if alerte == null or alerte.get_ok_button().text != "Relancer": return
	suite.check(alerte.confirmed.is_connected(app.reconnect), "Le bouton de l’alerte appelle la reconnexion")
	# Laisser l’alerte intégrée recevoir le focus avant d’envoyer le clavier à la racine.
	await suite.process_frame
	for pressee: bool in [true, false]:
		var echap := InputEventKey.new()
		echap.keycode = KEY_ESCAPE
		echap.pressed = pressee
		suite.root.push_input(echap, true)
	var bandeau := app.find_child("ContextualReconnect", true, false) as Button
	var accessible: bool = await suite.attendre(func():
		return _dialogue(app, "Ta décision n'a pas été appliquée") == null and is_instance_valid(bandeau) and bandeau.is_visible_in_tree())
	suite.check(accessible and app.connection_error and not app.closing, "Échap ferme l’alerte et laisse Relancer dans le bandeau d’erreur")
	suite.check(not is_instance_valid(vue.menu) or not vue.menu.visible, "Échap ne fait pas passer le menu du match devant Relancer")
	if not accessible: return
	app.request_quit()
	var fermeture := _dialogue(app, "Quitter pendant le match") as ConfirmationDialog
	suite.check(fermeture != null and not app.closing, "La fermeture normale reste disponible pendant la panne")
	if fermeture == null: return
	fermeture.get_cancel_button().pressed.emit()
	bandeau.pressed.emit()
	var reprise: bool = await suite.attendre(func(): return app.bridge.child_pid > 0 and not app.waiting and not app.connection_error)
	suite.check(reprise and app.bridge.last_response_ok and app._live().is_empty() and app.model.get("next") is Dictionary,
		"Relancer rouvre la carrière de test avant le coup d’envoi")
	suite.check(reprise and not app.timer.is_stopped(), "La reconnexion a remis l’horloge du direct en service")
