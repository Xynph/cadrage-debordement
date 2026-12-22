extends SceneTree
## Berceaux des jeunes (lot 1 des origines, 22/12/2026), vrai Godot + vrai moteur, carrière Monde (Toulouse, club 0) : la fiche
## d'un Espoir né dans la carrière montre son bassin et son premier club dans un bloc « Origines » de l'onglet Parcours (jamais
## dans le bandeau), et la frise « Carrière au club » commence par ses premiers pas au club amateur puis son entrée au centre.
## Même joueur, même premier club dans le bloc et la frise. Un joueur de la base n'affiche rien. Texte ≥ 12 px réels et entier,
## aucun chevauchement, aucune infobulle, à 1080p, 1440p et 720p.
## CD_BERCEAUX_CAPTURES=<dossier> : captures des trois présentations (1, 2, 3) ; sinon seule la présentation par défaut.
const Flow = preload("helpers/contextual_flow.gd")
const Parcours = preload("res://ui/immersive08/fiche_parcours.gd")
const Berceau = preload("res://ui/immersive08/berceau.gd")
const C = preload("res://ui/immersive08/components.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_BERCEAUX_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(8)
func capture(nom: String, bas: bool = false) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	if bas: await defiler("PlayerFrise")
	else: await montrer("PlayerOrigines")
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
func defiler(id: String) -> void:
	root.gui_release_focus()
	var sc: Node = found(id)
	while sc != null:
		if sc is ScrollContainer: (sc as ScrollContainer).scroll_vertical = 100000
		sc = sc.get_parent()
	await settle(2)
## Fait défiler la page pour que le bloc soit entier à l'écran (bas du bloc au bas de la fenêtre au plus).
func montrer(id: String) -> void:
	root.gui_release_focus()
	var n := found(id)
	if n == null: return
	var sc: Node = n.get_parent()
	while sc != null and not sc is ScrollContainer: sc = sc.get_parent()
	if sc != null: (sc as ScrollContainer).ensure_control_visible(n)
	await settle(4)
func ouvrir(kind: String, id: String) -> void:
	app.management_ui.immersive_player_tab = Parcours.ONGLET
	app._navigate("Effectif")
	await settle(6)
	app.navigation_controller.open_entity({"kind": kind, "id": id, "section": "parcours"})
	await settle(30)

## Texte d'un nœud (Label) ou "" ; taille réelle de police.
func texte(n: Node) -> String: return (n as Label).text if n is Label else ""
func px_reels(l: Label) -> int: return l.get_theme_font_size("font_size")

func controles(cle: String, style: String, facts: Dictionary) -> void:
	var hero := found("FullPlayerHero")
	check(hero != null, cle + " : bandeau de la fiche")
	if hero == null: return
	# Décision de Léo (22/12/2026) : rien dans la ligne d'identité ni le surtitre, un bloc « Origines » à part.
	check(hero.find_child("PlayerBerceauFact", true, false) == null and hero.find_child("PlayerClubFormateurFact", true, false) == null, cle + " : rien dans le bandeau")
	for l: Label in hero.find_children("*", "Label", true, false):
		check(not l.text.contains(str(facts.berceau)) and not l.text.to_upper().contains(str(facts.berceau).to_upper()), cle + " : bandeau sans le bassin (%s)" % l.name)
	var bloc := found("PlayerOrigines")
	check(bloc != null and str(bloc.get_meta("style", "")) == style, cle + " : bloc Origines au style " + style)
	if bloc == null: return
	var vu_berceau := texte(bloc.find_child("PlayerBerceauFact", true, false))
	var vu_club := texte(bloc.find_child("PlayerClubFormateurFact", true, false))
	check(vu_berceau == str(facts.berceau), cle + " : bassin dans le bloc (%s)" % vu_berceau)
	check(vu_club == str(facts.clubFormateur), cle + " : premier club dans le bloc (%s)" % vu_club)
	check(bloc.find_child("PlayerCentreFact", true, false) != null and bloc.find_child("PlayerCentreArriveeFact", true, false) != null, cle + " : centre de formation et arrivée au centre")
	# Texte ≥ 12 px réels, entier dans sa place et dans le bloc, aucune infobulle.
	var cadre := bloc.get_global_rect()
	for l: Label in bloc.find_children("*", "Label", true, false):
		var r := l.get_global_rect()
		var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px_reels(l)).x
		check(px_reels(l) >= 12, cle + " : %s ≥ 12 px réels (%d)" % [l.text, px_reels(l)])
		check(largeur <= r.size.x + 1.0, cle + " : « %s » entier (%.0f > %.0f)" % [l.text, largeur, r.size.x])
		check(cadre.grow(1.0).encloses(r), cle + " : « %s » dans le bloc" % l.text)
		check(l.tooltip_text.is_empty(), cle + " : « %s » sans infobulle" % l.text)
	# Le bloc ne chevauche ni le rail, ni les tuiles, ni la frise.
	for voisin: String in ["PlayerParcoursRail", "PlayerParcoursMatchs", "PlayerParcoursEssais", "PlayerParcoursMinutes", "PlayerFrise"]:
		var v := found(voisin)
		check(v != null and not v.get_global_rect().grow(-1.0).intersects(cadre), cle + " : bloc hors de " + voisin)
	# Frise : premiers pas au club amateur (même nom que le bandeau), puis entrée au centre.
	var frise := found("PlayerFrise")
	check(frise != null, cle + " : frise « Carrière au club »")
	if frise == null: return
	var amateur := frise.find_child("FriseAmateurNom", true, false) as Label
	check(amateur != null and amateur.text == str(facts.clubFormateur) and amateur.text == vu_club, cle + " : même premier club dans le bloc et la frise (%s)" % texte(amateur))
	check(frise.find_child("FriseAmateurEcusson", true, false) != null, cle + " : écusson du club amateur")
	var faits: Array[String] = []
	for l: Label in frise.find_children("*", "Label", true, false):
		faits.append(l.text)
		if l.is_visible_in_tree(): check(px_reels(l) >= 12, cle + " : frise ≥ 12 px réels (%s : %d)" % [l.text, px_reels(l)])
	var premiers := "Premiers pas"
	check(premiers in faits, cle + " : fait « %s »" % premiers)
	check("Centre de formation" in faits, cle + " : fait « Centre de formation »")
	check(Berceau.saison(int(facts.premiersPas)) in faits, cle + " : année des premiers pas (%s)" % Berceau.saison(int(facts.premiersPas)))
	check(frise.find_child("FriseLigne%d" % int(facts.premiersPas), true, false) != null and frise.find_child("FriseLigne%d" % int(facts.centreEntree), true, false) != null, cle + " : lignes des premiers pas et du centre")

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	app._command("new_career", {"mode": "world-champ", "club": 0})
	await attendre()
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var centre: Array = app.model.get("decisions", {}).get("development", {}).get("academy", [])
	var jeune := {}
	for p: Dictionary in centre:
		var f: Variant = p.get("playerFacts", {})
		if f is Dictionary and Berceau.a_berceau(f) and jeune.is_empty(): jeune = p
	check(not jeune.is_empty(), "Un Espoir du centre a un berceau")
	var base := ""
	for p: Dictionary in app.model.get("squad", []):
		if not str(p.id).begins_with("youth-") and base.is_empty(): base = str(p.id)
	if jeune.is_empty(): finish(); return
	var facts: Dictionary = jeune.playerFacts
	print("BERCEAUX jeune=", jeune.id, " ", facts.berceau, " · ", facts.clubFormateur, " premiers=", facts.premiersPas)
	var styles: Array = ["1", "2", "3"] if not sortie.is_empty() else [Berceau.style]
	var defaut := Berceau.style
	for style: String in styles:
		Berceau.style = style
		for combo: Array in [[Vector2i(1920, 1080), "1080"], [Vector2i(2560, 1440), "1440"], [Vector2i(1280, 720), "720"]]:
			await taille(combo[0])
			var cle := style + " " + str(combo[1])
			await ouvrir("academy", str(jeune.id))
			await controles(cle, style, facts)
			await capture("%s-%s-fiche" % [style, combo[1]])
			if style == defaut: await capture("%s-%s-frise" % [style, combo[1]], true)
	Berceau.style = defaut
	# Joueur de la base : aucun berceau.
	await taille(Vector2i(1920, 1080))
	await ouvrir("player", base)
	var hero := found("FullPlayerHero")
	check(hero != null and found("PlayerOrigines") == null, "Joueur de la base : aucun bloc Origines")
	var frise := found("PlayerFrise")
	check(frise == null or frise.find_child("FriseAmateurNom", true, false) == null, "Joueur de la base : aucun premier club dans la frise")
	# Berceaux de tous les pays (captures seulement) : un Espoir néo-zélandais, fidjien et japonais, chacun dans son club.
	if not sortie.is_empty():
		for pays: Array in [[58, "NZL", "Nouvelle-Zélande"], [62, "FIJ", "Fidji"], [68, "JPN", "Japon"]]:
			app._command("new_career", {"mode": "world-champ", "club": int(pays[0])})
			await attendre()
			if not await Flow.settle_club_meetings(app, self, check): break
			app.coach.close()
			var trouve := {}
			for p: Dictionary in app.model.get("decisions", {}).get("development", {}).get("academy", []):
				var f: Variant = p.get("playerFacts", {})
				if trouve.is_empty() and f is Dictionary and Berceau.a_berceau(f) and str(f.get("nationality", "")) == str(pays[2]): trouve = p
			check(not trouve.is_empty(), "Espoir %s avec un berceau de son pays" % pays[1])
			if trouve.is_empty(): continue
			print("BERCEAUX ", pays[1], " ", trouve.id, " ", trouve.playerFacts.berceau, " · ", trouve.playerFacts.clubFormateur)
			for combo: Array in [[Vector2i(1920, 1080), "1080"], [Vector2i(1280, 720), "720"]]:
				await taille(combo[0])
				await ouvrir("academy", str(trouve.id))
				var bloc := found("PlayerOrigines")
				check(bloc != null and texte(bloc.find_child("PlayerBerceauFact", true, false)) == str(trouve.playerFacts.berceau), "%s %s : bloc Origines" % [pays[1], combo[1]])
				await capture("pays-%s-%s-fiche" % [pays[1], combo[1]])
	finish()

func finish() -> void:
	print("BERCEAUX : %d contrôles, %d échec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
