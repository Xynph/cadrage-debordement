extends "res://ui/contextual/apres_match_joueurs.gd"
## Après-match (apres_match.gd), morceau : haut de l'écran. Grand bandeau du score (choix de Léo du 08/12/2026, « C mais avec
## grand bandeau du score du B ») à la couleur du résultat (victoire verte à confettis, nul bleu-gris, défaite rouge sombre) :
## les deux blasons aux bords, au centre le verdict en grand, le score géant, la phrase-titre du match, puis essais,
## classement, bonus et forme ; à droite l'homme du match, son visage en grand. Le menu Plus garde ses entrées (statistiques, classements, calendrier du jour).
## Chaîne d'héritage de l'écran : socle ← outils ← joueurs ← bandeau ← verdict ← bilan ← classement ← apres_match.gd.

## Teintes du résultat : fond du bandeau, halo derrière le score et mot du verdict. Le mot est toujours écrit : la couleur
## n'est jamais seule à dire le résultat.
func teintes_issue() -> Dictionary:
	match issue():
		"victoire": return {"fond": Charte.VERT_FRANC.darkened(0.3), "halo": Color(Charte.GAIN, 0.5), "mot": Charte.VERT_CLAIR}
		"defaite": return {"fond": Charte.PERTE.darkened(0.68), "halo": Color(Charte.PERTE, 0.34), "mot": Charte.PERTE.lightened(0.38)}
	return {"fond": Charte.MORAL.darkened(0.66).lerp(Charte.PANNEAU_3, 0.35), "halo": Color(Charte.MORAL, 0.32), "mot": Charte.IVOIRE}

## Confettis d'une victoire : dessinés une seule fois, aux couleurs du club ; épars au centre, denses sur les bords.
class Confettis extends Control:
	const NOMBRE := 90
	var tons: Array[Color] = []
	func _init() -> void:
		name = "ApresMatchConfettis"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if tons.is_empty() or size.x < 2.0: return
		for i in NOMBRE:
			# Suite à pas irrationnels : répartie sans hasard, la même à chaque affichage.
			var x := fmod(0.137 + i * 0.618034, 1.0)
			var y := fmod(0.271 + i * 0.754878, 1.0)
			var bord := absf(x - 0.5) * 2.0
			var cote := size.y * (0.022 + 0.02 * fmod(i * 0.37, 1.0))
			draw_set_transform(Vector2(x * size.x, y * size.y), i * 2.4)
			draw_rect(Rect2(-cote, -cote * 0.45, cote * 2.0, cote * 0.9), Color(tons[i % tons.size()], 0.14 + 0.5 * bord * bord))
		draw_set_transform(Vector2.ZERO)

func _degrade(depart: Color, arrivee: Color, de: Vector2, vers: Vector2, rond: bool = false) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, depart)
	gradient.set_color(1, arrivee)
	var image := GradientTexture2D.new()
	image.width = 128
	image.height = 128
	image.gradient = gradient
	image.fill = GradientTexture2D.FILL_RADIAL if rond else GradientTexture2D.FILL_LINEAR
	image.fill_from = de
	image.fill_to = vers
	var voile := TextureRect.new()
	voile.texture = image
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.stretch_mode = TextureRect.STRETCH_SCALE
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return voile

## Lueur du résultat sur le haut de tout l'écran, derrière les panneaux.
func _lueur_issue() -> Control:
	var halo: Color = teintes_issue().halo
	var lueur := _degrade(Color(halo, halo.a * 0.8), Color(halo, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 0.6))
	lueur.name = "ApresMatchLueur"
	return lueur

## Haut de l'écran : le grand bandeau du résultat et, à sa droite, l'homme du match.
func _tete() -> Control:
	var rang := _h(16)
	rang.name = "ApresMatchTete"
	rang.add_child(C.fill(_bandeau(), false, 1440))
	var homme := _homme_du_match()
	if homme != null: rang.add_child(homme)
	return rang

