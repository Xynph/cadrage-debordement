extends SceneTree
## Recette du match de bout en bout (15/12/2026) : vrai jeu, vrai moteur. Variables : CD_RECETTE_MONDE (export de carrière
## arrêtée le jour du match), CD_RECETTE_TAILLE (« 1280x720 » ou « 1920x1080 »), CD_RECETTE_MODE (« direct », « delegue »,
## « simule »), CD_RECETTE_OUT (dossier du rapport et des captures).
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var taille := Vector2i(1280, 720)
var sortie := OS.get_environment("CD_RECETTE_OUT")
var mode := OS.get_environment("CD_RECETTE_MODE")
var rapport: Array[String] = []
var vus := {}

func _initialize() -> void:
	create_timer(float(OS.get_environment("CD_RECETTE_LIMITE") if not OS.get_environment("CD_RECETTE_LIMITE").is_empty() else "420")).timeout.connect(func() -> void:
		note("ARRET", "minuterie écoulée, étape " + etape)
		finir(2))
	call_deferred("run")

var etape := "début"

func note(categorie: String, texte: String) -> void:
	var ligne := "[%s] %s : %s" % [categorie, etape, texte]
	if vus.has(ligne): return
	vus[ligne] = true
	rapport.append(ligne)
	print("RECETTE ", ligne)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.15).timeout
	for frame in frames: await process_frame

func attendre_commande(limite_ms := 60000) -> void:
	var fin := Time.get_ticks_msec() + limite_ms
	while app.waiting and Time.get_ticks_msec() < fin: await process_frame
	if app.waiting: note("BLOCAGE", "commande sans réponse après %d s (%s)" % [limite_ms / 1000, str(app.last_command)])
	await settle(3)

func commande(id: String, charge: Dictionary = {}) -> bool:
	var ok: bool = app._command(id, charge)
	if not ok: note("REFUS", "commande refusée par le jeu : " + id)
	await attendre_commande()
	if not app.bridge.last_response_ok: note("ERREUR", "réponse en erreur pour %s : %s" % [id, str(app.last_error)])
	return ok

func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(4)
	DirAccess.make_dir_recursive_absolute(sortie)
	root.get_texture().get_image().save_png(sortie.path_join("%dx%d-%s.png" % [taille.x, taille.y, nom]))

func ctrl_coupe(c: Control) -> bool:
	if c.size.x < 4.0: return false
	var police: Font = c.get_theme_font("font")
	if police == null: return false
	var px := c.get_theme_font_size("font_size")
	if c is Label:
		var l := c as Label
		var t := l.text.to_upper() if l.uppercase else l.text
		if t.strip_edges().is_empty(): return false
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF: return l.get_line_count() > l.get_visible_line_count()
		var st: StyleBox = l.get_theme_stylebox("normal")
		var marge := st.get_minimum_size().x if st != null else 0.0
		return police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > l.size.x - marge + 0.5
	if c is Button:
		var b := c as Button
		if b.text.strip_edges().is_empty() or b.autowrap_mode != TextServer.AUTOWRAP_OFF: return false
		var st2: StyleBox = b.get_theme_stylebox("normal")
		var marge2 := st2.get_minimum_size().x if st2 != null else 0.0
		return police.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > b.size.x - marge2 + 0.5
	return false

