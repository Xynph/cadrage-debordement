extends SceneTree
## Fenêtre TRAITEMENT (maquette B, 07/12/2026) au début d'une carrière Monde : la colonne « CE QUI SE PASSE » n'est jamais
## un aplat vide (NO-GO du vérificateur de la PR #1618) :
##  - fil vide → prochain match en grand, dernière nouvelle, ce qui vient, sur au moins la moitié de la colonne ;
##  - courrier du jour de départ arrivé après l'heure du départ, et courrier qui a arrêté l'avance : dans le fil ;
##    courrier du jour de départ déjà là au départ : absent (pas de doublon avec l'avance précédente) ; second arrêt du
##    même jour sur un courrier déjà montré : motif au-dessus du fil, ni répété ni compté ;
##  - amicaux de la préparation sur les pastilles de la semaine ou « à venir » ;
##  - rien de coupé à 1280×720, 1920×1080 et 2560×1440, taille de la maquette gardée.
## CD_TRAITEMENT_CAPTURES=<dossier> : captures vide-<largeur> et charge-<largeur> (rendu fenêtré requis).
const Flow = preload("helpers/contextual_flow.gd")

var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := ""

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 120000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func n(parent: Node, nom: String) -> Control:
	return parent.find_child(nom, true, false) as Control

func today() -> String:
	return str(app.model.get("meta", {}).get("calendarToday", ""))

func libelle() -> String:
	var b := app.find_child("ImmersiveContinue", true, false) as Button
	var l := b.get_node_or_null("ContinueLabel") as Label if b != null else null
	return l.text if l != null else ""

func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(8)
	app.continue_progress._closing.stop()

func cliquer_continuer() -> bool:
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await settle(3)
	var b := app.find_child("ImmersiveContinue", true, false) as Button
	if b != null and libelle() == "MESSAGES":
		b.pressed.emit()
		await settle(4)
		app._navigate("Bureau")
		await settle(3)
		b = app.find_child("ImmersiveContinue", true, false) as Button
	if b == null or b.disabled or libelle() != "CONTINUER": return false
	b.pressed.emit()
	await settle(2)
	return true

func capture(nom: String) -> void:
	if dossier.is_empty(): return
	DirAccess.make_dir_recursive_absolute(dossier)
	var image := root.get_texture().get_image()
	check(image != null and image.save_png("%s/%s.png" % [dossier, nom]) == OK, "Capture " + nom)

func lignes_fil(carte: Control) -> Array:
	return n(carte, "ContinueProgressMessagesList").get_children().filter(func(c): return c is PanelContainer and not c.is_queued_for_deletion())

## La colonne de droite a du contenu : lignes du fil, ou panneau du fil vide qui en couvre au moins la moitié.
func colonne_remplie(fenetre: Control, quand: String) -> void:
	var carte: Control = fenetre.card
	var boite := n(carte, "ContinueProgressMessages")
	var repos := n(carte, "ContinueProgressIdle")
	var lignes := lignes_fil(carte)
	if not lignes.is_empty() and (lignes[0] as Control).is_visible_in_tree(): return
	var haut := 0.0
	if repos != null and repos.is_visible_in_tree():
		for c in repos.get_children():
			if c is Control and (c as Control).is_visible_in_tree() and not c.is_queued_for_deletion():
				haut = maxf(haut, (c as Control).get_global_rect().end.y - boite.get_global_rect().position.y)
	var part := haut / maxf(boite.get_global_rect().size.y, 1.0)
	check(part >= 0.5, "%s : colonne « CE QUI SE PASSE » remplie sans fil (%.0f %% de la hauteur)" % [quand, part * 100.0])
	check(repos != null and n(repos, "ContinueProgressIdleMatch") != null and n(repos, "ContinueProgressIdleMatch").is_visible_in_tree(), "%s : prochain match en grand" % quand)
	for l: Label in carte.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			for interdit: String in ["Aucun", "Rien", "Pas de"]: check(not l.text.begins_with(interdit), "%s : aucune phrase d'explication (%s)" % [quand, l.text])

