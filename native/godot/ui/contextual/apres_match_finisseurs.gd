extends "res://ui/contextual/apres_match_classement.gd"
## Après-match (apres_match.gd), morceau : sous-page « Les finisseurs » (maquette B des finisseurs, troisième bande) :
## bandeau du score, une colonne par tranche du bilan (`live.finisseurs.bilan`, largeur selon la durée) puis le tableau des
## remplaçants entrés (`live.finisseurs.entres`). Plein écran (ni photo ni classement) : tout tient sans défilement.
## Chaîne d'héritage de l'écran : socle ← outils ← joueurs ← bandeau ← verdict ← classement ← finisseurs ← apres_match.gd.

const Fin := preload("res://ui/finisseurs_commun.gd")
const Conditions := preload("res://ui/contextual/training_visuels.gd")

const SCORE_NOUS := Color("ff8a97")
const SCORE_EUX := Color("8fb6ff")
const BARRE_NOUS := Color("d9475a")
const BARRE_EUX := Color("3f7ee8")
const TITULAIRES := Color("c9d2cd")
const METRES := Color("8fcaf5")
const PLAQUAGES := Color("3fd0c0")
## Largeurs des colonnes du tableau (base 1920) ; la condition prend le reste.
const COLONNES := [530, 160, 170, 170, 190, 150]
## Largeur minimale d'une tranche (base 1920) : une vague de quelques minutes reste lisible.
const TRANCHE_MIN := 270

func _page_des_finisseurs(parent: Control) -> void:
	var marge := MarginContainer.new()
	marge.name = "ApresFinisseursPage"
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for bord: String in ["left", "right"]: marge.add_theme_constant_override("margin_" + bord, _d(24))
	for bord: String in ["top", "bottom"]: marge.add_theme_constant_override("margin_" + bord, _d(16))
	parent.add_child(marge)
	var col := _v(14)
	marge.add_child(col)
	col.add_child(_fin_score())
	var tranches := _fin_tranches()
	if tranches != null: col.add_child(tranches)
	col.add_child(_fin_tableau())

func _fin_score() -> Control:
	var cadre := _panneau(Charte.PANNEAU, 24, 8)
	cadre.name = "ApresFinisseursScore"
	cadre.custom_minimum_size.y = _d(92)
	var rang := _h(24)
	cadre.add_child(rang)
	var bloc := _v(0)
	bloc.alignment = BoxContainer.ALIGNMENT_CENTER
	C.fill(bloc)
	rang.add_child(bloc)
	bloc.add_child(_texte("APRÈS-MATCH", 14, Charte.IVOIRE_2, Charte.TITRE))
	var ligne := _h(40)
	bloc.add_child(ligne)
	var equipes: Array = _live().get("teams", [])
	var score: Array = _live().get("score", [0, 0])
	for cote in 2:
		var club: Dictionary = equipes[cote] if cote < equipes.size() and equipes[cote] is Dictionary else {}
		if cote == 1: ligne.add_child(_fin_paire(score, 40))
		var nom: Control
		if club.get("id") != null: nom = _lien(G.club_name(club).to_upper(), {"kind": "club", "id": _cle_id(club.get("id"))}, 32)
		else: nom = _texte(G.club_name(club).to_upper(), 32)
		nom.add_theme_font_override("font", Charte.TITRE_GRAS)
		nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(nom)
	var retour := _lien("← Retour au pourquoi", {"kind": "detail", "ouvert": false}, 15, true)
	retour.name = "ApresFinisseursRetour"
	retour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rang.add_child(retour)
	return cadre

## « 7 – 0 » : camp qui reçoit à gauche, nos points en rose, les leurs en bleu.
func _fin_paire(score: Array, taille: float) -> HBoxContainer:
	var h := _h(taille * 0.2)
	for cote in 2:
		if cote == 1: h.add_child(_texte("–", taille, Charte.IVOIRE, Charte.TITRE_EXTRA))
		var l := _texte(str(int(score[cote])) if cote < score.size() else "0", taille, SCORE_NOUS if cote == _camp() else SCORE_EUX, Charte.TITRE_EXTRA)
		l.name = "Camp%d" % cote
		h.add_child(l)
	return h

