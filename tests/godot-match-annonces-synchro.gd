extends SceneTree
## Annonces du match 2D synchronisées avec le terrain (godot-match-annonces-synchro.cjs prépare la carrière Monde).
## À chaque instant montré : bandeau, phrase, événements, temps forts, courbe, classement en direct, journal et vue des
## petites fenêtres concordent avec le dernier fait joué par le terrain, jamais avec un fait encore à jouer.
## L'attendu est calculé ici, depuis le journal brut du moteur et la file du terrain, pas par le code vérifié.
const Regie = preload("res://ui/contextual/match_temps_forts.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_SYNCHRO_CAPTURES")
var _classements: Array = []
var _essais_attendus := 0
var _points_attendus := 0
var _pauses := 0
var _arrets := 0
var _capture_i := -1
var _capture_faite := false
## « mi-temps » : arrêt-décision au tick de la mi-temps avec des faits encore à jouer après lui (CD_GODOT_SEED choisie).
var mode := OS.get_environment("CD_SYNCHRO_MODE")
var _office_vu := false
var _office_essais := 0
var _arret_mi_temps := false

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok and failures.size() < 25 and not message in failures:
		failures.append(message)
		printerr("ECHEC : ", message)

func settle(frames: int = 3) -> void:
	for i in frames: await process_frame

func wait_command(limit_ms: int = 90000) -> void:
	var deadline := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle(2)
	_figer()

func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await wait_command()

func surface() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null

func regie() -> Node:
	var v := surface()
	return v.regie if v != null else null

## La régie ne demande aucune minute d'elle-même et le terrain n'avance que quand la suite le dit.
func _figer() -> void:
	var r := regie()
	if r == null or r.between == null: return
	r.attente = -1.0e9
	r.between.terrain.set_process(false)

func live() -> Dictionary:
	return app.model.get("live", {}) if app.model.get("live") is Dictionary else {}

## Premier indice du journal que le terrain n'a pas montré (le moteur retient aussi l'action en cours : `borne`).
func limite() -> int:
	var terrain: Control = regie().between.terrain
	var n: int = mini(live().get("events", []).size(), int(live().direct.get("borne", live().get("events", []).size())))
	return mini(n, terrain.prochain_i()) if terrain.en_retard() else n

static func score_au(events: Array, jusque: int) -> Array:
	for i in range(jusque - 1, -1, -1):
		var scene: Variant = events[i].get("scene")
		if scene is Dictionary and scene.get("score") is Array: return [int(scene.score[0]), int(scene.score[1])]
	return [0, 0]

static func indices(parent: Node, prefixe: String) -> Array:
	var trouves: Array = []
	for enfant: Node in parent.find_children(prefixe + "*", "", true, false):
		trouves.append(int(str(enfant.name).trim_prefix(prefixe)))
	trouves.sort()
	return trouves

static func texte_de(noeud: Node) -> String:
	if noeud is Label: return (noeud as Label).text
	var labels := noeud.find_children("*", "Label", true, false)
	return (labels[0] as Label).text if not labels.is_empty() else ""

## Classements que le moteur a envoyés, avec le score auquel ils valent.
func noter_classement() -> void:
	var direct: Variant = live().get("direct")
	if not direct is Dictionary or not direct.get("journee") is Dictionary: return
	var points := {}
	for r: Variant in direct.journee.get("classement", []): points[int(r.rang)] = int(r.points)
	if points.is_empty(): return
	_classements.append({"score": score_au(live().events, int(direct.get("borne", live().events.size()))), "points": points})

