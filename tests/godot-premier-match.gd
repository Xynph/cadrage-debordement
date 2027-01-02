extends SceneTree
## Le premier match doit être un sommet (02/01/2027), carrière Monde réelle, moteur réel, vrais clics : premier amical dirigé
## jusqu'au bout. Grand terrain d'office sans choix enregistré ; bandeau du direct jamais vide ; essais fêtés (visage, score,
## tribune), coupés d'un clic, sans rien demander au moteur ; raison d'une causerie qui braque ; soirée avant le bilan et
## l'infirmerie ; vue choisie le soir gardée. Puis les variantes de la fête et les cas où rien ne se montre.
## CD_PREMIER_MATCH_CAPTURES=<dossier> (et un rendu graphique) : captures ; CD_PREMIER_MATCH_FILM=1 : images du film.
const Flow = preload("helpers/contextual_flow.gd")
const PremierMatch = preload("res://ui/contextual/premier_match.gd")
const Fete = preload("res://ui/contextual/match_essai_fete.gd")
const Charte = preload("res://ui/charte.gd")
const Casier = preload("res://ui/contextual/locker_view.gd")
var app: Control
var failures: Array[String] = []
var checks := 0
var dossier := OS.get_environment("CD_PREMIER_MATCH_CAPTURES")
var vides := 0
var vide_exemple := ""
var fetes := {"nous": 0, "eux": 0, "coupee": 0}
var _fete_vue: Control = null
var _ticks := 0
var _raison_vue := false

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 10) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 180000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	await settle()

func degager() -> void:
	if is_instance_valid(app.coach): app.coach.close()
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.queue_free()
	await settle(4)

func noeud(nom: String) -> Control:
	for n: Node in app.find_children(nom, "Control", true, false):
		if (n as Control).is_visible_in_tree() and not n.is_queued_for_deletion(): return n
	return null

func rect(n: Control) -> Rect2:
	var t := n.get_global_transform_with_canvas()
	return Rect2(t * Vector2.ZERO, t.basis_xform(n.size))

func cliquer(nom: String) -> bool:
	var n := noeud(nom)
	check(n != null, "Contrôle présent : " + nom)
	if n == null: return false
	var point := rect(n).get_center()
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = point
	mouvement.global_position = point
	root.push_input(mouvement)
	await process_frame
	for appui: bool in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appui
		clic.position = point
		clic.global_position = point
		root.push_input(clic)
		await process_frame
	await settle()
	return true

func amicaux() -> Array:
	return app.model.get("amicaux", [])

func causerie() -> Variant:
	return app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")

func jusquau(date: String) -> bool:
	for essai in 80:
		await Flow.settle_club_meetings(app, self, check)
		if str(app.model.meta.calendarToday) >= date: break
		if not await Flow.settle_mandatory_actions(app, self, check): return false
		if not await Flow.command_wait(app, self, check, "advance_day", {"fromDate": str(app.model.meta.calendarToday)}): return false
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await settle(20)
	await degager()
	check(str(app.model.meta.calendarToday) == date, "Jour de l'amical atteint : " + date)
	return str(app.model.meta.calendarToday) == date

