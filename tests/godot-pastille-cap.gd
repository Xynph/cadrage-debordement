extends SceneTree
## Pastille de cap et « Ce qui a bougé » dans le vrai jeu (choix de Léo, 19/12/2026) : Effectif (vue d'ensemble, Développement),
## fiche joueur, ligne « Précédemment » du Bureau. Les caps et les entrées « bouge » sont posés sur le modèle (une carrière neuve
## n'en a pas encore) ; le dessin est celui du jeu. CD_PC_CAPTURES=<dossier> : captures du vrai écran (affichage réel requis).
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const Ligne = preload("res://ui/immersive08/office_precedemment.gd")
const PremiersPas = preload("res://guide/gabi_premiers_pas.gd")
const Pastille = preload("res://ui/immersive08/pastille_cap.gd")
const TAILLES := {"1080": Vector2i(1920, 1080), "1440": Vector2i(2560, 1440), "720": Vector2i(1280, 720)}
var app: Control
var failures := 0
var sortie := ""
var ids_cap: Dictionary = {}
var ids_sans: Array = []
var bouge_complet: Array = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)

func settle(frames := 10) -> void:
	if is_instance_valid(app):
		var limite := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	for f in frames: await process_frame
	if is_instance_valid(app) and is_instance_valid(app.coach): app.coach.visible = false
	if is_instance_valid(app):
		for g: Node in app.find_children("GabiGuidage", "", true, false): (g as CanvasItem).visible = false

func capture(nom: String) -> void:
	if sortie.is_empty(): return
	DirAccess.make_dir_recursive_absolute(sortie)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image != null: image.save_png("%s/%s.png" % [sortie, nom])

func hauteur_px(n: Control) -> float:
	return n.size.y * n.get_global_transform().get_scale().y

func contient_chiffre(texte: String) -> bool:
	for i in texte.length():
		if texte.unicode_at(i) >= 48 and texte.unicode_at(i) <= 57: return true
	return false

func rect_de(n: Control) -> Rect2:
	var t := n.get_global_transform()
	return Rect2(t.origin, n.size * t.get_scale())

## Contrôles communs à toute pilule posée.
func verifier_pilule(fond: Control, sens: int, lettre: String, cadre: String, hauteur_min: float) -> void:
	check(fond != null, "%s : pastille présente" % cadre)
	if fond == null: return
	var texte := fond.get_child(0) as Label
	var attendu := ("▲ " if sens > 0 else "▼ ") + lettre
	check(texte != null and texte.text == attendu, "%s : texte « %s » (lu « %s »)" % [cadre, attendu, texte.text if texte != null else "—"])
	check(not contient_chiffre(texte.text if texte != null else "0"), "%s : aucune chiffre dans la pastille" % cadre)
	check(fond.tooltip_text.is_empty() and (texte == null or texte.tooltip_text.is_empty()), "%s : aucune bulle" % cadre)
	check(fond.mouse_filter == Control.MOUSE_FILTER_IGNORE and (texte == null or texte.mouse_filter == Control.MOUSE_FILTER_IGNORE), "%s : la souris traverse" % cadre)
	check(hauteur_px(fond) >= hauteur_min - 0.5, "%s : hauteur %.1f px ≥ %.0f" % [cadre, hauteur_px(fond), hauteur_min])
	check(int(fond.get_meta("sens", 0)) == sens, "%s : sens" % cadre)

func lignes_effectif() -> Array:
	var page := app.find_child("CarnetSquad", true, false)
	return page.rows.get_children().filter(func(n: Node): return n is Button and n.has_meta("player_id"))

func tout_dans_la_ligne(ligne: Control, cadre: String) -> void:
	var r := rect_de(ligne)
	for n: Node in ligne.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.visible or c.name == "RosterFilet": continue
		var rc := rect_de(c)
		if rc.size.x <= 0.0: continue
		if rc.end.x > r.end.x + 1.5 or rc.position.x < r.position.x - 1.5:
			check(false, "%s : %s sort de la ligne (%s dans %s)" % [cadre, c.name, rc, r])
			return

