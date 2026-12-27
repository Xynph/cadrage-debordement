extends SceneTree
## Parcours de captures des écrans peu revus (scripts/captures-ecrans-oublies.cjs) : Accueil, Paramètres, création « Sélection
## seule », Réglages, Sélections, calendrier et fenêtre d'un match, compte rendu de presse. Imprime aussi, par vue, les textes
## sous 12 px réels et l'historique Précédent / Suivant de Sélections. Outil à la demande, pas une suite.
const Flow = preload("../tests/helpers/contextual_flow.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var sortie := OS.get_environment("CD_OUBLIES_OUTPUT")
var parties := OS.get_environment("CD_OUBLIES_PARTIES").split(",", false)
var prises := 0

func _initialize() -> void: call_deferred("run")

func dire(ok: bool, message: String) -> void:
	if not ok: print("OUBLIES-ALERTE : ", message)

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
		print("OUBLIES-ALERTE : bouton absent ou fermé ", nom)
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
	if not vus.is_empty(): print("OUBLIES-PETIT [", nom, " ", root.size, "] ", vus.keys().slice(0, 6))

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

func veut(partie: String) -> bool: return parties.is_empty() or partie in parties

func carriere(charge: Dictionary) -> void:
	await Flow.command_wait(app, self, dire, "new_career", charge)
	await attendre()
	gabi()

func lieu() -> String:
	var ui: Dictionary = app.management_ui
	return "%s/%s/%s" % [app.route, str(ui.get("international_section", "")), str(ui.get("international", {}).get("navigation_id", "") if ui.get("international") is Dictionary else "")]

func run() -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false
	if veut("accueil"): await accueil()
	if veut("nation"): await creation_nation()
	if veut("club"): await club()
	if veut("selectionneur"): await selectionneur()
	if veut("presse"): await presse()
	print("OUBLIES : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)

func accueil() -> void:
	await planche("accueil-premiere-fois", func(): app._navigate("Accueil"))
	var Pages: Script = load("res://ui/immersive08/accueil_pages.gd")
	for onglet: Array in [["confort", 0], ["son", 1], ["affichage", 2], ["raccourcis", 3], ["identites", 4]]:
		await planche("accueil-parametres-" + str(onglet[0]), func():
			app._navigate("Accueil")
			Pages.ouvrir(app, "parametres")
			await settle(4)
			var onglets := noeud("PreferencesTabs") as TabContainer
			if onglets != null and int(onglet[1]) < onglets.get_tab_count(): onglets.current_tab = int(onglet[1]))
	await planche("accueil-carrieres", func(): Pages.ouvrir(app, "carrieres"))
	Pages.fermer(app)

func creation_nation() -> void:
	var Entry: Script = load("res://ui/entry_screens.gd")
	Entry.begin_creation(app)
	await settle()
	await attendre()
	await planche("creation-club", func(): app._render())
	app.management_ui["creation_role"] = "nation"
	app.management_ui["creation_nation"] = "FRA"
	await planche("creation-selection-seule", func(): app._render())
	await echap()
	print("OUBLIES-ECHAP sélection seule → ", app.route)
	app.management_ui["creation_role"] = "club"

func club() -> void:
	await carriere({"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await Flow.settle_club_meetings(app, self, dire)
	gabi()
	await planche("accueil-en-cours", func(): app._navigate("Accueil"))
	await planche("accueil-parametres-carriere", func():
		app._navigate("Accueil")
		load("res://ui/immersive08/accueil_pages.gd").ouvrir(app, "parametres"))
	await planche("accueil-carrieres-en-cours", func():
		app._navigate("Accueil")
		load("res://ui/immersive08/accueil_pages.gd").ouvrir(app, "carrieres"))
	load("res://ui/immersive08/accueil_pages.gd").fermer(app)
	await planche("reglages", func(): app._navigate("Réglages"))
	for t: Vector2i in TAILLES:
		await tailler(t)
		app._navigate("Réglages")
		await settle()
		var defile: ScrollContainer = null
		for n: Node in app.root_content.find_children("*", "ScrollContainer", true, false):
			var s := n as ScrollContainer
			if s.is_visible_in_tree() and s.get_v_scroll_bar().max_value > s.size.y + 4.0 and (defile == null or s.size.y > defile.size.y): defile = s
		if defile != null:
			defile.scroll_vertical = 100000
			await prendre("reglages-bas")
	for section: String in ["callups", "editions", "offers", "availability"]:
		await planche("selections-" + section, func():
			app._navigate("Sélections")
			await settle()
			await appuyer("InternationalTab_" + section))
	await planche("selections-hote", func():
		var edition: Dictionary = (app.model.international.editions as Array).back()
		edition.host = {"countries": [{"id": "NZL", "name": "Nouvelle-Zélande", "capital": "Wellington", "details": ["Accueil du groupe A."]}, {"id": "AUS", "name": "Australie", "capital": "Canberra", "details": []}],
			"finalCountry": "AUS", "city": "Sydney", "stadium": "Stade du Parc", "opens": "2027-10-01", "ends": "2027-11-13", "announcementDate": "2026-08-17"}
		var vue: Script = load("res://ui/international_view.gd")
		app.management_ui.international_editions = {"year": vue._edition_year(edition), "edition": edition.id, "mode": 2, "page": 0, "pool": 0}
		app.management_ui.international_section = "editions"
		app._navigate("Sélections"))
	await planche("selections-fiche", func(): app.navigation_controller.open_entity({"kind": "nation", "id": "FRA"}))
	await planche("selections-fiche-competitions", func():
		app.navigation_controller.open_entity({"kind": "nation", "id": "FRA"})
		await attendre()
		var nation: Script = load("res://ui/selections_nation.gd")
		for edition: Dictionary in app.model.get("international", {}).get("editions", []):
			if JSON.stringify(edition.get("tables", [])).contains("\"FRA\""):
				nation._ouvrir_competition(app, edition, "FRA")
				return)
	# Précédent / Suivant : Bureau, Sélections › Disponibilités, Convocations, une nation ; puis tout le chemin à rebours et retour.
	await tailler(Vector2i(1920, 1080))
	app._navigate("Bureau")
	await attendre()
	app._navigate("Sélections")
	await attendre()
	await appuyer("InternationalTab_availability")
	await appuyer("InternationalTab_callups")
	app.navigation_controller.open_entity({"kind": "nation", "id": "FRA"})
	await attendre()
	for sens: int in [-1, 1]:
		var chemin: Array[String] = [lieu()]
		for pas in 6:
			app.navigation_controller._travel(sens)
			await attendre()
			chemin.append("%s@%d" % [lieu(), app.navigation_controller.cursor])
		print("OUBLIES-HISTORIQUE ", sens, " ", " | ".join(chemin))
	await planche("calendrier-liste", func(): app._navigate("Calendrier"))

func selectionneur() -> void:
	await carriere({"mode": "world-champ", "nationalRole": "nation", "nation": "FRA"})
	await planche("nation-calendrier", func(): app._navigate("Calendrier"))
	await planche("nation-match", func():
		load("res://ui/petite_fenetre.gd").fermer_derniere(self)
		app._navigate("Calendrier")
		await settle()
		var joues := {}
		for edition: Dictionary in app.model.get("international", {}).get("editions", []):
			for f: Dictionary in edition.get("fixtures", []):
				if f.get("result") is Dictionary and (f.get("homeId") == "FRA" or f.get("awayId") == "FRA"): joues[str(f.id)] = f
		var meilleur: BaseButton = null
		for n: Node in app.find_children("*", "Button", true, false):
			if not joues.has(str(n.get_meta("fixture_id", ""))): continue
			meilleur = n
			if joues[str(n.get_meta("fixture_id"))].get("awayId") == "FRA": break
		if meilleur != null: meilleur.pressed.emit())
	while load("res://ui/petite_fenetre.gd").fermer_derniere(self): await settle(2)
	await planche("nation-competitions", func():
		app._navigate("Sélections")
		await settle()
		load("res://ui/menu_selection.gd").ouvrir(app, "editions"))
	await planche("nation-offres", func():
		app._navigate("Sélections")
		await settle()
		load("res://ui/menu_selection.gd").ouvrir(app, "offers"))
	await planche("nation-accueil", func(): app._navigate("Accueil"))

func presse() -> void:
	await carriere({"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	if not await Flow.reach_press_conference(app, self, dire): return
	var conference: Dictionary = app.model.get("clubLife", {}).get("press", {}).get("conference", {})
	app.set_meta("press_mail_origin", str(conference.get("invitationId", "")))
	app.contextual_director.sync()
	await settle(8)
	for q: Dictionary in conference.get("questions", []):
		if q == conference.questions[0]:
			await prendre("presse-questions")
		await appuyer("PressAnswer_%s_r1" % str(q.id))
	await settle(10)
	for t: Vector2i in TAILLES:
		await tailler(t)
		await prendre("presse-compte-rendu")
	# Propositions du compte rendu (rien d'intégré) : montées par-dessus la même conférence, puis la page du jeu revient.
	var salle: Control = root.find_child("PressFmPage", true, false)
	while salle != null and not salle.has_method("_current_outcome"): salle = salle.get_parent() as Control
	if salle == null: return
	for lettre: String in ["a", "b"]:
		for t: Vector2i in TAILLES:
			await tailler(t)
			salle._render_ui()
			await settle(4)
			load(get_script().resource_path.get_base_dir().path_join("propositions_presse.gd")).call(lettre, salle, salle._current_outcome())
			await prendre("presse-proposition-" + lettre)
