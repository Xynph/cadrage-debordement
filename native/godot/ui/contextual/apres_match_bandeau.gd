extends "res://ui/contextual/apres_match_joueurs.gd"
## Après-match (apres_match.gd), morceau : grand bandeau du score (choix de Léo du 08/12/2026, « C mais avec grand bandeau
## du score du B ») : les deux clubs aux bords, au centre le résultat, le score géant, la phrase-titre du match, puis essais, classement, homme du
## match, bonus et forme. Le menu Plus garde ses entrées (statistiques, classements, calendrier du jour).
## Chaîne d'héritage de l'écran : socle ← outils ← joueurs ← bandeau ← verdict ← bilan ← classement ← apres_match.gd.

func _bandeau() -> Control:
	var bandeau := PanelContainer.new()
	bandeau.name = "ApresMatchBandeau"
	bandeau.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU, 0, 0, -1, -1, Charte.RAYON_PANNEAU))
	bandeau.custom_minimum_size.y = _d(150)
	# Les teintes des deux clubs (exception de Léo : bandeaux aux couleurs des clubs) restent dans l'arrondi du panneau.
	bandeau.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_voile_clubs(bandeau)
	var marge := MarginContainer.new()
	for bord: Array in [["left", 36], ["right", 36], ["top", 10], ["bottom", 12]]: marge.add_theme_constant_override("margin_" + str(bord[0]), _d(bord[1]))
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.add_child(marge)
	var ligne := _h(16)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.add_child(ligne)
	var equipes: Array = _live().get("teams", [])
	var plaques: Array[Control] = []
	for cote in 2:
		var club: Dictionary = equipes[cote] if cote < equipes.size() and equipes[cote] is Dictionary else {}
		plaques.append(_plaque(club, cote))
	ligne.add_child(plaques[0])
	ligne.add_child(_centre_score())
	ligne.add_child(plaques[1])
	return bandeau

## Teinte sombre de chaque club sur son bord, rien au centre (le score reste sur le panneau).
func _voile_clubs(parent: Control) -> void:
	var equipes: Array = _live().get("teams", [])
	var teintes: Array[Color] = []
	for cote in 2:
		var club: Dictionary = equipes[cote] if cote < equipes.size() and equipes[cote] is Dictionary else {}
		var c := _couleur(club)
		teintes.append(Color(C.readable_primary_fill(c), 0.55) if c.a > 0 else Color(Charte.PANNEAU_3, 0.0))
	var gradient := Gradient.new()
	gradient.set_color(0, teintes[0])
	gradient.set_color(1, teintes[1])
	gradient.add_point(0.38, Color(teintes[0], 0.0))
	gradient.add_point(0.62, Color(teintes[1], 0.0))
	var image := GradientTexture2D.new()
	image.gradient = gradient
	image.fill_from = Vector2.ZERO
	image.fill_to = Vector2.RIGHT
	var voile := TextureRect.new()
	voile.name = "ApresMatchVoile"
	voile.texture = image
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.stretch_mode = TextureRect.STRETCH_SCALE
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(voile)

