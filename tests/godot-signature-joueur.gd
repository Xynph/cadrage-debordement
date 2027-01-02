extends SceneTree
## Voir godot-signature-joueur.cjs. Imprime une ligne SIGNATURE {checks, failures}.
const Scene = preload("res://ui/immersive08/signature_joueur.gd")
const Nego = preload("res://ui/immersive08/nego_donnant.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_SIGNATURE_CAPTURES")
## Situations rencontrées dans le vrai jeu, rejouées ensuite dans chaque mise en scène.
var vraies := {}

func _initialize() -> void:
	create_timer(1900.0).timeout.connect(func(): quit(2))
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(n := 6) -> void:
	for i in n: await process_frame

func attendre() -> void:
	var fin := Time.get_ticks_msec() + 180000
	while (app.waiting or not app.queued_action.is_empty() or app.model.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await process_frame

func commande(nom: String, payload: Dictionary) -> bool:
	if not app._command(nom, payload): return false
	await attendre()
	return app.bridge.last_response_ok

func scene() -> CanvasLayer: return Scene.a_l_ecran(app)

func fermer() -> void:
	if scene() != null: scene().free()
	app._clear_dialogs()

func touche(code: Key) -> void:
	for appui in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = appui
		root.push_input(e)
	await process_frame

func clic(ou: Vector2) -> void:
	for appui in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appui
		e.position = ou
		e.global_position = ou
		root.push_input(e, true)
	await process_frame

func run() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	check(app.model.get("club") is Dictionary, "carrière ouverte")
	tri()
	await sans_demande()
	Scene.forcer = true
	await recrue()
	await prolongation()
	await libre()
	await jeune()
	await gestes()
	plafonds()
	await calme()
	await lisible()
	if not captures.is_empty(): await images()
	print("SIGNATURE ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

# --- Ce qui mérite une scène ------------------------------------------------------------------------------------------------

func tri() -> void:
	var joueur: Dictionary = app.model.squad[0]
	var accord := {"salaire": 9000, "saisons": 2, "fin": 2, "arrivee": "immediate", "indemnite": 0}
	var base := {"id": "a1", "sens": "achat", "statut": "conclu", "playerId": str(joueur.id), "accord": accord, "joueur": {"nom": "Test Essai", "poste": "Centre"}}
	var garde: Variant = app.model.meta.get("affaire")
	for cas: Array in [[{}, "recrue"], [{"libre": true}, "libre"], [{"statut": "a_traiter"}, ""], [{"sens": "vente"}, ""], [{"joker": {"fin": "2026-11-01"}}, ""], [{"statut": "refuse"}, ""]]:
		app.model.meta["affaire"] = base.merged(cas[0], true)
		check(str(Scene.situation(app, "affaire_signer", {}).get("genre", "")) == cas[1], "affaire %s : « %s » attendu" % [str(cas[0]), cas[1]])
	app.model.meta["affaire"] = garde
	check(Scene.situation(app, "academy_promote", app.model).is_empty(), "aucun joueur de plus : pas de scène")
	# Le rang du salaire : le mieux payé est premier, lui-même n'est pas compté deux fois.
	var tries: Array = app.model.squad.duplicate()
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.salary) > float(b.salary))
	check(Scene.rang_salaire(app.model, str(tries[0].id), float(tries[0].salary)) == 1, "le plus gros salaire est au premier rang")
	check(Scene.marquante(app, Scene._fiche(tries[0], {"genre": "cadre", "salaire": tries[0].salary})), "prolongation du mieux payé : une scène")
	check(not Scene.marquante(app, Scene._fiche(tries.back(), {"genre": "cadre", "salaire": tries.back().salary})), "prolongation de routine : l'écran habituel")
	check(not Scene.marquante(app, Scene._fiche(tries.back(), {"genre": "recrue", "salaire": tries.back().salary, "indemnite": 0})), "petite recrue : l'écran habituel")
	check(Scene.marquante(app, Scene._fiche(tries.back(), {"genre": "libre", "salaire": 1, "role": "titulaire"})), "joueur libre promis titulaire : une scène")
	check(not Scene.marquante(app, Scene._fiche(tries.back(), {"genre": "libre", "salaire": 1, "role": "appoint"})), "joueur libre d'appoint : l'écran habituel")

