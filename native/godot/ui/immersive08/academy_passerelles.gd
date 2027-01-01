extends "res://ui/immersive08/academy_tableau.gd"
## Écran Formation, onglet Passerelles (refonte du 01/01/2027) : trois marches qui montent, du centre à l'équipe première,
## chacune avec ses visages (meilleurs potentiels, jeunes pros et prêts, promus puis les espoirs les plus proches du groupe),
## et la bande des matchs d'Espoirs. Affichage seul ; un visage ouvre sa fiche.
const Briques = preload("res://ui/immersive08/recrutement_briques.gd")
const Medical = preload("res://ui/immersive08/cellule_medicale.gd")
const PAS_H := 980.0
const PAS_COLONNE := 722.6
const PAS_ECART := 16.0
const PAS_HAUTS := [248.0, 136.0, 24.0]
const PAS_BAS := 788.0
const PAS_TETE := 112.0
const PAS_LIGNE := 92.0
const PRETS_MAX := 3
const AGE_JEUNE_PRO := 23

# --- Passerelles -------------------------------------------------------------------------------------------------------

func _inactive_pathway_status() -> String:
	return "Parcours à activer" if pathway.get("available", false) else "Au calendrier des Espoirs"

func _pathways() -> void:
	var panel := D.rect(self, Rect2(0, 216, WIDTH, PAS_H), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panel.name = "AcademyPathwayPane"
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var active: bool = pathway.get("active", false)
	Kit.titre_page(panel, 24, 78, "Du centre à l’équipe première", 44, PAS_COLONNE)
	var centre := Button.new()
	centre.name = "AcademyOpenCentre"
	centre.text = "Gérer le centre"
	centre.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	C.style_bouton_ivoire_plein(centre, 26)
	centre.pressed.connect(func(): app._navigate("Centre"))
	panel.add_child(centre)
	D.place(centre, Rect2(24, 130, 340, 66))
	Kit.bouton_ivoire(panel, Rect2(384, 130, 340, 66), "Suivi des jeunes", func(): Pages.ouvrir(app, "suivi"), "AcademyFollowUp").tooltip_text = ""
	var prets: Array = pathway.get("loans", [])
	var promus: Array = pathway.get("promotions", [])
	var places := int(pathway.get("places", 0))
	_marche(panel, 0, "Académie", "Les meilleurs potentiels", str(roster.size()), "school", Charte.ROLE_ESPOIR, func(): _open_tab(0), _prospects().map(func(p: Dictionary): return {"p": p, "genre": "espoir"}))
	_marche(panel, 1, "Passerelles", ("Jeunes pros · %d prêt%s sur %d" % [prets.size(), "s" if prets.size() > 1 else "", PRETS_MAX]) if active else _inactive_pathway_status(), str(_jeunes_pros().size() + prets.size()), "bus", Charte.ROLE_ROTATION, func(): app._navigate("Centre"), _sur_la_passerelle(prets))
	var haut: Array = promus.map(func(p: Dictionary): return {"p": p, "genre": "promu"})
	haut.append_array(_aux_portes(promus))
	_marche(panel, 2, "Équipe première", "%s · %s" % [P.plural(promus.size(), "promu", "promus") if not promus.is_empty() else "Aux portes du groupe", P.plural(places, "place libre", "places libres")] if active else "Aux portes du groupe", str(app.model.get("squad", []).size()), "shield", Charte.ROLE_TITULAIRE, func(): app._navigate("Effectif"), haut)
	_junior(panel)

## Jeunes de l'effectif pro (23 ans et moins) : les prêtables d'abord, puis ceux qui jouent le moins.
func _jeunes_pros() -> Array:
	return app.model.get("squad", []).filter(func(p: Dictionary): return int(p.get("age", 99)) <= AGE_JEUNE_PRO and not p.get("calledUp", false))

func _sur_la_passerelle(prets: Array) -> Array:
	var pretables := {}
	for s: Dictionary in pathway.get("seniors", []):
		if s.get("loanEligible", false): pretables[str(s.id)] = true
	var liste: Array = prets.map(func(p: Dictionary): return {"p": p, "genre": "pret"})
	var pros := _jeunes_pros()
	pros.sort_custom(func(a: Dictionary, b: Dictionary):
		var pa: bool = pretables.has(str(a.id))
		var pb: bool = pretables.has(str(b.id))
		if pa != pb: return pa
		var ma := int(a.get("minutes", 0)) if a.get("minutes") != null else 0
		var mb := int(b.get("minutes", 0)) if b.get("minutes") != null else 0
		if ma != mb: return ma < mb
		if int(a.age) != int(b.age): return int(a.age) < int(b.age)
		return str(a.name) < str(b.name))
	for p: Dictionary in pros: liste.append({"p": p, "genre": "pretable" if pretables.has(str(p.id)) else "pro"})
	return liste

## Les espoirs au meilleur Niveau montré : les prochains à pouvoir monter.
func _aux_portes(promus: Array) -> Array:
	var deja := promus.map(func(p: Dictionary): return str(p.get("playerId", p.get("id", ""))))
	var rangs := {}
	for p: Dictionary in roster: rangs[str(p.id)] = Notation.rang_tri(p, "rating", true, app.model)
	var liste := roster.filter(func(p: Dictionary): return not str(p.id) in deja)
	liste.sort_custom(func(a: Dictionary, b: Dictionary):
		if rangs[str(a.id)] != rangs[str(b.id)]: return rangs[str(a.id)] > rangs[str(b.id)]
		return str(a.name) < str(b.name))
	return liste.map(func(p: Dictionary): return {"p": p, "genre": "porte"})

## Une marche : son en-tête (cliquable) puis autant de visages que sa hauteur le permet.
func _marche(panel: Control, i: int, titre: String, detail: String, nombre: String, icone: String, couleur: Color, action: Callable, gens: Array) -> void:
	var x := 24.0 + i * (PAS_COLONNE + PAS_ECART)
	var y: float = PAS_HAUTS[i]
	var h := PAS_BAS - y
	var carte := D.rect(panel, Rect2(x, y, PAS_COLONNE, h), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "AcademyMarche%d" % i
	carte.mouse_filter = Control.MOUSE_FILTER_PASS
	var tete := Briques.zone_ligne(carte, Rect2(0, 0, PAS_COLONNE, PAS_TETE), "AcademyStage%d" % i, "%s : %s" % [titre, detail], action, Charte.PANNEAU_2.lerp(couleur, .2), Charte.RAYON_CARTE)
	var disque := D.rect(tete, Rect2(20, 20, 72, 72), couleur, 999)
	var image := C.icon(icone, 42, Charte.ENCRE)
	disque.add_child(image)
	D.place(image, Rect2(15, 15, 42, 42))
	Briques.texte(tete, 112, 52, titre.to_upper(), 36, Charte.IVOIRE, 800, 460)
	Briques.texte(tete, 112, 88, detail, 24, Charte.IVOIRE_2, 600, 480)
	var gros := Briques.texte(tete, PAS_COLONNE - 24, 78, nombre, 64, Charte.IVOIRE, 800, 130, HORIZONTAL_ALIGNMENT_RIGHT)
	gros.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	var place := h - PAS_TETE - 12.0
	var n := mini(gens.size(), floori(place / PAS_LIGNE))
	var pas := place / n if n > 0 and gens.size() > n else PAS_LIGNE
	for j in n: _ligne_marche(carte, Rect2(8, PAS_TETE + 6 + j * pas, PAS_COLONNE - 16, pas), gens[j], couleur, j, i)
	if gens.is_empty(): Briques.texte(carte, 24, PAS_TETE + 60, "Personne pour l’instant", 28, Charte.IVOIRE_2, 700, PAS_COLONNE - 48)

func _ligne_marche(carte: Control, zone: Rect2, entree: Dictionary, couleur: Color, rang: int, marche: int) -> void:
	var p: Dictionary = (entree.p as Dictionary).duplicate()
	var genre := str(entree.genre)
	var id := str(p.get("playerId", p.get("id", "")))
	p.id = id
	if genre == "promu":
		for s: Dictionary in app.model.get("squad", []):
			if str(s.get("id", "")) == id: p = s
	var cible := {"kind": "academy" if genre in ["espoir", "porte"] else "player", "id": id}
	var ouvrable: bool = not id.is_empty() and app.navigation_controller.entity_available(cible)
	var ouvrir := func():
		if not ouvrable: return
		state.player = id
		app.navigation_controller.open_entity(cible)
	var nom := Kit.casse(str(p.get("name", "Joueur")))
	var ligne := Briques.zone_ligne(carte, zone, "AcademyMarche%d_%d" % [marche, rang], nom, ouvrir, Color.TRANSPARENT, Charte.RAYON_PETIT)
	# Une ligne sur deux plus claire et survol commun, comme toutes les listes.
	load("res://ui/survol_ligne.gd").appliquer(ligne).rang_fixe = rang
	var h := zone.size.y
	var m := h / 2.0
	var cote := 74.0
	Medical.visage(ligne, Rect2(12, m - cote / 2.0, cote, cote), p, couleur)
	var x := cote + 30.0
	var fin := zone.size.x - 84.0
	var mot := _mot_marche(genre, p)
	if not str(mot[0]).is_empty():
		var l := Kit.largeur(str(mot[0]), 22) + 30.0
		fin -= l
		var puce := D.rect(ligne, Rect2(fin, m - 20, l, 40), Color(mot[1], .18), 999)
		Briques.texte(puce, l / 2.0, 28, str(mot[0]), 22, mot[1], 700, l, HORIZONTAL_ALIGNMENT_CENTER)
		fin -= 12.0
	var taille := 28
	var large := minf(C.font(700).get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density + 6.0, fin - x - 40.0)
	if ouvrable:
		var bouton := Button.new()
		bouton.name = "AcademyPathway_" + ("" if marche != 2 or genre == "promu" else "porte_") + id.validate_node_name()
		bouton.text = nom
		bouton.clip_text = true
		bouton.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bouton.focus_mode = Control.FOCUS_NONE
		bouton.mouse_filter = Control.MOUSE_FILTER_PASS
		bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bouton.add_theme_font_override("font", C.font(700))
		bouton.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
		for etat in ["font_color", "font_hover_color", "font_pressed_color"]: bouton.add_theme_color_override(etat, Charte.IVOIRE)
		for etat in ["normal", "hover", "pressed", "focus"]: bouton.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
		bouton.pressed.connect(ouvrir)
		ligne.add_child(bouton)
		D.place(bouton, Rect2(x, m - 38, large, 38))
		CarteSurvol.lier_info(app, bouton, id, "academy" if cible.kind == "academy" else "squad", Callable(), false)
	else: Briques.texte(ligne, x, m - 8, nom, taille, Charte.IVOIRE, 700, fin - x)
	var detail := "%d ans · %s" % [int(p.age), str(p.get("pos", "")).to_lower()] if p.get("age") != null else str(p.get("pos", "")).to_lower()
	if genre == "pret":
		var hote := _club(p.get("to"))
		detail = G.club_name(hote) if str(hote.get("abbr", "")) != "Centre" else "dans un autre club"
	D.text(ligne, x, m + 28, detail, 21, Charte.IVOIRE_2, 500, fin - x, HORIZONTAL_ALIGNMENT_LEFT, true).tooltip_text = ""
	# Académie : le Potentiel montré ; ailleurs, le Niveau. Un joueur prêté ou parti : pas de lettre inventée.
	if p.has("rating") or p.has("knowledge") or p.has("potential"):
		var l: Dictionary = Notation.lettre_champ(p, "potential", true) if genre == "espoir" else Notation.lettre_niveau(app.model, p, true)
		if int(l.get("bas", -1)) >= 0: Notation.pastille_centree(ligne, zone.size.x - 42, m, l, 50, "AcademyMarcheNote%d_%d" % [marche, rang])

## Le mot de la ligne : sa situation vraie, jamais une promesse.
func _mot_marche(genre: String, p: Dictionary) -> Array:
	match genre:
		"espoir": return ["★ Pépite", Charte.DORE] if _pepite(p) else ["", Charte.IVOIRE]
		"promu": return ["Promu", Charte.VERT_CLAIR]
		"pret": return ["En prêt", Charte.ROLE_ROTATION]
		"pretable": return ["Prêtable", Charte.INTENSIF]
		"pro":
			var statut := str(p.get("status", ""))
			if statut in ["Titulaire", "Remplaçant"]: return [statut, Charte.VERT_CLAIR if statut == "Titulaire" else Charte.ROLE_TITULAIRE]
	return ["", Charte.IVOIRE]

func _prospects() -> Array:
	var prospects := roster.duplicate()
	prospects.sort_custom(_potential_before)
	return prospects

## Bande du bas : la saison des Espoirs en périodes et leurs derniers scores, adversaire en blason.
func _junior(parent: Control) -> void:
	var results: Array = pathway.get("results", [])
	var h := PAS_H - 24.0 - PAS_BAS - 16.0
	var bande := Briques.zone_ligne(parent, Rect2(24, PAS_BAS + 16, WIDTH - 48, h), "AcademyJuniorCompetition", "Matchs des Espoirs", func(): app._navigate("Centre"), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	var m := h / 2.0
	var disque := D.rect(bande, Rect2(20, m - 42, 84, 84), Color(Charte.ROLE_ESPOIR, .2), 999)
	var coupe := C.icon("trophy", 44, Charte.ROLE_ESPOIR)
	disque.add_child(coupe)
	D.place(coupe, Rect2(20, 20, 44, 44))
	Briques.texte(bande, 128, m - 12, "MATCHS DES ESPOIRS", 34, Charte.IVOIRE, 800, 520)
	var total := int(pathway.get("totalRounds", 0))
	var tour := int(pathway.get("juniorRound", 0))
	if not pathway.get("active", false) or total <= 0:
		Briques.texte(bande, 128, m + 30, _inactive_pathway_status(), 24, Charte.IVOIRE_2, 600, 520)
		return
	Briques.texte(bande, 128, m + 30, "Période %d sur %d" % [mini(tour + 1, total), total] if tour < total else "Saison terminée", 24, Charte.IVOIRE_2, 600, 520)
	var fin := WIDTH - 48.0 - 24.0
	var cases := mini(results.size(), 5)
	var large := 216.0
	var x := fin - cases * (large + 12.0) + 12.0 if cases > 0 else fin + 24.0
	var bx := 560.0
	var pas := (x - 40.0 - bx) / total
	for i in total: D.rect(bande, Rect2(bx + i * pas, m - 11, pas - 6.0, 22), Charte.ROLE_ESPOIR if i < tour else Charte.IVOIRE if i == tour else Charte.PANNEAU_3, 4)
	var nous: Dictionary = app.model.club
	for i in cases:
		var r: Dictionary = results[results.size() - cases + i]
		var score: Array = r.get("score", [])
		if score.size() != 2: continue
		var domicile: bool = int(r.get("home", -1)) == int(nous.get("id", -2))
		var pour := int(score[0 if domicile else 1])
		var contre := int(score[1 if domicile else 0])
		var teinte: Color = Charte.GAIN if pour > contre else Charte.PERTE if pour < contre else Charte.IVOIRE_2
		var case := D.rect(bande, Rect2(x + i * (large + 12.0), 16, large, h - 32), Color(teinte, .14), Charte.RAYON_PETIT)
		case.name = "AcademyJuniorScore%d" % i
		var adverse := _club(r.get("away") if domicile else r.get("home"))
		if not adverse.is_empty():
			var ecusson := G.crest(adverse, C.px(60), 1.0e8)
			ecusson.custom_minimum_size = Vector2.ZERO
			ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
			case.add_child(ecusson)
			D.place(ecusson, Rect2(16, (h - 32) / 2.0 - 30, 60, 60))
		Briques.texte(case, large - 16, (h - 32) / 2.0 + 13, "%d – %d" % [pour, contre], 36, teinte, 800, 124, HORIZONTAL_ALIGNMENT_RIGHT)
