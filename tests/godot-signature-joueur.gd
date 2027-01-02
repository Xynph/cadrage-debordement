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
	pre_contrat()
	contrat_exact()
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
	var seuil: Dictionary = Scene.reglages().seuils.cadre
	var vrais := seuil.duplicate()
	seuil.merge({"part": 9.0, "places": 999}, true)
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
		check(s._cible.size.x > 0.0, "la photo sait où aller : son visage sur la page")
		fermer()
		seuil.merge(vrais, true)
		# Le moins bien payé des joueurs à prolonger : rien.
		for q: Dictionary in a_prolonger().slice(-3):
			if Scene.rang_salaire(app.model, str(q.id), float(q.salary) * 1.6) <= 10 or not await signer_nego(q, "renew"): continue
			check(scene() == null, "prolongation de routine signée sans scène")
			break
		return
	check(false, "aucune prolongation possible")

func recrue() -> void:
	check(await signer_nego({"id": OS.get_environment("CD_SIGNATURE_RECRUE")}, "recruit", OS.get_environment("CD_SIGNATURE_ACHAT")), "achat signé avec l'agent : " + str(app.last_error))
	var s := scene()
	check(s != null and s.genre == 0, "grosse recrue : la scène s'ouvre")
	if s == null: return
	check(s.clauses().any(func(l: Array) -> bool: return l[0] == "Rôle promis" and not str(l[1]) in ["", "—"]), "rôle promis sur le contrat d'une recrue achetée : " + str(s.clauses()))
	# Un achat entre clubs prend effet au changement de saison : la date se lit sur le contrat et sur la photo, jamais « Officiel ».
	check(s.differe() and s.date_arrivee().begins_with("1er juillet 20"), "arrivée différée datée : " + s.date_arrivee())
	for rang in 3:
		var v := Scene.ouvrir(app, s.s if is_instance_valid(s) else vraies.recrue, rang)
		vraies["recrue"] = v.s
		var mots := textes(v)
		check(mots.count(v.date_arrivee()) >= 1 and mots.to_lower().count(v.date_arrivee()) >= 2, "date sur le contrat et la photo, variante %d : %s" % [rang, mots])
		check(not "officiel" in mots.to_lower() and bool((v._maillot.material as ShaderMaterial).get_shader_parameter("plie")), "ni « Officiel » ni maillot porté, variante %d" % rang)
		s = v
	check(not str(s.s.nom).is_empty() and s.s.indemnite != null and s.s.fin != null, "recrue connue : %s, %s, %s" % [s.s.nom, str(s.s.indemnite), str(s.s.fin)])
	vraies["recrue"] = s.s
	fermer()

func libre() -> void:
	var seuils: Dictionary = Scene.reglages().seuils.libre
	var vrais := seuils.duplicate()
	seuils.merge({"part": 9.0, "places": 999}, true)
	var tries: Array = app.model.market.filter(func(p: Dictionary) -> bool: return bool(p.get("available", false)) and p.get("agent") != null)
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.salary) < float(b.salary))
	for p: Dictionary in tries.slice(0, 12):
		if not await signer_nego(p, "recruit"): continue
		var s := scene()
		check(s != null and s.genre == 2 and str(s.s.id) == str(p.id), "joueur libre signé : sa carte du club")
		if s != null: vraies["libre"] = s.s
		break
	check(vraies.has("libre"), "un joueur libre a signé : " + str(app.last_error))
	seuils.merge(vrais, true)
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

func textes(s: CanvasLayer) -> String:
	var out := ""
	for l: Label in s.find_children("*", "Label", true, false): out += l.text + "\n"
	return out

