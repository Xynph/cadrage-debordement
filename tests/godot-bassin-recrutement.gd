extends SceneTree
## Recruteurs des jeunes : viser un bassin de recrutement pour la prochaine génération (lot 2 des origines, 22/12/2026),
## vrai Godot + vrai moteur, carrière Monde neuve (Toulouse, club 0), parcours du centre activés. Centre › Générations :
## la ligne « Recruteurs » ouvre la petite fenêtre « Bassin visé » (bassin_recrutement.gd). À 2560 × 1440, 1920 × 1080 et
## 1280 × 720 : la fenêtre tient dans l'écran sous la barre d'onglets, tout tient dans la fenêtre, textes ≥ 12 px réels et
## entiers, commandes ≥ 24 px, aucune infobulle, « Tout le pays » + tous les bassins, prix de chaque ligne = prix du
## moteur, « Notre bassin » sur la ligne du bassin du club. Vrais clics : viser un bassin (moteur, ligne « Recruteurs » et
## trésorerie de fin de saison à jour), viser son propre bassin, revenir à tout le pays (gratuit) ; Échap ferme.
## Carrière d'avant (`enfantsPays` nul) : ni ligne ni fenêtre.
## Prix annoncé : la trésorerie « après » affichée au survol d'un choix est celle que le moteur prévoit après le clic
## (un bassin, notre bassin, retour à tout le pays) ; saison déjà payée (`compte` faux) : aucun débit annoncé.
## Club étranger (Leicester, club 35 : son pays porte le nom de bassin le plus long de tous les pays), à 1920 × 1080 et
## 1280 × 720 : après le choix du nom le plus long (puis du plus long hors du bassin du club, puis d'un nom démesuré),
## aucun texte de la ligne « Recruteurs » ne chevauche l'icône, le libellé ou la flèche ni ne sort de la ligne ; dans la
## fenêtre, aucun texte ne chevauche son voisin ni ne sort de la fenêtre ; un nom trop long finit par « … ».
## CD_BASSINS_CAPTURES=<dossier> : B-<taille>-depart, B-<taille>-choisi, B-1080-notre-bassin, B-1080-generations,
## B-etranger-<taille>-choisi, B-etranger-<taille>-generations-choisi.
const Flow = preload("helpers/contextual_flow.gd")
const Bassin = preload("res://ui/immersive08/bassin_recrutement.gd")
const Charte = preload("res://ui/charte.gd")
const CIBLE := "FRA:landes"
const CLUB_ETRANGER := 35
const PANNEAU := "BassinFenetrePanneau"
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_BASSINS_CAPTURES")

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
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func etat() -> Dictionary: return app.management_ui.immersive_centre
func pays() -> Variant: return app.model.get("clubLife", {}).get("enfantsPays")
func finance() -> Dictionary: return app.model.clubLife.clubStrategy.finance
func visee() -> String: return str(pays().vise) if pays().vise is String else ""
func bassin(id: String) -> Dictionary:
	for b: Dictionary in pays().bassins:
		if str(b.id) == id: return b
	return {}
## Rectangle réellement affiché (mise à l'échelle de la toile comprise).
func reel(c: Control) -> Rect2:
	var t := c.get_global_transform()
	return Rect2(t.origin, c.size * t.get_scale())
func ecran() -> Rect2: return Rect2(Vector2.ZERO, Vector2(root.size))
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(8)
func degager() -> void:
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	degager()
	await settle(12)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)

## Vrai clic de souris au centre de la commande.
func cliquer(id: String) -> bool:
	var b := found(id)
	check(b != null and b.is_visible_in_tree(), "commande " + id)
	if b == null: return false
	var p := reel(b).get_center()
	var m := InputEventMouseMotion.new()
	m.position = p; m.global_position = p
	root.push_input(m)
	await settle(2)
	for presse: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = presse
		e.position = p; e.global_position = p
		root.push_input(e)
		await settle(2)
	return true

