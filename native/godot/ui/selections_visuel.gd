extends RefCounted
## Sélections › Offres et Disponibilités (choix de Léo du 21/11/2026, option « frise des 90 jours ») :
## fenêtres internationales en bandes datées avec les drapeaux des nations, offres rangées par compétition
## (le choix se fait dans une petite fenêtre), annuaire des sélections avec drapeaux. Aucune phrase d'aide.
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Groupes = preload("res://ui/selections_groupes.gd")

const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const PALETTE := [Charte.MORAL, Charte.CONFIANCE, Charte.REPOS, Charte.INTENSIF, Charte.CONDITION, Charte.PERTE]
const DUAL := Charte.MORAL
const SEULE := Charte.CONFIANCE

# ---------------------------------------------------------------- petites pièces (conteneurs)

static func _iv() -> GDScript: return load("res://ui/international_view.gd")

## Les styles de ces écrans sont posés ici : le style hérité ne doit pas repasser dessus.
static func marquer(noeud: Node) -> Node:
	if noeud is Control: noeud.set_meta("immersive_style_applied", true)
	for enfant in noeud.get_children(): marquer(enfant)
	return noeud

static func _date(iso: Variant) -> String:
	var parts := str(iso).split("-")
	if parts.size() != 3 or not parts[1].is_valid_int(): return "—"
	return "%d %s" % [int(parts[2]), MOIS[clampi(int(parts[1]) - 1, 0, 11)]]

static func _jours(iso: String) -> float:
	return Time.get_unix_time_from_datetime_string(iso + "T00:00:00") / 86400.0

static func _couleur(cle: String) -> Color:
	return PALETTE[posmod(cle.hash(), PALETTE.size())]

static func _boite(fond: Color, bord: Color = Color.TRANSPARENT, rayon: int = Charte.RAYON_CARTE, marge: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	if bord != Color.TRANSPARENT: s.set_border_width_all(maxi(1, C.px(2)))
	s.set_corner_radius_all(C.px(rayon) if rayon < Charte.RAYON_PILULE else 999)
	s.set_content_margin_all(C.px(marge))
	return s

## Rend tout un cadre cliquable (survol crème léger) : bouton plat posé par-dessus.
static func _cliquable(cadre: Control, action: Callable, id: String, libelle: String) -> void:
	var b := Button.new()
	b.name = id
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var survol := _boite(Color(Charte.IVOIRE, .08))
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, Charte.IVOIRE))
	b.accessibility_name = libelle
	b.tooltip_text = libelle
	b.pressed.connect(action)
	cadre.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Tuile de chiffre (gros chiffre en couleur + légende courte), fond teinté.
static func _tuile(valeur: String, legende: String, couleur: Color, icone: String = "", action: Callable = Callable(), id: String = "") -> PanelContainer:
	var carte := PanelContainer.new()
	carte.name = id if not id.is_empty() else "Tuile_" + legende.validate_node_name()
	carte.add_theme_stylebox_override("panel", _boite(Charte.PANNEAU_2.lerp(couleur, .14), Color.TRANSPARENT, Charte.RAYON_CARTE, 14))
	var col := C.v(2)
	carte.add_child(col)
	var haut := C.h(8)
	col.add_child(haut)
	var chiffre := C.label(valeur, 34, couleur, true, 800)
	chiffre.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	C.fill(chiffre)
	haut.add_child(chiffre)
	if not icone.is_empty(): haut.add_child(C.icon(icone, 22, couleur))
	col.add_child(C.label(legende.to_upper(), 14, Charte.IVOIRE_2, true, 700))
	if action.is_valid(): _cliquable(carte, action, carte.name + "Lien", "%s %s" % [valeur, legende])
	return carte

## Pilule colorée cliquable (icône + mot court).
static func _pilule(texte: String, couleur: Color, action: Callable, id: String, icone: String = "", taille: int = 18) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", maxi(13, C.px(taille)))
	var normal := _boite(Charte.PANNEAU_3.lerp(couleur, .22), Color.TRANSPARENT, Charte.RAYON_PILULE, 8)
	normal.content_margin_left = C.px(14); normal.content_margin_right = C.px(14)
	normal.content_margin_top = C.px(5); normal.content_margin_bottom = C.px(5)
	var survol: StyleBoxFlat = normal.duplicate()
	survol.bg_color = Charte.PANNEAU_3.lerp(couleur, .42)
	var focus: StyleBoxFlat = normal.duplicate()
	focus.border_color = Charte.IVOIRE
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("focus", focus)
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(etat, couleur.lerp(Charte.IVOIRE, .25))
	if not icone.is_empty():
		b.icon = C.icon_texture(icone, couleur.lerp(Charte.IVOIRE, .25))
		b.add_theme_constant_override("icon_max_width", C.px(18))
	b.custom_minimum_size = Vector2(25, maxi(25, C.px(C.reach(34))))
	b.pressed.connect(action)
	return b

## Pastille d'état non cliquable (icône + mot).
static func _pastille(texte: String, couleur: Color, icone: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "Pastille_" + texte.validate_node_name()
	var s := _boite(Charte.PANNEAU_3.lerp(couleur, .18), Color.TRANSPARENT, Charte.RAYON_PETIT, 6)
	s.content_margin_left = C.px(10); s.content_margin_right = C.px(10)
	p.add_theme_stylebox_override("panel", s)
	var r := C.h(6)
	p.add_child(r)
	if not icone.is_empty(): r.add_child(C.icon(icone, 18, couleur))
	r.add_child(C.label(texte, 22, couleur, true, 700))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return p

static func _drapeau(app: Control, nation_id: String, largeur: int) -> Control:
	var d: Control = _iv().nation_badge(_iv().team_by_id(app.model, nation_id), largeur)
	d.custom_minimum_size = Vector2(C.px(largeur), C.px(largeur * .7))
	return d

static func _ouvrir_nation(app: Control, nation_id: String) -> void:
	_fermer_fenetre(app)
	app.navigation_controller.open_entity({"kind": "nation", "id": nation_id})

## Puce nation avec son drapeau (annuaire, frise, fenêtres) : mène à la fiche de la sélection.
static func puce_nation(app: Control, nation_id: String, nom: String, largeur_drapeau: int = 28) -> Button:
	var b := Button.new()
	b.name = "OpenNation_" + nation_id.validate_node_name()
	b.text = nom
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", maxi(13, C.px(21)))
	var normal := _boite(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 6)
	normal.content_margin_left = C.px(8); normal.content_margin_right = C.px(12)
	var survol: StyleBoxFlat = normal.duplicate()
	survol.bg_color = Charte.SELECTION
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(etat, Charte.IVOIRE)
	var equipe: Dictionary = _iv().team_by_id(app.model, nation_id)
	var code := str(equipe.get("flagCode", "")).to_lower()
	var chemin := "res://art/flags/%s.svg" % code
	if not code.is_empty() and ResourceLoader.exists(chemin):
		b.icon = load(chemin)
		b.add_theme_constant_override("icon_max_width", C.px(largeur_drapeau))
	b.accessibility_name = "Consulter la sélection · " + nom
	b.tooltip_text = b.accessibility_name
	b.set_meta("entity_kind", "nation")
	b.set_meta("entity_id", nation_id)
	b.pressed.connect(_ouvrir_nation.bind(app, nation_id))
	return b

# ---------------------------------------------------------------- petite fenêtre visuelle

static func _fermer_fenetre(app: Control) -> void:
	var ancien := app.get_node_or_null("SelectionsPetiteFenetre")
	if ancien != null:
		ancien.remove_from_group(PetiteFenetre.GROUPE)
		# Retirée de l'arbre tout de suite : jamais deux petites fenêtres empilées, même dans la même image.
		app.remove_child(ancien)
		ancien.queue_free()

## Petite fenêtre centrée : titre (drapeau éventuel), ✕, contenu fourni par `remplir(conteneur)`. Échap, ✕, clic à côté la ferment.
static func fenetre(app: Control, titre: String, nation_id: String, couleur: Color, remplir: Callable) -> Control:
	_fermer_fenetre(app)
	var calque := Control.new()
	calque.name = "SelectionsPetiteFenetre"
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.add_child(calque)
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var voile := ColorRect.new()
	voile.name = "SelectionsPetiteFenetreACote"
	voile.color = Color(0, 0, 0, .45)
	calque.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fermer := func(): _fermer_fenetre(app)
	voile.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed: fermer.call())
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cadre := PanelContainer.new()
	cadre.name = "SelectionsPetiteFenetreCadre"
	cadre.custom_minimum_size.x = C.px(560)
	var style := _boite(Charte.PANNEAU, couleur, Charte.RAYON_PANNEAU, 20)
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(style, Charte.RAYON_PANNEAU))
	centre.add_child(cadre)
	var col := C.v(14)
	cadre.add_child(col)
	var tete := C.h(12)
	col.add_child(tete)
	if not nation_id.is_empty(): tete.add_child(_drapeau(app, nation_id, 64))
	var t := C.label(titre, 30, Charte.IVOIRE, true, 800)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(t)
	tete.add_child(t)
	var croix := _pilule("✕", Charte.IVOIRE_2, fermer, "SelectionsPetiteFenetreFermer", "", 20)
	croix.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(croix)
	remplir.call(col)
	marquer(calque)
	PetiteFenetre.enregistrer(calque, fermer)
	return calque

# ---------------------------------------------------------------- en-tête et annuaire

## Annuaire « Les sélections » : chaque puce porte son drapeau.
static func annuaire(app: Control, parent: Control, international: Dictionary) -> void:
	var flux := HFlowContainer.new()
	flux.name = "InternationalNationLinks"
	flux.add_theme_constant_override("h_separation", C.px(8))
	flux.add_theme_constant_override("v_separation", C.px(8))
	parent.add_child(C.label("LES SÉLECTIONS", 18, C.GOLD, true, 700))
	parent.add_child(flux)
	for team: Dictionary in international.get("teams", []):
		flux.add_child(puce_nation(app, str(team.id), str(team.name), 26))
	marquer(flux)