## Parcourt tout ce qui est visible : textes coupés, sous 11 px, mot interdit, boutons sans action, hors écran.
func audit(nom: String, racine: Node = null) -> void:
	etape = nom
	if racine == null: racine = root
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	var boutons: Array[String] = []
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or c.size.y < 1.0: continue
		var opaque := true
		var up: Node = c
		while up != null and up != racine:
			if up is CanvasItem and ((up as CanvasItem).modulate.a < 0.05 or (up as CanvasItem).self_modulate.a < 0.05): opaque = false; break
			up = up.get_parent()
		if not opaque: continue
		var texte := ""
		if c is Label: texte = (c as Label).text
		elif c is Button: texte = (c as Button).text
		elif c is RichTextLabel: texte = (c as RichTextLabel).get_parsed_text()
		if c is BaseButton and not (c as BaseButton).disabled and c.get_global_rect().size.x > 2: boutons.append("%s«%s»" % [c.name, texte.left(24)])
		if texte.strip_edges().is_empty(): continue
		var bas := texte.to_lower()
		if bas.contains("coup d’envoi approche") and float(live().get("minute", 0.0)) >= 1.0: note("INCOHERENT", "« Le coup d’envoi approche. » affiché en pleine partie (minute %s)" % str(live().get("minute")))
		if bas.contains("fictif") or bas.contains("fictive"): note("MOT", "« fictif » visible : %s « %s »" % [c.name, texte.left(60)])
		if bas.contains("undefined") or bas.contains("null") or bas.contains("nan") and texte.to_upper().contains("NAN") and false: note("TEXTE", "valeur brute visible : %s « %s »" % [c.name, texte.left(60)])
		if bas.contains("<null>") or bas.contains("[object") or bas.contains("{\"") or bas.contains("res://"): note("TEXTE", "valeur brute visible : %s « %s »" % [c.name, texte.left(60)])
		if not (c is Label or c is Button or c is RichTextLabel): continue
		var px := c.get_theme_font_size("font_size") * c.get_global_transform_with_canvas().get_scale().y
		if c is RichTextLabel: px = c.get_theme_font_size("normal_font_size") * c.get_global_transform_with_canvas().get_scale().y
		if px < 10.95 and not (c is RichTextLabel): note("PETIT", "%s « %s » %.1f px" % [c.name, texte.left(30), px])
		if (c is Label or c is Button) and ctrl_coupe(c): note("COUPE", "%s « %s » (%.0f px de large)" % [c.name, texte.left(40), c.size.x])
		var r := c.get_global_rect()
		var dans_defilement := false
		var anc: Node = c.get_parent()
		while anc != null and anc != racine:
			if anc is ScrollContainer or (anc is Control and (anc as Control).clip_contents): dans_defilement = true; break
			anc = anc.get_parent()
		if not dans_defilement and r.size.x > 4 and (r.position.x < -2 or r.position.y < -2 or r.end.x > ecran.size.x + 2 or r.end.y > ecran.size.y + 2) and c.is_visible_in_tree() and texte.length() > 1:
			note("HORS", "%s « %s » sort de l'écran %s" % [c.name, texte.left(30), str(r)])
		if c is Label and texte.length() > 110 and not (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF: note("PHRASE", "texte long (%d signes) %s « %s… »" % [texte.length(), c.name, texte.left(50)])
	for n: Node in racine.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.disabled or not b.is_visible_in_tree() or b is OptionButton or b is MenuButton or b is CheckBox or b is CheckButton: continue
		if b.get_signal_connection_list("pressed").is_empty() and b.get_signal_connection_list("toggled").is_empty() and b.get_global_rect().size.x > 2: note("MUET", "bouton sans action : %s" % b.name)
	print("BOUTONS ", nom, " : ", ", ".join(boutons.slice(0, 40)))
	await capture(nom.replace(" ", "-").replace("/", "-").replace("?", "x").replace("«", "").replace("»", ""))

func fenetres() -> Array:
	return app.find_children("*", "Window", true, false).filter(func(w: Window) -> bool: return w.visible)

func surface() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null

func live() -> Dictionary:
	var l: Variant = app.model.get("live")
	return l if l is Dictionary else {}

func etat_live(libelle: String) -> void:
	var l := live()
	if l.is_empty(): note("ETAT", libelle + " : aucun live"); return
	var score: Array = l.get("score", [])
	print("LIVE ", libelle, " min=", l.get("minute"), " score=", score, " pause=", l.get("paused"), " fini=", l.get("finished"), " mt=", l.get("phase", l.get("half", "")))

## Passe les causeries (comme un joueur) tant qu'il y en a ; renvoie le nombre vu.
func causeries(limite_ms := 20000) -> int:
	var vu := 0
	var fin := Time.get_ticks_msec() + limite_ms
	while Time.get_ticks_msec() < fin:
		var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if not (scene is Dictionary) or app.waiting:
			await settle(4)
			if not (app.model.get("clubLife", {}).get("matchTalks", {}).get("scene") is Dictionary) and not app.waiting: break
			continue
		vu += 1
		await audit("causerie " + str(scene.get("phase", "?")))
		await commande("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
	return vu

func run() -> void:
	var m := OS.get_environment("CD_RECETTE_TAILLE")
	if m.contains("x"): taille = Vector2i(int(m.split("x")[0]), int(m.split("x")[1]))
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	var fin := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	root.size = taille
	if mode == "reprise":
		await reprise()
		return finir(0)
	await commande("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_RECETTE_MONDE"))})
	if is_instance_valid(app.coach): app.coach.close()
	await settle(8)
	if mode == "presse":
		await presse()
		return finir(0)
	if mode == "coupure":
		await coupure()
		return
	if mode == "soiree":
		await soiree()
		return finir(0)
	# --- Avant-match
	app._navigate("Match"); await settle(12)
	await audit("avant-match")
	for route in ["Composition", "Préparation", "Plan de jeu"]:
		app._navigate(route); await settle(12)
		await audit("avant-match " + route)
	app._navigate("Match"); await settle(10)
	await commande("auto_lineup")
	# --- Coup d'envoi
	etape = "coup d'envoi"
	var ok: bool = await commande("begin_match")
	if not ok or live().is_empty():
		note("BLOCAGE", "le coup d'envoi n'ouvre pas de match")
		return finir(1)
	await settle(10)
	var nb := await causeries()
	print("CAUSERIES avant coup d'envoi : ", nb)
	etat_live("après causerie")
	if mode == "delegue":
		etape = "délégation"
		await commande("delegate")
		nb = await causeries(40000)
		await apres_match()
		return finir(0)
	await jouer_direct()
	await apres_match()
	finir(0)

