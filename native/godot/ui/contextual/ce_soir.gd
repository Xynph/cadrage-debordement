extends "res://ui/contextual/apres_match_outils.gd"
## « Ce soir » : le moment de fin de journée, une fois le résultat validé et la partie sauvegardée. Une phrase de Gabi,
## le prochain adversaire chargé, la marque « Sauvegardé » et deux sorties (continuer / s'arrêter), jamais enchaînées.
## Tout le contenu vient du moteur (`model.ceSoir`, native/engine/ce-soir.cjs) : l'écran n'écrit aucun mot lui-même.
## Trois mises en page à l'essai (`variante` : "A" veillée, "B" deux cartes, "C" bandeau du score) ; une seule gardera.
## `clubs` : {"nous", "adversaire", "prochain"} (identités pour les écussons), posé par l'appelant.

signal continuer
signal arreter

var variante := "A"
var contenu: Dictionary = {}
var clubs: Dictionary = {}

func _ready() -> void:
	name = "CeSoir"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_reconstruire)

func montrer(donnees: Dictionary, identites: Dictionary = {}, v: String = "") -> void:
	contenu = donnees
	clubs = identites
	if not v.is_empty(): variante = v
	_reconstruire()

func _reconstruire() -> void:
	if not is_inside_tree() or contenu.is_empty(): return
	var vue := get_viewport_rect().size
	_e = clampf(minf(vue.x / 1920.0, vue.y / 1080.0), 0.5, 2.0)
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	var fond := ColorRect.new()
	fond.color = MenuJoueur.PAL.fond
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	MenuJoueur.fond_plein(fond)
	var marge := MarginContainer.new()
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for bord: String in ["left", "right", "top", "bottom"]: marge.add_theme_constant_override("margin_" + bord, _d(48))
	add_child(marge)
	match variante:
		"B": marge.add_child(_mise_en_page_b())
		"C": marge.add_child(_mise_en_page_c())
		_: marge.add_child(_mise_en_page_a())

# ── Lecture du contenu ─────────────────────────────────────────────────────────────────────────────

func _resultat() -> Dictionary:
	return contenu.get("resultat", {}) if contenu.get("resultat") is Dictionary else {}

func _prochain() -> Dictionary:
	return contenu.get("prochain", {}) if contenu.get("prochain") is Dictionary else {}

func _lettre() -> String:
	return {"victoire": "V", "nul": "N", "defaite": "D"}.get(str(_resultat().get("issue", "")), "N")

func _score() -> String:
	return "%d – %d" % [int(_resultat().get("pour", 0)), int(_resultat().get("contre", 0))]

func _phrase_gabi() -> String:
	var g: Variant = contenu.get("gabi")
	return str(g.get("texte", "")) if g is Dictionary else ""

# ── Morceaux communs ───────────────────────────────────────────────────────────────────────────────

func _gabi_portrait(diametre: float) -> Control:
	var cadre := PanelContainer.new()
	var rond := StyleBoxFlat.new()
	rond.bg_color = Charte.PANNEAU_2
	rond.set_corner_radius_all(Charte.RAYON_PILULE)
	rond.anti_aliasing = true
	cadre.add_theme_stylebox_override("panel", rond)
	cadre.custom_minimum_size = Vector2(_d(diametre), _d(diametre))
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait := PORTRAIT.new()
	portrait.framing = "visage"
	cadre.add_child(portrait)
	return cadre

## « Sauvegardé » : pastille de bon état (vert clair sur voile vert), le mot est toujours écrit.
func _marque_sauvegarde() -> Control:
	var p := PanelContainer.new()
	p.name = "CeSoirSauvegarde"
	p.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.VOILE_VERT, Color.TRANSPARENT, _d(16), _d(7)))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rang := _h(10)
	p.add_child(rang)
	var point := Trace.new("pave", Charte.VERT_CLAIR)
	point.custom_minimum_size = Vector2(_d(10), _d(10))
	point.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rang.add_child(point)
	rang.add_child(_texte(str(contenu.get("sauvegarde", "")), 16, Charte.VERT_CLAIR, Charte.TITRE_GRAS))
	return p

