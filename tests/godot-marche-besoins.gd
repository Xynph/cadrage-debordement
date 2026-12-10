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
	await recherche_et_club()
	await clause_hors_budget()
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
		# Le signe du besoin est au bord droit de la ligne, jamais sur les lettres des joueurs (aligné à droite).
		var signe := entree.find_child("InterclubPosteBesoin", true, false) as Label if entree != null else null
		if signe != null:
			var lettres := entree.find_child("InterclubPosteLettres", true, false) as Label
			var large := signe.get_theme_font("font").get_string_size(signe.text, HORIZONTAL_ALIGNMENT_LEFT, -1, signe.get_theme_font_size("font_size")).x
			var debut := signe.get_global_rect().end.x - large * signe.get_global_transform().get_scale().x
			check(lettres.get_global_rect().end.x <= debut + 0.5, "poste %s : signe du besoin hors des lettres (%.0f > %.0f)" % [g.mot, lettres.get_global_rect().end.x, debut])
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
		sans_chevauchement(ligne as Control)
		vus += 1
		if vus >= 12: break

## Rien ne se chevauche sur la ligne.
func sans_chevauchement(ligne: Control, contexte := "") -> void:
	var cle := str(ligne.get_meta("player_id", "")).validate_node_name()
	var zones: Array = []
	for nom: String in ["InterclubNom_" + cle, "InterclubClub_" + cle, "InterclubNiveau_" + cle, "InterclubPotentiel_" + cle, "InterclubIndemnite_" + cle, "InterclubSalaire_" + cle, "InterclubFin_" + cle, "InterclubEtat_" + cle, "InterclubSuivre_" + cle, "InterclubComparer_" + cle]:
		var c := ligne.find_child(nom, true, false) as Control
		if c == null: continue
		var r := c.get_global_rect()
		if c is Label:
			var encre := minf(r.size.x, (c as Label).get_theme_font("font").get_string_size((c as Label).text, HORIZONTAL_ALIGNMENT_LEFT, -1, (c as Label).get_theme_font_size("font_size")).x)
			if (c as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: r.position.x = r.end.x - encre
			r.size.x = encre
		check(ligne.get_global_rect().grow(1.0).encloses(r), "%s%s dans la ligne" % [contexte, nom])
		for autre: Array in zones: check(not (autre[1] as Rect2).grow(-1.0).intersects(r.grow(-1.0)), "%s%s ne chevauche pas %s" % [contexte, nom, autre[0]])
		zones.append([nom, r])
	var offre := ligne.find_child("InterclubTransfertOffre", true, false) as Control
	if offre != null:
		for z: Array in zones: check(not (z[1] as Rect2).grow(-1.0).intersects(offre.get_global_rect().grow(-1.0)), "%soffre ne chevauche pas %s" % [contexte, z[0]])

## Les six premières lignes d'une section.
func section_nette(cle: String) -> void:
	var ids_section: Array = Marche.sections(app)[cle].slice(0, 6).map(func(p: Dictionary) -> String: return str(p.id))
	for l: Node in lignes():
		if str(l.get_meta("player_id", "")) in ids_section: sans_chevauchement(l as Control, cle + " · ")

## En-têtes de colonnes : le texte de l'un ne mord pas sur le suivant.
func entetes_separes() -> void:
	var fin_precedente := -INF
	for col: Array in Marche.COLONNES:
		var b := node("InterclubTri_" + str(col[0])) as Button
		if b == null: continue
		var large := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		var centre := b.get_global_rect().get_center().x
		var echelle := b.get_global_transform().get_scale().x
		var debut := centre - large * echelle / 2.0
		check(debut >= fin_precedente + 4.0, "en-tête %s séparé du précédent (%d < %d)" % [b.text, int(debut), int(fin_precedente + 4.0)])
		fin_precedente = debut + large * echelle

## En-têtes séparés quelle que soit la colonne triée : sa flèche élargit le titre (vérificateur du lot A, 10/12/2026 :
## « NIV. ▼ » recouvrait « POT. »).
func entetes_de_chaque_tri() -> void:
	var tri := str(Marche.etat(app).tri)
	var desc := bool(Marche.etat(app).desc)
	for col: Array in Marche.COLONNES:
		check(await press("InterclubTri_" + str(col[0])), "en-tête %s cliquable" % col[1])
		await settle(4)
		entetes_separes()
		var sens := node("InterclubSens")
		var titre := node("InterclubTri_" + str(col[0]))
		var centre := sens.get_global_rect().get_center().x if sens != null else -1.0
		check(sens != null and titre != null and absf(centre - titre.get_global_rect().get_center().x) <= 2.0, "sens du tri sous « %s »" % col[1])
		if str(col[0]) == "niveau": shot("marche-besoins-tri-niveau")
	Marche.etat(app).tri = tri
	Marche.etat(app).desc = desc
	app._render(false)
	await settle(6)

func _encre(c: Control) -> Rect2:
	var r := c.get_global_rect()
	if c is Label:
		var large := (c as Label).get_theme_font("font").get_string_size((c as Label).text, HORIZONTAL_ALIGNMENT_LEFT, -1, (c as Label).get_theme_font_size("font_size")).x
		r.size.x = large * c.get_global_transform().get_scale().x
	return r

## Bande « Hors budget » : chaque prix se lit en entier, rien n'est posé dessus (vérificateur du lot A, 10/12/2026 : le (i)
## recouvrait le début du prix, 100 000 € se lisait « 00 000 € »).
func bande_lisible() -> void:
	var famille := str(Marche.etat(app).famille)
	var bandes := 0
	for g: Array in Marche.GROUPES:
		Marche.etat(app).famille = str(g[1])
		if Marche.sections(app).hors.is_empty(): continue
		app._render(false)
		await settle(6)
		var bande := node("InterclubBande_hors")
		if bande == null: continue
		bandes += 1
		var pieces: Array = []
		var coupes: Array = []
		var prix := 0
		for c: Node in bande.find_children("*", "", true, false):
			var est_prix: bool = c is Label and (c as Label).text.contains("€")
			var est_info := str(c.name).begins_with("CarteJoueurInfo_")
			var est_nom := str(c.name).begins_with("InterclubBandeNom_")
			var est_rond: bool = c is Panel and c.get_parent() == bande
			if not (est_prix or est_info or est_nom or est_rond or str(c.name) == "InterclubDeplier_hors"): continue
			var piece := c as Control
			if est_prix:
				prix += 1
				if _encre(piece).size.x > piece.get_global_rect().size.x + 1.0: coupes.append((c as Label).text)
			pieces.append([str(c.get("text")) if est_prix or est_nom else str(c.name), _encre(piece)])
		var heurts: Array = []
		for i in pieces.size():
			for j in range(i + 1, pieces.size()):
				if (pieces[i][1] as Rect2).grow(-0.5).intersects((pieces[j][1] as Rect2).grow(-0.5)): heurts.append("%s / %s" % [pieces[i][0], pieces[j][0]])
		check(prix >= 1 and coupes.is_empty(), "%s : prix de la bande entiers (%d, coupés : %s)" % [g[0], prix, coupes])
		check(heurts.is_empty(), "%s : rien ne se recouvre dans la bande (%d : %s)" % [g[0], heurts.size(), str(heurts.slice(0, 3))])
		check(pieces.all(func(x: Array) -> bool: return bande.get_global_rect().grow(1.0).encloses(x[1])), "%s : tout tient dans la bande" % g[0])
		if str(g[1]) == "Troisième":
			await montrer_section("hors")
			shot("marche-besoins-bande")
	check(bandes >= 1, "au moins une bande « Hors budget » relue")
	Marche.etat(app).famille = famille
	app._render(false)
	await settle(6)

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
	await bande_lisible()
	await entetes_de_chaque_tri()
	var hors_ids: Array = Marche.sections(app).hors.map(func(p: Dictionary) -> String: return str(p.id))
	check(not ids().any(func(i: String) -> bool: return i in hors_ids), "replié : aucune ligne hors budget")
	check(await press("InterclubDeplier_hors"), "« +N → » déplie le hors budget")
	await settle(4)
	check(ids().any(func(i: String) -> bool: return i in hors_ids), "déplié : lignes hors budget")
	section_nette("hors")
	for p: Dictionary in Marche.sections(app).hors.slice(0, 6):
		if str(p.get("reason", "")).begins_with("Hors budget"):
			check(node("InterclubEtat_" + str(p.id).validate_node_name()) == null, "hors budget seul : pas de pastille « Indisponible » · " + str(p.name))
	entetes_separes()
	await montrer_section("hors")
	shot("marche-besoins-hors-budget")
	check(await press("InterclubReplier_hors"), "« Replier » referme le hors budget")
	await settle(4)
	check(node("InterclubBande_hors") != null, "hors budget replié de nouveau")

## Captures seulement : la section demandée en haut de la liste.
func montrer_section(cle: String) -> void:
	var defile := node("InterclubRows") as ScrollContainer
	var titre := node("InterclubSection_" + cle)
	if defile == null or titre == null: return
	defile.scroll_vertical = int(titre.position.y)
	await settle(4)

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
	await comparer_puis_revenir()

## Comparer depuis la liste : le joueur de l'autre club, ses deux actions, et « ← Retour » qui n'est jamais perdu, même
## cliqué pendant que le moteur répond (la fiche du club vendeur est demandée à l'ouverture).
func comparer_puis_revenir() -> void:
	var offrables: Array = ids().filter(func(i: String) -> bool: return bool(Marche.candidat(app, i).get("available", false)))
	check(not offrables.is_empty(), "une ligne où l'offre est possible")
	if offrables.is_empty(): return
	var autre := str(offrables[0])
	var cle := autre.validate_node_name()
	var famille := str(Marche.etat(app).famille)
	check(await press("InterclubComparer_" + cle), "comparer depuis la liste")
	await settle(8)
	await wait_engine()
	check(app.route == "Comparateur", "comparateur ouvert (%s)" % app.route)
	var nom := node("ComparateurNom0") as Button
	check(nom != null and nom.text == load("res://ui/immersive08/tactics_kit.gd").casse(str(Marche.candidat(app, autre).get("name", "?")), true).to_upper(), "joueur de l'autre club dans le comparateur (%s)" % (nom.text if nom else "—"))
	shot("marche-besoins-comparateur")
	var approcher := node("ComparateurApprocher0") as Button
	check(approcher != null and not approcher.disabled, "comparateur : « Approcher » actif pour un joueur offrable")
	check(await press("ComparateurSuivre0"), "comparateur : « Suivre » cliquable")
	check(app.last_command == "interclub_follow" and app.bridge.last_response_ok and Marche.suivis(app).has(autre), "comparateur : suivi du joueur d'un autre club (%s %s)" % [app.last_command, app.last_error])
	await settle(4)
	check((node("ComparateurSuivre0") as Button).text.begins_with("★"), "comparateur : « ★ Suivi »")
	await press("ComparateurSuivre0")
	check(not Marche.suivis(app).has(autre), "comparateur : suivi retiré")
	await settle(4)
	check(await press("ComparateurApprocher0"), "comparateur : « Approcher » ouvre l'offre")
	await settle(8)
	await wait_engine()
	check(app.route == "Recrutement" and str(Pages.actuelle(app)) == "offre_club", "écran « Faire une offre » (%s / %s)" % [app.route, Pages.actuelle(app)])
	check(await press("RecrutementRetour"), "retour depuis l'offre")
	await settle(8)
	await wait_engine()
	check(app.route == "Comparateur", "retour au comparateur (%s / %s)" % [app.route, Pages.actuelle(app)])
	# Moteur occupé : le clic sur « ← Retour » est gardé, puis fait dès la réponse.
	var club := int(float(str(Marche.candidat(app, autre).get("clubId", -1))))
	check(app._command("club_sheet", {"club": club}) and app.waiting, "le moteur répond encore")
	var retour := node("ComparateurRetour") as Button
	check(retour != null, "« ← Retour » présent")
	if retour != null: retour.pressed.emit()
	await wait_engine()
	await settle(8)
	check(app.route == "Recrutement" and node("InterclubMarket") != null, "retour cliqué pendant la réponse : marché entre clubs (%s)" % app.route)
	check(str(Marche.etat(app).famille) == famille and node("InterclubLigne_" + cle) != null, "retour : même poste et même liste")
	# Précédent / Échap sans attente : même chemin.
	check(await press("InterclubComparer_" + cle), "comparer de nouveau")
	await settle(8)
	await wait_engine()
	check(await press("ComparateurRetour"), "« ← Retour » au repos")
	await settle(8)
	check(node("InterclubMarket") != null, "retour au marché entre clubs")

## Recherche ou club choisi : le sous-titre compte la liste affichée (tous postes), aucun poste n'est annoncé.
func recherche_et_club() -> void:
	var champ := node("InterclubSearch") as LineEdit
	var premier := Marche.candidat(app, str(ids()[0]))
	var terme := str(premier.get("club", ""))
	champ.text = terme
	champ.text_changed.emit(terme)
	await settle(6)
	_titres_larges("recherche", int(node("InterclubMarket").get_meta("page", {}).get("visibles", -1)))
	shot("marche-besoins-recherche")
	section_nette("libres")
	await montrer_section("libres")
	shot("marche-besoins-libres")
	champ = node("InterclubSearch") as LineEdit
	champ.text = ""
	champ.text_changed.emit("")
	await settle(6)
	var sous := node("InterclubSousTitre") as Label
	check(sous.text.contains("·") and node("InterclubPosteChoisi") != null and node("InterclubPosteChoisi").visible, "recherche effacée : le poste revient (%s)" % sous.text)
	Pages.ouvrir(app, "interclub", {"club_id": int(float(str(premier.get("clubId", -1))))})
	await settle(8)
	await wait_engine()
	_titres_larges("club choisi", int(node("InterclubMarket").get_meta("page", {}).get("visibles", -1)))
	check(await press("InterclubFiltreClubLien"), "filtre du club retiré")
	await settle(6)

func _titres_larges(contexte: String, visibles: int) -> void:
	var sous := node("InterclubSousTitre") as Label
	var attendu := "%s joueur%s" % [Marche._milliers(visibles), "s" if visibles > 1 else ""]
	check(visibles > 0 and sous.text == attendu, "%s : sous-titre = la liste (%s, attendu %s)" % [contexte, sous.text, attendu])
	var poste := node("InterclubPosteChoisi")
	check(poste == null or not poste.is_visible_in_tree(), "%s : aucun titre de poste sur la liste" % contexte)
	var choisis: Array = app.root_content.find_children("InterclubPoste_*", "Panel", true, false).filter(func(n: Node) -> bool:
		return bool(n.get_meta("choisi", false)))
	check(choisis.is_empty(), "%s : aucun poste marqué à gauche (%d)" % [contexte, choisis.size()])

## Clause de départ au-delà du disponible (le moteur la juge sur l'indemnité demandée) : rangée « Hors budget », offre grisée.
func clause_hors_budget() -> void:
	Pages.ouvrir(app, "interclub")
	await settle(8)
	await wait_engine()
	var dispo := int(load("res://ui/transfer_budget.gd").data(app.model).get("disponible", 0))
	var offrables: Array = ids().filter(func(i: String) -> bool: return bool(Marche.candidat(app, i).get("available", false)))
	check(not offrables.is_empty() and dispo > 0, "un joueur offrable et un disponible")
	if offrables.is_empty(): return
	var id := str(offrables[0])
	var p := Marche.candidat(app, id)
	var avant := p.duplicate()
	p["clauseRequise"] = true
	p["clause"] = dispo + 50000
	Marche.etat(app).hors = true
	app._render(false)
	await settle(8)
	var ligne := node("InterclubLigne_" + id.validate_node_name())
	check(ligne != null, "joueur à clause rangé hors budget, ligne affichée")
	if ligne != null:
		var offre := ligne.find_child("InterclubTransfertOffre", true, false) as Button
		check(offre != null and offre.disabled, "clause hors budget : « Faire une offre » grisé")
	p.clear()
	p.merge(avant)
	Marche.etat(app).hors = false
	app._render(false)
	await settle(6)

## On écrit « transferts », jamais « mutations » (textes affichés et infobulles de la page).
func sans_mutations() -> void:
	var fautifs: Array = textes_visibles().filter(func(t: String) -> bool: return t.to_lower().contains("mutation"))
	check(fautifs.is_empty(), "aucun « mutation » affiché : " + str(fautifs.slice(0, 3)))
	check(node("InterclubWindow") != null and (node("InterclubWindow").find_child("*Texte", true, false) as Label).text.begins_with("Transferts"), "pastille « Transferts ouverts/fermés »")