func verifier(contexte: String) -> void:
	var r := regie()
	if r == null or r.etat != Regie.INTER or live().is_empty(): return
	var view := surface()
	var ecran: Control = r.between
	var events: Array = live().get("events", [])
	var l := limite()
	var attendu := score_au(events, l)
	var ou := "%s (limite %d/%d, %s′)" % [contexte, l, events.size(), str(live().get("minute"))]
	var texte_score := "%d — %d" % attendu
	check(view.score.text == texte_score, "Bandeau %s : %s, attendu %s" % [ou, view.score.text, texte_score])
	var reperes: Array = live().direct.get("reperes", [])
	var montres: Array = reperes.filter(func(x: Variant): return int(x.i) < l).map(func(x: Variant): return int(x.i))
	# Récap : tous les essais et cartons montrés (aucun d'avance), les autres points dans leur ligne, le score montré.
	var liste: Array = []
	for ligne_recap: Node in ecran.evenements.find_children("MatchBetweenEventLine*", "PanelContainer", true, false):
		if not ligne_recap.is_queued_for_deletion(): liste.append_array((ligne_recap.get_meta("faits") as Array).map(func(x: Variant): return int(x)))
	liste.sort()
	var attendus: Array = reperes.filter(func(x: Variant): return int(x.i) < l and str(x.kind) in ["try", "card"]).map(func(x: Variant): return int(x.i))
	attendus.sort()
	check(liste == attendus, "Récap %s : %s, attendu %s" % [ou, str(liste), str(attendus)])
	var autres := 0
	for k in 2:
		var points := ecran.evenements.find_child("MatchBetweenEventPoints%d" % k, true, false) as Label
		if points != null and not points.is_queued_for_deletion(): autres += points.text.count("′")
	var buts: int = reperes.filter(func(x: Variant): return int(x.i) < l and str(x.kind) == "goal").size()
	check(autres >= buts, "Récap %s : %d buts montrés, %d minutes écrites" % [ou, buts, autres])
	var score_recap := ecran.evenements.find_child("MatchBetweenEventScore", true, false) as Label
	check(montres.is_empty() or (score_recap != null and score_recap.text == "%d : %d" % attendu), "Récap %s : score %s, attendu %s" % [ou, "" if score_recap == null else score_recap.text, str(attendu)])
	var frise := indices(ecran.temps_forts, "MatchBetweenHighlight")
	check(frise == montres.slice(maxi(0, montres.size() - 4)), "Temps forts %s : %s, attendu %s" % [ou, str(frise), str(montres.slice(maxi(0, montres.size() - 4)))])
	check(ecran.domination.reperes.all(func(x: Variant): return int(x.i) < l), "Courbe %s : un fait non montré" % ou)
	# Phrase : jamais un marqueur ou un exclu que le terrain n'a pas encore montré.
	var phrase: String = ecran.etat.text
	if phrase.begins_with("Essai de ") or phrase.begins_with("Carton ") or phrase.ends_with("passe les poteaux"):
		var connu := reperes.any(func(x: Variant): return int(x.i) < l and not str(x.get("nom", "")).is_empty() and phrase.contains(str(x.nom)))
		check(connu, "Phrase %s : « %s » en avance sur le terrain" % [ou, phrase])
	check(r.montre(live()).events.size() == l, "Journal %s : %d faits, attendu %d" % [ou, r.montre(live()).events.size(), l])
	var fenetres: Dictionary = view._montre() if view.has_method("_montre") else live()
	check(int(fenetres.score[0]) == attendu[0] and int(fenetres.score[1]) == attendu[1], "Petites fenêtres %s : score %s, attendu %s" % [ou, str(fenetres.score), str(attendu)])
	# Classement en direct : les points d'un envoi du moteur au score montré.
	var lignes := {}
	for ligne: Node in ecran.find_children("MatchBetweenLiveRow*", "", true, false):
		var cellule := ligne.find_child("Points", true, false)
		if cellule != null: lignes[int(str(ligne.name).trim_prefix("MatchBetweenLiveRow"))] = int(texte_de(cellule))
	if not lignes.is_empty() and not _classements.is_empty():
		var concorde := _classements.any(func(c: Variant): return c.score == attendu and lignes.keys().all(func(k: Variant): return c.points.get(k) == lignes[k]))
		check(concorde, "Classement %s : %s ne correspond à aucun classement au score %s" % [ou, str(lignes), texte_score])

## Un essai ou des points que le moteur a joués et que le terrain n'a pas montrés (indice), -1 sinon.
func en_avance() -> int:
	var l := limite()
	for x: Variant in live().direct.get("reperes", []):
		if int(x.i) >= l and str(x.kind) != "card": return int(x.i)
	return -1