func finish() -> void:
	print("PREMIER MATCH : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null:
		app.closing = true
		app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func capture(nom: String) -> void:
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(dossier.path_join(nom + ".jpg"), 0.93)

func film(nom: String, images: int) -> void:
	if dossier.is_empty() or OS.get_environment("CD_PREMIER_MATCH_FILM") != "1": return
	var cible := dossier.path_join("film-" + nom)
	DirAccess.make_dir_recursive_absolute(cible)
	for i in images:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(cible.path_join("%04d.jpg" % i), 0.9)
		await process_frame

func tailler(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await settle(40)

func entre() -> Control:
	var d: Node = app.contextual_director
	if not d.active() or d.kind != "live" or d.view.get("regie") == null: return null
	return d.view.regie.between

## Le bandeau d'une phrase, à cette image : texte lisible, ou carte de changement.
func bandeau_vide(b: Control) -> String:
	if not b.is_visible_in_tree() or not is_instance_valid(b.phrase_fm) or not b.phrase_fm.is_visible_in_tree(): return ""
	if b.phrase_fm.find_child("MatchChangementCarte", true, false) != null: return ""
	var cadre: Rect2 = b.phrase_fm.get_global_rect()
	var fond: Color = (b.phrase_fm.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	var lu: Array[String] = []
	for l: Node in b.phrase_fm.find_children("*", "Label", true, false):
		var e := l as Label
		if not e.is_visible_in_tree() or e.text.strip_edges().is_empty(): continue
		var alpha := 1.0
		var n: Node = e
		while n != b.phrase_fm:
			if n is CanvasItem: alpha *= (n as CanvasItem).modulate.a
			n = n.get_parent()
		var vu := cadre.intersection(e.get_global_rect())
		var contraste: float = Charte.contraste(e.get_theme_color("font_color"), fond)
		if alpha >= 0.4 and vu.size.x >= 40.0 and vu.size.y >= 8.0 and contraste >= 3.0: return ""
		lu.append("%s « %s » alpha %.2f place %s contraste %.1f" % [e.name, e.text, alpha, str(e.get_global_rect()), contraste])
	return "%s dans %s" % [str(lu), str(cadre)]

func controler_fete(b: Control) -> void:
	var f: Control = b.fete
	_fete_vue = f
	_ticks = Array(app.bridge.sent_commands).count("tick")
	var cle := "nous" if f.fait.nous else "eux"
	fetes[cle] += 1
	if bool(f.fait.premier): fetes["premier"] = int(fetes.get("premier", 0)) + 1
	check(f.find_child("Titre", true, false) != null and f.find_child("Score", true, false) != null and not str(f.fait.ligne).is_empty(), "Fête %s : titre, score et ligne (%s)" % [cle, f.fait.ligne])
	check(not str(f.fait.nom).is_empty() and (f.find_child("Visage", true, false) != null) == (cle == "nous"), "Fête %s : marqueur %s, son visage à nous seulement" % [cle, f.fait.nom])
	if cle == "nous":
		var visage := f.find_child("Visage", true, false) as TextureRect
		var parent := visage.get_parent()
		while parent != f:
			check(not (parent is CanvasItem and (parent as CanvasItem).clip_children != CanvasItem.CLIP_CHILDREN_DISABLED and str(parent.name) != "Carte"), "Visage : aucune seconde découpe ne l'efface")
			parent = parent.get_parent()
		check(visage.texture != null, "Visage du marqueur chargé")
	check(app.contextual_director.view.score.text == "%d — %d" % f.fait.score, "Fête %s : même score que le bandeau (%s, %s)" % [cle, app.contextual_director.view.score.text, str(f.fait.score)])
	tient(f, cle)
	if fetes[cle] == 1:
		await film("essai-" + cle, 62 if cle == "nous" else 48) if OS.get_environment("CD_PREMIER_MATCH_FILM") == "1" else await create_timer(0.3).timeout
		if is_instance_valid(f) and f.active(): await capture("essai-" + cle)
	elif fetes.coupee == 0:
		await settle(4)
		check(f.active(), "Fête en cours avant le clic")
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = true
		clic.position = Vector2(root.size) * 0.5
		clic.global_position = clic.position
		root.push_input(clic)
		check(not is_instance_valid(f) or not f.active(), "Un clic coupe la fête aussitôt")
		fetes.coupee = 1

func tient(f: Control, nom: String) -> void:
	var carte := f.find_child("Carte", true, false) as Control
	check(carte != null and Rect2(Vector2.ZERO, f.size).encloses(Rect2(carte.position, carte.size)), "Fête %s : la carte tient dans l'écran" % nom)
	for id: String in ["Titre", "Score", "Nom", "Minute", "Ligne"]:
		var l := f.find_child(id, true, false) as Label
		if l == null: continue
		var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		check(l.position.x >= 0.0 and l.position.x + large <= carte.size.x and l.get_theme_font_size("font_size") >= 12, "Fête %s : « %s » entier" % [nom, l.text])

## Parole calme à chaque causerie, comme le joueur des images de la première heure.
func parler() -> void:
	var phase := str(causerie().get("phase", ""))
	if noeud("TalkChoice_calm") != null:
		await cliquer("TalkChoice_calm")
		await wait_idle()
		var raison: Variant = causerie().get("raison") if causerie() is Dictionary else null
		if raison is Dictionary:
			_raison_vue = true
			var l := noeud("TalkDecisionReason") as Label
			check(l != null and not l.text.is_empty() and Rect2(Vector2.ZERO, Vector2(root.size)).encloses(rect(l)), "Causerie %s : la raison est dite (%s)" % [phase, str(raison)])
			if l != null: print("RAISON ", phase, " ", l.text)
		await capture("causerie-" + phase)
	if noeud("TalkContinue") != null: await cliquer("TalkContinue")
	elif noeud("TalkSkip") != null: await cliquer("TalkSkip")
	await wait_idle()

func jouer() -> bool:
	var limite := Time.get_ticks_msec() + 1500000
	var vue := false
	while Time.get_ticks_msec() < limite:
		var live: Variant = app.model.get("live")
		if not live is Dictionary: return false
		if noeud("PremierSoir") != null: return true
		var b := entre()
		if b != null and b.is_visible_in_tree():
			if not vue and int(live.get("minute", 0)) >= 2:
				vue = true
				check(b.vue_terrain and b.find_child("MatchTerrainView", true, false) != null, "Premier match : grand terrain d'office")
				check(not app.user_preferences.data.has("vue_direct"), "… sans rien enregistrer à la place du manager")
				await capture("premier-match-grand-terrain")
			var vide := bandeau_vide(b)
			if not vide.is_empty():
				vides += 1
				if vides <= 3 or vides % 40 == 0: print("DIAG vide ", int(live.get("minute", 0)), "′ ", vide, " fete=", b.en_fete(), " prochain=", b.terrain.prochain_i(), " lignes=", b._lignes.map(func(x: Dictionary) -> int: return int(x.i)), " enfants=", b.fil.get_child_count(), " bandeau=", b.bandeau.visible, " etat=", b.etat.visible)
				vide_exemple = "%s, %d′" % [vide, int(live.get("minute", 0))]
			if b.en_fete() and b.fete != _fete_vue: await controler_fete(b)
			elif b.en_fete(): check(Array(app.bridge.sent_commands).count("tick") == _ticks, "Aucune minute demandée au moteur pendant la fête") if Engine.get_process_frames() % 15 == 0 else null
		var reprendre := noeud("MatchBetweenStopResume") as Button
		if app.waiting: pass
		elif causerie() is Dictionary and noeud("TalkChoice_calm") != null or noeud("TalkContinue") != null: await parler()
		elif reprendre != null and not reprendre.disabled: reprendre.pressed.emit()
		elif b != null and b.is_visible_in_tree() and bool(live.get("paused", false)) and not bool(live.get("finished", false)) and not bool(live.get("atBreak", false)) and not b.terrain.en_retard():
			app._command("pause", {"paused": false})
			await wait_idle()
		await process_frame
	return false

## Variantes posées sur l'écran du direct en pause : extérieur, adversaire, bascule en fin de match, trois tailles.
func variantes(b: Control) -> void:
	var direct: Dictionary = b._brut[2]
	var camp := int(direct.get("camp", 0))
	var joueur: Dictionary = app.model.squad[0]
	var cas := {
		"fin-de-match": {"i": 9001, "kind": "try", "equipe": camp, "minute": 79, "score": [22, 20] if camp == 0 else [20, 22]},
		"eux-fin-de-match": {"i": 9002, "kind": "try", "equipe": 1 - camp, "minute": 78, "score": [20, 22] if camp == 0 else [22, 20]}}
	var reperes: Array = direct.get("reperes", []).duplicate()
	for nom: String in cas:
		var item: Dictionary = cas[nom]
		direct["reperes"] = reperes + [{"i": item.i, "kind": "try", "equipe": item.equipe, "joueur": str(joueur.id) if item.equipe == camp else null, "nom": str(joueur.name) if item.equipe == camp else "Kenta FURUKAWA-NAKAMURA"}]
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
			await tailler(taille)
			var f: Control = Fete.lancer(b, item, app.model)
			check(f.fait.tard and f.fait.fort, nom + " : bascule en fin de match dite (%s)" % f.fait.ligne)
			tient(f, "%s %s" % [nom, str(taille)])
			if taille.x == 1920: await film(nom, 80)
			else: await create_timer(0.7).timeout
			if is_instance_valid(f) and f.active(): await capture("essai-%s-%d" % [nom, taille.y])
			if is_instance_valid(f): f.finir()
			await settle(3)
	direct["reperes"] = reperes
	# Animations réduites : la même image, immobile, à son score final.
	check(app.user_preferences.set_value("reduced_motion", true), "Animations réduites")
	var calme: Control = Fete.lancer(b, cas["fin-de-match"], app.model)
	await settle(2)
	check(calme.calme and (calme.find_child("Carte", true, false) as Control).scale == Vector2.ONE and calme.modulate.a == 1.0 and (calme.find_child("Score", true, false) as Label).text == "%d – %d" % cas["fin-de-match"].score, "Animations réduites : image fixe, score final")
	calme.finir()
	app.user_preferences.set_value("reduced_motion", false)
	await settle()

func run() -> void:
	create_timer(2400.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 2400 s")
		finish())
	# Jamais de fête en Express ni à l'horloge Éclair.
	check(not Fete.voulue({"data": {"continue_rythme": "express"}}, "normale") and not Fete.voulue({"data": {}}, "eclair") and Fete.voulue({"data": {}}, "normale"), "Express et Éclair : rien")
	# Chaque cause d'une causerie qui braque a sa phrase, une seule, terminée par un point.
	for ton: String in ["calm", "demanding", "warm", "furious", "protective", "assertive"]:
		for cle: String in ["usure", "moment", "confiance", "caractere"]:
			var dite: String = Casier.raison_reaction({"cle": cle, "ton": ton, "moment": "post:win", "fois": 2}, "Calme")
			check(dite.ends_with("."), "Raison %s, %s : %s" % [cle, ton, dite])
	check(Casier.raison_reaction(null, "Calme").is_empty(), "Aucune raison : rien n'est écrit")
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 9, "start": "premiers-clubs"})
	check(not PremierMatch.grand_terrain(app, app.user_preferences), "Carrière en place, rien d'armé : vue ordinaire")
	PremierMatch.armer(app)
	check(PremierMatch.grand_terrain(app, app.user_preferences), "Carrière créée à l'écran : premier match en grand")
	await Flow.settle_club_meetings(app, self, check)
	await Flow.command_wait(app, self, check, "reprise_decide", {"decision": "amicaux", "option": "equilibre"})
	await degager()
	if amicaux().size() != 3:
		check(false, "Trois amicaux")
		return finish()
	if not await jusquau(str(amicaux()[0].date)): return finish()
	await Flow.command_wait(app, self, check, "auto_lineup")
	app.management_ui["match_temps_forts_horloge"] = "rapide"
	await Flow.command_wait(app, self, check, "begin_match", {})
	app._navigate("Match")
	await settle(40)
	check(app.model.get("live") is Dictionary, "Premier amical en direct")
	if not await jouer():
		print("DIAG route=", app.route, " dernier=", app.last_command, " live=", app.model.get("live") is Dictionary, " erreur=", app.last_error)
		check(false, "Soirée du premier amical ouverte")
		return finish()
	print("FETES ", fetes, " BANDEAU_VIDE ", vides, " ", vide_exemple)
	check(vides == 0, "Bandeau du direct jamais vide (%d images : %s)" % [vides, vide_exemple])
	check(fetes.nous > 0 and fetes.nous + fetes.eux > 1 and fetes.coupee == 1, "Essais fêtés pendant le match (%s)" % str(fetes))
	var essais: int = app.model.live.direct.marques.filter(func(m: Dictionary) -> bool: return str(m.nature) in ["essai", "essai-transforme"]).size()
	check(fetes.nous + fetes.eux == essais, "Chaque essai du match est fêté une fois (%d sur %d)" % [fetes.nous + fetes.eux, essais])
	check(fetes.get("premier", 0) == 1, "Le premier essai de la saison est dit, une seule fois")
	await soiree()
	finish()

func soiree() -> void:
	var soir := noeud("PremierSoir")
	var vue: Control = app.contextual_director.view
	check(vue.apres_match != null and soir.get_index() > vue.apres_match.get_index(), "La soirée passe devant le bilan")
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await tailler(taille)
		soir = noeud("PremierSoir")
		for nom: String in ["PremierSoirScore", "PremierSoirHerosNom", "PremierSoirGabi", "PremierSoirAdversaire", "PremierSoirEnvie", "PremierSoirBilan", "PremierSoirContinuer", "PremierSoirVue_terrain", "PremierSoirVue_complete"]:
			var n := noeud(nom)
			check(n != null and Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0).encloses(rect(n)), "Soirée %s : %s à l'écran" % [str(taille), nom])
			if n is Label: check(not (n as Label).text.contains("{") and (n as Label).get_visible_line_count() == (n as Label).get_line_count(), "Soirée %s : %s entier (%s)" % [str(taille), nom, (n as Label).text])
		await create_timer(0.4).timeout
		await capture("ce-soir-%d" % taille.y)
	print("SOIREE ", (noeud("PremierSoirGabi") as Label).text, " | ", (noeud("PremierSoirEnvie") as Label).text)
	await cliquer("PremierSoirVue_complete")
	check(str(app.user_preferences.data.get("vue_direct", "")) == "complete", "La vue choisie le soir est gardée")
	check(not PremierMatch.grand_terrain(app, app.user_preferences), "Le choix passe devant le grand terrain d'office")
	noeud("PremierSoir").hide()
	app.contextual_director.view.apres_match.hide()
	await variantes(entre())
	app.contextual_director.view.apres_match.show()
	app.contextual_director.view.premier_soir.show()
	await settle()
	await cliquer("PremierSoirContinuer")
	await wait_idle()
	await settle(40)
	check(not app.model.get("live") is Dictionary and bool(amicaux()[0].get("played", false)), "« Continuer » valide le résultat")
	check(noeud("PremierSoir") == null and app.route == "Bureau", "Puis le Bureau (%s)" % app.route)
	check(not PremierMatch.premier_de_la_saison(app.model) or str(amicaux()[0].date) == str(app.model.meta.calendarToday), "Le match compte comme joué dès le lendemain")