func _etiquette(texte: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.PANNEAU_3, Color.TRANSPARENT, _d(14), _d(5)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_texte(texte.to_upper(), 15, Charte.IVOIRE, Charte.TITRE_GRAS))
	return p

func _etiquettes() -> Control:
	var rang := HFlowContainer.new()
	rang.add_theme_constant_override("h_separation", _d(8))
	rang.add_theme_constant_override("v_separation", _d(6))
	var liste: Variant = _prochain().get("etiquettes")
	if liste is Array:
		for t: Variant in liste: rang.add_child(_etiquette(str(t)))
	return rang

func _pastille_resultat(taille: float) -> Control:
	return _pastille(_lettre(), taille * 1.4, taille, taille * 0.62)

func _ligne_resultat(taille: float) -> Control:
	var r := _resultat()
	var rang := _h(14)
	rang.add_child(_pastille_resultat(taille))
	var lieu := "domicile" if bool(r.get("domicile", true)) else "extérieur"
	rang.add_child(_texte(_score(), taille, Charte.IVOIRE, Charte.TITRE_EXTRA))
	rang.add_child(_texte("%s · %s" % [str(r.get("adversaire", "")), lieu], taille * 0.8, Charte.IVOIRE_2))
	return rang

## Bouton principal : le seul aplat doré de l'écran (charte), en pilule.
func _bouton_continuer() -> Button:
	var b := Button.new()
	b.name = "CeSoirContinuer"
	b.accessibility_name = str(contenu.get("libelles", {}).get("continuer", "")) + " · touche Espace"
	b.custom_minimum_size = Vector2(_d(360), _d(56))
	for look in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var plaque := Trace.new("pave", Charte.OR)
	plaque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(plaque)
	b.mouse_entered.connect(func(): plaque.couleur = Charte.OR_VIF; plaque.queue_redraw())
	b.mouse_exited.connect(func(): plaque.couleur = Charte.OR; plaque.queue_redraw())
	var rang := _h(14)
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rang.offset_left = _d(28)
	rang.offset_right = -_d(28)
	b.add_child(rang)
	var libelle := _texte(str(contenu.get("libelles", {}).get("continuer", "")).to_upper(), 22, Charte.PANNEAU, Charte.TITRE_EXTRA)
	libelle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rang.add_child(libelle)
	rang.add_child(_texte("Espace", 13, Charte.PANNEAU))
	b.pressed.connect(func(): continuer.emit())
	return b

## Sortie douce : bouton secondaire (contour, aucun doré), jamais bloquant.
func _bouton_arreter() -> Button:
	var b := Button.new()
	b.name = "CeSoirArreter"
	b.text = str(contenu.get("libelles", {}).get("arreter", ""))
	b.custom_minimum_size = Vector2(_d(260), _d(56))
	b.add_theme_font_override("font", Charte.TITRE_GRAS)
	b.add_theme_font_size_override("font_size", _f(20))
	for couleur in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(couleur, Charte.IVOIRE if couleur != "font_color" else Charte.IVOIRE_2)
	b.add_theme_stylebox_override("normal", Charte.style_pilule(Color.TRANSPARENT, Charte.IVOIRE_3, _d(24), _d(8)))
	b.add_theme_stylebox_override("hover", Charte.style_pilule(Charte.PANNEAU_2, Charte.IVOIRE_2, _d(24), _d(8)))
	b.add_theme_stylebox_override("pressed", Charte.style_pilule(Charte.PANNEAU_3, Charte.IVOIRE_2, _d(24), _d(8)))
	b.add_theme_stylebox_override("focus", Charte.style_pilule(Color.TRANSPARENT, Charte.OR, _d(24), _d(8)))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): arreter.emit())
	return b

func _sorties() -> Control:
	var rang := _h(16)
	rang.name = "CeSoirSorties"
	rang.add_child(_bouton_arreter())
	rang.add_child(_bouton_continuer())
	return rang