## Pré-contrat : même traitement qu'une recrue attendue.
func pre_contrat() -> void:
	var avant: Dictionary = app.model.duplicate()
	var p: Dictionary = app.model.market[0]
	var mut: Dictionary = app.model.get("mutations", {})
	var garde: Variant = mut.get("preContracts")
	avant["mutations"] = mut.duplicate(true)
	mut["preContracts"] = {"arrivals": [{"id": "pre-1", "playerId": str(p.id), "name": str(p.name), "pos": str(p.pos), "salary": 9000, "years": 2, "arrival": "2027-07-01", "arrivalLabel": "1er juillet 2027"}]}
	app.model["mutations"] = mut
	var signe := Scene.situation(app, "precontract_offer", avant)
	check(str(signe.get("genre", "")) == "recrue" and bool(signe.get("pre", false)), "pré-contrat reconnu : " + str(signe.get("genre", "")))
	if not signe.is_empty():
		var s := Scene.ouvrir(app, signe, 0)
		var mots := textes(s)
		check("Pré-contrat" in mots and "1er juillet 2027" in mots and "de juillet 2027 à juin 2029" in mots, "pré-contrat daté : " + mots)
		fermer()
	check(Scene.situation(app, "precontract_offer", app.model).is_empty(), "aucun pré-contrat de plus : pas de scène")
	mut["preContracts"] = garde

## Moins de 18 ans : son représentant signe aussi. Noms composés, clauses exactes.
func contrat_exact() -> void:
	var mineur: Dictionary = (vraies.jeune as Dictionary).duplicate(true)
	mineur.joueur["age"] = 17
	var s := Scene.ouvrir(app, mineur, 0)
	check(s.find_child("SignatureRepresentant", true, false) != null, "à 17 ans, le représentant légal signe aussi")
	mineur.joueur["age"] = 18
	s = Scene.ouvrir(app, mineur, 0)
	check(s.find_child("SignatureRepresentant", true, false) == null, "à 18 ans, le joueur signe seul")
	s = Scene.ouvrir(app, vraies.cadre, 0)
	var lignes: Array = s.clauses()
	check(lignes.size() >= 3 and str(lignes[0][1]).contains("jusqu’en") and str(lignes[1][1]) == str(vraies.cadre.poste), "clauses du contrat : " + str(lignes))
	for paire: Array in [["Jean-Baptiste Senechal", "J.-B. Senechal"], ["Antoine Leroux", "A. Leroux"], ["Pierre de la Tour", "P. de la Tour"]]:
		check(Scene._griffe(paire[0]) == paire[1], "signature de " + paire[0] + " : " + Scene._griffe(paire[0]))
	for paire: Array in [["Pierre de la Tour", "de la Tour"], ["Johan van der Merwe", "van der Merwe"], ["Tom Pickles", "Pickles"]]:
		check(Scene._famille(paire[0]) == paire[1], "représentant de %s : %s" % [paire[0], Scene._famille(paire[0])])
	# La plume est sur l'encre : au bout de chaque lettre, elle est dans la case de cette lettre.
	for k in 12:
		var fait: float = s._geste_total * k / 11.0
		var ou: Vector2 = Scene._plume_sur(s._lettres, fait)
		check(s._lettres.any(func(l: Dictionary) -> bool: return Rect2(l.n.position / s.u, l.n.size / s.u).grow(14.0).has_point(ou)), "plume sur les lettres à %d/11 : %s" % [k, str(ou)])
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
		# Le geste de trop, 0,2 s après : avalé, la page dessous n'a rien reçu.
		await create_timer(.2).timeout
		check(scene() != null, geste + " : les gestes sont encore retenus")
		for i in 2: await touche(KEY_SPACE)
		for i in 2: await clic(Vector2(640, 400))
		var fin := Time.get_ticks_msec() + 4000
		while scene() != null and Time.get_ticks_msec() < fin: await process_frame
		check(scene() == null, geste + " : la page revient")
		check(str(app.model.meta.calendarToday) == jour and str(app.route) == route and not app.waiting, geste + " : rien d'autre ne se passe")
	# Jusqu'au bout sans toucher à rien : 4 s, puis plus rien à l'écran.
	var s2 := Scene.ouvrir(app, vraies.cadre, 1)
	await settle(2)
	s2.temps = Scene.FIN - .02
	await create_timer(.15).timeout
	check(scene() != null and s2._retenu >= 0.0 and is_equal_approx(s2._fond.modulate.a, 0.0), "à la fin, la page est revenue et les gestes sont retenus")
	await touche(KEY_SPACE)
	await clic(Vector2(640, 400))
	await create_timer(.6).timeout
	check(scene() == null, "la scène se ferme seule")
	check(str(app.model.meta.calendarToday) == jour and str(app.route) == route, "rien n'a bougé dessous")
	check(is_equal_approx(Scene.FIN, 5.0) and is_equal_approx(float(Scene.reglages().vitesse), 1.0), "cinq secondes")