func _fin_couleur(vague: Variant) -> Color:
	return Fin.couleur(int(vague)) if vague is float or vague is int else TITULAIRES

## Une colonne par tranche du bilan ; null si aucune vague n'est entrée (changements hors plan seulement).
func _fin_tranches() -> Control:
	var bilan: Variant = _finisseurs().get("bilan")
	if not bilan is Array or (bilan as Array).is_empty(): return null
	var rang := _h(4)
	rang.name = "ApresFinisseursTranches"
	rang.custom_minimum_size.y = _d(320)
	for t: Variant in bilan:
		if not t is Dictionary: continue
		var vague: Variant = t.get("vague")
		var couleur := _fin_couleur(vague)
		var carte := _panneau(Charte.PANNEAU, 0, 0, Charte.RAYON_PETIT)
		carte.name = "ApresFinisseursTranche%d" % rang.get_child_count()
		carte.set_meta("couleur", couleur)
		C.fill(carte, false, duree_tranche(t))
		carte.custom_minimum_size.x = _d(TRANCHE_MIN)
		rang.add_child(carte)
		var col := _v(0)
		carte.add_child(col)
		var bande := ColorRect.new()
		bande.color = couleur
		bande.custom_minimum_size.y = _d(9)
		bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(bande)
		var marge := MarginContainer.new()
		for bord: String in ["left", "right"]: marge.add_theme_constant_override("margin_" + bord, _d(22))
		for bord: String in ["top", "bottom"]: marge.add_theme_constant_override("margin_" + bord, _d(12))
		marge.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(marge)
		var corps := _v(2)
		marge.add_child(corps)
		corps.add_child(_texte("%d′ – %d′" % [int(t.get("de", 0)), int(t.get("a", 0))], 18, Charte.IVOIRE_2, Charte.TITRE))
		var titre := "LES TITULAIRES"
		if vague is float or vague is int: titre = Fin.titre({"i": int(vague), "nom": str(t.get("nom", ""))})
		var l := _texte(titre, 24, couleur, Charte.TITRE_GRAS)
		l.name = "Titre"
		corps.add_child(l)
		var score: Array = t.get("score", [0, 0])
		var paire := _fin_paire(score, 70)
		paire.name = "Score"
		corps.add_child(paire)
		corps.add_child(_fin_barre(score))
		var essais := int(t.get("essais", 0))
		var e := _texte("%d essai%s" % [essais, "s" if essais > 1 else ""], 18, TITULAIRES, Charte.TITRE_GRAS)
		e.name = "Essais"
		corps.add_child(e)
		var melees: Variant = t.get("melees")
		if melees is Array and (melees as Array).size() == 2:
			var m := _texte("Mêlée %d / %d" % [int(melees[0]), int(melees[1])], 18, TITULAIRES, Charte.TITRE_GRAS)
			m.name = "Melees"
			corps.add_child(m)
	return rang

## Poids d'une tranche dans la largeur : sa durée en minutes.
static func duree_tranche(t: Dictionary) -> float:
	return maxf(1.0, float(t.get("a", 0)) - float(t.get("de", 0)))

## Barre bicolore des points de la tranche, dans l'ordre du score ; sans point marqué, un rail neutre.
func _fin_barre(score: Array) -> Control:
	var zone := MarginContainer.new()
	zone.add_theme_constant_override("margin_top", _d(8))
	zone.add_theme_constant_override("margin_bottom", _d(10))
	var barre := Control.new()
	barre.name = "Barre"
	barre.custom_minimum_size.y = _d(14)
	zone.add_child(barre)
	var a := float(score[0]) if score.size() > 0 else 0.0
	var b := float(score[1]) if score.size() > 1 else 0.0
	var gauche := BARRE_NOUS if _camp() == 0 else BARRE_EUX
	var droite := BARRE_EUX if _camp() == 0 else BARRE_NOUS
	var fond := Trace.new("pave", Charte.PANNEAU_3 if a + b <= 0.0 else droite)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	barre.add_child(fond)
	if a > 0.0:
		var part := Trace.new("pave", gauche)
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		part.anchor_right = a / (a + b)
		barre.add_child(part)
	return zone