func _bandeau() -> Control:
	var teintes := teintes_issue()
	var bandeau := PanelContainer.new()
	bandeau.name = "ApresMatchBandeau"
	bandeau.add_theme_stylebox_override("panel", _fond(teintes.fond, 0, 0, -1, -1, Charte.RAYON_PANNEAU))
	bandeau.custom_minimum_size.y = _d(200)
	# Les teintes des deux clubs (exception de Léo : bandeaux aux couleurs des clubs) restent dans l'arrondi du panneau.
	bandeau.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_voile_clubs(bandeau)
	bandeau.add_child(_degrade(teintes.halo, Color(teintes.halo, 0.0), Vector2(0.5, 0.5), Vector2(0.5, 1.15), true))
	if issue() == "victoire":
		var fete := Confettis.new()
		var club := _couleur(_equipe(_camp()))
		fete.tons = [Charte.IVOIRE, Charte.VERT_CLAIR, Charte.club_trait(club) if club.a > 0 else Charte.GAIN]
		bandeau.add_child(fete)
	var marge := MarginContainer.new()
	for bord: Array in [["left", 24], ["right", 24], ["top", 10], ["bottom", 10]]: marge.add_theme_constant_override("margin_" + str(bord[0]), _d(bord[1]))
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.add_child(marge)
	var ligne := _h(12)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.add_child(ligne)
	ligne.add_child(_plaque(_equipe(0), 0))
	ligne.add_child(_centre_score())
	ligne.add_child(_plaque(_equipe(1), 1))
	return bandeau

## Teinte sombre de chaque club sur son bord, rien au centre (le score reste sur la couleur du résultat).
func _voile_clubs(parent: Control) -> void:
	for cote in 2:
		var c := _couleur(_equipe(cote))
		if c.a <= 0.0: continue
		var teinte := C.readable_primary_fill(c)
		var bord := Vector2(float(cote), 0.5)
		var voile := _degrade(Color(teinte, 0.85), Color(teinte, 0.0), bord, Vector2(0.27 if cote == 0 else 0.73, 0.5))
		voile.name = "ApresMatchVoile%d" % cote
		parent.add_child(voile)

## Texte posé dans une hauteur fixe : le blanc de la police au-dessus et au-dessous des grandes lettres ne grandit pas le bandeau.
func _serre(label: Label, hauteur: float, nom: String) -> Control:
	var cadre := Control.new()
	cadre.name = nom
	# Hors de l'arbre, un Label ne connaît pas encore sa largeur : elle est lue dans sa police.
	cadre.custom_minimum_size = Vector2(ceilf(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x), _d(hauteur))
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	return cadre