func _espace() -> Control:
	var v := Control.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

func _souffle() -> Control:
	var v := Control.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

## Bloc « ensuite » : écusson de l'adversaire, ce qui charge le match, la phrase du moteur.
func _bloc_prochain(grand: bool) -> Control:
	var p := _prochain()
	var carte := _panneau(Charte.PANNEAU, 28, 22)
	carte.name = "CeSoirProchain"
	var rang := _h(24)
	carte.add_child(rang)
	if p.is_empty():
		rang.add_child(_texte("—", 24, Charte.IVOIRE_3))
		return carte
	var club: Dictionary = clubs.get("prochain", {})
	rang.add_child(_sigle(club, 96 if grand else 72, 96 if grand else 72, 30 if grand else 24))
	var col := _v(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.add_child(col)
	col.add_child(_texte("ENSUITE", 14, Charte.OR, Charte.TITRE_GRAS))
	col.add_child(_texte(str(p.get("texte", "")), 30 if grand else 26, Charte.IVOIRE, Charte.TITRE_EXTRA, true))
	var e := _etiquettes()
	if e.get_child_count() > 0: col.add_child(e)
	return carte

# ── A · Veillée : une colonne centrée, la phrase de Gabi en grand ─────────────────────────────────

func _mise_en_page_a() -> Control:
	var colonne := _v(26)
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	var haut := _h(12)
	haut.add_child(_souffle())
	haut.add_child(_marque_sauvegarde())
	colonne.add_child(haut)
	colonne.add_child(_espace())
	var centre := CenterContainer.new()
	var milieu := _v(24)
	milieu.custom_minimum_size.x = _d(1180)
	centre.add_child(milieu)
	colonne.add_child(centre)
	var kicker := _h(14)
	kicker.add_child(_texte(str(contenu.get("titre", "")).to_upper(), 20, Charte.OR, Charte.TITRE_EXTRA))
	milieu.add_child(kicker)
	var rang := _h(28)
	rang.add_child(_gabi_portrait(120))
	var phrase := _texte(_phrase_gabi(), 54, Charte.IVOIRE, Charte.TITRE_EXTRA, true)
	phrase.name = "CeSoirGabi"
	phrase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rang.add_child(phrase)
	milieu.add_child(rang)
	milieu.add_child(_ligne_resultat(26))
	var espace := Control.new()
	espace.custom_minimum_size.y = _d(8)
	milieu.add_child(espace)
	milieu.add_child(_bloc_prochain(true))
	colonne.add_child(_espace())
	var bas := _h(16)
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_child(_sorties())
	colonne.add_child(bas)
	return colonne

# ── B · Deux cartes : le match à gauche, la suite à droite ───────────────────────────────────────

func _mise_en_page_b() -> Control:
	var colonne := _v(24)
	var haut := _h(12)
	haut.add_child(_texte(str(contenu.get("titre", "")).to_upper(), 20, Charte.OR, Charte.TITRE_EXTRA))
	haut.add_child(_souffle())
	haut.add_child(_marque_sauvegarde())
	colonne.add_child(haut)
	var corps := _h(28)
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(corps)
	var r := _resultat()
	# Carte du match
	var match_carte := _panneau(Charte.PANNEAU, 40, 34)
	match_carte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match_carte.size_flags_stretch_ratio = 1.15
	var gauche := _v(22)
	match_carte.add_child(gauche)
	var duel := _h(24)
	duel.alignment = BoxContainer.ALIGNMENT_CENTER
	duel.add_child(_sigle(clubs.get("nous", {}), 88, 88, 28))
	duel.add_child(_texte(_score(), 96, Charte.IVOIRE, Charte.TITRE_FICHE))
	duel.add_child(_sigle(clubs.get("adversaire", {}), 88, 88, 28))
	gauche.add_child(duel)
	var etat := _h(12)
	etat.alignment = BoxContainer.ALIGNMENT_CENTER
	etat.add_child(_pastille_resultat(24))
	etat.add_child(_texte(str(r.get("adversaire", "")), 22, Charte.IVOIRE_2))
	gauche.add_child(etat)
	gauche.add_child(_espace())
	var gabi := _h(22)
	gabi.add_child(_gabi_portrait(84))
	var phrase := _texte(_phrase_gabi(), 36, Charte.IVOIRE, Charte.TITRE_EXTRA, true)
	phrase.name = "CeSoirGabi"
	phrase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gabi.add_child(phrase)
	gauche.add_child(gabi)
	corps.add_child(match_carte)
	# Carte « ensuite »
	var droite := _panneau(Charte.PANNEAU, 40, 34)
	droite.name = "CeSoirProchain"
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var d := _v(22)
	droite.add_child(d)
	d.add_child(_texte("ENSUITE", 16, Charte.OR, Charte.TITRE_GRAS))
	var p := _prochain()
	if not p.is_empty():
		var tete := _h(20)
		tete.add_child(_sigle(clubs.get("prochain", {}), 110, 110, 34))
		var nom := _v(6)
		nom.alignment = BoxContainer.ALIGNMENT_CENTER
		nom.add_child(_texte(str(p.get("adversaire", "")), 38, Charte.IVOIRE, Charte.TITRE_EXTRA, true))
		nom.add_child(_texte(str(p.get("jour", "")), 22, Charte.IVOIRE_2))
		tete.add_child(nom)
		d.add_child(tete)
		d.add_child(_etiquettes())
	corps.add_child(droite)
	var bas := _h(16)
	bas.alignment = BoxContainer.ALIGNMENT_END
	bas.add_child(_sorties())
	colonne.add_child(bas)
	return colonne

# ── C · Bandeau du score en haut (comme l'après-match), phrase au centre, suite en bandeau ──────

func _mise_en_page_c() -> Control:
	var colonne := _v(26)
	var r := _resultat()
	var bandeau := PanelContainer.new()
	bandeau.name = "CeSoirBandeau"
	bandeau.add_theme_stylebox_override("panel", _fond(Charte.PANNEAU, 40, 18, -1, -1, Charte.RAYON_PANNEAU))
	var duel := _h(28)
	duel.alignment = BoxContainer.ALIGNMENT_CENTER
	bandeau.add_child(duel)
	var nous := _texte(str(clubs.get("nous", {}).get("name", "")), 30, Charte.IVOIRE, Charte.TITRE_EXTRA)
	nous.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nous.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	duel.add_child(nous)
	duel.add_child(_sigle(clubs.get("nous", {}), 72, 72, 24))
	var centre := _v(2)
	centre.add_child(_texte(_score(), 72, Charte.IVOIRE, Charte.TITRE_FICHE))
	duel.add_child(centre)
	duel.add_child(_sigle(clubs.get("adversaire", {}), 72, 72, 24))
	var eux := _texte(str(r.get("adversaire", "")), 30, Charte.IVOIRE, Charte.TITRE_EXTRA)
	eux.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	duel.add_child(eux)
	colonne.add_child(bandeau)
	var milieu := _panneau(Charte.PANNEAU, 48, 36)
	milieu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rang := _h(32)
	milieu.add_child(rang)
	rang.add_child(_gabi_portrait(104))
	var texte := _v(14)
	texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texte.alignment = BoxContainer.ALIGNMENT_CENTER
	texte.add_child(_texte("GABI", 16, Charte.OR, Charte.TITRE_GRAS))
	var phrase := _texte(_phrase_gabi(), 48, Charte.IVOIRE, Charte.TITRE_EXTRA, true)
	phrase.name = "CeSoirGabi"
	texte.add_child(phrase)
	rang.add_child(texte)
	colonne.add_child(milieu)
	colonne.add_child(_bloc_prochain(false))
	var bas := _h(16)
	bas.add_child(_marque_sauvegarde())
	bas.add_child(_souffle())
	bas.add_child(_sorties())
	colonne.add_child(bas)
	return colonne

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE:
		continuer.emit()
		get_viewport().set_input_as_handled()
