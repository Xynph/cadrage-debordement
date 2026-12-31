extends SceneTree
## Courrier « Désignation arbitrale » en fiche d'arbitre (maquette A, 07/12/2026) : vrai jeu, carrière Monde. La fiche
## remplace la lettre (arbitre du moteur, habitudes en jauges, moyenne, bilan avec nous), les réponses du courrier
## restent, et la page tient sans défilement ni texte coupé aux trois tailles.
## CD_ARBITRE_CAPTURES=<dossier> : captures arbitre-<nom>-<largeur>.png (on joue alors jusqu'à retrouver un arbitre
## déjà vu, au plus CD_ARBITRE_MATCHS rencontres).
const Flow = preload("helpers/contextual_flow.gd")
const Arbitre = preload("res://ui/immersive08/reception_arbitre.gd")
const Visages = preload("res://ui/visage_manager.gd")
const TAILLES := [Vector2i(2560, 1440), Vector2i(1280, 720), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_ARBITRE_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(4)
	return app.bridge.last_response_ok

func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control

func courriers() -> Array:
	return app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []).filter(func(m: Dictionary): return str(m.get("type", "")) == "arbitre")

func fiches() -> Dictionary:
	return app.model.get("clubLife", {}).get("arbitreFiche", {})

## Avance jusqu'à un courrier d'arbitre portant une fiche ; `connu` : avec des rencontres déjà arbitrées par lui.
func chercher(connu: bool, matchs: int) -> Dictionary:
	var joues := 0
	for essai in 40 + matchs * 10:
		for mail: Dictionary in courriers():
			var f: Variant = fiches().get(str(mail.id))
			if f is Dictionary and (not connu or int(f.bilan.matchs) >= 2): return mail
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			if joues >= matchs: break
			if not await Flow.play_to_result(app, self, check): break
			joues += 1
		else:
			if not await command("advance_day", {"fromDate": app.model.meta.calendarToday}): break
		await Flow.settle_club_meetings(app, self, check)
	return {}

func ouvrir(id: String) -> void:
	app._clear_dialogs()
	if is_instance_valid(app.coach): app.coach.close()
	app._reset_reception("club-mail:" + id)
	app._navigate("Réception", false)
	await settle(10)
	app._render()
	await settle(14)

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(8)

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach): app.coach.close()
	await settle(20)
	await create_timer(1.5).timeout
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png(captures.path_join("arbitre-%s-%d.png" % [nom, root.size.x]))
		print("CAPTURE ", nom, " ", root.size, " ", image.get_size())

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append(l.text)
	return sortie