func echap() -> void:
	for presse: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = presse
		root.push_input(e)
		await process_frame
	await settle(20)

func onglet(nom: String) -> void:
	app._navigate("Centre"); await settle(16)
	var b := found("CentreOnglet_" + nom) as Button
	check(b != null, "onglet " + nom)
	if b != null: b.pressed.emit(); await settle(14)

func texte(id: String) -> String:
	var l := found(id) as Label
	return l.text if l != null else ""
func sans_espace(t: String) -> String: return t.replace(" ", "").replace("\u00a0", "").replace("\u202f", "")

## Choisit `id` ("" : tout le pays) par un vrai clic dans la fenêtre ouverte, puis attend le moteur et l'écran.
## Avant le clic, l'aperçu au survol annonce la trésorerie de fin de saison : après le clic, le moteur prévoit la même.
func choisir(cle: String, id: String) -> void:
	degager()
	var ligne := found("BassinChoix_" + Bassin.cle(id))
	var annonce := ""
	var prevue: Array = []
	if ligne != null:
		ligne.mouse_entered.emit(); await settle(2)
		check(texte("BassinApercuNom") == Bassin.nom(pays(), id), cle + " : aperçu au survol du choix (%s)" % texte("BassinApercuNom"))
		annonce = texte("BassinFin")
		prevue = Bassin.fin(app, pays(), id)
	await cliquer("BassinChoix_" + Bassin.cle(id))
	await attendre(); await settle(24)
	check(visee() == id, cle + " : bassin visé par le moteur après le clic (%s)" % str(pays().vise))
	check(not annonce.is_empty() and annonce == Bassin.argent(float(finance().finPrevue)), cle + " : trésorerie annoncée au survol = prévision du moteur après le clic (%s, moteur %s)" % [annonce, Bassin.argent(float(finance().finPrevue))])
	check(prevue.size() == 2 and is_equal_approx(float(prevue[1]), float(finance().finPrevue)), cle + " : montant annoncé = finPrevue du moteur (%s, moteur %s)" % [str(prevue), str(finance().finPrevue)])

## Saison qui a déjà payé son bassin (`compte` faux, choix en cours : tout le pays) : le prochain prix tombera sur la saison
## suivante, l'aperçu au survol d'un bassin n'annonce aucun débit sur cette fin de saison.
func prix_non_compte(cle: String, id: String) -> void:
	var d: Dictionary = pays()
	check(d.get("compte") is bool and bool(d.get("compte")), cle + " : le moteur dit que le prix d'un choix pèse sur cette saison (%s)" % str(d.get("compte")))
	var ligne := found("BassinChoix_" + Bassin.cle(id))
	check(ligne != null, cle + " : ligne " + id)
	if ligne == null: return
	d.compte = false
	ligne.mouse_entered.emit(); await settle(2)
	check(texte("BassinApercuNom") == Bassin.nom(d, id) and texte("BassinFin") == Bassin.argent(float(finance().finPrevue)) and found("BassinFinAvant") == null, cle + " : saison déjà payée, aucun débit annoncé au survol (%s)" % texte("BassinFin"))
	ligne.mouse_exited.emit(); await settle(2)
	d.compte = true
	ligne.mouse_entered.emit(); await settle(2)
	check(found("BassinFinAvant") != null and texte("BassinFin") == Bassin.argent(float(finance().finPrevue) - float(Bassin.prix(d, id))), cle + " : saison à payer, débit annoncé au survol (%s)" % texte("BassinFin"))
	ligne.mouse_exited.emit(); await settle(2)

## Deux rectangles se recouvrent vraiment (plus qu'un liseré d'un pixel ou qu'un interligne).
func recouvre(a: Rect2, b: Rect2) -> bool:
	var i := a.intersection(b)
	return i.size.x > 1.0 and i.size.y > minf(a.size.y, b.size.y) * .25