func jouer_direct() -> void:
	etape = "direct"
	var vue := surface()
	if vue == null: note("BLOCAGE", "pas de vue du direct"); return
	if live().get("paused", false): await commande("pause", {"paused": false})
	var debut := Time.get_ticks_msec()
	var dernier_min := -1
	var coups := 0
	var consignes_faites := false
	var remplace := false
	var limite := Time.get_ticks_msec() + int(float(OS.get_environment("CD_RECETTE_DIRECT") if not OS.get_environment("CD_RECETTE_DIRECT").is_empty() else "240") * 1000)
	var score_prec: Array = [0, 0]
	while Time.get_ticks_msec() < limite:
		await process_frame
		if live().is_empty() or bool(live().get("finished", false)): break
		var l := live()
		var mn := int(l.get("minute", -1))
		# Cohérence : minute qui ne recule pas, score qui ne baisse pas.
		if mn < dernier_min: note("INCOHERENT", "la minute recule (%d → %d)" % [dernier_min, mn])
		var sc: Array = l.get("score", [0, 0])
		if sc.size() == 2 and score_prec.size() == 2 and (int(sc[0]) < int(score_prec[0]) or int(sc[1]) < int(score_prec[1])): note("INCOHERENT", "le score baisse %s → %s" % [str(score_prec), str(sc)])
		score_prec = sc.duplicate()
		if mn != dernier_min and mn % 10 == 0 and mn != 0:
			dernier_min = mn
			await audit("direct minute %d" % mn)
			etat_live("min %d" % mn)
		dernier_min = max(dernier_min, mn)
		var causerie: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if causerie is Dictionary and not app.waiting:
			await causeries(15000)
			if live().get("paused", false) and not bool(live().get("finished", false)): await commande("pause", {"paused": false})
		if is_instance_valid(vue) and vue.regie != null and not vue.regie.arret.is_empty() and not app.waiting and bool(live().get("paused", false)):
			await audit("arrêt de jeu " + str(vue.regie.arret.get("type", "?")))
			var reprendre: Button = vue.regie.between.find_child("MatchBetweenStopResume", true, false) if is_instance_valid(vue.regie.between) else null
			if reprendre != null and reprendre.is_visible_in_tree() and not reprendre.disabled: reprendre.pressed.emit(); await attendre_commande()
			else: note("BLOCAGE", "arrêt de jeu sans bouton « Reprendre » utilisable")
		# Une fois : consignes en direct puis remplacement, pendant une pause.
		if mn >= 20 and not consignes_faites and not app.waiting:
			consignes_faites = true
			await commande("pause", {"paused": true})
			await audit("pause en direct")
			var tact: Dictionary = l.get("tactics", {}) if l.get("tactics") is Dictionary else {}
			await commande("set_consignes", {"axe": "rucks", "valeur": "agressive"})
			await audit("après consigne")
			if live().get("paused", false) and not bool(live().get("finished", false)): await commande("pause", {"paused": false})
		if mn >= 30 and not remplace and not app.waiting:
			remplace = true
			await tenter_remplacement()
			if mode == "simule":
				etape = "match simulé (fin confiée à l'adjoint)"
				var avant_min := int(live().get("minute", 0))
				await commande("delegate")
				await causeries(60000)
				var l3 := live()
				if int(l3.get("minute", 0)) < avant_min: note("INCOHERENT", "la minute recule après la délégation (%d → %d)" % [avant_min, int(l3.get("minute", 0))])
				if not bool(l3.get("finished", false)): note("BLOCAGE", "match non terminé après « Confier la fin à l'adjoint » (minute %s)" % str(l3.get("minute")))
				break
			if live().get("paused", false) and not bool(live().get("finished", false)): await commande("pause", {"paused": false})
		if mn >= 40 and bool(live().get("paused", false)) and not app.waiting and not bool(live().get("finished", false)) and (vue.regie == null or vue.regie.arret.is_empty()):
			# Entracte probable : on le photographie puis on reprend.
			await audit("pause/entracte min %d" % mn)
			await commande("pause", {"paused": false})
		coups += 1
	if not bool(live().get("finished", false)) and not live().is_empty(): note("DELAI", "match non terminé après %d s (minute %s)" % [(Time.get_ticks_msec() - debut) / 1000, str(live().get("minute"))])

