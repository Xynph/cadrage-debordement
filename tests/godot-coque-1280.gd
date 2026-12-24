extends SceneTree
## Coque commune aux petites fenêtres (24/12/2026) : voir tests/godot-coque-1280.cjs. Défauts d'origine à 1280 × 720 : ligne du
## prochain match collée à la recherche et au bas de la barre, division sur trois lignes, lecteur de musique plus large que le menu.
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const ECRANS: Array[String] = ["Bureau", "Effectif", "Composition", "Classements", "Sélections"]
## Sans captures, deux écrans suffisent : la coque est la même partout (Bureau sans compte à rebours, Effectif avec) et la
## batterie de nuit n'a presque plus de marge (tests/ci-godot-nuit.cjs).
const ECRANS_RAPIDES: Array[String] = ["Bureau", "Effectif"]
var app: Control
var sortie := OS.get_environment("CD_COQUE_CAPTURES")
var controles := 0
var echecs := 0
var releves: Array[String] = []

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs += 1
		printerr("FAIL: ", message)

func attendre(images := 10) -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	if app.timer: app.timer.stop()
	for i in images: await process_frame

func noeud(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

## Rectangle réel à l'écran, échelle du gabarit comprise.
func reel(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)

## Encre réelle d'un Label d'une ligne (glyphes de la police, accents et jambages compris), en pixels de la fenêtre.
func encre(l: Label) -> Rect2:
	var ts := TextServerManager.get_primary_interface()
	var police: Font = l.get_theme_font("font")
	var corps: int = l.get_theme_font_size("font_size")
	var ligne := TextLine.new()
	ligne.add_string(l.text.strip_edges(), police, corps)
	var haut := INF
	var bas := -INF
	for g: Dictionary in ts.shaped_text_get_glyphs(ligne.get_rid()):
		var sz := Vector2i(int(g.get("font_size", corps)), 0)
		ts.font_render_glyph(g.font_rid, sz, int(g.index))
		var off: Vector2 = ts.font_get_glyph_offset(g.font_rid, sz, int(g.index))
		var dim: Vector2 = ts.font_get_glyph_size(g.font_rid, sz, int(g.index))
		if dim.y <= 0.0: continue
		haut = minf(haut, off.y)
		bas = maxf(bas, off.y + dim.y)
	var large := police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	var x := 0.0
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: x = l.size.x - large
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: x = (l.size.x - large) / 2.0
	var base := police.get_ascent(corps)
	if l.vertical_alignment == VERTICAL_ALIGNMENT_CENTER: base += (l.size.y - police.get_height(corps)) / 2.0
	return l.get_global_transform_with_canvas() * Rect2(x, base + haut, large, bas - haut)

func renommer(club: Dictionary, nom: String) -> void:
	club.name = nom
	if club.get("presentation") is Dictionary: club.presentation.name = nom

## Bulle de Gabi et son voile fermés : ils cachent la barre et assombrissent les captures.
func sans_gabi() -> void:
	if not is_instance_valid(app.coach): return
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	if app.coach.get("expanded") == true: app.coach.close()
	# Guide des premiers pas : il se réaffiche à chaque image, on le rend transparent.
	var guide := app.get_node_or_null("GabiGuidage") as CanvasItem
	if guide != null: guide.modulate.a = 0.0

func noms_longs() -> void:
	renommer(app.model.club, "Olympique Montferrandais Métropole Rugby")
	app.model.club.rank = 12
	app.model.club.standingsOpen = true
	for league: Dictionary in app.model.get("leagues", []):
		if league.get("id") == app.model.meta.get("leagueId"): league.name = "Division d’accession du grand sud-ouest atlantique"
	var P = load("res://ui/immersive08/projection.gd")
	var suite: Dictionary = P.next_fixture(app.model)
	for cote in ["home", "away"]:
		if suite.get(cote) is Dictionary and str(suite[cote].get("id", "")) != str(app.model.club.id):
			renommer(suite[cote], "Meadowbridge-sur-Tamise United Rugby Football Club")

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await attendre(20)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	for noms in ["vrais", "longs"]:
		if noms == "longs": noms_longs()
		for taille: Vector2i in TAILLES:
			root.size = taille
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
			await attendre(6)
			for ecran in (ECRANS_RAPIDES if sortie.is_empty() else ECRANS):
				if app.route == ecran: app._render(false)
				else: app._navigate(ecran)
				await attendre(30 if not sortie.is_empty() else 12)
				sans_gabi()
				await attendre(3)
				controler("%s %dx%d %s" % [noms, taille.x, taille.y, ecran], taille)
				if not sortie.is_empty() and taille.y < 1440:
					await create_timer(1.0).timeout
					sans_gabi()
					await attendre(3)
					root.get_texture().get_image().save_png(sortie.path_join("%s-%s-%d.png" % [noms, ecran.to_lower().replace("é", "e"), taille.x]))
	for ligne: String in releves: print("COQUE_RELEVE ", ligne)
	print("COQUE_1280 : %d contrôles, %d échec(s)" % [controles, echecs])
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs == 0 else 1)

