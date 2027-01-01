extends SceneTree
const Flow = preload("../tests/helpers/contextual_flow.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var T: Script
var Panneau: Script
var app: Control
var sortie := OS.get_environment("CD_ACC_OUTPUT")
var attendu: Dictionary = JSON.parse_string(OS.get_environment("CD_ACC_ATTENDU"))
var prises := 0
func _initialize() -> void: call_deferred("run")
func dire(ok: bool, m: String) -> void: print("ACCORDS-OK : " if ok else "ACCORDS-ALERTE : ", m)
func discret(ok: bool, m: String) -> void:
	if not ok: print("ACCORDS-note : ", m)
func settle(n := 10) -> void:
	for i in n: await process_frame
func attendre() -> void:
	var fin := Time.get_ticks_msec() + 300000
	var calme := 0
	while calme < 8 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)
func noeud(motif: String) -> Control:
	for n: Node in root.find_children(motif, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree(): return n
	return null
func appuyer(motif: String) -> void:
	var b := noeud(motif) as BaseButton
	dire(b != null and not b.disabled, "bouton " + motif)
	if b != null and not b.disabled: b.pressed.emit()
	await settle()
	await attendre()
func gabi() -> void:
	if not is_instance_valid(app.coach): return
	app.coach.close()
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var g := app.get_node_or_null("GabiGuidage")
	if g != null and g.has_method("lever_spot"): g.lever_spot()
func relever(nom: String, racine: Node) -> void:
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button) or str(c.get("text")).strip_edges().is_empty(): continue
		var reel := c.get_theme_font_size("font_size") * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < 11.7: dire(false, "%s %s petit « %s » %.1f" % [nom, root.size, c.text, reel])
		if not ecran.encloses(c.get_global_rect()): print("ACCORDS-HORS [%s %s] %s « %s » %s" % [nom, root.size, c.name, c.text, c.get_global_rect()])
		if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		var style := c.get_theme_stylebox("normal")
		var large := c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x + (style.get_minimum_size().x if c is Button else 0.0)
		if large > c.size.x + 2.5: print("ACCORDS-COUPE [%s %s] %s « %s » %.0f > %.0f" % [nom, root.size, c.name, c.text, large, c.size.x])
func planche(nom: String, ouvrir: Callable, motif: String) -> void:
	for t: Vector2i in TAILLES:
		DisplayServer.window_set_size(t)
		root.size = t
		await settle(12)
		if Panneau.ouvert(app) != null:
			Panneau.fermer(app)
			app._render()
			await settle(6)
		if ouvrir.is_valid(): await ouvrir.call()
		await attendre()
		gabi()
		await settle(40)
		var page := noeud(motif)
		dire(page != null, "%s %s : %s" % [nom, t, motif])
		if page != null: relever(nom, page)
		for p in 2: RenderingServer.force_draw(false)
		if root.get_texture().get_image().save_jpg(sortie.path_join("beau3-%s-%d.jpg" % [nom, t.y]), .92) == OK: prises += 1
func affaire(id: String) -> Callable:
	return func():
		T.ouvrir_affaire(app, T.affaire(app, id), {"kind": "affaires"})
func conversation(staff: bool, groupe := false) -> Callable:
	return func(): Panneau.ouvrir(app, staff, groupe)
func finir(staff: bool) -> void:
	for k in 5:
		var c: Dictionary = Panneau.actuelle(app)
		if c.is_empty() or bool(c.get("fini", false)): break
		Panneau.choisir(app, 1)
		await settle()
		await attendre()
	dire(bool(Panneau.actuelle(app).get("fini", false)), "entretien fini")
func entretiens(prefixe: String) -> void:
	await Flow.settle_club_meetings(app, self, discret)
	app._navigate("Bureau")
	await attendre()
	await Flow.settle_club_meetings(app, self, discret)
	var vus := {}
	for d: Dictionary in app.model.clubLife.conversationsStaff.discussions.duplicate(true):
		if vus.has(d.role): continue
		vus[d.role] = true
		Panneau.parler_staff(app, str(d.staffId), str(d.sujet), str(d.role))
		await settle()
		await attendre()
		await planche("entretien-%s-%s" % [prefixe, d.role], conversation(true), "ConversationEcranPanneau")
		if str(d.role) == "medical":
			Panneau.choisir(app, 1)
			await settle()
			await attendre()
			await planche("entretien-%s-medical-2" % prefixe, conversation(true), "ConversationEcranPanneau")
		await finir(true)
		if str(d.role) == "medical": await planche("entretien-%s-medical-fin" % prefixe, conversation(true), "ConversationEcranPanneau")
		Panneau.fermer(app)
		await settle()
	var id := ""
	for s: Dictionary in app.model.clubLife.conversations.discussions:
		for p: Dictionary in app.model.squad:
			if str(p.id) == str(s.playerId) and p.get("tempsJeu") is Dictionary and int(p.tempsJeu.get("joues", 0)) > 0: id = str(p.id)
	if id.is_empty(): id = str(app.model.squad[18].id)
	Panneau.discuter(app, id)
	await settle()
	await attendre()
	await planche("entretien-%s-joueur" % prefixe, conversation(false), "ConversationEcranPanneau")
	await finir(false)
	await planche("entretien-%s-joueur-fin" % prefixe, conversation(false), "ConversationEcranPanneau")
	Panneau.fermer(app)