func tenter_remplacement() -> void:
	etape = "remplacement"
	await commande("pause", {"paused": true})
	var l := live()
	var sur: Array = l.get("lineup", [])
	var banc: Array = l.get("reserves", [])
	await audit("remplacements ouverts")
	var avant_restants: Variant = l.get("remplacementsRestants")
	var fait := false
	var essais := 0
	for slot in [14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0]:
		for r: Variant in banc:
			if fait or essais > 40: break
			var sortant: Dictionary = sur[slot]
			essais += 1
			app._command("substitute", {"slot": slot, "outId": str(sortant.id), "inId": str(r.id)})
			await attendre_commande()
			if app.bridge.last_response_ok:
				fait = true
				print("REMPLACEMENT ok slot=", slot, " ", sortant.name, " -> ", r.name, " restants ", avant_restants, " -> ", live().get("remplacementsRestants"))
		if fait: break
	if not fait: note("INFO", "aucun remplacement accepté après %d essais" % essais)
	else:
		var l2 := live()
		var ids: Array = (l2.get("lineup", []) as Array).map(func(x): return str(x.id))
		if ids.size() != 15 or ids.size() != ids.duplicate().size(): note("INCOHERENT", "feuille après remplacement : %d joueurs" % ids.size())
		var doublons := {}
		for id in ids: doublons[id] = true
		if doublons.size() != ids.size(): note("INCOHERENT", "un joueur figure deux fois sur la feuille après remplacement")
		if int(l2.get("remplacementsRestants", 0)) >= int(avant_restants if avant_restants != null else 99): note("INCOHERENT", "le compteur de changements restants ne baisse pas")
		await audit("après remplacement")

