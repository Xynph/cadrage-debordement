extends SceneTree
## Lettres du président (défis du conseil) : proposition et clôture les plus longues, rien de coupé aux trois tailles. CD_DEFI_LETTRES_CAPTURES=<dossier> : captures bilan-<largeur>.png.
const Flow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(2560, 1440), Vector2i(1280, 720), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_DEFI_LETTRES_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control

func club(c: Dictionary) -> Dictionary:
	return {"id": int(c.get("id", 0)), "nom": str(c.get("name", "")), "abbr": str(c.get("abbr", "XV")), "couleur": str(c.get("color", "#71322f"))}

func lettre(id: String, sujet: String, corps: String) -> Dictionary:
	return {"id": id, "type": "defi_conseil", "date": app.model.meta.calendarToday, "categorie": "direction", "categorieLabel": "Direction",
		"expediteur": "Le président", "sujet": sujet, "corps": corps, "arret": false, "nature": "info", "importance": 1,
		"ecran": "Club", "joueur": null, "club": null, "affaireId": null, "status": "info", "choice": null, "resultat": null, "reponses": [],
		"delegue": false, "reponse": null}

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

func ouvrir(cible: String) -> void:
	app._clear_dialogs()
	if is_instance_valid(app.coach): app.coach.close()
	app._reset_reception(cible)
	app._navigate("Réception", false)
	await settle(10)
	app._render()
	await settle(14)

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append(l.text)
	return sortie

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
	until = Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(4)
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	var mails: Array = app.model.clubLife.clubMail.mails
	var lettres := {
		"mail-998": lettre("mail-998", "Cap manqué : 2 victoires sur les 4 prochains matchs", "Coach, 1 victoire pour 2 attendues sur les 4 matchs du cap. Le conseil en prend note. On repart."),
		"mail-997": lettre("mail-997", "Un cap pour les semaines à venir", "Coach, pour les 6 semaines à venir, le conseil fixe un cap : battre Perpignan dans le derby, et finir la période sans perdre de place au classement général."),
	}
	# Lettres du conseil au manager (renvoi-manager.cjs) : avertissement, ultimatum, renvoi, poste d'un autre club, fin de carrière.
	var conseil: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../engine/club-mail.json"))).types
	var valeurs := {"club":"Valence Romans Drôme XV", "ancien":"Clermont-Ferrand Volcans XV", "president":"Antonin Girard", "classement":"13e sur 16", "objectif":"la 12e place", "constat":"On est 13e sur 16, et on attendait la 12e place.", "echeance":"11 janvier", "semaines":"6 semaines", "duree":"24 semaines", "championnat":"Division fédérale française", "matchs":"14 matchs", "saisons":"3 saisons", "clubs":"3 clubs", "titres":"aucun titre"}
	for type: String in ["renvoi_avertissement", "renvoi_ultimatum", "renvoi_conseil", "renvoi_poste", "renvoi_fin"]:
		var longue: Dictionary = conseil[type].formulations.reduce(func(a, b): return b if a == null or str(b.corps).length() > str(a.corps).length() else a, null)
		var l := lettre("mail-99" + str(lettres.size()), str(longue.sujet).format(valeurs), str(longue.corps).format(valeurs))
		l.merge({"type": type, "expediteur": str(conseil[type].expediteur).format(valeurs), "ecran": conseil[type].ecran, "club": 88 if type == "renvoi_poste" else null, "reponses": conseil[type].reponses.map(func(r: Dictionary): return {"id": r.id, "libelle": r.libelle, "effets": "Confiance de la direction +3", "disponible": true, "raison": "", "ouvrir": false, "genre": "direction"}), "adjoint": null}, true)
		if not l.reponses.is_empty(): l.merge({"status": "nouveau", "nature": "action", "arret": true}, true)
		lettres[l.id] = l
	for v: Vector2i in TAILLES:
		await taille(v)
		for cible: String in lettres:
			mails.assign(mails.filter(func(m: Dictionary): return not lettres.has(str(m.get("id", "")))))
			mails.push_front(lettres[cible])
			await ouvrir(cible)
			var lettre_noeud := found("InboxLetter")
			check(lettre_noeud != null, "%d %s : lettre affichée" % [v.x, cible])
			if lettre_noeud == null: continue
			var corps_noeuds: Array = lettre_noeud.find_children("*", "RichTextLabel", true, false)
			var textes: Array = corps_noeuds.map(func(n: Node): return (n as RichTextLabel).get_parsed_text())
			for n: RichTextLabel in corps_noeuds:
				check(n.get_content_height() <= n.size.y + 2.0, "%d %s : corps non tronqué (%d > %d)" % [v.x, cible, n.get_content_height(), n.size.y])
			var attendu: String = {"mail-998":"Coach, 1 victoire pour 2", "mail-997":"Coach, pour les 6 semaines"}.get(cible, str(lettres[cible].corps).left(24))
			check(textes.any(func(t: String): return t.begins_with(attendu)), "%d %s : la bonne lettre est ouverte (%s)" % [v.x, cible, textes])
			check(is_equal_approx(root.size.x, v.x), "%d : taille réellement appliquée (%d)" % [v.x, root.size.x])
			var defile := found("InboxReadingScroll") as ScrollContainer
			check(lettre_noeud.size.x <= defile.size.x + 1.5, "%d %s : lettre dans la largeur" % [v.x, cible])
			check(coupes(lettre_noeud).is_empty(), "%d %s : aucun texte coupé %s" % [v.x, cible, coupes(lettre_noeud)])
			for r: Dictionary in lettres[cible].reponses:
				var tuile := found("InboxClubMailReply_" + str(r.id)) as Button
				check(tuile != null and tuile.is_visible_in_tree() and not tuile.disabled, "%d %s : réponse « %s » au clic" % [v.x, cible, r.libelle])
			if not captures.is_empty():
				await settle(20)
				await create_timer(1.0).timeout
				root.get_texture().get_image().save_png(captures.path_join("lettre-%s-%d.png" % [cible, v.x]))
	print("COURRIER_DEFIS %d controles, %d echec(s)" % [checks, failures.size()])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