## Joueur d'un remplaçant : la ligne du match (nom, minutes, condition), complétée par notre effectif (portrait).
func _fin_joueur(id: String) -> Dictionary:
	var joueur := {}
	for liste: Variant in [model.get("squad"), _live().get("lineup"), _live().get("reserves")]:
		if not liste is Array: continue
		for p: Variant in liste:
			if p is Dictionary and _cle_id(p.get("id")) == id: joueur.merge(p, true)
	return joueur

func _fin_numero(id: String) -> int:
	var numeros: Variant = _live().get("numeros")
	return int(numeros.get(id, 0)) if numeros is Dictionary else 0

func _fin_tableau() -> Control:
	var cadre := _panneau(Charte.PANNEAU, 12, 8)
	cadre.name = "ApresFinisseursTableau"
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col := _v(5)
	cadre.add_child(col)
	var entete := _h(0)
	entete.custom_minimum_size.y = _d(36)
	var titre := _texte("LES FINISSEURS", 24, Charte.IVOIRE, Charte.TITRE_EXTRA)
	titre.name = "ApresFinisseursTitre"
	var fin_a_80 := int(_live().get("minute", 80)) <= 80
	var libelles := ["ENTRÉ", "MINUTES", "MÈTRES", "PLAQUAGES", "NOTE", "CONDITION À LA 80′" if fin_a_80 else "CONDITION"]
	entete.add_child(_fin_case(titre, COLONNES[0], 18))
	for k in libelles.size():
		entete.add_child(_fin_case(_texte(libelles[k], 14, Charte.IVOIRE_2, Charte.TITRE_GRAS), COLONNES[k + 1] if k + 1 < COLONNES.size() else 0))
	col.add_child(entete)
	var entres := _entres().filter(func(x: Variant): return x is Dictionary)
	entres.sort_custom(func(a: Dictionary, b: Dictionary):
		var ma := int(a.get("minute", 0))
		var mb := int(b.get("minute", 0))
		return ma < mb if ma != mb else _fin_numero(_cle_id(a.get("id"))) < _fin_numero(_cle_id(b.get("id"))))
	for entre: Dictionary in entres: col.add_child(_fin_ligne(entre))
	return cadre

## Case de largeur fixe (base 1920) ; 0 : la case prend la place qui reste.
func _fin_case(contenu: Control, largeur: float, retrait: float = 0) -> Control:
	var case := MarginContainer.new()
	case.add_theme_constant_override("margin_left", _d(retrait))
	if largeur > 0: case.custom_minimum_size.x = _d(largeur)
	else: C.fill(case)
	contenu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	case.add_child(contenu)
	return case

func _fin_valeur(valeur: String, couleur: Color, nom: String) -> Label:
	var l := _texte(valeur, 24, couleur, Charte.TITRE_EXTRA)
	l.name = nom
	return l

