extends SceneTree
## Arrêts de jeu rares dans le VRAI écran du match (godot-match-arrets-ecran.cjs prépare la carrière Monde) :
## vraie interface, vraie régie des temps forts, vraie liaison 3D (match_liaison.gd) et vrai écran intermédiaire
## (terrain 2D, bandeau, carte d'arrêt, horloge). D'abord un vrai match du moteur (vrai-match.json : temps fort
## qui finit sur un en-avant, vrais plans et vrais événements, rejoués par receive). Puis le moteur est mis en pause
## et la régie reçoit une suite scriptée de faits du moteur (plans au format réel de native/engine/match-direct.cjs) :
##   1. en-avant de A (dernier plan 3D), liaison : en-avant de B, puis mêlée pour A ;
##   2. les mêmes faits rejoués par le terrain 2D de l'écran intermédiaire ;
##   3. carton (terrain 2D en retard de deux minutes : la carte attend qu'il arrive au fait), reprise, puis blessure.
## Le texte rendu (bandeau, carte, horloge) est relu à chaque étape ; une capture PNG par étape quand le jeu est rendu.
## Vérificateur de #1319 : « En-avant » sans équipe, carte « CARTON JAUNE · 33′ » sous une horloge à 31:59.
const Regie = preload("res://ui/contextual/match_temps_forts.gd")
const Between = preload("res://ui/contextual/match_between.gd")
const Liaison = preload("res://match_liaison.gd")
const Bulles = preload("res://ui/contextual/match_bulles_adjoint.gd")
const Colonne = preload("helpers/direct_colonne.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var proof := OS.get_environment("CD_MATCH_ARRETS_ARTIFACTS")
var captures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("ECHEC : ", message)

func settle(frames: int = 8) -> void:
	for i in frames: await process_frame

func wait_command(limit_ms: int = 60000) -> void:
	var deadline := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle(3)

func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await wait_command()

func surface() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null

func capture(nom: String) -> void:
	if DisplayServer.get_name() == "headless" or captures >= 20: return
	captures += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(proof.path_join("%d-%s.png" % [captures, nom]))

## Quinze joueurs par équipe autour de `centre` : forme du moteur (scène 3D) et forme compacte du terrain 2D.
func joueurs(centre: Vector2) -> Array:
	var liste: Array = []
	for side in 2:
		for slot in 15:
			var p := centre + Vector2((slot % 5) * 1.6 - 3.2 + (side * 2 - 1) * 1.2, (slot / 5) * 3.0 + side * 0.8)
			liste.append({"id": "%d-%d" % [side, slot], "side": side, "slot": slot, "x": clampf(p.x, 1.0, 99.0), "y": clampf(p.y, 1.0, 69.0), "featured": false})
	return liste

func compacts(centre: Vector2) -> Array:
	return joueurs(centre).map(func(p: Dictionary) -> Array: return [p.side, p.slot, p.x, p.y, 0, p.id])

## Fait du terrain 2D (élément de direct.deroule).
func fait_2d(i: int, minute: int, kind: String, equipe: int, possession: int, x: float, texte: String) -> Dictionary:
	return {"i": i, "minute": minute, "horloge": "%d′" % minute, "kind": kind, "equipe": equipe, "texte": texte,
		"scene": {"kind": kind, "possession": possession, "periode": 1, "ballon": [x, 30.0], "origine": [x, 30.0], "joueurs": compacts(Vector2(x, 30))}}

## Nom du club `camp` tel que la ligne d'état l'écrit.
func club(equipes: Array, camp: int) -> String:
	return Between.etat_du_fait("try", camp, NAN, equipes).trim_prefix("Essai — ")

## Équipe du fait `i` du moteur (scene.team ; fautive pour un en-avant, dist/restarts.js handFault), -1 sinon.
func equipe_du_fait(events: Array, i: int) -> int:
	if i < 0 or i >= events.size() or not events[i] is Dictionary or not events[i].get("scene") is Dictionary: return -1
	var t: Variant = events[i].scene.get("team", -1)
	return int(t) if (t is int or t is float) else -1

## 0. Vrai match joué par le moteur (godot-match-arrets-ecran.cjs, vrai-match.json) : un temps fort qui finit sur
## un en-avant, avec ses vrais plans (scène 3D normalisée, sans scene.team) et ses vrais événements, puis les
## minutes suivantes. Tout passe par la vraie régie (receive), la vraie liaison et le vrai écran intermédiaire ;
## à chaque en-avant montré (plan 3D, bandeau de liaison, terrain 2D), le texte rendu doit nommer l'équipe du
## fait en-avant du moteur, jamais celle de la mêlée qui suit (vérificateur de #1319, film : « En-avant » seul en
## 3D, puis « En-avant — Alder Fen XV » à l'écran intermédiaire pour un en-avant de MBR).
func vrai_match(view: Control, regie: Node) -> void:
	var donnees: Variant = JSON.parse_string(FileAccess.get_file_as_string(proof.path_join("vrai-match.json")))
	var vies: Array = donnees.get("vies", []) if donnees is Dictionary else []
	check(vies.size() >= 2, "Vrai match : un temps fort qui finit sur un en-avant, puis la suite (%d minutes)" % vies.size())
	if vies.size() < 2: return
	var ecran: Control = regie.between
	# Le temps fort du coup d'envoi de ce Godot finit d'abord : seule la suite enregistrée alimente ensuite la régie.
	var limite := Time.get_ticks_msec() + 60000
	while regie.etat == Regie.JEU and Time.get_ticks_msec() < limite: await process_frame
	var lus: Dictionary = {}
	var compte := {"3d": 0, "liaison": 0, "2d": 0}
	for n in vies.size():
		var live: Dictionary = (vies[n] as Dictionary).duplicate()
		# Pause : la régie ne redemande aucune minute au moteur de ce Godot (le temps fort se joue quand même).
		live["paused"] = true
		var events: Array = live.get("events", [])
		var equipes: Array = live.get("teams", [])
		regie.receive(app.model, live)
		var cle_avant := ""
		limite = Time.get_ticks_msec() + 90000
		while regie.etat == Regie.JEU and Time.get_ticks_msec() < limite:
			await process_frame
			var cle := ("L%d" % regie._liaison_plan) if regie.phase == "liaison" else ("P%d:%s" % [regie.index, regie.phase])
			var stable := cle == cle_avant
			cle_avant = cle
			if not stable or lus.has(str(n) + cle): continue
			var lu := str(ecran.etat.text)
			if regie.phase == "liaison":
				var bandeaux: Array = regie.liaison.get("bandeaux", [])
				var arrets: Array = regie.liaison.get("arrets", [])
				var k: int = regie._liaison_plan
				if k < 0 or k >= bandeaux.size() or str(bandeaux[k].get("libelle", "")) not in ["En-avant", "Passe en avant"]: continue
				var fautif := equipe_du_fait(events, int(arrets[k]) if k < arrets.size() else -1)
				lus[str(n) + cle] = true
				compte["liaison"] += 1
				check(fautif in [0, 1] and lu == str(bandeaux[k].libelle) + " — " + club(equipes, fautif),
					"Vrai match, liaison : l'en-avant nomme l'équipe fautive du moteur (%s, fautive %s)" % [lu, club(equipes, fautif)])
			elif regie.phase == "jeu" and regie.index >= 0 and regie.index < (regie.tf.plans as Array).size():
				var plan: Dictionary = regie.tf.plans[regie.index]
				if str(plan.get("kind", "")) != "hand-fault": continue
				var fautif := equipe_du_fait(events, int(plan.get("index", -1)))
				lus[str(n) + cle] = true
				compte["3d"] += 1
				check(fautif in [0, 1] and lu == "En-avant — " + club(equipes, fautif),
					"Vrai match, 3D : le plan en-avant nomme l'équipe fautive du moteur (%s, fautive %s, scène sans team : %s)" % [lu, club(equipes, fautif), str(not (plan.get("scene", {}) as Dictionary).has("team"))])
				await capture("vrai-3d-en-avant")
		if regie.etat != Regie.INTER: continue
		# Écran intermédiaire : le terrain 2D reprend au dernier fait montré (l'en-avant) puis rejoue la suite.
		await settle(4)
		for pas in 40:
			var joue: Variant = ecran.terrain.joue
			if joue is Dictionary and str(joue.get("kind", "")) == "hand-fault" and ecran.terrain.en_retard() and not lus.has("T%d" % int(joue.get("i", -1))):
				var fautif := equipe_du_fait(events, int(joue.get("i", -1)))
				var lu := str(ecran.etat.text)
				lus["T%d" % int(joue.get("i", -1))] = true
				compte["2d"] += 1
				check(fautif in [0, 1] and lu == "En-avant — " + club(equipes, fautif),
					"Vrai match, écran intermédiaire : l'en-avant nomme l'équipe fautive du moteur (%s, fautive %s)" % [lu, club(equipes, fautif)])
				await capture("vrai-ecran-en-avant")
			if not ecran.terrain.en_retard(): break
			ecran.terrain.gel = true
			ecran.terrain.avancer(0.3)
			await settle(3)
	print("MATCH_ARRETS_VRAI_MATCH ", JSON.stringify(compte))
	check(int(compte["3d"]) >= 1, "Vrai match : le plan en-avant est lu en 3D (%s)" % JSON.stringify(compte))
	check(int(compte["2d"]) + int(compte["liaison"]) >= 1, "Vrai match : l'en-avant est relu après le temps fort, liaison ou écran intermédiaire (%s)" % JSON.stringify(compte))

func pastille(ecran: Control) -> bool:
	var tag: Node = ecran.phrase_fm.find_child("MatchBetweenPlayLineTag", true, false) if is_instance_valid(ecran.phrase_fm) else null
	return tag != null and not tag.is_queued_for_deletion()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = root.size
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await command("import", {"text": FileAccess.get_file_as_string(proof.path_join("monde.json"))})
	await command("begin_match")
	var limite := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < limite and (surface() == null or surface().regie == null):
		var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
		await settle(2)
	var view := surface()
	check(view != null and view.regie != null, "Le direct en temps forts s'ouvre")
	if view == null or view.regie == null:
		finir()
		return
	# Le moteur reste en pause : seule la suite scriptée alimente la régie (sa lecture propre est coupée).
	if not app.model.live.get("paused", false): await command("pause", {"paused": true})
	await settle(10)
	var regie: Node = view.regie
	await vrai_match(view, regie)
	regie.set_process(false)
	# La suite scriptée repart de zéro (horloge retenue, temps fort et liaison du vrai match).
	regie._horloge_vue = []
	regie.tf = {}
	regie.liaison = {}
	var ecran: Control = regie.between
	var vrai_live: Dictionary = app.model.live
	var equipes: Array = vrai_live.get("teams", [])
	var nom_a: String = Between.etat_du_fait("try", 0, NAN, equipes).trim_prefix("Essai — ")
	var nom_b: String = Between.etat_du_fait("try", 1, NAN, equipes).trim_prefix("Essai — ")
	check(not nom_a.is_empty() and not nom_b.is_empty() and nom_a != nom_b, "Fixture : deux clubs nommés (%s, %s)" % [nom_a, nom_b])

	# --- 1. Temps fort 3D fini sur l'en-avant de A ; liaison : en-avant de B, puis mêlée pour A ------------------
	var events_tf: Array = [
		{"scene": {"kind": "carry", "team": 0, "possession": 0}, "text": "Course."},
		{"scene": {"kind": "hand-fault", "team": 0, "possession": 0, "cause": "knock-on", "ball": {"x": 45.0, "y": 30.0}}, "text": "A commet un en-avant : introduction adverse."},
		{"scene": {"kind": "scrum", "possession": 1}, "text": "Mêlée."},
		{"scene": {"kind": "carry", "team": 1, "possession": 1}, "text": "Course."},
		{"scene": {"kind": "hand-fault", "team": 1, "possession": 1, "cause": "knock-on", "ball": {"x": 55.0, "y": 30.0}}, "text": "B commet un en-avant : introduction adverse."},
		{"scene": {"kind": "scrum", "possession": 0}, "text": "Mêlée pour A."},
	]
	# Plans au format réel de match-direct.cjs : {index, kind, equipe (scene.team du fait), horloge, texte, scene} ;
	# la scène est celle de CDMatch3DAdapter.normalize (key, kind, stage, period, players, ball, origin, possession),
	# sans team (le test d'avant posait scene.team, absent des vrais plans : vérificateur de #1319).
	var scene_3d := func(kind: String, possession: int, x: float) -> Dictionary:
		return {"key": "arrets-%s-%d" % [kind, int(x)], "kind": kind, "stage": "", "period": 1, "players": joueurs(Vector2(x, 30)),
			"ball": {"x": x, "y": 30.0}, "origin": {"x": x, "y": 30.0}, "possession": possession}
	var melee_scene: Dictionary = scene_3d.call("scrum", 0, 55.0)
	# Minutes de la suite écrite : juste après l'extrait du vrai match joué plus haut, car l'horloge de l'écran ne recule
	# jamais. Avec les lois de #1315, cet extrait commence vers la 46′ : l'ancien 31′ fixe tombait avant lui.
	# Accord de Léo (26/11, via le directeur) : « tu peux décaler les minutes de la séquence écrite du test « arrêts à
	# l'écran » de #1319 (option 1), contrôles et seuils inchangés ». Mêmes contrôles, minutes relatives (m0, m0+2, m0+3).
	# Minute de départ lue sur l'horloge affichée (live.minute compte les pas du chrono, pas les minutes de jeu).
	var m0: int = maxi(31, int(str(view.clock.text).split(":")[0].split("+")[0]) + 1)
	var tf1 := {"cle": "arrets-a", "plans": [{"index": 1, "kind": "hand-fault", "equipe": 0, "horloge": str(m0) + "′", "texte": "A commet un en-avant.", "scene": scene_3d.call("hand-fault", 0, 45.0)}], "debut": 0, "fin": 1}
	var tf2 := {"cle": "arrets-b", "plans": [{"index": 5, "kind": "scrum", "equipe": 0, "horloge": str(m0) + "′", "texte": "Mêlée pour A.", "scene": melee_scene}], "debut": 2, "fin": 5}
	var info := Liaison.analyser(tf1, tf2, events_tf)
	check(str(info.get("type", "")) == "melee" and bool(info.get("coupe_forcee", false)), "Liaison : en-avant de A, jeu, en-avant de B, mêlée (coupe)")
	var ecran_3d: Dictionary = {}
	for p: Dictionary in joueurs(Vector2(47, 30)): ecran_3d[p.id] = {"p": Vector2(p.x, p.y), "v": Vector2.ZERO}
	var lien := Liaison.construire(info, ecran_3d, {"p": Vector3(45.0, 0.1, -30.0), "porteur": ""}, Vector2(45, 25), 41)
	# Un essai des trois dernières minutes met sa pastille « ESSAI » sur la ligne d'état ; dès que la régie impose le texte
	# d'un arrêt (plan 3D, liaison), la pastille doit partir avec le texte (match filmé du 26/11 : « ESSAI | En-avant »).
	var pile: Variant = ecran.get("_dernier")
	if pile is Array and (pile as Array).size() > 2 and pile[2] is Dictionary:
		(pile[2] as Dictionary)["reperes"] = [{"kind": "try", "nom": "Fraser BUSH", "minute": int((pile[1] as Dictionary).get("minute", 0))}]
	ecran.forcer_etat("")
	var bulles_ecran := ecran.get_node_or_null(Bulles.NOM)
	if bulles_ecran != null: bulles_ecran.appliquer_phrase()
	var pastille_posee := pastille(ecran)
	check(pastille_posee, "Fixture : un essai récent pose sa pastille ESSAI sur la ligne d'état")
	regie._teams = equipes
	regie._score = [0, 0]
	regie.tf = tf1
	regie.etat = Regie.JEU
	regie.index = 0
	regie.phase = "jeu"
	regie.temps = 5.0
	regie._essai_montre = true
	regie._jalon_montre = true
	regie._montrer_jeu(true)
	regie._habiller()
	await settle(6)
	var lu_3d: Array = [str(ecran.etat.text)]
	await capture("3d-en-avant-A")
	regie.liaison = lien
	regie.phase = "liaison"
	for k in (lien.bandeaux as Array).size():
		regie._liaison_plan = k
		regie._habiller()
		await settle(4)
		lu_3d.append(str(ecran.etat.text))
		if k == 1: await capture("liaison-en-avant-B")
	regie.tf = tf2
	regie.phase = "jeu"
	regie.index = 0
	regie._habiller()
	await settle(4)
	lu_3d.append(str(ecran.etat.text))
	check(not pastille(ecran), "3D : le texte imposé par la régie ne garde pas la pastille ESSAI d'un essai récent (%s)" % str(lu_3d[0]))
	var voulu_3d := ["En-avant — " + nom_a, "En-avant — " + nom_a, "En-avant — " + nom_b, "Mêlée pour " + nom_a]
	check(lu_3d == voulu_3d, "3D et liaison : chaque en-avant nomme l'équipe fautive, puis la mêlée (%s)" % str(lu_3d))

	# --- 2. Écran intermédiaire : les mêmes faits joués par le terrain 2D ----------------------------------------
	regie.tf = {}
	regie.liaison = {}
	regie._vers_inter()
	await settle(30)
	check(ecran.is_visible_in_tree(), "L'écran intermédiaire est à l'écran")
	var base := maxi(1000, (vrai_live.get("events", []) as Array).size() + 50)
	var deroule: Array = [
		fait_2d(base, m0, "hand-fault", 0, 0, 45.0, "A commet un en-avant : introduction adverse."),
		fait_2d(base + 1, m0, "scrum", 1, 1, 45.0, "Mêlée pour B."),
		fait_2d(base + 2, m0, "hand-fault", 1, 1, 55.0, "B commet un en-avant : introduction adverse."),
		fait_2d(base + 3, m0, "scrum", 0, 0, 55.0, "Mêlée pour A."),
		fait_2d(base + 4, m0, "carry", 0, 0, 60.0, "A avance."),
		fait_2d(base + 5, m0 + 2, "card", 1, 0, 60.0, "Carton jaune pour Paul DURAND : exclusion de 10 minutes de jeu."),
		fait_2d(base + 6, m0 + 3, "carry", 0, 0, 64.0, "A avance."),
	]
	var events_live: Array = (vrai_live.get("events", []) as Array).duplicate()
	while events_live.size() < base + 8: events_live.append({"min": m0, "text": "Jeu.", "type": "play"})
	var direct_base: Dictionary = (vrai_live.get("direct", {}) as Dictionary).duplicate(true)
	direct_base.erase("tempsFort")
	direct_base.erase("arret")
	var envoyer := func(minute: int, horloge: String, montree: String, faits: int, reperes: Array, arret: Dictionary, pause: bool) -> void:
		var live: Dictionary = vrai_live.duplicate()
		var direct: Dictionary = direct_base.duplicate(true)
		direct["deroule"] = deroule.slice(0, faits)
		direct["borne"] = base + faits
		direct["horloge"] = horloge
		direct["horlogeMontree"] = montree
		direct["possession"] = 0
		direct["zone"] = {"x": 60.0, "kind": "carry"}
		direct["reperes"] = reperes
		if not arret.is_empty(): direct["arret"] = arret
		live["direct"] = direct
		live["events"] = events_live.slice(0, base + faits)
		live["minute"] = minute
		live["paused"] = pause
		live["atBreak"] = false
		live["finished"] = false
		regie.receive(app.model, live)
	ecran.terrain.gel = true
	envoyer.call(m0, str(m0) + "′", str(m0) + "′", 5, [], {}, true)
	var lu_2d: Array = []
	for k in 4:
		ecran.terrain.gel = true
		ecran.terrain.avancer(10.0)
		await settle(3)
		lu_2d.append(str(ecran.etat.text))
		if k == 2: await capture("ecran-en-avant-B")
	# Hors arrêt, « Équipe » en action principale : la rangée du haut n'élargit pas la page (10/12/2026, 1920).
	await settle(6)
	for nom: String in ["MatchBetweenStandingsColumn", "MatchPauseButton"]:
		var bloc := view.find_child(nom, true, false) as Control
		check(bloc != null and bloc.get_global_rect().end.x <= root.size.x - 18.0, "Hors arrêt : %s garde sa marge à droite (%.0f pour %d)" % [nom, bloc.get_global_rect().end.x if bloc != null else -1.0, root.size.x])
	check(lu_2d == ["En-avant — " + nom_a, "Mêlée pour " + nom_b, "En-avant — " + nom_b, "Mêlée pour " + nom_a],
		"Écran intermédiaire : en-avant de A, mêlée, en-avant de B, mêlée, chaque en-avant avec l'équipe fautive (%s)" % str(lu_2d))

	# --- 3. Carton (terrain 2D encore à la 31′), reprise, puis blessure -----------------------------------------
	ecran.terrain.avancer(10.0)
	var carton := {"cle": "carton-%d" % (base + 5), "raison": "carton", "rouge": false, "pourNous": true, "texte": "Carton jaune pour Paul DURAND : exclusion de 10 minutes de jeu.", "horloge": str(m0 + 2) + "′"}
	var reperes := [{"kind": "card", "nom": "Paul DURAND", "minute": m0 + 2, "rouge": false}]
	envoyer.call(m0 + 2, str(m0 + 2) + "′", str(m0) + "′", 6, reperes, carton, true)
	await settle(6)
	# Annonces synchronisées avec le terrain (07/12) : rien du carton avant que le terrain 2D n'y arrive.
	check(ecran.terrain.en_retard() and ecran.terrain.horloge_montree() == str(m0) + "′" and regie.arret.is_empty(), "La carte du carton attend le terrain 2D, encore à la minute d'avant")
	ecran.terrain.avancer(10.0)
	await settle(6)
	var titre := str(ecran.arret_titre.text) if is_instance_valid(ecran.arret_titre) else ""
	var horloge := str(view.clock.text)
	check(titre == "CARTON JAUNE · " + str(m0 + 2) + "′", "Carte d'arrêt du carton (%s)" % titre)
	check(horloge.split(":")[0] == str(m0 + 2), "Carte et horloge : même minute, « CARTON JAUNE · %d′ » et %s" % [m0 + 2, horloge])
	check(str(ecran.etat.text) == "Carton jaune pour Paul DURAND" and pastille(ecran), "Carton ouvert : le bandeau dit le carton, avec sa pastille (%s)" % str(ecran.etat.text))
	await capture("carton")
	# Reprise du jeu : la carte se ferme, le terrain joue le carton puis la course suivante.
	envoyer.call(m0 + 2, str(m0 + 2) + "′", str(m0 + 2) + "′", 6, reperes, {}, false)
	await settle(4)
	ecran.terrain.gel = true
	for k in 2:
		ecran.terrain.avancer(10.0)
		await settle(2)
	var reprise_horloge := str(view.clock.text)
	check(reprise_horloge.split(":")[0] == str(m0 + 2), "Après la carte : l'horloge ne recule pas (%s)" % reprise_horloge)
	var blessure := {"cle": "incident-arrets-%d" % (base + 6), "raison": "blessure", "rouge": false, "pourNous": false, "texte": "Blessure : Jean MARTIN doit quitter le terrain.", "horloge": str(m0 + 3) + "′"}
	envoyer.call(m0 + 3, str(m0 + 3) + "′", str(m0 + 3) + "′", 7, reperes, blessure, true)
	ecran.terrain.gel = true
	ecran.terrain.avancer(10.0)
	await settle(6)
	var titre_b := str(ecran.arret_titre.text) if is_instance_valid(ecran.arret_titre) else ""
	var horloge_b := str(view.clock.text)
	check(titre_b == "BLESSURE · " + str(m0 + 3) + "′", "Carte d'arrêt de la blessure (%s)" % titre_b)
	check(horloge_b.split(":")[0] == str(m0 + 3), "Blessure : carte et horloge à la même minute (%s)" % horloge_b)
	check(not str(ecran.etat.text).contains("Carton") and not pastille(ecran), "Blessure après le carton : ni carton ni pastille au bandeau (%s)" % str(ecran.etat.text))
	await capture("blessure-apres-carton")
	await remplacement_force(view)
	await banc_apres_changements()
	finir()

## 4. Remplacement forcé à choisir (Léo, 10/12/2026) : la colonne de gauche débordait. La carte de Gabi cède la place ;
## le panneau d'arrêt, le bonus, le banc et la barre de Mon XV restent entiers dans la fenêtre, à 1920 puis à 1280.
func remplacement_force(view: Control) -> void:
	var options: Array = []
	for j: Variant in app.model.live.get("reserves", []):
		if options.size() < 3 and j is Dictionary:
			options.append({"id": str(j.get("id", "")), "nom": str(j.get("name", "")), "poste": str(j.get("pos", "")), "energie": 90, "actuel": options.is_empty()})
	check(options.size() == 3, "Trois remplaçants à proposer (%d)" % options.size())
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = taille
		root.content_scale_size = taille
		await settle(20)
		view = surface()
		var ecran: Control = view.regie.between if view != null else null
		check(ecran != null and ecran.is_visible_in_tree(), "%d : écran intermédiaire affiché" % taille.x)
		if ecran == null: return
		# Gabi a un conseil à donner (sans rien d'utile à dire, sa carte s'efface d'elle-même) : il cède, puis revient.
		ecran.montrer_arret({})
		Colonne.conseils_longs(ecran)
		await settle(12)
		var avant := ecran.find_child("MatchBetweenAdviceCard", true, false) as Control
		check(avant != null and avant.visible, "%d : Gabi à l'écran avant l'arrêt (%s)" % [taille.x, str([ecran._gabi_voulu, ecran._gabi_cede, Colonne.bulles(ecran), ecran._arret.is_empty()])])
		var cle := "incident-choix-%d" % taille.x
		if ecran._dernier.size() > 1: ecran._dernier[1].incidentChoix = {"cle": cle}
		ecran.montrer_arret({"cle": cle, "raison": "blessure", "horloge": "34′", "texte": "Blessure : Jean MARTIN doit quitter le terrain, %s le remplace." % str(options[0].nom),
			"choix": {"type": "entrant", "options": options}})
		await settle(12)
		var gabi := ecran.find_child("MatchBetweenAdviceCard", true, false) as Control
		check(gabi != null and not gabi.visible, "%d : Gabi cède la place pendant l'arrêt" % taille.x)
		grille_tenue(ecran, "%d, choix à faire" % taille.x)
		var banc_noms: Array = ecran.find_child("MatchBetweenBenchTile", true, false).find_children("MatchBetweenPlayerName_*", "Button", true, false)
		var coupes: Array = banc_noms.map(func(b: Button): return b.text).filter(func(nom: String): return nom.ends_with("…"))
		check(banc_noms.size() == 8 and coupes.is_empty(), "%d, arrêt sur blessure : noms du banc entiers (%d noms, coupés : %s)" % [taille.x, banc_noms.size(), coupes])
		# Le banc a sa propre colonne (disposition F, 29/12) : le panneau n'a plus à se resserrer, même à 1280.
		check(ecran.arret_aide.visible, "%d : la place ne manque plus, le panneau garde ses phrases" % taille.x)
		await capture("choix-%d" % taille.x)
		ecran._choix_fait = {"cle": cle, "id": options[1].id, "nom": options[1].nom}
		ecran.montrer_arret(ecran._arret)
		await settle(12)
		grille_tenue(ecran, "%d, choix fait" % taille.x)
		ecran.montrer_arret({})
		await settle(10)
		check(gabi != null and gabi.visible, "%d : Gabi revient après l'arrêt" % taille.x)

## 5. Banc après des changements (vérificateur du lot A, 10/12/2026 : « M. BO… » dès le premier changement, jusqu'à la
## fin). Un sorti prend la place de son remplaçant dans les réserves, comme au moteur (« sorti », minutes jouées) ; les
## titulaires aux noms les plus longs sortent d'abord. Avec puis sans titulaire usé (marqueurs « Hors poste »).
func banc_apres_changements() -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		root.content_scale_size = taille
		await settle(24)
		var view := surface()
		var ecran: Control = view.regie.between if view != null else null
		check(ecran != null and ecran.is_visible_in_tree(), "%d : écran intermédiaire affiché après changements" % taille.x)
		if ecran == null: return
		var depart: Array = ecran._brut.duplicate()
		for cas: Array in [[1, false], [5, false], [5, true]]:
			var live: Dictionary = (depart[1] as Dictionary).duplicate(true)
			var titulaires: Array = live.get("lineup", [])
			var reserves: Array = live.get("reserves", [])
			var ordre: Array = range(titulaires.size())
			ordre.sort_custom(func(a: int, b: int) -> bool: return str(titulaires[a].get("name", "")).length() > str(titulaires[b].get("name", "")).length())
			var sortis: Array = []
			for k in int(cas[0]):
				var sorti: Dictionary = (titulaires[ordre[k]] as Dictionary).duplicate()
				sorti.merge({"dispo": "sorti", "minutes": 33 + k * 6, "condition": 58, "injury": 0}, true)
				titulaires[ordre[k]] = reserves[k]
				reserves[k] = sorti
				sortis.append(str(sorti.get("id", "")))
			for joueur: Dictionary in titulaires: joueur["condition"] = 90
			if cas[1]: titulaires[ordre[-1]]["condition"] = 25
			ecran.update_frame(depart[0], live, depart[2], depart[3])
			await settle(16)
			var contexte := "%d, %d changement(s)%s" % [taille.x, cas[0], ", un titulaire usé" if cas[1] else ""]
			var tuile := ecran.find_child("MatchBetweenBenchTile", true, false) as Control
			var noms: Array = tuile.find_children("MatchBetweenPlayerName_*", "Button", true, false).filter(func(b: Button) -> bool: return not b.is_queued_for_deletion())
			var coupes: Array = noms.map(func(b: Button): return b.text).filter(func(nom: String): return nom.ends_with("…"))
			check(noms.size() == 8 and coupes.is_empty(), "%s : noms du banc entiers (%d noms, coupés : %s)" % [contexte, noms.size(), coupes])
			var rognes: Array = noms.filter(func(b: Button) -> bool: return b.get_combined_minimum_size().x > (b.get_parent().get_parent() as Control).size.x + 1.0).map(func(b: Button): return b.text)
			check(rognes.is_empty(), "%s : aucun nom rogné par sa colonne (%s)" % [contexte, rognes])
			for id: String in sortis:
				var ligne: Array = noms.filter(func(b: Button) -> bool: return str(b.get_meta("player_id", "")) == id)
				if ligne.is_empty(): continue
				var case: Node = ligne[0].get_parent().get_parent().get_parent().get_parent()
				var pilule := case.find_child("BancDispo", true, false) as Control
				var minutes := case.find_child("BancMinutes", true, false) as Control
				var mot: Array = pilule.find_children("*", "Label", true, false) if pilule != null else []
				check(pilule != null and str(pilule.get_meta("etat", "")) == "sorti" and not mot.is_empty() and str(mot[0].text).to_lower().contains("sorti"), "%s : le sorti reste écrit" % contexte)
				check(minutes != null and minutes.is_visible_in_tree() and tuile.get_global_rect().grow(1.0).encloses(minutes.get_global_rect()), "%s : ses minutes jouées restent à l'écran" % contexte)
			for piece: Node in tuile.find_children("Banc*", "Control", true, false):
				if (piece as Control).is_visible_in_tree() and not piece.is_queued_for_deletion():
					check((piece as Control).get_global_rect().end.x <= tuile.get_global_rect().end.x + 1.0, "%s : %s ne déborde pas du banc" % [contexte, piece.name])
			await capture("banc-%d-%d%s" % [taille.x, cas[0], "-use" if cas[1] else ""])
			var rangee: Control = noms[0].get_parent().get_parent().get_parent()
			print("BANC_APRES_MESURE ", contexte, " densite=", ecran._densite, " rangee=", rangee.size.x, " colonnes=", rangee.get_children().map(func(c: Control): return c.size.x))
		ecran.update_frame(depart[0], depart[1], depart[2], depart[3])
		await settle(8)

## La grille reste dans le cadre de l'écran (pas seulement dans la fenêtre) et aucun bloc n'est écrasé.
func grille_tenue(ecran: Control, contexte: String) -> void:
	var hote := ecran.get_global_rect()
	for nom: String in ["MatchBetweenStop", "MatchBetweenStopResume", "MatchBetweenStopTeam", "MatchBetweenBonus", "MatchBetweenBenchTile", "MatchBetweenSquadBar"]:
		var bloc := ecran.find_child(nom, true, false) as Control
		if bloc == null or not bloc.is_visible_in_tree():
			check(nom == "MatchBetweenBonus", "%s : %s présent" % [contexte, nom])
			continue
		var cadre := bloc.get_global_rect()
		check(cadre.end.y <= hote.end.y + 1.0 and cadre.end.x <= hote.end.x + 1.0, "%s : %s ne déborde pas (%s dans %s)" % [contexte, nom, cadre, hote])
		check(cadre.size.y + 1.0 >= bloc.get_combined_minimum_size().y, "%s : %s pas écrasé" % [contexte, nom])
	var panneau := ecran.find_child("MatchBetweenStop", true, false) as Control
	var bonus := ecran.find_child("MatchBetweenBonus", true, false) as Control
	for nom: String in ["MatchBetweenStopOptions", "MatchBetweenStopResume", "MatchBetweenStopTeam"]:
		var dedans := ecran.find_child(nom, true, false) as Control
		if dedans == null or not dedans.is_visible_in_tree(): continue
		var cadre_dedans := dedans.get_global_rect()
		check(panneau.get_global_rect().grow(1.0).encloses(cadre_dedans), "%s : %s reste dans le panneau (%s dans %s)" % [contexte, nom, cadre_dedans, panneau.get_global_rect()])
		if bonus != null and bonus.is_visible_in_tree(): check(not bonus.get_global_rect().intersects(cadre_dedans), "%s : %s n'est pas sous le bonus" % [contexte, nom])

func finir() -> void:
	print("MATCH_ARRETS_ECRAN %d controles, %d echec" % [checks, failures.size()])
	for f in failures: print("  - ", f)
	if is_instance_valid(app):
		app.closing = true
		app.bridge.stop()
	for i in 10: await process_frame
	quit(0 if failures.is_empty() else 1)