func espace() -> void:
	var avant := bool(live().get("paused", false))
	root.gui_release_focus()
	for appui in [true, false]:
		var touche := InputEventKey.new()
		touche.keycode = KEY_SPACE
		touche.physical_keycode = KEY_SPACE
		touche.pressed = appui
		root.push_input(touche)
	var fin := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < fin and (app.waiting or bool(live().get("paused", false)) == avant): await process_frame
	await settle(3)
	_figer()
	check(bool(live().get("paused", false)) != avant, "La touche Espace %s le match" % ("relance" if avant else "arrête"))

## Vraie touche Espace, sans attendre de changement du moteur.
func touche_espace() -> void:
	root.gui_release_focus()
	for appui in [true, false]:
		var touche := InputEventKey.new()
		touche.keycode = KEY_SPACE
		touche.physical_keycode = KEY_SPACE
		touche.pressed = appui
		root.push_input(touche)
	await settle(2)
	await wait_command()
	await settle(3)
	_figer()

## Vrai clic de souris au centre d'un bouton visible et actif.
func clic(bouton: Control, nom: String) -> void:
	var actif: bool = bouton != null and bouton.is_visible_in_tree() and not (bouton is BaseButton and (bouton as BaseButton).disabled)
	check(actif, "%s : visible et cliquable" % nom)
	if not actif: return
	var centre := bouton.get_global_rect().get_center()
	var survol := InputEventMouseMotion.new()
	survol.position = centre
	survol.global_position = centre
	root.push_input(survol)
	await process_frame
	for appui in [true, false]:
		var souris := InputEventMouseButton.new()
		souris.button_index = MOUSE_BUTTON_LEFT
		souris.position = centre
		souris.global_position = centre
		souris.pressed = appui
		root.push_input(souris)
		await process_frame
	await wait_command()
	await settle(3)
	_figer()

## Arrêt-décision attendu, moteur arrêté par la régie pendant que le terrain va au fait : pour le manager le match joue.
## Sa pause (vraie touche Espace) fige le terrain sans relancer le moteur ; sa reprise (vrai clic) relance l'image seule.
func pause_d_office() -> void:
	_office_essais += 1
	var fin := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < fin and (app.waiting or not bool(live().get("paused", false))): await process_frame
	await settle(3)
	_figer()
	var r := regie()
	var view := surface()
	if r == null or r._arret_attendu.is_empty() or not r.between.terrain.en_retard(): return
	_office_vu = true
	var ou := "arrêt %s attendu" % str(r._arret_attendu.get("cle", ""))
	check(bool(live().get("paused", false)) and not r.between.terrain.gel, "%s : moteur arrêté par la régie, l'image joue" % ou)
	check(view.play.text.begins_with("Pause"), "%s : le bouton dit Pause tant que l'image joue (%s)" % [ou, view.play.text])
	await touche_espace()
	check(bool(live().get("paused", false)), "%s : Espace ne relance pas le moteur" % ou)
	check(r.between.terrain.gel, "%s : Espace fige le terrain" % ou)
	check(view.play.text.begins_with("Reprendre"), "%s : le bouton dit Reprendre en pause (%s)" % [ou, view.play.text])
	for k in 20: await process_frame
	check(r.arret.is_empty() and r.between.terrain.gel, "%s : en pause, rien n'avance ni ne s'ouvre" % ou)
	await clic(view.play, "Bouton Reprendre")
	check(not r.between.terrain.gel and view.play.text.begins_with("Pause"), "%s : la reprise relance l'image (%s)" % [ou, view.play.text])
	check(bool(live().get("paused", false)) and not r._arret_attendu.is_empty(), "%s : le moteur attend toujours l'arrivée du terrain au fait" % ou)