## Centre du bandeau : résultat et lieu, score géant, lignes d'information.
func _centre_score() -> VBoxContainer:
	var centre := _v(2)
	centre.name = "ApresMatchCentre"
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	C.fill(centre, false, 1.7)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var haut := HFlowContainer.new()
	haut.alignment = FlowContainer.ALIGNMENT_CENTER
	haut.add_theme_constant_override("h_separation", _d(12))
	haut.add_theme_constant_override("v_separation", _d(2))
	haut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(haut)
	var verdict := _h(8)
	verdict.name = "ApresMatchResultat"
	var lettre: String = {"victoire": "V", "defaite": "D", "nul": "N"}.get(issue(), "N")
	verdict.add_child(_pastille(lettre, 40, 28, 18))
	var mot := _texte({"victoire": "Victoire", "defaite": "Défaite", "nul": "Match nul"}.get(issue(), "Match nul").to_upper(), 22, Charte.IVOIRE, Charte.TITRE_EXTRA)
	mot.name = "ApresMatchVerdict"
	verdict.add_child(mot)
	haut.add_child(verdict)
	var departage := texte_departage()
	if not departage.is_empty():
		var d := _texte(departage, 16, Charte.OR, Charte.TITRE_GRAS)
		d.name = "ApresMatchDepartage"
		haut.add_child(d)
	var lieu: Array[String] = []
	for morceau: String in [_nom_competition(), _etape_courte(), P.fixture_venue(_fixture(), false) if not _fixture().is_empty() else "", P.fixture_date(_fixture()) if not _fixture().is_empty() else ""]:
		if not morceau.is_empty(): lieu.append(morceau)
	if not lieu.is_empty():
		var contexte := _texte(" · ".join(PackedStringArray(lieu)), 14, Charte.IVOIRE_2)
		contexte.name = "ApresMatchContexte"
		if Amicaux.hors_championnat(_fixture()): haut.add_child(CompetitionTag.rangee(contexte, str(_fixture().get("international", {}).get("competitionId", "")) if Amicaux.selection(_fixture()) else "amical", model, "ApresMatchCompetition", _d(22)))
		else: haut.add_child(contexte)
	haut.add_child(_menu_plus())
	var score: Array = _live().get("score", [0, 0])
	var chiffres := _texte("%d – %d" % [int(score[0]) if score.size() > 0 else 0, int(score[1]) if score.size() > 1 else 0], 88, Charte.IVOIRE, Charte.TITRE_EXTRA)
	chiffres.name = "ApresMatchScoreChiffres"
	chiffres.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var phrase := phrase_titre()
	if phrase.is_empty(): centre.add_child(chiffres)
	else:
		# La phrase prend la place du blanc de la police au-dessus et au-dessous des chiffres : le bandeau garde sa hauteur.
		var cadre := Control.new()
		cadre.name = "ApresMatchScoreCadre"
		cadre.custom_minimum_size = Vector2(chiffres.get_minimum_size().x, _d(72))
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_child(chiffres)
		chiffres.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		chiffres.grow_horizontal = Control.GROW_DIRECTION_BOTH
		chiffres.grow_vertical = Control.GROW_DIRECTION_BOTH
		centre.add_child(cadre)
		var recit := _texte(phrase, 24, Charte.IVOIRE, Charte.TITRE_GRAS)
		recit.name = "ApresMatchTitre"
		recit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		centre.add_child(recit)
	var infos := _infos()
	if infos != null: centre.add_child(infos)
	return centre

## Récit du match (moteur : match-recit.cjs) : {titre:{cle, texte}, souvenir:{cle, joueur, nom, texte}} ; {} sans récit.
func _recit(partie: String) -> Dictionary:
	var recit: Variant = _direct().get("recit")
	var bloc: Variant = recit.get(partie) if recit is Dictionary else null
	return bloc if bloc is Dictionary and not str(bloc.get("texte", "")).is_empty() else {}

func phrase_titre() -> String:
	return str(_recit("titre").get("texte", ""))

## Mot du départage, écrit seulement quand il existe : tour à élimination (qualification / élimination), prolongation,
## motif du moteur (« aux tirs au but », « au nombre d’essais »…).
func texte_departage() -> String:
	var decision: Variant = _live().get("decision")
	var motif := str(decision.get("motif", "")) if decision is Dictionary else ""
	var prolongation := decision is Dictionary and bool(decision.get("extraTime", false))
	var tour: bool = str(_fixture().get("phase", "")) in ["barrage", "r16", "quarter", "elimination", "semi"]
	var suite: Array[String] = []
	if prolongation: suite.append("APRÈS PROLONGATION")
	if not motif.is_empty(): suite.append(motif.to_upper())
	var texte := " · ".join(PackedStringArray(suite))
	if tour and issue() != "nul": texte = ("QUALIFICATION" if issue() == "victoire" else "ÉLIMINATION") + (" " + texte if not texte.is_empty() else "")
	return texte