func controler(mail: Dictionary, nom: String) -> void:
	var f: Dictionary = fiches().get(str(mail.id), {})
	for v: Vector2i in TAILLES:
		await taille(v)
		await ouvrir(str(mail.id))
		var bloc := found("InboxArbitre")
		check(bloc != null, "%d : la fiche d'arbitre remplace la lettre" % v.x)
		if bloc == null: continue
		check(found("InboxLetter") == null and found("InboxMessageText") == null, "%d : plus de lettre rédigée" % v.x)
		var nom_vu := found("ArbitreNom") as Label
		check(nom_vu != null and nom_vu.text == str(f.arbitre.nom).to_upper(), "%d : nom de l'arbitre" % v.x)
		for axe: String in ["rucks", "melee", "horsJeu", "cartons"]:
			var mot := found("ArbitreMot_" + axe) as Label
			check(mot != null and mot.text == str(Arbitre.lecture(int(f.arbitre[axe]))[0]).to_upper(), "%d : habitude %s" % [v.x, axe])
			check(found("ArbitreMoyenne_" + axe) != null, "%d : repère de moyenne %s" % [v.x, axe])
		check((found("ArbitreMatchs") as Label).text == str(int(f.bilan.matchs)), "%d : matchs avec nous" % v.x)
		if int(f.bilan.matchs) == 0: check((found("ArbitreCartonsTitre") as Label).text == "AUCUN MATCH CETTE SAISON", "%d : bilan daté de la saison" % v.x)
		controler_visages(f)
		for i in f.derniers.size(): check(found("ArbitreMatch%d" % i) != null, "%d : rencontre %d" % [v.x, i])
		var defile := found("InboxReadingScroll") as ScrollContainer
		var contenu := defile.get_child(0) as Control
		check(contenu.get_combined_minimum_size().y <= defile.size.y + 1.5, "%d : fiche sans défilement (%d > %d)" % [v.x, contenu.get_combined_minimum_size().y, defile.size.y])
		check(bloc.size.x <= defile.size.x + 1.5, "%d : fiche dans la largeur" % v.x)
		check(coupes(bloc).is_empty(), "%d : aucun texte coupé %s" % [v.x, coupes(bloc)])
		await controler_objets(mail, bloc, v)
		if str(mail.get("status", "")) == "nouveau":
			for reponse: Dictionary in mail.get("reponses", []):
				check(app.root_content.find_children("*", "Button", true, false).any(func(b: Button): return b.is_visible_in_tree() and (b.accessibility_name.contains(str(reponse.libelle)) or b.text.contains(str(reponse.libelle)) or b.find_children("*", "Label", true, false).any(func(l: Label): return l.text == str(reponse.libelle)))), "%d : réponse « %s » toujours là" % [v.x, reponse.libelle])
		await capture(nom)

## Tous les objets de la lettre (tirage hebdomadaire), avec le club d’en face, sans et avec échéance.
func controler_objets(mail: Dictionary, bloc: Control, v: Vector2i) -> void:
	var adversaire := str(Arbitre.G.club_name(Arbitre._club(app, fiches()[str(mail.id)].match.adversaire)))
	var objets: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../engine/club-mail-routine.json"))).courrier.arbitre.nomme
	check(objets.size() >= 8, "Objets de la lettre d'arbitre lus")
	for o: Dictionary in objets:
		var sujet := str(o.sujet).replace("{adversaire}", adversaire)
		for echeance: String in ["", "avant demain"]:
			var essai := Arbitre.bloc_mail(app, mail, bloc.size.x / Arbitre.C.density, sujet, echeance, false)
			bloc.get_parent().add_child(essai)
			await settle(2)
			check(coupes(essai).is_empty(), "%d : objet « %s » entier %s" % [v.x, sujet, coupes(essai)])
			essai.free()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	var mail := await chercher(false, 2)
	check(not mail.is_empty(), "Un courrier de désignation avec sa fiche")
	if not mail.is_empty():
		await controler(mail, "premier")
		await controler_connu(mail)
		await press_preparation()
	if not captures.is_empty():
		await taille(Vector2i(1920, 1080))
		var connu := await chercher(true, int(OS.get_environment("CD_ARBITRE_MATCHS")))
		if not connu.is_empty(): await controler(connu, "connu")
		else: print("Aucun arbitre déjà vu deux fois")
	if not captures.is_empty(): await planche()
	print("COURRIER_ARBITRE %d controles, %d echec(s)" % [checks, failures.size()])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

## Un visage par arbitre, du bon genre, de 30 à 59 ans, jamais celui du manager.
func controler_visages(f: Dictionary) -> void:
	var affiche := found("ArbitreVisage")
	check(affiche != null and str(affiche.get_meta("visage", "")) == Arbitre.visage_arbitre(app.model, f.arbitre), "Portrait affiché : celui de l'arbitre")
	var pris := str(Arbitre.VISAGES.get(str(f.arbitre.id), ""))
	for manager: String in ["", "manager-" + pris]:
		var model: Dictionary = app.model.duplicate()
		model["meta"] = app.model.meta.duplicate()
		if not manager.is_empty(): model.meta["identiteManager"] = {"visage": {"type": "banque", "id": manager}}
		var vus := {}
		for id: String in Arbitre.VISAGES:
			var femme := str(Arbitre.VISAGES[id]).begins_with("f")
			var visage := Arbitre.visage_arbitre(model, {"id": id, "femme": femme})
			check(visage.begins_with("manager-f" if femme else "manager-h") and int(visage.right(2)) <= 24 and visage != manager and not vus.has(visage), "Visage de %s (%s)" % [id, visage])
			check(Visages.banque(visage) != null, "Portrait présent : " + visage)
			vus[visage] = true