# ---------------------------------------------------------------- liste à lignes (façon Effectif)

const FAMILLES_COULEURS := {"six-nations": Charte.CONFIANCE, "rugby-world-cup": Charte.INTENSIF, "nations-championship": Charte.REPOS, "rugby-championship": Charte.CONDITION, "tournee-ete": Charte.MORAL}

## Clé d'une compétition sans suffixe d'année (id avec année → id de la famille).
static func _cle_comp(identifiant: String) -> String:
	var r := RegEx.new()
	r.compile("-\\d{4}$")
	return r.sub(identifiant.to_lower(), "")

## Couleur fixe d'une compétition : table de la vue d'ensemble si elle existe, sinon table locale provisoire.
static func _couleur_comp(identifiant: String, nom: String = "") -> Color:
	var iv := _iv()
	if iv.has_method("couleur_competition"):
		var c: Variant = iv.call("couleur_competition", nom if not nom.is_empty() else identifiant)
		if c is Color: return c
	var cle := _cle_comp(identifiant)
	return FAMILLES_COULEURS[cle] if FAMILLES_COULEURS.has(cle) else _couleur(cle)

static func _etat(app: Control, ns: String) -> Dictionary:
	var cle := "selections_" + ns
	if not (app.management_ui.get(cle) is Dictionary): app.management_ui[cle] = {"filtre": "tous", "tri": "", "asc": true}
	return app.management_ui[cle]

static func _txt(texte: String, taille: int, couleur: Color, poids: int = 700) -> Label:
	var l := C.label(texte, taille, couleur, true, poids)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	C.fill(l)
	return l

## Petite étiquette non cliquable (mot + pictogramme), taille réduite pour les cellules.
static func _puce(texte: String, couleur: Color, icone: String = "", taille: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	var s := _boite(Charte.PANNEAU_3.lerp(couleur, .2), Color.TRANSPARENT, Charte.RAYON_PETIT, 4)
	s.content_margin_left = C.px(10); s.content_margin_right = C.px(10)
	p.add_theme_stylebox_override("panel", s)
	var r := C.h(6)
	p.add_child(r)
	if not icone.is_empty(): r.add_child(C.icon(icone, taille, couleur))
	var l := C.label(texte, taille, couleur.lerp(Charte.IVOIRE, .2), true, 700)
	r.add_child(l)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p

## Tuile de chiffre cliquable (bouton) : légende en haut, gros chiffre en couleur.
static func _tuile_bouton(valeur: String, legende: String, couleur: Color, action: Callable, id: String) -> Button:
	var b := Button.new()
	b.name = id
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(C.px(210), maxi(25, C.px(C.reach(88))))
	var normal := _boite(Charte.PANNEAU_2.lerp(couleur, .14), Color.TRANSPARENT, Charte.RAYON_CARTE, 12)
	var survol := _boite(Charte.PANNEAU_2.lerp(couleur, .28), Color.TRANSPARENT, Charte.RAYON_CARTE, 12)
	b.add_theme_stylebox_override("normal", normal)
	for etat in ["hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(etat, survol)
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE))
	var col := C.v(0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, C.px(12))
	col.add_child(C.label(legende.to_upper(), 14, Charte.IVOIRE_2, true, 700))
	var chiffre := C.label(valeur, 36, couleur, true, 800)
	chiffre.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	col.add_child(chiffre)
	b.accessibility_name = "%s %s" % [valeur, legende]
	b.pressed.connect(action)
	return b

## Pastille de filtre (nom + effectif) ; la pastille choisie porte un contour crème.
static func _filtre_pastille(app: Control, etat: Dictionary, ns: String, cle: String, texte: String, n: int, couleur: Color, icone: String = "") -> Button:
	var agir := func():
		etat.filtre = cle
		app._render(false)
	var b := _pilule("%s  %d" % [texte, n], couleur, agir, "Filtre_%s_%s" % [ns, cle.validate_node_name()], icone, 19)
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
	if str(etat.filtre) == cle:
		var s: StyleBoxFlat = (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate()
		s.bg_color = Charte.PANNEAU_3.lerp(couleur, .45)
		s.border_color = Charte.IVOIRE
		s.set_border_width_all(2)
		for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, s)
	return b

static func _barre_filtres(pastilles: Array) -> PanelContainer:
	var barre := PanelContainer.new()
	barre.name = "SelectionsFiltres"
	var s := _boite(Charte.BANDEAU, Charte.BANDEAU_BORD, Charte.RAYON_PETIT, 10)
	barre.add_theme_stylebox_override("panel", s)
	var flux := HFlowContainer.new()
	flux.add_theme_constant_override("h_separation", C.px(8))
	flux.add_theme_constant_override("v_separation", C.px(8))
	barre.add_child(flux)
	for p: Control in pastilles: flux.add_child(p)
	return barre

## En-têtes de colonnes triables. colonnes : [{t, k (clé de tri, vide = non triable), r (poids)}].
static func _entetes(app: Control, etat: Dictionary, colonnes: Array) -> PanelContainer:
	var bande := PanelContainer.new()
	bande.name = "SelectionsEntetes"
	var s := _boite(Charte.BANDEAU_ENTETE, Color.TRANSPARENT, 0, 0)
	s.content_margin_left = C.px(12); s.content_margin_right = C.px(12)
	s.content_margin_top = C.px(4); s.content_margin_bottom = C.px(4)
	bande.add_theme_stylebox_override("panel", s)
	var rang := C.h(8)
	bande.add_child(rang)
	for col: Dictionary in colonnes:
		var k := str(col.get("k", ""))
		var cadre := HBoxContainer.new()
		cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cadre.size_flags_stretch_ratio = float(col.r)
		cadre.custom_minimum_size.x = 1
		rang.add_child(cadre)
		if k.is_empty():
			cadre.add_child(_txt(str(col.t), 16, Charte.IVOIRE_3))
			continue
		var b := Button.new()
		b.name = "Tri_" + k.validate_node_name()
		var actif := str(etat.tri) == k
		b.text = str(col.t) + ((" ▲" if etat.asc else " ▼") if actif else "")
		b.flat = true
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = maxi(25, C.px(C.reach(30)))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", C.BOLD)
		b.add_theme_font_size_override("font_size", maxi(12, C.px(16)))
		for etat_c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(etat_c, Charte.IVOIRE if actif else Charte.IVOIRE_3)
		for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.accessibility_name = "Trier par " + str(col.t).to_lower()
		b.pressed.connect(func():
			if str(etat.tri) == k: etat.asc = not etat.asc
			else:
				etat.tri = k
				etat.asc = true
			app._render(false))
		cadre.add_child(b)
	return bande

## Ligne de liste : [conteneur, cellules]. Survol et rayures par SurvolLigne.
static func _ligne(ratios: Array) -> Array:
	var ligne := PanelContainer.new()
	var s := StyleBoxEmpty.new()
	s.content_margin_left = C.px(12); s.content_margin_right = C.px(12)
	s.content_margin_top = C.px(5); s.content_margin_bottom = C.px(5)
	ligne.add_theme_stylebox_override("panel", s)
	ligne.custom_minimum_size.y = C.px(58)
	var rang := C.h(8)
	ligne.add_child(rang)
	var cellules: Array = []
	for r: float in ratios:
		var c := HBoxContainer.new()
		c.add_theme_constant_override("separation", C.px(8))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = r
		c.custom_minimum_size.x = 1
		c.clip_contents = true
		rang.add_child(c)
		cellules.append(c)
	SurvolLigne.poser(ligne)
	return [ligne, cellules]

static func _centre(cellule: Control, noeud: Control) -> void:
	noeud.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cellule.add_child(noeud)

static func _bandeau_groupe(texte: String, n: int, couleur: Color, id: String) -> PanelContainer:
	var carte := PanelContainer.new()
	carte.name = id
	var s := _boite(Charte.PANNEAU, Color.TRANSPARENT, 0, 0)
	s.content_margin_left = C.px(12); s.content_margin_top = C.px(6); s.content_margin_bottom = C.px(6)
	carte.add_theme_stylebox_override("panel", s)
	var r := C.h(10)
	carte.add_child(r)
	var barre := ColorRect.new()
	barre.color = couleur
	barre.custom_minimum_size = Vector2(C.px(5), C.px(26))
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(barre)
	var t := C.label(texte, 26, Charte.IVOIRE, true, 800)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(t)
	var nb := C.label(str(n), 26, couleur, true, 800)
	nb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(nb)
	return carte

## Seules les LISTES défilent (page fixe) : les lignes vivent dans leur propre cadre, filtres et en-têtes restent en place.
static func _defilant(corps: Control) -> ScrollContainer:
	var defile := ScrollContainer.new()
	defile.name = "SelectionsListeDefile"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.add_child(corps)
	return defile

static func _habiller_liste(col: VBoxContainer) -> PanelContainer:
	var cadre := PanelContainer.new()
	cadre.name = "SelectionsListeCadre"
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(_boite(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_CARTE, 0), Charte.RAYON_CARTE))
	cadre.add_child(col)
	return cadre

## Bouton plat drapeau + nom, mène à la fiche de la sélection.
static func _nom_nation(app: Control, nation_id: String, nom: String, id: String, taille: int = 24) -> Button:
	var b := Button.new()
	b.name = id
	b.text = nom
	b.flat = true
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", maxi(13, C.px(taille)))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(etat, Charte.IVOIRE)
	for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 2))
	var code := str(_iv().team_by_id(app.model, nation_id).get("flagCode", "")).to_lower()
	var chemin := "res://art/flags/%s.svg" % code
	if not code.is_empty() and ResourceLoader.exists(chemin):
		b.icon = load(chemin)
		b.add_theme_constant_override("icon_max_width", C.px(38))
		b.add_theme_constant_override("h_separation", C.px(10))
	b.accessibility_name = "Consulter la sélection · " + nom
	b.tooltip_text = b.accessibility_name
	b.set_meta("entity_kind", "nation")
	b.set_meta("entity_id", nation_id)
	b.pressed.connect(_ouvrir_nation.bind(app, nation_id))
	return b

