extends SceneTree
## Bureau, direction artistique du 19/11/2026 (« Affiche et Gabi ») : tout ce qui a l'air cliquable ouvre quelque chose
## (un autre écran ou une fiche), aucune fenêtre ne s'ouvre sur un clic, l'or reste à Continuer, les couleurs viennent
## de la charte, le bandeau d'illustration reste voilé et mince, Gabi est un buste de 160 à 200 px.
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const Office = preload("res://ui/immersive08/office.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty(): quit(2); return
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func settle() -> void:
	for frame in 10: await process_frame

func wait_model(id: String) -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	check(not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok, "Réponse du vrai moteur " + id)
	await settle()

## Un lien du Bureau cliqué pendant que le moteur répond encore (fiche de club ouverte juste avant) est différé, pas
## suivi : on attend la réponse, quel que soit le temps qu'elle prend sur la machine de test.
func bureau() -> void:
	var limite := Time.get_ticks_msec() + 30000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	app._navigate("Bureau")
	await settle()
	if is_instance_valid(app.coach) and app.coach.has_method("close") and app.coach.expanded: app.coach.close()
	if is_instance_valid(app.coach): app.coach.fermer_bulle()
	await settle()

## Fenêtres ouvertes (hors la fenêtre racine) : AcceptDialog, ConfirmationDialog, PopupPanel, Window.
func fenetres() -> Array:
	return root.find_children("*", "Window", true, false).filter(func(w: Node): return (w as Window).visible)

func page() -> Control:
	return app.find_child("ImmersiveOffice", true, false) as Control

func ancre(nom: String) -> bool:
	return page() != null and page().find_child(nom, true, false) != null

## Boutons visibles et actifs du Bureau (la page seulement : la coque et Continuer sont ailleurs).
func boutons() -> Array[Button]:
	var liste: Array[Button] = []
	for b: Node in page().find_children("*", "Button", true, false):
		var bouton := b as Button
		if bouton.is_visible_in_tree() and not bouton.disabled: liste.append(bouton)
	return liste

func ouvre_quelque_chose() -> bool:
	return app.route != "Bureau" or app.management_ui.get("fiche_joueur") is Dictionary or app.get_meta("immersive08_full_player", false)

func cliquables(large: bool = true) -> void:
	await bureau()
	var noms: Array[String] = []
	for bouton in boutons(): noms.append(str(bouton.name))
	check(noms.size() >= 12, "Le Bureau offre beaucoup d'éléments cliquables (%d)" % noms.size())
	var a_un_match: bool = app.model.get("next") is Dictionary and not app.model.next.is_empty()
	for attendu in (["OfficePreparationAction", "OfficeSelectionAction"] if a_un_match else []) + ["OfficeSquadAction", "OfficeStandingsAction", "OfficeCalendarAction"] + (["OfficeInboxAction", "OfficeGroupAvailable", "OfficeGroupInjured"] if large else []):
		check(noms.has(attendu), "Élément cliquable présent : " + attendu)
	check(noms.any(func(n: String): return n.begins_with("OfficeStandingRow_")), "Chaque club du classement court est cliquable")
	if large:
		# Profil à suivre et résultats ne sont plus au Bureau large : la page tient sans défiler.
		check(not ancre("OfficeRecruitment") and not ancre("OfficeRecentResults"), "Ni profil à suivre ni résultats au Bureau large")
		# Les trois rangées (affiche, priorités / groupe, classement / courrier) tiennent à l'écran ; la carte « Premiers pas »
		# de Gabi (début de carrière seulement) peut s'ajouter dessous.
		for id in ["OfficeFixture", "OfficeDecisions", "OfficeStandings", "OfficeJournal", "GabiBureau"]:
			var bloc := page().find_child(id, true, false) as Control
			if bloc != null: check(bloc.get_global_rect().end.y <= app.body_scroll.get_global_rect().end.y + 2.0, "Le Bureau tient sans défiler : %s finit à %d / %d" % [id, bloc.get_global_rect().end.y, app.body_scroll.get_global_rect().end.y])
	# La frise « Prochains matchs » n'existe plus (30/11) : le prochain match reste cliquable par le badge de compétition de la carte (calendrier).
	if large: check(noms.has("OfficeCalendarAction") and (not a_un_match or ancre("OfficeFixtureCompetition")), "Chaque prochain match est cliquable")
	var messages: Array = app.model.get("messages", [])
	if not messages.is_empty(): check(noms.any(func(n: String): return n.begins_with("OfficeJournalMessage")), "Chaque message du courrier est cliquable")
	var fenetres_de_base := fenetres().size()
	for nom in noms:
		# Hors match à venir, « Continuer » du Bureau fait avancer le temps : c'est une commande, pas un écran.
		if nom == "OfficePreparationAction" and not a_un_match: continue
		# La carte « Premiers pas » est celle de Gabi (masquer, objectif suivant) : hors du périmètre des éléments du Bureau.
		if nom.begins_with("GabiPremiersPas"): continue
		await bureau()
		var bouton := page().find_child(nom, true, false) as Button
		if bouton == null or not bouton.is_visible_in_tree() or bouton.disabled: continue
		var avant := str(app.route)
		bouton.pressed.emit()
		await settle()
		# « Mon carnet → » (#1397, demande de Léo) est l'unique fenêtre voulue du Bureau large : le carnet de carrière. Accord
		# de Léo via le directeur, 30/11 : le contrôle attend cette fenêtre-là et la ferme, pour que les suivants restent exacts.
		if nom == "OpenCoachNotebook":
			var carnet := app.get_node_or_null("CoachNotebook") as Window
			check(carnet != null and carnet.visible and fenetres().size() == fenetres_de_base + 1, "« Mon carnet » ouvre le carnet de carrière, une seule fenêtre")
			if carnet != null:
				carnet.hide()
				carnet.queue_free()
			await settle()
			check(fenetres().size() <= fenetres_de_base, "Le carnet fermé ne laisse aucune fenêtre")
			continue
		check(fenetres().size() <= fenetres_de_base, "Aucune fenêtre ouverte par « %s »" % nom)
		var ouvert := ouvre_quelque_chose()
		# « Suivre le conseil » peut présélectionner sans quitter l'écran si Gabi n'a rien à proposer : alors le bouton n'existe pas.
		check(ouvert, "« %s » change d'écran ou ouvre une fiche (route %s → %s)" % [nom, avant, app.route])
		app.management_ui.erase("fiche_joueur")
		app.set_meta("immersive08_full_player", false)

## Charte finale : un seul APLAT doré par écran, et c'est Continuer (dessiné par la coque, hors de la page). La page du
## Bureau n'en porte aucun : les boutons Office* et Gabi sont des pilules à contour. Le texte doré (surtitres, attention)
## et l'anneau de focus doré restent permis.
func pas_d_or() -> void:
	await bureau()
	var aplats: Array[String] = []
	for noeud: Node in page().find_children("*", "Control", true, false):
		var controle := noeud as Control
		if controle == null or not controle.is_visible_in_tree(): continue
		for style_nom in ["panel", "normal", "hover", "pressed", "disabled"]:
			var style := controle.get_theme_stylebox(style_nom) as StyleBoxFlat
			if style != null and style.bg_color.a > .05 and (style.bg_color.is_equal_approx(Charte.OR) or style.bg_color.is_equal_approx(Charte.OR_VIF)):
				aplats.append(str(controle.name))
				break
	check(aplats.is_empty(), "Aucun aplat doré dans la page du Bureau (Continuer le porte seul) : " + str(aplats))
	var principal := page().find_child("OfficePreparationAction", true, false) as Button
	if principal != null and principal.is_visible_in_tree():
		var style := principal.get_theme_stylebox("normal") as StyleBoxFlat
		check(style != null and style.corner_radius_top_left >= 999, "Bureau : « Préparer » est une pilule (rayon 999)")
		check(style != null and style.bg_color.a < .05 and style.border_color.a > .05, "Bureau : « Préparer » est une pilule à contour, pas un aplat")

func bandeau_et_gabi() -> void:
	await bureau()
	var affiche := app.find_child("OfficeFixture", true, false) as Control
	var photo := app.find_child("OfficeFixturePhoto", true, false) as Control
	if photo != null:
		check(affiche != null and photo.get_global_rect().size.y <= 160.0 * app.size.y / 1080.0, "Bandeau d'illustration de 160 px au plus (%d px)" % photo.get_global_rect().size.y)
		check(app.find_child("OfficeFixtureVeil", true, false) != null, "Bandeau d'illustration voilé")
	var figure := app.find_child("GabiBureauFigure", true, false) as Control
	if figure != null:
		var haut := figure.get_global_rect().size.y
		check(haut >= 150.0 * app.size.y / 1080.0 and haut <= 205.0 * app.size.y / 1080.0, "Buste de Gabi de 160 à 200 px (%d px)" % haut)
	# Règle de Léo (02/12/2026, accord via le directeur) : plus de bulle fixe ; la bulle du conseil s'ouvre d'un vrai clic
	# sur Gabi en pied (même contrôle de couleur, sur la bulle ouverte).
	check(app.find_child("GabiBureauBulle", true, false) == null, "Plus de bulle fixe au Bureau (seul Gabi)")
	# Un seul Gabi : pendant les premiers pas, Gabi en pied est masqué (le guidage parle) ; on masque les pas pour le cliquer.
	var pas_masques := false
	if figure != null and not figure.is_visible_in_tree():
		load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
		pas_masques = true
		await bureau()
		figure = app.find_child("GabiBureauFigure", true, false) as Control
	if figure != null:
		for pressed in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = pressed
			ev.position = root.get_final_transform() * figure.get_global_rect().get_center(); ev.global_position = ev.position
			root.push_input(ev)
			await process_frame
		await settle()
	var bulle := app.coach._bulle as Control
	check(bulle != null and bulle.visible, "Clic sur Gabi : sa bulle s'ouvre")
	if bulle != null and bulle.visible:
		var fond := bulle.get_theme_stylebox("panel") as StyleBoxFlat
		# Couleur A des bulles de Gabi (crème façon BD) : accord « Léo via le directeur, 02/12 » ; seule la valeur attendue change.
		check(fond != null and fond.bg_color.is_equal_approx(Charte.PAPIER), "Bulle de Gabi en crème (papier)")
	app.coach.fermer_bulle()
	if pas_masques:
		load("res://guide/gabi_premiers_pas.gd").remettre(app.coach.profile)
		await bureau()
	if app.model.get("next") is Dictionary and not app.model.next.is_empty(): check(ancre("OfficeFaceAFace"), "Face-à-face chiffré des deux clubs présent")

## Carte du prochain match (accord de Léo via le directeur, 30/11) : « Préparer le match » et « Dossier adverse » tiennent
## entiers dans la carte, au-dessus de la bande des résultats, sans se chevaucher ; la carte est aux couleurs franches de
## l'adversaire (jamais un gris, nettement distincte du fond de page) ; le classement ne perd aucun club sans le dire.
func carte_et_classement(taille: Vector2i) -> void:
	root.size = taille
	await settle()
	await bureau()
	var nom := "%dx%d" % [taille.x, taille.y]
	var carte := page().find_child("OfficeFixture", true, false) as Control if page() != null else null
	var a_un_match: bool = app.model.get("next") is Dictionary and not app.model.next.is_empty()
	check(carte != null and a_un_match, "%s : carte du prochain match affichée" % nom)
	if carte == null or not a_un_match: return
	lignes_du_haut(nom)
	var cadre := carte.get_global_rect().grow(1.0)
	var bande := page().find_child("OfficeFaceAFace", true, false) as Control
	var rects: Array[Rect2] = []
	for id in ["OfficePreparationAction", "OfficeOpponentFileAction"]:
		var bouton := page().find_child(id, true, false) as Button
		check(bouton != null and bouton.is_visible_in_tree(), "%s : bouton %s présent" % [nom, id])
		if bouton == null: continue
		var r := bouton.get_global_rect()
		check(cadre.encloses(r), "%s : %s entier dans la carte (%s dans %s)" % [nom, id, r, cadre])
		if bande != null: check(r.end.y <= bande.get_global_rect().position.y + .5, "%s : %s au-dessus de la bande des résultats (%d > %d)" % [nom, id, r.end.y, bande.get_global_rect().position.y])
		for autre in rects: check(not autre.intersects(r), "%s : %s ne chevauche pas l'autre bouton" % [nom, id])
		rects.append(r)
	var style := carte.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		var fond := style.bg_color
		check(fond.s >= .2, "%s : carte aux couleurs de l'adversaire, pas un gris (saturation %.2f)" % [nom, fond.s])
		check(Charte.contraste(fond, Charte.FOND) >= 3.0, "%s : carte nettement distincte du fond de page (contraste %.2f)" % [nom, Charte.contraste(fond, Charte.FOND)])
	var classement := page().find_child("OfficeStandings", true, false) as Control
	if classement != null:
		var lignes := classement.find_children("OfficeStandingRow_*", "Button", true, false).size()
		var masques := 0
		for trou: Node in classement.find_children("OfficeStandingsGap_*", "Button", true, false): masques += int(trou.get_meta("masques", 0))
		var total := 0
		for league: Dictionary in app.model.get("leagues", []):
			if league.get("id") == app.model.get("meta", {}).get("leagueId"): total = league.get("rows", []).size()
		if total > 0: check(lignes + masques == total, "%s : chaque club du classement est affiché ou compté dans « … +N » (%d + %d / %d)" % [nom, lignes, masques, total])
		# Accord de Léo via le directeur (30/11) : aucun club d'une zone (qualification, barrage, relégation) caché, ni notre
		# club, ni l'adversaire, ni le premier ; dès 1366 × 768, aucun club caché du tout.
		var Zones: Script = load("res://ui/immersive08/standings_zones.gd")
		var G: Script = load("res://ui/game_skin.gd")
		var adverse: Variant = app.model.next.get("away", {}).get("id") if app.model.next.get("home", {}).get("id") == app.model.club.get("id") else app.model.next.get("home", {}).get("id")
		var caches: Array[String] = []
		for league: Dictionary in app.model.get("leagues", []):
			if league.get("id") != app.model.get("meta", {}).get("leagueId"): continue
			var rangs: Array = league.get("rows", [])
			for i in rangs.size():
				var ligne: Dictionary = rangs[i]
				if classement.find_child("OfficeStandingRow_" + str(G.n(ligne.get("id", ""))), true, false) != null: continue
				caches.append(str(ligne.get("name", ligne.get("id", ""))))
				check(Zones.of(ligne).is_empty(), "%s : club de zone jamais caché (%s)" % [nom, str(ligne.get("name", ""))])
				check(i > 0 and ligne.get("id") != app.model.club.get("id") and ligne.get("id") != adverse, "%s : premier, notre club et l'adversaire toujours visibles (%s caché)" % [nom, str(ligne.get("name", ""))])
		if taille.y >= 768: check(caches.is_empty(), "%s : aucun club caché derrière « … +N » (%s)" % [nom, ", ".join(caches)])
	# Les (i) de mini-fiche : zone cliquable d'au moins 24 px réels, 720p compris (accord de Léo via le directeur, 30/11).
	for info: Node in page().find_children("CarteJoueurInfo_*", "Control", true, false):
		var icone := info as Control
		if not icone.is_visible_in_tree(): continue
		var zone := icone.get_node_or_null("CarteJoueurInfoZone") as Control
		var cote := icone.size * icone.get_global_transform_with_canvas().get_scale()
		if zone != null: cote = cote.max(zone.size * zone.get_global_transform_with_canvas().get_scale())
		check(minf(cote.x, cote.y) >= 24.0, "%s : (i) %s cliquable sur au moins 24 px (%.1f × %.1f)" % [nom, icone.name, cote.x, cote.y])

## Encre réelle d'une ligne en Anton : du haut des capitales (accent compris, É/Û à 2254/2048 du corps, sinon 1776/2048)
## à la ligne de base (rondes : 16/2048 dessous), sur la largeur du texte.
func encre_anton(label: Label) -> Rect2:
	var police: Font = label.get_theme_font("font")
	var corps := label.get_theme_font_size("font_size")
	var echelle := label.get_global_transform_with_canvas().get_scale()
	var r := label.get_global_rect()
	var base := r.position.y + police.get_ascent(corps) * echelle.y
	var accent := RegEx.create_from_string("[ÉÈÊËÛÙÔÎÏÀÂ]").search(label.text) != null
	var haut := corps * (2254.0 if accent else 1776.0) / 2048.0 * echelle.y
	var large := police.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x * echelle.x
	var x := r.position.x
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: x += (r.size.x * echelle.x - large) / 2.0
	elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: x += r.size.x * echelle.x - large
	return Rect2(x, base - haut, large, haut + corps * 16.0 / 2048.0 * echelle.y)

## Accord de Léo via le directeur (30/11) : les trois lignes du haut de la carte (pastille de compétition, « JOURNÉE … ·
## PROCHAIN MATCH », date) ne se chevauchent ni ne se touchent (au moins 1 px entre leurs encres).
func lignes_du_haut(nom: String) -> void:
	var badge := page().find_child("OfficeFixtureCompetition", true, false) as Control
	var journee := page().find_child("OfficeFixtureCaption", true, false) as Label
	var date := page().find_child("OfficeFixtureDate", true, false) as Label
	check(badge != null and journee != null and date != null, "%s : pastille, journée et date présentes en haut de la carte" % nom)
	if badge == null or journee == null or date == null: return
	var zones := {"pastille": badge.get_global_rect(), "journée": encre_anton(journee), "date": encre_anton(date)}
	var cles: Array = zones.keys()
	for i in cles.size():
		for j in range(i + 1, cles.size()):
			var a: Rect2 = zones[cles[i]]
			var b: Rect2 = zones[cles[j]]
			check(not a.grow(1.0).intersects(b), "%s : %s et %s du haut de la carte sans chevauchement ni contact (%s / %s)" % [nom, cles[i], cles[j], a, b])

## Teintes de la carte pour des paires de clubs réelles du jeu (couleurs du monde) : adversaire aux couleurs proches des
## nôtres (Meadowbridge contre Alder Fen), adversaire ardoise (Greycliff), bleu profond, gris neutre : jamais un gris,
## contraste ≥ 3 avec le fond de page et encre lisible (≥ 3).
func teintes_carte() -> void:
	var Affiche: Script = load("res://ui/immersive08/office_affiche.gd")
	var nous := {"club": {"color": "#844b46", "color2": "#d4b340"}}
	for eux: Dictionary in [{"color": "#a46e44", "color2": "#1b1d20"}, {"color": "#496b69", "color2": "#1b1d20"}, {"color": "#1e3a8a", "color2": "#1b1d20"}, {"color": "#596368", "color2": "#596368"}, {"color": "#d4b340", "color2": "#1b1d20"}]:
		var t: Dictionary = Affiche._teintes(nous, eux)
		var fond: Color = t.fond
		check(fond.s >= .2, "Carte contre %s : couleur franche, pas un gris (saturation %.2f)" % [eux.color, fond.s])
		check(Charte.contraste(fond, Charte.FOND) >= 3.0, "Carte contre %s : nettement distincte du fond de page (%.2f)" % [eux.color, Charte.contraste(fond, Charte.FOND)])
		check(Charte.contraste(t.encre, fond) >= 3.0, "Carte contre %s : texte lisible (%.2f)" % [eux.color, Charte.contraste(t.encre, fond)])
		check(not Charte._proche_de_l_or(fond), "Carte contre %s : jamais dorée" % eux.color)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	await wait_model("snapshot initial")
	var accepte: bool = app._command("new_career", {"club": 0, "mode": "world-champ"})
	check(accepte, "Commande publique new_career")
	await wait_model("new_career")
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED
	await ContextualFlow.settle_club_meetings(app, self, check)
	await bureau()
	check(page() != null, "Le Bureau de la DA est affiché")
	await cliquables()
	await pas_d_or()
	await bandeau_et_gabi()
	teintes_carte()
	# Bureau étroit (< 1600 px) : plus aucune fenêtre, tout ce qui a l'air cliquable ouvre quelque chose, pas d'aplat doré.
	root.size = Vector2i(1280, 720)
	await settle()
	await cliquables(false)
	await pas_d_or()
	var interdits: Array[String] = []
	for nom in ["OfficeManagerPlanning"]:
		if ancre(nom): interdits.append(nom)
	check(interdits.is_empty(), "Le Bureau étroit n'ouvre plus de fenêtre planning : " + str(interdits))
	# « Mon carnet → » est désormais dans le bloc Saison à toutes les tailles (30/11).
	check(ancre("OpenCoachNotebook"), "Le lien « Mon carnet » existe aussi au Bureau étroit")
	# Jour du premier match (carte complète) : boutons de la carte et classement, de 1920 à 1280.
	check(await ContextualFlow.prepare_match_day(app, self, check), "Jour du premier match atteint")
	for taille in [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1440, 900), Vector2i(1366, 768), Vector2i(1280, 720)]: await carte_et_classement(taille)
	# Après un match joué (bande des derniers résultats présente, haut de carte resserré) : les trois lignes du haut.
	var semaine := int(app.model.get("meta", {}).get("week", -1))
	if await ContextualFlow.play_to_result(app, self, check) and await ContextualFlow.finish_match_week(app, self, check, semaine) and await ContextualFlow.prepare_match_day(app, self, check):
		for taille in [Vector2i(1920, 1080), Vector2i(1440, 900), Vector2i(1366, 768), Vector2i(1280, 720)]:
			root.size = taille
			await settle()
			await bureau()
			if page() != null and page().find_child("OfficeFixture", true, false) != null: lignes_du_haut("%dx%d après un match" % [taille.x, taille.y])
	print("BUREAU DA : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop(); app.queue_free(); await settle()
	quit(0 if failures.is_empty() else 1)