## Arbitre déjà vu (rangée « avec nous » dessinée) : fiche complète tenant sans défilement, rangée des matchs visible, dès 1280.
func controler_connu(mail: Dictionary) -> void:
	var f: Dictionary = fiches().get(str(mail.id), {})
	var club := int(app.model.club.id)
	if f.is_empty(): return
	f.bilan = {"matchs": 4, "gagnes": 2, "nuls": 0, "perdus": 2, "jaunes": 1, "rouges": 0}
	f.derniers = []
	for i in 4: f.derniers.append({"adversaire": club, "issue": "V" if i % 2 == 0 else "D", "pour": 20, "contre": 17, "saison": 2026, "journee": i + 1, "jaunes": 1 if i == 0 else 0, "rouges": 0})
	for v: Vector2i in TAILLES:
		await taille(v)
		await ouvrir(str(mail.id))
		var defile := found("InboxReadingScroll") as ScrollContainer
		var rangee := found("ArbitreMatchsAvecNous") as Control
		check(defile != null and rangee != null, "%d : arbitre déjà vu, rangée des matchs dessinée" % v.x)
		if defile == null or rangee == null: continue
		var contenu := defile.get_child(0) as Control
		check(contenu.get_combined_minimum_size().y <= defile.size.y + 1.5, "%d : arbitre déjà vu sans défilement (%d > %d)" % [v.x, contenu.get_combined_minimum_size().y, defile.size.y])
		var bas := rangee.get_global_rect().end.y
		check(bas <= defile.get_global_rect().end.y + 1.5 and bas <= root.size.y, "%d : rangée des matchs sous la ligne de flottaison (%d > %d)" % [v.x, bas, defile.get_global_rect().end.y])
		check(defile.scroll_vertical == 0 and found("ArbitreMatch3") != null, "%d : quatre matchs visibles" % v.x)

func press_preparation() -> void:
	var liens: Array = app.root_content.find_children("*", "Button", true, false).filter(func(b: Button): return b.is_visible_in_tree() and ("Ouvrir · Préparation" in [b.text, b.accessibility_name] or b.find_children("*", "Label", true, false).any(func(l: Label): return l.text == "Ouvrir · Préparation")))
	check(not liens.is_empty(), "Lien « Ouvrir · Préparation » toujours là")
	if liens.is_empty(): return
	var bouton := liens[0] as Button
	bouton.pressed.emit()
	await settle(16)
	check(found("InboxArbitre") == null, "Préparation : l'écran change")

func planche() -> void:
	await taille(Vector2i(1920, 1080))
	var fond := ColorRect.new()
	fond.color = Color("101c1e")
	fond.size = app.size
	root.add_child(fond)
	var i := 0
	for id: String in Arbitre.VISAGES:
		var femme := str(Arbitre.VISAGES[id]).begins_with("f")
		var zone := Vector2(40 + (i % 8) * 232, 40 + (i / 8) * 340)
		var image := Visages.vue(Visages.banque(Arbitre.visage_arbitre(app.model, {"id": id, "femme": femme})))
		fond.add_child(image)
		image.position = zone
		image.size = Vector2(200, 200)
		var nom := Label.new()
		nom.text = id
		nom.add_theme_font_size_override("font_size", 22)
		fond.add_child(nom)
		nom.position = zone + Vector2(0, 208)
		i += 1
	await capture("planche")
	fond.queue_free()
	await settle()
