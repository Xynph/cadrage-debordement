extends SceneTree
## Défauts vus à 1280 × 720 en qualités « En fourchette » (04/12/2026, revue des captures par le directeur) :
##  - fiche joueur, carte Postes et rôles : les fourchettes « 64-68 » ne sont jamais coupées (« 64-6 ») ;
##  - fiche joueur, en-tête : « Titulaire n° 7 · 100 % » ne chevauche pas « contrat jusqu'en … » ;
##  - fiche joueur : aucune ligne de la page sous le pied « Espace Continuer » ;
##  - Composition, encart « Première ligne formée » : poste, numéros, noms, (i) et compte ne se chevauchent pas, la règle
##    ne touche pas le titre ;
##  - « +1 autre » (et non « +1 autres ») sous les listes tronquées du Bilan.
##  - fiches de tout l'effectif (05/12/2026) : noms des qualités du rôle entiers, « Autres postes » visible, point du
##    verdict centré entre le texte et le lien du contrat ; carte Attributs sans nom coupé (« Chasse au coup de … ») ;
##    encre de « SON RÔLE » (accent du Ô compris) dans sa pastille ; ligne de rôle surlignée jusqu'au bout du mot de
##    familiarité (« Naturel » entier sur le vert).
## Carrière Monde réelle préparée par tests/godot-defauts-1280.cjs, vrai moteur, vrai Godot.
const C = preload("res://ui/immersive08/components.gd")
var Outils: Script = load("res://ui/contextual/recap_saison_outils.gd")
var app: Control
var echecs: Array[String] = []
var controles := 0
var sortie := OS.get_environment("CD_DEFAUTS_OUTPUT")

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre(commande: String) -> void:
	await poser(2)
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, commande + " : réponse du vrai moteur " + str(app.last_error))
	if app.timer: app.timer.stop()
	await poser(10)

func taille(v: Vector2i) -> void:
	root.size = v
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(v)
	await poser(12)

func visible(n: Node) -> bool:
	return n is CanvasItem and (n as CanvasItem).is_visible_in_tree()

## Largeur (px affichés) du texte complet d'un Label ou d'un bouton, à sa police réelle.
func largeur_texte(n: Control, texte: String) -> float:
	var police: Font = n.get_theme_font("font")
	var corps: int = n.get_theme_font_size("font_size")
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x * absf(n.get_global_transform().get_scale().x)

## Zone réellement occupée par le texte (px affichés), selon l'alignement ; un texte coupé occupe toute la boîte.
func zone_texte(n: Control) -> Rect2:
	var r := n.get_global_rect()
	var texte: String = n.text if n is Label or n is Button else ""
	var w := minf(largeur_texte(n, texte), r.size.x)
	var align := HORIZONTAL_ALIGNMENT_LEFT
	if n is Label: align = (n as Label).horizontal_alignment
	elif n is Button: align = (n as Button).alignment
	var x := r.position.x
	if align == HORIZONTAL_ALIGNMENT_RIGHT: x = r.end.x - w
	elif align == HORIZONTAL_ALIGNMENT_CENTER: x = r.position.x + (r.size.x - w) / 2.0
	return Rect2(x, r.position.y, w, r.size.y)

## Ligne de base (px affichés) : Label = haut + ascendante ; bouton = texte centré entre les marges de son style.
func ligne_de_base(n: Control) -> float:
	var police: Font = n.get_theme_font("font")
	var corps: int = n.get_theme_font_size("font_size")
	var echelle := absf(n.get_global_transform().get_scale().y)
	var r := n.get_global_rect()
	if n is Label: return r.position.y + police.get_ascent(corps) * echelle
	var style: StyleBox = n.get_theme_stylebox("normal")
	var haut := style.get_margin(SIDE_TOP) if style != null else 0.0
	var bas := style.get_margin(SIDE_BOTTOM) if style != null else 0.0
	var hauteur := n.size.y
	return r.position.y + (haut + (hauteur - haut - bas - police.get_height(corps)) / 2.0 + police.get_ascent(corps)) * echelle

