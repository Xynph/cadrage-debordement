extends RefCounted
# Page « Suivi des jeunes » (Formation › onglet) en lecture seule : suivre les jeunes sans les gérer.
# Toutes les valeurs viennent de la projection native clubLife.academyFollowUp. Refonte du 29/11/2026 (Léo : « pas de
# tuiles ») : une LIGNE par jeune façon Effectif (visage, nom + (i), lettres du staff, tendance ▲▼=, temps de jeu,
# plafond en mini-barre, pastilles infirmerie / JIFF / suivi), en-têtes triables, filtres en pastilles, défilement au
# lieu de pages ; à gauche des chiffres colorés au lieu des phrases, compétitions en pastilles cliquables.
const G = preload("res://ui/carnet_skin.gd")
const Notation = preload("res://ui/notation_staff.gd")
const K = preload("res://ui/player_knowledge_text.gd")
const Charte = preload("res://ui/charte.gd")
const P = preload("res://ui/immersive08/pastilles_club.gd")
const L = preload("res://ui/immersive08/centre_compact_listes.gd")
const Juniors = preload("res://ui/immersive08/centre_juniors.gd")
const Tendances = preload("res://ui/fleches_progression.gd")

static func build(app: Control) -> Control:
	var page := G.h(16)
	page.name = "CarnetAcademyFollowUp"
	G.fill(page, true)
	var data: Dictionary = app.model.get("clubLife", {}).get("academyFollowUp", {})
	if not app.management_ui.get("academy_follow_up") is Dictionary: app.management_ui["academy_follow_up"] = {"mode": "juniors"}
	var state: Dictionary = app.management_ui["academy_follow_up"]
	var mode := str(state.get("mode", "juniors"))
	var ctx := {"app": app, "state": state, "hote": null, "page": null}
	ctx.reconstruire = func(): app._render()
	var notes := G.panel(page, .55)
	G.chapter(notes, "", "Centre de formation", "", app.accent, "Suivre la progression, sans rien décider ici. Génération, promotions et premiers contrats : Formation et Centre.")
	var text := G.scroll(notes)
	if not data.get("available", false):
		text.add_child(P.pastille("Centre à ouvrir", P.ORANGE, "lock", "Le suivi des Juniors et des Espoirs s’ouvre avec les groupes du centre de formation."))
		text.add_child(G.button("LE CENTRE DE FORMATION →", func(): app._navigate("Formation")))
		return page
	ctx.crans = _crans(app)
	_summary(text, data, ctx)
	text.add_child(G.separator())
	_competitions(ctx, text, data.get("competitions", {}))
	text.add_child(G.separator())
	var gerer := G.button("GÉRER LA FORMATION →", func(): app._navigate("Formation"))
	gerer.name = "FollowUpGererFormation"
	gerer.clip_text = false
	text.add_child(gerer)
	var body := G.panel(page, 1.9)
	var title := "Les Juniors" if mode == "juniors" else "Les Espoirs"
	G.chapter(body, "", title, "", app.accent)
	var groupes := {"juniors": 0, "espoirs": 0}
	var people: Array = []
	var niveaux := _niveaux(app)
	for person: Dictionary in data.get("players", []):
		var g := str(person.get("group", ""))
		if groupes.has(g): groupes[g] = int(groupes[g]) + 1
		if g == mode: people.append(_avec_niveau(person, niveaux))
	var list := G.scroll(body)
	list.get_parent().name = "FollowUpList"
	_liste(ctx, list, people, data, mode, groupes)
	return page

## Niveau calculé de chaque jeune, tel que la Formation le lit : la liste du suivi ne le porte pas, et sa lettre partait alors
## d'une autre note (deux lettres pour le même jeune).
static func _niveaux(app: Control) -> Dictionary:
	var sortie := {}
	var developpement: Dictionary = app.model.get("decisions", {}).get("development", {})
	for jeune: Dictionary in developpement.get("academy", []) + developpement.get("professionals", []):
		if jeune.get("niveauCalcule") is Dictionary: sortie[str(jeune.get("id", ""))] = jeune.niveauCalcule
	return sortie