## Lancé par un script sans demande : aucune scène (les autres suites ne la voient pas).
func sans_demande() -> void:
	Scene.forcer = false
	var tries := a_prolonger()
	check(not tries.is_empty(), "un joueur à prolonger")
	if tries.size() < 3: return
	check(await signer_nego(tries[2], "renew"), "prolongation signée : " + str(app.last_error))
	check(scene() == null, "aucune scène sans demande")

func a_prolonger() -> Array:
	var tries: Array = app.model.squad.filter(func(p: Dictionary) -> bool: return p.get("renewal") is Dictionary and bool(p.renewal.get("available", false)))
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.salary) > float(b.salary))
	return tries

func signer_nego(p: Dictionary, kind: String, affaire := "") -> bool:
	fermer()
	app._navigate("Effectif" if kind == "renew" else "Recrutement")
	await settle(4)
	if not Nego.ouvrir(app, str(p.id), kind, affaire): return false
	await attendre()
	var cle := kind + ":" + str(p.id)
	var d: Variant = Nego.vue(app).get("dossiers", {}).get(cle)
	if not d is Dictionary or d.has("horsSalaires"): return false
	return await commande("nego_signer", {"cle": cle})

func prolongation() -> void:
	for p: Dictionary in a_prolonger():
		if not await signer_nego(p, "renew"): continue
		var s := scene()
		check(s != null, "prolongation du cadre : la scène s'ouvre")
		if s == null: return
		vraies["cadre"] = s.s
		await settle(6)
		check(s.genre == 3 and str(s.s.id) == str(p.id) and s.s.fin != null, "cadre prolongé, fin du contrat connue : " + str(s.s.get("fin")))
		check(app.root_content.find_child("NegoDonnantFin", true, false) != null, "« Contrat signé » est déjà derrière")
		s._viser()
		check(s._cible.size.x > 0.0, "la photo sait où aller")
		fermer()
		# Le moins bien payé des joueurs à prolonger : rien.
		for q: Dictionary in a_prolonger().slice(-3):
			if Scene.rang_salaire(app.model, str(q.id), float(q.salary) * 1.6) <= 8 or not await signer_nego(q, "renew"): continue
			check(scene() == null, "prolongation de routine signée sans scène")
			break
		return
	check(false, "aucune prolongation possible")

func recrue() -> void:
	check(await signer_nego({"id": OS.get_environment("CD_SIGNATURE_RECRUE")}, "recruit", OS.get_environment("CD_SIGNATURE_ACHAT")), "achat signé avec l'agent : " + str(app.last_error))
	var s := scene()
	check(s != null and s.genre == 0, "grosse recrue : la scène s'ouvre")
	if s == null: return
	check(not str(s.s.nom).is_empty() and s.s.indemnite != null and s.s.fin != null, "recrue connue : %s, %s, %s" % [s.s.nom, str(s.s.indemnite), str(s.s.fin)])
	vraies["recrue"] = s.s
	fermer()

func libre() -> void:
	var seuils: Dictionary = Scene.reglages().seuils.libre
	var vrai: int = int(seuils.salaire)
	seuils["salaire"] = 999
	var tries: Array = app.model.market.filter(func(p: Dictionary) -> bool: return bool(p.get("available", false)) and p.get("agent") != null)
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.salary) < float(b.salary))
	for p: Dictionary in tries.slice(0, 12):
		if not await signer_nego(p, "recruit"): continue
		var s := scene()
		check(s != null and s.genre == 2 and str(s.s.id) == str(p.id), "joueur libre signé : sa carte du club")
		if s != null: vraies["libre"] = s.s
		break
	check(vraies.has("libre"), "un joueur libre a signé : " + str(app.last_error))
	seuils["salaire"] = vrai
	fermer()

