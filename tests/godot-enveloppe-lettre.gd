extends SceneTree
## Voir godot-enveloppe-lettre.cjs. Imprime une ligne ENVELOPPE {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const Enveloppe = preload("res://ui/immersive08/reception_enveloppe.gd")
const Memoire = preload("res://ui/immersive08/reception_memoire.gd")
const Regle = preload("res://ui/regle_courrier.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(n := 6) -> void:
	for i in n: await process_frame

func attendre() -> void:
	var fin := Time.get_ticks_msec() + 180000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await settle(4)

func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func enveloppe() -> Control: return Enveloppe.a_l_ecran(app)
func lettre() -> Dictionary:
	for m: Dictionary in app.model.clubLife.clubMail.mails:
		if m.type == Enveloppe.TYPE: return m
	return {}

func aujourdhui() -> String: return str(app.model.meta.calendarToday)

func ouvrir(mail: Dictionary) -> Control:
	app._clear_dialogs()
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle(4)
	app._render()
	await settle(8)
	return enveloppe()

## L'enveloppe redevient fermée : la mémoire de la Réception l'oublie.
func refermer(mail: Dictionary) -> void:
	Memoire._enveloppes(app).erase(Memoire.cle({"club_mail": mail}))

func touche(code: Key) -> void:
	for appui in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = appui
		root.push_input(e)
	await process_frame

func clic(c: Control) -> void:
	var ou := c.get_global_transform_with_canvas() * (c.size / 2.0)
	var mvt := InputEventMouseMotion.new()
	mvt.position = ou
	mvt.global_position = ou
	root.push_input(mvt)
	for appui in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appui
		e.position = ou
		e.global_position = ou
		root.push_input(e)
	await process_frame

func defauts(bloc: Control) -> Array:
	var sortie: Array = []
	var cadre := bloc.get_global_rect().grow(2.0)
	for n: Node in bloc.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or l.get_viewport() != bloc.get_viewport(): continue
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if l.get_line_count() > l.get_visible_line_count() or l.get_minimum_size().y > l.size.y + 1.5: sortie.append("haut : " + l.text)
		elif l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append("coupé : " + l.text)
		if l.get_theme_font_size("font_size") < 12: sortie.append("petit : " + l.text)
		if not cadre.encloses(l.get_global_rect()): sortie.append("hors fiche : " + l.text)
	return sortie

func posee(e: Control, ou: String) -> void:
	check(e != null and e.etat == Enveloppe.POSEE, ou + " : lettre dépliée")
	if e == null: return
	var table := found("ArriveeBureau")
	var f := table.get_node_or_null("FeuilleLettre") as Control
	check(f != null and f.is_visible_in_tree() and f.get_index() == 0 and is_equal_approx(f.rotation_degrees, -1.0), ou + " : la feuille est à sa place, sous les photos")
	check(table.get_children().all(func(n: Node): return (n as Control).visible and is_equal_approx((n as Control).modulate.a, 1.0) and (n as Control).scale.is_equal_approx(Vector2.ONE)), ou + " : photos et billet posés")
	check(f != null and (f.get_node("SignatureLettre") as Control).visible and is_equal_approx((f.get_node("SignatureTrait") as Control).modulate.a, 1.0), ou + " : signée")
	check(not found("EnveloppeGarde").visible and not e._ouvrir.visible and not e.is_processing(), ou + " : plus rien ne bouge ni ne retient les clics")
	check(found("InboxClubMailOpen").visible and found("InboxOpenEnveloppe").visible, ou + " : boutons sous la lettre")
	check(is_equal_approx(e.modulate.a, 1.0), ou + " : scène opaque")

func run() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var fin := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 100, "start": "premiers-clubs"}), "Carrière créée")
	await attendre()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	Enveloppe.forcer = true
	var mail := lettre()
	check(not mail.is_empty(), "Lettre de l'ancien coach reçue le premier jour")
	if not mail.is_empty():
		await premiere(mail)
		await gestes(mail)
		await calme(mail)
		await sons(mail)
		await ancienne(mail)
	print("ENVELOPPE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func premiere(mail: Dictionary) -> void:
	check(str(mail.expediteur) == "L’ancien coach" and str(mail.sujet).to_lower().contains("l’ancien coach"), "Expéditeur et sujet le disent : %s, %s" % [mail.expediteur, mail.sujet])
	var attente: Array = Regle.non_lus(app).map(func(m: Dictionary): return str(m.get("club_mail", {}).get("type", "")))
	check(attente.size() > 2 and attente[0] == "arrivee_club" and attente[1] == Enveloppe.TYPE, "Juste après le mot du président : " + str(attente))
	for v: Vector2i in TAILLES:
		root.size = v
		await settle(6)
		refermer(mail)
		var e := await ouvrir(mail)
		var ou := "fermée %d" % v.y
		check(e != null and e.etat == Enveloppe.FERMEE, ou + " : enveloppe au premier affichage")
		if e == null: continue
		var table := found("ArriveeBureau")
		check(table.get_node_or_null("FeuilleLettre") == null and not table.get_children().any(func(n: Node): return (n as Control).visible), ou + " : rien de la lettre ne se voit")
		check(e._cachet.visible and e._rabat_ferme.visible and not e._rabat_ouvert.visible and e._invite.is_visible_in_tree(), ou + " : rabat fermé, cachet, invite")
		check(not found("InboxClubMailOpen").visible and not found("InboxOpenEnveloppe").visible, ou + " : pas encore de bouton sous la lettre")
		var d := defauts(found("InboxArrivee"))
		check(d.is_empty(), ou + " : textes " + str(d))
		check(found("InboxRowLettre") != null, ou + " : pictogramme de lettre dans la liste")
		await clic(e._ouvrir)
		check(e.etat == Enveloppe.OUVERTURE, ou + " : le clic ouvre")
		e.terminer()
		await settle(2)
		posee(e, "ouverte %d" % v.y)
		d = defauts(found("InboxArrivee"))
		check(d.is_empty(), "ouverte %d : textes %s" % [v.y, str(d)])
		check(not (found("InboxReadingScroll") as ScrollContainer).get_v_scroll_bar().visible, "ouverte %d : tout tient sans défiler" % v.y)
		# Réouverture directe, à la même place.
		posee(await ouvrir(mail), "rouverte %d" % v.y)
	root.size = Vector2i(1280, 720)
	await settle(6)
	# Lettre qui ne nomme pas le joueur ; noms longs, jamais coupés à un trait d'union.
	var long := mail.duplicate(true)
	long.id = "mail-990002"
	long.arrivee.merge({"blocs": ["Bon.", "Le mercredi 30 septembre, contre Saint-Germain-en-Laye Rugby Club, ce sera toi, et c’est très bien comme ça.", "C’est bien que ce soit toi."],
		"joueur": {"joueur": "inconnu", "nom": "Christophe-Alexandre Vaea-Tuipulotu"}, "match": {"club": 90, "nom": "Saint-Germain-en-Laye Rugby Club", "date": "2026-09-30"}}, true)
	app.model.clubLife.clubMail.mails.append(long)
	Memoire.ouvrir_enveloppe(app, long)
	await ouvrir(long)
	check(found("PhotoMot") != null, "Joueur absent de la lettre : un mot sous sa photo")
	for l: Label in found("ArriveeBureau").find_children("*", "Label", true, false):
		for ligne: String in l.text.split("\n"): check(not ligne.ends_with("-"), "Nom coupé à son trait d'union : " + ligne)
		check(l.autowrap_mode == TextServer.AUTOWRAP_OFF or l.get_line_count() == l.text.count("\n") + 1, "Lignes comme prévu : " + l.text)
	var d_long := defauts(found("InboxArrivee"))
	check(d_long.is_empty(), "Noms longs : textes " + str(d_long))
	app.model.clubLife.clubMail.mails.erase(long)

func gestes(mail: Dictionary) -> void:
	var date := aujourdhui()
	for code: Key in [KEY_SPACE, KEY_ENTER]:
		var nom := OS.get_keycode_string(code)
		refermer(mail)
		var e := await ouvrir(mail)
		check(Regle.non_lus(app).any(func(m: Dictionary): return str(m.id) == str(mail.id)), nom + " : affichée mais cachetée, la lettre retient encore « Continuer »")
		# « Continuer » garde le focus après un clic : la touche est quand même pour l'enveloppe.
		app.primary_button.grab_focus()
		await touche(code)
		check(e.etat == Enveloppe.OUVERTURE and enveloppe() == e, nom + " : ouvre l'enveloppe")
		check(not Regle.non_lus(app).any(func(m: Dictionary): return str(m.id) == str(mail.id)), nom + " : ouverte, elle ne retient plus")
		await settle(3)
		await touche(code)
		await settle(2)
		posee(e, nom + " deux fois")
		check(aujourdhui() == date and app.route == "Réception" and not app.waiting and str(app.management_ui.reception.selected) == str(mail.id), nom + " : rien d'autre ne s'est passé")
	# « Continuer » pressé devant l'enveloppe : il la décachette.
	refermer(mail)
	var e := await ouvrir(mail)
	for m: Dictionary in Regle.non_lus(app):
		if str(m.id) != str(mail.id): app.Immersive.Reception._mark_members(app.management_ui.reception, m, "read", true)
	app.primary_action()
	await settle(2)
	check(is_instance_valid(e) and e.etat == Enveloppe.OUVERTURE and aujourdhui() == date, "Continuer devant l'enveloppe : elle s'ouvre, le temps n'avance pas")
	# Second clic.
	await clic(found("EnveloppeGarde"))
	posee(e, "second clic")
	# Revoir : enveloppe fermée, puis ouverture jouée jusqu'au bout.
	(found("InboxOpenEnveloppe") as Button).pressed.emit()
	check(e.etat == Enveloppe.OUVERTURE and e._rabat_ferme.visible, "Revoir l'ouverture : elle repart fermée")
	var vu := {}
	var limite := Time.get_ticks_msec() + 20000
	while e.etat == Enveloppe.OUVERTURE and Time.get_ticks_msec() < limite:
		await process_frame
		if e.temps > Enveloppe.T_RABAT[2] and e.temps < Enveloppe.T_SORTIE[1] - .06 and e._lettre.visible: vu["derriere"] = e._lettre.get_index() < e._poche.get_index() and e._rabat_ouvert.visible
		if e.temps > Enveloppe.T_SORTIE[1] + .06 and e.temps < Enveloppe.LISIBLE - .06 and e._lettre.visible: vu["devant"] = e._lettre.get_index() > e._poche.get_index()
	check(vu.get("derriere", false) and vu.get("devant", false), "La lettre sort derrière la poche, puis passe devant : " + str(vu))
	posee(e, "jusqu'au bout")
	check(Enveloppe.LISIBLE / Enveloppe.vitesse() <= 2.5 and Enveloppe.FIN / Enveloppe.vitesse() <= 3.8 and Enveloppe.T_CACHET[0] < .1, "Durées voulues par Léo : lettre à plat vers 2,3 s, fin vers 3,8 s, réaction immédiate")
	# Quitter en route.
	refermer(mail)
	e = await ouvrir(mail)
	e.ouvrir()
	await settle(3)
	app._navigate("Bureau", false)
	await settle(6)
	check(get_nodes_in_group(Enveloppe.GROUPE).is_empty() and root.find_child("EnveloppeGarde", true, false) == null and root.find_child("EnveloppePage", true, false) == null, "Sortie en route : plus rien de l'enveloppe")
	posee(await ouvrir(mail), "retour après sortie")

func calme(mail: Dictionary) -> void:
	app.user_preferences.data.reduced_motion = true
	refermer(mail)
	var e := await ouvrir(mail)
	check(e.etat == Enveloppe.FERMEE, "Animations réduites : enveloppe d'abord")
	e.ouvrir()
	var bouge := false
	var limite := Time.get_ticks_msec() + 10000
	while e.etat == Enveloppe.OUVERTURE and Time.get_ticks_msec() < limite:
		bouge = bouge or e._lettre.visible or (e._rabat_ouvert.visible and e._feuille.get_parent() != e.bureau)
		await process_frame
	check(not bouge, "Animations réduites : aucun mouvement, un fondu")
	posee(e, "animations réduites")
	app.user_preferences.data.reduced_motion = false
	# Mémoire perdue : l'enveloppe est simplement de nouveau fermée.
	var chemin := str(app.get_meta(Memoire.META, {}).get("chemin", ""))
	check(not chemin.is_empty() and FileAccess.get_file_as_string(chemin).contains("enveloppes"), "Ouverture rangée avec les marques de la Réception")
	DirAccess.remove_absolute(chemin)
	app.remove_meta(Memoire.META)
	e = await ouvrir(mail)
	check(e != null and e.etat == Enveloppe.FERMEE, "Mémoire perdue : enveloppe fermée, rien de cassé")
	e.ouvrir()
	e.terminer()
	posee(e, "mémoire perdue")

## Sons des gestes : dans l'ordre et à l'heure, coupés par le second geste, absents quand les effets sont à zéro.
func sons(mail: Dictionary) -> void:
	var s: Node = app.soundscape
	check(s != null and app.soundscape_ready, "Gestionnaire sonore prêt")
	if s == null: return
	var entendus: Array = []
	var ecoute := {"e": null}
	s.geste_joue.connect(func(id: String): entendus.append([id, ecoute.e.temps if is_instance_valid(ecoute.e) else -1.0]))
	var garde: int = s.preferences.data.interface_volume
	s.preferences.data.interface_volume = 35
	refermer(mail)
	var e := await ouvrir(mail)
	ecoute.e = e
	e.ouvrir()
	var limite := Time.get_ticks_msec() + 20000
	while e.etat == Enveloppe.OUVERTURE and Time.get_ticks_msec() < limite: await process_frame
	check(entendus.map(func(x: Array): return x[0]) == Enveloppe.SONS.map(func(x: Array): return x[0]), "Tous les sons, dans l'ordre : " + str(entendus))
	for i in mini(entendus.size(), Enveloppe.SONS.size()): check(absf(float(entendus[i][1]) - float(Enveloppe.SONS[i][1])) <= .06, "Son à l'heure du geste : " + str(entendus[i]))
	# Second geste au milieu : silence aussitôt, et plus rien après.
	entendus.clear()
	refermer(mail)
	e = await ouvrir(mail)
	ecoute.e = e
	e.ouvrir()
	while e.temps < .55: await process_frame
	check(s._gestes.any(func(p: AudioStreamPlayer): return p.playing), "Un son est en cours")
	e.terminer()
	await create_timer(.15).timeout
	check(not s._gestes.any(func(p: AudioStreamPlayer): return p.playing) and entendus.size() <= 2, "Second geste : plus aucun son")
	# Effets coupés.
	entendus.clear()
	s.preferences.data.interface_volume = 0
	check(not s.jouer_geste("cachet") and entendus.is_empty(), "Effets à zéro : silence")
	s.preferences.data.interface_volume = garde

## Lettre reçue avant cette version : son texte d'avant, la même enveloppe, et elle ne retient jamais « Continuer ».
func ancienne(mail: Dictionary) -> void:
	var vieux := mail.duplicate(true)
	vieux.merge({"id": "mail-990001", "expediteur": "Lettre non signée", "sujet": "Un mot laissé là"}, true)
	vieux.arrivee = {"auteur": null, "mot": "Le tiroir du bureau ferme mal. J’y laisse trois conseils pour la suite.", "conseils": [
		{"genre": "joueur", "joueur": app.model.squad[0].id, "nom": app.model.squad[0].name, "texte": "Écoute-le : quand il parle, le vestiaire se tait."},
		{"genre": "match", "club": 90, "nom": "Vienne Rhône Rugby", "date": "2026-09-11", "texte": "Prépare Vienne Rhône Rugby avant les autres."},
		{"genre": "ligne", "nom": "Trois du fond", "texte": "Ne laisse pas traîner les ailiers et l’arrière."}]}
	app.model.clubLife.clubMail.mails.append(vieux)
	check(not Regle.non_lus(app).any(func(m: Dictionary): return str(m.id) == str(vieux.id)), "Ancienne lettre : ne retient pas")
	var e := await ouvrir(vieux)
	check(e != null and e.etat == Enveloppe.FERMEE, "Ancienne lettre : sous enveloppe aussi")
	if e == null: return
	e.ouvrir()
	e.terminer()
	await settle(2)
	posee(e, "ancienne lettre")
	check(found("FeuilleLettre").find_children("*", "Label", true, false).any(func(l: Label): return l.text.replace("\n", " ").contains("trois conseils")), "Ancienne lettre : son texte")
	check(str((found("InboxSenderName") as Label).text) == "Lettre non signée", "Ancienne lettre : son expéditeur")