static func _avec_niveau(person: Dictionary, niveaux: Dictionary) -> Dictionary:
	var id := str(person.get("id", ""))
	if person.has("niveauCalcule") or not niveaux.has(id): return person
	var copie := person.duplicate()
	copie["niveauCalcule"] = niveaux[id]
	return copie

## Tendance de saison de chaque jeune, en crans de lettre (comme la Formation) : jamais progression.season, qui est un
## écart de la note cachée.
static func _crans(app: Control) -> Dictionary:
	var sortie := {}
	var developpement: Dictionary = app.model.get("decisions", {}).get("development", {})
	for jeune: Dictionary in developpement.get("academy", []) + developpement.get("professionals", []):
		var n: Variant = Tendances.cran_lettres(app.model, jeune)
		if n != null: sortie[str(jeune.get("id", ""))] = n
	return sortie

static func _pastille_tendance(n: int, nom: String, s: float) -> Control:
	var tendance: Control = Tendances.Pastille.new()
	tendance.name = nom
	tendance.cran = n
	tendance.custom_minimum_size = Vector2(roundf(28.0 * s), roundf(15.0 * s))
	tendance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tendance

static func _summary(parent: Node, data: Dictionary, ctx: Dictionary) -> void:
	var crabos: Dictionary = data.get("juniors", {})
	var espoirs: Dictionary = data.get("espoirs", {})
	var summary: Dictionary = data.get("summary", {})
	# Lignes « icône, libellé, chiffre coloré » façon bloc Groupe de l'Effectif (Moral / Confiance), jamais de phrase.
	var lignes := G.v(2)
	lignes.name = "FollowUpChiffres"
	parent.add_child(lignes)
	var s := clampf(L.C.density * 2.0, 1.0, 2.0)
	var count_c := int(crabos.get("count", 0))
	var cap_c := int(crabos.get("cap", 35))
	var total := int(data.get("total", 0))
	var capacity := int(data.get("capacity", 75))
	# Moyenne des pastilles de la colonne Saison, tous groupes confondus.
	var somme := 0
	var connus := 0
	for person: Dictionary in data.get("players", []):
		var n: Variant = ctx.crans.get(str(person.get("id", "")))
		if n == null: continue
		somme += int(n)
		connus += 1
	var moyenne: Variant = roundi(somme / float(connus)) if connus > 0 else null
	var injured := int(summary.get("injured", 0))
	var ending := int(summary.get("ending", 0))
	var report: Variant = summary.get("lastReport")
	# Notation façon FM : sens de la progression (pastille), jamais l'écart chiffré du Niveau.
	for t: Array in [
		["%s / %s" % [G.n(count_c), G.n(cap_c)], "Juniors", P.ORANGE if count_c >= cap_c else P.BLEU, "Juniors", "people"],
		[G.n(espoirs.get("count", 0)), "Espoirs", P.TURQUOISE, "Espoirs", "school"],
		["%s / %s" % [G.n(total), G.n(capacity)], "Au centre", P.ORANGE if total >= capacity else Charte.IVOIRE, "Centre", "home"],
		["" if moyenne != null else "—", "Progression", Tendances.ENCRES[moyenne] if moyenne != null else Charte.IVOIRE, "Progression", "rating"],
		[G.n(injured), "Infirmerie", P.ROUGE if injured > 0 else P.VERT, "Infirmerie", "heart"],
		[G.n(summary.get("cracks", 0)), "Cracks", P.VIOLET, "Cracks", "star"],
		[G.n(ending), "Fin de contrat", P.ORANGE if ending > 0 else Charte.IVOIRE, "FinContrat", "hourglass", "Espoirs en fin de contrat ou en dernière saison au centre"],
		[G.n(summary.get("jiff", 0)), "JIFF", P.VERT, "Jiff", "flag"],
		["S%s" % G.n(report) if report != null else "—", "Rapport", P.BLEU, "Rapport", "calendar", "Rapport du responsable de la formation toutes les quatre semaines"],
	]:
		# Juniors / Espoirs : la liste montre ce groupe ; Infirmerie et Cracks : la liste se trie sur leur colonne ;
		# Au centre : page Centre. Les autres lignes restent neutres (aucun survol).
		var action := Callable()
		var cle := str(t[3])
		match cle:
			"Juniors", "Espoirs":
				var groupe := cle.to_lower()
				action = func():
					ctx.state.mode = groupe
					ctx.app._render()
			"Infirmerie", "Cracks":
				var tri := "infirmerie" if cle == "Infirmerie" else "suivi"
				action = func():
					ctx.state["tri_FollowUpListe"] = [tri, true]
					ctx.app._render()
			"Centre": action = func(): ctx.app._navigate("Centre")
		var ligne := _ligne_chiffre(lignes, str(t[4]), str(t[1]), str(t[0]), t[2], action, "FollowUpChiffre" + cle, str(t[5]) if t.size() > 5 else "", s)
		if cle == "Progression" and moyenne != null: ligne.add_child(_pastille_tendance(int(moyenne), "FollowUpProgressionPastille", s))