## Arrêt-décision ouvert à la mi-temps alors que le terrain a encore des faits à jouer : le panneau se ferme d'un vrai
## clic, le terrain finit de jouer et la causerie de mi-temps s'ouvre (jamais de blocage).
func arret_de_mi_temps() -> void:
	var r := regie()
	_arret_mi_temps = true
	var ou := "arrêt %s à la mi-temps" % str(r.arret.get("cle", ""))
	check(r.between.terrain.en_retard(), "%s : des faits restent à jouer après lui" % ou)
	var bouton: Button = r.between.arret_reprendre
	# Choix du remplaçant à faire : l'option du staff, d'un vrai clic.
	if r.between._choix_en_attente() and r.between.arret_options.get_child_count() > 0:
		await clic(r.between.arret_options.get_child(0), "Option du staff")
	await clic(bouton, "Reprendre le match")
	check(r.arret.is_empty(), "%s : « Reprendre le match » ferme le panneau" % ou)
	check(not r.between.terrain.gel, "%s : le terrain repart" % ou)
	# Le terrain joue seul (comme dans le jeu) jusqu'au bout de la période.
	r.between.terrain.set_process(true)
	# Match en 2D (3D coupée) : la causerie prend l'écran dès le dernier fait, sans sortie des joueurs. L'état du terrain
	# est aussi relevé à l'instant où il quitte l'écran.
	var terrain_2d: Node = r.between.terrain
	var au_depart := {"a_jour": false}
	terrain_2d.tree_exiting.connect(func(): au_depart.a_jour = not terrain_2d.en_retard(), CONNECT_ONE_SHOT)
	var fin := Time.get_ticks_msec() + 60000
	var a_jour := false
	while Time.get_ticks_msec() < fin and surface() != null and regie().retient(live()):
		if not regie().between.terrain.en_retard(): a_jour = true
		await process_frame
	check(a_jour or bool(au_depart.a_jour) or (surface() != null and not regie().between.terrain.en_retard()), "%s : le terrain joue tous ses faits" % ou)
	# La causerie de mi-temps prend l'écran (la vue du direct s'en va) ou n'est plus retenue par le terrain.
	check(surface() == null or not regie().retient(live()), "%s : la causerie n'est plus retenue" % ou)
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	check(scene is Dictionary and not scene.is_empty(), "%s : la causerie de mi-temps attend le manager" % ou)

## Arrêt-décision sur la toute dernière action de la période : le terrain n'a plus rien à jouer après lui. Le panneau reste
## seul à l'écran (la causerie de mi-temps ne le recouvre pas), puis « Reprendre le match » le ferme et la causerie s'ouvre.
func arret_sur_derniere_action() -> void:
	var r := regie()
	_arret_mi_temps = true
	var cle := str(r.arret.get("cle", ""))
	var ou := "arrêt %s sur la dernière action" % cle
	# Plus aucun fait après lui : le terrain est à jour, comme si l'arrêt tombait sur le dernier fait de la période.
	r.between.terrain.repartir()
	check(not r.between.terrain.en_retard(), "%s : plus rien à jouer après lui" % ou)
	app.contextual_director.sync()
	for k in 30: await process_frame
	check(surface() != null and regie() == r, "%s : la vue du direct reste à l'écran" % ou)
	if surface() == null or regie() != r:
		check(false, "%s : la causerie a recouvert la décision" % ou)
		return
	check(not r.arret.is_empty() and r.between.arret.visible, "%s : la décision reste visible, avant la causerie" % ou)
	check(r.retient(live()), "%s : la causerie attend la décision" % ou)
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	check(scene is Dictionary and not scene.is_empty(), "%s : la causerie attend toujours le manager" % ou)
	if r.between._choix_en_attente() and r.between.arret_options.get_child_count() > 0:
		await clic(r.between.arret_options.get_child(0), "Option du staff")
	if not r.arret.is_empty(): await clic(r.between.arret_reprendre, "Reprendre le match")
	for k in 60: await process_frame
	check(surface() == null, "%s : la causerie prend l'écran une fois la décision réglée" % ou)
	check(_arrets_vus_une_fois(cle), "%s : la décision n'est ni perdue ni doublée" % ou)

func _arrets_vus_une_fois(cle: String) -> bool:
	var vus: Variant = app.management_ui.get("match_temps_forts_arrets")
	if not vus is Array: return false
	var n := 0
	for v: Variant in vus:
		if str(v).ends_with("|" + cle) or str(v) == cle: n += 1
	return n == 1

func capture(nom: String) -> void:
	if captures.is_empty(): return
	await settle(40)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures.path_join(nom + ".png"))