static func _trier(lignes: Array, etat: Dictionary) -> void:
	if str(etat.tri).is_empty(): return
	var k := "s_" + str(etat.tri)
	var asc: bool = etat.asc
	lignes.sort_custom(func(a: Dictionary, b: Dictionary):
		var x: Variant = a.get(k, 0)
		var y: Variant = b.get(k, 0)
		if x == y: return str(a.get("nom", "")) < str(b.get("nom", ""))
		return (x < y) if asc else (x > y))

static func _plage(a: String, b: String) -> String:
	var pa := a.split("-")
	var pb := b.split("-")
	if pa.size() != 3 or pb.size() != 3 or not pa[1].is_valid_int() or not pb[1].is_valid_int(): return _date(a) if pa.size() == 3 else "—"
	if a == b: return _date(a)
	if pa[1] == pb[1]: return "%d–%d %s" % [int(pa[2]), int(pb[2]), MOIS[clampi(int(pa[1]) - 1, 0, 11)]]
	return "%s–%s" % [_date(a), _date(b)]

# ---------------------------------------------------------------- Offres

## Clic direct : le choix du rôle (Club + sélection / Sélection seule) est le clic final, sans seconde confirmation.
static func _prendre(app: Control, nation: String, _nom: String, role: String, offer_id: String = "") -> void:
	_fermer_fenetre(app)
	var payload := {"nation": nation, "role": role, "confirmed": true}
	if not offer_id.is_empty(): payload.offerId = offer_id
	app._command("national_take_job", payload)

## Postuler : un clic sur un poste libre, sans confirmation ; la réponse arrive par courrier.
static func _postuler(app: Control, nation: String) -> void:
	app._command("national_apply", {"nation": nation})

static func _couleur_candidature(etat: String) -> Color:
	match etat:
		"envoyee": return Charte.CONFIANCE
		"refusee": return Charte.PERTE
	return Charte.IVOIRE_2

static func _quitter(app: Control) -> void:
	app._command("national_leave_job", {"confirmed": true})

static func _jobs(app: Control, international: Dictionary) -> Array:
	var jobs: Array = international.get("jobs", []).duplicate()
	var demande := str(app.management_ui.get("international_cible", ""))
	for i in jobs.size():
		if str(jobs[i].nation) == demande:
			jobs.push_front(jobs.pop_at(i))
			break
	return jobs

static func _boutons_offre(app: Control, parent: Control, job: Dictionary, role: String, taille: int = 17) -> void:
	var nation := str(job.nation)
	var nom := str(job.get("name", nation))
	var offer_id := str(job.get("offerId", ""))
	if role != "nation":
		var dual := _pilule("Club + sélection", DUAL, _prendre.bind(app, nation, nom, "dual", offer_id), "NationalJobDual_" + nation, "shield", taille)
		parent.add_child(dual)
	var seule := _pilule("Sélection seule", SEULE, _prendre.bind(app, nation, nom, "nation", offer_id), "NationalJobOnly_" + nation, "flag", taille)
	parent.add_child(seule)

static func _pied_offres(app: Control, view: Control, role: String) -> void:
	if role != "dual": return
	var current: Dictionary = _iv().managed_team(app.model)
	var ligne := C.h(10)
	view.add_child(ligne)
	if not current.is_empty():
		var plein := _pilule("Se consacrer à la sélection", SEULE, _prendre.bind(app, current.id, current.name, "nation"), "NationalJobCurrentOnly", "flag")
		ligne.add_child(plein)
	ligne.add_child(_pilule("Quitter la sélection", Charte.PERTE, _quitter.bind(app), "NationalJobLeave", "arrow"))
	# L'enjeu se lit AVANT le clic (un seul clic, sans confirmation) : pastilles icône + couleur, sans chiffre exact ni phrase.
	var poste := _pastille("Quitte le poste", Charte.PERTE)
	poste.name = "NationalJobLeaveEnjeuPoste"
	var nation_id := str(app.model.get("international", {}).get("nation", ""))
	if not nation_id.is_empty():
		var drapeau := _drapeau(app, nation_id, 28)
		drapeau.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rangee_poste := poste.get_child(0)
		rangee_poste.add_child(drapeau)
		rangee_poste.move_child(drapeau, 0)
	poste.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(poste)
	var reputation := _pastille("Réputation ▼", Charte.PERTE, "star")
	reputation.name = "NationalJobLeaveEnjeuReputation"
	reputation.tooltip_text = "Réputation"
	reputation.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(reputation)

## Compétition à venir d'une nation (fenêtre des 90 jours, sinon première rencontre annoncée).
static func _competition_de(international: Dictionary, nation: String, today: String) -> Dictionary:
	var dispo: Dictionary = international.get("availability", {}) if international.get("availability") is Dictionary else {}
	# Fenêtre en cours d'abord (même règle que la liste des sélections : elle prime sur la suivante).
	var nw_cours: Variant = dispo.get("nationWindows", {}).get(nation) if dispo.get("nationWindows") is Dictionary else null
	if nw_cours is Dictionary and not str(nw_cours.get("through", "")).is_empty() and str(nw_cours.get("from", "")) <= today and str(nw_cours.through) >= today:
		return {"cle": str(nw_cours.competitionId), "nom": str(nw_cours.get("competition", nw_cours.competitionId)), "from": str(nw_cours.from), "through": str(nw_cours.through)}
	for w: Dictionary in dispo.get("windows", []):
		if str(w.get("through", "")) < today: continue
		for n: Dictionary in w.get("nations", []):
			if str(n.get("id", "")) == nation: return {"cle": str(w.competitionId), "nom": str(w.competitionName), "from": str(w.from), "through": str(w.through)}
	# Fenêtre au-delà des 90 jours : début ET fin viennent du moteur (availability.nationWindows).
	var nw: Variant = dispo.get("nationWindows", {}).get(nation) if dispo.get("nationWindows") is Dictionary else null
	if nw is Dictionary and not str(nw.get("through", "")).is_empty():
		return {"cle": str(nw.competitionId), "nom": str(nw.get("competition", nw.competitionId)), "from": str(nw.from), "through": str(nw.through)}
	var meilleur := {}
	for edition: Dictionary in international.get("editions", []):
		for f: Dictionary in edition.get("fixtures", []):
			if f.get("homeId") != nation and f.get("awayId") != nation: continue
			var d := str(f.get("date", ""))
			if d < today or f.get("result") is Dictionary: continue
			if meilleur.is_empty() or d < str(meilleur.from):
				meilleur = {"cle": str(edition.get("id", "")), "nom": str(edition.get("name", edition.get("id", ""))), "from": d, "through": ""}
	return meilleur

## Prochaine rencontre d'une sélection (date et adversaire), vide si aucune n'est annoncée.
static func _prochain_match(international: Dictionary, nation: String, today: String) -> Dictionary:
	var m := {}
	for edition: Dictionary in international.get("editions", []):
		for f: Dictionary in edition.get("fixtures", []):
			if f.get("homeId") != nation and f.get("awayId") != nation: continue
			var d := str(f.get("date", "")).substr(0, 10)
			if d < today or f.get("result") is Dictionary: continue
			if m.is_empty() or d < str(m.date): m = {"date": d, "heure": str(f.get("kickoffLocal", "")) if f.get("kickoffLocal") is String else "", "adv": str(f.get("awayId", "")) if f.get("homeId") == nation else str(f.get("homeId", ""))}
	return m

static func _rang(international: Dictionary, nation: String) -> int:
	var classement: Variant = international.get("rankings")
	if classement is Array:
		for r: Variant in classement:
			if r is Dictionary and str(r.get("nation", "")) == nation and r.has("rank"): return int(r.rank)
	return -1

const STATUTS := ["offre", "vacant", "interim", "en_place"]
const STATUT_TEXTE := {"offre": "Offre reçue", "vacant": "Poste vacant", "interim": "Intérim", "en_place": "En place"}
const STATUT_GROUPE := {"offre": "OFFRES REÇUES", "vacant": "POSTES VACANTS", "interim": "INTÉRIM", "en_place": "EN PLACE"}
const STATUT_ICONE := {"offre": "mail", "vacant": "flag", "interim": "hourglass", "en_place": "shield"}
const STATUT_ACTION := {"offre": "Ouvrir", "vacant": "Postuler", "interim": "Postuler"}
## Candidature à un poste libre (07/12/2026, « logique FM ») : état affiché à la place du bouton.
const CANDIDATURE_TEXTE := {"envoyee": "Candidature envoyée", "refusee": "Refusée", "expiree": "Expirée"}
const CANDIDATURE_ICONE := {"envoyee": "hourglass", "refusee": "", "expiree": "calendar"}

static func _couleur_statut(statut: String) -> Color:
	match statut:
		"offre": return Charte.CONDITION
		"vacant": return Charte.MORAL
		"interim": return Charte.INTENSIF
	return Charte.IVOIRE_2

static func _fourchette(a: Variant, b: Variant, suffixe: String) -> String:
	if not (a is int or a is float) or not (b is int or b is float): return ""
	if int(a) == int(b): return "%d %s" % [int(a), suffixe]
	return "%d–%d %s" % [int(a), int(b), suffixe]

## Couleur de la jauge : mêmes seuils (±5) que les chances du moteur, pour que jauge et pastille ne se contredisent jamais.
static func couleur_jauge(requise: float, mienne: float) -> Color:
	if mienne < 0: return Charte.IVOIRE_2
	return Charte.CONDITION if requise <= mienne - 5 else (Charte.INTENSIF if requise <= mienne + 5 else Charte.PERTE)

