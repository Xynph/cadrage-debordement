extends SceneTree
## Bureau C2 (choix de Léo du 08/12/2026, « C2 mais remets l'image de fond ») : quatre colonnes, grand terrain du XV,
## une page sans défilement ni texte coupé de 2560 × 1440 à 1280 × 720 (noms longs compris), corps de 12 px réels au
## moins, cibles de 24 px, chaque élément cliquable ouvre SA destination, le survol se voit (ligne allumée, anneau et
## étiquette de destination sur le terrain), et les états de carrière : premiers pas, jour de match, match en cours,
## après un match, sans prochain match, intersaison, amical. Vraie interface Godot + vrai moteur, carrière Monde.
const Charte = preload("res://ui/charte.gd")
const Canvas = preload("res://ui/immersive08/office_canvas.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1440, 900), Vector2i(1280, 720)]
## Noms longs plausibles : club de 29 caractères, nom de famille composé de 13 lettres.
const NOM_CLUB_LONG := "Olympique Saint-Barthélemy XV"
const NOM_JOUEUR_LONG := "Jean-Baptiste Etcheberrigaray"
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty():
		quit(2)
		return
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for frame in 10: await process_frame

## Attend le moteur libre (réponse reçue), puis quelques images.
func moteur_libre() -> void:
	var limite := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	await settle()

func wait_model(id: String) -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	check(not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok, "Réponse du vrai moteur " + id)
	await settle()

func page() -> Control:
	return app.find_child("ImmersiveOffice", true, false) as Control

func bureau() -> void:
	app.management_ui.erase("fiche_joueur")
	app.set_meta("immersive08_full_player", false)
	app._navigate("Bureau")
	await settle()
	if is_instance_valid(app.coach) and app.coach.has_method("close") and app.coach.expanded: app.coach.close()
	if is_instance_valid(app.coach): app.coach.fermer_bulle()
	await settle()

func boutons() -> Array[Button]:
	var liste: Array[Button] = []
	if page() == null: return liste
	for b: Node in page().find_children("*", "Button", true, false):
		var bouton := b as Button
		if bouton.is_visible_in_tree() and not bouton.disabled: liste.append(bouton)
	return liste

# ------------------------------------------------------------------------------------------------------------------
# Mise en page : une page, rien hors de l'écran, aucun texte coupé, 12 px réels, cibles de 24 px.
# ------------------------------------------------------------------------------------------------------------------

## Même règle que le tour des écrans (tools/ecrans-filmes/visite.gd) : libellé plus large que sa place, lignes masquées.
static func texte_coupe(l: Label) -> bool:
	if l.size.x < 4.0 or l.text.strip_edges().is_empty(): return false
	if l.autowrap_mode != TextServer.AUTOWRAP_OFF: return l.get_line_count() > l.get_visible_line_count()
	if not l.clip_text and l.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING: return false
	var police: Font = l.get_theme_font("font")
	if police == null: return false
	var style: StyleBox = l.get_theme_stylebox("normal")
	var marge := style.get_minimum_size().x if style != null else 0.0
	var texte := l.text.to_upper() if l.uppercase else l.text
	return police.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x - marge + 1.0

## Texte réellement plus large que la carte qui le porte (débordement sans coupe).
static func texte_hors_carte(l: Label, carte: Control) -> bool:
	if carte == null or l.text.strip_edges().is_empty(): return false
	return not carte.get_global_rect().grow(2.0).encloses(l.get_global_rect())

func carte_de(c: Control) -> Control:
	# Le bloc (enfant direct de la page) : les pastilles et étiquettes internes ne comptent pas comme cartes.
	var n: Node = c
	while n != null and n.get_parent() != page(): n = n.get_parent()
	return n as Control if n is Panel and n != c else null

func mise_en_page(nom: String) -> void:
	await bureau()
	check(page() != null, "%s : Bureau affiché" % nom)
	if page() == null: return
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value - barre.page <= 1.0, "%s : la page tient sans défiler (%.0f / %.0f)" % [nom, barre.max_value, barre.page])
	var vue: Rect2 = app.body_scroll.get_global_rect().grow(1.0)
	var hors: Array[String] = []
	var coupes: Array[String] = []
	var petits: Array[String] = []
	for n: Node in page().find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or c.size.y < 1.0: continue
		if not vue.encloses(c.get_global_rect()): hors.append("%s %s" % [c.name, c.get_global_rect()])
		if c is Label:
			var l := c as Label
			if texte_coupe(l) or texte_hors_carte(l, carte_de(l)): coupes.append("%s « %s »%s %s / %s" % [l.name, l.text.left(50), " (coupé)" if texte_coupe(l) else "", l.get_global_rect(), carte_de(l).get_global_rect() if carte_de(l) != null else Rect2()])
			var px := l.get_theme_font_size("font_size") * l.get_global_transform_with_canvas().get_scale().y
			if not l.text.strip_edges().is_empty() and px < 11.9: petits.append("%s « %s » %.1f px" % [l.name, l.text.left(30), px])
	check(hors.is_empty(), "%s : rien hors de l'écran %s (%d) %s" % [nom, vue, hors.size(), str(hors.slice(0, 5))])
	check(coupes.is_empty(), "%s : aucun texte coupé ni hors de sa carte (%d) %s" % [nom, coupes.size(), str(coupes.slice(0, 5))])
	check(petits.is_empty(), "%s : textes de 12 px réels au moins (%d) %s" % [nom, petits.size(), str(petits.slice(0, 5))])
	var etroits: Array[String] = []
	for b in boutons():
		var cote := b.size * b.get_global_transform_with_canvas().get_scale()
		if minf(cote.x, cote.y) < 23.5: etroits.append("%s %.0f×%.0f" % [b.name, cote.x, cote.y])
	check(etroits.is_empty(), "%s : cibles de 24 px au moins (%d) %s" % [nom, etroits.size(), str(etroits.slice(0, 5))])
	for id in ["OfficeAcces", "OfficeJournal", "OfficeXv", "OfficeStandings", "OfficeCalendar", "OfficeFixture", "OfficeGroup"]:
		check(page().find_child(id, true, false) != null, "%s : bloc %s présent" % [nom, id])
	# Terrain : ronds et étiquettes de noms de deux joueurs différents ne se chevauchent jamais.
	var pieces: Array[Control] = []
	for n: Node in page().find_children("OfficeXv*", "Control", true, false):
		var nom_n := str(n.name)
		if (nom_n.begins_with("OfficeXvNumero") or nom_n.begins_with("OfficeXvNom")) and (n as Control).is_visible_in_tree(): pieces.append(n as Control)
	for i in pieces.size():
		for j in range(i + 1, pieces.size()):
			var ni := str(pieces[i].name).trim_prefix("OfficeXvNumero").trim_prefix("OfficeXvNom")
			var nj := str(pieces[j].name).trim_prefix("OfficeXvNumero").trim_prefix("OfficeXvNom")
			if ni == nj: continue
			check(not pieces[i].get_global_rect().grow(-.5).intersects(pieces[j].get_global_rect().grow(-.5)), "%s : %s et %s ne se chevauchent pas sur le terrain" % [nom, pieces[i].name, pieces[j].name])
	# Blocs qui se chevauchent : jamais.
	var blocs: Array[Control] = []
	for n: Node in page().get_children():
		if n is Panel and str(n.name).begins_with("Office") and (n as Control).visible: blocs.append(n as Control)
	for i in blocs.size():
		for j in range(i + 1, blocs.size()):
			check(not blocs[i].get_global_rect().grow(-1.0).intersects(blocs[j].get_global_rect().grow(-1.0)), "%s : %s et %s ne se chevauchent pas" % [nom, blocs[i].name, blocs[j].name])

