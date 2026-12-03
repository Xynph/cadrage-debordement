extends SceneTree

const Fiche = preload("res://ui/immersive08/fiche_commune.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("INFIRMERIE FAIL · ", message)
	return ok

func attendre(etat: Callable, message: String) -> bool:
	var limite := Time.get_ticks_msec() + 120000
	while not etat.call() and Time.get_ticks_msec() < limite:
		await process_frame
	return check(etat.call(), message + " · " + str(app.last_error))

func rendez_vous() -> Dictionary:
	var scene: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
	return scene if scene is Dictionary else {}

func bouton_salle(nom: String) -> Button:
	var salle: Control = app.contextual_director.view
	if not is_instance_valid(salle) or app.contextual_director.kind != "medical": return null
	return salle.find_child(nom, true, false) as Button

func libelle(bouton: Button, texte: String) -> bool:
	return bouton.find_children("*", "Label", true, false).any(func(label: Label): return label.text == texte)

func disponibilite(id: String) -> Dictionary:
	var effectif: Array = app.model.get("squad", [])
	for joueur: Dictionary in effectif:
		if joueur.get("id") == id:
			return Fiche.disponibilite(app, joueur, "squad")
	return {}

func parcourir() -> void:
	if not await attendre(func(): return not app.model.is_empty() and not app.waiting, "Carrière Monde chargée"): return
	app.timer.stop()
	if not await attendre(func(): return bouton_salle("MedicalClose") != null and not app.waiting, "Infirmerie ouverte"): return
	check(str(app.model.get("meta", {}).get("mode")) == "world", "Carrière Monde")
	var blessure := rendez_vous()
	check(disponibilite(str(blessure.get("playerId"))).get("etat") == "blesse", "Le premier dossier est celui d’un joueur encore blessé")
	check(bouton_salle("MedicalRoomReturn_progressif") == null and bouton_salle("MedicalRoomReturn_complet") == null, "Aucun choix de reprise pour un joueur blessé")
	var protocole := bouton_salle("MedicalProtocol_standard")
	if not check(protocole != null and not protocole.disabled, "Le suivi de la blessure est disponible"): return
	protocole.pressed.emit()
	if not await attendre(func(): return not app.waiting and rendez_vous().get("completed", false), "Suivi de la blessure enregistré"): return
	bouton_salle("MedicalClose").pressed.emit()
	if not await attendre(func(): return not app.waiting and rendez_vous().get("id") != blessure.get("id"), "Dossier suivant"): return

	var reprise := rendez_vous()
	var id := str(reprise.get("playerId", ""))
	if not check(reprise.get("kind") == "medical" and disponibilite(id).get("texte") == "En reprise", "Le dossier suivant est en reprise"): return
	var progressif := bouton_salle("MedicalRoomReturn_progressif")
	var complet := bouton_salle("MedicalRoomReturn_complet")
	if not check(progressif != null and complet != null and not progressif.disabled and not complet.disabled, "Les deux choix sont cliquables"): return
	check(libelle(progressif, "REPRISE PROGRESSIVE") and libelle(complet, "RETOUR COMPLET À RISQUE"), "Libellés des deux décisions")
	progressif.pressed.emit()
	if not await attendre(func(): return not app.waiting and rendez_vous().get("completed", false), "Un clic enregistre la reprise"): return
	check(rendez_vous().get("id") == reprise.get("id") and rendez_vous().get("decision", {}).get("value") == "progressif", "Le moteur enregistre la décision sur ce rendez-vous")
	check(disponibilite(id).get("etat") == "apte", "La fiche du joueur affiche apte après la décision")
	check(bouton_salle("MedicalRoomReturn_progressif") == null and bouton_salle("MedicalRoomReturn_complet") == null, "Les choix disparaissent après la décision")
	var continuer := bouton_salle("MedicalClose")
	if not check(continuer != null and not continuer.disabled, "Continuer est disponible après la décision"): return
	continuer.pressed.emit()
	if not await attendre(func(): return not app.waiting and rendez_vous().is_empty() and not app.contextual_director.active(), "Continuer ferme l’infirmerie"): return
	var recus: Array = app.model.clubLife.clubMeetings.receipts
	check(recus.any(func(r: Dictionary): return r.id == reprise.id and r.decision.command == "medical_return" and r.decision.stage == "progressif"), "Le rendez-vous de reprise est archivé")

func run() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await parcourir()
	app.closing = true
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.destroy()
	if is_instance_valid(app.soundscape): app.soundscape.dispose()
	app.bridge.stop()
	await attendre(func(): return app.bridge.child_pid <= 0, "Moteur arrêté")
	app.queue_free()
	await process_frame
	print("Infirmerie reprise Godot · %d contrôles réussis" % (checks - failures.size()))
	quit(0 if failures.is_empty() else 1)
