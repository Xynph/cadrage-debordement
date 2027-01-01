extends SceneTree
## Script jetable (revue des écrans) : confirmations, fenêtres de la fiche club, conseil, sponsor, conversations.
const Flow = preload("../tests/helpers/contextual_flow.gd")
var app: Control
var sortie := OS.get_environment("CD_REVUED_OUTPUT")
var partie := OS.get_environment("CD_REVUED_PARTIE")
var prises := 0

func _initialize() -> void:
	create_timer(600.0).timeout.connect(func(): print("REVUED delai"); quit(1))
	call_deferred("run")
func dire(ok: bool, message: String) -> void:
	if not ok: print("REVUED-ALERTE ", message)
func settle(n := 10) -> void:
	for i in n: await process_frame
func attendre(limite_ms := 180000) -> void:
	var fin := Time.get_ticks_msec() + limite_ms
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(8)
func prendre(nom: String) -> void:
	if is_instance_valid(app.coach):
		app.coach.close()
		if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	await create_timer(1.0).timeout
	for passe in 2:
		await process_frame
		RenderingServer.force_draw(false)
	if root.get_texture().get_image().save_jpg(sortie.path_join(nom + ".jpg"), .9) == OK:
		prises += 1
		print("REVUED image ", nom)
func fenetres_fermer() -> void:
	while load("res://ui/petite_fenetre.gd").fermer_derniere(self): await settle(2)
	for n: Node in app.find_children("*", "Window", true, false):
		if (n as Window).visible:
			(n as Window).hide()
			n.queue_free()
	await settle(8)
func bouton(motif: String) -> BaseButton:
	for n: Node in app.find_children(motif, "", true, false):
		if n is BaseButton and (n as Control).is_visible_in_tree(): return n
	return null

