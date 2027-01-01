extends SceneTree
## Parcours de captures des écrans peu revus (scripts/captures-ecrans-oublies.cjs) : Accueil, Paramètres, création « Sélection
## seule », Réglages, Sélections, calendrier et fenêtre d'un match, compte rendu de presse. Imprime aussi, par vue, les textes
## sous 12 px réels et l'historique Précédent / Suivant de Sélections. Outil à la demande, pas une suite.
const Flow = preload("../tests/helpers/contextual_flow.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_BR_OUTPUT")
var parties := OS.get_environment("CD_BR_X").split(",", false)
var prises := 0

func _initialize() -> void: call_deferred("run")

func dire(ok: bool, message: String) -> void:
	if not ok: print("BR-ALERTE : ", message)

func settle(n := 10) -> void:
	for i in n: await process_frame

func attendre(limite_ms := 300000) -> void:
	var fin := Time.get_ticks_msec() + limite_ms
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)

func noeud(nom: String) -> Control:
	for n: Node in app.find_children(nom, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree(): return n
	return null

func appuyer(nom: String) -> bool:
	var b := noeud(nom) as BaseButton
	if b == null or b.disabled:
		print("BR-ALERTE : bouton absent ou fermé ", nom)
		return false
	b.pressed.emit()
	await settle()
	await attendre()
	return true

func echap() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e, true)
	await settle()

func gabi() -> void:
	if not is_instance_valid(app.coach): return
	app.coach.close()
	# Premiers pas masqués : le spot de Gabi assombrit l'écran photographié.
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()

func tailler(t: Vector2i) -> void:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	root.size = t
	await settle(12)

func petits(nom: String, racine: Node) -> void:
	var vus := {}
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is LineEdit): continue
		var texte := str(c.get("text")).strip_edges()
		if texte.is_empty(): continue
		var reel := c.get_theme_font_size("font_size") * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < 11.95: vus["%s « %s » %.1f" % [c.name, texte.left(30), reel]] = true
	if not vus.is_empty(): print("BR-PETIT [", nom, " ", root.size, "] ", vus.keys().slice(0, 6))

func prendre(nom: String) -> void:
	gabi()
	await settle(14)
	petits(nom, root)
	if DisplayServer.get_name() == "headless": return
	# Rendu logiciel : seules les images enregistrées sont dessinées (deux fois : textes et polices de la page neuve).
	for passe in 2: RenderingServer.force_draw(false)
	if root.get_texture().get_image().save_jpg(sortie.path_join("%s-%d.jpg" % [nom, root.size.y]), .92) == OK: prises += 1

## `ouvrir` rejoué à chaque taille : aucune page gardée d'une taille à l'autre.
func planche(nom: String, ouvrir: Callable) -> void:
	for t: Vector2i in TAILLES:
		await tailler(t)
		await ouvrir.call()
		await attendre()
		await prendre(nom)

func commande(nom: String, charge: Dictionary) -> void:
	if not app._command(nom, charge): print("BR-ALERTE : refus ", nom, " ", charge)
	await attendre()
	if not str(app.last_error).is_empty(): print("BR-ALERTE : ", nom, " ", app.last_error)

func coupes(nom: String) -> void:
	var page: Node = app.root_content.find_child("RepriseDialog", true, false)
	if page == null:
		print("BR-ALERTE : pas de reprise ", nom)
		return
	for l: Label in page.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty() or l.size.x <= 0: continue
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if l.get_line_count() > l.get_visible_line_count(): print("BR-COUPE [", nom, " ", root.size, "] ", l.text)
			continue
		var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if w > l.size.x + 1.5: print("BR-COUPE [", nom, " ", root.size, "] ", l.name, " « ", l.text, " » ", w, " > ", l.size.x)

func vue(nom: String, onglet: String) -> void:
	await planche(nom, func():
		app._navigate("Préparation")
		await settle(4)
		app._open_reprise_decision()
		await settle(4)
		app.management_ui.preparation.reprise_onglet = onglet
		app._render()
		await settle(30)
		coupes(nom))

func carriere(club: int) -> void:
	await Flow.command_wait(app, self, dire, "new_career", {"mode": "world-champ", "club": club, "start": "premiers-clubs"})
	await attendre()
	await Flow.settle_club_meetings(app, self, dire)
	gabi()