func _menu_plus() -> MenuButton:
	var plus := MenuButton.new()
	plus.name = "ApresMatchPlus"
	plus.text = "Plus  ▾"
	plus.flat = false
	# Bouton secondaire de la charte : pilule à contour FILET, focus doré.
	C.style_bouton_contour(plus, 13)
	for look in ["normal", "disabled"]:
		var s := (plus.get_theme_stylebox(look) as StyleBoxFlat).duplicate() as StyleBoxFlat
		s.bg_color = Color(Charte.PANNEAU, 0.85)
		s.content_margin_top = _d(2)
		s.content_margin_bottom = _d(2)
		plus.add_theme_stylebox_override(look, s)
	plus.add_theme_font_override("font", Charte.TEXTE)
	plus.add_theme_font_size_override("font_size", _f(13))
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.set_meta("contextual_enabled", true)
	var menu := plus.get_popup()
	var cibles: Array = [{"kind": "detail", "ouvert": true}]
	menu.add_item("Statistiques, notes et journal", 0)
	if not _entres().is_empty():
		menu.add_item("Les finisseurs", cibles.size())
		cibles.append({"kind": "detail", "ouvert": true, "page": "finisseurs"})
	var competition := str(_fixture().get("competitionId", ""))
	if not _classement().is_empty() and not competition.is_empty():
		menu.add_item("Classements de la compétition", cibles.size())
		cibles.append({"kind": "competition", "id": competition})
	var date := str(_fixture().get("date", ""))
	if not date.is_empty():
		menu.add_item("Calendrier du jour", cibles.size())
		cibles.append({"kind": "date", "id": date})
	plus.set_meta("cibles", cibles)
	menu.id_pressed.connect(func(id: int): if id >= 0 and id < cibles.size(): ouvrir(cibles[id]))
	return plus