## Haut et bas de l'encre du texte (px affichés), accents compris : glyphes réels de la police du Label.
func encre(l: Label) -> Vector2:
	var ts := TextServerManager.get_primary_interface()
	var police: Font = l.get_theme_font("font")
	var corps: int = l.get_theme_font_size("font_size")
	var ligne := TextLine.new()
	ligne.add_string(l.text, police, corps)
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
	var echelle := absf(l.get_global_transform().get_scale().y)
	var base := ligne_de_base(l)
	return Vector2(base + haut * echelle, base + bas * echelle)

func coupe(l: Label) -> bool:
	return largeur_texte(l, l.text) > l.size.x * absf(l.get_global_transform().get_scale().x) + 0.5

# --- Fiche joueur ---------------------------------------------------------------------------------------------------

func fiche(joueur: String) -> void:
	app.management_ui.immersive_player_tab = 0
	app.navigation_controller.open_entity({"kind": "player", "id": joueur})
	await poser(16)
	var page: Node = app.root_content
	# 1) Fourchettes entières dans Postes et rôles.
	var qualites: Array = page.find_children("PlayerRoleQuality_*", "Label", true, false).filter(func(n: Node) -> bool: return visible(n))
	var fourchettes := 0
	var coupees: Array[String] = []
	for l: Label in qualites:
		if l.text.contains("-"): fourchettes += 1
		if coupe(l): coupees.append("%s « %s »" % [l.name.trim_prefix("PlayerRoleQuality_"), l.text])
	verifier(fourchettes >= 4, "Fiche 1280 : des qualités du rôle en fourchette à l'écran (%d)" % fourchettes)
	verifier(coupees.is_empty(), "Fiche 1280 : fourchettes du rôle jamais coupées (%d) : %s" % [coupees.size(), ", ".join(coupees.slice(0, 6))])
	print("DEFAUTS_1280 Postes et rôles : %d qualités, %d fourchettes, %d coupées" % [qualites.size(), fourchettes, coupees.size()])
	# 2) Verdict et lien du contrat sans chevauchement.
	var verdict := page.find_child("PlayerVerdict", true, false) as Label
	var contrat := page.find_child("PlayerVerdictContract", true, false) as Control
	verifier(verdict != null and contrat != null, "Fiche 1280 : ligne « Titulaire … · contrat jusqu'en … » présente")
	if verdict != null and contrat != null:
		var fin := zone_texte(verdict).end.x
		var debut := contrat.get_global_rect().position.x
		verifier(fin <= debut - 4.0, "Fiche 1280 : « %s » finit avant le lien du contrat (fin %.1f, lien %.1f px)" % [verdict.text, fin, debut])
		# Même ligne de base, lettres entières (« jusqu'en » ne perd pas le bas du j et du q).
		var b_verdict := ligne_de_base(verdict)
		var b_contrat := ligne_de_base(contrat)
		var police: Font = contrat.get_theme_font("font")
		var corps: int = contrat.get_theme_font_size("font_size")
		var echelle := absf(contrat.get_global_transform().get_scale().y)
		var bas_lettres := b_contrat + police.get_descent(corps) * echelle
		var bas_visible := contrat.get_global_rect().end.y if (contrat as Button).clip_text else INF
		var heros := verdict.get_parent() as Control
		if heros != null and heros.clip_contents: bas_visible = minf(bas_visible, heros.get_global_rect().end.y)
		verifier(absf(b_verdict - b_contrat) <= 2.0, "Fiche 1280 : lien du contrat sur la ligne du verdict (lignes de base %.1f / %.1f px)" % [b_verdict, b_contrat])
		verifier(bas_lettres <= bas_visible + 0.5, "Fiche 1280 : lettres du lien du contrat entières (bas %.1f, coupe %.1f px)" % [bas_lettres, bas_visible])
		print("DEFAUTS_1280 Verdict : fin %.1f, contrat %.1f ; bases %.1f / %.1f ; bas lettres %.1f / coupe %.1f px" % [fin, debut, b_verdict, b_contrat, bas_lettres, bas_visible])
	# 3) Rien de la page sous le pied « Espace Continuer ».
	var pied := app.find_child("ImmersiveShortcuts", true, false) as Label
	verifier(pied != null and visible(pied), "Fiche 1280 : pied « Espace Continuer » visible")
	if pied != null:
		var zone_pied := pied.get_global_rect()
		var dessous: Array[String] = []
		for n: Node in page.find_children("*", "Label", true, false):
			var l := n as Label
			if l == pied or l.is_ancestor_of(pied) or not visible(l) or l.text.strip_edges().is_empty(): continue
			if zone_texte(l).intersects(zone_pied): dessous.append("%s « %s »" % [l.name, l.text.left(40)])
		verifier(dessous.is_empty(), "Fiche 1280 : aucune ligne de la page sous le pied (%d) : %s" % [dessous.size(), ", ".join(dessous.slice(0, 4))])
	await capture("fiche-joueur", func(): app.navigation_controller.open_entity({"kind": "player", "id": joueur}))

