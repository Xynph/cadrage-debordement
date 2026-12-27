extends SceneTree
## Filet anti-blocage dans le vrai jeu (profil et faute préparés par scripts/captures-filet.cjs). Boutons réels, clic de souris
## réel sur la fenêtre, à 1280×720 et 1920×1080 : titre et texte clairs, sans mot technique ni nom de fichier, entiers à
## l'écran ; la fenêtre fermée, le menu répond et le jour suivant se joue.
const Flow = preload("../tests/helpers/contextual_flow.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080)]
const INTERDITS := [".json", "diagnostic", "incohéren", "données", "journal", "fichier", "valeur", "condition", "null", "undefined", "graine", "tirage"]
var app: Control
var sortie := OS.get_environment("CD_FILET_OUTPUT")
var essai: Dictionary = JSON.parse_string(OS.get_environment("CD_FILET_ESSAI"))
var echecs: Array[String] = []
var controles := 0
var lus: Array[String] = []

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 12) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	await poser()

func aujourdhui() -> String: return str(app.model.get("meta", {}).get("calendarToday", ""))

func plus(date: String, jours: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(date) + jours * 86400)

func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await poser(30)

func regler() -> void:
	await Flow.settle_club_meetings(app, self, verifier)
	await Flow.settle_mandatory_actions(app, self, verifier)
	if is_instance_valid(app.coach): app.coach.close()
	await poser()

func fenetres() -> Array:
	return app.find_children("*", "AcceptDialog", true, false).filter(func(w: Window) -> bool: return w.visible and not w.is_queued_for_deletion())

func jour_suivant() -> void:
	var b := app.find_child("ImmersiveNextDay", true, false) as Button
	verifier(b != null and not b.disabled, "bouton « Jour suivant » actif (%s)" % aujourdhui())
	if b == null: return
	b.pressed.emit()
	await attendre_moteur()

## Le contrôle du moteur suit un moment de calme (0,7 s) : le joueur lit son écran.
func calme() -> void: await create_timer(12.0).timeout

func clic(fenetre: Window, bouton: Button) -> void:
	# Par l'écran du jeu, comme la souris : la fenêtre incrustée reçoit elle-même le clic.
	var centre := Vector2(fenetre.position) + bouton.get_global_rect().get_center() * fenetre.content_scale_factor
	var glisse := InputEventMouseMotion.new()
	glisse.position = centre
	glisse.global_position = centre
	root.push_input(glisse, true)
	await process_frame
	for appuye: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if appuye else 0
		e.pressed = appuye
		e.position = centre
		e.global_position = centre
		root.push_input(e, true)
		await process_frame
	await poser(20)

## Fenêtre du refus : contrôlée et capturée aux deux tailles, puis fermée par son bouton.
func fenetre_du_refus(nom: String, titre: String, attendus: Array) -> void:
	var ouvertes := fenetres()
	verifier(ouvertes.size() == 1, "%s : une seule fenêtre (%d) ; dernière erreur : %s" % [nom, ouvertes.size(), app.last_error])
	if ouvertes.is_empty(): return
	var d: AcceptDialog = ouvertes[0]
	lus.append(d.title + " | " + d.dialog_text.replace("\n\n", " / ") + " | " + d.get_ok_button().text)
	verifier(d.title == titre, "%s : titre « %s »" % [nom, d.title])
	for mot: String in attendus: verifier(d.dialog_text.contains(mot), "%s : « %s » dit au joueur (%s)" % [nom, mot, d.dialog_text])
	for mot: String in INTERDITS: verifier(not (d.title + d.dialog_text).to_lower().contains(mot), "%s : mot technique « %s »" % [nom, mot])
	for t: Vector2i in TAILLES:
		await taille(t)
		var cadre := Rect2(d.position, d.size)
		verifier(Rect2(Vector2.ZERO, Vector2(t)).encloses(cadre), "%s : fenêtre entière à %d (%s)" % [nom, t.x, cadre])
		var texte := d.get_label()
		verifier(texte.get_theme_font_size("font_size") >= 14, "%s : texte de %d px à %d" % [nom, texte.get_theme_font_size("font_size"), t.x])
		verifier(texte.get_visible_line_count() >= texte.get_line_count() and texte.get_global_rect().end.y <= d.get_ok_button().get_global_rect().position.y + 1.0, "%s : texte entier au-dessus du bouton à %d (%d/%d lignes)" % [nom, t.x, texte.get_visible_line_count(), texte.get_line_count()])
		if DisplayServer.get_name() != "headless":
			await poser(20)
			root.get_texture().get_image().save_png(sortie.path_join("%s-%d.png" % [nom, t.x]))
	await clic(d, d.get_ok_button())
	verifier(fenetres().is_empty(), nom + " : fenêtre fermée par son bouton")
	if DisplayServer.get_name() != "headless": root.get_texture().get_image().save_png(sortie.path_join("%s-apres.png" % nom))