## Centre du bandeau : lieu, grand verdict, score géant, phrase du match, lignes d'information.
func _centre_score() -> VBoxContainer:
	var centre := _v(2)
	centre.name = "ApresMatchCentre"
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	C.fill(centre, false, 3.0)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var haut := HFlowContainer.new()
	haut.alignment = FlowContainer.ALIGNMENT_CENTER
	haut.add_theme_constant_override("h_separation", _d(12))
	haut.add_theme_constant_override("v_separation", _d(2))
	haut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(haut)
	var lieu: Array[String] = []
	for morceau: String in [_nom_competition(), _etape_courte(), P.fixture_venue(_fixture(), false) if not _fixture().is_empty() else "", P.fixture_date(_fixture()) if not _fixture().is_empty() else ""]:
		if not morceau.is_empty(): lieu.append(morceau)
	if not lieu.is_empty():
		var contexte := _texte(" · ".join(PackedStringArray(lieu)), 14, Color(Charte.IVOIRE, 0.86))
		contexte.name = "ApresMatchContexte"
		if Amicaux.hors_championnat(_fixture()): haut.add_child(CompetitionTag.rangee(contexte, str(_fixture().get("international", {}).get("competitionId", "")) if Amicaux.selection(_fixture()) else "amical", model, "ApresMatchCompetition", _d(22)))
		else: haut.add_child(contexte)
	haut.add_child(_menu_plus())
	var verdict := _h(12)
	verdict.name = "ApresMatchResultat"
	verdict.alignment = BoxContainer.ALIGNMENT_CENTER
	verdict.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lettre: String = {"victoire": "V", "defaite": "D", "nul": "N"}.get(issue(), "N")
	verdict.add_child(_pastille(lettre, 40, 28, 18))
	var mot := _texte({"victoire": "Victoire", "defaite": "Défaite", "nul": "Match nul"}.get(issue(), "Match nul").to_upper(), 50, teintes_issue().mot, Charte.TITRE_FICHE)
	mot.name = "ApresMatchVerdict"
	verdict.add_child(_serre(mot, 50, "ApresMatchVerdictCadre"))
	var departage := texte_departage()
	if not departage.is_empty():
		var d := _texte(departage, 16, Charte.OR, Charte.TITRE_GRAS)
		d.name = "ApresMatchDepartage"
		verdict.add_child(d)
	centre.add_child(verdict)
	var score: Array = _live().get("score", [0, 0])
	var chiffres := _texte("%d – %d" % [int(score[0]) if score.size() > 0 else 0, int(score[1]) if score.size() > 1 else 0], 92, Charte.IVOIRE, Charte.TITRE_EXTRA)
	chiffres.name = "ApresMatchScoreChiffres"
	chiffres.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	centre.add_child(_serre(chiffres, 64, "ApresMatchScoreCadre"))
	var phrase := phrase_titre()
	if not phrase.is_empty():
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
	MenuIcones.habiller(menu, _e)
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
	for i in cibles.size(): MenuIcones.icone(menu, i, {"competition": "trophy", "date": "calendar"}.get(str(cibles[i].kind), "people" if cibles[i].has("page") else "news"), _e, Charte.IVOIRE_2)
	plus.set_meta("cibles", cibles)
	menu.id_pressed.connect(func(id: int): if id >= 0 and id < cibles.size(): ouvrir(cibles[id]))
	return plus