## Défauts restants vus le 04/12 (fiches de tout l'effectif, 1280 × 720) : noms des qualités du rôle entiers dans
## « Postes et rôles » (« Prise de déci… »), ligne « Autres postes » présente quand le joueur en a, point du verdict
## à égale distance du texte et du lien du contrat (« 100 % ·  contrat »).
func fiches_effectif() -> void:
	var Roster: Script = load("res://ui/immersive08/squad_canvas.gd")
	var coupes: Array[String] = []
	var sans_autres: Array[String] = []
	var points: Array[String] = []
	var avec_autres := 0
	var mesures_point := 0
	var attributs_coupes: Array[String] = []
	var noms_attributs := 0
	var sien_hors: Array[String] = []
	var siens := 0
	var surlignes: Array[String] = []
	var rangees := 0
	var noms_qualites := 0
	for p: Dictionary in app.model.squad:
		app.management_ui.immersive_player_tab = 0
		app.navigation_controller.open_entity({"kind": "player", "id": str(p.id)})
		await poser(6)
		var page: Node = app.root_content
		for chiffre: Node in page.find_children("PlayerRoleQuality_*", "Label", true, false):
			if not visible(chiffre): continue
			var rang := chiffre.get_index()
			var nom := chiffre.get_parent().get_child(rang - 1) as Label if rang > 0 else null
			if nom != null and visible(nom): noms_qualites += 1
			if nom != null and visible(nom) and coupe(nom): coupes.append("%s « %s » (+%.1f px)" % [p.name, nom.text, largeur_texte(nom, nom.text) - nom.size.x * absf(nom.get_global_transform().get_scale().x)])
		# Carte Attributs : le nom à gauche de chaque valeur est entier.
		for valeur: Node in page.find_children("PlayerDetailedAttribute_*", "Label", true, false):
			if not visible(valeur) or not str(valeur.name).trim_prefix("PlayerDetailedAttribute_").is_valid_identifier(): continue
			var rang_v := valeur.get_index()
			var nom_v := valeur.get_parent().get_child(rang_v - 1) as Label if rang_v > 0 else null
			if nom_v == null or not visible(nom_v): continue
			noms_attributs += 1
			if coupe(nom_v) and not attributs_coupes.has(nom_v.text): attributs_coupes.append(nom_v.text)
		# « SON RÔLE » : encre (accent compris) et largeur du texte dans la pastille crème.
		var pastille := page.find_child("PlayerRoleSien", true, false) as Control
		var sien: Label = null
		if pastille != null:
			for n: Node in pastille.get_parent().get_children():
				if n is Label and (n as Label).text == "SON RÔLE": sien = n
		if pastille != null and sien != null and visible(sien):
			siens += 1
			var zp := pastille.get_global_rect()
			var e := encre(sien)
			var zs := zone_texte(sien)
			if e.x < zp.position.y - 0.5 or e.y > zp.end.y + 0.5 or zs.position.x < zp.position.x - 0.5 or zs.end.x > zp.end.x + 0.5:
				sien_hors.append("%s (encre %.1f..%.1f, pastille %.1f..%.1f px)" % [p.name, e.x, e.y, zp.position.y, zp.end.y])
		# Ligne de rôle : le fond (surlignage du choix, survol) couvre le mot de familiarité.
		for bouton: Node in page.find_children("PlayerRole_*", "Button", true, false):
			var mot := page.find_child(str(bouton.name).replace("PlayerRole_", "PlayerRoleFamiliarite_") + "Mot", true, false) as Label
			if mot == null or not visible(mot): continue
			rangees += 1
			var fin_mot := zone_texte(mot).end.x
			var fin_fond := (bouton as Control).get_global_rect().end.x
			if fin_mot > fin_fond - 2.0: surlignes.append("%s « %s » (mot %.1f, fond %.1f px)" % [p.name, mot.text, fin_mot, fin_fond])
		if Roster.secondary_tooltip(p, app.model) != "—":
			avec_autres += 1
			var ligne := page.find_child("PlayerOtherRoles", true, false)
			if ligne == null or not visible(ligne) or coupe(ligne as Label): sans_autres.append(str(p.name))
		var verdict := page.find_child("PlayerVerdict", true, false) as Label
		var contrat := page.find_child("PlayerVerdictContract", true, false) as Button
		if verdict == null or contrat == null or verdict.text.is_empty(): continue
		var point: Label = null
		for n: Node in verdict.get_parent().get_children():
			if n is Label and (n as Label).text == "·" and visible(n): point = n
		if point == null: continue
		mesures_point += 1
		var z_point := zone_texte(point)
		var fin_texte := zone_texte(verdict).end.x
		var style: StyleBox = contrat.get_theme_stylebox("normal")
		var debut_lien := contrat.get_global_rect().position.x + (style.get_margin(SIDE_LEFT) if style != null else 0.0) * absf(contrat.get_global_transform().get_scale().x)
		var avant := z_point.position.x - fin_texte
		var apres := debut_lien - z_point.end.x
		if absf(avant - apres) > 2.0: points.append("%s (%.1f / %.1f px)" % [p.name, avant, apres])
	verifier(noms_qualites > 0, "Fiche 1280 : noms des qualités du rôle mesurés (%d)" % noms_qualites)
	verifier(coupes.is_empty(), "Fiche 1280 : noms des qualités du rôle entiers (%d coupés) : %s" % [coupes.size(), ", ".join(coupes.slice(0, 6))])
	verifier(avec_autres > 0, "Fiche 1280 : au moins un joueur de l'effectif a d'autres postes (%d)" % avec_autres)
	verifier(sans_autres.is_empty(), "Fiche 1280 : ligne « Autres postes » visible et entière (%d sans) : %s" % [sans_autres.size(), ", ".join(sans_autres.slice(0, 6))])
	verifier(mesures_point > 0, "Fiche 1280 : point du verdict mesuré (%d fiches)" % mesures_point)
	verifier(points.is_empty(), "Fiche 1280 : point du verdict à égale distance du texte et du contrat (%d) : %s" % [points.size(), ", ".join(points.slice(0, 4))])
	verifier(noms_attributs > 0, "Fiche 1280 : noms de la carte Attributs mesurés (%d)" % noms_attributs)
	verifier(attributs_coupes.is_empty(), "Fiche 1280 : noms de la carte Attributs entiers (%d coupés) : %s" % [attributs_coupes.size(), ", ".join(attributs_coupes.slice(0, 6))])
	verifier(siens > 0, "Fiche 1280 : pastille « SON RÔLE » mesurée (%d fiches)" % siens)
	verifier(sien_hors.is_empty(), "Fiche 1280 : « SON RÔLE » entier dans sa pastille, accent compris (%d) : %s" % [sien_hors.size(), ", ".join(sien_hors.slice(0, 4))])
	verifier(rangees > 0, "Fiche 1280 : lignes de rôle mesurées (%d)" % rangees)
	verifier(surlignes.is_empty(), "Fiche 1280 : ligne de rôle surlignée jusqu'au bout du mot de familiarité (%d) : %s" % [surlignes.size(), ", ".join(surlignes.slice(0, 4))])
	print("DEFAUTS_1280 Attributs %d noms, %d coupés ; SON RÔLE %d/%d hors pastille ; %d/%d lignes de rôle trop courtes" % [noms_attributs, attributs_coupes.size(), sien_hors.size(), siens, surlignes.size(), rangees])
	print("DEFAUTS_1280 Effectif : %d fiches, %d qualités coupées, %d/%d sans « Autres postes », %d/%d points décentrés" % [(app.model.squad as Array).size(), coupes.size(), sans_autres.size(), avec_autres, points.size(), mesures_point])