## Jauge de réputation : capsule à la hauteur demandée, trait crème à celle du manager (sans chiffre).
static func _jauge(requise: float, mienne: float, tip: String) -> Control:
	var j := Control.new()
	j.custom_minimum_size = Vector2(C.px(60), maxi(25, C.px(C.reach(26))))
	j.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	j.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	j.tooltip_text = tip
	j.mouse_filter = Control.MOUSE_FILTER_PASS
	j.draw.connect(func():
		var w := j.size.x
		var h := j.size.y
		_boite(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 0).draw(j.get_canvas_item(), Rect2(0, h * .5 - C.px(5), w, C.px(10)))
		var couleur := couleur_jauge(requise, mienne)
		var cw := maxf(C.px(26), w * .14)
		var x := clampf(requise / 100.0 * w - cw * .5, 0, w - cw)
		_boite(couleur, Color.TRANSPARENT, Charte.RAYON_PILULE, 0).draw(j.get_canvas_item(), Rect2(x, h * .5 - C.px(6), cw, C.px(12)))
		if mienne >= 0:
			var tx := clampf(mienne / 100.0 * w, 1, w - 1)
			j.draw_line(Vector2(tx, 2), Vector2(tx, h - 2), Charte.IVOIRE, maxf(2, C.px(3))))
	return j

## Offres : liste à lignes groupée par statut (ou liste unique tant que le moteur n'en fournit pas).
static func offres(app: Control, international: Dictionary, role: String, nation_demandee: String = "") -> Control:
	var view := C.v(C.px(8))
	view.name = "Offres"
	C.fill(view, true)
	var jobs := _jobs(app, international)
	var today: String = _iv()._today(app.model)
	var etat := _etat(app, "offres")
	var reputation: float = float(international.get("managerReputation", -1)) if international.get("managerReputation") is int or international.get("managerReputation") is float else -1.0
	var avec_statut := false
	var lignes: Array = []
	var comps := {}
	for job: Dictionary in jobs:
		var nation := str(job.nation)
		var comp := _competition_de(international, nation, today)
		var statut := str(job.get("status", ""))
		if statut in STATUTS: avec_statut = true
		var cle := _cle_comp(str(comp.get("cle", ""))) if not comp.is_empty() else "_"
		if cle != "_" and not comps.has(cle): comps[cle] = {"nom": str(comp.get("nom", cle)), "id": str(comp.get("cle", cle)), "n": 0}
		if comps.has(cle): comps[cle].n += 1
		var proch := _prochain_match(international, nation, today)
		var rang := _rang(international, nation)
		var salaire: Variant = job.get("salaryMin")
		var chance := str(job.get("chance", "")) if job.get("chance") != null else ""
		lignes.append({"job": job, "nation": nation, "nom": str(job.get("name", nation)), "comp": comp, "cle": cle, "statut": statut, "proch": proch, "rang": rang,
			"s_rang": rang if rang > 0 else 999, "s_nom": str(job.get("name", nation)), "s_comp": str(comp.get("nom", "~")), "s_statut": STATUTS.find(statut) if statut in STATUTS else 9,
			"s_rep": float(job.get("reputationRequired", -1)) if job.get("reputationRequired") is int or job.get("reputationRequired") is float else 999.0,
			"s_salaire": float(salaire) if salaire is int or salaire is float else 99999.0,
			"s_contrat": float(job.get("contractMin", 99)) if job.get("contractMin") is int or job.get("contractMin") is float else 99.0,
			"s_chance": ["elevees", "moyennes", "faibles"].find(chance) if chance in ["elevees", "moyennes", "faibles"] else 9,
			"s_match": str(proch.get("date", "9999"))})
	var filtre := str(etat.filtre)
	var visibles := lignes.filter(func(l): return filtre == "tous" or (filtre.begins_with("st:") and l.statut == filtre.substr(3)) or (filtre.begins_with("co:") and l.cle == filtre.substr(3)))
	if not nation_demandee.is_empty():
		for ligne: Dictionary in lignes:
			if ligne.nation == nation_demandee and not visibles.has(ligne):
				etat.filtre = "tous"
				visibles = lignes
				break
	var a_rang := lignes.any(func(l): return l.rang > 0)
	var a_match := lignes.any(func(l): return not l.proch.is_empty())
	var a_rep := lignes.any(func(l): return l.job.get("reputationRequired") is int or l.job.get("reputationRequired") is float)
	var a_salaire := lignes.any(func(l): return l.job.get("salaryMin") is int or l.job.get("salaryMin") is float)
	var a_contrat := lignes.any(func(l): return l.job.get("contractMin") is int or l.job.get("contractMin") is float)
	var a_chance := lignes.any(func(l): return str(l.job.get("chance", "")) in ["elevees", "moyennes", "faibles"])
	var comptes := {}
	for s in STATUTS: comptes[s] = lignes.filter(func(l): return l.statut == s).size()
	# Tuiles de chiffres.
	var tuiles := C.h(10)
	view.add_child(tuiles)
	if avec_statut:
		for s: String in STATUTS:
			var action := func():
				etat.filtre = "st:" + s
				app._render(false)
			tuiles.add_child(_tuile_bouton(str(comptes[s]), STATUT_GROUPE[s], _couleur_statut(s), action, "OffresTuile_" + s))
	else:
		var tout := func():
			etat.filtre = "tous"
			app._render(false)
		tuiles.add_child(_tuile_bouton(str(lignes.size()), "Postes ouverts", Charte.MORAL, tout, "OffresTuile_ouverts"))
	var actuelle: Dictionary = _iv().managed_team(app.model)
	if not actuelle.is_empty():
		tuiles.add_child(_tuile_bouton(str(actuelle.get("name", "")), "En poste", Charte.CONDITION, _ouvrir_nation.bind(app, str(actuelle.id)), "OffresTuile_enposte"))
	# Filtres en pastilles.
	var pastilles: Array = [_filtre_pastille(app, etat, "offres", "tous", "Toutes", lignes.size(), Charte.IVOIRE)]
	if avec_statut:
		for s: String in STATUTS:
			if int(comptes[s]) > 0: pastilles.append(_filtre_pastille(app, etat, "offres", "st:" + s, STATUT_GROUPE[s].capitalize(), int(comptes[s]), _couleur_statut(s), STATUT_ICONE[s]))
	for cle: String in comps:
		pastilles.append(_filtre_pastille(app, etat, "offres", "co:" + cle, str(comps[cle].nom), int(comps[cle].n), _couleur_comp(str(comps[cle].id), str(comps[cle].nom)), "trophy"))
	# Colonnes.
	var colonnes: Array = []
	if a_rang: colonnes.append({"t": "N°", "k": "rang", "r": .55})
	colonnes.append({"t": "SÉLECTION", "k": "nom", "r": 2.3})
	colonnes.append({"t": "COMPÉTITION", "k": "comp", "r": 2.5})
	if avec_statut: colonnes.append({"t": "POSTE", "k": "statut", "r": 1.5})
	if a_rep: colonnes.append({"t": "RÉPUTATION DEMANDÉE", "k": "rep", "r": 2.0})
	if a_salaire: colonnes.append({"t": "SAL. " + G.salary_period(true).to_upper(), "k": "salaire", "r": 1.3})
	if a_contrat: colonnes.append({"t": "CONTRAT", "k": "contrat", "r": 1.0})
	if a_chance: colonnes.append({"t": "CHANCES", "k": "chance", "r": 1.4})
	if a_match: colonnes.append({"t": "PROCHAIN MATCH", "k": "match", "r": 2.7})
	colonnes.append({"t": "", "k": "", "r": 1.6})
	var ratios: Array = colonnes.map(func(c): return float(c.r))
	var liste := C.v(0)
	liste.name = "SelectionsListe"
	liste.add_child(_barre_filtres(pastilles))
	liste.add_child(_entetes(app, etat, colonnes))
	var corps := C.v(0)
	corps.name = "SelectionsListeLignes"
	C.fill(corps)
	# Groupes.
	var groupes: Array = []
	if avec_statut:
		for s: String in STATUTS:
			var g := visibles.filter(func(l): return l.statut == s)
			if not g.is_empty(): groupes.append({"cle": s, "titre": STATUT_GROUPE[s], "couleur": _couleur_statut(s), "lignes": g})
		var sans := visibles.filter(func(l): return not (l.statut in STATUTS))
		if not sans.is_empty(): groupes.append({"cle": "ouverts", "titre": "POSTES OUVERTS", "couleur": Charte.MORAL, "lignes": sans})
	elif not visibles.is_empty():
		groupes.append({"cle": "ouverts", "titre": "POSTES OUVERTS", "couleur": Charte.MORAL, "lignes": visibles})
	for g: Dictionary in groupes:
		var rangs: Array = g.lignes
		_trier(rangs, etat)
		if str(etat.tri).is_empty() and a_rang: rangs.sort_custom(func(a, b): return a.s_rang < b.s_rang)
		corps.add_child(_bandeau_groupe(str(g.titre), rangs.size(), g.couleur, "OffresGroupe_" + str(g.cle)))
		for l: Dictionary in rangs: corps.add_child(_ligne_offre(app, l, ratios, colonnes, role, reputation, today))
	if lignes.is_empty(): corps.add_child(_pilule("Aucun poste ouvert", Charte.IVOIRE_2, func(): app._navigate("Calendrier"), "OffresAucun", "flag"))
	liste.add_child(_defilant(corps))
	view.add_child(_habiller_liste(liste))
	_pied_offres(app, view, role)
	return marquer(view)

