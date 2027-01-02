extends SceneTree
## Robot « nouveau joueur » : joue la première heure dans le vrai jeu avec de vrais clics souris, photographie chaque état
## et note boutons, textes, blocages et attentes. Outil de capture seulement (branche -cap).
const Action = preload("res://ui/action_obligatoire.gd")
const Courrier = preload("res://ui/regle_courrier.gd")
var app: Control
var out := ""
var profil := "pauvre"
var steps: Array = []
var clicks := 0
var wait_ms := 0
var total_wait := 0
var seen := {}
var clicked_here := {}
var last_shot_sig := ""
var t0 := 0
var lines_typed := 0
var start_day := ""
var club_done := false
var typed := false
var tours_match := 0
var match_started := false
var match_over_seen := false
var ordinaire := 0
var visited_mail := {}
var tour_routes := []
var max_steps := 420

func _initialize() -> void: call_deferred("run")

func frames(n: int) -> void:
	for i in n: await process_frame

func pause(s: float) -> void:
	await create_timer(s).timeout

func busy() -> bool:
	return app.waiting or (app.model.is_empty())

func idle(limit := 600.0) -> void:
	var a := Time.get_ticks_msec()
	await frames(3)
	while busy() and Time.get_ticks_msec() - a < limit * 1000.0: await process_frame
	var spent := Time.get_ticks_msec() - a
	wait_ms += spent
	total_wait += spent
	await pause(1.4)
	while busy() and Time.get_ticks_msec() - a < limit * 1000.0: await process_frame

func label_of(c: Node) -> String:
	var parts: Array[String] = []
	if c is Button and not (c as Button).text.is_empty(): parts.append((c as Button).text)
	for l: Node in c.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree() and not (l as Label).text.is_empty(): parts.append((l as Label).text)
	if parts.is_empty() and c is Control and not (c as Control).accessibility_name.is_empty(): parts.append((c as Control).accessibility_name)
	return " | ".join(parts).replace("\n", " ").left(140)

func subwindow() -> Window:
	var ws := root.find_children("*", "Window", true, false).filter(func(w: Node) -> bool: return (w as Window).visible and not w is PopupMenu)
	return ws.back() if not ws.is_empty() else null

func hovered_at(vp: Viewport, pos: Vector2) -> Control:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	vp.push_input(ev, true)
	return vp.gui_get_hovered_control()

func hittable(c: Control) -> bool:
	var vp := c.get_viewport()
	var r := c.get_global_rect()
	var view := vp.get_visible_rect()
	var i := view.intersection(r)
	if i.size.x < 8 or i.size.y < 8: return false
	var h := hovered_at(vp, i.get_center())
	return h != null and (h == c or c.is_ancestor_of(h))

func clickables() -> Array:
	var host: Node = subwindow()
	if host == null: host = root
	var res: Array = []
	for n: Node in host.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree(): continue
		var ok := false
		if c is BaseButton: ok = not (c as BaseButton).disabled
		elif c.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND and c.mouse_filter == Control.MOUSE_FILTER_STOP: ok = c.get_signal_connection_list("gui_input").size() > 0 or c.has_method("_gui_input")
		if ok and hittable(c): res.append(c)
	return res

func texts() -> Array:
	var host: Node = subwindow()
	if host == null: host = root
	var res: Array = []
	var cache := {}
	for n: Node in host.find_children("*", "Control", true, false):
		if not (n is Label or n is RichTextLabel or n is Button or n is LineEdit): continue
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.05: continue
		var s := ""
		if c is Label: s = (c as Label).text
		elif c is RichTextLabel: s = (c as RichTextLabel).get_parsed_text()
		elif c is Button: s = (c as Button).text
		elif c is LineEdit: s = (c as LineEdit).text if not (c as LineEdit).text.is_empty() else (c as LineEdit).placeholder_text
		s = s.strip_edges()
		if s.is_empty(): continue
		var view := c.get_viewport().get_visible_rect()
		var i := view.intersection(c.get_global_rect())
		if i.size.x < 4 or i.size.y < 4: continue
		var p: Node = c.get_parent()
		var clipped := false
		while p != null and p is Control:
			if ((p as Control).clip_contents or p is ScrollContainer) and not (p as Control).get_global_rect().intersects(i): clipped = true
			p = p.get_parent()
		if clipped: continue
		var h := hovered_at(c.get_viewport(), i.get_center())
		if h != null and not (h == c or h.is_ancestor_of(c) or c.is_ancestor_of(h)):
			var grand := h.size.x * h.size.y > view.size.x * view.size.y * 0.45
			if grand or not (h.get_parent().is_ancestor_of(c) or h.get_parent().get_parent().is_ancestor_of(c)): continue
		res.append(s.replace("\n", " "))
	return res