## Journée bloquée : « Revenir à la sauvegarde précédente », sa confirmation (Annuler, puis Confirmer), la partie reprise à la date
## annoncée, puis la partie quittée rouverte depuis « Mes carrières » au jour où elle était.
func retour_precedente() -> void:
	var bloque := aujourdhui()
	for essai_retour in ["annuler", "confirmer"]:
		await jour_suivant()
		await calme()
		await jour_suivant()
		var precedente: Variant = app.model.get("meta", {}).get("annulation", {}).get("precedente")
		verifier(precedente is Dictionary, "sauvegarde précédente annoncée par le moteur")
		if not precedente is Dictionary or fenetres().is_empty(): return
		var d: AcceptDialog = fenetres()[0]
		var bouton := d.find_child("RevenirSauvegardePrecedente", true, false) as Button
		verifier(bouton != null and bouton.is_visible_in_tree() and d.dialog_text.contains(str(precedente.dit)), "bouton de retour et date de jeu (%s)" % d.dialog_text)
		if bouton == null: return
		await clic(d, bouton)
		verifier(fenetres().size() == 1 and fenetres()[0] is ConfirmationDialog, "une seule fenêtre : la confirmation")
		if fenetres().is_empty(): return
		var c := fenetres()[0] as ConfirmationDialog
		lus.append(c.title + " | " + c.dialog_text.replace("\n\n", " / "))
		verifier(c.dialog_text.contains(str(precedente.dit)) and c.dialog_text.contains(str(precedente.actuel)), "les deux dates dites : " + c.dialog_text)
		if essai_retour == "annuler":
			for t: Vector2i in TAILLES:
				await taille(t)
				verifier(Rect2(Vector2.ZERO, Vector2(t)).encloses(Rect2(c.position, c.size)), "confirmation entière à %d" % t.x)
				if DisplayServer.get_name() != "headless": root.get_texture().get_image().save_png(sortie.path_join("retour-confirmation-%d.png" % t.x))
			await clic(c, c.get_cancel_button())
			verifier(fenetres().is_empty() and aujourdhui() == bloque, "annulé : rien n’a bougé (%s)" % aujourdhui())
			continue
		# Double clic : une seule reprise.
		c.get_ok_button().pressed.emit()
		if is_instance_valid(c): c.get_ok_button().pressed.emit()
		await attendre_moteur()
		verifier(app.bridge.last_response_ok, "retour accepté : " + app.last_error)
		verifier(aujourdhui() == str(precedente.jour) and aujourdhui() < bloque, "partie reprise au %s (%s)" % [precedente.jour, aujourdhui()])
		verifier(fenetres().is_empty(), "aucun message après le retour")
	var rangees: Array = app.bridge.career_slots.get("saved", [])
	verifier(rangees.size() == 1, "partie quittée dans « Mes carrières » (%d)" % rangees.size())
	if rangees.is_empty(): return
	for t: Vector2i in TAILLES:
		await taille(t)
		if DisplayServer.get_name() != "headless": root.get_texture().get_image().save_png(sortie.path_join("retour-reprise-%d.png" % t.x))
		app.open_career_slots()
		await attendre_moteur()
		await poser(30)
		var nom := app.get_node("CareerSlots").find_child("CareerSlotsOpen_*", true, false).find_child("CareerSlotsName", true, false) as Label
		verifier(nom.text.begins_with("AVANT RETOUR · ") and nom.get_visible_line_count() >= nom.get_line_count(), "partie quittée nommée en entier à %d : « %s »" % [t.x, nom.text])
		if DisplayServer.get_name() != "headless": root.get_texture().get_image().save_png(sortie.path_join("retour-mes-carrieres-%d.png" % t.x))
		app.get_node("CareerSlots")._fermer()
		await poser()
	app._command("career_slots", {"action": "open", "id": str(rangees[0].id)})
	await attendre_moteur()
	verifier(app.bridge.last_response_ok and aujourdhui() == bloque, "partie quittée rouverte au %s (%s) %s" % [bloque, aujourdhui(), app.last_error])
	await regler_sans_avancer()

