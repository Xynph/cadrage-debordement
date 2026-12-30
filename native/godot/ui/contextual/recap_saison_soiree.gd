extends Control
## Soirée de fin de saison (maquette A « Le Carnet », choix de Léo du 14/12/2026) : première page du récap, dessinée
## comme la fenêtre « Traitement » de Continuer (grande fenêtre arrondie sur fond voilé, surtitre doré, grand bouton
## doré). Classement final en grand à gauche ; rang, meilleur joueur, révélation et objectifs du conseil à droite ;
## départs et arrivées du 1er juillet puis saison suivante en bande basse. Une seule note par joueur (barème de
## Charte.couleur_note), aucune phrase explicative, aucun survol. Données : `seasonRecap` (season-recap.cjs, `soiree`).
## « Continuer » (Espace) = page suivante du récap ; un bloc sans donnée n'est pas dessiné.

const LF = preload("res://ui/libelles_finance.gd")
const Charte = preload("res://ui/charte.gd")
const Outils = preload("res://ui/contextual/recap_saison_outils.gd")
const SalaryDisplay = preload("res://ui/salary_display.gd")

signal continuer

const GRANDE := Vector2(1400, 880)
const PART_LARGE := 0.922
const PART_HAUTE := 0.917
const PLUS_PETIT := 14.0
const LIGNES_BAS := 3

var recap: Dictionary = {}
var card := PanelContainer.new()
var o1 := Outils.new(1.0)

func monter(r: Dictionary) -> void:
	recap = r
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fond := ColorRect.new()
	fond.color = Charte.FOND
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fond)
	var voile := ColorRect.new()
	voile.color = Color(0, 0, 0, 0.55)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(voile)
	card.name = "RecapPage_soiree"
	var st := Charte.style_panneau(Charte.PANNEAU, 22, 0)
	st.border_color = Charte.FILET
	st.set_border_width_all(1)
	card.add_theme_stylebox_override("panel", st)
	add_child(card)
	var marge := MarginContainer.new()
	for bord: String in ["margin_left", "margin_right"]: marge.add_theme_constant_override(bord, 28)
	for bord: String in ["margin_top", "margin_bottom"]: marge.add_theme_constant_override(bord, 20)
	card.add_child(marge)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 12)
	marge.add_child(pile)
	pile.add_child(_tete())
	var corps := HBoxContainer.new()
	corps.add_theme_constant_override("separation", 12)
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pile.add_child(corps)
	var gauche := _classement()
	gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauche.size_flags_stretch_ratio = 1.12
	corps.add_child(gauche)
	var droite := _colonne_droite()
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	droite.size_flags_stretch_ratio = 1.0
	corps.add_child(droite)
	pile.add_child(_bande_basse())
	var attend := _attend()
	if attend != null: pile.add_child(attend)
	# Aucune bulle de survol (règle de Léo) : écussons et portraits n'en portent pas.
	for c: Node in find_children("*", "Control", true, false): (c as Control).tooltip_text = ""
	resized.connect(_layout)
	_layout.call_deferred()

# --- Outils de pose ---