func verifier_effectif(nom: String, dev: bool) -> void:
	var taille_min := 18.0 if nom != "720" else 13.0
	var lignes := lignes_effectif()
	var vus := 0
	for ligne: Button in lignes:
		var id := str(ligne.get_meta("player_id"))
		var cap := ligne.get_node_or_null("RosterCap") as Control
		if ids_cap.has(id):
			vus += 1
			verifier_pilule(cap, int(ids_cap[id].sens), str(ids_cap[id].vers), "Effectif %s %s ligne %s" % ["dév." if dev else "vue", nom, id], taille_min)
			if cap != null:
				var niveau := ligne.get_node_or_null("RosterLevel") as Control
				check(rect_de(cap).end.x <= rect_de(niveau).position.x + 1.0, "Effectif %s : pastille à gauche de la lettre" % nom)
				check(rect_de(cap).position.x >= rect_de(ligne).position.x, "Effectif %s : pastille dans la ligne" % nom)
				for f: Node in ligne.get_children():
					if str(f.name).begins_with("Niveau_"):
						check(not rect_de(cap).intersects(rect_de(f as Control)), "Effectif %s : pas de collision avec la flèche de tendance" % nom)
				# La pastille ne recouvre aucun texte de la ligne (âge, autres postes…).
				for t: Node in ligne.find_children("*", "Label", true, false):
					var lt := t as Label
					if lt.get_parent() == cap or lt.text.is_empty() or not lt.visible: continue
					var largeur_texte := lt.get_theme_font("font").get_string_size(lt.text, lt.horizontal_alignment, -1, lt.get_theme_font_size("font_size")).x
					var rt := rect_de(lt)
					var debut := rt.position.x
					if lt.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: debut = rt.end.x - largeur_texte
					elif lt.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: debut = rt.position.x + (rt.size.x - largeur_texte) / 2.0
					var zone := Rect2(debut, rt.position.y, minf(largeur_texte, rt.size.x), rt.size.y)
					if rect_de(cap).intersects(zone):
						printerr("FAIL: MESURE cap=%s au_plus_pres=%s ligne=%s" % [rect_de(cap), cap.get_meta("au_plus_pres"), rect_de(ligne)])
						for z: Node in ligne.find_children("*", "Label", true, false):
							if not (z as Label).text.is_empty(): printerr("FAIL: MESURE %s « %s » %s" % [z.name, (z as Label).text, rect_de(z as Control)])
					check(not rect_de(cap).intersects(zone), "Effectif %s : la pastille recouvre « %s » (%s)" % [nom, lt.text, "dév." if dev else "vue"])
			if dev:
				verifier_pilule(ligne.get_node_or_null("RosterEvolution") as Control, int(ids_cap[id].sens), str(ids_cap[id].vers), "Évolution %s ligne %s" % [nom, id], taille_min)
		else:
			check(cap == null, "Effectif %s : pas de pastille sans cap (%s)" % [nom, id])
			check(ligne.get_node_or_null("RosterEvolution") == null, "Évolution %s : rien sans cap (%s)" % [nom, id])
	check(vus >= 3, "Effectif %s : au moins trois lignes à cap vues (%d)" % [nom, vus])
	if not lignes.is_empty(): tout_dans_la_ligne(lignes[0], "Effectif %s %s" % ["dév." if dev else "vue", nom])
	for ligne: Button in lignes.slice(0, 12): if ids_cap.has(str(ligne.get_meta("player_id"))): tout_dans_la_ligne(ligne, "Effectif %s %s (cap)" % ["dév." if dev else "vue", nom])
	if dev:
		var entete := app.find_child("RosterColumn_ÉVOLUTION", true, false) as Label
		check(entete != null, "Développement %s : colonne « Évolution »" % nom)
		if entete != null: check(rect_de(entete).end.x <= rect_de(app.find_child("RosterHeader", true, false) as Control).end.x + 1.0, "Développement %s : l'en-tête Évolution n'est pas coupé" % nom)