## Partie jouable : le menu répond, puis le jour suivant se joue.
func partie_jouable(nom: String) -> void:
	for route: String in ["Effectif", "Bureau"]:
		var entree := app.root_content.find_child("Nav_" + route, true, false) as Button
		verifier(entree != null and not entree.disabled, "%s : menu %s actif" % [nom, route])
		if entree != null: entree.pressed.emit()
		await attendre_moteur()
		verifier(app.route == route, "%s : le menu ouvre %s (%s)" % [nom, route, app.route])
	await regler()
	var avant := aujourdhui()
	await jour_suivant()
	verifier(app.bridge.last_response_ok and aujourdhui() == plus(avant, 1), "%s : le jour suivant se joue (%s → %s) %s" % [nom, avant, aujourdhui(), app.last_error])
	verifier(fenetres().is_empty() and app.last_error.is_empty(), nom + " : plus aucun message")

func executer() -> void:
	root.size = TAILLES[1]
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre_moteur()
	await regler()
	app._navigate("Bureau")
	await poser()
	var depart := str(essai.depart)
	verifier(aujourdhui() == depart, "carrière au " + depart)
	# 1. Journée dont le tirage est refusé : rejouée, le jour est passé.
	await jour_suivant()
	verifier(app.bridge.last_response_ok, "journée jouée avant son contrôle : " + app.last_error)
	await calme()
	await regler_sans_avancer()
	await jour_suivant()
	await fenetre_du_refus("journee-rejouee", "Journée rejouée", ["rejouée", "tu peux continuer"])
	verifier(aujourdhui() == plus(depart, 1), "journée rejouée : le jour est passé (%s)" % aujourdhui())
	await partie_jouable("journée rejouée")
	# 2. Journée refusée quel que soit le tirage : le message dit quoi faire, et le faire débloque la partie.
	await calme()
	await regler()
	await jour_suivant()
	await calme()
	await jour_suivant()
	await fenetre_du_refus("journee-bloquee", "Retour en arrière", ["En cause : ", "forme à 250", "bloque encore", "Change une décision"])
	verifier(aujourdhui() == plus(depart, 2), "journée bloquée : retour à la veille (%s)" % aujourdhui())
	await retour_precedente()
	app._navigate("Bureau")
	await poser()
	app._command("set_tactics", {"attack": essai.ids[1], "defense": essai.defense})
	await attendre_moteur()
	verifier(app.bridge.last_response_ok, "consigne changée : " + app.last_error)
	await calme()
	await partie_jouable("journée bloquée")
	# 3. Décision fautive : annulée seule.
	await calme()
	app._command("set_tactics", {"attack": essai.ids[2], "defense": essai.defense})
	await attendre_moteur()
	await calme()
	await jour_suivant()
	await fenetre_du_refus("decision-annulee", "Retour en arrière", ["Ta dernière décision", "En cause : ", "tu peux continuer"])
	verifier(str(app.model.tactics.attack) == str(essai.ids[1]), "décision annulée, la précédente est gardée")
	await partie_jouable("décision annulée")
	print("FILET ", JSON.stringify({"controles": controles, "textes": lus, "failures": echecs}))
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)

## Rendez-vous du jour : leurs commandes diraient le refus à la place du bouton ; réglés seulement s'il y en a.
func regler_sans_avancer() -> void:
	if is_instance_valid(app.coach): app.coach.close()
	await poser()
