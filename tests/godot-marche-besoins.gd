extends SceneTree
## Marché entre clubs, variante C « Par besoin de poste » (tests/godot-marche-besoins.cjs).
const Flow = preload("helpers/contextual_flow.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Marche = preload("res://ui/immersive08/marche_entre_clubs.gd")
const Socle = preload("res://ui/immersive08/squad_socle.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_MARCHE_CAPTURES")
var taille := OS.get_environment("CD_MARCHE_RESOLUTION")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await wait_engine()
	return app.bridge.last_response_ok

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func shot(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	check(root.get_texture().get_image().save_png(capture_dir.path_join("%s-%s.png" % [name, taille])) == OK, "Capture " + name)

func press(name: String) -> bool:
	var bouton := node(name) as Button
	if bouton == null or bouton.disabled: return false
	bouton.pressed.emit()
	await wait_engine()
	return true

func lignes() -> Array:
	return app.root_content.find_children("InterclubLigne_*", "Button", true, false)

func ids() -> Array:
	return lignes().map(func(l: Node) -> String: return str(l.get_meta("player_id", "")))

func textes_visibles() -> Array:
	var sortie: Array = []
	for n: Node in app.root_content.find_children("*", "", true, false):
		if n is Label and (n as Label).is_visible_in_tree(): sortie.append((n as Label).text)
		elif n is Button and (n as Button).is_visible_in_tree(): sortie.append((n as Button).text)
		elif n is Control and (n as Control).is_visible_in_tree() and not (n as Control).tooltip_text.is_empty(): sortie.append((n as Control).tooltip_text)
	return sortie

func run() -> void:
	var largeur := int(taille) if int(taille) in [1280, 1920, 2560] else 1280
	root.size = Vector2i(largeur, {1280: 720, 1920: 1080, 2560: 1440}[largeur])
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	app.management_ui.erase("marche_entre_clubs")
	Pages.ouvrir(app, "interclub")
	await settle(12)
	await nos_postes()
	await sections_et_regles()
	await page_sans_defilement("ouverture")
	shot("marche-besoins")
	await hors_budget()
	await poste_et_age()
	await suivre_et_comparer()
	await sans_mutations()
	print("MARCHE_BESOINS ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if failures.size() > 0 else 0)

## Huit postes, besoin calculé sur l'effectif (deux aptes par maillot), Numéro 8 compté en 3e ligne, poste le plus urgent choisi.
func nos_postes() -> void:
	var panneau := node("InterclubNosPostes")
	check(panneau != null and panneau.is_visible_in_tree(), "Nos postes à gauche")
	var postes := Marche.postes(app)
	check(postes.size() == 8, "huit postes (%d)" % postes.size())
	var max_besoin := 0
	for g: Dictionary in postes: max_besoin = maxi(max_besoin, int(g.besoin))
	var choisi := ""
	for g: Dictionary in postes:
		var entree := node("InterclubPoste_" + str(g.cle).validate_node_name())
		check(entree != null and entree.find_child("InterclubPosteBesoin", true, false) != null, "poste %s : besoin affiché" % g.mot)
		if entree != null and bool(entree.get_meta("choisi", false)): choisi = str(g.cle)
	var urgent := ""
	for g: Dictionary in postes:
		if urgent.is_empty() and int(g.besoin) == max_besoin: urgent = str(g.cle)
	check(choisi == urgent, "poste au plus fort besoin choisi à l'ouverture (%s, attendu %s)" % [choisi, urgent])
	# Recompte indépendant : 3e ligne = maillots 6, 7 et 8.
	var troisieme := 0
	var huit := 0
	for p: Variant in app.model.get("squad", []):
		var n: Array = Socle.primary_numbers(p)
		if n.has(6) or n.has(7) or n.has(8): troisieme += 1
		if n.has(8): huit += 1
	var ligne3: Dictionary = postes.filter(func(g: Dictionary) -> bool: return str(g.cle) == "Troisième")[0]
	check(int(ligne3.n) == troisieme and huit > 0, "3e ligne : %d joueurs dont %d Numéro 8 (affiché %d)" % [troisieme, huit, int(ligne3.n)])
	check(not str(ligne3.lettres).is_empty() and not RegEx.create_from_string("\\d").search(str(ligne3.lettres)), "3e ligne : lettres du staff, aucun chiffre (%s)" % str(ligne3.lettres))

## Sections et règles du moteur sur chaque ligne affichée.
func sections_et_regles() -> void:
	check(node("InterclubSection_budget") != null, "section « Dans le budget »")
	var page: Dictionary = node("InterclubMarket").get_meta("page", {})
	check(int(page.get("lignes", 0)) >= 1, "lignes affichées (%s)" % str(page))
	var vus := 0
	for ligne: Node in lignes():
		var id := str(ligne.get_meta("player_id", ""))
		var p := Marche.candidat(app, id)
		var cle := id.validate_node_name()
		var offre: Button = null
		for b: Node in ligne.find_children("InterclubTransfertOffre", "Button", true, false): offre = b
		check(offre != null and offre.disabled == not bool(p.get("available", false)), "offre active seulement si le moteur l'accepte · " + str(p.get("name", "")))
		var pot := ligne.find_child("InterclubPotentiel_" + cle, true, false) as Control
		check(pot != null and str(pot.get_meta("lettre", "")) in ["?", "A+", "A", "B+", "B", "C+", "C", "D", "E", "F"] or (pot != null and not RegEx.create_from_string("\\d").search(str(pot.get_meta("lettre", "")))), "potentiel en une lettre ou « ? » · " + str(pot.get_meta("lettre", "") if pot else "absent"))
		var niv := ligne.find_child("InterclubNiveau_" + cle, true, false) as Control
		check(niv != null and not str(niv.get_meta("lettre", "")).contains("/"), "niveau en une seule lettre")
		var visage := ligne.find_children("*", "TextureRect", true, false).size()
		check(visage >= 1, "visage sur la ligne")
		var pre: Variant = p.get("preContract")
		if pre is Dictionary:
			var etat := ligne.find_child("InterclubEtat_" + cle, true, false) as Control
			check(etat != null, "pré-contrat : état sur la ligne")
			if etat != null and not bool(pre.get("available", false)) and not (pre.get("signed") is Dictionary) and T.jours_avant(app, pre.get("opens")) > 0:
				var mot := etat.find_child("*Texte", true, false) as Label
				check(etat.find_child("*Lien", true, false) == null and mot != null and mot.text.contains(T.date_courte(pre.get("opens"))), "pré-contrat avant l'ouverture : grisé, avec la date (%s)" % (mot.text if mot else "—"))
		# Rien ne se chevauche sur la ligne.
		var zones: Array = []
		for nom: String in ["InterclubNom_" + cle, "InterclubClub_" + cle, "InterclubNiveau_" + cle, "InterclubPotentiel_" + cle, "InterclubIndemnite_" + cle, "InterclubEtat_" + cle, "InterclubSuivre_" + cle, "InterclubComparer_" + cle]:
			var c := ligne.find_child(nom, true, false) as Control
			if c == null: continue
			var r := c.get_global_rect()
			if c is Label:
				var encre := minf(r.size.x, (c as Label).get_theme_font("font").get_string_size((c as Label).text, HORIZONTAL_ALIGNMENT_LEFT, -1, (c as Label).get_theme_font_size("font_size")).x)
				if (c as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: r.position.x = r.end.x - encre
				r.size.x = encre
			check((ligne as Control).get_global_rect().grow(1.0).encloses(r), "%s dans la ligne" % nom)
			for autre: Array in zones: check(not (autre[1] as Rect2).grow(-1.0).intersects(r.grow(-1.0)), "%s ne chevauche pas %s" % [nom, autre[0]])
			zones.append([nom, r])
		if offre != null:
			for z: Array in zones: check(not (z[1] as Rect2).grow(-1.0).intersects(offre.get_global_rect().grow(-1.0)), "offre ne chevauche pas " + str(z[0]))
		vus += 1
		if vus >= 12: break

func page_sans_defilement(contexte: String) -> void:
	var defile := app.body_scroll as ScrollContainer
	if defile != null:
		var barre := defile.get_v_scroll_bar()
		check(barre.max_value <= defile.size.y + 2.0, "%s : pas de défilement de page (%d > %d)" % [contexte, int(barre.max_value), int(defile.size.y)])
		var zone := defile.get_global_rect().grow(1.0)
		for nom: String in ["InterclubNosPostes", "InterclubPanneau", "InterclubPied", "InterclubRallonge", "InterclubFiltreAge_anciens", "InterclubLienAffaires", "InterclubLienRecherche", "InterclubWindow", "Transfert_commun_rallonge", "InterclubSearch"]:
			var c := node(nom)
			check(c != null and zone.encloses(c.get_global_rect()), "%s : %s visible en entier" % [contexte, nom])
		var sous := node("InterclubSousTitre")
		var lien := node("InterclubLienAffaires")
		if sous != null and lien != null:
			var r := sous.get_global_rect()
			r.size.x = (sous as Label).get_theme_font("font").get_string_size((sous as Label).text, HORIZONTAL_ALIGNMENT_LEFT, -1, (sous as Label).get_theme_font_size("font_size")).x
			check(not r.intersects(lien.get_global_rect()), "%s : sous-titre et liens d'en-tête séparés" % contexte)
		var bandeau := node("InterclubWindow")
		var rallonge := node("Transfert_commun_rallonge")
		if bandeau != null and rallonge != null: check(not bandeau.get_global_rect().intersects(rallonge.get_global_rect()), "%s : période et rallonge séparées dans le bandeau" % contexte)

## Hors budget replié en bande, dépliable puis repliable.
func hors_budget() -> void:
	var page: Dictionary = node("InterclubMarket").get_meta("page", {})
	if int(page.get("hors", 0)) == 0:
		# Choisit un poste où un joueur dépasse le budget.
		for g: Array in Marche.GROUPES:
			Marche.etat(app).famille = str(g[1])
			if Marche.sections(app).hors.size() > 0: break
		app._render(false)
		await settle(8)
		page = node("InterclubMarket").get_meta("page", {})
	check(int(page.get("hors", 0)) > 0, "au moins un joueur hors budget")
	check(node("InterclubBande_hors") != null, "hors budget replié en bande")
	var hors_ids: Array = Marche.sections(app).hors.map(func(p: Dictionary) -> String: return str(p.id))
	check(not ids().any(func(i: String) -> bool: return i in hors_ids), "replié : aucune ligne hors budget")
	check(await press("InterclubDeplier_hors"), "« +N → » déplie le hors budget")
	await settle(4)
	check(ids().any(func(i: String) -> bool: return i in hors_ids), "déplié : lignes hors budget")
	shot("marche-besoins-hors-budget")
	check(await press("InterclubReplier_hors"), "« Replier » referme le hors budget")
	await settle(4)
	check(node("InterclubBande_hors") != null, "hors budget replié de nouveau")

## Un clic sur un poste le choisit ; le filtre d'âge restreint la liste.
func poste_et_age() -> void:
	check(await press("InterclubPoste_PilierLien"), "clic sur Piliers")
	await settle(4)
	check(str(Marche.etat(app).famille) == "Pilier" and bool(node("InterclubPoste_Pilier").get_meta("choisi", false)), "Piliers choisis")
	check(not lignes().is_empty() and ids().all(func(i: String) -> bool: return str(Marche.candidat(app, i).get("pos", "")).begins_with("Pilier")), "liste des piliers seulement")
	lisibles()
	check(await press("InterclubFiltreAge_jeunesLien"), "filtre ≤ 23")
	await settle(4)
	check(ids().all(func(i: String) -> bool: return int(Marche.candidat(app, i).get("age", 99)) <= 23), "≤ 23 : âges respectés")
	await press("InterclubFiltreAge_tousLien")
	await settle(4)
	# 3e ligne : le Numéro 8 d'un autre club y figure.
	await press("InterclubPoste_TroisièmeLien")
	await settle(4)
	var huits := Marche.candidats(app).filter(func(p: Dictionary) -> bool: return str(p.get("pos", "")).begins_with("Numéro 8"))
	if not huits.is_empty(): check(Marche.liste(app).any(func(p: Dictionary) -> bool: return str(p.get("pos", "")).begins_with("Numéro 8")), "3e ligne : Numéros 8 des autres clubs compris")

## Sur toutes les lignes : salaire entier et (i) du nom à gauche de l'écusson du club.
func lisibles() -> void:
	var coupes: Array = []
	var chevauches: Array = []
	for ligne: Node in lignes():
		var id := str(ligne.get_meta("player_id", ""))
		var cle := id.validate_node_name()
		var salaire := ligne.find_child("InterclubSalaire_" + cle, true, false) as Label
		if salaire == null or salaire.get_theme_font("font").get_string_size(salaire.text, HORIZONTAL_ALIGNMENT_LEFT, -1, salaire.get_theme_font_size("font_size")).x > salaire.size.x + 1.0:
			coupes.append(salaire.text if salaire else "absent")
		var info := ligne.find_child("CarteJoueurInfo_" + cle, true, false) as Control
		var club := ligne.find_child("InterclubClub_" + cle, true, false) as Control
		if info != null and club != null and info.get_global_rect().end.x > club.get_global_rect().position.x - load("res://ui/immersive08/components.gd").px(38):
			chevauches.append(str(Marche.candidat(app, id).get("name", "")))
	check(coupes.is_empty(), "salaire entier (%d coupés : %s)" % [coupes.size(), str(coupes.slice(0, 2))])
	check(chevauches.is_empty(), "(i) avant l'écusson (%d : %s)" % [chevauches.size(), str(chevauches.slice(0, 3))])

## ☆ suivre (commande nouvelle) puis la vue « Joueurs suivis », retrait ; comparer depuis la liste.
func suivre_et_comparer() -> void:
	var premiers := ids()
	check(not premiers.is_empty(), "une ligne à suivre")
	if premiers.is_empty(): return
	var id := str(premiers[0])
	var cle := id.validate_node_name()
	var montre_avant := JSON.stringify(app.model.get("market", []).filter(func(p: Dictionary) -> bool: return bool(p.get("watched", false))).map(func(p: Dictionary) -> String: return str(p.id)))
	check(await press("InterclubSuivre_" + cle), "☆ cliquable")
	check(app.bridge.last_response_ok and app.last_command == "interclub_follow", "suivi accepté par le moteur (" + app.last_error + ")")
	check(Marche.suivis(app).has(id), "joueur suivi enregistré")
	check(JSON.stringify(app.model.get("market", []).filter(func(p: Dictionary) -> bool: return bool(p.get("watched", false))).map(func(p: Dictionary) -> String: return str(p.id))) == montre_avant, "agents libres suivis inchangés")
	await settle(4)
	var etoile := node("InterclubSuivre_" + cle)
	check(etoile != null and bool(etoile.get_meta("suivi", false)), "☆ pleine pour le joueur suivi")
	var lien := node("InterclubLienSuivis") as Button
	check(lien != null and lien.text.contains("1"), "lien « Joueurs suivis 1 » (%s)" % (lien.text if lien else "—"))
	check(await press("InterclubLienSuivis"), "vue des joueurs suivis")
	await settle(4)
	check(ids() == [id], "vue suivis : le seul joueur suivi (%s)" % str(ids()))
	shot("marche-besoins-suivis")
	check(await press("InterclubSuivre_" + cle), "ne plus suivre")
	check(not Marche.suivis(app).has(id), "suivi retiré")
	await press("InterclubFiltreSuivisLien")
	await settle(4)
	var autre := str(ids()[0]) if not ids().is_empty() else ""
	check(await press("InterclubComparer_" + autre.validate_node_name()), "comparer depuis la liste")
	await settle(8)
	check(app.route == "Comparateur", "comparateur ouvert (%s)" % app.route)
	var nom := node("ComparateurNom0") as Button
	check(nom != null and nom.text == str(Marche.candidat(app, autre).get("name", "?")), "joueur de l'autre club dans le comparateur (%s)" % (nom.text if nom else "—"))
	shot("marche-besoins-comparateur")
	load("res://ui/immersive08/comparateur_canvas.gd").retour(app)
	await wait_engine()
	await settle(30)
	check(node("InterclubMarket") != null, "retour au marché entre clubs (écran %s, venu de %s, onglet %s)" % [app.route, str(app.management_ui.get("comparateur_origine", "?")), str(app.management_ui.get("recruitment_page", app.management_ui.get("recrutement_page", "?")))])

## On écrit « transferts », jamais « mutations » (textes affichés et infobulles de la page).
func sans_mutations() -> void:
	var fautifs: Array = textes_visibles().filter(func(t: String) -> bool: return t.to_lower().contains("mutation"))
	check(fautifs.is_empty(), "aucun « mutation » affiché : " + str(fautifs.slice(0, 3)))
	check(node("InterclubWindow") != null and (node("InterclubWindow").find_child("*Texte", true, false) as Label).text.begins_with("Transferts"), "pastille « Transferts ouverts/fermés »")