## Ligne de chiffre du panneau gauche : icône, libellé, valeur colorée à droite ; toute la ligne mène à `action`.
static func _ligne_chiffre(parent: Node, icone: String, libelle: String, valeur: String, couleur: Color, action: Callable, id: String, bulle: String, s: float) -> HBoxContainer:
	var haut := roundf(26.0 + 6.0 * s)
	var h: HBoxContainer
	var racine: Control
	if action.is_valid():
		var b := L._zone(action, id, libelle, 8, haut)
		h = L._dans(b, 6, 10)
		racine = b
	else:
		h = L._rangee(null, 10)
		h.name = id
		h.custom_minimum_size.y = haut
		racine = h
	L._icone(h, icone, roundi(14.0 + 4.0 * s), couleur)
	L._txt(h, libelle, roundi(12.0 + 5.0 * s), Charte.IVOIRE, L.C.BOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	L._chiffre(h, valeur, roundi(16.0 + 8.0 * s), couleur, HORIZONTAL_ALIGNMENT_RIGHT)
	if not bulle.is_empty():
		racine.tooltip_text = bulle
		if racine.mouse_filter == Control.MOUSE_FILTER_IGNORE: racine.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(racine)
	L._marquer(racine)
	return h

## Compétitions de jeunes : une pastille par compétition ; clic = petite fenêtre « Compétition junior » du Centre.
static func _competitions(ctx: Dictionary, parent: Node, data: Dictionary) -> void:
	var box := G.v(6)
	box.name = "FollowUpCompetitions"
	parent.add_child(box)
	box.add_child(G.label("Compétitions de jeunes", 17, G.INK, true))
	var flux := L._flux(box, 6)
	var taille := roundi((11.0 + 3.0 * clampf(L.C.density * 2.0, 1.0, 2.0)) / L.C.density)
	var ouvrir := L._fenetre(ctx, func():
		Juniors.ouvrir(ctx.app, ctx.page)
		_voile_plein_ecran(ctx.page))
	var liste: Array = data.get("competitions", []) if data.get("available", false) else []
	if liste.is_empty():
		for cat: Array in [["Juniors", P.BLEU, "Juniors"], ["Espoirs", P.TURQUOISE, "Espoirs"]]:
			flux.add_child(P.pastille(str(cat[0]), cat[1], "trophy", "Résultats et classements", taille, "FollowUpCompetition" + str(cat[2]), ouvrir))
		return
	for i: int in liste.size():
		var competition: Dictionary = liste[i]
		var standings: Array = competition.get("standings", [])
		var bulle: Array[String] = []
		for position: int in mini(standings.size(), 3):
			var line: Dictionary = standings[position]
			bulle.append("%d. %s · %s pts" % [position + 1, str(line.get("club", "—")), G.n(line.get("points", 0))])
		var nom := str(competition.get("name", "Compétition"))
		flux.add_child(P.pastille(nom, P.TURQUOISE if nom.to_lower().contains("espoir") else P.BLEU, "trophy", "\n".join(bulle) if not bulle.is_empty() else nom, taille, "FollowUpCompetition%d" % i, ouvrir))

## Cette page n'a pas la toile 2248 × 1230 du Centre : le voile de la petite fenêtre est recalé sur tout l'écran de jeu
## (menu, bandeau, pied), et le reste à chaque changement de taille. La fenêtre elle-même ne bouge pas (centrée).
static func _voile_plein_ecran(page: Control) -> void:
	var calque := page.find_child(Juniors.NOM, false, false) as Control
	var voile := calque.find_child(Juniors.NOM + "Voile", false, false) as Control if calque != null else null
	if voile == null or not voile.is_inside_tree(): return
	var caler := func():
		if not is_instance_valid(voile) or not voile.is_inside_tree(): return
		var ecran := voile.get_viewport_rect()
		voile.global_position = ecran.position
		voile.size = ecran.size
	caler.call()
	var fenetre := voile.get_viewport()
	fenetre.size_changed.connect(caler)
	voile.tree_exiting.connect(func(): if is_instance_valid(fenetre) and fenetre.size_changed.is_connected(caler): fenetre.size_changed.disconnect(caler))
	var toile := page
	toile.item_rect_changed.connect(caler)
	voile.tree_exiting.connect(func(): if is_instance_valid(toile) and toile.item_rect_changed.is_connected(caler): toile.item_rect_changed.disconnect(caler))

## Liste à lignes façon Effectif (liste commune du Centre : bandeau de filtres en pastilles, en-têtes triables, survol de
## ligne). Clic sur la ligne ou le nom = fiche complète ; (i) après le nom = mini-fiche après 0,5 s.
static func _liste(ctx: Dictionary, parent: Node, people: Array, data: Dictionary, mode: String, groupes: Dictionary) -> void:
	var app: Control = ctx.app
	var season := int(data.get("season", 0))
	var warning := int(data.get("matchCap", {}).get("warning", 25))
	# La page carnet est en pixels réels : colonnes, corps et pastilles suivent la fenêtre (gabarit 1280 → ×2 en 2560),
	# pour garder des lignes lisibles façon Effectif à toutes les tailles.
	var s := clampf(L.C.density * 2.0, 1.0, 2.0)
	var f := roundi(13.0 + (s - 1.0) * 6.0)
	# Petit corps (en-têtes, pastilles, « 4/30 ») : jamais sous le plancher ; les colonnes qui le portent s'élargissent
	# d'autant (1280 × 720), prises sur la colonne du nom.
	var petit := maxi(L.C.plancher, f - 1)
	var plus := petit - (f - 1)
	var w := func(base: float) -> int: return roundi(base * s)
	var colonnes := [
		{"k": "nom", "t": "JOUEUR", "tri": true, "desc": false},
		{"k": "poste", "t": "POSTE", "w": w.call(114), "tri": true, "desc": false},
		{"k": "age", "t": "ÂGE", "w": w.call(30), "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
		{"k": "niv", "t": "NIV.", "w": w.call(36) + 6 * plus, "a": HORIZONTAL_ALIGNMENT_CENTER, "tri": true},
		{"k": "pot", "t": "POT.", "w": w.call(36) + 6 * plus, "a": HORIZONTAL_ALIGNMENT_CENTER, "tri": true},
		{"k": "saison", "t": "SAISON", "w": w.call(48), "a": HORIZONTAL_ALIGNMENT_CENTER, "tri": true},
		{"k": "min", "t": "MIN.", "w": w.call(40), "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
		{"k": "plafond", "t": "MATCHS", "w": w.call(84) + 4 * plus, "tri": true},
		{"k": "infirmerie", "t": "INFIRMERIE", "w": w.call(68) + 6 * plus, "tri": true},
		{"k": "jiff", "t": "JIFF", "w": w.call(42) + 2 * plus, "tri": true},
		{"k": "suivi", "t": "SUIVI", "w": w.call(66) + 6 * plus, "tri": true},
	]
	var lettre := (16.0 + 4.0 * s) / L.C.density
	var cellule := func(cel: Control, col: Dictionary, e: Dictionary):
		var al: HorizontalAlignment = col.get("a", HORIZONTAL_ALIGNMENT_LEFT)
		match str(col.k):
			"nom": _joueur(app, cel, e, f, roundi(22.0 + 3.0 * s))
			"poste": L._txt(cel, e.get("pos", "—"), f, Charte.IVOIRE_2, null, al, true)
			"age": L._txt(cel, G.n(e.get("age", "—")), f, Charte.IVOIRE, null, al, true)
			# Niveau et Potentiel : pastilles rondes des lettres du staff, comme l'Effectif (jamais un chiffre du moteur).
			"niv": cel.add_child(Notation.porte_pastille(Notation.lettre_champ(e, "rating", K.owned(e, true)), lettre, "FollowUpNiveau"))
			"pot": cel.add_child(Notation.porte_pastille(Notation.lettre_champ(e, "potential", K.owned(e)), lettre, "FollowUpPotentiel"))
			"saison":
				var n: Variant = ctx.crans.get(str(e.get("id", "")))
				if n == null:
					L._txt(cel, "—", f, Charte.IVOIRE_3, null, al, true)
					return
				var tendance := _pastille_tendance(int(n), "FollowUpSaison", s)
				tendance.size_flags_horizontal = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
				cel.add_child(tendance)
			"min": L._txt(cel, G.n(e.get("minutes", 0)), f, P.BLEU if int(e.get("minutes", 0)) > 0 else Charte.IVOIRE_3, null, al, true)
			"plafond":
				# Matchs en équipe première et plafond de la saison : mini-barre + « 4/30 ».
				var cap: Variant = e.get("matchCap")
				if not cap is Dictionary:
					L._txt(cel, G.n(e.get("appearances", 0)), f, Charte.IVOIRE_2, null, al, true)
					return
				var count := int(cap.get("count", e.get("appearances", 0)))
				var limit := maxi(1, int(cap.get("limit", 30)))
				var teinte: Color = P.ROUGE if count >= limit else P.ORANGE if count >= warning else P.VERT
				var barre := L._barre(cel, float(count) / float(limit), teinte, roundf(4.0 + s * 2.0))
				barre.name = "FollowUpPlafond"
				barre.custom_minimum_size.x = w.call(32)
				L._txt(cel, "%d/%d" % [count, limit], petit, teinte, L.C.BOLD)
			"infirmerie":
				var injury := int(e.get("injury", 0))
				if injury > 0: _pastille(cel, "✕ %d sem." % injury, P.ROUGE, petit).name = "FollowUpBlesse"
				else: L._txt(cel, "—", f, Charte.IVOIRE_3, null, al, true)
			"jiff":
				var jiff: Variant = e.get("jiff")
				if not jiff is Dictionary: L._txt(cel, "—", f, Charte.IVOIRE_3, null, al, true)
				elif jiff.get("status", false): _pastille(cel, "JIFF", P.VERT, petit).name = "FollowUpJiff"
				else: _pastille(cel, "%s/3" % G.n(jiff.get("centreSeasons", 0)), P.BLEU, petit).name = "FollowUpJiff"
			"suivi":
				if e.get("crack", false): _pastille(cel, "★ " + ("Prodige" if e.get("prodigy", false) else "Crack"), P.VIOLET, petit).name = "FollowUpCrack"
				var fin: Variant = e.get("contractEnd")
				if fin != null and int(fin) <= season: _pastille(cel, "Fin", P.ORANGE, petit).name = "FollowUpFinContrat"
				elif e.get("lastSeason", false): _pastille(cel, "Dernière", P.ORANGE, petit).name = "FollowUpDerniere"
				elif not e.get("crack", false): L._txt(cel, "—", f, Charte.IVOIRE_3, null, al, true)
	var cle := func(e: Dictionary, k: String) -> Variant:
		match k:
			"nom": return str(e.get("name", ""))
			"poste": return str(e.get("pos", ""))
			"age": return int(e.get("age", 0))
			"niv": return Notation.tri_champ(e, "rating", K.owned(e, true))
			"pot": return Notation.tri_champ(e, "potential", K.owned(e))
			"saison": return ctx.crans.get(str(e.get("id", "")))
			"min": return int(e.get("minutes", 0))
			"plafond": return int(e.get("matchCap", {}).get("count", 0)) if e.get("matchCap") is Dictionary else int(e.get("appearances", 0))
			"infirmerie": return int(e.get("injury", 0))
			"jiff": return (10 if e.jiff.get("status", false) else int(e.jiff.get("centreSeasons", 0))) if e.get("jiff") is Dictionary else null
			"suivi": return (2 if e.get("prodigy", false) else 1) if e.get("crack", false) else 0
		return null
	var au_clic := func(e: Dictionary, _l: Control):
		var id := str(e.get("id", ""))
		if id.is_empty(): return
		var cible := {"kind": "academy", "id": id}
		if not app.navigation_controller.entity_available(cible): cible = {"kind": "player", "id": id, "section": ""}
		app.navigation_controller.open_entity(cible)
	var filtres := func(fl: Control):
		for d: Array in [["juniors", "Juniors · 16-17 ans", P.BLEU], ["espoirs", "Espoirs · 18-21 ans", P.TURQUOISE]]:
			var valeur := str(d[0])
			var b := L._pilule(fl, str(d[1]), d[2], mode == valeur, func():
				ctx.state.mode = valeur
				app._render(), "FollowUp" + valeur.capitalize(), G.n(groupes.get(valeur, 0)))
			b.set_meta("follow_up_mode", valeur)
	var bloc := L._liste(ctx, parent, colonnes, people, cellule, cle, au_clic, func(e: Dictionary, _r: int): return "FollowUpLigne_" + str(e.get("id", "")).validate_node_name(), "FollowUpListe", filtres, [], ["niv", true])
	# En-têtes à la taille du corps ; la feuille carnet ne repeint pas ces contrôles (déjà à la charte).
	var entete := bloc.find_child("FollowUpListeEntete", true, false)
	if entete != null:
		for b: Node in entete.get_children():
			if b is Button: (b as Button).add_theme_font_size_override("font_size", petit)
	L._marquer(bloc)

## Cellule « joueur » : visage, nom, (i) juste après le nom (mini-fiche après 0,5 s) ; clic = fiche complète (ligne).
static func _joueur(app: Control, cel: Control, e: Dictionary, f: int, cote: int) -> void:
	L._portrait(cel, e, cote)
	var nom := L._txt(cel, e.get("name", ""), f, Charte.IVOIRE, L.C.BODY)
	nom.name = "FollowUpNom"
	nom.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var id := str(e.get("id", ""))
	if id.is_empty(): return
	var info := L.CarteSurvol.lier_info(app, nom, id, "academy")
	# Le (i) reste au niveau de la liste : une petite fenêtre ouverte par-dessus le recouvre (pas de z-index propre).
	if info != null: info.z_index = 0
	# Nom long : tronqué avec « … », le (i) reste entier juste à côté (place gardée dans la cellule).
	# (Texte raccourci à la main : un Label à clip_text couperait aussi le (i), qui est son enfant.)
	var complet := nom.text
	var reserve := float(cote) + 6.0 + (info.size.x + 8.0 if info != null else 0.0)
	nom.text = complet.left(3) + "…" if complet.length() > 4 else complet
	var ajuster := func():
		if not is_instance_valid(nom) or not is_instance_valid(cel) or cel.size.x <= 0.0: return
		var place := cel.size.x - reserve
		var t := complet
		if L._mesure(t, f, L.C.BODY) > place:
			while t.length() > 3 and L._mesure(t + "…", f, L.C.BODY) > place: t = t.left(t.length() - 1)
			t = t.strip_edges() + "…"
		if nom.text != t: nom.text = t
	cel.resized.connect(ajuster)

## Pastille d'état d'une cellule (voile de la couleur + mot), au corps de la liste.
static func _pastille(parent: Node, texte: String, couleur: Color, taille: int) -> PanelContainer:
	var p := L._pastille(parent, texte, couleur)
	for l: Node in p.find_children("*", "Label", true, false): (l as Label).add_theme_font_size_override("font_size", taille)
	return p