func mots_de(c: Control) -> Array:
	return c.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree() and not l.text.strip_edges().is_empty())

## Texte ≥ 12 px réels, dans `cadre`, entier ou coupé par des points de suspension (jamais rogné sec).
func lisible(cle: String, l: Label, cadre: Rect2) -> void:
	var corps := l.get_theme_font_size("font_size")
	check(float(corps) * l.get_global_transform().get_scale().y >= 12.0, cle + " : « %s » ≥ 12 px réels" % l.text)
	var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
	check(largeur <= l.size.x + 1.5 or (l.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS and not l.clip_text), cle + " : « %s » entier ou fini par « … » (%.0f > %.0f)" % [l.text, largeur, l.size.x])
	check(cadre.grow(1).encloses(reel(l)), cle + " : « %s » dans son cadre %s (%s)" % [l.text, str(cadre), str(reel(l))])

## Ligne « Recruteurs » : icône, libellé, choix, flèche, sans chevauchement, tout dans la ligne.
func geometrie_tuile(cle: String, nom: String) -> void:
	var b := found("BassinOuvrir") as Button
	check(b != null and b.is_visible_in_tree(), cle + " : ligne « Recruteurs »")
	if b == null: return
	var cadre := reel(b)
	var mots := mots_de(b)
	var icones: Array = b.find_children("*", "TextureRect", true, false)
	check(mots.size() == 2 and mots.any(func(l: Label): return l.text == "Recruteurs") and texte("BassinTuileChoix") == nom, cle + " : libellé « Recruteurs » et choix %s (%s)" % [nom, str(mots.map(func(l: Label): return l.text))])
	check(icones.size() == 2 and icones.all(func(i: Control): return cadre.encloses(reel(i))), cle + " : loupe et flèche dans la ligne (%d)" % icones.size())
	for l: Label in mots:
		lisible(cle, l, cadre)
		for i: Control in icones: check(not recouvre(reel(l), reel(i)), cle + " : « %s » ne recouvre pas une icône (%s, %s)" % [l.text, str(reel(l)), str(reel(i))])
		for v: Label in mots: check(v == l or not recouvre(reel(l), reel(v)), cle + " : « %s » ne recouvre pas « %s »" % [l.text, v.text])

## Fenêtre ouverte : chaque texte dans la fenêtre, aucun ne recouvre un voisin ; `coupes` : textes attendus finis par « … ».
func geometrie_fenetre(cle: String, coupes: int = -1) -> void:
	var r := found(PANNEAU)
	check(r != null and r.is_visible_in_tree(), cle + " : fenêtre ouverte")
	if r == null: return
	var cadre := reel(r)
	check(ecran().encloses(cadre), cle + " : fenêtre entière dans l'écran " + str(cadre))
	var mots := mots_de(r)
	var finis := 0
	for l: Label in mots:
		lisible(cle, l, cadre)
		if l.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS: finis += 1
		var dessus: Array = mots.filter(func(v: Label): return v != l and recouvre(reel(l), reel(v))).map(func(v: Label): return v.text)
		check(dessus.is_empty(), cle + " : « %s » ne recouvre aucun voisin %s" % [l.text, str(dessus)])
	for b: Button in r.find_children("BassinChoix_*", "Button", true, false):
		check(cadre.encloses(reel(b)), cle + " : ligne %s dans la fenêtre" % b.name)
		for l: Label in mots_de(b): check(reel(b).grow(1).encloses(reel(l)), cle + " : « %s » dans sa ligne" % l.text)
	if coupes >= 0: check(finis >= coupes, cle + " : %d texte(s) fini(s) par « … » (au moins %d)" % [finis, coupes])

