extends SceneTree
## Marché entre clubs après un accord conclu (tests/godot-entre-clubs-accord.cjs, défaut du 11/12/2026) : la ligne du
## joueur porte le mot « Accord » (ni « Indisponible » ni phrase ni bulle) et « Faire une offre » reste grisé.
const Flow = preload("helpers/contextual_flow.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Marche = preload("res://ui/immersive08/marche_entre_clubs.gd")
const Budget = preload("res://ui/transfer_budget.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_ACCORD_CAPTURES")
var prefixe := OS.get_environment("CD_ACCORD_PREFIXE")
var taille := OS.get_environment("CD_ACCORD_RESOLUTION")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	if not app._command(id, payload): return false
	await wait_engine()
	return app.bridge.last_response_ok

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func shot(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	check(root.get_texture().get_image().save_png(capture_dir.path_join("%s%s-%s.png" % [prefixe, name, taille])) == OK, "Capture " + name)

func affaire(id: String) -> Dictionary:
	for a: Variant in app.model.get("clubLife", {}).get("affairesTransferts", {}).get("affaires", []):
		if a is Dictionary and str(a.get("playerId", "")) == id and str(a.get("sens", "")) == "achat": return a
	return {}

## Offre au club, demande acceptée, puis accord avec l'agent signé : le transfert attend le changement de saison.
func conclure() -> Dictionary:
	var dispo := int(Budget.data(app.model).get("disponible", 0))
	var essais := 0
	for p: Variant in Marche.candidats(app):
		if not (p is Dictionary) or not bool(p.get("available", false)) or p.has("clause") or p.get("preContract") is Dictionary: continue
		var fee := int(p.get("fee", 0))
		var offre := int(ceil(fee * 1.3 / 10000.0)) * 10000
		if fee < 50000 or offre > dispo: continue
		essais += 1
		if essais > 12: break
		var id := str(p.id)
		if not await command("affaire_offre", {"playerId": id, "sellerId": int(p.clubId), "fee": offre}): continue
		var a := affaire(id)
		if int(a.get("etape", 0)) == 2: await command("affaire_accepter_demande", {"id": str(a.id)}); a = affaire(id)
		if int(a.get("etape", 0)) != 3: continue
		if not await command("nego_ouvrir", {"playerId": id, "kind": "recruit", "id": str(a.id)}): continue
		await command("nego_signer", {"cle": "recruit:" + id})
		if str(affaire(id).get("statut", "")) == "conclu": return p
	return {}

func run() -> void:
	var largeur := int(taille) if int(taille) in [1280, 1920, 2560] else 1280
	root.size = Vector2i(largeur, {1280: 720, 1920: 1080, 2560: 1440}[largeur])
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "carrière Monde")
	await Flow.settle_club_meetings(app, self, check)
	var p := await conclure()
	check(not p.is_empty(), "un accord conclu")
	if not p.is_empty():
		var id := str(p.id)
		var cle := id.validate_node_name()
		var ligne_moteur := Marche.candidat(app, id)
		check(not bool(ligne_moteur.get("available", true)) and ligne_moteur.get("pending") is Dictionary, "moteur : accord porté par la ligne")
		app.management_ui.erase("marche_entre_clubs")
		Pages.ouvrir(app, "interclub")
		await settle(12)
		var champ := node("InterclubSearch") as LineEdit
		champ.text = str(p.name)
		champ.text_changed.emit(str(p.name))
		await settle(8)
		# Section des indisponibles dépliée si elle est repliée.
		var plus := node("InterclubDeplier_indispos")
		if plus is Button: (plus as Button).pressed.emit(); await settle(6)
		var defile := node("InterclubRows") as ScrollContainer
		var ligne := node("InterclubLigne_" + cle)
		if defile != null and ligne != null: defile.scroll_vertical = maxi(0, int(ligne.position.y) - 60); await settle(4)
		shot("entre-clubs-accord")
		check(ligne != null, "ligne du joueur affichée")
		var etat := node("InterclubEtat_" + cle)
		check(etat != null and str(etat.get_meta("etat", "")) == "accord", "état « accord » (%s)" % (str(etat.get_meta("etat", "")) if etat else "absent"))
		var mot := etat.find_child("*Texte", true, false) as Label if etat != null else null
		check(mot != null and mot.text == "Accord", "un mot : « Accord » (%s)" % (mot.text if mot else "—"))
		check(etat != null and etat.tooltip_text.is_empty() and etat.find_child("*Lien", true, false) == null, "ni bulle ni action sur l'état")
		var offre: Button = null
		if ligne != null:
			for b: Node in ligne.find_children("InterclubTransfertOffre", "Button", true, false): offre = b
		check(offre != null and offre.disabled, "« Faire une offre » grisé")
	print("ENTRE_CLUBS_ACCORD ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)