## Plaque d'un club au bord du bandeau : grand blason et nom dessous (lien vers sa fiche ; sigle si le nom ne tient pas).
func _plaque(club: Dictionary, cote: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "ApresMatchPlaque%d" % cote
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	C.fill(p)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pile := _v(4)
	pile.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(pile)
	pile.add_child(_blason(club, 132))
	var complet := G.club_name(club).to_upper()
	var nom: Control
	if club.get("id") != null:
		var lien := _lien(complet, {"kind": "club", "id": _cle_id(club.get("id"))}, 26)
		lien.add_theme_font_override("font", Charte.TITRE_EXTRA)
		lien.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lien_adaptatif(lien, complet, G.club_abbr(club))
		lien.tooltip_text = G.club_name(club)
		nom = lien
	else:
		nom = _texte(complet, 26, Charte.IVOIRE, Charte.TITRE_EXTRA)
		(nom as Label).clip_text = true
		(nom as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	C.fill(nom)
	nom.name = "ApresMatchClub%d" % cote
	pile.add_child(nom)
	return p

## Homme du match en grand : son visage sur toute la hauteur, sa note, ses chiffres ; son nom mène à sa fiche (adversaire :
## sa mini-fiche). Visage inconnu du jeu (adversaire jamais vu) : le blason de son club. null sans homme du match.
func _homme_du_match() -> Control:
	var homme: Variant = _direct().get("hommeDuMatch")
	if not homme is Dictionary or str(homme.get("nom", "")).is_empty(): return null
	var camp := int(homme.get("camp", -1))
	var club := _equipe(camp)
	var carte := PanelContainer.new()
	carte.name = "ApresMatchHomme"
	carte.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU, 0, 0, -1, -1, Charte.RAYON_PANNEAU))
	carte.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var etroit := get_viewport_rect().size.x < 1500.0
	C.fill(carte, false, 500 if etroit else 416)
	var c := _couleur(club)
	if c.a > 0.0:
		var teinte := C.readable_primary_fill(c)
		carte.add_child(_degrade(Color(teinte, 0.75), Color(teinte, 0.0), Vector2(0.5, 1.0), Vector2(0.5, 0.0)))
	var rang := _h(12)
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(rang)
	var id := str(homme.get("joueur", ""))
	rang.add_child(_grand_visage(id, club))
	var marge := MarginContainer.new()
	for bord: Array in [["left", 0], ["right", 14], ["top", 12], ["bottom", 12]]: marge.add_theme_constant_override("margin_" + str(bord[0]), _d(bord[1]))
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(marge)
	rang.add_child(marge)
	var col := _v(6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.add_child(col)
	col.add_child(_texte("HOMME DU MATCH", 14, Charte.OR, Charte.TITRE_GRAS))
	var nom := str(homme.nom)
	var lien := _lien_joueur(id, nom, camp, 24, Charte.TITRE_EXTRA)
	if lien is Button: _lien_adaptatif(lien as Button, nom, _nom_initiale(nom))
	else: (lien as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	C.fill(lien)
	col.add_child(lien)
	var ligne := _h(10)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(ligne)
	if homme.get("note") is float or homme.get("note") is int: ligne.add_child(_pastille_note(float(homme.note), 30))
	ligne.add_child(_blason(club, 34, false))
	var chiffres := _h(14)
	chiffres.name = "ApresMatchHommeChiffres"
	chiffres.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(chiffres)
	for trio: Array in [["essais", "essai" if int(homme.get("essais", 0)) < 2 else "essais"], ["plaquages", "plaq."], ["metres", "mètres"]]:
		if not (homme.get(trio[0]) is float or homme.get(trio[0]) is int): continue
		var pile := _v(0)
		pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.add_child(_texte(str(int(homme[trio[0]])), 26, Charte.IVOIRE, Charte.TITRE_EXTRA))
		pile.add_child(_texte(str(trio[1]), 12, Charte.IVOIRE_2, Charte.TITRE))
		chiffres.add_child(pile)
	return carte

## Carré du visage, à fleur du bord gauche de la carte, sur toute la hauteur du bandeau.
func _grand_visage(id: String, club: Dictionary) -> Control:
	var cadre := Control.new()
	cadre.name = "ApresMatchHommeVisage"
	cadre.custom_minimum_size = Vector2(_d(208), 0)
	cadre.clip_contents = true
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var joueur := _joueur_connu(id)
	if joueur.is_empty():
		var centre := CenterContainer.new()
		centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		centre.add_child(_blason(club, 150))
		cadre.add_child(centre)
		centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return cadre
	var image := G.portrait(int(joueur.get("portraitIndex", 0)), _d(208), joueur)
	image.tooltip_text = ""
	image.custom_minimum_size = Vector2.ZERO
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return cadre

## Fiche d'un joueur des deux camps pour son visage : notre effectif, sinon la fiche du club adverse déjà lue, sinon {}.
func _joueur_connu(id: String) -> Dictionary:
	for p: Variant in model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	# Adversaire désigné homme du match : le moteur joint son visage au résultat.
	var homme: Variant = _direct().get("hommeDuMatch")
	if homme is Dictionary and str(homme.get("joueur", "")) == id and homme.get("visage") is Dictionary: return homme.visage
	if app == null or not app.get("model") is Dictionary: return {}
	var trouve: Dictionary = load("res://ui/immersive08/fiche_commune.gd").trouver(app, id, "adverse")
	return trouve.get("joueur", {})

func _notre_ligne() -> Dictionary:
	for r: Variant in _classement():
		if r is Dictionary and bool(r.get("nous", false)): return r
	return {}

## Lignes d'information sous le score : essais, classement avant → après (▲▼), bonus de la journée des deux clubs, forme. Une donnée absente (match amical, sélection : pas de classement) est omise.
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
	# Bande sombre : ▲ ▼ et pastilles restent lisibles sur la couleur du résultat.
	var bande := PanelContainer.new()
	bande.name = "ApresMatchInfosBande"
	bande.add_theme_stylebox_override("panel", _fond(Color(Charte.PANNEAU, 0.5), 14, 2, -1, -1, Charte.RAYON_PILULE))
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bande.add_child(flux)
	return bande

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
