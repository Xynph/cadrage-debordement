extends "res://ui/contextual/match_between_xv.gd"
## Récap du match (façon « Match Events » de FM, choix de Léo du 29/12/2026) : les deux équipes et le score en tête,
## essais (essai de pénalité compris) et cartons rangés du côté de leur équipe, joueur et minutes ; sous chaque équipe,
## une petite ligne dit les autres points (pénalités, drops, transformations). Lu dans les repères montrés par le
## terrain : rien d'un fait pas encore joué, aucun calcul sportif.

## Points de chaque côté, lus dans les repères : {essais: [{i, nom, minute, penalite}], cartons: [{i, nom, minute, rouge}],
## penalites: [minute], drops: [minute], transformations: [minute]}.
static func recap_cote(reperes: Array, scores: Dictionary, cote: int) -> Dictionary:
	var sortie := {"essais": [], "cartons": [], "penalites": [], "drops": [], "transformations": []}
	var avant := 0
	for repere: Variant in reperes:
		if not repere is Dictionary: continue
		var marque: Variant = repere.get("score") if repere.get("score") is Array else scores.get(int(repere.get("i", -1)))
		var a_ce_cote := int(repere.get("equipe", -1)) == cote
		var kind := str(repere.get("kind", ""))
		var apres := avant
		if marque is Array and (marque as Array).size() == 2: apres = int(marque[cote])
		var gain := apres - avant
		avant = apres
		if not a_ce_cote: continue
		var fait := {"i": int(repere.get("i", -1)), "nom": str(repere.get("nom", "")).strip_edges(), "minute": str(repere.get("horloge", "")), "rouge": bool(repere.get("rouge", false))}
		var loi := str(repere.get("loi", ""))
		if kind == "card": sortie.cartons.append(fait)
		elif kind == "try":
			fait["penalite"] = loi == "essai-penalite"
			sortie.essais.append(fait)
			# Transformation comptée sur la ligne de l'essai : le score monte de 7.
			if gain == 7 and not fait.penalite: sortie.transformations.append(fait.minute)
		elif loi == "drop-reussi": sortie.drops.append(fait.minute)
		else: sortie.penalites.append(fait.minute)
	return sortie

## « Pénalités 12′, 31′ · Drop 38′ » : les points marqués hors essai (vide sans rien).
static func ligne_points(cote: Dictionary) -> String:
	var morceaux: Array = []
	for bloc: Array in [["Pénalité", "Pénalités", cote.penalites], ["Drop", "Drops", cote.drops], ["Transformation", "Transformations", cote.transformations]]:
		var minutes: Array = bloc[2]
		if minutes.is_empty(): continue
		morceaux.append("%s %s" % [bloc[0] if minutes.size() == 1 else bloc[1], ", ".join(minutes)])
	return " · ".join(morceaux)

## Lignes d'une colonne : une par joueur et par sorte (« Garnier 12′, 45′ »), l'ordre du premier fait.
static func lignes_cote(cote: Dictionary) -> Array:
	var sortie: Array = []
	for sorte: String in ["essais", "cartons"]:
		for fait: Dictionary in cote[sorte]:
			var kind := "try" if sorte == "essais" else "card"
			var qui := str(fait.nom)
			if sorte == "essais" and fait.get("penalite", false): qui = "Essai de pénalité"
			if qui.is_empty(): qui = "Essai" if sorte == "essais" else "Carton"
			var memes := sortie.filter(func(l: Dictionary): return l.kind == kind and l.qui == qui and l.rouge == fait.rouge)
			if memes.is_empty(): sortie.append({"i": fait.i, "faits": [fait.i], "kind": kind, "qui": qui, "rouge": fait.rouge, "minutes": [fait.minute]})
			else:
				(memes[0].minutes as Array).append(fait.minute)
				(memes[0].faits as Array).append(fait.i)
	return sortie