## Ligne de la nation du courrier : fond de survol permanent renforcé, défilée jusqu'à l'écran.
static func _mettre_en_avant(app: Control, ligne: Control) -> void:
	ligne.name = "OffreLigneCible"
	var fond := Panel.new()
	fond.name = "OffreLigneCibleFond"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _boite(SurvolLigne.BANDE, Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	# Fond seul, un cran plus clair que le survol : aucun trait qui puisse couper le rang, la pastille ou les dates.
	style.bg_color = Color(SurvolLigne.BANDE, .27)
	fond.add_theme_stylebox_override("panel", style)
	ligne.add_child(fond)
	ligne.move_child(fond, 0)
	(func():
		await app.get_tree().process_frame
		await app.get_tree().process_frame
		if not is_instance_valid(ligne): return
		var a := ligne.get_parent()
		while a != null:
			if a is ScrollContainer:
				(a as ScrollContainer).ensure_control_visible(ligne)
				break
			a = a.get_parent()).call()

static func _ligne_offre(app: Control, l: Dictionary, ratios: Array, colonnes: Array, role: String, reputation: float, _today: String) -> Control:
	var duo := _ligne(ratios)
	var ligne: Control = duo[0]
	var cellules: Array = duo[1]
	var job: Dictionary = l.job
	var comp: Dictionary = l.comp
	var nation: String = l.nation
	var statut: String = l.statut
	if nation == str(app.management_ui.get("international_cible", "")): _mettre_en_avant(app, ligne)
	var couleur_comp := _couleur_comp(str(comp.get("cle", "")), str(comp.get("nom", ""))) if not comp.is_empty() else Charte.IVOIRE_2
	var i := 0
	for col: Dictionary in colonnes:
		var c: HBoxContainer = cellules[i]
		i += 1
		match str(col.k):
			"rang": _centre(c, _txt(str(l.rang) if l.rang > 0 else "—", 22, Charte.IVOIRE_2, 800))
			"nom": c.add_child(_nom_nation(app, nation, l.nom, "OpenNation_" + nation.validate_node_name()))
			"comp":
				var v := C.v(2)
				v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				c.add_child(v)
				if comp.is_empty(): v.add_child(_puce("Sans match annoncé", Charte.IVOIRE_2, "calendar", 17))
				else:
					v.add_child(_puce(str(comp.nom), couleur_comp, "trophy", 17))
					var t := _plage(str(comp.from), str(comp.through) if not str(comp.get("through", "")).is_empty() else str(comp.from))
					v.add_child(_txt(t, 15, Charte.IVOIRE_3, 600))
			"statut":
				if statut in STATUTS: _centre(c, _puce(STATUT_TEXTE.get(statut, "—"), _couleur_statut(statut), STATUT_ICONE.get(statut, ""), 17))
				else: c.add_child(_txt("—", 20, Charte.IVOIRE_3))
			"rep":
				var requise: Variant = job.get("reputationRequired")
				if requise is int or requise is float: c.add_child(_jauge(float(requise), reputation, "Réputation demandée"))
				else: c.add_child(_txt("—", 20, Charte.IVOIRE_3))
			"salaire":
				var minimum: Variant = job.get("salaryMin")
				var maximum: Variant = job.get("salaryMax")
				var montant := "—"
				if (minimum is int or minimum is float) and (maximum is int or maximum is float):
					# Les offres de sélectionneur arrivent en milliers d’euros annuels.
					var bas := G.salary_amount(float(minimum) * 1000.0 / 52.0)
					var haut := G.salary_amount(float(maximum) * 1000.0 / 52.0)
					montant = bas if bas == haut else bas.trim_suffix(" €") + "–" + haut
				var salaire := _txt(montant, 20, Charte.MORAL, 800)
				if montant != "—": c.tooltip_text = montant + " " + G.salary_period()
				c.add_child(salaire)
			"contrat":
				var f2 := _fourchette(job.get("contractMin"), job.get("contractMax"), "ans")
				c.add_child(_txt(f2 if not f2.is_empty() else "—", 20, Charte.CONFIANCE, 800))
			"chance":
				match str(job.get("chance", "")):
					"elevees": _centre(c, _puce("▲ Élevées", Charte.GAIN, "", 17))
					"moyennes": _centre(c, _puce("= Moyennes", Charte.INTENSIF, "", 17))
					"faibles": _centre(c, _puce("▼ Faibles", Charte.PERTE, "", 17))
					_: c.add_child(_txt("—", 20, Charte.IVOIRE_3))
			"match":
				if l.proch.is_empty(): c.add_child(_txt("—", 20, Charte.IVOIRE_3))
				else:
					var adv: Control = _drapeau(app, str(l.proch.adv), 30)
					adv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					var jj := str(l.proch.date).split("-")
					var jour := C.label(("%s/%s" % [jj[2], jj[1]] if jj.size() == 3 else "—") + (" · " + str(l.proch.heure) if not str(l.proch.heure).is_empty() else ""), 19, Charte.IVOIRE, true, 700)
					jour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					c.add_child(jour)
					adv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					c.add_child(adv)
					c.add_child(_txt(str(_iv().team_by_id(app.model, str(l.proch.adv)).get("name", l.proch.adv)), 19, Charte.IVOIRE, 700))
			"":
				var candidature := str(job.get("candidature", ""))
				if statut == "en_place" and candidature.is_empty(): c.add_child(_txt("—", 20, Charte.IVOIRE_3))
				elif statut != "offre" and CANDIDATURE_TEXTE.has(candidature):
					var etat := _puce(CANDIDATURE_TEXTE[candidature], _couleur_candidature(candidature), CANDIDATURE_ICONE[candidature], 16)
					etat.name = "OffreCandidature_" + nation.validate_node_name()
					etat.tooltip_text = CANDIDATURE_TEXTE[candidature]
					_centre(c, etat)
				elif statut in ["vacant", "interim"]:
					var postuler := _pilule("Postuler", Charte.IVOIRE, _postuler.bind(app, nation), "OffrePays_" + nation.validate_node_name(), "mail", 18)
					postuler.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
					postuler.accessibility_name = "Postuler · " + str(l.nom)
					postuler.tooltip_text = postuler.accessibility_name
					_centre(c, postuler)
				else:
					var libelle: String = STATUT_ACTION.get(statut, "Prendre le poste")
					var b := _pilule(libelle, Charte.IVOIRE, _fenetre_offre.bind(app, job, role, comp, couleur_comp), "OffrePays_" + nation.validate_node_name(), "arrow", 18)
					b.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
					b.accessibility_name = "Poste de sélectionneur · " + str(l.nom)
					b.tooltip_text = b.accessibility_name
					_centre(c, b)
	return ligne

static func _fenetre_offre(app: Control, job: Dictionary, role: String, comp: Dictionary, couleur: Color) -> void:
	var nation := str(job.nation)
	fenetre(app, str(job.get("name", nation)), nation, couleur, func(col: VBoxContainer):
		var tuiles := C.h(10)
		col.add_child(tuiles)
		if not comp.is_empty():
			var t1 := _tuile(_date(comp.get("from", "")), "Prochain rendez-vous", couleur, "calendar")
			C.fill(t1)
			tuiles.add_child(t1)
			var t2 := _tuile(str(comp.get("nom", "")), "Compétition", couleur, "trophy")
			C.fill(t2)
			tuiles.add_child(t2)
		var fiche := _tuile("Fiche", "La sélection", Charte.IVOIRE, "globe", _ouvrir_nation.bind(app, nation), "OffreFenetreFiche")
		C.fill(fiche)
		tuiles.add_child(fiche)
		var choix := C.h(10)
		col.add_child(choix)
		_boutons_offre(app, choix, job, role, 22))

# ---------------------------------------------------------------- Disponibilités

const CHANCES := {"probable": "▲ Probable", "possible": "Possible", "peu_probable": "Peu probable"}

## Durée d'absence calculée depuis les dates.
static func _duree(de: Variant, jusqua: Variant) -> int:
	var a := str(de)
	var b := str(jusqua)
	if a.length() < 10 or b.length() < 10: return -1
	return int(_jours(b.substr(0, 10)) - _jours(a.substr(0, 10))) + 1

static func _duree_texte(jours: int) -> String:
	if jours < 0: return "—"
	if jours < 14: return "%d j" % jours
	return "%d sem." % roundi(jours / 7.0)

## Rôle au club depuis la feuille de match de l'effectif (même règle que l'Effectif).
static func _role_club(app: Control, id: String) -> String:
	for p: Variant in app.model.get("squad", []):
		if not (p is Dictionary) or str(p.get("id", "")) != id: continue
		var numero: Variant = p.get("shirtNumber")
		var statut := str(p.get("status", ""))
		if statut in ["Titulaire", "Remplaçant"]: return statut
		if numero is int or numero is float: return "Titulaire" if int(numero) <= 15 else "Remplaçant"
		return "Hors groupe"
	return ""

static func _ouvrir_joueur(app: Control, id: String) -> void:
	app.selected_player = id
	app._navigate("Effectif")

static func _lignes_dispo(app: Control, state: Dictionary) -> Array:
	var lignes: Array = []
	var international: Dictionary = app.model.get("international", {})
	var ajouter := func(p: Dictionary, genre: String):
		var comp_id := str(p.get("competitionId", p.get("competition", "")))
		var comp_nom := str(p.get("competitionName", p.get("competition", comp_id)))
		var jours := _duree(p.get("from"), p.get("through"))
		var semaines: Variant = p.get("absenceWeeks")
		var abs_txt := _duree_texte(jours)
		if semaines is Array and semaines.size() == 2:
			abs_txt = ("%d sem." % int(semaines[0])) if int(semaines[0]) == int(semaines[1]) else ("%d-%d sem." % [int(semaines[0]), int(semaines[1])])
			jours = int(semaines[0]) * 7
		var retour := str(p.get("returnDate", p.get("returnFrom", "")))
		var retour_txt := _date(retour) if retour.length() >= 10 else "—"
		if p.has("returnFrom") and p.has("returnThrough") and str(p.returnFrom) != str(p.returnThrough): retour_txt = _plage(str(p.returnFrom), str(p.returnThrough))
		var id := str(p.get("id", p.get("playerId", "")))
		var nation := str(p.get("nation", ""))
		var nom_nation := str(p.get("nationName", ""))
		if nom_nation.is_empty(): nom_nation = str(_iv().team_by_id(app.model, nation).get("name", nation))
		var chance := str(p.get("chance", ""))
		var role := _role_club(app, id)
		lignes.append({"genre": genre, "id": id, "nom": str(p.get("name", "")), "pos": str(p.get("pos", "")), "nation": nation, "nom_nation": nom_nation,
			"comp_id": comp_id, "comp_nom": comp_nom, "cle": _cle_comp(comp_id), "abs": abs_txt, "retour": retour_txt, "chance": chance, "role": role,
			"du": str(p.get("from", "")) if p.get("from") is String else "", "au": str(p.get("through", "")) if p.get("through") is String else "",
			"s_nom": str(p.get("name", "")), "s_sel": nom_nation, "s_comp": comp_nom, "s_abs": jours, "s_retour": retour if retour.length() >= 10 else "9999", "s_role": role, "s_chance": ["probable", "possible", "peu_probable"].find(chance)})
	# Seuls les joueurs réellement partis à la date du jour (début ≤ aujourd'hui < returnDate) sont listés.
	var aujourdhui := str(state.get("date", ""))
	for p: Dictionary in state.get("players", []):
		if not Groupes.est_absent(p, aujourdhui): continue
		ajouter.call(p, "convoque")
	var pressentis: Variant = international.get("pressentis")
	if pressentis is Array:
		for p: Variant in pressentis:
			if p is Dictionary: ajouter.call(p, "pressenti")
	for p: Dictionary in state.get("returned", []): ajouter.call(p, "revenu")
	return lignes

static func _ligne_joueur(app: Control, l: Dictionary, ratios: Array, colonnes: Array) -> Control:
	var duo := _ligne(ratios)
	var ligne: Control = duo[0]
	var cellules: Array = duo[1]
	ligne.name = "InternationalAbsence_" + str(l.id).replace(":", "_")
	var couleur_comp := _couleur_comp(str(l.comp_id), str(l.comp_nom))
	var i := 0
	for col: Dictionary in colonnes:
		var c: HBoxContainer = cellules[i]
		i += 1
		match str(col.t):
			"JOUEUR":
				var connu: Dictionary = {}
				for p: Variant in app.model.get("squad", []):
					if p is Dictionary and str(p.get("id", "")) == str(l.id): connu = p
				var visage := G.portrait(posmod(str(l.id).hash(), 32), C.px(44), connu)
				visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
				visage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				c.add_child(visage)
				var v := C.v(0)
				v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				c.add_child(v)
				var nom := Button.new()
				nom.name = "InternationalAbsencePlayer_" + str(l.id).replace(":", "_")
				nom.text = str(l.nom)
				nom.flat = true
				nom.alignment = HORIZONTAL_ALIGNMENT_LEFT
				nom.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				nom.custom_minimum_size.y = maxi(25, C.px(C.reach(30)))
				nom.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				nom.add_theme_font_override("font", C.EXTRA_BOLD)
				nom.add_theme_font_size_override("font_size", maxi(13, C.px(24)))
				for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: nom.add_theme_color_override(etat, Charte.IVOIRE)
				for st in ["normal", "hover", "pressed"]: nom.add_theme_stylebox_override(st, StyleBoxEmpty.new())
				nom.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 2))
				nom.accessibility_name = "Voir la fiche · " + str(l.nom)
				nom.set_meta("entity_kind", "player")
				nom.set_meta("entity_id", str(l.id))
				nom.pressed.connect(_ouvrir_joueur.bind(app, str(l.id)))
				v.add_child(nom)
				v.add_child(C.label(str(l.pos), 16, Charte.IVOIRE_2, true, 700))
				CarteSurvol.lier_info(app, nom, str(l.id), "squad")
			"SÉLECTION": c.add_child(_nom_nation(app, str(l.nation), str(l.nom_nation), "DispoSelection_%s_%s" % [str(l.nation).validate_node_name(), str(l.id).validate_node_name()], 22))
			"COMPÉTITION":
				if str(l.comp_nom).is_empty(): c.add_child(_txt("—", 20, Charte.IVOIRE_3))
				else: _centre(c, _puce(str(l.comp_nom), couleur_comp, "trophy", 17))
			"CONVOCATION":
				match str(l.genre):
					"convoque": _centre(c, _puce("Confirmé", Charte.REPOS, "check", 17))
					"pressenti":
						var coul := Charte.CONDITION if l.chance == "probable" else (Charte.INTENSIF if l.chance == "possible" else Charte.IVOIRE_2)
						_centre(c, _puce(CHANCES.get(l.chance, "—"), coul, "" if l.chance == "probable" else ("hourglass" if l.chance == "possible" else "lock"), 17))
					_: c.add_child(_txt("—", 20, Charte.IVOIRE_3))
			"ABSENCE": c.add_child(_txt(("absent " + str(l.abs)) if str(l.abs) != "—" else "—", 20, Charte.IVOIRE, 800))
			"RETOUR":
				if str(l.retour) == "—": c.add_child(_txt("—", 20, Charte.IVOIRE_3))
				elif l.genre == "revenu": _centre(c, _puce("De retour · " + str(l.retour), Charte.CONDITION, "check", 17))
				else: _centre(c, _puce("Retour " + str(l.retour), Charte.INTENSIF, "clock", 17))
			"RÔLE AU CLUB":
				if str(l.role).is_empty(): c.add_child(_txt("—", 20, Charte.IVOIRE_3))
				else: _centre(c, _puce(str(l.role), Charte.ROLE_TITULAIRE if l.role == "Titulaire" else (Charte.ROLE_ROTATION if l.role == "Remplaçant" else Charte.IVOIRE_2), "", 17))
	return ligne