func apres_match() -> void:
	etape = "après-match"
	var fin := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < fin:
		var l := live()
		if not l.is_empty() and bool(l.get("finished", false)): break
		if l.is_empty(): break
		await causeries(5000)
		await settle(6)
	await settle(10)
	etat_live("fin")
	await audit("fin de match")
	# Le bilan arrive tout seul après la sirène : on l'attend (au plus 60 s), comme un joueur.
	var limite_bilan := Time.get_ticks_msec() + 60000
	var bilan_vu := false
	while Time.get_ticks_msec() < limite_bilan:
		var d: Node = app.contextual_director
		if d.active() and d.kind == "live":
			var v: Variant = d.view.get("apres_match")
			if v is Control and is_instance_valid(v) and (v as Control).is_visible_in_tree(): bilan_vu = true; break
		await causeries(3000)
		await settle(6)
	if not bilan_vu: note("BLOCAGE", "le bilan d'après-match ne s'affiche pas dans la minute qui suit la fin du match")
	await settle(10)
	var vb: Variant = app.contextual_director.view.get("apres_match") if app.contextual_director.active() else null
	if vb is Control and is_instance_valid(vb):
		var ab := vb as Control
		print("SONDE_BILAN taille=", ab.size, " gauche=", ab.get("_gauche").get_global_rect() if is_instance_valid(ab.get("_gauche")) else "-", " droite=", ab.get("_droite").get_global_rect() if is_instance_valid(ab.get("_droite")) else "-", " e=", ab.get("_e"))
		var rr := ab.find_child("*", true, false)
		for n: Node in ab.find_children("*", "Container", true, false):
			var cc := n as Control
			if cc.is_visible_in_tree() and cc.get_global_rect().end.x > root.size.x + 2: print("  DEBORDE ", cc.name, " ", cc.get_class(), " rect=", cc.get_global_rect(), " min=", cc.get_combined_minimum_size())
	var l := live()
	if not l.is_empty() and bool(l.get("finished", false)):
		var sc: Array = l.get("score", [0, 0])
		print("SCORE FINAL ", sc)
	# Bilan / bouton de validation
	var valider: Button = null
	for b: Node in app.find_children("*", "Button", true, false):
		var btn := b as Button
		if btn.is_visible_in_tree() and not btn.disabled and (btn.text.to_lower().contains("valider") or btn.text.to_lower().contains("continuer")): valider = btn; break
	if valider != null:
		print("VALIDER via ", valider.name, " « ", valider.text, " »")
		await audit("bilan")
		valider.pressed.emit()
		await attendre_commande()
		await settle(8)
		await causeries(15000)
	else:
		note("BLOCAGE", "aucun bouton « Valider »/« Continuer » trouvé à la fin du match")
	await audit("après validation")
	app._navigate("Réception"); await settle(10)
	await audit("courriers")

func finir(code: int) -> void:
	var f := FileAccess.open((sortie if not sortie.is_empty() else OS.get_environment("TEMP")).path_join("rapport-%dx%d-%s.txt" % [taille.x, taille.y, mode if not mode.is_empty() else "direct"]), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(rapport))
		f.close()
	print("RECETTE_FIN ", rapport.size(), " constats")
	if is_instance_valid(app):
		app.closing = true
		app.bridge.stop()
	quit(code)

