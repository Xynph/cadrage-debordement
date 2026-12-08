extends SceneTree
## Joker médical (07/12/2026) : courrier du médecin → onglet du Recrutement → « Négocier » → refus puis signature ;
## sans clubLife.jokerMedical : ni onglet ni bloc. CD_JOKER_CAPTURES=<dossier> : captures aux trois tailles.
const ClubMail = preload("res://ui/club_mail.gd")
const Joker = preload("res://ui/immersive08/joker_medical_page.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_JOKER_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 10) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 90000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(14)
## Le devis du moteur arrive en différé : attendre que « Envoyer » soit posé et le moteur libre.
func wait_devis() -> void:
	var until := Time.get_ticks_msec() + 60000
	await settle(20)
	while Time.get_ticks_msec() < until:
		var bouton := found("Transfert_contrat_envoyer") as Button
		if not app.waiting and bouton != null and not bouton.disabled: break
		await process_frame
	await settle(14)
func found(id: String) -> Control:
	return app.root_content.find_child(id, true, false) as Control if is_instance_valid(app.root_content) else null
func press(id: String) -> bool:
	var control := found(id) as Button
	check(control != null and control.is_visible_in_tree() and not control.disabled, "Bouton présent · " + id)
	if control == null: return false
	control.pressed.emit()
	await settle(14)
	return true

func capturer(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	for taille: Vector2i in TAILLES:
		root.size = taille
		DisplayServer.window_set_size(taille)
		await settle(6)
		app._render(false)
		await settle(30)
		check(root.get_texture().get_image().save_png(captures.path_join("%s-%d.png" % [nom, taille.x])) == OK, "capture " + nom)

## Sans coupe : la page tient dans la fenêtre.
func tient(nom: String) -> void:
	var control := found(nom)
	check(control != null, "présent · " + nom)
	if control == null: return
	var r := control.get_global_rect()
	check(r.end.x <= root.size.x + 1 and r.end.y <= root.size.y + 1, "%s dans la fenêtre (%s, %s)" % [nom, str(r), str(root.size)])

func le(mail: Dictionary) -> Dictionary:
	for a: Dictionary in Joker.absents(app.model):
		if str(a.playerId) == str(mail.joueur): return a
	return {}

func lignes_libres() -> Array:
	var table := found("JokerTable")
	if table == null: return []
	return table.get_children().filter(func(n: Node): return str(n.name).begins_with("JokerRow_") and str(n.get_meta("verrou", "x")).is_empty())

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_worker()
	check(Joker.disponible(app.model), "règle disponible")
	var mail := {}
	for m: Dictionary in ClubMail.mails(app.model):
		if str(m.get("type", "")) == "joker_medical": mail = m
	check(not mail.is_empty() and str(mail.get("ecran", "")) == "joker", "courrier du médecin")
	if mail.is_empty(): return finir()
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle(30)
	check(found("JokerMail") != null, "bloc du blessé sous la lettre")
	await capturer("courrier")
	await press("InboxClubMailOpen")
	check(app.route == "Recrutement" and found("JokerTable") != null, "le courrier mène à l’onglet")
	var blesse := found("JokerBlesse")
	check(blesse != null and str(blesse.get_meta("player_id", "")) == str(mail.joueur), "onglet ouvert sur le blessé du courrier")
	for nom: String in ["JokerAbsents", "JokerTable", "JokerFrise", "JokerTuileDossier", "MarketTabJoker"]: tient(nom)
	await capturer("onglet")
	# Candidats verrouillés (posés sur la copie affichée) : grisés, pastille courte, pas de « Négocier ».
	var intact: Dictionary = app.model.clubLife.jokerMedical.duplicate(true)
	for a: Dictionary in Joker.absents(app.model):
		if str(a.playerId) != str(mail.joueur): continue
		for i in mini(3, a.candidats.size()): a.candidats[i].verrou = ["plafond", "non_forme", "refus_club"][i]
	app._render(false)
	await settle(20)
	var premier := str(le(mail).candidats[0].playerId).replace(":", "_").replace(".", "_")
	check(found("JokerVerrou_" + premier) != null and found("JokerNegocier_" + premier) == null, "candidat verrouillé")
	await capturer("verrous")
	app.model.clubLife.jokerMedical = intact
	app._render(false)
	await settle(20)
	var libres := lignes_libres()
	check(not libres.is_empty(), "au moins un candidat libre de verrou")
	if libres.is_empty(): return finir()
	# Un joueur sans club : aucun refus de club possible.
	var cible := {}
	var le_blesse := le(mail)
	for c: Dictionary in le_blesse.get("candidats", []):
		if c.get("verrou") == null and c.get("clubName") == null:
			cible = c
			break
	check(not cible.is_empty(), "un candidat sans club")
	if cible.is_empty(): return finir()
	var cle := str(cible.playerId).replace(":", "_").replace(".", "_")
	await press("JokerNegocier_" + cle)
	await wait_devis()
	var grille := found("Transfert_contrat_grille")
	check(grille != null and found("Transfert_contrat_carte_fin") != null, "discussion de contrat ouverte sur le joker")
	check(found("Transfert_contrat_carte_duree") == null and found("Transfert_contrat_sujet_clause") == null and found("Transfert_contrat_carte_role") == null, "ni durée, ni clause, ni rôle")
	var envoi := found("Transfert_contrat_envoyer") as Button
	check(envoi != null and not envoi.disabled and int(envoi.get_meta("salaire", 0)) == int(cible.salaire), "la demande est proposée (%s)" % str(app.last_error))
	if envoi == null: return finir()
	for nom: String in ["Transfert_contrat_discussion", "Transfert_contrat_recap"]: tient(nom)
	await capturer("negociation")
	await wait_devis()
	await press("Transfert_contrat_envoyer")
	await wait_worker()
	check(found("Transfert_accord_signer") != null and found("Transfert_accord_fin") != null, "accord à signer avec la date de fin (%s)" % str(app.last_error))
	await capturer("accord")
	await press("Transfert_accord_signer")
	await wait_worker()
	check(found("Transfert_accord_recrutement") != null, "joker signé (%s)" % str(app.last_error))
	await press("Transfert_accord_recrutement")
	await wait_worker()
	check(found("JokerEngage") != null and found("JokerContrat_" + cle) != null, "joker engagé à l’écran")
	check(int(Joker.vue(app.model).contrats.size()) == 1, "contrat au moteur")
	await capturer("engage")
	# Ancienne carrière (pas de clubLife.jokerMedical) : rien.
	app.model.clubLife.erase("jokerMedical")
	app._render(false)
	await settle(20)
	check(found("MarketTabJoker") == null and found("JokerTable") == null and found("MarketTab0") != null, "sans la règle : aucun onglet")
	finir()

func finir() -> void:
	print("JOKER_MEDICAL %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