func jeune() -> void:
	var seuils: Dictionary = Scene.reglages().seuils.jeune
	var vrai: int = int(seuils.potentiel)
	seuils["potentiel"] = -1
	var ap: Dictionary = app.model.clubLife.get("academyPathways", {})
	if not bool(ap.get("active", false)):
		check(await commande("academy_activate", (ap.get("context", {}) as Dictionary).merged({"confirmed": true}, true)), "formation ouverte : " + str(app.last_error))
		ap = app.model.clubLife.get("academyPathways", {})
	for p: Dictionary in ap.get("players", []):
		if not await commande("academy_promote", (ap.context as Dictionary).merged({"playerId": p.id, "years": 1, "confirmed": true})):
			app._clear_dialogs()
			continue
		var s := scene()
		check(s != null and s.genre == 1 and str(s.s.id) == str(p.id), "premier contrat du jeune : la scène du centre")
		if s != null: vraies["jeune"] = s.s
		break
	check(vraies.has("jeune"), "un jeune a signé : " + str(app.last_error))
	seuils["potentiel"] = vrai
	fermer()

# --- Gestes -----------------------------------------------------------------------------------------------------------------

func gestes() -> void:
	var jour := str(app.model.meta.calendarToday)
	var route := str(app.route)
	for geste in ["clic", "espace", "echap", "entree"]:
		var s := Scene.ouvrir(app, vraies.cadre, 0)
		await settle(2)
		s.temps = .1
		await clic(Vector2(640, 360))
		check(s.coupe < 0.0, geste + " : la fin d'un double clic ne coupe pas la scène")
		s.temps = 1.0
		match geste:
			"clic": await clic(Vector2(1200, 24))
			"espace": await touche(KEY_SPACE)
			"echap": await touche(KEY_ESCAPE)
			"entree": await touche(KEY_ENTER)
		check(is_instance_valid(s) and s.coupe >= 0.0, geste + " : coupe la scène")
		var fin := Time.get_ticks_msec() + 4000
		while scene() != null and Time.get_ticks_msec() < fin: await process_frame
		check(scene() == null, geste + " : la page revient")
		check(str(app.model.meta.calendarToday) == jour and str(app.route) == route and not app.waiting, geste + " : rien d'autre ne se passe")
	# Jusqu'au bout sans toucher à rien : 4 s, puis plus rien à l'écran.
	var s2 := Scene.ouvrir(app, vraies.cadre, 1)
	await settle(2)
	s2.temps = Scene.FIN - .05
	await settle(8)
	check(scene() == null, "la scène se ferme seule")
	check(Scene.FIN <= 4.0 and is_equal_approx(float(Scene.reglages().vitesse), 1.0), "quatre secondes au plus")

func plafonds() -> void:
	var seuils: Dictionary = Scene.reglages().seuils
	for g: String in Scene.GENRES:
		Scene._memoire(app).erase(g)
		var vus: Array = []
		for i in 6: vus.append(Scene._noter(app, g))
		var textes: Array = Scene.reglages().textes[g]
		for i in 5:
			check(posmod(vus[i], 2) != posmod(vus[i + 1], 2) and posmod(vus[i], textes.size()) != posmod(vus[i + 1], textes.size()), g + " : jamais deux fois la même mise en scène d'affilée")
		var signe: Dictionary = (vraies.values()[0] as Dictionary).merged({"genre": g, "salaire": 1.0e9}, true)
		if g != "jeune": check(not Scene.marquante(app, signe), g + " : plus de scène au-delà du plafond de la saison")
		Scene._memoire(app)[g].saison = "ancienne"
		if g != "jeune": check(Scene.marquante(app, signe), g + " : la saison suivante repart de zéro")
		check(int(seuils[g].par_saison) <= 4, g + " : rare dans une saison")
		Scene._memoire(app).erase(g)

func calme() -> void:
	app.user_preferences.data["reduced_motion"] = true
	var s := Scene.ouvrir(app, vraies.cadre, 0)
	await settle(3)
	check(s.reduit and s._tirage.visible and is_equal_approx(s._tirage.scale.x, 1.0) and not s._stylo.visible, "animations réduites : contrat signé et photo posés d'emblée")
	var ou: Vector2 = s._tirage.position
	await settle(6)
	check(is_instance_valid(s) and s._tirage.position == ou and is_equal_approx(s._eclair.color.a, 0.0), "animations réduites : rien ne bouge, pas d'éclair")
	app.user_preferences.data["reduced_motion"] = false
	fermer()