## Le terrain joue sa file, un fait par pas (un pas court sur deux : fait en cours d'animation).
func derouler() -> void:
	var pas := 0
	while regie() != null and regie().etat == Regie.INTER and regie().between.terrain.en_retard() and pas < 300:
		pas += 1
		var ecran: Control = regie().between
		var arret_attendu: bool = not regie()._arret_attendu.is_empty()
		if arret_attendu and not _office_vu and _office_essais < 3 and not live().get("atBreak", false) and not live().get("finished", false):
			await pause_d_office()
			continue
		var i := -1 if arret_attendu else en_avance()
		if i >= 0:
			var essai: bool = str(live().events[i].get("type", "")) == "try"
			if essai: _essais_attendus += 1
			else: _points_attendus += 1
			if not captures.is_empty() and essai and _capture_i < 0:
				_capture_i = i
				await capture("synchro-1-avant-essai-2560")
			# Vraie pause pendant qu'un fait attend : l'écran se fige sans rien annoncer ; Espace relance.
			if _pauses < 2:
				_pauses += 1
				await espace()
				var avant := limite()
				var score: String = surface().score.text
				for k in 20: await process_frame
				check(ecran.terrain.gel and limite() == avant and surface().score.text == score, "En pause, le terrain et le score restent figés")
				verifier("en pause")
				if _pauses == 1:
					surface().ouvrir_fiche_club(0)
					await settle(3)
					var valeur: Variant = surface().find_child("MatchFenetreClubScoreValeur", true, false)
					var attendu := score_au(live().events, limite())
					check(valeur != null and valeur.text == "%d – %d" % attendu, "Fiche du club en pause : %s, attendu %s" % [valeur.text if valeur != null else "absente", str(attendu)])
					load("res://ui/petite_fenetre.gd").fermer_derniere(self)
					await settle(3)
				await espace()
		if ecran.terrain.gel:
			await process_frame
			if ecran.terrain.gel and not regie().arret.is_empty(): break
			continue
		if pas % 2 == 0:
			ecran.terrain.avancer(0.02)
			await process_frame
			verifier("fait en cours")
		ecran.terrain.avancer(30.0)
		await process_frame
		verifier("fait joué")
		if _capture_i >= 0 and not _capture_faite and limite() > _capture_i:
			_capture_faite = true
			await capture("synchro-2-apres-essai-2560")

## Causerie en cours (avant-match, mi-temps) : passée.
func causerie() -> bool:
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if not scene is Dictionary or scene.is_empty() or app.waiting: return false
	await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
	return true

func attendre_direct() -> bool:
	var fin := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < fin:
		if regie() != null and regie().etat == Regie.INTER: return true
		if surface() == null: await causerie()
		await process_frame
		_figer()
	return false