static func _postes(app: Control, view: Control, state: Dictionary) -> void:
	if int(state.get("absentCount", 0)) <= 0: return
	var postes := HFlowContainer.new()
	postes.name = "InternationalPositionCoverage"
	postes.add_theme_constant_override("h_separation", C.px(8))
	postes.add_theme_constant_override("v_separation", C.px(8))
	view.add_child(postes)
	for position: Dictionary in state.get("positions", []):
		var couleur := Charte.PERTE if int(position.available) == 0 else Charte.CONDITION
		postes.add_child(_pilule("%s  %d / %d" % [position.position, position.available, position.total], couleur, func(): app._navigate("Composition"), "DispoPoste_" + str(position.position).validate_node_name(), "people", 19))
	var compo := _pilule("Composition", Charte.MORAL, func(): app._navigate("Composition"), "InternationalAvailabilityLineup", "tactic", 21)
	postes.add_child(compo)

## Petite fenêtre « +N fenêtres » (frise de la vue d'ensemble et des Disponibilités) : une ligne par fenêtre = pastille de
## la compétition, dates, drapeaux des nations concernées. lignes : [{libelle, couleur, from, through, nations[{id,name}], nom}].
static func fenetre_lignes(app: Control, titre: String, prefixe: String, lignes: Array) -> Control:
	var vue := app.get_viewport_rect().size
	var largeur := clampf(vue.x * .45, float(C.px(560)), minf(vue.x * .8, float(C.px(1100))))
	var haut_max := vue.y * .6
	var calque := fenetre(app, titre, "", Charte.DORE, func(col: VBoxContainer):
		var defile := ScrollContainer.new()
		defile.name = "SelectionsFenetreLignesDefilement"
		defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		# Hauteur estimée d'après la largeur (drapeaux par rangée), corrigée sur la mesure réelle dès la mise en page :
		# jamais moins d'une ligne complète (pastille, dates, drapeaux), jamais rognée.
		var haut_entete := float(maxi(C.px(44), 30))
		var par_rangee := maxi(1, int((largeur - C.px(80)) / float(maxi(C.px(46), 30) + C.px(6))))
		var estimee := 0.0
		var une_ligne := 0.0
		for l: Dictionary in lignes:
			var rangees := ceili(float((l.get("nations", []) as Array).size()) / float(par_rangee))
			var h := haut_entete + C.px(6) + rangees * (maxi(24, C.px(32)) + C.px(6))
			if une_ligne == 0.0: une_ligne = h
			estimee += h + C.px(14)
		defile.custom_minimum_size.y = clampf(estimee, une_ligne, haut_max)
		col.add_child(defile)
		var liste := C.v(14)
		C.fill(liste)
		defile.add_child(liste)
		for l: Dictionary in lignes:
			var bloc := C.v(6)
			bloc.name = prefixe + str(l.nom).validate_node_name() + str(l["from"]).validate_node_name()
			liste.add_child(bloc)
			var entete := C.h(12)
			bloc.add_child(entete)
			var vers_editions := func():
				_fermer_fenetre(app)
				app.management_ui.international_section = "editions"
				app._render(false)
			var comp := _pilule(str(l.libelle), l.couleur, vers_editions, "SelectionsFenetreLigneCompetition", "", 18)
			comp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			entete.add_child(comp)
			var dates := C.label("%s → %s" % [_date(str(l["from"])), _date(str(l.through))], 19, Charte.IVOIRE, true, 700)
			dates.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			entete.add_child(dates)
			var flux := HFlowContainer.new()
			flux.name = "SelectionsFenetreLigneDrapeaux"
			flux.add_theme_constant_override("h_separation", C.px(6))
			flux.add_theme_constant_override("v_separation", C.px(6))
			C.fill(flux)
			bloc.add_child(flux)
			for n: Variant in l.get("nations", []):
				if n is Dictionary: flux.add_child(_drapeau_bouton(app, str(n.get("id", "")), str(n.get("name", ""))))
		(func():
			await app.get_tree().process_frame
			await app.get_tree().process_frame
			if not is_instance_valid(defile) or not is_instance_valid(liste): return
			defile.custom_minimum_size.y = clampf(liste.get_combined_minimum_size().y + C.px(4), une_ligne, haut_max)).call())
	var cadre := calque.find_child("SelectionsPetiteFenetreCadre", true, false) as Control
	if cadre != null: cadre.custom_minimum_size.x = largeur
	return calque