## Club étranger au nom de bassin le plus long de tous les pays : la ligne « Recruteurs » et la fenêtre tiennent.
func etranger() -> void:
	etat().erase("bassin_fenetre")
	app._command("new_career", {"mode": "world-champ", "club": CLUB_ETRANGER})
	await attendre()
	if not await Flow.settle_club_meetings(app, self, check): return
	app.coach.close()
	app._navigate("Centre"); await settle(12)
	var contexte: Dictionary = app.model.clubLife.academyPathways.get("context", {}).duplicate()
	contexte.confirmed = true
	app._command("academy_activate", contexte)
	await attendre()
	check(pays() is Dictionary and pays().vise == null, "étranger : carrière neuve, tout le pays")
	if not pays() is Dictionary: return
	var d: Dictionary = pays()
	var code := str(d.bassin).get_slice(":", 0)
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../engine/berceaux.json")))
	var record := 0
	var pays_record := ""
	if table is Dictionary:
		for k: String in table.pays:
			for b: Dictionary in table.pays[k].bassins:
				if str(b.nom).length() > record: record = str(b.nom).length(); pays_record = k
	var long := ""
	var long_autre := ""
	for b: Dictionary in d.bassins:
		if not str(b.id).begins_with(code + ":"): continue
		if long.is_empty() or str(b.nom).length() > str(bassin(long).nom).length(): long = str(b.id)
		if str(b.id) != str(d.bassin) and (long_autre.is_empty() or str(b.nom).length() > str(bassin(long_autre).nom).length()): long_autre = str(b.id)
	check(pays_record == code and str(bassin(long).nom).length() == record, "étranger : le pays du club %d (%s) porte le nom de bassin le plus long (%d, record %d en %s)" % [CLUB_ETRANGER, code, str(bassin(long).get("nom", "")).length(), record, pays_record])
	print("BASSINS étranger : ", code, " long=", bassin(long).nom, " autre=", bassin(long_autre).nom)
	var cibles: Array = [long] if long == long_autre else [long, long_autre]
	for combo: Array in [[Vector2i(1920, 1080), "1080"], [Vector2i(1280, 720), "720"]]:
		var cle := "étranger " + str(combo[1])
		await taille(combo[0])
		if pays().vise != null:
			app._command("bassin_recrutement", {"bassin": null})
			await attendre()
		etat().erase("bassin_fenetre")
		degager()
		await onglet("Générations")
		await geometrie_tuile(cle + " départ", "Tout le pays")
		for id: String in cibles:
			var nom := str(bassin(id).nom)
			degager()
			await cliquer("BassinOuvrir")
			await settle(20)
			await geometrie_fenetre(cle + " avant " + id)
			await choisir(cle + " " + id, id)
			await geometrie_fenetre(cle + " choisi " + id)
			if id == long: await capture("B-etranger-%s-choisi" % combo[1])
			await echap()
			check(found(PANNEAU) == null, cle + " : fenêtre fermée")
			await geometrie_tuile(cle + " choisi " + id, nom)
			if id == long: await capture("B-etranger-%s-generations-choisi" % combo[1])
		# Nom démesuré (trois fois le plus long) : la fenêtre plafonne à la largeur de l'écran, le nom finit par « … »
		# dans l'en-tête, la légende de la barre et sa ligne ; la ligne « Recruteurs » le coupe aussi.
		var vise := bassin(visee())
		var vrai := str(vise.nom)
		vise.nom = vrai + " " + vrai + " " + vrai
		await onglet("Générations")
		await geometrie_tuile(cle + " nom démesuré", str(vise.nom))
		var choix := found("BassinTuileChoix") as Label
		check(choix != null and choix.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS, cle + " : nom démesuré fini par « … » sur la ligne « Recruteurs »")
		degager()
		await cliquer("BassinOuvrir")
		await settle(20)
		await geometrie_fenetre(cle + " nom démesuré", 3)
		await echap()
		vise.nom = vrai
		await onglet("Générations")
		await geometrie_tuile(cle + " nom rendu", vrai)