func _lbl(texte: String, taille: int, couleur: Color, police: Font = Charte.TEXTE, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _carte(nom: String) -> PanelContainer:
	var c := PanelContainer.new()
	c.name = nom
	var st := Charte.sans_ombre(Charte.style_panneau(Charte.PANNEAU_2, Charte.RAYON_CARTE, 0))
	st.border_color = Charte.FILET
	st.set_border_width_all(1)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	c.add_theme_stylebox_override("panel", st)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _pile(nom: String, ecart: int = 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = nom
	v.add_theme_constant_override("separation", ecart)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

func _etiquette(texte: String, couleur: Color = Charte.OR) -> Label:
	return _lbl(texte.to_upper(), 14, couleur, Charte.TITRE_GRAS)

func _vide() -> Control:
	var v := Control.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

func _pastille(texte: String, fond: Color, encre: Color) -> Label:
	var l := _lbl(texte.to_upper(), 14, encre, Charte.TITRE_GRAS, HORIZONTAL_ALIGNMENT_CENTER)
	var st := StyleBoxFlat.new()
	st.bg_color = fond
	st.set_corner_radius_all(Charte.RAYON_PETIT)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	l.add_theme_stylebox_override("normal", st)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

## Note d'un joueur : la seule du jeu (moyenne de la saison), couleur du barème, chiffre écrit dedans.
func _note(valeur: Variant, taille: int = 16) -> Control:
	if not Outils.est_nombre(valeur): return Control.new()
	var n := float(valeur)
	var l := _pastille(("%.1f" % n).replace(".", ","), Charte.couleur_note(n), Charte.encre_note(n))
	l.add_theme_font_size_override("font_size", taille)
	l.custom_minimum_size = Vector2(46 if taille < 20 else 62, 0)
	l.name = "RecapSoireeNote"
	return l

func _portrait(joueur: Dictionary, cote: float) -> Control:
	var h := Control.new()
	h.custom_minimum_size = Vector2(cote, cote)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o1.portrait(h, 0, 0, cote, joueur)
	return h

func _ecusson(club: Variant, cote: float) -> Control:
	var h := Control.new()
	h.custom_minimum_size = Vector2(cote, cote)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var e := o1.ecusson(h, 0, 0, cote, club)
	e.tooltip_text = ""
	return h

static func _mot(texte: String) -> String:
	var t := texte.to_lower()
	return t.substr(0, 1).to_upper() + t.substr(1)

static func _virgule(n: float) -> String:
	return ("%.1f" % n).replace(".", ",")

func _d(cle: String) -> Dictionary:
	return recap.get(cle, {}) if recap.get(cle) is Dictionary else {}

func _a(d: Dictionary, cle: String) -> Array:
	return d.get(cle, []) if d.get(cle) is Array else []

func _poste_age(j: Dictionary) -> String:
	var morceaux: Array = []
	if not str(j.get("pos", "")).is_empty(): morceaux.append((load("res://ui/squad_views_socle.gd") as Script).call("position_label", str(j.get("pos", "")), true))
	if Outils.est_nombre(j.get("age")): morceaux.append("%d ans" % int(j.age))
	return " · ".join(morceaux)

# --- En-tête ---

func _tete() -> Control:
	var t := HBoxContainer.new()
	t.name = "RecapSoireeTete"
	t.add_theme_constant_override("separation", 12)
	t.add_child(_lbl("FIN DE SAISON", 15, Charte.OR, Charte.TITRE_GRAS))
	t.add_child(_lbl("SAISON " + str(recap.get("label", "")), 30, Charte.IVOIRE, Charte.TITRE_EXTRA))
	t.add_child(_vide())
	t.add_child(_bouton())
	return t

## Seul aplat doré de l'écran : « Continuer » (Espace) mène à la page suivante du récap.
func _bouton() -> Button:
	var b := Button.new()
	b.name = "RecapSuivant"
	b.custom_minimum_size = Vector2(230, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("contextual_enabled", true)
	for etat in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Charte.OR_VIF if etat in ["hover", "pressed", "hover_pressed"] else Charte.DORE
		st.set_corner_radius_all(Charte.RAYON_PILULE)
		b.add_theme_stylebox_override(etat, st)
	var ligne := HBoxContainer.new()
	ligne.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	ligne.add_theme_constant_override("separation", 8)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(_lbl("Continuer", 22, Charte.ENCRE, Charte.TITRE_EXTRA))
	ligne.add_child(_lbl("ESPACE", 14, Charte.OR_ENCRE, Charte.TITRE_GRAS))
	b.add_child(ligne)
	b.pressed.connect(func() -> void: continuer.emit())
	return b

# --- Classement ---

const COLONNES := [["J", 38], ["V", 34], ["N", 34], ["D", 34], ["PF", 52], ["PC", 52], ["DIFF.", 62], ["BON.", 44], ["PTS", 52]]

func _classement() -> Control:
	var c := _carte("RecapSoireeClassement")
	var p := _pile("RecapSoireeClassementCorps", 6)
	c.add_child(p)
	var haut := HBoxContainer.new()
	haut.add_theme_constant_override("separation", 12)
	haut.add_child(_lbl("CLASSEMENT FINAL", 24, Charte.IVOIRE, Charte.TITRE_EXTRA))
	var ligue := _d("league")
	var bout: Array = []
	if not str(ligue.get("name", "")).is_empty(): bout.append(str(ligue.get("name")))
	if Outils.est_nombre(ligue.get("rounds")) and int(ligue.rounds) > 0: bout.append("%d journées" % int(ligue.rounds))
	haut.add_child(_lbl(" · ".join(bout), 15, Charte.IVOIRE_2))
	haut.add_child(_vide())
	haut.add_child(_forme())
	p.add_child(haut)
	var tete := _ligne_tableau(["#", "CLUB"] + COLONNES.map(func(k: Array) -> String: return str(k[0])), true, false, null)
	p.add_child(tete)
	var rangs: Array = _a(recap, "standings")
	var zone := VBoxContainer.new()
	zone.add_theme_constant_override("separation", 0)
	zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(zone)
	for r_v: Variant in rangs:
		var r: Dictionary = r_v
		var club: Dictionary = r.get("club", {}) if r.get("club") is Dictionary else {}
		var vals: Array = [str(int(r.get("rank", 0))), str(club.get("name", ""))]
		var jouees := int(r.get("played", int(r.get("won", 0)) + int(r.get("drawn", 0)) + int(r.get("lost", 0))))
		vals += [str(jouees), str(int(r.get("won", 0))), str(int(r.get("drawn", 0))), str(int(r.get("lost", 0))),
			str(int(r.get("pf", 0))), str(int(r.get("pa", 0))), _diff(int(r.get("diff", 0))), str(int(r.get("bonus", 0))), str(int(r.get("points", 0)))]
		var l := _ligne_tableau(vals, false, bool(r.get("mine", false)), club)
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		zone.add_child(l)
	var trophees := _trophees()
	if trophees != null: p.add_child(trophees)
	return c

static func _diff(n: int) -> String:
	return ("+" if n > 0 else ("−" if n < 0 else "")) + str(absi(n))

func _ligne_tableau(vals: Array, entete: bool, nous: bool, club: Variant) -> Control:
	var panneau := PanelContainer.new()
	panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.custom_minimum_size = Vector2(0, 24 if entete else 26)
	var st := StyleBoxFlat.new()
	st.bg_color = Charte.SELECTION if nous else Color.TRANSPARENT
	st.set_corner_radius_all(Charte.RAYON_PETIT)
	st.content_margin_left = 6
	st.content_margin_right = 6
	panneau.add_theme_stylebox_override("panel", st)
	if nous: panneau.name = "RecapSoireeNous"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(h)
	var couleur := Charte.IVOIRE_3 if entete else (Charte.IVOIRE if nous else Charte.IVOIRE_2)
	var police: Font = Charte.TITRE_GRAS if entete else (Charte.texte_moyen() if nous else Charte.TEXTE)
	var taille := 14 if entete else 15
	var rang := _lbl(str(vals[0]), taille, couleur, police, HORIZONTAL_ALIGNMENT_LEFT)
	rang.custom_minimum_size = Vector2(30, 0)
	h.add_child(rang)
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 8)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not entete and club is Dictionary: cell.add_child(_ecusson(club, 20))
	cell.add_child(_lbl(str(vals[1]), taille, couleur, police))
	h.add_child(cell)
	for i in COLONNES.size():
		var gras := i == COLONNES.size() - 1 and not entete
		var l := _lbl(str(vals[i + 2]), taille, Charte.IVOIRE if gras or nous else couleur, Charte.TITRE_EXTRA if gras else police, HORIZONTAL_ALIGNMENT_RIGHT)
		if gras: l.add_theme_font_size_override("font_size", 17)
		l.custom_minimum_size = Vector2(float(COLONNES[i][1]), 0)
		h.add_child(l)
	return panneau

## Dix derniers résultats de la saison régulière (V, N, D).
func _forme() -> Control:
	var tours: Array = _a(recap, "rounds")
	var h := HBoxContainer.new()
	h.name = "RecapSoireeForme"
	h.add_theme_constant_override("separation", 2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r_v: Variant in tours.slice(maxi(0, tours.size() - 10)):
		var res := str((r_v as Dictionary).get("result", "")) if r_v is Dictionary else ""
		if res.is_empty(): continue
		var fond := Charte.V if res == "V" else (Charte.N if res == "N" else Charte.D)
		var l := _lbl(res, 14, Charte.ENCRE, Charte.TITRE_EXTRA, HORIZONTAL_ALIGNMENT_CENTER)
		var st := StyleBoxFlat.new()
		st.bg_color = fond
		st.set_corner_radius_all(Charte.RAYON_PILULE)
		l.add_theme_stylebox_override("normal", st)
		l.custom_minimum_size = Vector2(22, 22)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
	return h

func _trophees() -> Control:
	var noms: Array = []
	var verdict := _d("verdict")
	if str(verdict.get("code", "")) == "finalist": noms.append(_mot(str(verdict.get("word", ""))))
	for t: Variant in _a(recap, "trophies"): noms.append(str(t))
	if noms.is_empty(): return null
	var h := HBoxContainer.new()
	h.name = "RecapSoireeTrophees"
	h.add_theme_constant_override("separation", 6)
	h.add_child(_etiquette("Trophées"))
	for n: Variant in noms:
		var l := _pastille("★ " + str(n), Charte.VOILE_DORE, Charte.OR)
		h.add_child(l)
	return h

# --- Colonne de droite ---

func _colonne_droite() -> Control:
	var v := _pile("RecapSoireeDroite", 10)
	v.add_child(_rang())
	var j := _d("players")
	var meilleur: Variant = j.get("seasonPlayer")
	if meilleur is Dictionary: v.add_child(_joueur_carte("Meilleur joueur", meilleur, "RecapSoireeMeilleur"))
	var rev: Variant = _d("soiree").get("revelation")
	if rev is Dictionary: v.add_child(_joueur_carte("Révélation", rev, "RecapSoireeRevelation"))
	var obj := _objectifs()
	if obj != null: v.add_child(obj)
	return v

func _rang() -> Control:
	var c := _carte("RecapSoireeRang")
	var st := Charte.sans_ombre(Charte.style_panneau(Charte.BANDEAU, Charte.RAYON_CARTE, 0))
	st.border_color = Charte.BANDEAU_BORD
	st.set_border_width_all(1)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	c.add_theme_stylebox_override("panel", st)
	var verdict := _d("verdict")
	var n := int(verdict.get("regularRank", 0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	c.add_child(h)
	var colonne := _pile("RecapSoireeRangBloc", 0)
	colonne.add_child(_etiquette("Rang final", Charte.IVOIRE_2))
	var nombre := HBoxContainer.new()
	nombre.add_theme_constant_override("separation", 2)
	nombre.add_child(_lbl("1" if n == 1 else str(n), 64, Charte.OR, Charte.TITRE_EXTRA))
	var suffixe := _lbl("er" if n == 1 else "e", 26, Charte.OR, Charte.TITRE_EXTRA)
	suffixe.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	suffixe.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	nombre.add_child(suffixe)
	if n > 0: colonne.add_child(nombre)
	h.add_child(colonne)
	var mot := _pile("RecapSoireeVerdictBloc", 2)
	mot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var m := _lbl(_mot(str(verdict.get("word", ""))), 34, Charte.IVOIRE, Charte.TITRE_EXTRA)
	m.name = "RecapSoireeVerdict"
	mot.add_child(m)
	var rec := _d("record")
	mot.add_child(_lbl("%d pts · %d V · %d N · %d D" % [int(rec.get("points", 0)), int(rec.get("won", 0)), int(rec.get("drawn", 0)), int(rec.get("lost", 0))], 16, Charte.IVOIRE_2))
	h.add_child(mot)
	return c

func _joueur_carte(titre: String, joueur: Dictionary, nom: String) -> Control:
	var c := _carte(nom)
	# Deux cartes joueur : elles se partagent la hauteur ; une seule : elle garde sa taille, les objectifs remplissent.
	var deux: bool = _d("players").get("seasonPlayer") is Dictionary and _d("soiree").get("revelation") is Dictionary
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL if deux else Control.SIZE_SHRINK_BEGIN
	var p := _pile(nom + "Corps", 4)
	c.add_child(p)
	p.add_child(_etiquette(titre))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(_portrait(joueur, 52))
	var t := _pile(nom + "Texte", 2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.add_child(_lbl(str(joueur.get("name", "")).to_upper(), 24, Charte.IVOIRE, Charte.TITRE_EXTRA))
	t.add_child(_lbl(_poste_age(joueur), 15, Charte.IVOIRE_2))
	var faits: Array = []
	var m := int(joueur.get("matchs", 0))
	if m > 0: faits.append(Outils.accord(m, "match"))
	var e := int(joueur.get("essais", 0))
	if e > 0: faits.append(Outils.accord(e, "essai"))
	var hm := int(joueur.get("hommeDuMatch", 0))
	if hm > 0: faits.append("%d %s" % [hm, "homme du match" if hm == 1 else "hommes du match"])
	t.add_child(_lbl(" · ".join(faits), 15, Charte.IVOIRE_3))
	h.add_child(t)
	var n := _note(joueur.get("moyenne"), 22)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(n)
	p.add_child(h)
	return c

func _objectifs() -> Control:
	var liste: Array = _a(_d("board"), "objectives")
	var cap: Dictionary = _d("soiree").get("cap") if _d("soiree").get("cap") is Dictionary else {}
	if liste.is_empty() and cap.is_empty(): return null
	var c := _carte("RecapSoireeObjectifs")
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL if not (_d("players").get("seasonPlayer") is Dictionary and _d("soiree").get("revelation") is Dictionary) else Control.SIZE_SHRINK_BEGIN
	var p := _pile("RecapSoireeObjectifsCorps", 2)
	c.add_child(p)
	p.add_child(_etiquette("Objectifs du conseil"))
	for o_v: Variant in liste:
		var o: Dictionary = o_v
		var statut := str(o.get("status", ""))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.custom_minimum_size = Vector2(0, 26)
		var marque := "✓" if statut == "met" else ("✕" if statut == "missed" else "•")
		var couleur := Charte.V if statut == "met" else (Charte.ROUGE if statut == "missed" else Charte.IVOIRE_3)
		var m := _lbl(marque, 16, couleur, Charte.TEXTE, HORIZONTAL_ALIGNMENT_CENTER)
		m.custom_minimum_size = Vector2(18, 0)
		h.add_child(m)
		var nom := _lbl(_objectif_nom(o), 16, Charte.IVOIRE, Charte.texte_moyen())
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nom)
		h.add_child(_lbl(_objectif_valeur(o), 15, Charte.IVOIRE_2, Charte.TEXTE, HORIZONTAL_ALIGNMENT_RIGHT))
		p.add_child(h)
	if not cap.is_empty(): p.add_child(_cap(cap))
	return c

## Cap du président sur trois saisons (cap-president.cjs) : année et place visées, où l'on en est.
func _cap(cap: Dictionary) -> Control:
	var tenu: bool = cap.get("tenu") == true
	var h := HBoxContainer.new()
	h.name = "RecapSoireeCap"
	h.add_theme_constant_override("separation", 8)
	h.custom_minimum_size = Vector2(0, 26)
	var m := _lbl("✓" if tenu else "•", 16, Charte.V if tenu else Charte.OR, Charte.TEXTE, HORIZONTAL_ALIGNMENT_CENTER)
	m.custom_minimum_size = Vector2(18, 0)
	h.add_child(m)
	h.add_child(_lbl("Cap %d" % int(cap.get("annee", 0)), 16, Charte.OR, Charte.texte_moyen()))
	var nom := _lbl(str(cap.get("court", "")), 16, Charte.IVOIRE, Charte.texte_moyen())
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nom)
	var reste := int(cap.get("restantes", 1)) - 1
	h.add_child(_lbl("Tenu" if tenu else ("Manqué" if reste <= 0 else "Encore " + Outils.accord(reste, "saison")), 15, Charte.IVOIRE_2, Charte.TEXTE, HORIZONTAL_ALIGNMENT_RIGHT))
	return h

func _objectif_nom(o: Dictionary) -> String:
	var cible := int(o.get("target", 0)) if Outils.est_nombre(o.get("target")) else 0
	match str(o.get("type", "")):
		"rank": return "Titre" if cible == 1 else "Top %d" % cible
		"wins": return Outils.accord(cible, "victoire")
		"points": return "%d points" % cible
		"cash": return "Trésorerie " + Outils.euros(cible)
	return str(o.get("label", ""))

func _objectif_valeur(o: Dictionary) -> String:
	var v: Variant = o.get("achieved")
	if not Outils.est_nombre(v): return ""
	match str(o.get("type", "")):
		"rank": return "1er" if int(v) == 1 else "%de" % int(v)
		"cash": return Outils.euros(v)
	return str(int(v))

# --- Bande basse ---

func _bande_basse() -> Control:
	var h := HBoxContainer.new()
	h.name = "RecapSoireeBas"
	h.add_theme_constant_override("separation", 12)
	var s := _d("soiree")
	var departs := _a(s, "departs")
	var arrivees := _a(s, "arrivees")
	h.add_child(_mouvements("Départs · 1er juillet", departs, "RecapSoireeDeparts", false))
	h.add_child(_mouvements("Arrivées · 1er juillet", arrivees, "RecapSoireeArrivees", true))
	h.add_child(_suivante(s.get("prochaine", {}) if s.get("prochaine") is Dictionary else {}))
	for e: Node in h.get_children():
		(e as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(e as Control).size_flags_stretch_ratio = 1.0
	return h

func _mouvements(titre: String, liste: Array, nom: String, arrivee: bool) -> Control:
	var c := _carte(nom)
	var p := _pile(nom + "Corps", 4)
	c.add_child(p)
	var haut := HBoxContainer.new()
	haut.add_child(_etiquette(titre))
	haut.add_child(_vide())
	if liste.size() > LIGNES_BAS:
		var plus := _lbl("+%d" % (liste.size() - LIGNES_BAS), 15, Charte.IVOIRE_2, Charte.TITRE_GRAS, HORIZONTAL_ALIGNMENT_RIGHT)
		plus.name = nom + "Plus"
		haut.add_child(plus)
	p.add_child(haut)
	if liste.is_empty():
		p.add_child(_lbl("Aucun", 16, Charte.IVOIRE_3))
	for j_v: Variant in liste.slice(0, LIGNES_BAS):
		var j: Dictionary = j_v
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 8)
		l.add_child(_portrait(j, 32))
		var t := _pile(nom + "Joueur", 0)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.add_child(_lbl(str(j.get("name", "")), 16, Charte.IVOIRE, Charte.texte_moyen()))
		t.add_child(_lbl(_poste_age(j), 14, Charte.IVOIRE_2))
		l.add_child(t)
		l.add_child(_pastille(_raison(j, arrivee), Charte.PANNEAU_3, Charte.IVOIRE_2))
		l.add_child(_note(j.get("moyenne")))
		p.add_child(l)
	return c

func _raison(j: Dictionary, arrivee: bool) -> String:
	if arrivee: return str(j.get("de", ""))
	match str(j.get("raison", "")):
		"retraite": return "Retraite"
		"contrat": return "Fin de contrat"
		"transfert": return str(j.get("vers", "Transfert")) if not str(j.get("vers", "")).is_empty() else "Transfert"
	return ""

func _suivante(p_: Dictionary) -> Control:
	var c := _carte("RecapSoireeSuivante")
	var p := _pile("RecapSoireeSuivanteCorps", 4)
	c.add_child(p)
	p.add_child(_etiquette("Saison " + str(p_.get("label", ""))))
	var lignes: Array = []
	if Outils.est_nombre(p_.get("effectif")): lignes.append(["Effectif", Outils.accord(p_.effectif, "joueur")])
	if Outils.est_nombre(p_.get("masse")) and float(p_.masse) > 0.0: lignes.append([LF.intitule("salaires_joueurs"), Outils.euros(float(p_.masse) * SalaryDisplay.factor())])
	for l_v: Variant in lignes:
		var h := HBoxContainer.new()
		h.custom_minimum_size = Vector2(0, 28)
		h.add_child(_etiquette(str(l_v[0]), Charte.IVOIRE_3))
		h.add_child(_vide())
		h.add_child(_lbl(str(l_v[1]), 17, Charte.IVOIRE, Charte.texte_moyen(), HORIZONTAL_ALIGNMENT_RIGHT))
		p.add_child(h)
	return c

## « Ce qui t'attend » : trois lignes au plus, écrites par le moteur (ce-qui-attend.cjs) ; rien sans fait vrai.
func _attend() -> Control:
	var lignes := _a(_d("soiree"), "attend")
	if lignes.is_empty(): return null
	var c := _carte("RecapSoireeAttend")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	c.add_child(h)
	var titre := _etiquette("Ce qui t’attend")
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(titre)
	for l_v: Variant in lignes.slice(0, 3):
		var l: Dictionary = l_v
		var t := _lbl(str(l.get("texte", "")), 15, Charte.IVOIRE)
		t.name = "RecapSoireeAttend_" + str(l.get("genre", ""))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(300, 0)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(t)
	return c

# --- Mise à l'échelle (même règle que la fenêtre Traitement) ---

func _layout() -> void:
	if not is_node_ready() or size.x < 10.0: return
	var s := maxf(minf(size.x / 1920.0, size.y / 1080.0), 12.0 / PLUS_PETIT + 0.002)
	var base := Vector2(minf(GRANDE.x, size.x * PART_LARGE / s), minf(GRANDE.y, size.y * PART_HAUTE / s))
	card.size = Vector2.ZERO
	var besoin := card.get_combined_minimum_size()
	var dims := Vector2(maxf(base.x, besoin.x), maxf(base.y, besoin.y))
	s = minf(s, minf(size.x * 0.97 / dims.x, size.y * 0.95 / dims.y))
	card.scale = Vector2(s, s)
	card.size = dims
	card.position = ((size - dims * s) * 0.5).round()