## Amicaux de la préparation dans la semaine montrée : une pastille d'amical chacun. Compte aussi ceux listés « à venir ».
func amicaux_en_pastille(fenetre: Control, quand: String) -> int:
	var grille := n(fenetre.card, "ContinueProgressCalendarGrid")
	var vus := 0
	for d: String in fenetre._amicaux() if fenetre.has_method("_amicaux") else _amicaux_modele():
		var cell := grille.find_child("ContinueProgressDay_" + d, false, false)
		if cell == null: continue
		vus += 1
		check(cell.find_child("ContinueProgressFriendly", true, false) != null, "%s : amical du %s sur sa pastille" % [quand, d])
	return vus + fenetre.card.find_children("ContinueProgressIdleFriendly*", "PanelContainer", true, false).filter(func(c: Node): return not c.is_queued_for_deletion() and (c as Control).is_visible_in_tree()).size()

## Décisions de la préparation (La reprise) encore à prendre : confiées au staff, comme un joueur pressé.
func decisions_en_attente() -> Array:
	var r: Variant = app.model.get("clubLife", {}).get("reprise")
	var out: Array = []
	if r is Dictionary and r.get("decisions") is Array:
		for d: Variant in r.decisions:
			if d is Dictionary and bool(d.get("pending", false)): out.append(str(d.get("key", "")))
	return out

func _amicaux_modele() -> Array:
	var r: Variant = app.model.get("clubLife", {}).get("reprise")
	var dates: Variant = r.get("club", {}).get("friendlies") if r is Dictionary and r.get("club") is Dictionary else null
	return dates if dates is Array else []