## La ligne « Recruteurs » de l'onglet Générations.
func ligne_recruteurs(cle: String, nom: String) -> void:
	var b := found("BassinOuvrir") as Button
	check(b != null and b.is_visible_in_tree(), cle + " : ligne « Recruteurs »")
	if b == null: return
	check(texte("BassinTuileChoix") == nom, cle + " : ligne « Recruteurs » sur %s (%s)" % [nom, texte("BassinTuileChoix")])
	check(reel(b).size.y >= 24.0, cle + " : ligne « Recruteurs » ≥ 24 px (%.1f)" % reel(b).size.y)
	check(ecran().encloses(reel(b)), cle + " : ligne « Recruteurs » dans l'écran")
	for c: Control in [b] + b.find_children("*", "Control", true, false): check(c.tooltip_text.is_empty(), cle + " : %s sans infobulle" % c.name)
	for l: Label in b.find_children("*", "Label", true, false):
		var px := float(l.get_theme_font_size("font_size")) * l.get_global_transform().get_scale().y
		check(px >= 12.0, cle + " : « %s » ≥ 12 px réels (%.1f)" % [l.text, px])

## La fenêtre ouverte sur le choix `choix` ("" : tout le pays).
func controles(cle: String, choix: String) -> void:
	var r := found(PANNEAU)
	check(r != null and r.is_visible_in_tree(), cle + " : fenêtre ouverte")
	if r == null: return
	var cadre := reel(r)
	var d: Dictionary = pays()
	check(ecran().encloses(cadre), cle + " : fenêtre entière dans l'écran " + str(cadre))
	var bas_onglets := 0.0
	for o: Control in app.find_children("CentreOnglet_*", "Button", true, false): bas_onglets = maxf(bas_onglets, reel(o).end.y)
	check(bas_onglets > 0.0 and cadre.position.y >= bas_onglets, cle + " : fenêtre sous la barre d'onglets (%.0f ≥ %.0f)" % [cadre.position.y, bas_onglets])
	var page: Control = r.get_parent().get_parent()
	check(absf(cadre.get_center().x - reel(page).get_center().x) <= 2.0, cle + " : fenêtre centrée sur le contenu")
	var voile := found("BassinFenetreVoile") as Button
	check(voile != null and (voile.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.a >= .8 and reel(voile).grow(1).encloses(reel(page)), cle + " : écran franchement assombri derrière")
	var croix := found("BassinFenetreFermer") as Button
	check(croix != null and reel(croix).size.y >= 24.0 and reel(croix).size.x >= 24.0 and cadre.encloses(reel(croix)), cle + " : ✕ ≥ 24 px dans la fenêtre")
	if croix != null:
		for e: String in ["normal", "hover", "focus"]:
			var s := croix.get_theme_stylebox(e) as StyleBoxFlat
			check(s != null and s.border_color in [Charte.IVOIRE, Charte.IVOIRE_3] and s.bg_color.a < .2, cle + " : ✕ en contour neutre (%s)" % e)
	var focus := root.gui_get_focus_owner()
	check(focus != null and (r == focus or r.is_ancestor_of(focus)), cle + " : focus clavier dans la fenêtre")
	# Liste : « Tout le pays » + tous les bassins, un seul choix marqué, prix du moteur, « Notre bassin ».
	var lignes: Array = r.find_children("BassinChoix_*", "Button", true, false)
	check(lignes.size() == (d.bassins as Array).size() + 1 and lignes.size() == 21, cle + " : tout le pays et vingt bassins (%d)" % lignes.size())
	var marques: Array = lignes.filter(func(b: Button): return b.get_meta("choisi", false))
	check(marques.size() == 1 and str(marques[0].name) == "BassinChoix_" + Bassin.cle(choix), cle + " : un seul choix marqué")
	var attendus := {"": "Gratuit"}
	for b: Dictionary in d.bassins: attendus[str(b.id)] = Bassin.V.euros(int(d.coutVise) if str(b.id) == choix else int(b.cout))
	var droites := {}
	for id: String in attendus:
		var b := r.find_child("BassinChoix_" + Bassin.cle(id), true, false) as Button
		check(b != null, cle + " : ligne " + id)
		if b == null: continue
		var prix := b.find_child("BassinPrix", true, false) as Label
		check(prix != null and prix.text == attendus[id], cle + " : prix de %s = prix du moteur (%s, attendu %s)" % [id, prix.text if prix != null else "", attendus[id]])
		check(reel(b).size.y >= 24.0, cle + " : ligne %s ≥ 24 px (%.1f)" % [id, reel(b).size.y])
		check(cadre.encloses(reel(b)), cle + " : ligne %s dans la fenêtre" % id)
		check((b.find_child("BassinNotre", true, false) != null) == (id == str(d.bassin)), cle + " : « Notre bassin » seulement sur le bassin du club (%s)" % id)
		if prix != null: droites[roundi(reel(prix).end.x)] = true
	var notre := r.find_child("BassinNotre", true, false) as Label
	check(notre != null and notre.text == "Notre bassin" and notre.get_theme_color("font_color") == Bassin.C_CLUB, cle + " : « Notre bassin » dans le vert du segment")
	check(droites.size() == 2, cle + " : prix alignés sur deux colonnes " + str(droites.keys()))
	for col in 2:
		var e := r.find_child("BassinEntete%d" % col, true, false) as Label
		check(e != null and e.text == "PAR SAISON" and droites.keys().any(func(x: int): return absf(x - reel(e).end.x) <= 2.0), cle + " : en-tête « Par saison » au-dessus des prix (colonne %d)" % col)
		if e != null:
			for b: Button in lignes: check(reel(e).end.y <= reel(b).position.y + 1.0, cle + " : en-tête au-dessus de " + str(b.name))
	# Bassins lointains : après les autres, derrière un filet.
	var filets: Array = r.find_children("BassinSeparateur", "", true, false)
	var lointains: Array = (d.bassins as Array).filter(func(b: Dictionary): return str(b.palier) == "lointain")
	check(filets.size() == 1 and not lointains.is_empty(), cle + " : un filet avant les bassins lointains (%d)" % filets.size())
	if filets.size() == 1:
		var yf := reel(filets[0] as Control).position.y
		var xf := reel(filets[0] as Control).position.x
		for b: Dictionary in d.bassins:
			var l := r.find_child("BassinChoix_" + Bassin.cle(str(b.id)), true, false) as Control
			if l == null or absf(reel(l).position.x - xf) > reel(l).size.x: continue
			check((reel(l).position.y > yf) == (str(b.palier) == "lointain"), cle + " : %s du bon côté du filet" % str(b.id))
	# Aperçu : choix, enfants du pays, prix, parts, trésorerie.
	check(texte("BassinApercuNom") == Bassin.nom(d, choix), cle + " : aperçu du choix en cours (%s)" % texte("BassinApercuNom"))
	check(texte("BassinApercuPrix") == attendus[choix], cle + " : prix par saison du choix (%s)" % texte("BassinApercuPrix"))
	var p: Array = d.parts["pays" if choix.is_empty() else ("club" if choix == str(d.bassin) else "autre")]
	var chez_nous := choix.is_empty() or choix == str(d.bassin)
	var parts: Array = ["%d%%" % (int(p[0]) + int(p[1])), "%d%%" % int(p[2])] if chez_nous else ["%d%%" % int(p[0]), "%d%%" % int(p[1]), "%d%%" % int(p[2])]
	var lues: Array = []
	for i in 3:
		if found("BassinPart%d" % i) != null: lues.append(sans_espace(texte("BassinPart%d" % i)))
	check(lues == parts, cle + " : parts des jeunes %s (attendu %s)" % [str(lues), str(parts)])
	var enfants := int(p[0]) + int(p[1]) if chez_nous else int(p[1])
	check(sans_espace(texte("BassinEnfants")) == "%d%%" % enfants and enfants == (55 if choix.is_empty() else (75 if choix == str(d.bassin) else 25)), cle + " : enfants du pays (%s)" % texte("BassinEnfants"))
	check(texte("BassinFinEtiquette") == "TRÉSORERIE FIN DE SAISON", cle + " : « Trésorerie fin de saison »")
	check(texte("BassinFin") == Bassin.argent(float(finance().finPrevue)), cle + " : trésorerie de fin de saison (%s, moteur %s)" % [texte("BassinFin"), Bassin.argent(float(finance().finPrevue))])
	check((found("BassinFinAvant") != null) == (not choix.is_empty()), cle + " : ancien montant seulement si le choix coûte")
	# Tout tient, tout se lit, rien ne s'explique au survol.
	for l: Label in r.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var px := float(l.get_theme_font_size("font_size")) * l.get_global_transform().get_scale().y
		check(px >= 12.0, cle + " : « %s » ≥ 12 px réels (%.1f)" % [l.text, px])
		var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		check(largeur <= l.size.x + 1.5, cle + " : « %s » entier (%.0f > %.0f)" % [l.text, largeur, l.size.x])
		check(cadre.grow(1).encloses(reel(l)), cle + " : « %s » dans la fenêtre" % l.text)
	for c: Control in r.find_children("*", "Control", true, false): check(c.tooltip_text.is_empty(), cle + " : %s sans infobulle" % c.name)
	# Aucun texte ne chevauche son voisin sur une même ligne de la liste.
	for b: Button in lignes:
		var mots: Array = b.find_children("*", "Label", true, false)
		mots.sort_custom(func(x: Label, y: Label): return reel(x).position.x < reel(y).position.x)
		for i in range(1, mots.size()): check(reel(mots[i - 1]).end.x <= reel(mots[i]).position.x + 1.0, cle + " : %s, textes sans chevauchement" % b.name)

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
	app._navigate("Centre"); await settle(12)
	var contexte: Dictionary = app.model.clubLife.academyPathways.get("context", {}).duplicate()
	contexte.confirmed = true
	app._command("academy_activate", contexte)
	await attendre()
	check(app.model.clubLife.academyPathways.get("active", false), "parcours activés")
	check(pays() is Dictionary and pays().vise == null and str(pays().bassin) == "FRA:toulousain", "carrière neuve : tout le pays, bassin du club")
	if not pays() is Dictionary: finish(); return
	var d0: Dictionary = pays()
	check((d0.bassins as Array).all(func(b: Dictionary): return b.has("palier") and int(b.get("cout", 0)) > 0 and not b.has("vivier")) and not d0.has("cout"), "moteur à jour : prix et palier par bassin, plus de vivier")
	check(str(bassin(str(d0.bassin)).get("palier", "")) == "club" and int(bassin(str(d0.bassin)).cout) < int(bassin(CIBLE).cout), "le bassin du club est le moins cher")
	var libre := float(finance().finPrevue)
	print("BASSINS finPrevue=", libre, " parts=", d0.parts, " club=", bassin(str(d0.bassin)), " cible=", bassin(CIBLE))
	for combo: Array in [[Vector2i(2560, 1440), "1440"], [Vector2i(1920, 1080), "1080"], [Vector2i(1280, 720), "720"]]:
		var cle := str(combo[1])
		await taille(combo[0])
		if pays().vise != null:
			app._command("bassin_recrutement", {"bassin": null})
			await attendre()
		check(pays().vise == null and is_equal_approx(float(finance().finPrevue), libre), cle + " : départ, tout le pays, gratuit")
		etat().erase("bassin_fenetre")
		degager()
		await onglet("Générations")
		await ligne_recruteurs(cle + " départ", "Tout le pays")
		check(found(PANNEAU) == null, cle + " : fenêtre fermée à l'arrivée")
		if cle == "1080": await capture("B-1080-generations")
		# Ouverture par un vrai clic.
		degager()
		await cliquer("BassinOuvrir")
		await settle(20)
		await controles(cle + " départ", "")
		await capture("B-%s-depart" % cle)
		await prix_non_compte(cle, "FRA:bearn")
		# Survol d'un autre bassin : l'aperçu se repeint (aucune bulle), puis revient au choix en cours.
		var autre := found("BassinChoix_bearn") as Button
		check(autre != null, cle + " : bassin Béarn")
		if autre != null:
			autre.mouse_entered.emit(); await settle(2)
			check(texte("BassinApercuNom") == "Béarn-Pays basque" and sans_espace(texte("BassinEnfants")) == "25%", cle + " : aperçu au survol (%s)" % texte("BassinApercuNom"))
			autre.mouse_exited.emit(); await settle(2)
			check(texte("BassinApercuNom") == "Tout le pays", cle + " : retour au choix en cours")
		# Viser un bassin : la commande part sans confirmation, la fenêtre reste ouverte sur le nouvel état.
		await choisir(cle + " choisi", CIBLE)
		check(int(pays().coutVise) == int(bassin(CIBLE).cout) and is_equal_approx(float(finance().finPrevue), libre - float(pays().coutVise)), cle + " : trésorerie de fin de saison moins le prix du bassin")
		await ligne_recruteurs(cle + " choisi", "Landes-Adour")
		await controles(cle + " choisi", CIBLE)
		check(root.gui_get_focus_owner() == found("BassinChoix_" + Bassin.cle(CIBLE)), cle + " : focus sur le choix après le clic")
		await capture("B-%s-choisi" % cle)
		# Viser son propre bassin : moins cher, 75 % d'enfants du pays.
		var notre := str(pays().bassin)
		await choisir(cle + " notre bassin", notre)
		check(int(pays().coutVise) == int(bassin(notre).cout) and is_equal_approx(float(finance().finPrevue), libre - float(pays().coutVise)), cle + " : trésorerie moins le prix de notre bassin")
		await ligne_recruteurs(cle + " notre bassin", Bassin.nom(pays(), notre))
		await controles(cle + " notre bassin", notre)
		if cle == "1080": await capture("B-1080-notre-bassin")
		# Retour à tout le pays : gratuit.
		await choisir(cle + " retour", "")
		check(int(pays().coutVise) == 0 and is_equal_approx(float(finance().finPrevue), libre), cle + " : tout le pays, gratuit, trésorerie d'origine")
		await ligne_recruteurs(cle + " retour", "Tout le pays")
		await controles(cle + " retour", "")
		# Échap ferme la fenêtre, et rien d'autre ; elle ne revient pas en repassant par l'onglet.
		await echap()
		check(found(PANNEAU) == null and found("BassinFenetre") == null, cle + " : Échap ferme la fenêtre")
		check(found("BassinOuvrir") != null and found("BassinOuvrir").is_visible_in_tree() and not etat().has("bassin_fenetre"), cle + " : Échap laisse l'onglet Générations")
		await onglet("Générations")
		check(found(PANNEAU) == null, cle + " : fenêtre fermée au retour sur l'onglet")
	# Carrière d'avant : ni ligne ni fenêtre, aux trois tailles.
	app.model.clubLife.erase("enfantsPays")
	for combo: Array in [[Vector2i(2560, 1440), "1440"], [Vector2i(1920, 1080), "1080"], [Vector2i(1280, 720), "720"]]:
		await taille(combo[0])
		for nom: String in ["Générations", "Filières"]:
			await onglet(nom)
			check(found("CentreOnglet_" + nom) != null and app.find_children("Bassin*", "", true, false).is_empty(), "%s %s : aucune trace sans enfantsPays" % [combo[1], nom])
	await etranger()
	finish()

func finish() -> void:
	print("BASSINS : %d contrôles, %d échec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