# --- Composition, encart Première ligne formée ------------------------------------------------------------------------

func composition() -> void:
	app._navigate("Composition")
	await poser(20)
	var onglet := app.root_content.find_child("TacticsVue_doublures", true, false) as Button
	if onglet != null: onglet.pressed.emit() # candidats du poste (maquette A, 07/12/2026)
	await poser(20)
	var cadre := app.root_content.find_child("TacticsFrontRowRule", true, false) as Control
	verifier(cadre != null and visible(cadre), "Composition 1280 : encart « Première ligne formée » affiché (candidats du n° 1)")
	if cadre == null: return
	var boites: Array = []
	for n: Node in cadre.find_children("*", "", true, false):
		if not visible(n) or not (n is Label or n is Button or str(n.name).begins_with("CarteJoueurInfo_")): continue
		if (n is Label or n is Button) and str(n.text).strip_edges().is_empty(): continue
		var r: Rect2 = zone_texte(n) if (n is Label or n is Button) else (n as Control).get_global_rect()
		boites.append({"n": n, "r": r})
	var chevauchements: Array[String] = []
	for i in boites.size():
		for j in range(i + 1, boites.size()):
			var a: Dictionary = boites[i]
			var b: Dictionary = boites[j]
			if a.n.is_ancestor_of(b.n) or b.n.is_ancestor_of(a.n): continue
			var inter: Rect2 = (a.r as Rect2).intersection(b.r)
			if inter.size.x > 1.0 and inter.size.y > minf(a.r.size.y, b.r.size.y) * .3:
				chevauchements.append("%s / %s" % [_nom(a.n), _nom(b.n)])
	verifier(boites.size() >= 12, "Composition 1280 : textes de l'encart lus (%d)" % boites.size())
	# Noms lisibles en entier (pas « K. Faircl… ») : texte complet dans la largeur du bouton.
	var noms_coupes: Array[String] = []
	var noms := cadre.find_children("TacticsFrontRowName*", "Button", true, false)
	for b: Button in noms:
		if largeur_texte(b, b.text) > b.get_global_rect().size.x + 0.5: noms_coupes.append(b.text)
	verifier(noms.size() >= 6 and noms_coupes.is_empty(), "Composition 1280 : noms de l'encart entiers (%d noms, coupés : %s)" % [noms.size(), ", ".join(noms_coupes)])
	verifier(chevauchements.is_empty(), "Composition 1280 : encart sans chevauchement (%d) : %s" % [chevauchements.size(), " ; ".join(chevauchements.slice(0, 6))])
	print("DEFAUTS_1280 Encart première ligne : %d textes, %d chevauchements" % [boites.size(), chevauchements.size()])
	await capture("composition", func(): app._navigate("Composition"))