func toutes_tailles(etat: String) -> void:
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		await mise_en_page("%s %dx%d" % [etat, taille.x, taille.y])
	root.size = Vector2i(1920, 1080)
	await settle()

# ------------------------------------------------------------------------------------------------------------------
# Destinations : chaque élément cliquable ouvre la sienne.
# ------------------------------------------------------------------------------------------------------------------

## Joueur attendu derrière une case du terrain ou du banc (numéro = place + 1), sinon "".
func joueur_du_numero(numero: int) -> String:
	for place: Dictionary in Canvas.feuille(app.model):
		if int(place.numero) == numero: return str(place.joueur.get("id", ""))
	return ""

## [route attendue, joueur attendu ("" : pas de fiche ; "*" : une fiche quelconque)] ; route "*" : tout autre écran.
func destination(nom: String) -> Array:
	var fixes := {"OfficeJournalPorte": "Réception", "OfficeActualitesPorte": "Classements", "OfficeBudgetPorte": "Finances",
		"OfficeXvPorte": "Composition", "OfficeXvPlanDeJeu": "Plan de jeu", "OfficePreparationAction": "Préparation",
		"OfficeStandingsPorte": "Classements", "OfficeCalendarPorte": "Calendrier", "OfficeMesJoueursPorte": "Effectif",
		"OfficeFixturePorte": "Calendrier", "OfficeFriseOuvrir": "Calendrier", "OfficePrecedemmentOuvrir": "Réception", "OfficeCalendarAction": "Calendrier", "OfficeStandingsAction": "Classements",
		"OfficeLiveOpen": "Match", "OfficeGroupPorte": "Effectif", "OfficeTrainingPorte": "Préparation", "OfficeClubPorte": "Club",
		"OfficeClubRecrutement": "Recrutement", "OfficeClubOffres": "Recrutement", "OfficeClubContrats": "Effectif",
		"OfficeClubDirection": "Club", "OfficeClubVestiaire": "Vestiaire", "OfficeClubFormation": "Formation", "OfficeClubSelections": "Sélections"}
	if nom == "OfficeInfirmeriePlus": return ["Effectif", ""]
	if fixes.has(nom): return [fixes[nom], ""]
	if nom == "OpenCoachNotebook": return ["Bureau", ""]
	if nom.begins_with("OfficeAcces"): return [nom.trim_prefix("OfficeAcces"), ""]
	if nom.begins_with("OfficeJournalMessage"): return ["Réception", ""]
	if nom.begins_with("OfficeActu"): return ["Classements", ""]
	if nom.begins_with("OfficeBudget"): return ["Finances", ""]
	if nom.begins_with("OfficeJourSeance"): return ["Préparation", ""]
	if nom.begins_with("OfficeXvJoueur"): return ["Effectif", joueur_du_numero(int(nom.trim_prefix("OfficeXvJoueur")))]
	if nom.begins_with("OfficeXvBanc"): return ["Effectif", joueur_du_numero(int(nom.trim_prefix("OfficeXvBanc")))]
	if nom.begins_with("OfficeStat") or nom.begins_with("OfficeInfirmerie"): return ["Effectif", "*"]
	if nom.begins_with("OfficeStandingRow_") or nom.begins_with("OfficeCalendrier") or nom in ["OfficeOpponentFileAction", "OfficeOpponentForm"]: return ["*", ""]
	return []