func controler(ou: String, taille: Vector2i) -> void:
	var barre := noeud("ImmersiveTopbar")
	var rail := noeud("ImmersiveSidebar")
	verifier(barre != null and rail != null, ou + " : barre et menu présents")
	if barre == null or rail == null: return
	var petite := taille.y < 1080
	var zone_barre := reel(barre)
	var zone_rail := reel(rail)
	# --- Barre du haut : chaque texte entier dans la barre, aucun bloc sur un autre (textes qui débordent de leur bouton compris).
	var blocs: Array = []
	for enfant: Node in barre.get_children():
		var c := enfant as Control
		if c == null or not c.is_visible_in_tree() or c is ColorRect or c.size.x < 2.0: continue
		if c is Label and (c as Label).text == "/": continue
		var emprise := reel(c)
		for n: Node in c.find_children("*", "Label", true, false):
			var l := n as Label
			if not l.is_visible_in_tree() or l.text.strip_edges().is_empty() or l.modulate.a < .05 or l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
			var e := encre(l)
			verifier(e.position.y >= zone_barre.position.y + 1.0 and e.end.y <= zone_barre.end.y - 1.5, "%s : « %s » tout entier dans la barre (%.1f–%.1f dans %.1f–%.1f)" % [ou, l.text, e.position.y, e.end.y, zone_barre.position.y, zone_barre.end.y])
			emprise = emprise.merge(e)
		verifier(emprise.position.x >= zone_rail.end.x - 1.0 and emprise.end.x <= zone_barre.end.x + 1.0, "%s : %s dans la barre" % [ou, c.name])
		for autre: Array in blocs:
			verifier(not emprise.grow(-1.0).intersects((autre[1] as Rect2).grow(-1.0)), "%s : %s ne touche pas %s" % [ou, c.name, autre[0]])
		blocs.append([c.name, emprise])
	# --- Bloc date : deux lignes alignées à droite, détachées l'une de l'autre et de la recherche.
	var jour := noeud("BarreJour") as Label
	var delai := noeud("BarreDelai") as Label
	var nom := noeud("BarreProchain") as Label
	var recherche := noeud("ImmersiveSearch")
	verifier(jour != null and delai != null and nom != null and recherche != null, ou + " : date, prochain match et recherche présents")
	if jour != null and delai != null and nom != null and recherche != null:
		var e_jour := encre(jour)
		var e_delai := encre(delai)
		var gauche := minf(e_jour.position.x, e_delai.position.x)
		var bas := e_delai.position.y
		if not nom.text.is_empty():
			var e_nom := encre(nom)
			gauche = minf(gauche, e_nom.position.x)
			bas = minf(bas, e_nom.position.y)
			verifier(e_nom.end.x <= e_delai.position.x + 1.0, "%s : l'adversaire ne passe pas sous le délai" % ou)
			verifier(absf(reel(nom).position.y - reel(delai).position.y) <= .5, "%s : adversaire et délai sur la même ligne" % ou)
		# Boîtes de glyphes : un pixel de lissage de chaque côté, donc deux pixels de vide au moins quand elles se suivent.
		verifier(e_jour.end.y <= bas + .5, "%s : la date et le prochain match ne se touchent pas (%.1f / %.1f)" % [ou, e_jour.end.y, bas])
		verifier(absf(e_jour.end.x - e_delai.end.x) <= 2.5, "%s : date et prochain match alignés à droite (%.1f / %.1f)" % [ou, e_jour.end.x, e_delai.end.x])
		if petite: verifier(gauche >= reel(recherche).end.x + 8.0, "%s : le bloc date se détache de la recherche (%.1f px)" % [ou, gauche - reel(recherche).end.x])
	# --- Menu de gauche : en-tête, pied et lecteur entiers dans le menu, ombre du lecteur comprise.
	for id in ["ImmersiveClubHeader", "ImmersiveSidebarDock", "LecteurMusique"]:
		var bloc := noeud(id)
		if bloc == null: verifier(false, "%s : %s présent" % [ou, id]); continue
		for c: Node in [bloc] + bloc.find_children("*", "Control", true, false):
			if (c as Control).is_visible_in_tree(): verifier(zone_rail.grow(.5).encloses(reel(c)), "%s : %s › %s dans le menu (%s dans %s)" % [ou, id, c.name, reel(c), zone_rail])
	var lecteur := noeud("LecteurMusique")
	if lecteur != null:
		var style := lecteur.get_theme_stylebox("panel") as StyleBoxFlat
		var ombre := reel(lecteur).grow(float(style.shadow_size) * lecteur.get_global_transform_with_canvas().get_scale().x)
		verifier(ombre.end.x <= zone_rail.end.x + .5 and ombre.position.x >= zone_rail.position.x - .5, "%s : l'ombre du lecteur reste dans le menu (%.1f sur %.1f)" % [ou, ombre.end.x, zone_rail.end.x])
		verifier(ombre.end.y <= reel(noeud("ImmersiveSidebarDock")).position.y + .5, "%s : le lecteur ne couvre pas le filet du pied (%.1f / %.1f)" % [ou, ombre.end.y, reel(noeud("ImmersiveSidebarDock")).position.y])
		verifier(reel(lecteur).position.y >= reel(noeud("ImmersiveSidebarSections")).end.y - 1.0, "%s : le lecteur sous les entrées du menu" % ou)
		for b in ["LecteurPrecedent", "LecteurLecture", "LecteurSuivant", "LecteurVolume"]:
			verifier(reel(noeud(b)).size.x >= 23.0 and reel(noeud(b)).size.y >= 23.0, "%s : %s garde une cible de 23 px (%s)" % [ou, b, reel(noeud(b)).size])
	# --- En-tête du club : division sur deux lignes au plus (les vrais noms), sous le nom et au-dessus du liseré.
	var division := noeud("ImmersiveClubContext") as Label
	var club := noeud("ImmersiveClubName") as Label
	var lisere := noeud("ImmersiveClubStripe")
	if ou.begins_with("vrais"): verifier(division.get_line_count() <= 2 and division.text == str(division.get_meta("context_complet")), "%s : « %s » entière sur deux lignes au plus (%d)" % [ou, division.text, division.get_line_count()])
	else: verifier(division.text.ends_with("· 12e") and division.get_line_count() <= 3, "%s : le rang reste lisible (« %s », %d lignes)" % [ou, division.text, division.get_line_count()])
	# Aux grandes tailles, l'interligne vide sous un nom sur deux lignes (3 px) peut mordre : les lettres ne se touchent pas.
	verifier(reel(club).end.y <= reel(division).position.y + (1.0 if petite else 4.0), "%s : le nom du club ne passe pas sur la division" % ou)
	verifier(reel(division).end.y <= reel(lisere).position.y - (3.0 if petite else -1.0), "%s : la division se détache du liseré (%.1f / %.1f)" % [ou, reel(division).end.y, reel(lisere).position.y])
	for zone: Control in [barre, rail]:
		for n: Node in zone.find_children("*", "Control", true, false):
			var c := n as Control
			if not c.is_visible_in_tree() or not (c is Label or c is Button) or str(c.get("text")).strip_edges().is_empty(): continue
			var px := c.get_theme_font_size("font_size") * c.get_global_transform_with_canvas().get_scale().y
			verifier(px >= 11.9, "%s : « %s » à %.1f px" % [ou, c.get("text"), px])
	# Relevé comparable d'une version à l'autre (1920 et 2560 : rien ne doit bouger).
	var releve: Array[String] = []
	for id in ["ImmersiveSearch", "ImmersiveCalendarDate", "BarreJour", "BarreProchain", "BarreDelai", "ImmersiveClubHeader", "ImmersiveClubName", "ImmersiveClubContext", "ImmersiveClubStripe", "ImmersiveSidebarSections", "LecteurMusique", "LecteurVolume", "ImmersiveSidebarDock"]:
		var c := noeud(id)
		if c == null: continue
		var r := reel(c)
		releve.append("%s=%.1f,%.1f,%.1f,%.1f%s" % [id, r.position.x, r.position.y, r.size.x, r.size.y, " « " + (c as Label).text + " »" if c is Label else ""])
	if not petite: releves.append(ou + " | " + " | ".join(releve))