# --- Staff, tableau « Tout le staff » (11/12/2026) --------------------------------------------------------------------

## Texte visible dont le cadre dépasse celui d'un parent qui découpe son contenu (lien « Retraite » rogné), ou dont le
## texte est plus large que sa boîte (fonction coupée).
func coupes_staff(racine: Node) -> Array[String]:
	var sortie_liste: Array[String] = []
	for n: Node in racine.find_children("*", "Control", true, false):
		if not (n is Label or n is Button) or not visible(n) or str(n.text).strip_edges().is_empty(): continue
		var c := n as Control
		var r := c.get_global_rect()
		if r.size.x < 4.0: continue
		var texte := str(n.text)
		var police: Font = c.get_theme_font("font")
		var corps: int = c.get_theme_font_size("font_size")
		var voulu := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x * absf(c.get_global_transform().get_scale().x)
		if (n is Label and (n as Label).clip_text or n is Label and (n as Label).text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING) and voulu > r.size.x + 1.0:
			sortie_liste.append("%s « %s » coupé" % [c.name, texte.left(30)])
		var parent := c.get_parent()
		while parent != null:
			if parent is Control and ((parent as Control).clip_contents or parent is ScrollContainer):
				var cadre := (parent as Control).get_global_rect()
				if r.end.x > cadre.end.x + 1.0 and r.position.x < cadre.end.x:
					sortie_liste.append("%s « %s » rogné par %s" % [c.name, texte.left(30), parent.name])
				break
			parent = parent.get_parent()
	return sortie_liste