func _fin_ligne(entre: Dictionary) -> Control:
	var id := _cle_id(entre.get("id"))
	var vague: Variant = entre.get("vague")
	var couleur := _fin_couleur(vague)
	var joueur := _fin_joueur(id)
	var notes: Variant = _direct().get("notes")
	var faits: Dictionary = notes[id] if notes is Dictionary and notes.get(id) is Dictionary else {}
	var cadre := PanelContainer.new()
	cadre.name = "ApresFinisseursLigne_" + id.validate_node_name()
	cadre.custom_minimum_size.y = _d(56)
	var style := _fond(Charte.PANNEAU_2, 0, 0, -1, -1, Charte.RAYON_PETIT)
	style.border_width_left = maxi(3, _d(6))
	style.border_color = couleur
	cadre.add_theme_stylebox_override("panel", style)
	var ligne := _h(0)
	cadre.add_child(ligne)
	# Maillot, portrait, nom (lien) et nom de sa vague.
	var qui := _h(10)
	var pastille := PanelContainer.new()
	pastille.name = "Maillot"
	pastille.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	pastille.custom_minimum_size = Vector2(maxi(_d(32), 22), maxi(_d(22), 16))
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pastille.add_child(Trace.new("pave", couleur))
	var numero := _fin_numero(id)
	var chiffre := _texte(str(numero) if numero > 0 else "—", 15, Charte.ENCRE, Charte.TITRE_EXTRA)
	chiffre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pastille.add_child(chiffre)
	qui.add_child(pastille)
	var visage := G.portrait(int(joueur.get("portraitIndex", 0)), _d(40), joueur)
	visage.name = "Portrait"
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	qui.add_child(visage)
	var nom := str(joueur.get("name", ""))
	var lien := _lien_joueur(id, nom, _camp(), 16, texte_gras())
	lien.custom_minimum_size.x = _d(230)
	lien.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lien is Button: _lien_adaptatif(lien as Button, nom, _nom_initiale(nom))
	qui.add_child(lien)
	var nom_vague := _texte(str(entre.get("nom", "")).to_upper() if vague != null else "", 15, couleur, Charte.TITRE_GRAS)
	nom_vague.name = "Vague"
	qui.add_child(nom_vague)
	ligne.add_child(_fin_case(qui, COLONNES[0], 12))
	ligne.add_child(_fin_case(_fin_valeur("%d′" % int(entre.get("minute", 0)), couleur, "Entre"), COLONNES[1]))
	ligne.add_child(_fin_case(_fin_valeur("%d′" % int(joueur.minutes) if joueur.has("minutes") else "—", Charte.IVOIRE, "Minutes"), COLONNES[2]))
	ligne.add_child(_fin_case(_fin_valeur(str(int(faits.metres)) if faits.has("metres") else "—", METRES, "Metres"), COLONNES[3]))
	ligne.add_child(_fin_case(_fin_valeur(str(int(faits.plaquages)) if faits.has("plaquages") else "—", PLAQUAGES, "Plaquages"), COLONNES[4]))
	# Note : pastille au barème commun des notes de match.
	var note: Variant = faits.get("note")
	var chiffree := note is float or note is int
	var boite := PanelContainer.new()
	boite.name = "Note"
	boite.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	boite.custom_minimum_size = Vector2(_d(46), _d(24))
	boite.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	boite.add_child(Trace.new("pave", Charte.couleur_note(float(note)) if chiffree else Charte.PANNEAU_3, _d(Charte.RAYON_PETIT)))
	var valeur_note := _texte(note_texte(note) if chiffree else "—", 16, Charte.encre_note(float(note)) if chiffree else Charte.IVOIRE_2, Charte.TITRE_EXTRA)
	valeur_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boite.add_child(valeur_note)
	ligne.add_child(_fin_case(boite, COLONNES[5]))
	ligne.add_child(_fin_case(_fin_condition(joueur.get("condition")), 0))
	return cadre

func _fin_condition(condition: Variant) -> Control:
	var h := _h(10)
	h.name = "Condition"
	if not (condition is float or condition is int):
		h.add_child(_texte("—", 16, Charte.IVOIRE_2))
		return h
	var couleur := Conditions.couleur_condition(float(condition))
	var rail := Control.new()
	rail.custom_minimum_size = Vector2(_d(220), maxi(_d(8), 5))
	rail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fond := Trace.new("pave", Charte.PANNEAU_3)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rail.add_child(fond)
	var plein := Trace.new("pave", couleur)
	plein.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plein.anchor_right = clampf(float(condition) / 100.0, 0.0, 1.0)
	rail.add_child(plein)
	h.add_child(rail)
	h.add_child(_texte("%d%%" % roundi(float(condition)), 16, couleur, Charte.TITRE_EXTRA))
	return h