func destinations(etat: String) -> void:
	await bureau()
	var noms: Array[String] = []
	for b in boutons(): noms.append(str(b.name))
	check(noms.size() >= 30, "%s : le Bureau est très cliquable (%d éléments)" % [etat, noms.size()])
	for nom in noms:
		if nom.begins_with("GabiPremiersPas"): continue
		var attendu := destination(nom)
		check(not attendu.is_empty(), "%s : « %s » a une destination connue" % [etat, nom])
		if attendu.is_empty(): continue
		await bureau()
		var bouton := page().find_child(nom, true, false) as Button if page() != null else null
		if bouton == null or not bouton.is_visible_in_tree(): continue
		# En rendu logiciel (CI) le rafraîchissement du Bureau peut encore tourner : on clique moteur libre, puis on attend la fiche
		# attendue (le clic pendant une requête a son propre contrôle, clic_pendant_requete).
		await moteur_libre()
		app.selected_player = ""
		bouton.pressed.emit()
		await settle()
		await moteur_libre()
		if not str(attendu[1]).is_empty():
			var limite := Time.get_ticks_msec() + 10000
			while str(app.selected_player).is_empty() and Time.get_ticks_msec() < limite: await process_frame
		# « Mon carnet → » (#1397) : l'unique fenêtre voulue du Bureau, le carnet de carrière ; refermée aussitôt.
		if nom == "OpenCoachNotebook":
			var carnet := app.get_node_or_null("CoachNotebook") as Window
			check(carnet != null and carnet.visible, "%s : « Mon carnet » ouvre le carnet de carrière" % etat)
			if carnet != null:
				carnet.hide()
				carnet.queue_free()
			await settle()
			continue
		var route := str(app.route)
		# Rencontre jouée : sa page se pose sur le Bureau sans le quitter (navigation_controller « superposee »).
		var posee := app.get_node_or_null("FenetreRencontrePage")
		var rencontre_posee := nom.begins_with("OfficeCalendrier") and posee != null and posee.has_meta(&"superposee")
		if str(attendu[0]) == "*": check(route != "Bureau" or rencontre_posee, "%s : « %s » ouvre un autre écran (%s)" % [etat, nom, route])
		else: check(route == str(attendu[0]), "%s : « %s » ouvre %s (ouvert : %s)" % [etat, nom, attendu[0], route])
		var joueur := str(attendu[1])
		if joueur == "*": check(not str(app.selected_player).is_empty() and app.get_meta("immersive08_full_player", false), "%s : « %s » ouvre une fiche de joueur" % [etat, nom])
		elif not joueur.is_empty(): check(str(app.selected_player) == joueur and app.get_meta("immersive08_full_player", false), "%s : « %s » ouvre la fiche de son joueur (%s / %s)" % [etat, nom, app.selected_player, joueur])
		check(root.find_children("*", "Window", true, false).filter(func(w: Node): return (w as Window).visible).is_empty(), "%s : « %s » n'ouvre aucune fenêtre" % [etat, nom])