func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	T = load("res://ui/immersive08/transfert_kit.gd")
	Panneau = load("res://ui/conversation_panneau.gd")
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	RenderingServer.render_loop_enabled = false
	await Flow.settle_club_meetings(app, self, discret)
	gabi()
	if str(attendu.mode) == "neuf":
		await planche("accord-achat-a-signer", affaire(attendu.achat), "RecrutementSubpage_accord")
		await affaire(attendu.achat).call()
		await attendre()
		await appuyer("Transfert_accord_signer")
		await planche("accord-achat-conclu", affaire(attendu.achat), "RecrutementSubpage_accord")
		if not str(attendu.libre).is_empty():
			await planche("accord-libre-a-signer", affaire(attendu.libre), "RecrutementSubpage_accord")
			await affaire(attendu.libre).call()
			await attendre()
			await appuyer("Transfert_accord_signer")
			await planche("accord-libre-conclu", affaire(attendu.libre), "RecrutementSubpage_accord")
		for k: String in ["contrat", "reponse"]:
			await affaire(attendu[k]).call()
			await attendre()
			await appuyer("Transfert_%s_abandonner" % k)
			await planche("affaire-perdue-" + k, affaire(attendu[k]), "Transfert_%s_perdu" % k)
		await appuyer("Transfert_reponse_chercher")
		dire(app.route == "Recrutement" and noeud("RecrutementSubpage_*") == null, "Chercher un autre joueur ouvre le Recrutement")
		await planche("affaire-perdue-chercher", Callable(), "CarnetMarket")
		await entretiens("calme")
		await sponsor()
	else:
		await planche("accord-recrue-conclu", affaire(attendu.signe), "RecrutementSubpage_accord")
		await planche("accord-recrue-bilan", func():
			await affaire(attendu.signe).call()
			await attendre()
			await appuyer("Transfert_bilan_ouvrir"), "Transfert_bilan_panneau")
		await entretiens("saison")
		await reunion()
	print("ACCORDS : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)
## Réunion posée dans la lecture seulement (les données viennent des réparties du moteur).
func reunion() -> void:
	var s: Array = app.model.squad
	app.model.clubLife["conversationsGroupe"] = {"version": 1, "context": {}, "reunions": [], "courante": {"id": "x", "groupe": true, "invitation": "i", "sujet": "repartir", "titre": "Série noire", "playerId": s[7].id, "nom": s[7].name,
		"caractere": "", "echange": 1, "attitude": 2, "attitudeAvant": 2, "fini": false, "voixNom": s[9].name,
		"fil": [{"qui": "lui", "playerId": s[7].id, "nom": s[7].name, "texte": "Les gars ont la tête basse, coach. Ils attendent quelque chose de toi.", "geste": "debout devant les casiers"},
			{"qui": "toi", "texte": "On repart ensemble, tous, dès demain matin.", "nature": "collectif", "decision": "Rassembler"},
			{"qui": "lui", "playerId": s[9].id, "nom": s[9].name, "texte": "Facile à dire. Certains n'ont pas vu le terrain depuis un moment."}],
		"phrases": [{"id": "a", "texte": "Chacun aura sa chance, je te le dis.", "nature": "soutien"}, {"id": "b", "texte": "Le terrain se gagne à l'entraînement.", "nature": "exigence"}, {"id": "c", "texte": "On en parle tous les deux après.", "nature": "ecoute"}]}}
	await planche("entretien-groupe", conversation(false, true), "ConversationEcranPanneau")
func strategie() -> void:
	app.management_ui.immersive08_strategy_tab = 0
	app._navigate("Stratégie")
	await attendre()
	var o := noeud("StrategyTab_0") as BaseButton
	if o != null: o.pressed.emit()
	await settle()
func sponsor() -> void:
	await planche("sponsor-avant", strategie, "StrategiePartenaires")
	var avant: float = app.model.finance.cash
	await planche("sponsor-confirmation", func():
		await strategie()
		var b := noeud("club_sponsor_sign_avance") as BaseButton
		b.pressed.emit()
		await settle(), "PetiteConfirmationVoile")
	var d := root.find_children("PartenaireConfirmation", "", true, false)
	dire(d.size() == 1 and app.model.finance.cash == avant, "rien signé avant la confirmation")
	(d[0] as ConfirmationDialog).canceled.emit()
	await settle()
	await attendre()
	dire(app.model.finance.cash == avant and noeud("club_sponsor_sign_avance") != null, "Annuler : rien signé")
	await appuyer("club_sponsor_sign_avance")
	d = root.find_children("PartenaireConfirmation", "", true, false)
	(d[0] as ConfirmationDialog).get_ok_button().pressed.emit()
	await settle()
	await attendre()
	dire(app.model.finance.cash == avant + 120000, "Signer : avance encaissée une fois")
	await planche("sponsor-signe", strategie, "StrategiePartenaires")