## La piste jouée est tirée au hasard : le contrôle joue donc toujours le titre le PLUS LARGE de la liste (pire cas), pour que
## le titre du lecteur de musique soit vérifié entier à chaque passage et pas une fois sur trente.
func lecteur_titre_le_plus_large() -> void:
	var lecteur := app.find_child("LecteurMusique", true, false) as Control
	if lecteur == null or not visible(lecteur): return
	var titre := lecteur.find_child("LecteurTitre", true, false) as Label
	var deck: Node = app.soundscape.music()
	var police: Font = titre.get_theme_font("font")
	var corps: int = titre.get_theme_font_size("font_size")
	var pire := ""
	var large := -1.0
	for piste: Dictionary in deck.tracks():
		var l := police.get_string_size(str(piste.title), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		if l > large:
			large = l
			pire = str(piste.id)
	deck._current = pire
	deck.state_changed.emit()
	await poser(4)
	verifier(titre.text == deck.title_of(pire), "Lecteur 1280 : le titre le plus large est joué (« %s »)" % titre.text)
	var r := titre.get_global_rect()
	var voulu := titre.get_theme_font("font").get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, titre.get_theme_font_size("font_size")).x
	verifier(voulu <= r.size.x + 1.0, "Lecteur 1280 : titre « %s » entier (%.0f px voulus, %.0f dispo)" % [titre.text, voulu, r.size.x])
	verifier(titre.get_theme_font_size("font_size") >= 12, "Lecteur 1280 : titre en 12 px au moins (%d)" % titre.get_theme_font_size("font_size"))
	print("DEFAUTS_1280 Lecteur : « %s » %.0f / %.0f px, police %d" % [titre.text, voulu, r.size.x, titre.get_theme_font_size("font_size")])