func run() -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	await Flow.command_wait(app, self, dire, "new_career", {"mode": "world-champ", "club": 29})
	await attendre()
	await Flow.settle_club_meetings(app, self, dire)
	await Flow.settle_mandatory_actions(app, self, dire)
	await attendre()
	RenderingServer.render_loop_enabled = false
	await call(partie)
	print("REVUED : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)

func confirmations() -> void:
	app._navigate("Staff")
	await attendre()
	var staff: Array = app.model.get("clubLife", {}).get("staffCareer", {}).get("own", [])
	var nom := str(staff[0].get("name", "")) if not staff.is_empty() else str((app.model.squad[1] as Dictionary).name)
	var joueur := str((app.model.squad[0] as Dictionary).name)
	var textes := [["liberer-staff", "Libérer · " + nom, "Le membre du staff redeviendra disponible au recrutement."],
		["retraite-staff", "Retraite · " + nom, "Le membre du staff quittera définitivement le métier. Confirmer ?"],
		["liberer-feuille", "Libérer le n° 9 ?", "%s quitte la feuille et rejoint le groupe ; le n° 9 reste vide jusqu’à ton prochain choix." % joueur],
		["nouvelle-saison", "Une nouvelle saison", "Les contrats arrivés à échéance sont réglés et les mouvements de division sont appliqués. Commencer la saison suivante ?"]]
	for t: Array in textes:
		app.confirm(t[1], t[2], func(): pass)
		await settle(14)
		await prendre("confirm-" + str(t[0]))
		await fenetres_fermer()

func sponsor() -> void:
	var Conseil = load("res://ui/immersive08/club_conseil.gd")
	app._navigate("Club")
	await attendre()
	await prendre("club-vue")
	for i in [0, 1, 2, 3]:
		app._navigate("Club")
		await attendre()
		Conseil._open_strategy(app, i)
		await attendre()
		await prendre("strategie-%d" % i)
		var b := bouton("*club_sponsor_sign_*")
		if b == null:
			for n: Node in app.find_children("*", "BaseButton", true, false):
				if "sponsor" in str(n.name) and (n as Control).is_visible_in_tree(): b = n
		if b != null and not b.disabled:
			b.pressed.emit()
			await settle(20)
			await prendre("confirm-sponsor")
			await fenetres_fermer()
			return
	print("REVUED-ALERTE pas de bouton sponsor")

func conseil() -> void:
	var Lettre = load("res://ui/immersive08/conseil_lettre.gd")
	app._navigate("Club")
	await attendre()
	Lettre.fenetre_lettre(app, app.model.meta.get("trust", 60), [])
	await settle(20)
	await prendre("conseil-sans-bilan")
	await fenetres_fermer()
	var h: Array = []
	for i in 6: h.append({"season": 1, "round": 22 - i * 4, "competitionRound": 18 - i * 3, "fixtureId": "x%d" % i, "before": 60, "previous": 60, "after": [72, 66, 58, 61, 49, 55][i], "results": 60, "finance": 70, "youth": 50})
	Lettre.fenetre_lettre(app, 72, h)
	await settle(20)
	await prendre("conseil-bilans")

func ficheclub() -> void:
	app._navigate("Classements")
	await settle(30)
	await attendre()
	await prendre("classements")
	var own := int(app.model.club.id)
	var lien: BaseButton = null
	for n: Node in app.root_content.find_children("*", "BaseButton", true, false):
		if n.get_meta("entity_kind", "") == "club" and (n as Control).is_visible_in_tree() and int(n.get_meta("entity_id", "-1")) != own:
			lien = n
			break
	if lien == null:
		print("REVUED-ALERTE aucun club au classement")
		return
	lien.pressed.emit()
	await settle(20)
	await attendre()
	await settle(30)
	await attendre()
	await prendre("fiche-club")
	for nom: String in ["ClubSheetCalendar", "ClubSheetCompare", "ClubSheet*Kit*", "ClubSheet*Tenue*"]:
		var b := bouton(nom)
		if b == null or b.disabled:
			print("REVUED-ALERTE bouton fiche club ", nom)
			continue
		b.pressed.emit()
		await settle(20)
		await attendre()
		await prendre("fiche-" + nom.replace("*", "").to_lower())
		await fenetres_fermer()
	var page: Node = app.root_content.find_child("ClubSheetPage", true, false)
	for n: Node in app.find_children("*", "Control", true, false):
		if n.has_method("_tenue_complete"): page = n
	if page != null and page.has_method("_tenue_complete"):
		var data: Dictionary = page.get("data")
		page._tenue_complete(data.get("identity", data))
		await settle(20)
		await prendre("fiche-tenue")

func conversations() -> void:
	var P = load("res://ui/conversation_panneau.gd")
	var ids: Array = []
	for s: Dictionary in P.donnees(app.model).get("sujets", []): ids.append([str(s.playerId), str(s.sujet)])
	if ids.is_empty():
		for j: Dictionary in app.model.squad:
			var suj := str(P.sujet_discuter(app.model, str(j.id)))
			if not suj.is_empty():
				ids.append([str(j.id), suj])
				break
	print("REVUED sujets joueurs ", ids.size())
	if not ids.is_empty():
		P.parler(app, ids[0][0], ids[0][1])
		await settle(30)
		await attendre()
		await create_timer(6.0).timeout
		await prendre("conversation-joueur")
		for tour in 4:
			var pilule: BaseButton = null
			for n: Node in app.find_children("*Phrase*", "BaseButton", true, false):
				if (n as Control).is_visible_in_tree() and not n.disabled:
					pilule = n
					break
			if pilule == null: break
			pilule.pressed.emit()
			await settle(30)
			await attendre()
			await create_timer(5.0).timeout
		await prendre("conversation-joueur-fin")
		P.fermer(app)
		await settle(10)

func staff() -> void:
	var P = load("res://ui/conversation_panneau.gd")
	var liste: Array = []
	var d: Dictionary = P.donnees_staff(app.model)
	print("REVUED staff cles ", d.keys())
	for cle: String in d.keys():
		if d[cle] is Array:
			for x: Variant in d[cle]:
				if x is Dictionary and x.has("staffId") and x.has("sujet"): liste.append(x)
	if liste.is_empty():
		print("REVUED-ALERTE aucun entretien du staff")
		return
	P.parler_staff(app, str(liste[0].staffId), str(liste[0].sujet), str(liste[0].get("role", "")))
	await settle(30)
	await attendre()
	await create_timer(6.0).timeout
	await prendre("conversation-staff")