## Nom et photo affichés contre la fiche.
func identites(nom: String) -> void:
	var r: Dictionary = app.model.clubLife.reprise
	var fiches: Script = load("res://ui/immersive08/fiche_commune.gd")
	var skin: Script = load("res://ui/game_skin.gd")
	var bons := 0
	var photos := 0
	for g: Array in [[r.youth.candidates, "academy"], [r.internationals, "squad"]]:
		for p: Dictionary in g[0]:
			var f: Dictionary = fiches.trouver(app, str(p.id), g[1]).get("joueur", {})
			var n: Node = app.root_content.find_child("RepriseNom_" + str(p.id).validate_node_name(), true, false)
			var v: Node = app.root_content.find_child("RepriseVisage_" + str(p.id).validate_node_name(), true, false)
			if n == null or v == null or f.is_empty():
				print("BR-ALERTE identite absente ", p.id)
				continue
			var image := v.find_children("*", "TextureRect", true, false)[0] as TextureRect
			var a: TextureRect = skin.portrait(int(f.get("portraitIndex", 0)), 60, f)
			if str(f.get("portraitPath", "")) != "": photos += 1
			if str(n.text) == str(f.name) and image.texture == a.texture and image.material == a.material: bons += 1
			else: print("BR-ALERTE identite fausse ", p.id, " ", n.text, " / ", f.name)
			a.free()
	print("BR-IDENTITES ", nom, " : ", bons, " justes, ", photos, " photos du fichier, ", r.youth.candidates.size(), " jeunes, ", r.internationals.size(), " internationaux")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false
	var partie := OS.get_environment("CD_BR_PARTIE")
	if partie == "elite": await elite()
	elif partie == "division": await division()
	else: await identifies()
	print("BR : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)

func elite() -> void:
	await carriere(6)
	await vue("date-elite", "date")
	identites("elite")
	await vue("stage-elite", "stage")
	var autre: Dictionary = app.model.clubLife.reprise.options.back()
	await commande("reprise_choose", {"date": autre.date})
	await vue("date-tardive", "date")
	await vue("amicaux", "amicaux")

func division() -> void:
	await carriere(102)
	await vue("date", "date")
	identites("division")
	await vue("stage", "stage")
	await commande("reprise_decide", {"decision": "stage", "option": "technique"})
	await vue("stage-retenu", "stage")
	# Huit jeunes : groupe complet.
	var y: Dictionary = app.model.clubLife.reprise.youth
	await commande("reprise_youth", {"playerIds": y.candidates.slice(0, int(y.max)).map(func(p): return p.id)})
	await vue("date-complet", "date")
	for cible: String in ["reprise", "saison"]:
		for n in 60:
			await Flow.settle_club_meetings(app, self, dire)
			await Flow.settle_reprise_decisions(app, self, dire)
			if app.model.clubLife.reprise.get("today") == null: break
			if cible == "reprise" and str(app.model.meta.calendarToday) >= str(app.model.clubLife.reprise.club.date): break
			await Flow.settle_dilemme(app, self, dire)
			await Flow.settle_mandatory_actions(app, self, dire)
			await Flow.pass_friendly(app, self, dire)
			await fermer()
			if app.model.clubLife.reprise.get("today") == null: break
			await commande("reprise_advance", {"fromDate": str(app.model.clubLife.reprise.calendarToday), "until": cible})
		await fermer()
		print("BR-ETAT ", cible, " ", app.model.meta.calendarToday, " options ", app.model.clubLife.reprise.options.size(), " bilan ", app.model.clubLife.reprise.report != null)
		await vue("date-pendant" if cible == "reprise" else "date-bilan", "date")

func identifies() -> void:
	var fichier := OS.get_environment("CD_BR_PACK")
	await commande("pack_inspect", {"path": fichier, "mode": "world-champ"})
	var apercu: Dictionary = app.model.packs.preview
	await commande("pack_install", {"path": fichier, "mode": "world-champ", "digest": apercu.digest})
	await commande("pack_select", {"scope": "creation", "mode": "world-champ", "id": apercu.id})
	await carriere(6)
	await vue("date-photos", "date")
	identites("fichier complet")

func fermer() -> void:
	await Flow.settle_dilemme(app, self, dire)
	for n: Node in root.find_children("*", "Button", true, false):
		if (n as Button).text == "Fermer" and (n as Button).is_visible_in_tree():
			(n as Button).pressed.emit()
			await settle()
			return