# ------------------------------------------------------------------------------------------------------------------
# Clic pendant une requête du moteur : la fiche cliquée s'ouvre à la réponse, un clic ultérieur l'emporte.
# ------------------------------------------------------------------------------------------------------------------

## Lance une vraie requête depuis le Bureau, puis clique dans la même image, moteur occupé.
func clics_pendant_requete(noms: Array) -> void:
	await bureau()
	await moteur_libre()
	var cibles: Array[Button] = []
	for nom: String in noms: cibles.append(page().find_child(nom, true, false) as Button)
	check(not cibles.has(null), "Requête en cours : %s présents sur le Bureau" % str(noms))
	if cibles.has(null): return
	app.selected_player = ""
	app.set_meta("immersive08_full_player", false)
	check(app._command("snapshot") and app.waiting, "Requête en cours : le moteur est occupé au moment du clic")
	for bouton in cibles:
		bouton.pressed.emit()
	await moteur_libre()

func clic_pendant_requete() -> void:
	await bureau()
	var bancs: Array[String] = []
	for b in boutons():
		if str(b.name).begins_with("OfficeXvBanc"): bancs.append(str(b.name))
	check(bancs.size() >= 2, "Requête en cours : le banc du Bureau est affiché (%d cases)" % bancs.size())
	if bancs.size() < 2: return
	var premier := joueur_du_numero(int(bancs[0].trim_prefix("OfficeXvBanc")))
	var second := joueur_du_numero(int(bancs[1].trim_prefix("OfficeXvBanc")))
	await clics_pendant_requete([bancs[0]])
	check(app.route == "Effectif" and str(app.selected_player) == premier and app.get_meta("immersive08_full_player", false), "Requête en cours : la fiche du joueur cliqué s'ouvre à la réponse (%s, joueur « %s » / « %s »)" % [app.route, app.selected_player, premier])
	# Le dernier clic l'emporte : autre joueur, puis autre écran.
	await clics_pendant_requete([bancs[0], bancs[1]])
	check(app.route == "Effectif" and str(app.selected_player) == second, "Requête en cours : le second joueur cliqué l'emporte (%s, « %s » / « %s »)" % [app.route, app.selected_player, second])
	await clics_pendant_requete([bancs[0], "OfficeXvPorte"])
	check(app.route == "Composition" and str(app.selected_player).is_empty(), "Requête en cours : un clic ultérieur ailleurs l'emporte (%s, joueur « %s »)" % [app.route, app.selected_player])