## Plaque d'un club au bord du bandeau : grand écusson et nom (lien vers sa fiche ; sigle si le nom ne tient pas).
func _plaque(club: Dictionary, cote: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "ApresMatchPlaque%d" % cote
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	C.fill(p)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rang := _h(18)
	rang.alignment = BoxContainer.ALIGNMENT_BEGIN if cote == 0 else BoxContainer.ALIGNMENT_END
	p.add_child(rang)
	var sigle := _sigle(club, 64, 56, 24)
	var complet := G.club_name(club).to_upper()
	var nom: Control
	if club.get("id") != null:
		var lien := _lien(complet, {"kind": "club", "id": _cle_id(club.get("id"))}, 34)
		lien.add_theme_font_override("font", Charte.TITRE_EXTRA)
		lien.alignment = HORIZONTAL_ALIGNMENT_LEFT if cote == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		C.fill(lien)
		_lien_adaptatif(lien, complet, G.club_abbr(club))
		lien.tooltip_text = G.club_name(club)
		nom = lien
	else:
		nom = _texte(complet, 34, Charte.IVOIRE, Charte.TITRE_EXTRA)
		C.fill(nom)
		(nom as Label).clip_text = true
		(nom as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if cote == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	nom.name = "ApresMatchClub%d" % cote
	if cote == 0:
		rang.add_child(sigle)
		rang.add_child(nom)
	else:
		rang.add_child(nom)
		rang.add_child(sigle)
	return p

func _notre_ligne() -> Dictionary:
	for r: Variant in _classement():
		if r is Dictionary and bool(r.get("nous", false)): return r
	return {}

## Lignes d'information sous le score : essais, classement avant → après (▲▼), homme du match et sa note, bonus de la
## journée des deux clubs, forme. Une donnée absente (match amical, sélection : pas de classement) est omise.
func _infos() -> Control:
	var flux := HFlowContainer.new()
	flux.name = "ApresMatchInfos"
	flux.alignment = FlowContainer.ALIGNMENT_CENTER
	flux.add_theme_constant_override("h_separation", _d(12))
	flux.add_theme_constant_override("v_separation", _d(2))
	flux.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blocs: Array[Control] = []
	var essais: Variant = _live().get("tries")
	if essais is Array and essais.size() == 2:
		var bloc := _h(6)
		bloc.name = "ApresMatchEssais"
		bloc.add_child(_texte("Essais", 15, Charte.IVOIRE_2))
		bloc.add_child(_texte("%d – %d" % [int(essais[0]), int(essais[1])], 15, Charte.IVOIRE, texte_gras()))
		blocs.append(bloc)
	var nous := _notre_ligne()
	if not nous.is_empty():
		var bloc := _h(5)
		bloc.name = "ApresMatchRang"
		bloc.add_child(_texte("Classement", 15, Charte.IVOIRE_2))
		var avant: Variant = nous.get("rangOfficiel")
		var rang := int(nous.get("rang", 0))
		var valeur := (ordinal(int(avant)) + " → " if avant is float or avant is int else "") + ordinal(rang)
		var competition := str(_fixture().get("competitionId", ""))
		if competition.is_empty(): bloc.add_child(_texte(valeur, 15, Charte.IVOIRE, texte_gras()))
		else:
			var lien_rang := _lien(valeur, {"kind": "competition", "id": competition}, 15)
			lien_rang.name = "ApresMatchRangLien"
			lien_rang.add_theme_font_override("font", texte_gras())
			_aide(lien_rang, "Classements de la compétition")
			bloc.add_child(lien_rang)
		if avant is float or avant is int:
			var delta := int(nous.get("delta", 0))
			if delta != 0:
				bloc.add_child(_triangle(delta > 0, Charte.GAIN if delta > 0 else Charte.PERTE))
				var ecart := _texte(str(absi(delta)), 15, Charte.GAIN if delta > 0 else Charte.PERTE, texte_gras())
				ecart.name = "ApresMatchRangDelta"
				bloc.add_child(ecart)
			else: bloc.add_child(_texte("=", 15, Charte.IVOIRE_2, texte_gras()))
		blocs.append(bloc)
	var homme: Variant = _direct().get("hommeDuMatch")
	if homme is Dictionary and not str(homme.get("nom", "")).is_empty():
		var bloc := _h(5)
		bloc.name = "ApresMatchHomme"
		bloc.add_child(_texte("Homme du match", 15, Charte.IVOIRE_2))
		bloc.add_child(_lien_joueur(str(homme.get("joueur", "")), str(homme.get("nom", "")), int(homme.get("camp", -1)), 15, texte_gras()))
		if homme.get("note") is float or homme.get("note") is int: bloc.add_child(_pastille_note(float(homme.note), 15))
		blocs.append(bloc)
	var bonus := _bonus()
	if not bonus.is_empty():
		var bloc := _h(6)
		bloc.name = "ApresMatchBonus"
		bloc.add_child(_texte("Bonus", 15, Charte.IVOIRE_2))
		bloc.add_child(_texte("%d – %d" % [bonus[0], bonus[1]], 15, Charte.IVOIRE, texte_gras()))
		blocs.append(bloc)
	var forme := forme_vnd(nous.get("forme", []) if nous.get("forme") is Array else [])
	if not forme.is_empty():
		var bloc := _h(3)
		bloc.name = "ApresMatchForme"
		var titre := _texte("Forme", 15, Charte.IVOIRE_2)
		titre.custom_minimum_size.x = titre.get_minimum_size().x + _d(3)
		bloc.add_child(titre)
		for lettre: String in forme.slice(maxi(0, forme.size() - 5)): bloc.add_child(_pastille(lettre, 22, 16, 11))
		blocs.append(bloc)
	if blocs.is_empty(): return null
	for k in blocs.size():
		if k > 0:
			var point := _texte("·", 15, Charte.IVOIRE_3)
			point.name = "ApresMatchPoint%d" % k
			flux.add_child(point)
		flux.add_child(blocs[k])
	flux.sort_children.connect(_cacher_points_de_coupure.bind(flux))
	return flux

## Un « · » ne finit ni ne commence une ligne : quand le bandeau passe à la ligne, il s'efface (sa place reste, la mise en
## ligne ne change pas).
func _cacher_points_de_coupure(flux: HFlowContainer) -> void:
	for i in range(1, flux.get_child_count() - 1):
		var point := flux.get_child(i) as Label
		if point == null: continue
		var y := point.get_rect().get_center().y
		var meme_ligne := true
		for voisin: Control in [flux.get_child(i - 1), flux.get_child(i + 1)]:
			if absf(voisin.get_rect().get_center().y - y) > point.size.y * 0.5: meme_ligne = false
		point.self_modulate.a = 1.0 if meme_ligne else 0.0

## Points de bonus de la journée des deux clubs du match, dans l'ordre du score ; [] sans classement.
func _bonus() -> Array:
	var equipes: Array = _live().get("teams", [])
	if equipes.size() != 2: return []
	var sortie: Array = []
	for e: Variant in equipes:
		var trouve := false
		for r: Variant in _classement():
			if r is Dictionary and e is Dictionary and _cle_id(e.get("id")) == _cle_id(r.get("clubId")):
				sortie.append(int(r.get("bonusOff", 0)) + int(r.get("bonusDef", 0)))
				trouve = true
		if not trouve: return []
	return sortie

## Note de match dans sa pastille (barème unique des notes, chiffre toujours écrit).
func _pastille_note(note: float, taille: float = 13) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "PastilleNote"
	var s := StyleBoxFlat.new()
	s.bg_color = Charte.couleur_note(note)
	s.set_corner_radius_all(Charte.RAYON_PETIT)
	s.anti_aliasing = true
	s.content_margin_left = _d(6)
	s.content_margin_right = _d(6)
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _texte(note_texte(note), taille, Charte.encre_note(note), Charte.TITRE_EXTRA)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p