func rien_de_coupe(fenetre: Control, cle: String) -> void:
	var carte: Control = fenetre.card
	var r := carte.get_global_rect().grow(1.0)
	var liste := n(carte, "ContinueProgressMessagesList")
	var defilement := liste.get_parent() as Control
	check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(carte.get_global_rect()), "%s : fenêtre entière à l'écran" % cle)
	for l: Label in carte.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty() or l.is_queued_for_deletion(): continue
		if liste.is_ancestor_of(l) and not defilement.get_global_rect().encloses(l.get_global_rect()): continue
		check(r.encloses(l.get_global_rect()), "%s : %s dans la fenêtre" % [cle, l.name])
		check(float(l.get_theme_font_size("font_size")) * carte.scale.y >= 11.99, "%s : %s lisible" % [cle, l.name])
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			check(l.get_visible_line_count() >= l.get_line_count(), "%s : %s en entier (%s)" % [cle, l.name, l.text])
	var repos := n(carte, "ContinueProgressIdle")
	if repos != null and repos.is_visible_in_tree():
		var zone := n(carte, "ContinueProgressMessages").get_global_rect().grow(1.0)
		for c in repos.get_children():
			if c is Control and (c as Control).is_visible_in_tree(): check(zone.encloses((c as Control).get_global_rect()), "%s : %s dans la colonne" % [cle, c.name])
	var attendu: Vector2 = {1280: Vector2(1180, 660), 1920: Vector2(1400, 880), 2560: Vector2(1867, 1173)}.get(root.size.x, Vector2.ZERO)
	var t := carte.size * carte.scale
	check((t - attendu).abs().x <= 2.0 and (t - attendu).abs().y <= 2.0, "%s : taille de la maquette (%.0f x %.0f)" % [cle, t.x, t.y])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	dossier = OS.get_environment("CD_TRAITEMENT_CAPTURES")
	create_timer(270.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 270 s")
		finish())
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	if is_instance_valid(app.coach): app.coach.close()
	var fenetre: Control = app.continue_progress
	# 1. Premières arrivées de la carrière : la colonne n'est jamais vide ; amicaux confiés au staff dès que possible.
	var amicaux_vus := 0
	var vides := 0
	for essai in 7:
		for decision: String in decisions_en_attente():
			if app._command("reprise_decide", {"decision": decision, "option": "staff"}): await wait_idle()
		var deja_montres: Dictionary = fenetre._deja_montres.duplicate()
		if not await cliquer_continuer(): break
		await wait_idle()
		await settle(4)
		if not fenetre.visible: continue
		fenetre._closing.stop()
		var quand := "arrivée %d (%s)" % [essai + 1, today()]
		if lignes_fil(fenetre.card).is_empty(): vides += 1
		colonne_remplie(fenetre, quand)
		amicaux_vus += amicaux_en_pastille(fenetre, quand)
		var info: Dictionary = app.model.get("meta", {}).get("advanceUntilEvent", {})
		var stop: Dictionary = info.get("stop", {}) if info.get("stop") is Dictionary else {}
		if str(stop.get("type", "")) == "courrier" and stop.get("mail") != null:
			var compte := n(fenetre.card, "ContinueProgressCountMails") as Label
			# Le moteur arrête une fois par courrier à réponse : le même jour, « Continuer » peut s'arrêter sur un courrier
			# que la fenêtre précédente a déjà montré (règle du 2 bis). Selon le tirage, ce cas tombe dans les 7 arrivées.
			if deja_montres.has(str(stop.mail)):
				check(not fenetre._courriers.has(str(stop.mail)), "%s : courrier déjà montré, pas répété dans le fil (%s)" % [quand, str(stop.mail)])
				check(fenetre.title.is_visible_in_tree() and fenetre.detail.is_visible_in_tree() and fenetre.detail.text == str(stop.get("detail", "")), "%s : courrier déjà montré, motif de l'arrêt au-dessus du fil" % quand)
				check(compte != null and compte.text == str(fenetre._courriers.size()), "%s : courrier déjà montré, pas compté" % quand)
			else:
				check(fenetre._courriers.has(str(stop.mail)), "%s : courrier de l'arrêt dans le fil (%s)" % [quand, str(stop.mail)])
				check(compte != null and compte.text != "0", "%s : pas de « 0 courrier » sous le courrier de l'arrêt" % quand)
		if essai == 0:
			for t: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
				await taille(t)
				colonne_remplie(fenetre, "%s %d" % [quand, t.x])
				rien_de_coupe(fenetre, "vide %d" % t.x)
				capture("vide-%d" % t.x)
		fenetre.dismiss()
		await settle(2)
	check(vides > 0, "Début de carrière : au moins une arrivée sans fil observée (%d)" % vides)
	check(amicaux_vus > 0, "Préparation : au moins un amical montré, dans la semaine ou « à venir » (%d)" % amicaux_vus)
	# 2. Courriers du jour de départ : arrivé après l'heure du départ → dans le fil ; déjà là au départ → absent.
	var jour := today()
	var depart: Dictionary = app.model.duplicate(false)
	var meta: Dictionary = (app.model.get("meta", {}) as Dictionary).duplicate(true)
	meta.horloge = {"heure": "09:00", "courriers": {}}
	depart.meta = meta
	fenetre.begin({"date": jour, "model": depart}, false)
	var arrivee: Dictionary = app.model.duplicate(false)
	var meta2: Dictionary = meta.duplicate(true)
	meta2.horloge = {"heure": "11:00", "courriers": {"fv-avant": "08:30", "fv-apres": "10:15", "fv-arret": "08:45"}}
	arrivee.meta = meta2
	var base := {"categorie": "staff", "categorieLabel": "Staff", "expediteur": "Le staff technique", "status": "nouveau"}
	arrivee.clubLife = {"clubMail": {"mails": [base.merged({"id": "fv-avant", "date": jour, "sujet": "Déjà là"}), base.merged({"id": "fv-apres", "date": jour, "sujet": "Arrivé pendant"}), base.merged({"id": "fv-arret", "date": jour, "sujet": "Motif"})]}}
	fenetre.finish({"to": jour, "stop": {"kind": "info", "type": "courrier", "label": "Courrier", "detail": "Le staff technique : Motif", "mail": "fv-arret"}}, arrivee)
	fenetre._closing.stop()
	await settle(6)
	check(fenetre._courriers.has("fv-apres"), "Courrier du jour de départ arrivé après le départ : dans le fil")
	check(fenetre._courriers.has("fv-arret"), "Courrier qui a arrêté l'avance : dans le fil, même avant l'heure du départ")
	check(not fenetre._courriers.has("fv-avant"), "Courrier du jour de départ déjà là au départ : pas de doublon")
	var premiere := lignes_fil(fenetre.card)
	check(not premiere.is_empty() and (n(premiere[0], "ContinueProgressMessageTitle") as Label).text == "Motif", "Courrier de l'arrêt en tête du fil")
	check((n(fenetre.card, "ContinueProgressCountMails") as Label).text == "2", "Compte des courriers : 2 (%s)" % (n(fenetre.card, "ContinueProgressCountMails") as Label).text)
	fenetre.dismiss()
	# 2 bis. Avance suivante (0 jour) arrêtée sur un courrier déjà montré : pas de retour dans le fil, motif à gauche, pas
	# compté, fil vide rempli normalement (second NO-GO du vérificateur).
	var suite: Dictionary = arrivee.duplicate(false)
	var meta3: Dictionary = meta2.duplicate(true)
	meta3.horloge.erase("courriers")
	suite.meta = meta3
	fenetre.begin({"date": jour, "model": arrivee}, false)
	fenetre.finish({"to": jour, "stop": {"kind": "info", "type": "courrier", "label": "Courrier", "detail": "Le staff technique : Arrivé pendant", "mail": "fv-apres"}}, suite)
	fenetre._closing.stop()
	await settle(6)
	check(fenetre._courriers.is_empty(), "Courrier déjà montré : il ne revient pas dans le fil (%s)" % str(fenetre._courriers.keys()))
	check(fenetre.title.is_visible_in_tree() and fenetre.detail.is_visible_in_tree() and fenetre.detail.text == "Le staff technique : Arrivé pendant", "Courrier déjà montré : motif de l'arrêt au-dessus du fil")
	check((n(fenetre.card, "ContinueProgressCountMails") as Label).text == "0" and not n(fenetre.card, "ContinueProgressNewCount").is_visible_in_tree(), "Courrier déjà montré : ni compté, ni « 1 NOUVEAU »")
	colonne_remplie(fenetre, "Arrêt sur un courrier déjà montré")
	fenetre.dismiss()
	# 3. Fil chargé : captures et rien de coupé.
	var messages: Array = []
	for i in 12:
		messages.append(base.merged({"id": "fc-%02d" % i, "date": jour, "heure": "%02d:%02d" % [8 + i / 2, (i % 2) * 30], "sujet": "Note %d" % i}))
	fenetre.begin({"date": fenetre._shift(jour, -2), "model": app.model}, false)
	fenetre.advance_to({"today": jour, "days": 2, "messages": messages})
	fenetre.finish({"to": jour, "stop": {"kind": "a_noter", "label": "À noter", "detail": "Semaine de préparation"}}, {})
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(t)
		check(not n(fenetre.card, "ContinueProgressIdle").is_visible_in_tree() and lignes_fil(fenetre.card).size() >= 12, "Fil chargé %d : lignes du fil, pas de panneau vide" % t.x)
		rien_de_coupe(fenetre, "chargé %d" % t.x)
		capture("charge-%d" % t.x)
	fenetre.dismiss()
	finish()

var fini := false
func finish() -> void:
	if fini: return
	fini = true
	if failures.is_empty(): print("Fil vide Traitement Godot · %d contrôles réussis" % checks)
	else: printerr("Fil vide Traitement Godot · %d échec(s) sur %d" % [failures.size(), checks])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