## Drapeau cliquable seul (fiche de la sélection), cible d'au moins 24 px.
static func _drapeau_bouton(app: Control, nation_id: String, nom: String) -> Button:
	var b := Button.new()
	b.name = "OpenNation_" + nation_id.validate_node_name()
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var cadre := _boite(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 4)
	var survol: StyleBoxFlat = cadre.duplicate()
	survol.bg_color = Charte.SELECTION
	b.add_theme_stylebox_override("normal", cadre)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", survol)
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE))
	var code := str(_iv().team_by_id(app.model, nation_id).get("flagCode", "")).to_lower()
	var chemin := "res://art/flags/%s.svg" % code
	if not code.is_empty() and ResourceLoader.exists(chemin):
		b.icon = load(chemin)
		b.add_theme_constant_override("icon_max_width", C.px(34))
	else:
		b.text = nation_id
		b.add_theme_font_override("font", C.BOLD)
	b.custom_minimum_size = Vector2(maxi(C.px(46), 30), maxi(24, C.px(32)))
	b.accessibility_name = "Consulter la sélection · " + nom
	b.tooltip_text = nom
	b.set_meta("entity_kind", "nation")
	b.set_meta("entity_id", nation_id)
	b.pressed.connect(_ouvrir_nation.bind(app, nation_id))
	return b

static func _fenetre_window(app: Control, w: Dictionary, couleur: Color) -> void:
	fenetre(app, str(w.competitionName), "", couleur, func(col: VBoxContainer):
		var tuiles := C.h(10)
		col.add_child(tuiles)
		for t: Control in [_tuile(_date(w.from), "Début", couleur, "calendar"), _tuile(_date(w.through), "Fin", couleur, "calendar"), _tuile(str(w.nations.size()), "Sélections", couleur, "flag")]:
			C.fill(t)
			tuiles.add_child(t)
		var flux := HFlowContainer.new()
		flux.add_theme_constant_override("h_separation", C.px(8))
		flux.add_theme_constant_override("v_separation", C.px(8))
		col.add_child(flux)
		for n: Dictionary in w.nations: flux.add_child(puce_nation(app, str(n.id), str(n.name), 34))
		col.add_child(_pastille("Convocations à venir", Charte.INTENSIF, "clock")))

## Filtre « une sélection » des Disponibilités (arrivée depuis sa fiche) ; vide = retire ce filtre.
static func filtrer_nation(app: Control, nation_id: String) -> void:
	var etat := _etat(app, "dispo")
	if not nation_id.is_empty(): etat.filtre = "na:" + nation_id
	elif str(etat.filtre).begins_with("na:"): etat.filtre = "tous"

static func filtre_nation_actif(app: Control) -> bool:
	return str(_etat(app, "dispo").filtre).begins_with("na:")

## Disponibilités : tuiles de chiffres, frise des 90 jours, puis liste à lignes (convoqués, pressentis, revenus).
static func disponibilites(app: Control) -> Control:
	var view := C.v(C.px(8))
	view.name = "Disponibilités"
	C.fill(view, true)
	var state: Dictionary = load("res://ui/international_availability.gd").data(app.model)
	if state.is_empty(): return view
	var etat := _etat(app, "dispo")
	var windows: Array = state.get("windows", [])
	var count := int(state.get("absentCount", 0))
	var tuiles := C.h(10)
	view.add_child(tuiles)
	var ouvrir_convocations := func():
		app.management_ui.international_section = "callups"
		app._render(false)
	# Même compte que la carte de la vue d'ensemble : joueurs uniques convoqués (la tournée d'été a son propre bandeau).
	var convoques: int = Groupes.compte(app.model.get("international", {}))
	var retour_attendu: String = Groupes.prochain_retour(app.model.get("international", {}))
	if retour_attendu.is_empty(): retour_attendu = str(state.get("nextReturn", ""))
	tuiles.add_child(_tuile_bouton(str(convoques), "Convoqués", Charte.INTENSIF if convoques > 0 else Charte.CONDITION, ouvrir_convocations, "DispoTuileConvoques"))
	if not windows.is_empty():
		var w0: Dictionary = windows[0]
		tuiles.add_child(_tuile_bouton(_date(w0.from), "Prochaine fenêtre", _couleur_comp(str(w0.competitionId), str(w0.competitionName)), _fenetre_window.bind(app, w0, _couleur_comp(str(w0.competitionId), str(w0.competitionName))), "DispoTuileFenetre"))
	tuiles.add_child(_tuile_bouton(_date(retour_attendu) if convoques > 0 and not retour_attendu.is_empty() else "—", "Retour attendu", Charte.CONDITION, func(): app._navigate("Calendrier"), "DispoTuileRetour"))
	view.add_child(_frise(app, state))
	if not state.get("clubManaged", false): return marquer(view)
	var toutes := _lignes_dispo(app, state)
	var a_pressentis := toutes.any(func(l): return l.genre == "pressenti")
	# Filtres : tous, compétitions, pressentis, revenus.
	var comps := {}
	for l: Dictionary in toutes:
		if str(l.comp_id).is_empty(): continue
		if not comps.has(l.cle): comps[l.cle] = {"nom": l.comp_nom, "id": l.comp_id, "n": 0}
		comps[l.cle].n += 1
	var nb_revenus: int = toutes.filter(func(l): return l.genre == "revenu").size()
	var nb_pressentis: int = toutes.filter(func(l): return l.genre == "pressenti").size()
	# Aucun joueur de la sélection demandée : la liste entière plutôt qu'une page vide.
	var siens: Array = toutes.filter(func(l): return str(etat.filtre) == "na:" + str(l.nation))
	if str(etat.filtre).begins_with("na:") and siens.is_empty(): etat.filtre = "tous"
	var pastilles: Array = [_filtre_pastille(app, etat, "dispo", "tous", "Tous", toutes.size(), Charte.IVOIRE)]
	for cle: String in comps: pastilles.append(_filtre_pastille(app, etat, "dispo", "co:" + cle, str(comps[cle].nom), int(comps[cle].n), _couleur_comp(str(comps[cle].id), str(comps[cle].nom)), "trophy"))
	if nb_pressentis > 0: pastilles.append(_filtre_pastille(app, etat, "dispo", "pressentis", "Pressentis", nb_pressentis, Charte.INTENSIF, "hourglass"))
	if nb_revenus > 0: pastilles.append(_filtre_pastille(app, etat, "dispo", "revenus", "Revenus", nb_revenus, Charte.CONDITION, "check"))
	var filtre := str(etat.filtre)
	if not siens.is_empty(): pastilles.insert(1, _filtre_pastille(app, etat, "dispo", filtre, str(siens[0].nom_nation), siens.size(), Charte.REPOS, "flag"))
	var visibles := toutes.filter(func(l): return filtre == "tous" or (filtre.begins_with("na:") and filtre == "na:" + str(l.nation)) or (filtre.begins_with("co:") and l.cle == filtre.substr(3)) or (filtre == "pressentis" and l.genre == "pressenti") or (filtre == "revenus" and l.genre == "revenu"))
	# Format B (05/12/2026) : la sélection est dans le bandeau du groupe, plus en colonne.
	var colonnes: Array = [{"t": "JOUEUR", "k": "nom", "r": 3.0}, {"t": "COMPÉTITION", "k": "comp", "r": 2.4}]
	if a_pressentis: colonnes.append({"t": "CONVOCATION", "k": "chance", "r": 1.6})
	colonnes.append_array([{"t": "ABSENCE", "k": "abs", "r": 1.3}, {"t": "RETOUR", "k": "retour", "r": 1.9}, {"t": "RÔLE AU CLUB", "k": "role", "r": 1.5}])
	var ratios: Array = colonnes.map(func(c): return float(c.r))
	var liste := C.v(0)
	liste.name = "SelectionsListe"
	liste.add_child(_barre_filtres(pastilles))
	liste.add_child(_entetes(app, etat, colonnes))
	var corps := C.v(0)
	corps.name = "SelectionsListeLignes"
	C.fill(corps)
	# Groupes par sélection (format B, 05/12/2026) : convoqués d'abord (les plus nombreux en tête), puis pressentis et
	# revenus ; chaque groupe sous un bandeau drapeau, nom, nombre, dates, état.
	var today: String = _iv()._today(app.model)
	if not visibles.any(func(l): return l.genre == "convoque") and filtre == "tous":
		var complet := _pilule("Groupe au complet", Charte.CONDITION, func(): app._navigate("Composition"), "DispoGroupeComplet", "check", 20)
		var marge := MarginContainer.new()
		marge.add_theme_constant_override("margin_left", C.px(12)); marge.add_theme_constant_override("margin_top", C.px(6)); marge.add_theme_constant_override("margin_bottom", C.px(8))
		complet.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		marge.add_child(complet)
		corps.add_child(marge)
	for genre: Array in [["convoque", "DispoNation_", "DispoBandeau_"], ["pressenti", "DispoNationPressentis_", "DispoBandeauPressentis_"], ["revenu", "DispoNationRevenus_", "DispoBandeauRevenus_"]]:
		var par_nation := {}
		for l: Dictionary in visibles:
			if l.genre != genre[0]: continue
			if not par_nation.has(l.nation): par_nation[l.nation] = []
			par_nation[l.nation].append(l)
		var nations: Array = par_nation.keys()
		nations.sort_custom(func(a: String, b: String): return par_nation[a].size() > par_nation[b].size() if par_nation[a].size() != par_nation[b].size() else str(par_nation[a][0].nom_nation) < str(par_nation[b][0].nom_nation))
		for nid: String in nations:
			var rangs: Array = par_nation[nid]
			_trier(rangs, etat)
			var du := ""
			var au := ""
			var en_tournee := true
			for l: Dictionary in rangs:
				if not str(l.du).is_empty() and (du.is_empty() or str(l.du) < du): du = str(l.du)
				if str(l.au) > au: au = str(l.au)
				if str(l.comp_id) != "tournee-ete": en_tournee = false
			var cle_etat: String = genre[0] if genre[0] != "convoque" else ("tournee" if en_tournee else "convoque")
			var e: Array = Groupes.etat_groupe(cle_etat, du, today)
			var bloc := C.v(0)
			bloc.name = str(genre[1]) + nid.validate_node_name()
			corps.add_child(bloc)
			var nom_nation := str(_iv().team_by_id(app.model, nid).get("name", rangs[0].nom_nation))
			bloc.add_child(Groupes.bandeau(app, nid, nom_nation, rangs.size(), du, au, e[0], e[1], e[2], str(genre[2]) + nid.validate_node_name()))
			for l: Dictionary in rangs: bloc.add_child(_ligne_joueur(app, l, ratios, colonnes))
	liste.add_child(_defilant(corps))
	view.add_child(_habiller_liste(liste))
	_postes(app, view, state)
	return marquer(view)