## Soirée de fin de saison : « Continuer » jusqu'à ouvrir le récap, puis toutes ses pages au clavier/souris.
func soiree() -> void:
	var Nav = load("res://main_navigation.gd")
	var pages := 0
	for tour in 40:
		etape = "fin de saison, appui %d" % tour
		var d: Node = app.contextual_director
		if d.recap_ouvert():
			pages += 1
			var vue: Variant = d.get("recap_view") if d.get("recap_view") != null else d.view
			await audit("soirée page %d" % pages)
			var suivant: Button = null
			for b: Node in app.find_children("RecapSuivant", "Button", true, false):
				if (b as Button).is_visible_in_tree() and not (b as Button).disabled: suivant = b
			if suivant == null:
				for b: Node in app.find_children("*", "Button", true, false):
					var t := (b as Button).text.to_lower()
					if b.is_visible_in_tree() and not (b as Button).disabled and (t.contains("saison suivante") or t.contains("suivant") or t.contains("continuer") or t.contains("terminer")): suivant = b; break
			if suivant == null: note("BLOCAGE", "soirée : aucune suite cliquable à la page %d" % pages); break
			print("SOIREE page ", pages, " bouton ", suivant.name, " « ", suivant.text, " »")
			var derniere := app.find_child("RecapMaintienPlein", true, false) != null
			if derniere:
				note("INFO", "dernière page : maintien d'Espace pour « Nouvelle saison »")
				var ev := InputEventKey.new()
				ev.keycode = KEY_SPACE
				ev.physical_keycode = KEY_SPACE
				ev.pressed = true
				root.push_input(ev, true)
				var t0 := Time.get_ticks_msec()
				while Time.get_ticks_msec() - t0 < 8000 and app.contextual_director.recap_ouvert(): await process_frame
				var rel: InputEventKey = ev.duplicate()
				rel.pressed = false
				root.push_input(rel, true)
				print("MAINTIEN duré ", Time.get_ticks_msec() - t0, " ms ; récap encore ouvert : ", app.contextual_director.recap_ouvert())
				await attendre_commande(120000)
				await settle(20)
				await audit("nouvelle saison")
				var mt2: Dictionary = app.model.get("meta", {})
				print("NOUVELLE SAISON date=", mt2.get("calendarToday"), " phase=", mt2.get("phase"), " route=", app.route)
				break
			suivant.pressed.emit()
			await attendre_commande()
			await settle(10)
			if false:
				var dialogue: ConfirmationDialog = null
				for c in app.get_children():
					if c is ConfirmationDialog and (c as ConfirmationDialog).visible: dialogue = c
				if dialogue == null:
					for w in root.find_children("*", "ConfirmationDialog", true, false):
						if (w as Window).visible: dialogue = w
				if dialogue == null: note("BLOCAGE", "« Nouvelle saison » n'ouvre aucune confirmation")
				else:
					note("INFO", "confirmation nouvelle saison : " + dialogue.dialog_text.left(160))
					await audit("confirmation nouvelle saison")
					dialogue.get_ok_button().pressed.emit()
					await attendre_commande(120000)
					await settle(20)
					await audit("nouvelle saison")
					var mt2: Dictionary = app.model.get("meta", {})
					print("NOUVELLE SAISON date=", mt2.get("calendarToday"), " phase=", mt2.get("phase"), " route=", app.route)
				break
			if pages > 14: note("BLOCAGE", "soirée : plus de 14 pages"); break
			continue
		for w in fenetres():
			var wd := w as Window
			var cb := wd.find_children("*", "Button", true, false)
			print("FENETRE ", wd.name, " ", wd.title if "title" in wd else "")
		if app.model.get("meta", {}).get("canAdvanceSeason", false): print("canAdvanceSeason vrai au tour ", tour)
		if app.confirms_ouvertes() if app.has_method("confirms_ouvertes") else false: pass
		var mt: Dictionary = app.model.get("meta", {})
		print("TOUR ", tour, " date=", mt.get("calendarToday"), " phase=", mt.get("phase"), " canSeason=", mt.get("canAdvanceSeason"), " cadence=", mt.get("calendarCadence"), " route=", app.route, " last=", app.last_command, " waiting=", app.waiting)
		if not d.recap_ouvert():
			await Flow.settle_club_meetings(app, self, func(ok: bool, m: String) -> void: if not ok: note("REGLAGE", m))
			await Flow.settle_mandatory_actions(app, self, func(ok: bool, m: String) -> void: if not ok: note("REGLAGE", m))
		if tour < 0:
			print("DIAG actions=", load("res://ui/action_obligatoire.gd").en_attente(app.model), " etat=", load("res://ui/barre_temps.gd").etat(app, false), " continue_name=", app.continue_name() if app.has_method("continue_name") else "-", " presse=", Nav.press_room_open(app), " progression=", str(app._daily_progression()).left(200), " wins=", fenetres().map(func(w): return w.name))
		Nav.primary_action(app)
		await attendre_commande()
		await settle(10)
		# boîtes de confirmation éventuelles (nouvelle saison)
		for c in app.get_children():
			if c is ConfirmationDialog and c.visible:
				note("INFO", "confirmation : " + (c as ConfirmationDialog).dialog_text.left(80))
				await audit("confirmation")
				break
		if tour % 5 == 0: await audit("appui %d" % tour)
	print("SOIREE pages vues : ", pages)

