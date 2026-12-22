extends SceneTree
## Berceaux des jeunes (lot 1 des origines, 22/12/2026), vrai Godot + vrai moteur, carrière Monde (Toulouse, club 0) : la fiche
## d'un Espoir né dans la carrière montre son bassin et son club formateur dans le bandeau, et la frise « Carrière au club »
## commence par ses premiers pas au club amateur puis son entrée au centre. Même joueur, même berceau sur la fiche et la frise.
## Un joueur de la base n'affiche rien. Texte ≥ 12 px réels, rien hors du bandeau, aucune infobulle, à 1080p, 1440p et 720p.
## CD_BERCEAUX_CAPTURES=<dossier> : captures des trois présentations (A, B, C) ; sinon seule la présentation par défaut.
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
	print("BERCEAUX defilement ", nom, " ", _defilement("PlayerFrise"))
	await RenderingServer.frame_post_draw
	print("BERCEAUX defilement apres ", nom, " ", _defilement("PlayerFrise"))
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
func defiler(id: String) -> void:
	root.gui_release_focus()
	var sc: Node = found(id)
	while sc != null:
		if sc is ScrollContainer: (sc as ScrollContainer).scroll_vertical = 100000
		sc = sc.get_parent()
	await settle(2)
func _defilement(id: String) -> String:
	var sc: Node = found(id)
	var chaine := ""
	while sc != null:
		if sc is ScrollContainer: chaine += "%s:%d/%d " % [sc.name, (sc as ScrollContainer).scroll_vertical, int((sc as ScrollContainer).get_v_scroll_bar().max_value)]
		sc = sc.get_parent()
	return chaine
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
	var attendu_club := Berceau.forme(facts)
	var vu_berceau := ""
	var vu_club := ""
	match style:
		"B":
			var haut := hero.find_child("FullPlayerKicker", true, false) as Label
			vu_berceau = str(facts.berceau) if haut != null and haut.text.contains(str(facts.berceau).to_upper()) else ""
			vu_club = attendu_club if haut != null and haut.text.contains(attendu_club.to_upper()) else ""
		_:
			vu_berceau = texte(hero.find_child("PlayerBerceauFact", true, false))
			vu_club = texte(hero.find_child("PlayerClubFormateurFact", true, false))
	check(vu_berceau == str(facts.berceau), cle + " : bassin dans le bandeau (%s)" % vu_berceau)
	check(vu_club == attendu_club, cle + " : club formateur dans le bandeau (%s)" % vu_club)
	# Rien hors du bandeau ni sur la colonne du Niveau (x 1600 de la maquette), texte ≥ 12 px réels, aucune infobulle.
	var limite := hero.get_global_rect().position.x + C.px(1600)
	for nom: String in ["PlayerBerceauFact", "PlayerClubFormateurFact", "PlayerBerceauLigne", "FullPlayerKicker", "PlayerIdentityFacts"]:
		var n := hero.find_child(nom, true, false) as Control
		if n == null: continue
		var r := n.get_global_rect()
		if n is Label:
			var l := n as Label
			var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px_reels(l)).x
			check(r.position.x + largeur <= limite + 1.0, cle + " : %s tient avant la colonne du Niveau (%.0f > %.0f)" % [nom, r.position.x + largeur, limite])
			check(px_reels(l) >= 12, cle + " : %s ≥ 12 px réels (%d)" % [nom, px_reels(l)])
			if nom.begins_with("PlayerBerceau") or nom.begins_with("PlayerClubFormateur"): check(l.tooltip_text.is_empty(), cle + " : %s sans infobulle" % nom)
		check(hero.get_global_rect().encloses(r), cle + " : %s dans le bandeau" % nom)
	# Frise : premiers pas au club amateur (même nom que le bandeau), puis entrée au centre.
	var frise := found("PlayerFrise")
	check(frise != null, cle + " : frise « Carrière au club »")
	if frise == null: return
	var amateur := frise.find_child("FriseAmateurNom", true, false) as Label
	check(amateur != null and amateur.text == str(facts.clubFormateur) and attendu_club.ends_with(amateur.text), cle + " : même club formateur sur la fiche et la frise (%s)" % texte(amateur))
	check(frise.find_child("FriseAmateurEcusson", true, false) != null, cle + " : écusson du club amateur")
	var faits: Array[String] = []
	for l: Label in frise.find_children("*", "Label", true, false):
		faits.append(l.text)
		if l.is_visible_in_tree(): check(px_reels(l) >= 12, cle + " : frise ≥ 12 px réels (%s : %d)" % [l.text, px_reels(l)])
	var premiers := "Premiers pas · " + str(facts.berceau) if style == "C" else "Premiers pas"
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
	print("BERCEAUX jeune=", jeune.id, " ", facts.berceau, " · ", Berceau.forme(facts), " premiers=", facts.premiersPas)
	var styles: Array = ["A", "B", "C"] if not sortie.is_empty() else [Berceau.style]
	var defaut := Berceau.style
	for style: String in styles:
		Berceau.style = style
		for combo: Array in [[Vector2i(1920, 1080), "1080"], [Vector2i(2560, 1440), "1440"], [Vector2i(1280, 720), "720"]]:
			await taille(combo[0])
			var cle := style + " " + str(combo[1])
			await ouvrir("academy", str(jeune.id))
			await controles(cle, style, facts)
			await capture("%s-%s-fiche" % [style, combo[1]])
			await capture("%s-%s-frise" % [style, combo[1]], true)
	Berceau.style = defaut
	# Joueur de la base : aucun berceau.
	await taille(Vector2i(1920, 1080))
	await ouvrir("player", base)
	var hero := found("FullPlayerHero")
	check(hero != null and hero.find_child("PlayerBerceauFact", true, false) == null and hero.find_child("PlayerBerceauLigne", true, false) == null, "Joueur de la base : rien dans le bandeau")
	var frise := found("PlayerFrise")
	check(frise == null or frise.find_child("FriseAmateurNom", true, false) == null, "Joueur de la base : aucun premier club dans la frise")
	finish()

func finish() -> void:
	print("BERCEAUX : %d contrôles, %d échec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