func staff_tout() -> void:
	app.management_ui["staff_services_vue"] = "tous"
	app.StaffViews.reading(app).navigation_id = ""
	app._navigate("Staff")
	await poser(24)
	await lecteur_titre_le_plus_large()
	var page: Node = app.root_content
	var lignes := page.find_children("StaffRenew", "", true, false).size()
	verifier(lignes >= 3, "Staff 1280 : tableau « Tout le staff » affiché (%d lignes)" % lignes)
	var coupes := coupes_staff(page)
	verifier(coupes.is_empty(), "Staff 1280 : rien de coupé ni de rogné dans « Tout le staff » (%d) : %s" % [coupes.size(), " ; ".join(coupes.slice(0, 6))])
	var fin := page.find_child("StaffRecruitment", true, false) as Control
	verifier(fin != null and fin.get_global_rect().end.x <= root.size.x - 8.0, "Staff 1280 : « Recrutement → » entier dans la fenêtre")
	# Deux membres du staff du club ne portent jamais le même visage (même image de la banque).
	var Regen: Script = load("res://ui/regen_portrait.gd")
	var vus := {}
	var doubles: Array[String] = []
	var membres := 0
	for equipe: Dictionary in app.model.get("staff", {}).get("teams", []):
		if int(equipe.get("id", -1)) != int(app.model.club.id): continue
		for p: Dictionary in equipe.get("members", []):
			var fiche: Dictionary = p.duplicate(true)
			fiche["portraitRole"] = "staff"
			var d: Dictionary = Regen.describe(fiche)
			var cle := "%s#%s" % [str(d.get("assetPath", "res://art/regen-staff-atlas.png")), str(d.get("assetCell", d.get("cell", 0)))]
			membres += 1
			if vus.has(cle): doubles.append("%s = %s" % [str(p.get("name", "")), vus[cle]])
			else: vus[cle] = str(p.get("name", ""))
	verifier(membres >= 12 and doubles.is_empty(), "Staff : %d membres, aucun visage en double (%s)" % [membres, ", ".join(doubles)])
	print("DEFAUTS_1280 Staff : %d lignes, %d coupés" % [lignes, coupes.size()])
	await capture("staff-tout", func():
		app.management_ui["staff_services_vue"] = "tous"
		app._navigate("Staff"))

func _nom(n: Node) -> String:
	return "%s « %s »" % [n.name, str(n.get("text")).left(24)] if n is Label or n is Button else str(n.name)

# --- « +1 autre » ---------------------------------------------------------------------------------------------------

func accord() -> void:
	verifier(Outils.has_method("plus_autres"), "Bilan : libellé du reste d'une liste tronquée accordé")
	if Outils.has_method("plus_autres"):
		verifier(Outils.plus_autres(1) == "+1 autre" and Outils.plus_autres(2) == "+2 autres" and Outils.plus_autres(9) == "+9 autres", "Bilan : « +1 autre », « +2 autres » (%s, %s)" % [Outils.plus_autres(1), Outils.plus_autres(2)])
	for chemin: String in ["res://ui/contextual/recap_saison_ecran_releve.gd", "res://ui/contextual/recap_saison_ecran_conseil.gd"]:
		var source := FileAccess.get_file_as_string(chemin)
		verifier(not source.is_empty() and not source.contains("\"+%d autres\""), "Bilan : %s n'écrit plus « +%%d autres » sans accord" % chemin.get_file())

## Chaque taille reconstruit l'écran (`rouvrir`) : un écran n'est pas remis en page au changement de taille.
func capture(nom: String, rouvrir: Callable) -> void:
	if sortie == "" or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(sortie)
	for v: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		await taille(v)
		rouvrir.call()
		await poser(16)
		await RenderingServer.frame_post_draw
		var chemin := sortie.path_join("%s-%dx%d.png" % [nom, v.x, v.y])
		root.get_texture().get_image().save_png(chemin)
		print("DEFAUTS_1280_CAPTURE ", chemin)
	await taille(Vector2i(1280, 720))
	rouvrir.call()
	await poser(16)

func executer() -> void:
	await taille(Vector2i(1280, 720))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre("ouverture")
	if is_instance_valid(app.coach): app.coach.close()
	await taille(Vector2i(1280, 720))
	accord()
	# Un joueur de la troisième ligne, titulaire (verdict « Titulaire n° … » + lien du contrat).
	var joueur := ""
	for p: Dictionary in app.model.squad:
		if str(p.get("pos", "")) in ["6", "7", "8"] and joueur.is_empty(): joueur = str(p.id)
	if joueur.is_empty(): joueur = str((app.model.squad as Array)[0].id)
	await fiche(joueur)
	await fiches_effectif()
	await composition()
	await staff_tout()
	print("DEFAUTS_1280_RAPPORT ", JSON.stringify({"controles": controles, "echecs": echecs}))
	quit(0 if echecs.is_empty() else 1)