## Sortie forcée en plein match : coup d'envoi, quelques minutes de direct, puis arrêt brutal (rien n'est fermé proprement).
func coupure() -> void:
	app._navigate("Match"); await settle(10)
	await commande("auto_lineup")
	var avant: Dictionary = app.model.get("meta", {})
	print("AVANT date=", avant.get("calendarToday"), " next=", str(app.model.get("next", {}).get("label", "")), " feuille=", app.model.get("selection", {}).get("valid"))
	await commande("begin_match")
	await settle(10)
	await causeries()
	if live().get("paused", false): await commande("pause", {"paused": false})
	var fin := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < fin and float(live().get("minute", 0)) < 12.0: await process_frame
	print("COUPURE minute=", live().get("minute"), " score=", live().get("score"))
	await audit("avant coupure")
	var f := FileAccess.open(sortie.path_join("coupure.txt"), FileAccess.WRITE)
	if f != null: f.store_string("minute=%s" % str(live().get("minute"))); f.close()
	OS.kill(OS.get_process_id())

## Reprise du profil laissé par « coupure » : on doit retrouver la veille du coup d'envoi, jamais le direct.
func reprise() -> void:
	etape = "reprise"
	var fin := Time.get_ticks_msec() + 30000
	while app.model.get("meta", {}).get("hasCareer", false) == false and Time.get_ticks_msec() < fin: await process_frame
	await settle(20)
	var mt: Dictionary = app.model.get("meta", {})
	print("REPRISE hasCareer=", mt.get("hasCareer"), " date=", mt.get("calendarToday"), " live=", not live().is_empty(), " next=", str(app.model.get("next", {}).get("label", "")), " matchReady=", mt.get("calendarCadence", {}).get("matchReady"), " feuille=", app.model.get("selection", {}).get("valid"), " route=", app.route)
	if not live().is_empty(): note("INCOHERENT", "reprise en plein match (minute %s)" % str(live().get("minute")))
	await audit("reprise Bureau")
	app._navigate("Match"); await settle(12)
	await audit("reprise avant-match")
	await commande("begin_match")
	await settle(10)
	await audit("reprise coup d'envoi")
	print("REPRISE coup d'envoi ok live=", not live().is_empty(), " min=", live().get("minute"))

## Conférence de presse obligatoire (par courrier) : « Continuer » jusqu'à son ouverture, lecture de l'écran, réponses, retour au courrier.
func presse() -> void:
	etape = "presse"
	var ok: bool = await Flow.reach_press_conference(app, self, func(ok2: bool, m: String) -> void: if not ok2: note("REGLAGE", m))
	await settle(12)
	var press: Dictionary = app.model.get("clubLife", {}).get("press", {})
	var conf: Dictionary = press.get("conference", {})
	print("PRESSE atteinte=", ok, " dispo=", conf.get("available"), " contexte=", str(press.get("context", {}).get("slot")), " questions=", (conf.get("questions", []) as Array).size(), " date=", app.model.get("meta", {}).get("calendarToday"), " route=", app.route)
	if not ok or not conf.get("available", false):
		note("BLOCAGE", "aucune conférence de presse atteinte")
		return
	await audit("conférence ouverte")
	# Aucun accès libre : la route « Conférence » n'existe pas dans la navigation.
	var libre := false
	for b: Node in app.find_children("*", "BaseButton", true, false):
		var t := ((b as Button).text if b is Button else "").to_lower()
		if b.is_visible_in_tree() and t.contains("conférence") and not t.contains("presse →"): libre = true
	print("PRESSE bouton libre visible=", libre)
	var reponses: Array = []
	for q: Dictionary in conf.get("questions", []):
		var choix: Dictionary = q.answers[0]
		for a: Dictionary in q.answers:
			if str(a.get("tone", "")) == "cautious": choix = a
		reponses.append({"questionId": q.id, "answerId": choix.id})
	var charge := {"context": press.get("context"), "answers": reponses}
	if conf.get("invitationId") is String: charge["invitationId"] = conf.get("invitationId")
	await commande("press_conference", charge)
	await settle(15)
	await audit("conférence tenue")
	app._navigate("Réception"); await settle(12)
	await audit("courrier après conférence")