# ------------------------------------------------------------------------------------------------------------------
# Survol : la ligne s'allume ; sur le terrain, anneau et étiquette « Fiche de … ».
# ------------------------------------------------------------------------------------------------------------------

func souris(position: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = root.get_final_transform() * position
	ev.global_position = ev.position
	root.push_input(ev)
	await process_frame
	await process_frame

func survols(etat: String) -> void:
	await bureau()
	# Gabi en grand (GabiScene) arrête la souris sur sa figure et sa bulle : on le range (« Plus tard »), les premiers pas restent.
	var guidage: Control = app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.visible:
		guidage.call("remettre_a_plus_tard")
		await settle()
	var vus := 0
	for b in boutons():
		if str(b.name).begins_with("GabiPremiersPas"): continue
		await souris(b.get_global_rect().get_center())
		check(b.is_hovered(), "%s : survol de « %s » reconnu" % [etat, b.name])
		if str(b.name).begins_with("OfficeXvJoueur"):
			var numero := str(b.name).trim_prefix("OfficeXvJoueur")
			var anneau := page().find_child("OfficeXvSurvol" + numero, true, false) as Control
			var tag := page().find_child("OfficeXvDestination" + numero, true, false) as Control
			check(anneau != null and anneau.visible and tag != null and tag.visible, "%s : survol du n° %s : anneau et destination visibles" % [etat, numero])
			if tag != null:
				var texte := tag.find_children("*", "Label", true, false)
				check(not texte.is_empty() and str((texte[0] as Label).text).begins_with("Fiche de "), "%s : étiquette de destination « Fiche de … » au n° %s" % [etat, numero])
				check(app.body_scroll.get_global_rect().grow(1.0).encloses(tag.get_global_rect()), "%s : étiquette du n° %s entière à l'écran" % [etat, numero])
		else:
			# Retour commun des tuiles (ui/retour_tuile.gd) : voile crème qui monte au survol (80 ms).
			# Les liens « … → » gardent le survol des liens (texte doré, filet sous le texte).
			var retour := b.get_node_or_null("RetourTuile")
			if retour != null:
				await create_timer(.2).timeout
				await process_frame
			var lien := retour == null and b.flat and b.get_theme_color("font_hover_color") != b.get_theme_color("font_color") and b.get_theme_stylebox("hover") != b.get_theme_stylebox("normal")
			# Sans écran (CI), la position de souris du système reste à 0 : le retour se rallume puis s'éteint à l'image
			# suivante. On y vérifie qu'il est posé au premier survol et branché sur l'entrée de la souris.
			var branche := retour != null and DisplayServer.get_name() == "headless" and b.mouse_entered.is_connected(Callable(retour, "_entree"))
			check(lien or branche or (retour != null and float(retour.get("survol")) > .5),"%s : « %s » s'allume au survol (%s)" % [etat, b.name, retour.get("survol") if retour != null else "sans retour"])
		vus += 1
	await souris(Vector2(2, 2))
	for anneau: Node in page().find_children("OfficeXvSurvol*", "Control", true, false):
		check(not (anneau as Control).visible, "%s : anneau %s éteint quand la souris s'en va" % [etat, anneau.name])
	check(vus >= 30, "%s : survols vérifiés (%d)" % [etat, vus])
	# Aucune mini-fiche au survol d'un nom (règle de Léo, 25/11).
	check(app.find_child("MiniFiche*", true, false) == null, "%s : aucune mini-fiche au survol" % etat)
	if guidage != null and guidage.call("remis"):
		guidage.call("reprendre")
		await settle()

# ------------------------------------------------------------------------------------------------------------------
# États dessinés à partir d'une copie du modèle (le moteur n'est pas modifié) : noms longs, sans prochain match,
# intersaison, amical. Le modèle réel est remis après chaque état.
# ------------------------------------------------------------------------------------------------------------------

func avec_modele(etat: String, modifier: Callable, controle: Callable = Callable()) -> void:
	var reel: Dictionary = app.model
	var copie: Dictionary = reel.duplicate(true)
	modifier.call(copie)
	app.model = copie
	await toutes_tailles(etat)
	if controle.is_valid(): await controle.call()
	app.model = reel
	await bureau()

func noms_longs(m: Dictionary) -> void:
	# Un nom très long par rangée du terrain (aile comprise), tous les remplaçants et le reste de l'effectif : 15 noms de
	# 15 lettres côte à côte ne tiennent pas en 1280 au corps minimal de 12 px sans couper (cas irréel).
	var courts: Array = []
	for place: Dictionary in Canvas.feuille(m):
		if int(place.slot) < 15 and not int(place.numero) in [2, 4, 7, 9, 11, 15] and not (place.joueur as Dictionary).is_empty(): courts.append(str(place.joueur.get("id", "")))
	for p: Dictionary in m.get("squad", []):
		if not str(p.get("id", "")) in courts: p.name = NOM_JOUEUR_LONG
	for league: Dictionary in m.get("leagues", []):
		for row: Dictionary in league.get("rows", []): row.name = NOM_CLUB_LONG
	for f: Dictionary in m.get("calendar", []):
		for cote in ["home", "away"]:
			if f.get(cote) is Dictionary and f[cote].get("id") != m.get("club", {}).get("id"): f[cote].name = NOM_CLUB_LONG
	if m.get("next") is Dictionary:
		for cote in ["home", "away"]:
			if m.next.get(cote) is Dictionary and m.next[cote].get("id") != m.get("club", {}).get("id"): m.next[cote].name = NOM_CLUB_LONG
	for message: Variant in m.get("messages", []):
		if message is Dictionary: message.subject = "Point complet sur la préparation physique de l'effectif et les échéances du mois"

## Neuf blessés : en petite fenêtre l'infirmerie ne les montre pas tous, la dernière ligne dit « +N ».
func infirmerie_pleine(m: Dictionary) -> void:
	var squad: Array = m.get("squad", [])
	for i in mini(9, squad.size()):
		if squad[i] is Dictionary: squad[i].injury = 2 + i

func controle_infirmerie() -> void:
	var liste: Array = Canvas.infirmerie(app.model)
	var lignes := page().find_children("OfficeInfirmerie*", "Button", true, false).filter(func(b: Node): return str(b.name) != "OfficeInfirmeriePlus")
	var plus := page().find_child("OfficeInfirmeriePlus", true, false) as Button
	var restants := int(str(plus.accessibility_name).get_slice(" ", 0)) if plus != null else 0
	check(liste.size() >= 9 and lignes.size() + restants == liste.size(), "Infirmerie 1280 : %d lignes + « +%d » = %d joueurs à suivre" % [lignes.size(), restants, liste.size()])
	check(lignes.size() == liste.size() or plus != null, "Infirmerie 1280 : « +N » quand la liste ne tient pas")

func sans_prochain_match(m: Dictionary) -> void:
	m.next = {}
	m.live = {}
	for f: Dictionary in m.get("calendar", []): f.played = true

func intersaison(m: Dictionary) -> void:
	m.next = {}
	m.live = {}
	m.calendar = []
	if m.get("calendarPlanning") is Dictionary: m.calendarPlanning.sessions = []

func amical(m: Dictionary) -> void:
	var prochain: Dictionary = load("res://ui/immersive08/projection.gd").next_fixture(m)
	if prochain.is_empty(): return
	prochain.competitionId = "amical"
	prochain.numero = 1
	prochain.total = 3
	for f: Dictionary in m.get("calendar", []):
		if f.get("id") == prochain.get("id"):
			f.competitionId = "amical"
			f.numero = 1
			f.total = 3

func controle_amical() -> void:
	await bureau()
	var date := page().find_child("OfficeFixtureDate", true, false) as Label if page() != null else null
	var texte := load("res://ui/competition_tag.gd").texte("amical", app.model) as String
	check(date != null and date.text.begins_with(texte + " 1/3"), "Amical : le prochain adversaire est marqué « %s 1/3 » (%s)" % [texte, date.text if date != null else "absent"])
	# Comme l'ancienne affiche : un amical n'a ni avant-match ni dossier adverse.
	for nom in ["OfficePreparationAction", "OfficeOpponentFileAction", "OfficeOpponentForm"]:
		check(page().find_child(nom, true, false) == null, "Amical : pas de %s" % nom)

func controle_sans_match() -> void:
	await bureau()
	check(page().find_child("OfficePreparationAction", true, false) == null, "Sans prochain match : pas de porte d'avant-match")
	check(page().find_child("OfficeCalendarAction", true, false) != null, "Sans prochain match : le bloc adversaire mène au calendrier")
	await destinations("Sans prochain match")

# ------------------------------------------------------------------------------------------------------------------

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_model("snapshot initial")
	check(app._command("new_career", {"club": 0, "mode": "world-champ"}), "Commande publique new_career")
	await wait_model("new_career")
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED
	await ContextualFlow.settle_club_meetings(app, self, check)
	await bureau()
	# 1. Début de carrière : la carte des premiers pas de Gabi est en tête.
	check(app.coach.premiers_pas_visibles() and page().find_child("GabiPremiersPasCarte", true, false) != null, "Début de carrière : carte des premiers pas en tête du Bureau")
	await toutes_tailles("Premiers pas")
	await destinations("Premiers pas")
	await clic_pendant_requete()
	await survols("Premiers pas")
	root.size = Vector2i(1280, 720)
	await settle()
	await destinations("Premiers pas 1280x720")
	await survols("Premiers pas 1280x720")
	root.size = Vector2i(1920, 1080)
	await settle()
	# 2. Noms longs, sans prochain match, intersaison, amical (copies du modèle).
	await avec_modele("Noms longs", noms_longs)
	await avec_modele("Sans prochain match", sans_prochain_match, controle_sans_match)
	await avec_modele("Intersaison", intersaison)
	await avec_modele("Amical", amical, controle_amical)
	await avec_modele("Infirmerie pleine", infirmerie_pleine, controle_infirmerie)
	# 3. Jour de match (porte d'avant-match), puis match en cours, puis après le match.
	check(await ContextualFlow.prepare_match_day(app, self, check), "Jour du premier match atteint")
	await bureau()
	check(page().find_child("OfficePreparationAction", true, false) != null, "Jour de match : porte d'avant-match présente")
	await toutes_tailles("Jour de match")
	await destinations("Jour de match")
	if await ContextualFlow.command_wait(app, self, check, "auto_lineup") and await ContextualFlow.command_wait(app, self, check, "begin_match"):
		await bureau()
		if app.route == "Bureau" and page() != null:
			check(page().find_child("OfficeLiveOpen", true, false) != null and page().find_child("OfficeLiveScore", true, false) != null, "Match en cours : score en direct et accès au match")
			await toutes_tailles("Match en cours")
			await destinations("Match en cours")
		else:
			print("BUREAU C2 : match en cours, le Bureau n'est pas accessible (route %s) : état non dessiné" % app.route)
		if await ContextualFlow.command_wait(app, self, check, "delegate") and app.model.get("live") is Dictionary and not app.model.live.is_empty():
			await ContextualFlow.command_wait(app, self, check, "finish_round")
		await ContextualFlow.settle_club_meetings(app, self, check)
		await toutes_tailles("Après le match")
		await destinations("Après le match")
	print("BUREAU C2 : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