var dev_assigne := false

## Pose des caps sur les lignes d'indices donnés (les autres lignes lues dans les douze premières restent sans cap).
func assigner(indices: Array, etats: Array) -> void:
	var lignes := lignes_effectif()
	for k in indices.size():
		if indices[k] >= lignes.size(): continue
		var id := str(lignes[indices[k]].get_meta("player_id"))
		if ids_cap.has(id): continue
		ids_cap[id] = {"sens": etats[k][0], "vers": etats[k][1]}
	for i in mini(lignes.size(), 12):
		var id := str(lignes[i].get_meta("player_id"))
		if not ids_cap.has(id) and id not in ids_sans: ids_sans.append(id)
	for j: Variant in app.model.get("squad", []):
		if j is Dictionary and ids_cap.has(str(j.id)):
			var c: Dictionary = ids_cap[str(j.id)]
			j["cap"] = {"sens": c.sens, "crans": 1, "de": "C", "vers": c.vers, "depuis": "2026-07-06"}

func effectif(nom: String) -> void:
	app._navigate("Effectif")
	await settle(14)
	var b0 := app.find_child("RosterTab0", true, false) as Button
	if b0 != null: b0.pressed.emit()
	await settle(10)
	if ids_cap.is_empty():
		assigner([1, 3, 5, 8], [[1, "B+"], [-1, "B+"], [1, "C"], [-1, "D-"]])
		app._render(false)
		await settle(12)
	var doubles: Array = []
	var toutes := lignes_effectif()
	for i in toutes.size():
		var a := toutes[i].get_node_or_null("RosterSecondaryPositions") as Label
		if a != null and a.text == "2E L·3E L": doubles.append(i)
	print("DOUBLES ", doubles)
	if not doubles.is_empty():
		assigner(doubles, doubles.map(func(_i): return [-1, "C+"]))
		app._render(false)
		await settle(12)
	await settle(4)
	verifier_effectif(nom, false)
	for ligne: Button in lignes_effectif():
		var autres := ligne.get_node_or_null("RosterSecondaryPositions") as Label
		if autres != null and autres.text == "2E L·3E L" and ligne.get_node_or_null("RosterCap") != null:
			(app.find_child("SquadScroll", true, false) as ScrollContainer).ensure_control_visible(ligne)
			await settle(6)
			break
	await capture("effectif-vue-" + nom)
	var b3 := app.find_child("RosterTab3", true, false) as Button
	check(b3 != null, "Onglet Développement")
	if b3 != null:
		b3.pressed.emit()
		await settle(14)
		if not dev_assigne:
			dev_assigne = true
			assigner([0, 2, 4, 7], [[1, "B+"], [-1, "C+"], [1, "B"], [-1, "D+"]])
			app._render(false)
			await settle(12)
		for sc: Node in app.find_children("*", "ScrollContainer", true, false): (sc as ScrollContainer).scroll_vertical = 0
		await settle(4)
		verifier_effectif(nom, true)
		await capture("effectif-dev-" + nom)
	b0 = app.find_child("RosterTab0", true, false) as Button
	if b0 != null: b0.pressed.emit()
	await settle(8)

func fiche(nom: String) -> void:
	var id: String = ids_cap.keys()[0]
	app.selected_player = id
	app.navigation_controller.open_entity({"kind": "player", "id": id, "section": ""})
	await settle(24)
	var cap := app.find_child("PlayerCap", true, false) as Control
	verifier_pilule(cap, int(ids_cap[id].sens), str(ids_cap[id].vers), "Fiche " + nom, 18.0 if nom != "720" else 13.0)
	var rond := app.find_child("PlayerGlobalRating", true, false) as Control
	check(rond != null, "Fiche : lettre de niveau")
	if cap != null and rond != null:
		check(not rect_de(cap).intersects(rect_de(rond)), "Fiche %s : pas de recouvrement de la lettre" % nom)
		var fl := app.find_child("NiveauFiche", true, false) as Control
		if fl != null: check(not rect_de(cap).intersects(rect_de(fl)), "Fiche %s : pas de collision avec la flèche de tendance" % nom)
		check(rect_de(cap).end.x <= rect_de(cap.get_parent() as Control).end.x, "Fiche %s : pastille dans l'en-tête" % nom)
	await capture("fiche-" + nom)
	# Joueur sans cap : rien.
	var autre: String = ids_sans[0]
	app.selected_player = autre
	app.navigation_controller.open_entity({"kind": "player", "id": autre, "section": ""})
	await settle(20)
	check(app.find_child("PlayerCap", true, false) == null, "Fiche %s : pas de pastille sans cap" % nom)