func plafonds() -> void:
	var seuils: Dictionary = Scene.reglages().seuils
	var jour := str(app.model.meta.calendarToday)
	var tries: Array = app.model.squad.duplicate()
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.salary) > float(b.salary))
	for g: String in Scene.GENRES:
		Scene._memoire(app).erase(g)
		var vus: Array = []
		for i in 6: vus.append(Scene._noter(app, {"genre": g, "id": "x%d" % i}))
		check(Scene._noter(app, {"genre": g, "id": "x5"}) == vus[5] and Scene._vues(app, g).size() == 6, g + " : la même signature rechargée garde sa scène et ne compte qu'une fois")
		var textes_: Array = Scene.reglages().textes[g]
		for i in 5:
			check(posmod(vus[i], 2) != posmod(vus[i + 1], 2) and posmod(vus[i], textes_.size()) != posmod(vus[i + 1], textes_.size()), g + " : jamais deux fois la même mise en scène d'affilée")
		# Plafond atteint : un salaire moyen n'a plus de scène, la vedette l'a toujours.
		var moyen := Scene._fiche(tries.back(), {"genre": g, "salaire": float(tries[3].salary) + 1.0, "role": "titulaire"})
		check(not Scene.marquante(app, moyen), g + " : plus de scène au-delà du plafond")
		if g != "jeune": check(Scene.marquante(app, Scene._fiche(tries.back(), {"genre": g, "salaire": 1.0e9})), g + " : la vedette passe toujours")
		# Sauvegarde de la veille rouverte : ces scènes n'ont pas encore eu lieu.
		app.model.meta["calendarToday"] = "2000-01-01"
		check(Scene._vues(app, g).is_empty() and Scene.marquante(app, moyen), g + " : après un rechargement, les scènes à venir ne comptent plus")
		app.model.meta["calendarToday"] = jour
		for v: Dictionary in Scene._memoire(app)[g].scenes: v["saison"] = "ancienne"
		check(Scene.marquante(app, moyen), g + " : la saison suivante repart de zéro")
		check(int(seuils[g].par_saison) <= 4, g + " : rare dans une saison")
		Scene._memoire(app).erase(g)
	# Groupe au plancher, tous au même salaire : personne n'est un cadre par son salaire.
	var egal := {"squad": []}
	for i in 30: egal.squad.append({"id": str(i), "salary": 1000})
	check(Scene.rang_salaire(egal, "3", 1000.0) == 30, "à salaire égal, pas de premier rang")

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
				for l: Label in s._contrat.find_children("*", "Label", true, false):
					var z := l.get_global_transform()
					check(ecran.has_point(z * Vector2(0, l.size.y / 2.0)) and ecran.has_point(z * Vector2(minf(l.size.x, float(l.get_meta("encre", 0.0)) * s.u), l.size.y / 2.0)), ou + " : contrat coupé au bord : " + l.text)
				check(s._tirage.visible and ecran.encloses(s._tirage.get_node("SignatureTirage/SignatureVisage").get_global_rect().grow(-2)), ou + " : la photo est entière à l'écran")
				fermer()
	root.size = Vector2i(1280, 720)
	await settle(3)

# --- Images et film ---------------------------------------------------------------------------------------------------------

func photo(nom: String) -> void:
	await settle(3)
	root.get_texture().get_image().save_jpg(captures.path_join(nom + ".jpg"), .9)

func taille(t: Vector2i) -> void:
	root.size = t
	DisplayServer.window_set_size(t)
	await settle(10)