func run() -> void:
	root.size = Vector2i(2560, 1440) if not captures.is_empty() else Vector2i(1920, 1080)
	root.content_scale_size = root.size
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_MATCH_SYNCHRO_ARTIFACTS").path_join("monde.json"))})
	await command("begin_match")
	if not await attendre_direct():
		check(false, "Le direct en temps forts s'ouvre")
		finir()
		return
	if mode == "mi-temps" or mode == "derniere-action":
		await run_mi_temps()
		return
	var depart := Time.get_ticks_msec()
	var mi_temps := false
	var minutes := 0
	while minutes < 90 and Time.get_ticks_msec() - depart < 150000 and not live().is_empty() and not live().get("finished", false):
		if mi_temps and _essais_attendus >= 2 and _points_attendus >= 1: break
		if await causerie(): continue
		if not await attendre_direct(): break
		if live().get("paused", false) or live().get("atBreak", false): await command("pause", {"paused": false})
		if await causerie(): continue
		if not await attendre_direct(): break
		await command("tick", {"minute": true, "temps_forts": "aucun"})
		minutes += 1
		noter_classement()
		if live().get("atBreak", false) and not mi_temps:
			mi_temps = true
			# Mi-temps annoncée par le moteur : ni bandeau ni causerie tant que le terrain n'y est pas.
			if regie() != null and regie().between.terrain.en_retard():
				check(surface().clock.text != "MI-TEMPS", "Mi-temps non annoncée avant la fin des faits à jouer")
				check(regie().retient(live()), "La causerie de mi-temps attend le terrain")
			await derouler()
			var fin_sortie := Time.get_ticks_msec() + 60000
			while Time.get_ticks_msec() < fin_sortie and surface() != null and regie().etat != Regie.INTER: await process_frame
		else:
			verifier("minute reçue")
			await derouler()
		# Arrêt-décision : ouvert seulement quand le terrain est au fait ; le match repart.
		if regie() != null and not regie().arret.is_empty():
			_arrets += 1
			var cle := str(regie().arret.get("cle", ""))
			check(int(cle.get_slice("-", cle.get_slice_count("-") - 1)) < limite(), "Arrêt-décision ouvert avant son fait (%s)" % cle)
			await command("pause", {"paused": false})
			await derouler()
	print("MATCH_SYNCHRO_PARCOURS minutes=%d essais_attendus=%d points_attendus=%d pauses=%d mi_temps=%s arrets=%d duree=%d" % [minutes, _essais_attendus, _points_attendus, _pauses, str(mi_temps), _arrets, (Time.get_ticks_msec() - depart) / 1000])
	check(_essais_attendus >= 1, "Au moins un essai attendu par le terrain")
	check(_pauses == 2, "Deux vraies pauses pendant qu'un fait attendait (%d)" % _pauses)
	check(_office_vu, "Un arrêt-décision attendu pendant que le terrain allait au fait")
	# Fin confiée à l'adjoint : le terrain part de la dernière image, rien ne reste en arrière.
	for k in 6:
		if not await causerie(): break
	if await attendre_direct() and not live().get("finished", false):
		await command("delegate")
		var fin := Time.get_ticks_msec() + 60000
		while Time.get_ticks_msec() < fin and surface() != null and not live().is_empty() and not surface().finish.visible: await process_frame
		check(live().get("finished", false), "La fin confiée à l'adjoint termine le match")
		if surface() != null and live().get("finished", false):
			var score: Array = live().score
			check(not regie().between.terrain.en_retard(), "Fin confiée : le terrain n'a rien à rejouer")
			check(surface().score.text == "%d — %d" % [int(score[0]), int(score[1])], "Fin confiée : score final au bandeau (%s)" % surface().score.text)
			check(surface().clock.text == "TERMINÉ" and surface().finish.visible, "Fin confiée : TERMINÉ et validation (%s)" % surface().clock.text)
	finir()

## Première période jouée minute par minute jusqu'à l'arrêt-décision de la mi-temps.
func run_mi_temps() -> void:
	_pauses = 2
	var depart := Time.get_ticks_msec()
	var minutes := 0
	while minutes < 60 and Time.get_ticks_msec() - depart < 200000 and not live().is_empty() and not live().get("finished", false):
		if await causerie(): continue
		if not await attendre_direct(): break
		if live().get("paused", false) and regie().arret.is_empty(): await command("pause", {"paused": false})
		await command("tick", {"minute": true, "temps_forts": "aucun"})
		minutes += 1
		await derouler()
		if not regie().arret.is_empty():
			if live().get("atBreak", false):
				if mode == "derniere-action": await arret_sur_derniere_action()
				else: await arret_de_mi_temps()
				break
			await command("pause", {"paused": false})
			await derouler()
		if live().get("atBreak", false): break
	print("MATCH_SYNCHRO_MI_TEMPS minutes=%d arret=%s office=%s duree=%d" % [minutes, str(_arret_mi_temps), str(_office_vu), (Time.get_ticks_msec() - depart) / 1000])
	check(_arret_mi_temps, "Un arrêt-décision ouvert à la mi-temps" + ("" if mode == "derniere-action" else " avec des faits à jouer après lui"))
	finir()

func finir() -> void:
	print("MATCH_SYNCHRO %d controles, %d echec" % [checks, failures.size()])
	for f in failures: print("  - ", f)
	if is_instance_valid(app):
		app.closing = true
		app.bridge.stop()
	for i in 10: await process_frame
	quit(0 if failures.is_empty() else 1)