func preparer_bouge() -> void:
	var modeles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://") + "../engine/precedemment-textes.json")).get("bouge", {})
	var squad: Array = app.model.get("squad", [])
	var genres := ["progres", "recul", "blessure"]
	var pas := [2, 6, 11]
	bouge_complet = []
	for i in 3:
		var j: Dictionary = squad[mini(pas[i], squad.size() - 1)]
		var nom: String = str(j.get("name", "")).split(" ")[-1].capitalize()
		bouge_complet.append({"genre": genres[i], "id": str(j.id), "texte": str(modeles.get(genres[i], "")).replace("{joueur}", nom)})
	var p: Dictionary = app.model.get("precedemment", {}) if app.model.get("precedemment") is Dictionary else {}
	p["titre"] = "Précédemment"
	var adversaire := "Stade Rochelais"
	for f: Variant in app.model.get("calendar", []):
		if f is Dictionary and f.get("away") is Dictionary and str(f.away.get("id", "")) != "102" and not str(f.away.get("name", "")).is_empty():
			adversaire = str(f.away.name)
			break
	p["dernier"] = {"issue": "victoire", "resultat": "Victoire", "adversaire": adversaire, "score": "27-14", "competition": "Championnat", "essaisTexte": "3 essais à 1", "date": str(app.model.meta.calendarToday)}
	p["modeles"] = {"courrier": {"un": "1 courrier à traiter", "plusieurs": "{n} courriers à traiter"}}
	app.model["precedemment"] = p

func bureau(n: int) -> Control:
	app.management_ui.erase("fiche_joueur")
	Ligne.n_force = 3
	var p: Dictionary = app.model.precedemment
	if n < 0: p.erase("bouge")
	else: p["bouge"] = bouge_complet.slice(0, n)
	Ligne.armer(app, true, str(app.model.meta.calendarToday))
	app._navigate("Bureau")
	await settle(14)
	if is_instance_valid(app.coach):
		if app.coach.has_method("close") and app.coach.expanded: app.coach.close()
		app.coach.fermer_fenetre_premiers_pas() if app.coach.has_method("fermer_fenetre_premiers_pas") else null
		app.coach.fermer_bulle()
	await settle(8)
	return app.find_child("OfficePrecedemment", true, false) as Control

func position_bloc(nom: String) -> float:
	var n := app.find_child(nom, true, false) as Control
	return n.position.y if n != null else -1.0