func scene_a(signe: Dictionary, rang: int) -> CanvasLayer:
	var s := Scene.ouvrir(app, signe, rang)
	s.set_process(false)
	await settle(6)
	return s

func images() -> void:
	var immediat: Dictionary = Scene._fiche(app.model.squad[9], {"genre": "recrue", "saisons": 2, "fin": 2, "arrivee": "immediate", "salaire": 6200, "role": "titulaire"})
	var mineur: Dictionary = (vraies.jeune as Dictionary).duplicate(true)
	mineur.joueur["age"] = 17
	mineur["nom"] = "Johan van der Merwe"
	var compose: Dictionary = (vraies.cadre as Dictionary).merged({"nom": "Jean-Baptiste Senechal"}, true)
	await taille(Vector2i(1920, 1080))
	for cas: Array in [["recrue-differe", vraies.recrue, 0], ["recrue-differe-b", vraies.recrue, 1], ["recrue-immediate", immediat, 0], ["jeune", vraies.jeune, 0], ["jeune-17-ans", mineur, 1], ["libre", vraies.libre, 0], ["libre-b", vraies.libre, 1], ["cadre", vraies.cadre, 0], ["cadre-compose", compose, 1]]:
		var s: CanvasLayer = await scene_a(cas[1], cas[2])
		s._peindre(4.55)
		await photo("%s-1080" % cas[0])
		if cas[2] == 0:
			s._peindre(1.6)
			await photo("%s-plume-1080" % cas[0])
		fermer()
	await taille(Vector2i(1280, 720))
	# Autres clubs : rouge uni, cerceaux, blanc, club créé.
	var club: Dictionary = app.model.club
	var ident: Dictionary = club.presentation if club.get("presentation") is Dictionary else club
	var garde := ident.duplicate(true)
	var Tenue: Script = load("res://ui/tenue_club.gd")
	for cas: Array in [["rouge", "#b3202c", "uni"], ["cerceaux", "#1f4f9a", "cerceaux"], ["blanc", "#f0efe9", "chevron"], ["vert", "#12603f", "bandes-verticales"]]:
		ident["color"] = cas[1]
		for i in 400:
			ident["slug"] = "essai-%d" % i
			if Tenue.motif(club) == cas[2]: break
		for g: String in ["recrue", "cadre"]:
			var s: CanvasLayer = await scene_a(immediat if g == "recrue" else vraies.cadre, 0)
			s._peindre(4.55)
			await photo("club-%s-%s" % [cas[0], g])
			if g == "cadre" and cas[0] in ["rouge", "cerceaux"]: await film("club-" + cas[0], s)
			fermer()
	ident["maillots"] = {"domicile": {"motif": "echarpe", "col": "polo", "c1": "#123f7a", "c2": "#f0d050", "c3": "#f0d050", "manches": "corps"}}
	var cree: CanvasLayer = await scene_a(vraies.cadre, 0)
	cree._peindre(4.55)
	await photo("club-cree-cadre")
	fermer()
	ident.clear()
	ident.merge(garde)
	# Films des quatre situations, devant la vraie page de la signature.
	for g: String in Scene.GENRES:
		if g != "jeune":
			app._navigate("Effectif" if g == "cadre" else "Recrutement")
			app.management_ui["nego_donnant"] = {"cle": ("renew:" if g == "cadre" else "recruit:") + str(vraies[g].id), "route": str(app.route)}
		else: app._navigate("Centre")
		app._render()
		await settle(20)
		var s: CanvasLayer = await scene_a(vraies[g], 0)
		await film(g, s)
		fermer()

func film(nom: String, s: CanvasLayer) -> void:
	DirAccess.make_dir_recursive_absolute(captures.path_join("film-" + nom))
	for i in int(Scene.FIN * 30.0):
		s._peindre(i / 30.0)
		await settle(2)
		root.get_texture().get_image().save_jpg(captures.path_join("film-%s/%03d.jpg" % [nom, i]), .88)