## Récap dans `boite` (colonne vidée puis remplie). `equipes` dans l'ordre du moteur (qui reçoit à gauche).
func _poser_recap(boite: VBoxContainer, reperes: Array, equipes: Array, score: Array, prefixe: String) -> void:
	S.clear(boite)
	# Petite fenêtre : tout un peu plus serré, sans descendre sous 12 px (fpx).
	var serre := _compact()
	boite.add_theme_constant_override("separation", 0 if serre else px(6))
	var tete := S.G.h(px(8))
	tete.name = prefixe + "Head"
	boite.add_child(tete)
	for k in 2:
		var club: Dictionary = equipes[k] if k < equipes.size() and equipes[k] is Dictionary else {}
		var cote_tete := S.G.h(px(6))
		S.G.fill(cote_tete)
		cote_tete.alignment = BoxContainer.ALIGNMENT_BEGIN if k == 0 else BoxContainer.ALIGNMENT_END
		var sigle := _texte(S.G.club_abbr(club) if not club.is_empty() else "", 22, IVOIRE, false, true)
		sigle.add_theme_font_override("font", Charte.TITRE_FICHE)
		sigle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var blason: Control = _ecusson(club, px(28)) if not club.is_empty() else null
		for piece: Control in ([blason, sigle] if k == 0 else [sigle, blason]):
			if piece == null: continue
			piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cote_tete.add_child(piece)
		if k == 1:
			var marque := _texte("%d : %d" % [int(score[0]), int(score[1])] if score.size() == 2 else "", 30, IVOIRE, false, true)
			marque.name = prefixe + "Score"
			marque.add_theme_font_override("font", TITRES_EXTRA)
			tete.add_child(marque)
		tete.add_child(cote_tete)
	var filet := ColorRect.new()
	filet.color = TRAIT
	filet.custom_minimum_size.y = 1
	boite.add_child(filet)
	var colonnes := S.G.h(px(12))
	colonnes.name = prefixe + "Columns"
	boite.add_child(colonnes)
	var bas := S.G.h(px(12))
	bas.name = prefixe + "Points"
	boite.add_child(bas)
	var teintes := _teintes_duel()
	var haut := domination._haut()
	for k in 2:
		var donnees := recap_cote(reperes, domination.scores, k)
		var colonne := S.G.v(0 if serre else px(2))
		colonne.name = prefixe + "Side%d" % k
		colonne.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		S.G.fill(colonne)
		colonnes.add_child(colonne)
		var lignes := lignes_cote(donnees)
		if lignes.is_empty():
			var vide := _texte("—", 20, FAIBLE, false, true)
			vide.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			colonne.add_child(vide)
		for n in lignes.size():
			colonne.add_child(_ligne_recap(lignes[n], k, teintes[0 if k == haut else 1], prefixe + "Line%d_%d" % [k, n], equipes))
		# Les autres points, une sorte par ligne, en retrait.
		var autres := ligne_points(donnees).replace(" · ", "\n")
		if serre: autres = autres.replace("Transformation", "Transf.").replace("Transf.s", "Transf.")
		var points := _texte(autres, 16, FAIBLE, true)
		points.name = prefixe + "Points%d" % k
		points.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		S.G.fill(points)
		if serre: points.add_theme_constant_override("line_spacing", -2)
		bas.add_child(points)

func _ligne_recap(entree: Dictionary, cote: int, teinte: Color, nom_noeud: String, equipes: Array) -> Control:
	var ligne := PanelContainer.new()
	ligne.name = nom_noeud
	ligne.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	ligne.set_meta("i", int(entree.i))
	ligne.set_meta("kind", str(entree.kind))
	ligne.set_meta("faits", entree.faits)
	var rang := S.G.h(px(6))
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.alignment = BoxContainer.ALIGNMENT_BEGIN if cote == 0 else BoxContainer.ALIGNMENT_END
	ligne.add_child(rang)
	var icone := Icone.new()
	icone.kind = str(entree.kind)
	icone.rouge = bool(entree.rouge)
	icone.teinte = teinte
	icone.custom_minimum_size = Vector2(px(22 if str(entree.kind) == "try" else 18), px(22 if str(entree.kind) == "try" else 18))
	icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Le nom puis ses minutes ; trop long, il revient à la ligne (jamais coupé).
	var qui := str(entree.qui)
	# Petite fenêtre : initiale et nom, comme sur les cartes de Mon XV.
	if _compact() and qui.contains(" ") and not qui.begins_with("Essai"): qui = "%s. %s" % [qui.left(1), qui.substr(qui.find(" ") + 1)]
	var essai: bool = str(entree.kind) == "try"
	# Les essais ressortent (plus grands, en gras) ; les cartons restent en retrait.
	var texte := _texte("%s %s" % [qui, ", ".join(entree.minutes)], 21 if essai else 18, IVOIRE if essai else DOUX, true)
	if essai: texte.add_theme_font_override("font", TITRES_EXTRA)
	if _compact():
		texte.add_theme_constant_override("line_spacing", -2)
		rang.add_theme_constant_override("separation", px(4))
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if cote == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.G.fill(texte)
	for piece: Control in ([icone, texte] if cote == 0 else [texte, icone]): rang.add_child(piece)
	var i := int(entree.i)
	if i >= 0:
		ligne.mouse_filter = Control.MOUSE_FILTER_STOP
		ligne.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ligne.gui_input.connect(func(e: InputEvent):
			var clic := e as InputEventMouseButton
			if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
				ligne.accept_event()
				journal_demande.emit(i))
	return ligne