static func _frise(app: Control, state: Dictionary) -> Control:
	var carte := PanelContainer.new()
	carte.name = "DispoFrise"
	carte.add_theme_stylebox_override("panel", _boite(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_CARTE, 14))
	var windows: Array = state.get("windows", [])
	var debut := str(state.get("date", ""))
	var fin := str(state.get("horizonDate", ""))
	var j0 := _jours(debut)
	var j1 := maxf(j0 + 1.0, _jours(fin))
	var toile := Control.new()
	toile.name = "DispoFriseToile"
	var hmin := maxi(25, C.px(C.reach(30)))
	var haut_axe := maxi(C.px(40), 28)
	var gauche := C.px(340)
	# Hauteur plafonnée (page fixe) : au-delà du budget, lignes fines sans drapeaux, et les dernières fenêtres passent derrière « +N ».
	var budget := app.get_viewport_rect().size.y * .27
	var rangee := maxi(C.px(80), 2 * hmin + C.px(22))
	var compact := haut_axe + rangee * windows.size() > budget
	var visibles := windows.size()
	if compact:
		rangee = maxi(hmin + C.px(6), C.font_px(17) + C.font_px(15) + 8)
		visibles = mini(windows.size(), clampi(int((budget - haut_axe) / rangee), 1, 99))
	toile.custom_minimum_size.y = haut_axe + rangee * maxi(1, visibles)
	var contenu_frise := C.v(C.px(4))
	carte.add_child(contenu_frise)
	contenu_frise.add_child(toile)
	var lignes: Array = []
	for i in visibles:
		var w: Dictionary = windows[i]
		var couleur := _couleur_comp(str(w.competitionId), str(w.competitionName))
		var id := (str(w.competitionId) + str(w.from)).validate_node_name()
		# Colonne de gauche : compétition et dates, cliquable (petite fenêtre).
		var titre := Control.new()
		titre.name = "DispoFriseTitre_" + id
		toile.add_child(titre)
		var contenu := C.v(0)
		contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		titre.add_child(contenu)
		contenu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var l1 := C.h(6)
		contenu.add_child(l1)
		l1.add_child(C.icon("trophy", 17 if compact else 20, couleur))
		l1.add_child(C.label(str(w.competitionName), 17 if compact else 20, couleur.lerp(Charte.IVOIRE, .2), true, 800))
		contenu.add_child(C.label("%s → %s" % [_date(w.from), _date(w.through)], 15 if compact else 18, Charte.IVOIRE_2, true, 700))
		_cliquable(titre, _fenetre_window.bind(app, w, couleur), titre.name + "Lien", str(w.competitionName))
		# Bande datée sur la frise.
		var bande := PanelContainer.new()
		bande.name = "DispoBande_" + id
		bande.add_theme_stylebox_override("panel", _boite(couleur, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
		bande.tooltip_text = "%s · %s → %s" % [w.competitionName, _date(w.from), _date(w.through)]
		toile.add_child(bande)
		_cliquable(bande, _fenetre_window.bind(app, w, couleur), bande.name + "Lien", str(w.competitionName))
		# Drapeaux des nations engagées sous la bande.
		var drapeaux := C.h(4)
		drapeaux.name = "DispoBande_" + id + "Drapeaux"
		toile.add_child(drapeaux)
		for k in mini(0 if compact else 7, w.nations.size()):
			var n: Dictionary = w.nations[k]
			var d := Button.new()
			d.name = "DispoDrapeau_" + str(n.id).validate_node_name()
			d.flat = true
			d.custom_minimum_size = Vector2(maxi(25, C.px(42)), hmin)
			d.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			d.tooltip_text = str(n.name)
			d.accessibility_name = "Consulter la sélection · " + str(n.name)
			var image := _drapeau(app, str(n.id), 40)
			image.mouse_filter = Control.MOUSE_FILTER_IGNORE
			d.add_child(image)
			image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			d.pressed.connect(_ouvrir_nation.bind(app, str(n.id)))
			drapeaux.add_child(d)
		if w.nations.size() > 7 and not compact:
			drapeaux.add_child(_pilule("+%d" % (w.nations.size() - 7), couleur, _fenetre_window.bind(app, w, couleur), "DispoBande_" + id + "Plus", "", 16))
		lignes.append({"w": w, "titre": titre, "bande": bande, "drapeaux": drapeaux})
	var placer := func():
		var zone := toile.size.x - gauche
		for i in lignes.size():
			var e: Dictionary = lignes[i]
			var y := haut_axe + i * rangee
			e.titre.position = Vector2(0, y + (2 if compact else C.px(10)))
			e.titre.size = Vector2(gauche - C.px(16), rangee - (4 if compact else C.px(20)))
			var y_bande: float = y + ((rangee - hmin) * .5 if compact else C.px(12))
			var a := clampf((_jours(str(e.w.from)) - j0) / (j1 - j0), 0, 1) * zone
			var b := clampf((_jours(str(e.w.through)) - j0 + 1) / (j1 - j0), 0, 1) * zone
			e.bande.position = Vector2(gauche + a, y_bande)
			e.bande.size = Vector2(maxf(b - a, hmin), hmin)
			var largeur_d: float = e.drapeaux.get_combined_minimum_size().x
			e.drapeaux.visible = not compact
			e.drapeaux.position = Vector2(gauche + clampf(a, 0, maxf(0, zone - largeur_d)), y_bande + hmin + C.px(6))
			e.drapeaux.size = Vector2(largeur_d, hmin)
		toile.queue_redraw()
	toile.resized.connect(placer)
	toile.draw.connect(func():
		var zone := toile.size.x - gauche
		var police: Font = C.BOLD
		var taille := maxi(12, C.px(19))
		var y_axe := haut_axe - C.px(8)
		toile.draw_line(Vector2(gauche, y_axe), Vector2(toile.size.x, y_axe), Charte.IVOIRE_3, maxf(1, C.px(2)))
		for i in lignes.size() - 1:
			var y := haut_axe + (i + 1) * rangee - C.px(2)
			toile.draw_line(Vector2(0, y), Vector2(toile.size.x, y), Charte.FILET, 1.0)
		var fin_txt := _date(fin).to_upper()
		var lf := police.get_string_size(fin_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		var d := Time.get_datetime_dict_from_unix_time(int(j0 * 86400))
		var annee := int(d.year)
		var mois := int(d.month) + 1
		if mois > 12:
			mois = 1
			annee += 1
		while true:
			var jj := _jours("%04d-%02d-01" % [annee, mois])
			if jj > j1: break
			var x := gauche + (jj - j0) / (j1 - j0) * zone
			toile.draw_line(Vector2(x, y_axe - C.px(10)), Vector2(x, toile.size.y), Color(Charte.IVOIRE_3, .3), 1.0)
			var libelle: String = MOIS[mois - 1].to_upper()
			if x + C.px(6) + police.get_string_size(libelle, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x < toile.size.x - lf - C.px(12):
				toile.draw_string(police, Vector2(x + C.px(6), y_axe - C.px(8)), libelle, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Charte.IVOIRE_2)
			mois += 1
			if mois > 12:
				mois = 1
				annee += 1
		toile.draw_circle(Vector2(gauche, y_axe), C.px(7), Charte.CONDITION)
		toile.draw_string(police, Vector2(0, y_axe + C.px(6)), "AUJOURD’HUI · " + _date(debut).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Charte.CONDITION)
		toile.draw_string(police, Vector2(toile.size.x - lf, y_axe - C.px(8)), fin_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Charte.IVOIRE_2))
	if windows.is_empty():
		# Sous la date du jour (jamais par-dessus « AUJOURD'HUI · … », vu à 1280×720 le 05/12/2026).
		var aucune := _pastille("Aucune fenêtre", Charte.CONDITION, "check")
		aucune.position = Vector2(0, haut_axe + C.px(10))
		toile.add_child(aucune)
	if visibles < windows.size():
		var suite: Dictionary = windows[visibles]
		var c_suite := _couleur_comp(str(suite.competitionId), str(suite.competitionName))
		var restantes: Array = []
		for k in range(visibles, windows.size()):
			var wk: Dictionary = windows[k]
			restantes.append({"libelle": str(wk.competitionName), "couleur": _couleur_comp(str(wk.competitionId), str(wk.competitionName)), "from": str(wk["from"]), "through": str(wk.through), "nations": wk.get("nations", []), "nom": str(wk.competitionId)})
		var plus := _pilule(("+%d fenêtre" if windows.size() - visibles == 1 else "+%d fenêtres") % (windows.size() - visibles),c_suite, fenetre_lignes.bind(app, "FENÊTRES À VENIR", "DispoFriseFenetreLigne_", restantes), "DispoFrisePlus", "calendar", 16)
		plus.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		contenu_frise.add_child(plus)
	return carte