func bureau_etats(nom: String) -> void:
	await bureau(-1)
	var base := await bureau(-1)
	check(base != null, "Bureau %s : ruban Précédemment" % nom)
	if base == null: return
	var h_base := base.size.y
	var ref := {}
	for bloc: String in ["OfficeAcces", "OfficeJournal", "OfficeXv", "OfficeStandings", "OfficeFixture", "OfficeClub"]: ref[bloc] = position_bloc(bloc)
	var premiers := app.find_child("GabiPremiersPasCarte", true, false) as Control
	check(premiers != null, "Bureau %s : « Premiers pas » présent sans bouge" % nom)
	await capture("bureau-sans-" + nom)
	for n in [0, 1, 2, 3]:
		var card := await bureau(n)
		check(card != null, "Bureau %s n=%d : ruban" % [nom, n])
		if card == null: continue
		var visages := card.find_children("OfficeBougeVisage*", "", true, false)
		var textes := card.find_children("OfficeBougeTexte*", "", true, false)
		if n == 0:
			check(visages.is_empty() and textes.is_empty() and card.find_child("OfficeBougeTitre", true, false) == null, "Bureau %s : 0 entrée, rien dessiné" % nom)
			check(is_equal_approx(card.size.y, h_base), "Bureau %s : 0 entrée, hauteur du ruban inchangée" % nom)
			for bloc: String in ref: check(is_equal_approx(position_bloc(bloc), ref[bloc]), "Bureau %s : 0 entrée, %s ne bouge pas (%s → %s)" % [nom, bloc, ref[bloc], position_bloc(bloc)])
		else:
			check(textes.size() == n, "Bureau %s n=%d : %d entrées dessinées" % [nom, n, textes.size()])
			check(card.size.y > h_base, "Bureau %s n=%d : le ruban gagne la ligne" % [nom, n])
			for i in textes.size():
				var t := textes[i] as Label
				check(t.text == str(bouge_complet[i].texte), "Bureau %s : phrase du moteur entrée %d" % [nom, i])
				check(rect_de(t).end.x <= rect_de(card).end.x, "Bureau %s : entrée %d tient dans la carte" % [nom, i])
			var lien := card.find_child("OfficeBougeLien0", true, false) as Button
			check(lien != null and lien.tooltip_text.is_empty(), "Bureau %s n=%d : entrée cliquable sans bulle" % [nom, n])
			# Le bas du Bureau n'est pas coupé et « Premiers pas » reste atteignable.
			var haut := app.find_child("GabiPremiersPasCarte", true, false) as Control
			check(haut != null, "Bureau %s n=%d : « Premiers pas » encore là" % [nom, n])
			var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
			check(barre.max_value - barre.page <= 1.0, "Bureau %s n=%d : pas de défilement (%s)" % [nom, n, barre.max_value - barre.page])
			var pied := app.find_child("OfficeClub", true, false) as Control
			var vue := rect_de(app.body_scroll)
			if pied != null: check(rect_de(pied).end.y <= vue.end.y + 1.5, "Bureau %s n=%d : le bas du Bureau n'est pas coupé (%s > %s)" % [nom, n, rect_de(pied).end.y, vue.end.y])
			if haut != null:
				var bouton := app.find_child("GabiPremiersPasAction", true, false) as Control
				check(bouton != null and rect_de(bouton).end.y <= vue.end.y and rect_de(bouton).position.y >= vue.position.y, "Bureau %s n=%d : « Premiers pas » atteignable" % [nom, n])
		await capture("bureau-bouge%d-%s" % [n, nom])
		if n == 3 and nom == "1080":
			var lien := card.find_child("OfficeBougeLien1", true, false) as Button
			if lien != null:
				lien.pressed.emit()
				await settle(20)
				check(app.selected_player == str(bouge_complet[1].id), "Clic d'une entrée : fiche du joueur (%s)" % app.selected_player)
				app._navigate("Bureau")
				await settle(6)

func run() -> void:
	sortie = OS.get_environment("CD_PC_CAPTURES")
	var seulement := OS.get_environment("CD_PC_TAILLES")
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED
	if is_instance_valid(app.coach): app.coach.profile.data.erase(PremiersPas.CLE)
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	var u2 := Time.get_ticks_msec() + 240000
	while app.waiting and Time.get_ticks_msec() < u2: await process_frame
	app.timer.stop()
	await settle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	preparer_bouge()
	for nom: String in ["1080", "1440", "720"]:
		if not seulement.is_empty() and not seulement.contains(nom): continue
		root.size = TAILLES[nom]
		await settle(12)
		await effectif(nom)
		await fiche(nom)
		await bureau_etats(nom)
	app.bridge.stop()
	print("PASTILLE CAP : ", failures, " échec(s)")
	quit(0 if failures == 0 else 1)