func words(list: Array) -> int:
	var n := 0
	for s: String in list:
		for w: String in s.split(" ", false):
			if w.length() > 1 or w.to_lower() in ["a", "à", "y"] : n += 1
	return n

func blockers() -> Dictionary:
	if app.model.is_empty() or not app._has_career(): return {}
	var a: Array = Action.en_attente(app.model).map(func(x: Dictionary) -> String: return "%s:%s" % [x.get("type"), x.get("id")])
	return {"nonLus": Courrier.compte(app), "actions": a, "bouton": load("res://main_navigation.gd").primary_text(app)}

func day() -> String:
	return str(app.model.get("meta", {}).get("calendarToday", "")) if not app.model.is_empty() else ""

func shot(tag: String, force := false) -> void:
	var t := texts()
	var sig := str(app.route) + "|" + tag.get_slice(" ", 0) + "|" + "|".join(t)
	if sig == last_shot_sig and not force: return
	last_shot_sig = sig
	await RenderingServer.frame_post_draw
	var name := "%03d" % (steps.size() + 1)
	root.get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), 0.82)
	var btns: Array = clickables().map(func(c: Control) -> String: return "%s = %s" % [c.name, label_of(c)])
	var rec := {"n": steps.size() + 1, "img": name + ".jpg", "tag": tag, "route": str(app.route), "date": day(), "clics": clicks, "attente_ms": wait_ms,
		"t_ms": Time.get_ticks_msec() - t0, "mots": words(t), "blocage": blockers(), "textes": t, "boutons": btns,
		"erreur": "" if app.bridge.last_response_ok else str(app.last_error)}
	steps.append(rec)
	wait_ms = 0
	var f := FileAccess.open(out.path_join("etapes.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(steps, " "))
	f.close()
	print("HEURE %s %s route=%s date=%s clics=%d att=%d mots=%d bloc=%s err=%s" % [name, tag, app.route, day(), clicks, rec.attente_ms, rec.mots, JSON.stringify(rec.blocage), rec.erreur])
	print("HEURE-B %s %s" % [name, " ;; ".join(btns.slice(0, 60))])

func click(c: Control, why := "") -> void:
	var vp := c.get_viewport()
	var i := vp.get_visible_rect().intersection(c.get_global_rect())
	var pos := i.get_center()
	print("HEURE-CLIC %s [%s] %s" % [why, c.name, label_of(c)])
	hovered_at(vp, pos)
	await frames(2)
	for down in [true, false]:
		if not is_instance_valid(vp): break
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = pos
		ev.global_position = pos
		vp.push_input(ev, true)
		await frames(2)
	clicks += 1
	await idle()

func key(code: Key, unicode := 0) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.unicode = unicode
		ev.pressed = down
		root.push_input(ev, true)
		await frames(1)

func find(list: Array, name_re: String, text_re := "") -> Control:
	var rn := RegEx.create_from_string(name_re) if not name_re.is_empty() else null
	var rt := RegEx.create_from_string(text_re) if not text_re.is_empty() else null
	for c: Control in list:
		if rn != null and rn.search(str(c.name)) == null: continue
		if rt != null and rt.search(label_of(c).to_lower()) == null: continue
		return c
	return null

func node(nom: String) -> Control:
	var n := root.find_child(nom, true, false) as Control
	return n if n != null and n.is_visible_in_tree() else null

func scroll_down_shots(tag: String) -> void:
	for s: Node in root.find_children("*", "ScrollContainer", true, false):
		var sc := s as ScrollContainer
		if not sc.is_visible_in_tree() or sc.size.y < 300 or sc.size.x < 400: continue
		var bar := sc.get_v_scroll_bar()
		if bar.max_value - bar.page < 40: continue
		sc.scroll_vertical = int(bar.max_value)
		await pause(0.6)
		await shot(tag + " (bas de page, après défilement)")
		sc.scroll_vertical = 0
		await frames(3)
		return

# ------------------------------------------------------------------ phases

func ouverture() -> void:
	var seen_cards := {}
	var a := Time.get_ticks_msec()
	while Time.get_ticks_msec() - a < 90000:
		var intro: Node = null
		for ch: Node in app.get_children():
			if ch is CanvasLayer and ch.get_script() != null and str(ch.get_script().resource_path).ends_with("intro_sequence.gd"): intro = ch
		if intro == null or intro.is_queued_for_deletion(): break
		var id: String = intro.current_id()
		if not seen_cards.has(id):
			await pause(2.6 if id != "titre" else 3.5)
			if not is_instance_valid(intro): break
			if intro.current_id() == id:
				seen_cards[id] = true
				await shot("lancement-" + id, true)
				print("HEURE-INTRO carte %s à %d ms, moteur prêt=%s" % [id, Time.get_ticks_msec() - t0, intro.engine_ready])
		elif id == "titre" and intro.engine_ready:
			var ev := InputEventKey.new()
			ev.keycode = KEY_SPACE
			ev.pressed = true
			root.push_input(ev, true)
			clicks += 1
			await pause(1.5)
		await process_frame
	await idle()

func creation_step(list: Array) -> bool:
	if node("CreationIdentityNext") == null and node("CreationPortes") == null: return false
	var E = load("res://ui/immersive08/creation_identite.gd")
	var page: String = E.page(app)
	await shot("creation-" + page)
	var first := node("CreationIdentityFirst")
	if page == "identite" and not typed:
		typed = true
		var e: Dictionary = E.etat(app)
		var champs: Array = root.find_children("*", "LineEdit", true, false).filter(func(x: Node) -> bool: return (x as LineEdit).is_visible_in_tree())
		var valeurs := ["Camille", "Arrabet"]
		for k in mini(champs.size(), 2):
			await click(champs[k], "champ")
			for ch in valeurs[k]: await key(KEY_NONE, ch.unicode_at(0))
			await idle()
		await shot("creation-identite-remplie")
		return true
	var next := find(list, "^CreationIdentityNext$")
	if next != null:
		await click(next, "suivant " + page)
		return true
	var choix := find(list, "", "^(homme|femme)$") if page == "identite" else null
	if page == "identite": choix = find(list, "", "femme")
	if page == "visage": choix = find(list, "^CreationFace_")
	if page == "parcours": choix = find(list, "^CreationPast_")
	if choix != null and not clicked_here.has(page):
		clicked_here[page] = true
		await click(choix, "choix " + page)
		await shot("creation-%s-choisi" % page)
		return true
	print("HEURE-BLOQUE création page " + page)
	return false

func club_step(list: Array) -> bool:
	if node("CreationNext") == null: return false
	if not club_done:
		club_done = true
		await shot("choix-club-ouverture")
		var cat: Array = app.pack_manager.creation_catalogue().filter(func(c: Dictionary) -> bool: return c.get("playable", true))
		var want := "nationale" if profil == "pauvre" else "elite"
		var pool: Array = cat.filter(func(c: Dictionary) -> bool: return c.division == want)
		var score := func(c: Dictionary) -> float: return float(c.get("cashMillions", 0))
		pool.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return score.call(x) < score.call(y))
		var pick: Dictionary = pool[0] if profil == "pauvre" else pool[-1]
		print("HEURE-CLUB champs=%s choisi=%s" % [str(pick.keys()), JSON.stringify(pick).left(900)])
		var tab := find(list, "^CreationDivision_%s$" % want)
		if tab != null:
			await click(tab, "division")
			await shot("choix-club-division")
		var l := clickables()
		var nom: String = str(pick.get("name", ""))
		var card: Control = null
		for c: Control in l:
			if str(c.name).begins_with("CreationDivision") or str(c.name) == "CreationNext": continue
			if label_of(c).to_lower().contains(nom.to_lower()): card = c; break
		if card == null:
			print("HEURE-NOTE carte du club non trouvée au clic : " + nom)
			load("res://ui/entry_screens.gd")._select_club(app, int(pick.id), true)
			clicks += 1
			await idle()
		else: await click(card, "club")
		await shot("choix-club-choisi")
		await scroll_down_shots("choix-club")
		return true
	var go := find(list, "^CreationNext$")
	if go != null:
		await click(go, "continuer avec le club")
		return true
	return false

const PASSER := "accueil|retour|fermer|annuler|quitter|réglages|paramètres|sauvegard|importer|recommencer|repartir|supprimer|plus tard|masquer|revoir|personnalis|crédits"

func route_rail(nom: String, list: Array) -> Control:
	for c: Control in list:
		if label_of(c).to_lower().begins_with(nom.to_lower()) and c.get_global_rect().position.x < 300: return c
	return null

func decide(list: Array) -> Control:
	# Gabi parle : un nouveau joueur suit ses bulles (« Suivant », « Terminer »…), jamais ses options.
	var bulle := find(list, "", "^(terminer|suivant|continuer|compris|c.est parti|j.ai compris)$")
	if bulle != null and str(bulle.name).begins_with("Guide"): return bulle
	list = list.filter(func(c: Control) -> bool: return not str(c.name).begins_with("Guide"))
	var content: Array = list.filter(func(c: Control) -> bool:
		var s := label_of(c)
		if str(c.name).begins_with("Immersive") or c.get_global_rect().position.x < 240 and subwindow() == null: return false
		return RegEx.create_from_string(PASSER).search(s.to_lower()) == null)
	for re in ["^GabiVestiaire_", "^AccueilGabiCommencer", "^InboxOpenSceneInvitation", "^InboxOpenPressInvitation", "^ConversationContinue", "^ConversationFermer", "^TalkContinue", "^ConversationChoice_", "^TalkChoice_", "^DilemmeChoix|^Dilemma", "Choix|Choice|Reply|Reponse|Réponse|Answer|Option[_0-9]"]:
		var c := find(list, re)
		if c != null: return c
	var t := find(content, "", "^(répondre|confirmer|valider|continuer|c.est parti|compris|ok|allons-y|commencer|démarrer|suivant|terminer|signer|accepter|lancer|tenir la conférence|ouvrir la conférence|à la salle de presse)")
	return t

func sig_now() -> String:
	return str(app.route) + day() + str(app.model.get("meta", {}).get("revision", "")) + str(blockers()) + "|".join(texts())

func run() -> void:
	t0 = Time.get_ticks_msec()
	out = OS.get_environment("CD_HEURE_OUTPUT")
	profil = OS.get_environment("CD_HEURE_CLUB")
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await frames(5)
	await ouverture()
	var stuck := 0
	var last := ""
	var tried := {}
	var tour_done := false
	var continues := 0
	var prepared := false
	var amical_vu := false
	var kick := false
	var apres := 0
	var limit_ms := 45 * 60000
	while steps.size() < max_steps and Time.get_ticks_msec() - t0 < limit_ms:
		await idle()
		var list := clickables()
		if node("AccueilGabiCommencer") != null:
			await shot("accueil-gabi")
			await scroll_down_shots("accueil-gabi")
			await click(find(clickables(), "^AccueilGabiCommencer"), "accueil gabi")
			continue
		var guide := find(list, "^Guide", "^(terminer|suivant|continuer|compris)$")
		if guide != null:
			await shot("gabi-bulle")
			await click(guide, "bulle de Gabi")
			continue
		var nouvelle := find(list, "^EntryNewCareer$")
		if nouvelle != null and str(app.route) == "Accueil":
			await shot("menu-principal")
			await click(nouvelle, "nouvelle carrière")
			continue
		if await creation_step(list): continue
		if str(app.route) == "Création" and await club_step(list): continue
		if str(app.route) == "Création":
			await shot("options-carriere")
			await scroll_down_shots("options-carriere")
			var go := find(clickables(), "^CreationStart$|^CreationNext$")
			if go == null: go = find(clickables(), "", "prendre les rênes|commencer|lancer|débuter|signer")
			if go != null:
				await click(go, "lancer la carrière")
				await shot("apres-lancement")
				continue
		var live: Dictionary = app._live() if app._has_career() else {}
		if not live.is_empty():
			match_started = true
			tours_match += 1
			var fini: bool = live.get("finished", false)
			await shot("match-%s min=%s" % ["fini" if fini else "direct", str(live.get("minute", live.get("clock", "?")))])
			if tours_match == 1:
				for k in 4:
					await pause(25.0)
					await shot("match-direct-apres-%ds" % ((k + 1) * 25), true)
				await key(KEY_ESCAPE)
				await pause(1.5)
				await shot("match-menu-pause", true)
				await key(KEY_ESCAPE)
				await pause(1.0)
				continue
			var l := clickables()
			var b := decide(l)
			if b == null: b = find(l, "", "confier la fin|simuler|fin du match|après-match|reprendre|continuer|terminer|coup d.envoi|à la mi-temps|seconde")
			if b == null and tours_match > 3:
				await key(KEY_ESCAPE)
				await pause(1.0)
				b = find(clickables(), "", "confier")
				if b == null: await key(KEY_ESCAPE)
			if b == null and fini: b = find(l, "^ImmersiveContinue")
			if b != null: await click(b, "match")
			else: await pause(15.0)
			if tours_match > 120: break
			continue
		var env := find(list, "^EnveloppeOuvrir$")
		if env != null:
			await shot("enveloppe-fermee", true)
			var c := env.get_viewport().get_visible_rect().intersection(env.get_global_rect()).get_center()
			hovered_at(env.get_viewport(), c)
			for down in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = down
				ev.position = c
				ev.global_position = c
				root.push_input(ev, true)
				await frames(2)
			clicks += 1
			var a := Time.get_ticks_msec()
			for k in [2, 5, 9, 14]:
				await pause(maxf(0.0, k - (Time.get_ticks_msec() - a) / 1000.0))
				await shot("enveloppe-%ds-apres-clic" % k, true)
			print("HEURE-ENVELOPPE ouverte")
			continue
		var s := sig_now()
		stuck = stuck + 1 if s == last else 0
		last = s
		if stuck == 0: tried.clear()
		var tag := "jeu"
		var prim := find(list, "^ImmersiveContinue$")
		if str(app.route) == "Réception": tag = "courrier"
		if app._has_career() and start_day.is_empty() and prim != null: start_day = day()
		var cle := str(app.route) + day() + str(words(texts())) + str(texts().size())
		seen[cle] = int(seen.get(cle, 0)) + 1
		if int(seen[cle]) > 8:
			print("HEURE-BLOQUE boucle route=%s" % app.route)
			await shot("bloque", true)
			break
		await shot(tag)
		if tag == "courrier": await scroll_down_shots(tag)
		# Après le premier match : bilan puis deux « Continuer », fin.
		if match_started:
			apres += 1
			if apres > 14: break
		# Tour des écrans du premier jour, une fois tout le courrier lu.
		if not tour_done and app._has_career() and prim != null and Courrier.compte(app) == 0 and Action.en_attente(app.model).is_empty() and subwindow() == null:
			tour_done = true
			for nom in ["Bureau", "Effectif", "Calendrier", "Réception", "Club"]:
				var r := route_rail(nom, clickables())
				if r != null:
					await click(r, "rail " + nom)
					await shot("visite-" + nom)
					await scroll_down_shots("visite-" + nom)
			var bureau := route_rail("Bureau", clickables())
			if bureau != null: await click(bureau, "rail Bureau")
			continue
		var next: Variant = app.model.get("next") if app._has_career() else null
		var friendly: bool = app._has_career() and app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false) and next is Dictionary and str(next.get("competitionId", "")) == "amical"
		if str(app.route) == "Composition" and subwindow() == null and find(list, "^GabiAccueilCompris$") == null:
			if not prepared and find(list, "^LineupAutomatic$") != null:
				prepared = true
				await click(find(list, "^LineupAutomatic$"), "proposition du staff")
				await shot("composition-proposee")
				var valider := find(clickables(), "", "valider la feuille|appliquer|retenir|adopter|confirmer")
				if valider != null:
					await click(valider, "valider")
					await shot("composition-validee")
				continue
			var v := find(list, "", "valider la feuille|appliquer|retenir|adopter")
			if v != null and not tried.has("valider"):
				tried["valider"] = true
				await click(v, "valider")
				await shot("composition-validee")
				continue
		if friendly and amical_vu == false:
			amical_vu = true
			print("HEURE-AMICAL jour %s après %d jours, %d clics" % [day(), continues, clicks])
		var b: Control = null
		if friendly and prepared:
			b = find(list, "", "coup d.envoi|jouer le match|^jouer|disputer|entrer sur le terrain|vivre le match|aller au match|au vestiaire|sur le terrain")
		if b == null: b = decide(list)
		# Un nouveau joueur suit le gros bouton tant qu'il fait avancer.
		if prim != null and (b == null or stuck == 0 and subwindow() == null and not (friendly and prepared) and RegEx.create_from_string("^(Conversation|Talk|Gabi|Inbox|Press|Board|Medical|Dilemme)").search(str(b.name)) == null): b = prim
		if stuck >= 1 or (b != null and tried.has(str(b.name) + label_of(b)) and stuck > 0):
			b = null
			var d := decide(list)
			if d != null and not tried.has(str(d.name) + label_of(d)): b = d
			if b == null:
				var contenu: Array = list.filter(func(c: Control) -> bool: return not str(c.name).begins_with("Immersive") and (subwindow() != null or c.get_global_rect().position.x > 300 and c.get_global_rect().position.y > 110) and not tried.has(str(c.name) + label_of(c)) and not str(c.name).begins_with("Guide") and RegEx.create_from_string(PASSER).search(label_of(c).to_lower()) == null)
				if stuck >= 2 and not contenu.is_empty(): b = contenu[-1]
			if b == null: b = prim
		if b == null and stuck >= 3: b = find(list, "", "fermer|retour|plus tard")
		if b == null:
			var autres: Array = list.filter(func(c: Control) -> bool: return not str(c.name).begins_with("Guide") and RegEx.create_from_string(PASSER).search(label_of(c).to_lower()) == null)
			if not autres.is_empty(): b = autres[-1]
		if b == null: b = find(list, "", "fermer|retour|plus tard")
		if b == null and stuck < 4:
			await pause(6.0)
			continue
		if b == null or stuck > 9:
			print("HEURE-BLOQUE arrêt stuck=%d route=%s" % [stuck, app.route])
			await shot("bloque", true)
			break
		tried[str(b.name) + label_of(b)] = true
		var avant := day()
		await click(b, "suivant")
		if day() != avant and not avant.is_empty(): continues += 1
		if continues > 45 and not match_started: break
	await shot("fin", true)
	print("HEURE-FIN profil=%s images=%d clics=%d attente_totale_ms=%d duree_ms=%d jours=%d match=%s depart=%s fin=%s" % [profil, steps.size(), clicks, total_wait, Time.get_ticks_msec() - t0, continues, match_started, start_day, day()])
	app.bridge.stop()
	quit(0)