# --- Lisible à toutes les tailles -------------------------------------------------------------------------------------------

func lisible() -> void:
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle(3)
		for g: String in Scene.GENRES:
			for rang in 2:
				var signe: Dictionary = (vraies.get(g, vraies.cadre) as Dictionary).merged({"genre": g}, true)
				if rang == 1: signe["nom"] = "Jean-Baptiste Vandenbroucke-Lacassagne"
				var s := Scene.ouvrir(app, signe, rang)
				s.set_process(false)
				await settle(2)
				s._peindre(Scene.pose_finale())
				var ecran := Rect2(Vector2.ZERO, Vector2(taille))
				var ou := "%s %d à %d" % [g, rang, taille.x]
				for l: Label in s.find_children("*", "Label", true, false):
					if l.text.is_empty() or l.get_parent() is TextureRect: continue
					var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
					check(voulu <= l.size.x + 1.5, ou + " : coupé : " + l.text)
					var reel := l.get_theme_font_size("font_size") / Scene.GROS
					if reel < 11.5 and rang == 0: check(false, ou + " : petit (%.1f) : %s" % [reel, l.text])
				check(s._tirage.visible and ecran.encloses(s._tirage.get_node("SignatureTirage/SignatureVisage").get_global_rect().grow(-2)), ou + " : la photo est entière à l'écran")
				fermer()
	root.size = Vector2i(1280, 720)
	await settle(3)

# --- Images et film ---------------------------------------------------------------------------------------------------------

func images() -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = taille
		DisplayServer.window_set_size(taille)
		await settle(10)
		for g: String in Scene.GENRES:
			for rang in 2:
				# D'autres visages : autant de photos à regarder.
				var signe: Dictionary = (vraies.get(g, vraies.cadre) as Dictionary).duplicate()
				if rang == 1:
					var autre: Dictionary = app.model.squad[5 + 3 * Scene.GENRES.find(g)]
					signe = Scene._fiche(autre, {"genre": g, "saisons": 2, "fin": 2, "arrivee": "immediate"})
				var s := Scene.ouvrir(app, signe, rang)
				s.set_process(false)
				await settle(6)
				for t: float in ([.3, 1.05, 1.6, 2.15, 3.3, 3.85] if taille.x == 1280 else [1.05, 3.3]):
					s._peindre(t)
					await settle(3)
					root.get_texture().get_image().save_jpg(captures.path_join("%s-%d-%d-t%03d.jpg" % [g, rang, taille.y, roundi(t * 100)]), .9)
				fermer()
	# Planche de visages dans le maillot du club.
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	for i in mini(12, app.model.squad.size()):
		var s := Scene.ouvrir(app, Scene._fiche(app.model.squad[i * 3 % app.model.squad.size()], {"genre": "recrue", "fin": 2}), i)
		s.set_process(false)
		await settle(4)
		s._peindre(3.3)
		await settle(3)
		root.get_texture().get_image().get_region(Rect2i(Vector2i(0, 0), Vector2i(1280, 720))).save_jpg(captures.path_join("visage-%02d.jpg" % i), .9)
		fermer()
	# Film : 30 images par seconde.
	for g: String in Scene.GENRES:
		# Derrière, la vraie page de la signature.
		if g != "jeune":
			app._navigate("Effectif" if g == "cadre" else "Recrutement")
			app.management_ui["nego_donnant"] = {"cle": ("renew:" if g == "cadre" else "recruit:") + str(vraies[g].id), "route": str(app.route)}
		else: app._navigate("Centre")
		app._render()
		await settle(20)
		DirAccess.make_dir_recursive_absolute(captures.path_join("film-" + g))
		var s := Scene.ouvrir(app, (vraies.get(g, vraies.cadre) as Dictionary).merged({"genre": g}, true), 0)
		s.set_process(false)
		await settle(6)
		for i in int(Scene.FIN * 30.0):
			s._peindre(i / 30.0)
			await settle(2)
			root.get_texture().get_image().save_jpg(captures.path_join("film-%s/%03d.jpg" % [g, i]), .88)
		fermer()
