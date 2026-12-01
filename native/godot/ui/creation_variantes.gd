extends RefCounted
## TEMPORAIRE : options de la création de carrière à comparer en captures (01/12/2026), sans en choisir une.
##   CD_OPTION_CREATION=A|C (étape 1 « Club ») :
##     A : liste à lignes riches façon Effectif (en-têtes triables, filtres en pastilles) + panneau du club choisi à gauche ;
##     C : liste à lignes pleine largeur + petite fenêtre anthracite du club au clic (« Continuer » dans la fenêtre).
##   CD_OPTION_CREATION2=A|C (étape 2 « Options de carrière ») :
##     A : trois colonnes, chaque bloc en liste à lignes (frise = lignes datées, vestiaire = lignes de visages) ;
##     C : page unique dense sans Gabi ni président (bandeau du club en tuiles chiffrées, puis trois listes).
## Sans variable : écrans d'origine. Une fois l'option choisie par Léo, ce sélecteur disparaît.
## Aucune donnée inventée : catalogue de création et aperçu moteur `club_preview` seulement (absent = rien ou « — »).

const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const SelVue = preload("res://ui/selections_vue.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Kit = preload("res://ui/creation_options/kit.gd")
const Defis = preload("res://ui/creation_options/defis.gd")
const Faces = preload("res://ui/creation_options/squad_faces.gd")
const Rivals = preload("res://ui/creation_options/rivals.gd")
const Appointments = preload("res://ui/creation_options/appointments.gd")
const Leagues = preload("res://ui/creation_options/leagues.gd")
const Gabi = preload("res://ui/creation_options/gabi_note.gd")
const President = preload("res://ui/creation_options/president_word.gd")
const Timeline = preload("res://ui/creation_options/season_timeline.gd")
const LeagueDetail = preload("res://ui/league_detail_view.gd")
const Notation = preload("res://ui/notation_staff.gd")

const TRI := "creation_tri"
const TRI_INVERSE := "creation_tri_inverse"
const FILTRES := "creation_filtres_etat"
const FENETRE := "creation_fenetre_club"
const CALQUE := "CreationFenetreClub"
const STARTS := ["premiers-clubs", "club", "veille"]
## Colonnes de la liste des clubs : titre, clé de tri (vide = non triable), poids.
const COLS := [["#", "", .5], ["CLUB", "nom", 4.4], ["NIVEAU", "niveau", 2.6], ["TRÉSORERIE", "tresorerie", 1.5], ["JOUEURS", "joueurs", 1.2], ["CONSEIL", "conseil", 2.1], ["SAISON PASSÉE", "saison", 1.7]]
## Attente du conseil : une couleur franche par palier d'exigence (toujours doublée du mot).
const COULEURS_CONSEIL := {"Jouer le titre": Charte.PERTE, "Viser la montée": Charte.CONFIANCE, "Top 4": Charte.CONFIANCE, "Phases finales": Charte.MORAL, "Top 6": Charte.MORAL, "Top 8": Charte.REPOS, "Maintien": Charte.REPOS}
## Paliers écrits du niveau (amateur, pro, haut niveau, élite) : couleur du barème des attributs.
const COULEURS_PALIER := [Charte.ATTRIBUT_40, Charte.ATTRIBUT_55, Charte.ATTRIBUT_75, Charte.ATTRIBUT_85]

static func option1() -> String:
	var o := OS.get_environment("CD_OPTION_CREATION")
	return o if o in ["A", "C"] else ""

static func option2() -> String:
	var o := OS.get_environment("CD_OPTION_CREATION2")
	return o if o in ["A", "C"] else ""

static func _canvas() -> GDScript: return load("res://ui/immersive08/creation_canvas.gd")
static func _entry() -> GDScript: return load("res://ui/entry_screens.gd")

# ================================================================ petites pièces

static func _t(texte: String, taille: int, couleur: Color = Charte.IVOIRE, poids: int = 700) -> Label:
	var l := Visuel._txt(texte, taille, couleur, poids)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func _centrer(n: Control) -> Control:
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return n

static func _ignorer(n: Node) -> void:
	if n is Control: (n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for e in n.get_children(): _ignorer(e)

static func _caps(texte: String, taille: int = 17, couleur: Color = Charte.IVOIRE_2) -> Label:
	var l := Kit.caps(texte, taille, couleur)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Pastille courte non cliquable (mot + icône), couleur franche.
static func _puce(texte: String, couleur: Color, icone: String = "", taille: int = 18) -> PanelContainer:
	var p := Visuel._puce(texte, couleur, icone, taille)
	_ignorer(p)
	return p

## Pilule de choix (clic direct) : le choix actif porte un contour crème et un fond plus franc (jamais le doré).
static func _choix(texte: String, actif: bool, couleur: Color, action: Callable, id: String, icone: String = "", taille: int = 18) -> Button:
	var b := Visuel._pilule(texte, couleur, action, id, icone, taille)
	b.toggle_mode = true
	b.button_pressed = actif
	if actif:
		var s: StyleBoxFlat = (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate()
		s.bg_color = Charte.PANNEAU_3.lerp(couleur, .45)
		s.border_color = Charte.IVOIRE
		s.set_border_width_all(maxi(1, C.px(2)))
		for st in ["normal", "hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(st, s)
		for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, Charte.IVOIRE)
	return b

## Bloc de la charte : panneau rayon 18, sans bordure, ombre ; titre en capitales ivoire 2. Rend la colonne de contenu
## (meta « tete » : la ligne du titre, pour une mention à droite).
static func _bloc(parent: Node, id: String, titre: String, etendre: bool = false, marge: int = 16) -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.name = id
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(Visuel._boite(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, marge), Charte.RAYON_PANNEAU))
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if etendre: cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(cadre)
	var col := C.v(8)
	cadre.add_child(col)
	if not titre.is_empty():
		var tete := C.h(10)
		col.add_child(tete)
		var t := _caps(titre, 17)
		t.name = id + "Title"
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tete.add_child(C.fill(t))
		col.set_meta("tete", tete)
	return col

static func _tete(col: VBoxContainer) -> HBoxContainer:
	return col.get_meta("tete") if col.has_meta("tete") else null

## Ligne de liste non cliquable (fond rayé et survol de SurvolLigne) : rend la rangée de contenu.
static func _rangee(parent: Node, id: String, hauteur: int, index: int, fond: Color = Color.TRANSPARENT) -> HBoxContainer:
	var ligne := PanelContainer.new()
	ligne.name = id
	var s := Visuel._boite(fond if fond.a > 0 else (Color(Charte.CREME, .045) if index % 2 == 0 else Color.TRANSPARENT), Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	s.content_margin_left = C.px(10); s.content_margin_right = C.px(10)
	s.content_margin_top = C.px(4); s.content_margin_bottom = C.px(4)
	ligne.add_theme_stylebox_override("panel", s)
	ligne.custom_minimum_size.y = maxi(25, C.px(C.reach(hauteur)))
	parent.add_child(ligne)
	var rang := C.h(10)
	ligne.add_child(rang)
	return rang

## Bouton-ligne cliquable (fond, survol, focus de SurvolLigne) : rend [bouton, rangée].
static func _ligne_bouton(parent: Node, id: String, hauteur: int, index: int, action: Callable, choisie: bool = false) -> Array:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(hauteur)))
	SurvolLigne.appliquer(b, choisie, Charte.SELECTION if choisie else (Color(Charte.CREME, .045) if index % 2 == 0 else Color.TRANSPARENT))
	b.pressed.connect(action)
	parent.add_child(b)
	if choisie:
		var repere := ColorRect.new()
		repere.color = Charte.IVOIRE
		repere.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(repere)
		repere.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		repere.offset_right = maxf(3.0, C.px(5))
	var rang := C.h(10)
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rang)
	rang.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rang.offset_left = C.px(12)
	rang.offset_right = -C.px(12)
	return [b, rang]

static func _palier(club: Dictionary) -> Dictionary:
	var roster: Dictionary = club.get("startingRoster", {}) if club.get("startingRoster") is Dictionary else {}
	return Notation.palier_groupe(roster.get("average"))

static func _couleur_palier(p: Dictionary) -> Color:
	if int(p.get("bas", -1)) < 0: return Charte.IVOIRE_3
	return COULEURS_PALIER[clampi(int(p.bas), 0, 3)].lerp(COULEURS_PALIER[clampi(int(p.haut), 0, 3)], .5)

## Niveau : palier écrit (jamais le chiffre) et quatre crans (amateur → élite), en couleur du barème.
static func _niveau_cellule(club: Dictionary, taille: int = 19) -> Control:
	var p := _palier(club)
	var col := C.v(3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(col)
	_centrer(col)
	var crans := Crans.new()
	crans.bas = int(p.get("bas", -1))
	crans.haut = int(p.get("haut", -1))
	crans.couleur = _couleur_palier(p)
	crans.custom_minimum_size = Vector2(C.px(120), maxi(3, C.px(7)))
	crans.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	crans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(crans)
	col.add_child(_t(str(p.texte), taille, _couleur_palier(p).lerp(Charte.IVOIRE, .25), 700))
	return col

class Crans extends Control:
	var bas := -1
	var haut := -1
	var couleur := Color.WHITE
	func _ready() -> void: resized.connect(queue_redraw)
	func _draw() -> void:
		var ecart := maxf(2.0, size.x * .03)
		var w := (size.x - ecart * 3.0) / 4.0
		for i in 4:
			var c := Color(1, 1, 1, .1)
			if haut >= 0 and i <= haut: c = couleur if i <= bas else Color(couleur, .45)
			draw_rect(Rect2(i * (w + ecart), 0, w, size.y), c)

static func _conseil_couleur(goal: String) -> Color:
	return COULEURS_CONSEIL.get(goal, Charte.IVOIRE_2)

static func _rang_couleur(rang: int, total: int) -> Color:
	if rang <= 0 or total <= 0: return Charte.IVOIRE_2
	if rang <= ceili(total / 3.0): return Charte.GAIN
	if rang > total - ceili(total / 3.0): return Charte.PERTE
	return Charte.IVOIRE

static func _saison_puce(club: Dictionary, total: int, taille: int = 18) -> Control:
	var last: Dictionary = _canvas()._saison_passee(club)
	if last.is_empty(): return _t("—", taille, Charte.IVOIRE_3)
	if str(last.court) == "champion": return _puce("Champion", Charte.GAIN, "trophy", taille)
	return _puce(str(last.court), _rang_couleur(int(last.rang), total), "", taille)

static func _tresorerie_rang(clubs: Array, club: Dictionary) -> int:
	if not club.has("cashMillions"): return 0
	return _canvas()._rang(clubs, club, func(c: Dictionary): return float(c.get("cashMillions", 0)))

static func _lien(texte: String, action: Callable, id: String, taille: int = 17) -> Button:
	var b: Button = _canvas()._lien(texte, action, id, taille)
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(34)))
	return b

## Bouton doré de l'écran (le seul aplat doré) : pilule, texte encre.
static func _bouton_or(texte: String, action: Callable, id: String, actif: bool, taille: int = 26) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.disabled = not actif
	b.add_theme_font_override("font", Charte.TITRE_EXTRA)
	b.add_theme_font_size_override("font_size", maxi(15, C.px(taille)))
	for look in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s := Visuel._boite(Charte.OR if look in ["normal", "pressed", "focus"] else (Charte.OR_VIF if look == "hover" else Charte.PANNEAU_3), Color.TRANSPARENT, Charte.RAYON_PILULE, 8)
		s.content_margin_left = C.px(26); s.content_margin_right = C.px(26)
		if look == "focus":
			s.border_color = Charte.IVOIRE
			s.set_border_width_all(2)
		b.add_theme_stylebox_override(look, Charte.ombrer(s, Charte.RAYON_PILULE))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, Charte.ENCRE)
	b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	b.custom_minimum_size.y = maxi(30, C.px(C.reach(62)))
	b.pressed.connect(action)
	return b

# ================================================================ ÉTAPE 1 : choix du club

## Remplace la grille de cartes (et, pour C, le panneau de gauche) dans la rangée principale de l'étape Club.
static func etape1(app: Control, page: Control, row: HBoxContainer, ctx: Dictionary, screen: Vector2i) -> void:
	var option := option1()
	var titre := page.find_child("CreationTitle", true, false) as Label
	if titre != null: titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	_fermer(app, false)
	if option == "A":
		_canvas()._dossier(app, row, ctx, screen)
		# Nom long (« Clermont-Ferrand Volcans XV ») : le bouton ne coupe plus le nom, déjà écrit en grand au-dessus.
		var suite := row.find_child("CreationNext", true, false) as Button
		if suite != null and not (ctx.selected as Dictionary).is_empty() and suite.text.length() > 30: suite.text = "CONTINUER  →"
	var col := C.v(10)
	col.name = "CreationClubListColumn"
	C.fill(col, true)
	row.add_child(col)
	col.add_child(_barre_filtres(app, ctx))
	var entetes := _entetes(app)
	var corps := C.v(0)
	corps.name = "CreationClubList"
	C.fill(corps)
	var tenue := C.v(8)
	C.fill(tenue)
	tenue.add_child(corps)
	var defile := ScrollContainer.new()
	defile.name = "CreationClubsScroll"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	C.fill(defile, true)
	defile.add_child(tenue)
	var liste := C.v(0)
	C.fill(liste, true)
	liste.add_child(entetes)
	liste.add_child(defile)
	col.add_child(Visuel._habiller_liste(liste))
	var selected: Dictionary = ctx.selected
	var clubs: Array = ctx.division_clubs
	var rivaux := {}
	if not selected.is_empty():
		for rival: Variant in Kit.preview(app, int(selected.id)).get("rivals", []):
			if rival is Dictionary: rivaux[int(rival.get("id", -1))] = true
	var etat: Dictionary = _etat_filtres(app)
	var visibles := _ordonner(clubs, str(app.management_ui.get(TRI, "niveau")), bool(app.management_ui.get(TRI_INVERSE, false)))
	match str(etat.filtre):
		"tous": pass
		"rivaux": visibles = visibles.filter(func(c: Dictionary): return rivaux.has(int(c.id)))
		_: visibles = visibles.filter(func(c: Dictionary): return str(c.get("goal", "")).strip_edges() == str(etat.filtre))
	for i in visibles.size(): _ligne_club(app, corps, visibles[i], i, ctx, rivaux.has(int(visibles[i].id)), option)
	var vide := C.h(12)
	vide.name = "CreationSearchEmpty"
	vide.visible = false
	tenue.add_child(vide)
	vide.add_child(_t("0", 24, Charte.IVOIRE_2, 800))
	var effacer := _lien("Effacer la recherche", func():
		app.management_ui.erase(_canvas().RECHERCHE)
		var champ := app.find_child("CreationSearch", true, false) as LineEdit
		if champ != null: champ.text = ""
		_canvas()._filtrer(app), "CreationSearchClear", 17)
	vide.add_child(effacer)
	if not str(app.management_ui.get(_canvas().RECHERCHE, "")).is_empty(): _canvas()._filtrer.call_deferred(app)
	Visuel.marquer(col)
	if option == "C":
		col.tree_exiting.connect(func():
			if is_instance_valid(app) and (app.route != "Création" or str(app.management_ui.get(_entry().CREATION_STEP, "club")) == "carriere"): _fermer(app, true))
		if not selected.is_empty() and int(app.management_ui.get(FENETRE, -1)) == int(selected.id):
			_fenetre_club.call_deferred(app, ctx)

static func _etat_filtres(app: Control) -> Dictionary:
	var etat: Variant = app.management_ui.get(FILTRES)
	if not etat is Dictionary:
		etat = {"filtre": "tous"}
		app.management_ui[FILTRES] = etat
	return etat

static func _ordonner(clubs: Array, cle: String, inverse: bool) -> Array:
	var liste: Array
	match cle:
		"nom":
			liste = clubs.duplicate()
			liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return G.club_name(a).naturalnocasecmp_to(G.club_name(b)) < 0)
		"joueurs":
			liste = clubs.duplicate()
			liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if _canvas()._joueurs(a) != _canvas()._joueurs(b): return _canvas()._joueurs(a) > _canvas()._joueurs(b)
				return G.club_name(a) < G.club_name(b))
		_: liste = _canvas()._trier(clubs, cle)
	if inverse: liste.reverse()
	return liste

## Filtres en pastilles (comme l'Effectif) : tous, chaque attente du conseil présente, rivaux du club choisi.
static func _barre_filtres(app: Control, ctx: Dictionary) -> Control:
	var etat := _etat_filtres(app)
	var clubs: Array = ctx.division_clubs
	var buts := {}
	for c: Dictionary in clubs:
		var g := str(c.get("goal", "")).strip_edges()
		if not g.is_empty(): buts[g] = int(buts.get(g, 0)) + 1
	if str(etat.filtre) not in ["tous", "rivaux"] and not buts.has(str(etat.filtre)): etat.filtre = "tous"
	var pastilles: Array = [Visuel._filtre_pastille(app, etat, "Creation", "tous", "Tous", clubs.size(), Charte.IVOIRE_2, "shield")]
	var ordre: Array = _canvas().AMBITIONS.duplicate()
	for g: String in buts.keys():
		if g not in ordre: ordre.append(g)
	for g: String in ordre:
		if buts.has(g): pastilles.append(Visuel._filtre_pastille(app, etat, "Creation", g, g, int(buts[g]), _conseil_couleur(g), "trophy"))
	var selected: Dictionary = ctx.selected
	if not selected.is_empty():
		var n := 0
		for rival: Variant in Kit.preview(app, int(selected.id)).get("rivals", []):
			if rival is Dictionary and clubs.any(func(c: Dictionary): return int(c.id) == int(rival.get("id", -1))): n += 1
		if n > 0: pastilles.append(Visuel._filtre_pastille(app, etat, "Creation", "rivaux", "Rivaux", n, Charte.CLUB_TEXTE, "flag"))
	var barre := Visuel._barre_filtres(pastilles)
	barre.name = "CreationClubFilters"
	return barre

## En-têtes triables : un clic trie (du plus fort au plus faible), un second clic inverse.
static func _entetes(app: Control) -> Control:
	var bande := PanelContainer.new()
	bande.name = "CreationClubHeaders"
	var s := Visuel._boite(Charte.BANDEAU_ENTETE, Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
	s.content_margin_left = C.px(12); s.content_margin_right = C.px(12)
	s.content_margin_top = C.px(3); s.content_margin_bottom = C.px(3)
	bande.add_theme_stylebox_override("panel", s)
	bande.custom_minimum_size.y = maxi(25, C.px(C.reach(34))) + C.px(6)
	var rang := C.h(10)
	bande.add_child(rang)
	var tri := str(app.management_ui.get(TRI, "niveau"))
	var inverse := bool(app.management_ui.get(TRI_INVERSE, false))
	for col: Array in COLS:
		var cell: HBoxContainer = SelVue._cellule(float(col[2]))
		rang.add_child(cell.get_meta("enveloppe"))
		var cle := str(col[1])
		if cle.is_empty():
			cell.add_child(_t(str(col[0]), 16, Charte.IVOIRE_3))
			continue
		var actif := cle == tri
		var b := Button.new()
		b.name = "CreationSort_" + cle
		b.text = str(col[0]) + ((" ▲" if inverse else " ▼") if actif else "")
		b.flat = true
		b.clip_text = true
		b.toggle_mode = true
		b.button_pressed = actif
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = maxi(25, C.px(C.reach(32)))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", C.BOLD)
		b.add_theme_font_size_override("font_size", maxi(12, C.px(17)))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, Charte.IVOIRE if actif else Charte.IVOIRE_3)
		for st in ["normal", "hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_stylebox_override("focus", SurvolLigne.style_focus())
		b.accessibility_name = "Trier par " + str(col[0]).to_lower()
		b.pressed.connect(func():
			if str(app.management_ui.get(TRI, "niveau")) == cle: app.management_ui[TRI_INVERSE] = not bool(app.management_ui.get(TRI_INVERSE, false))
			else:
				app.management_ui[TRI] = cle
				app.management_ui[TRI_INVERSE] = false
			app._render(false))
		cell.add_child(b)
	return bande

static func _ligne_club(app: Control, corps: VBoxContainer, club: Dictionary, index: int, ctx: Dictionary, rival: bool, option: String) -> void:
	var selected: Dictionary = ctx.selected
	var choisi: bool = not selected.is_empty() and int(club.id) == int(selected.id)
	var clubs: Array = ctx.division_clubs
	var total := clubs.size()
	var id := int(club.id)
	var action := func():
		if option == "C":
			app.management_ui[FENETRE] = id
			if choisi:
				_fenetre_club(app, ctx)
				return
		elif choisi and Input.is_action_pressed("ui_accept"):
			_canvas().suivant(app, ctx)
			return
		_entry()._select_club(app, id, true)
	var paire := _ligne_bouton(corps, "CreationClub" + str(id), 66, index, action, choisi)
	var b: Button = paire[0]
	var rang: HBoxContainer = paire[1]
	b.set_meta("recherche", "%s %s %s %s" % [G.club_name(club), str(club.get("abbr", "")), str(club.get("city", "")), str(club.get("stadium", ""))])
	b.set_meta("club", club)
	b.accessibility_name = G.club_name(club) + (" · club choisi" if choisi else "")
	if option == "A":
		b.gui_input.connect(func(event: InputEvent):
			var souris := event as InputEventMouseButton
			if souris != null and souris.double_click and souris.button_index == MOUSE_BUTTON_LEFT and choisi:
				b.accept_event()
				_canvas().suivant(app, ctx))
	# Ordre
	var c: HBoxContainer = SelVue._cellule(COLS[0][2])
	rang.add_child(c.get_meta("enveloppe"))
	c.add_child(_t(str(index + 1), 19, Charte.IVOIRE_3, 700))
	# Club : écusson, nom (✓ si choisi), ville · stade ; pastille Rival.
	c = SelVue._cellule(COLS[1][2])
	rang.add_child(c.get_meta("enveloppe"))
	var ecusson: Control = _entry()._creation_crest(club, C.px(44), str(ctx.preferred) == "base")
	ecusson.tooltip_text = ""
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(_centrer(ecusson))
	var noms := C.v(0)
	noms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(noms)
	_centrer(noms)
	c.add_child(noms)
	var nom := _t(("✓ " if choisi else "") + G.club_name(club), 23, Charte.IVOIRE, 800)
	nom.name = "CreationClubName"
	noms.add_child(nom)
	var lieu := PackedStringArray()
	for part in [_entry()._territory(club), str(club.get("stadium", ""))]:
		if not str(part).strip_edges().is_empty(): lieu.append(str(part).strip_edges())
	noms.add_child(_t(" · ".join(lieu), 16, Charte.IVOIRE_2, 600))
	if rival:
		var r := _puce("Rival", Charte.CLUB_TEXTE, "flag", 16)
		r.name = "CreationClubRival"
		c.add_child(r)
	# Niveau
	c = SelVue._cellule(COLS[2][2])
	rang.add_child(c.get_meta("enveloppe"))
	c.add_child(_niveau_cellule(club))
	# Trésorerie (couleur selon le tiers de la division)
	c = SelVue._cellule(COLS[3][2])
	rang.add_child(c.get_meta("enveloppe"))
	if club.has("cashMillions"):
		var tr := _t(_canvas()._millions(float(club.cashMillions)), 22, _rang_couleur(_tresorerie_rang(clubs, club), total), 800)
		tr.add_theme_font_override("font", Charte.TITRE_EXTRA)
		c.add_child(tr)
	else: c.add_child(_t("—", 20, Charte.IVOIRE_3))
	# Joueurs
	c = SelVue._cellule(COLS[4][2])
	rang.add_child(c.get_meta("enveloppe"))
	var n: int = _canvas()._joueurs(club)
	c.add_child(_t(str(n) if n > 0 else "—", 22, Charte.IVOIRE, 800))
	# Attente du conseil
	c = SelVue._cellule(COLS[5][2])
	rang.add_child(c.get_meta("enveloppe"))
	var but := str(club.get("goal", "")).strip_edges()
	c.add_child(_puce(but, _conseil_couleur(but), "", 17) if not but.is_empty() else _t("—", 20, Charte.IVOIRE_3))
	# Saison passée
	c = SelVue._cellule(COLS[6][2])
	rang.add_child(c.get_meta("enveloppe"))
	c.add_child(_saison_puce(club, total, 17))

# ---------------------------------------------------------------- C : petite fenêtre du club (anthracite satiné)

static func _fermer(app: Control, oublier: bool) -> void:
	if oublier: app.management_ui.erase(FENETRE)
	var ancien := app.get_node_or_null(CALQUE)
	if ancien != null:
		ancien.remove_from_group(PetiteFenetre.GROUPE)
		app.remove_child(ancien)
		ancien.queue_free()

static func _fenetre_club(app: Control, ctx: Dictionary) -> void:
	if not is_instance_valid(app) or app.route != "Création": return
	_fermer(app, false)
	var club: Dictionary = ctx.selected
	if club.is_empty(): return
	var clubs: Array = ctx.division_clubs
	var total := clubs.size()
	var fermer := func(): _fermer(app, true)
	var calque := Control.new()
	calque.name = CALQUE
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.add_child(calque)
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var voile := ColorRect.new()
	voile.name = "CreationFenetreACote"
	voile.color = Color(0, 0, 0, .45)
	calque.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed: fermer.call())
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cadre := PanelContainer.new()
	cadre.name = "CreationFenetreCadre"
	cadre.custom_minimum_size.x = maxi(C.px(1040), 620)
	var satin = load("res://ui/contextual/match_menu_joueur.gd").style_satin(true)
	satin.set_content_margin_all(C.px(24))
	cadre.add_theme_stylebox_override("panel", satin)
	centre.add_child(cadre)
	var col := C.v(16)
	cadre.add_child(col)
	# En-tête : photo du stade voilée, écusson, nom en Anton, ville · stade, croix.
	var bandeau := Control.new()
	bandeau.name = "CreationFenetreBandeau"
	bandeau.clip_contents = true
	bandeau.custom_minimum_size.y = C.px(170)
	bandeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bandeau)
	var photo := G.club_picture(club, "stadium", false)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var voile_photo := ColorRect.new()
	voile_photo.color = Color(Charte.NUIT, .6)
	voile_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.add_child(voile_photo)
	voile_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tete := C.h(16)
	bandeau.add_child(tete)
	tete.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tete.offset_left = C.px(20); tete.offset_right = -C.px(16); tete.offset_top = C.px(14); tete.offset_bottom = -C.px(14)
	var ecusson: Control = _entry()._creation_crest(club, C.px(96), str(ctx.preferred) == "base")
	ecusson.tooltip_text = ""
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tete.add_child(_centrer(ecusson))
	var noms := C.v(2)
	noms.alignment = BoxContainer.ALIGNMENT_CENTER
	C.fill(noms)
	tete.add_child(noms)
	var nom := C.label(G.club_name(club).to_upper(), 44, Charte.IVOIRE, true, 800)
	nom.name = "CreationFenetreNom"
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.max_lines_visible = 2
	noms.add_child(nom)
	var lieu := PackedStringArray()
	for part in [_entry()._territory(club), str(club.get("stadium", ""))]:
		if not str(part).strip_edges().is_empty(): lieu.append(str(part).strip_edges())
	noms.add_child(_t(" · ".join(lieu), 19, Charte.IVOIRE_2, 600))
	var croix := Visuel._pilule("✕", Charte.IVOIRE_2, fermer, "CreationFenetreFermer", "", 20)
	croix.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tete.add_child(croix)
	# Tuiles chiffrées : niveau (palier), trésorerie (rang), joueurs (avants / arrières).
	var tuiles := C.h(12)
	tuiles.name = "CreationFenetreChiffres"
	col.add_child(tuiles)
	var p := _palier(club)
	var t_niv := Visuel._tuile(str(p.texte), "Niveau · %s sur %d" % [_canvas()._ordinal(_canvas()._rang(clubs, club, _canvas()._niveau)), total], _couleur_palier(p), "star")
	C.fill(t_niv)
	t_niv.size_flags_stretch_ratio = 1.6
	tuiles.add_child(t_niv)
	if club.has("cashMillions"):
		var rg := _tresorerie_rang(clubs, club)
		var t_tr := Visuel._tuile(_canvas()._millions(float(club.cashMillions)), "Trésorerie · %s sur %d" % [_canvas()._ordinal(rg), total], _rang_couleur(rg, total), "")
		C.fill(t_tr)
		tuiles.add_child(t_tr)
	var roster: Dictionary = club.get("startingRoster", {}) if club.get("startingRoster") is Dictionary else {}
	if _canvas()._joueurs(club) > 0:
		var t_j := Visuel._tuile(str(_canvas()._joueurs(club)), "Joueurs · %d av. · %d arr." % [int(roster.get("forwards", 0)), int(roster.get("backs", 0))], Charte.MORAL, "")
		C.fill(t_j)
		tuiles.add_child(t_j)
	for t: Control in tuiles.get_children():
		_ignorer(t)
		for l: Label in t.find_children("*", "Label", true, false):
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# Pastilles : conseil (ou défi), saison passée, fondation, président (aperçu moteur).
	var flux := HFlowContainer.new()
	flux.name = "CreationFenetrePastilles"
	flux.add_theme_constant_override("h_separation", C.px(10))
	flux.add_theme_constant_override("v_separation", C.px(10))
	col.add_child(flux)
	var defi := Defis.choix(app, int(club.id))
	var but := str(defi.objectif) if not defi.is_empty() else str(club.get("goal", "")).strip_edges()
	if not but.is_empty(): flux.add_child(_puce("Conseil · " + but, _conseil_couleur(but), "trophy", 20))
	if not defi.is_empty(): flux.add_child(_puce("Défi · " + str(defi.titre), Charte.CONFIANCE, "flag", 20))
	var last: Dictionary = _canvas()._saison_passee(club)
	if not last.is_empty(): flux.add_child(_puce("2025-26 · " + ("Champion" if str(last.court) == "champion" else str(last.court)), Charte.GAIN if str(last.court) == "champion" else _rang_couleur(int(last.rang), total), "calendar", 20))
	var histoire: Dictionary = club.get("history", {}) if club.get("history") is Dictionary else {}
	if histoire.has("founded"): flux.add_child(_puce("Fondé en %d" % int(histoire.founded), Charte.IVOIRE_2, "", 20))
	var apercu := Kit.preview(app, int(club.id))
	var president: Variant = apercu.get("president")
	var qui := str((president as Dictionary).get("name", "")).strip_edges() if president is Dictionary else ""
	if not qui.is_empty(): flux.add_child(_puce("Président · " + qui, Charte.IVOIRE_2, "shield", 20))
	# Rivaux : un clic choisit le rival (sa division s'ouvre).
	var rivaux: Array = apercu.get("rivals", []) if apercu.get("rivals") is Array else []
	if not rivaux.is_empty():
		var ligne := C.h(10)
		ligne.name = "CreationFenetreRivaux"
		col.add_child(ligne)
		ligne.add_child(_centrer(_caps("Rivaux", 17)))
		for rival: Variant in rivaux.slice(0, 4):
			if not rival is Dictionary: continue
			var rid := int(rival.get("id", -1))
			var autre := Kit.club_by_id(app, rid)
			var rnom := Kit.club_name(app, rid, str(rival.get("name", "")))
			var chaleur := Rivals.tension(rival.get("tension", 0))
			var couleur := Charte.PERTE if chaleur >= 80 else (Charte.INTENSIF if chaleur >= 70 else Charte.IVOIRE_2)
			if not autre.is_empty() and autre.get("playable", true):
				ligne.add_child(Visuel._pilule(rnom, couleur, func():
					_fermer(app, false)
					app.management_ui[FENETRE] = rid
					_canvas()._choisir_ailleurs(app, autre), "CreationFenetreRival_%d" % rid, "flag", 19))
			else: ligne.add_child(_puce(rnom, couleur, "flag", 19))
	# Action : continuer (le seul aplat doré).
	var actions := C.h(12)
	col.add_child(actions)
	var peut: bool = not bool(ctx.unavailable) and (str(ctx.role) == "club" or not (ctx.nation as Dictionary).is_empty())
	var suite := _bouton_or("Continuer avec " + G.club_name(club) + "  →", func():
		_fermer(app, true)
		_canvas().suivant(app, ctx), "CreationNext", peut, 26)
	actions.add_child(C.fill(suite))
	Visuel.marquer(calque)
	PetiteFenetre.enregistrer(calque, fermer)

# ================================================================ ÉTAPE 2 : options de carrière

## Cadre plein écran de l'étape 2 (remplace le bandeau éditorial) : barre haute arrondie, titre d'écran en Anton.
static func cadre2(app: Control, page: Control) -> Control:
	var taille: Vector2i = app.get_window().size
	C.configure(taille.y, taille.x)
	_fermer(app, true)
	var fond := PanelContainer.new()
	fond.name = "ImmersiveCreationWorkspace"
	var sf := StyleBoxFlat.new()
	sf.bg_color = Charte.FOND
	fond.add_theme_stylebox_override("panel", sf)
	var marge := C.margin(0)
	for bord in ["left", "right"]: marge.add_theme_constant_override("margin_" + bord, C.px(40 if taille.x >= 1600 else 24))
	marge.add_theme_constant_override("margin_top", C.px(18))
	marge.add_theme_constant_override("margin_bottom", C.px(18))
	fond.add_child(marge)
	var col := C.v(14)
	marge.add_child(col)
	# Barre haute (panneau arrondi) : marque, Accueil, fil des étapes, packs, place de Gabi.
	var barre := PanelContainer.new()
	barre.name = "CreationTopbar"
	var sb := Visuel._boite(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 8)
	sb.content_margin_left = C.px(18); sb.content_margin_right = C.px(24)
	barre.add_theme_stylebox_override("panel", Charte.ombrer(sb, Charte.RAYON_PANNEAU))
	col.add_child(barre)
	var rangee := C.h(22)
	barre.add_child(rangee)
	var logo := TextureRect.new()
	logo.name = "EntryWordmark"
	logo.texture = load("res://branding/rugby-legacy-27-logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(C.px(150), C.px(64))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://branding/black_key.gdshader")
	logo.material = mat
	logo.accessibility_name = "Rugby Legacy 27"
	rangee.add_child(logo)
	rangee.add_child(_canvas()._filet_vertical())
	var accueil := _lien("← Accueil", func(): app._navigate("Accueil"), "CreationBackHome", 17)
	rangee.add_child(_centrer(accueil))
	rangee.add_child(_canvas()._filet_vertical())
	var etapes := C.h(14)
	etapes.name = "CreationSteps"
	rangee.add_child(_centrer(etapes))
	var club_lien := _lien("1  CLUB", func():
		app.management_ui["creation_step"] = "club"
		app._render(), "CreationStepClub", 23)
	club_lien.add_theme_font_override("font", Charte.TITRE_GRAS)
	club_lien.add_theme_color_override("font_color", Charte.IVOIRE_2)
	etapes.add_child(_centrer(club_lien))
	etapes.add_child(_centrer(_t("›", 20, Charte.IVOIRE_3)))
	var actif := C.v(2)
	etapes.add_child(_centrer(actif))
	var actif_t := C.label("2  CARRIÈRE", 23, Charte.IVOIRE, true, 800)
	actif_t.name = "CreationStepCareer"
	actif_t.add_theme_font_override("font", Charte.TITRE_EXTRA)
	actif.add_child(actif_t)
	var souligne := ColorRect.new()
	souligne.color = Charte.IVOIRE
	souligne.custom_minimum_size.y = maxi(2, C.px(4))
	actif.add_child(souligne)
	rangee.add_child(C.fill(Control.new()))
	var packs := _lien("Identités et packs", func(): app.pack_manager.open("creation"), "CreationManagePacks", 17)
	rangee.add_child(_centrer(packs))
	var place := Control.new()
	place.name = "CreationGabiSlot"
	place.custom_minimum_size = Vector2(150, 34)
	place.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(place)
	# Titre d'écran en Anton.
	var titre := C.label("OPTIONS DE CARRIÈRE", 52, Charte.IVOIRE, true, 400)
	titre.name = "CreationOptionsTitle"
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	col.add_child(titre)
	# Outils de la page d'origine (Accueil, Packs) : déjà dans la barre.
	if page.get_child_count() > 0 and page.get_child(0) is HBoxContainer and page.get_child(0).find_child("CreationCareerOptions", true, false) == null:
		(page.get_child(0) as Control).visible = false
	C.fill(page, true)
	col.add_child(page)
	Visuel.marquer(barre)
	Visuel.marquer(titre)
	return fond

static func etape2(app: Control, page: Control, selected: Dictionary, mode: String, role: String, nation: Dictionary, candidates: Array, preferred: String, division: String) -> void:
	var option := option2()
	_fermer(app, true)
	var club_id := int(selected.get("id", -1))
	var data := Kit.preview(app, club_id)
	var state := Kit.preview_state(app, club_id)
	var choosable := mode == "world-champ" and role != "nation"
	var own := str(selected.get("division", division))
	var defile := ScrollContainer.new()
	defile.name = "CreationCareerOptionsScroll"
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	C.fill(defile, true)
	page.add_child(defile)
	var racine := C.v(14)
	racine.name = "CreationCareerOptions"
	racine.set_meta("preview_state", state)
	C.fill(racine, true)
	defile.add_child(racine)
	var start := str(app.management_ui.get("creation_start", "premiers-clubs")) if choosable else ""
	var catalogue: Array = candidates if mode.begins_with("world") else []
	if option == "A":
		var cols := C.h(14)
		C.fill(cols, true)
		racine.add_child(cols)
		var gauche := _colonne(cols, .29)
		var milieu := _colonne(cols, .40)
		var droite := _colonne(cols, .31)
		_bloc_club(app, gauche, selected, preferred, false)
		_bloc_president(app, gauche, selected, data, state)
		_bloc_rivaux(app, gauche, selected, data, state, true)
		_bloc_saison(app, milieu, selected, start, data, state, choosable, false)
		_bloc_championnats(app, milieu, own if role != "nation" else "", catalogue, false)
		_actions(app, milieu, selected, mode, role, nation, preferred)
		_bloc_vestiaire(app, droite, selected, data, state, false)
		_bloc_gabi(app, droite)
		_bloc_rendez_vous(app, droite, selected, start, data, true)
	else:
		_bandeau_club(app, racine, selected, preferred, mode, role, nation)
		var cols := C.h(14)
		C.fill(cols, true)
		racine.add_child(cols)
		var gauche := _colonne(cols, .36)
		var milieu := _colonne(cols, .34)
		var droite := _colonne(cols, .30)
		_bloc_saison(app, gauche, selected, start, data, state, choosable, true)
		_bloc_rendez_vous(app, gauche, selected, start, data, true)
		_bloc_vestiaire(app, milieu, selected, data, state, true)
		_bloc_rivaux(app, milieu, selected, data, state, true)
		_bloc_championnats(app, droite, own if role != "nation" else "", catalogue, true)
	Visuel.marquer(defile)
	Kit.request_preview(app, club_id)

static func _colonne(parent: HBoxContainer, ratio: float) -> VBoxContainer:
	var col := C.v(14)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = ratio
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(col)
	return col

## Ton club (A) : en-tête écusson + nom, puis une ligne par fait (stade, niveau, joueurs, trésorerie, conseil, fondation).
static func _bloc_club(app: Control, parent: Node, selected: Dictionary, preferred: String, _dense: bool) -> void:
	var col := _bloc(parent, "CreationOptionsClub", "Ton club")
	var tete := C.h(14)
	col.add_child(tete)
	var ecusson: Control = _entry()._creation_crest(selected, C.px(84), preferred == "base")
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tete.add_child(_centrer(ecusson))
	var noms := C.v(0)
	C.fill(noms)
	_centrer(noms)
	tete.add_child(noms)
	var nom := C.label(G.club_name(selected).to_upper(), 34, Charte.IVOIRE, true, 400)
	nom.name = "CreationClubTitle"
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.max_lines_visible = 2
	noms.add_child(nom)
	noms.add_child(_t(str(_entry()._territory(selected)), 18, Charte.IVOIRE_2, 600))
	var faits: Array = []
	var stade := str(selected.get("stadium", "")).strip_edges()
	if not stade.is_empty(): faits.append(["Stade", _t(stade, 19, Charte.IVOIRE, 700), "home"])
	var p := _palier(selected)
	if int(p.get("bas", -1)) >= 0: faits.append(["Niveau", _niveau_cellule(selected, 18), "star"])
	var roster: Dictionary = selected.get("startingRoster", {}) if selected.get("startingRoster") is Dictionary else {}
	if not roster.is_empty(): faits.append(["Joueurs", _t("%d · %d av. · %d arr." % [int(roster.get("forwards", 0)) + int(roster.get("backs", 0)), int(roster.get("forwards", 0)), int(roster.get("backs", 0))], 19, Charte.IVOIRE, 700), "people"])
	if selected.has("cashMillions"): faits.append(["Trésorerie", _t(President.millions(float(selected.cashMillions)), 21, Charte.GAIN, 800), ""])
	var defi := Defis.choix(app, int(selected.get("id", -1)))
	var but := str(defi.objectif) if not defi.is_empty() else str(selected.get("goal", "")).strip_edges()
	if not but.is_empty(): faits.append(["Conseil", _puce(but, _conseil_couleur(but), "trophy", 17), ""])
	var histoire: Dictionary = selected.get("history", {}) if selected.get("history") is Dictionary else {}
	if histoire.has("founded"): faits.append(["Fondé", _t(str(int(histoire.founded)), 19, Charte.IVOIRE, 700), ""])
	for i in faits.size(): _fait(col, "CreationClubFait_%d" % i, faits[i], i)

static func _fait(parent: Node, id: String, fait: Array, i: int) -> void:
	var r := _rangee(parent, id, 44, i)
	var cle := _caps(str(fait[0]), 15)
	cle.custom_minimum_size.x = C.px(130)
	cle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(_centrer(cle))
	var v: Control = fait[1]
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not v is PanelContainer else Control.SIZE_SHRINK_BEGIN
	r.add_child(_centrer(v))

## Le président (A) : une ligne (portrait, nom, objectif, défi éventuel), sans le mot d'accueil.
static func _bloc_president(app: Control, parent: Node, selected: Dictionary, data: Dictionary, state: String) -> void:
	var col := _bloc(parent, "CreationPresidentWord", "Le président")
	var r := _rangee(col, "CreationPresidentLigne", 72, 1)
	var visage := C.texture("mail-direction")
	var portrait: Control
	if visage == null: portrait = President.Silhouette.new()
	else:
		var disque := President.PhotoDisc.new()
		disque.show_texture(visage)
		portrait = disque
	portrait.custom_minimum_size = Vector2(C.px(60), C.px(60))
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_centrer(portrait))
	var president: Variant = data.get("president")
	var qui := str((president as Dictionary).get("name", "")).strip_edges() if president is Dictionary else ""
	var noms := C.v(0)
	C.fill(noms)
	_centrer(noms)
	r.add_child(noms)
	if state == "pending" and qui.is_empty(): noms.add_child(Kit.ghost(180, 22))
	else:
		var n := _t(qui if not qui.is_empty() else "—", 23, Charte.IVOIRE, 800)
		n.name = "CreationPresidentName"
		noms.add_child(n)
	noms.add_child(_caps("Président", 14))
	var defi := Defis.choix(app, int(selected.get("id", -1)))
	var but := str(defi.objectif) if not defi.is_empty() else str(selected.get("goal", "")).strip_edges()
	if not but.is_empty(): r.add_child(_puce(but, _conseil_couleur(but), "trophy", 17))
	if not defi.is_empty():
		var d := _rangee(col, "CreationPresidentDefi", 40, 0)
		d.add_child(_puce("Défi · " + str(defi.titre), Charte.CONFIANCE, "flag", 17))
		d.add_child(_t(str(defi.niveau), 17, Charte.IVOIRE_2, 600))

## Rivalités : une ligne par rival (écusson, nom, tension en pastille, derbys datés) ; clic = choisir ce club.
static func _bloc_rivaux(app: Control, parent: Node, selected: Dictionary, data: Dictionary, state: String, etendre: bool) -> void:
	var col := _bloc(parent, "CreationRivals", "Rivalités et derbys", etendre)
	var rivaux: Array = data.get("rivals", []) if data.get("rivals") is Array else []
	if state == "pending" and rivaux.is_empty():
		for i in 3:
			var r := _rangee(col, "CreationRivalAttente_%d" % i, 56, i)
			r.add_child(_centrer(Kit.disc_ghost(40)))
			r.add_child(_centrer(Kit.ghost(200, 18)))
		return
	if rivaux.is_empty():
		col.add_child(_t("—", 22, Charte.IVOIRE_3))
		return
	var division := str(selected.get("division", ""))
	var i := 0
	for rival: Variant in rivaux.slice(0, 3):
		if not rival is Dictionary: continue
		var rid: Variant = rival.get("id")
		var nom := Kit.club_name(app, rid, str(rival.get("name", "")))
		var chaleur := Rivals.tension(rival.get("tension", 0))
		var couleur := Charte.PERTE if chaleur >= 80 else (Charte.INTENSIF if chaleur >= 70 else (Charte.MORAL if chaleur >= 50 else Charte.IVOIRE_2))
		var mot := "Brûlante" if chaleur >= 80 else ("Vive" if chaleur >= 70 else ("Réelle" if chaleur >= 50 else "Cordiale"))
		var autre := Kit.club_by_id(app, rid)
		var jouable: bool = not autre.is_empty() and autre.get("playable", true)
		var action := func():
			if not jouable: return
			app.management_ui["creation_step"] = "club"
			_canvas()._choisir_ailleurs(app, autre)
		var paire := _ligne_bouton(col, "CreationRival_" + str(rid), 60, i, action)
		var r: HBoxContainer = paire[1]
		r.add_child(_centrer(Kit.crest(app, rid, nom, C.px(42))))
		var noms := C.v(1)
		C.fill(noms)
		_centrer(noms)
		noms.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(noms)
		noms.add_child(_t(nom, 21, Charte.IVOIRE, 800))
		var jours := PackedStringArray()
		for iso: Variant in (rival.get("dates", []) if rival.get("dates") is Array else []).slice(0, 2):
			var j := Kit.day_month(str(iso))
			if not j.is_empty(): jours.append(j)
		var ailleurs := not autre.is_empty() and str(autre.get("division", "")) != division
		noms.add_child(_t(("Derbys · " + " · ".join(jours)) if not jours.is_empty() else ("Autre division" if ailleurs else "—"), 16, Charte.IVOIRE_2, 600))
		r.add_child(_puce(mot, couleur, "flag", 17))
		i += 1

## Ta première saison : départ en trois pilules (clic direct), puis une ligne datée par étape de l'été.
static func _bloc_saison(app: Control, parent: Node, selected: Dictionary, start: String, data: Dictionary, state: String, choosable: bool, dense: bool) -> void:
	var col := _bloc(parent, "CreationSeasonTimeline", "Ta première saison")
	if choosable:
		var departs := HFlowContainer.new()
		departs.name = "CreationStartChoice"
		departs.add_theme_constant_override("h_separation", C.px(8))
		departs.add_theme_constant_override("v_separation", C.px(8))
		col.add_child(departs)
		var libelles := ["13 juillet · premiers clubs", "Reprise du club", "Veille de la 1re journée"]
		for k in STARTS.size():
			var cle: String = STARTS[k]
			var b := _choix(libelles[k], cle == start, Charte.MORAL, func():
				app.management_ui.creation_start = cle
				app._render(false), "CreationStart_" + cle.validate_node_name(), "calendar", 18)
			b.tooltip_text = str(_entry()._career_start_sentence(app, cle, selected))
			departs.add_child(b)
	var reprise: Dictionary = data.get("reprise", {}) if data.get("reprise") is Dictionary else {}
	var known: Dictionary = app.model.get("meta", {}).get("repriseCreation", {}).get(str(selected.get("division", "")), {})
	var club_date := str(reprise.get("club", known.get(str(int(selected.get("id", -1))), "")))
	var etapes: Array = []
	if not start.is_empty(): etapes.append({"cle": "first", "nom": "Premiers clubs", "date": str(reprise.get("firstClubs", Timeline.FIRST_CLUBS))})
	etapes.append({"cle": "club", "nom": "Reprise du club", "date": club_date, "attente": club_date.is_empty() and state == "pending"})
	etapes.append({"cle": "friendlies", "nom": "Amicaux"})
	if start == "veille": etapes.append({"cle": "eve", "nom": "Veille du match", "date": str(reprise.get("eve", "")), "attente": state == "pending"})
	etapes.append({"cle": "fixture", "nom": "1re journée"})
	var arrivee := {"premiers-clubs": 0, "club": 1, "veille": 3}.get(start, -1) as int
	for i in etapes.size():
		var e: Dictionary = etapes[i]
		var ici := i == arrivee
		var avant := arrivee >= 0 and i < arrivee
		var r := _rangee(col, "CreationSeasonStep_" + str(e.cle), 50 if dense else 58, i, Charte.SELECTION if ici else Color.TRANSPARENT)
		if avant: r.get_parent().modulate = Color(1, 1, 1, .55)
		var date := str(e.get("date", ""))
		if str(e.cle) == "fixture":
			var f: Variant = data.get("firstFixture")
			date = str((f as Dictionary).get("date", "")) if f is Dictionary else ""
		r.add_child(_centrer(_tampon(date, bool(e.get("attente", false)))))
		var nom := _t(str(e.nom), 21, Charte.IVOIRE, 800)
		nom.custom_minimum_size.x = C.px(150)
		nom.size_flags_horizontal = Control.SIZE_FILL
		r.add_child(nom)
		var detail := C.h(8)
		C.fill(detail)
		_centrer(detail)
		detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(detail)
		match str(e.cle):
			"friendlies": _amicaux(detail, data, start, state)
			"fixture": _premier_match(app, detail, data, state)
			"club":
				if start == "premiers-clubs": detail.add_child(_puce("À fixer", Charte.MORAL, "calendar", 16))
				elif start == "veille": detail.add_child(_puce("Staff", Charte.IVOIRE_2, "people", 16))
		if ici:
			var a := _puce("Ton arrivée", Charte.V, "flag", 17)
			a.name = "CreationSeasonArrival"
			r.add_child(a)
		elif avant: r.add_child(_puce("Sans toi", Charte.IVOIRE_2, "", 16))

## Tampon de date (jour en grand, mois court) dans une case rayon 6.
static func _tampon(iso: String, attente: bool) -> Control:
	var case := PanelContainer.new()
	case.add_theme_stylebox_override("panel", Visuel._boite(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PETIT, 2))
	case.custom_minimum_size = Vector2(C.px(84), C.px(44))
	case.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := C.v(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	case.add_child(v)
	var d := Kit.parse(iso)
	if d.is_empty():
		if attente: v.add_child(Kit.ghost(50, 18))
		else:
			var tiret := C.label("—", 22, Charte.IVOIRE_3, true, 800)
			tiret.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(tiret)
		return case
	var h := C.h(5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	h.add_child(C.label(str(int(d.day)), 26, Charte.IVOIRE, true, 800))
	var m := C.label(str(Kit.MONTHS_SHORT[int(d.month) - 1]), 16, Charte.IVOIRE_2, true, 700)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(m)
	case.tooltip_text = Kit.short_date(iso)
	_ignorer(case)
	return case

static func _amicaux(parent: HBoxContainer, data: Dictionary, start: String, state: String) -> void:
	var amis: Variant = data.get("friendlies")
	if state == "pending" and not amis is Dictionary:
		parent.add_child(Kit.ghost(140, 16))
		return
	if not amis is Dictionary or int((amis as Dictionary).get("count", 0)) <= 0:
		parent.add_child(_puce("Staff" if start == "veille" else "À bâtir", Charte.IVOIRE_2 if start == "veille" else Charte.MORAL, "people" if start == "veille" else "calendar", 16))
		return
	parent.add_child(_puce(str(int(amis.count)), Charte.REPOS, "ball", 17))
	for iso: Variant in (amis.get("dates", []) if amis.get("dates") is Array else []).slice(0, 3):
		parent.add_child(_puce(Kit.day_month(str(iso)), Charte.IVOIRE_2, "", 16))

static func _premier_match(app: Control, parent: HBoxContainer, data: Dictionary, state: String) -> void:
	var f: Variant = data.get("firstFixture")
	if state == "pending" and not f is Dictionary:
		parent.add_child(Kit.disc_ghost(32))
		parent.add_child(Kit.ghost(140, 16))
		return
	if not f is Dictionary:
		parent.add_child(_t("—", 20, Charte.IVOIRE_3))
		return
	var dom := bool((f as Dictionary).get("home", true))
	var adv := Kit.club_name(app, f.get("opponentId"), str(f.get("opponentName", "")))
	var b := Kit.crest(app, f.get("opponentId"), adv, C.px(34))
	b.name = "CreationFirstFixtureCrest"
	parent.add_child(b)
	var n := _t(adv, 19, Charte.IVOIRE, 700)
	n.name = "CreationFirstFixtureOpponent"
	parent.add_child(n)
	parent.add_child(_puce("Dom." if dom else "Ext.", Charte.V if dom else Charte.IVOIRE_2, C.fixture_location_icon("home" if dom else "away"), 16))

## Championnats suivis : une ligne par championnat (logo, nom, clubs, état en pastille) ; clic = détail ↔ consultation.
static func _bloc_championnats(app: Control, parent: Node, own: String, catalogue: Array, dense: bool) -> void:
	var col := _bloc(parent, "CreationLeagueDetail", "Championnats suivis", true)
	var tous := LeagueDetail.leagues(app, catalogue)
	if tous.size() < 2:
		col.add_child(_puce("Détail complet", Charte.GAIN, "check", 18))
		return
	LeagueDetail.request_benchmark(app)
	var ids := LeagueDetail.selected(app, own, tous)
	var compte := _puce("%d / %d en détail" % [ids.size(), tous.size()], Charte.GAIN, "check", 17)
	compte.name = "CreationLeagueDetailCount"
	_tete(col).add_child(compte)
	# Vitesse estimée en pastilles (sans étoiles ni doré) : cran en couleur d'état, durées en chiffres.
	var vitesse := HFlowContainer.new()
	vitesse.name = "LeagueDetailGauge"
	vitesse.add_theme_constant_override("h_separation", C.px(8))
	vitesse.add_theme_constant_override("v_separation", C.px(6))
	col.add_child(vitesse)
	vitesse.add_child(_centrer(_caps("Vitesse", 15)))
	var estime := LeagueDetail.estimate(LeagueDetail.benchmark(app).get("costs", {}), ids)
	if estime.is_empty(): vitesse.add_child(_puce("…", Charte.IVOIRE_3, "hourglass", 16))
	else:
		var niveau: Dictionary = estime.level
		var teinte: Color = {"succes": Charte.GAIN, "alerte": Charte.ATTRIBUT_55, "danger": Charte.PERTE}.get(str(niveau.get("state", "")), Charte.IVOIRE_2)
		vitesse.add_child(_puce(str(niveau.get("label", "")), teinte, "clock", 17))
		vitesse.add_child(_puce("≈ %s / semaine" % LeagueDetail.duration(estime.weekMs), Charte.IVOIRE_2, "", 16))
		vitesse.add_child(_puce("≈ %s / saison" % LeagueDetail.duration(estime.seasonMs), Charte.IVOIRE_2, "", 16))
	var raccourcis := HFlowContainer.new()
	raccourcis.name = "CreationLeaguePresets"
	raccourcis.add_theme_constant_override("h_separation", C.px(8))
	raccourcis.add_theme_constant_override("v_separation", C.px(8))
	col.add_child(raccourcis)
	var couts_vides: bool = LeagueDetail.benchmark(app).get("costs", {}).is_empty()
	for item: Array in [["auto", "Selon ton PC", "star"], ["all", "Tout", "check"], ["own", "Mon championnat", "shield"]]:
		var p := Visuel._pilule(str(item[1]), Charte.IVOIRE_2, LeagueDetail.preset.bind(app, own, catalogue, item[0]), "CreationLeaguePreset_" + str(item[0]), str(item[2]), 17)
		p.disabled = app.waiting or (item[0] == "auto" and couts_vides)
		raccourcis.add_child(p)
	var connus := {}
	for l: Dictionary in tous: connus[str(l.id)] = l
	var ordre: Array = []
	for g: Array in Leagues.GROUPS:
		for id: String in g[3]:
			if connus.has(id): ordre.append(id)
	for id: String in connus.keys():
		if id not in ordre: ordre.append(id)
	var conteneur := C.v(0)
	conteneur.name = "CreationLeagueList"
	col.add_child(conteneur)
	for i in ordre.size():
		var id: String = ordre[i]
		var l: Dictionary = connus[id]
		var detail: bool = id in ids
		var mien := id == own
		var paire := _ligne_bouton(conteneur, "CreationLeagueCard_" + id, 46 if dense else 50, i, LeagueDetail.toggle.bind(app, own, catalogue, id))
		var b: Button = paire[0]
		b.disabled = app.waiting or mien
		b.accessibility_name = "%s, %s" % [l.name, "ton championnat" if mien else ("en détail complet" if detail else "en consultation")]
		var r: HBoxContainer = paire[1]
		var logo := Leagues.logo(app, id, str(l.name), C.px(34))
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not detail: logo.modulate = Color(1, 1, 1, .6)
		r.add_child(_centrer(logo))
		var nom_l := _t(str(l.name), 20, Charte.IVOIRE if detail else Charte.IVOIRE_2, 700)
		if dense:
			# Page dense : le nom passe sur deux lignes plutôt que d'être coupé ; sans le nombre de clubs.
			nom_l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			nom_l.clip_text = false
			nom_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nom_l.max_lines_visible = 2
		r.add_child(nom_l)
		if not dense: r.add_child(_t("%d clubs" % int(l.clubs), 16, Charte.IVOIRE_3, 600))
		var etat := _puce("Ton championnat" if mien else ("Détail" if detail else "Consultation"), Charte.V if mien else (Charte.GAIN if detail else Charte.IVOIRE_3), "shield" if mien else ("check" if detail else "search"), 16)
		r.add_child(etat)

## Vestiaire : une ligne par visage (portrait, rôle, nom, poste · âge, note en lettre), puis les deux réglages en pilules.
static func _bloc_vestiaire(app: Control, parent: Node, selected: Dictionary, data: Dictionary, state: String, dense: bool) -> void:
	var col := _bloc(parent, "CreationSquadFaces", "Ton vestiaire")
	_tete(col).add_child(_puce("indicatif", Charte.IVOIRE_3, "", 15))
	var visages: Dictionary = data.get("faces", {}) if data.get("faces") is Dictionary else {}
	var un := Faces.ROLES.any(func(role: Array) -> bool: return visages.get(role[0]) is Dictionary)
	var reference := float(selected.get("startingRoster", {}).get("average", 0.0)) if selected.get("startingRoster") is Dictionary else 0.0
	if state == "pending" and not un:
		for i in Faces.ROLES.size():
			var r := _rangee(col, "CreationFace_" + str(Faces.ROLES[i][0]), 66, i)
			r.add_child(_centrer(Kit.disc_ghost(52)))
			r.add_child(_centrer(Kit.ghost(220, 18)))
	elif un:
		for i in Faces.ROLES.size(): _visage(col, Faces.ROLES[i], visages.get(Faces.ROLES[i][0]), reference, i, dense)
	else:
		var roster: Dictionary = selected.get("startingRoster", {}) if selected.get("startingRoster") is Dictionary else {}
		var r := _rangee(col, "CreationSquadAggregate", 56, 0)
		r.add_child(_niveau_cellule(selected, 18))
		if not roster.is_empty():
			r.add_child(_puce("%d avants" % int(roster.get("forwards", 0)), Charte.MORAL, "", 17))
			r.add_child(_puce("%d arrières" % int(roster.get("backs", 0)), Charte.REPOS, "", 17))
			if not str(roster.get("strengths", "")).is_empty(): r.add_child(_puce("Atout · " + str(roster.strengths), Charte.GAIN, "star", 17))
	# Réglages : niveau de départ, qualités des joueurs (clic direct).
	var varie := bool(app.management_ui.get("creation_vary_current", true))
	var r1 := _rangee(col, "CreationLevelSection", 50, 1)
	var c1 := _caps("Niveau de départ", 15)
	c1.custom_minimum_size.x = C.px(190)
	r1.add_child(_centrer(c1))
	r1.add_child(_choix("Varie ±3", varie, Charte.MORAL, func():
		app.management_ui.creation_vary_current = true
		app._render(false), "CreationVaryCurrent_oui", "", 17))
	r1.add_child(_choix("Tel quel", not varie, Charte.IVOIRE_2, func():
		app.management_ui.creation_vary_current = false
		app._render(false), "CreationVaryCurrent_non", "", 17))
	var qualites := str(app.management_ui.get("creation_qualites", "precises"))
	var r2 := _rangee(col, "CreationQualitesSection", 50, 0)
	var c2 := _caps("Qualités", 15)
	c2.custom_minimum_size.x = C.px(190)
	r2.add_child(_centrer(c2))
	for q: Array in [["precises", "Précises", "check", Charte.GAIN], ["fourchette", "En fourchette", "search", Charte.MORAL]]:
		var cle: String = q[0]
		r2.add_child(_choix(str(q[1]), qualites == cle, q[3], func():
			app.management_ui.creation_qualites = cle
			app._render(false), "CreationQualites_" + cle, str(q[2]), 17))

static func _visage(col: VBoxContainer, role: Array, visage: Variant, reference: float, i: int, dense: bool) -> void:
	var r := _rangee(col, "CreationFace_" + str(role[0]), 62 if dense else 70, i)
	if not visage is Dictionary:
		r.add_child(_centrer(_caps(str(role[1]), 15)))
		r.add_child(_t("—", 22, Charte.IVOIRE_3))
		return
	var p: Dictionary = visage
	var portrait := G.portrait(int(p.get("portraitIndex", p.get("id", 0))), C.px(52 if dense else 58), p)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_centrer(portrait))
	var noms := C.v(0)
	C.fill(noms)
	_centrer(noms)
	r.add_child(noms)
	noms.add_child(_caps(str(role[1]), 14))
	noms.add_child(_t(str(p.get("name", "")), 21, Charte.IVOIRE, 800))
	var details := PackedStringArray()
	if not str(p.get("pos", "")).is_empty(): details.append(str(p.pos))
	if p.get("age") != null and int(p.get("age", 0)) > 0: details.append("%d ans" % int(p.age))
	var d := _t(" · ".join(details), 17, Charte.IVOIRE_2, 600)
	d.size_flags_horizontal = Control.SIZE_SHRINK_END
	d.custom_minimum_size.x = C.px(110)
	r.add_child(d)
	_lettre(r, p.get("rating"), "note", reference)
	if str(role[0]) == "prospect" and p.get("potential") != null: _lettre(r, p.get("potential"), "potentiel", reference)

## Note en lettre du staff (jamais le chiffre du moteur), comme le bloc d'origine.
static func _lettre(parent: HBoxContainer, valeur: Variant, legende: String, reference: float) -> void:
	var col := C.v(0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centrer(col)
	parent.add_child(col)
	var i: int = Notation.indice(float(valeur), reference if reference > 0.0 else 65.0) if valeur is float or valeur is int else -1
	var porte: Control = Notation.porte_pastille({"bas": i, "haut": i}, 36.0, "CreationFigure_" + legende)
	porte.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(porte)
	var l := C.label(legende, 14, Charte.IVOIRE_3, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)

## Gabi (A) : une ligne (médaillon, nom) et le choix « explications » / « je connais le jeu » en pilules, sans bulle.
static func _bloc_gabi(app: Control, parent: Node) -> void:
	var col := _bloc(parent, "CreationGabiNote", "Ton adjoint")
	var r := _rangee(col, "CreationGabiLigne", 76, 1)
	var medaillon := Gabi.Medallion.new()
	medaillon.name = "CreationGabiPortrait"
	medaillon.custom_minimum_size = Vector2(C.px(64), C.px(64))
	medaillon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_centrer(medaillon))
	var visage = load("res://guide/coach_portrait.gd").new()
	medaillon.disc.add_child(visage)
	visage.set_context("territoire")
	var noms := C.v(0)
	_centrer(noms)
	r.add_child(noms)
	noms.add_child(_t("Gabi", 24, Charte.IVOIRE, 800))
	noms.add_child(_caps("Adjoint", 14))
	r.add_child(C.fill(Control.new()))
	var connu := bool(app.management_ui.get("creation_connu", false))
	r.add_child(_choix("Explications", not connu, Charte.MORAL, func():
		app.management_ui["creation_connu"] = false
		app._render(false), "CreationGabiConnu_non", "", 17))
	r.add_child(_choix("Je connais le jeu", connu, Charte.IVOIRE_2, func():
		app.management_ui["creation_connu"] = true
		app._render(false), "CreationGabiConnu", "check", 17))

## Rendez-vous : les lignes du bloc d'origine (dates, pictogrammes, détails en infobulle), rhabillées à la charte.
static func _bloc_rendez_vous(app: Control, parent: Node, selected: Dictionary, start: String, data: Dictionary, etendre: bool) -> void:
	var col := _bloc(parent, "CreationAppointments", "Les rendez-vous", etendre)
	var liste := C.v(6)
	liste.name = "CreationAppointmentList"
	col.add_child(liste)
	Appointments._fill(app, liste, selected, start, data)
	_rhabiller(liste)
	# Tampon de date assez large pour « Novembre » ou « 1re semaine » sur une ligne, dès 1280 × 720.
	for ligne: Node in liste.get_children():
		var tampon := ligne.get_child(0) as Control if ligne.get_child_count() > 0 else null
		if tampon == null: continue
		tampon.custom_minimum_size.x = maxi(C.px(124), 76)
		for l: Label in tampon.find_children("*", "Label", true, false): l.autowrap_mode = TextServer.AUTOWRAP_OFF

## Remet un sous-arbre d'origine à la charte : cases rayon 6 au lieu de 0, fond panneau 3, plus de contour, plus de doré.
static func _rhabiller(noeud: Node) -> void:
	if noeud is PanelContainer:
		var s := (noeud as Control).get_theme_stylebox("panel") as StyleBoxFlat
		if s != null:
			s = s.duplicate()
			if s.corner_radius_top_left == 0: s.set_corner_radius_all(C.px(Charte.RAYON_PETIT))
			if s.bg_color.is_equal_approx(Kit.DEEP): s.bg_color = Charte.PANNEAU_3
			s.set_border_width_all(0)
			(noeud as Control).add_theme_stylebox_override("panel", s)
	elif noeud is Label:
		var l := noeud as Label
		if l.has_theme_color_override("font_color") and l.get_theme_color("font_color").is_equal_approx(Charte.DORE): l.add_theme_color_override("font_color", Charte.IVOIRE_2)
	elif noeud is TextureRect:
		var tr := noeud as TextureRect
		for id in ["mail", "shield", "calendar", "flag", "globe"]:
			if tr.texture != null and tr.texture == C.icon_texture(id, Charte.DORE): tr.texture = C.icon_texture(id, Charte.IVOIRE_2)
	for e in noeud.get_children(): _rhabiller(e)

## C : bandeau du club sur toute la largeur (écusson, nom, quelques tuiles chiffrées), avec les deux actions.
static func _bandeau_club(app: Control, parent: Node, selected: Dictionary, preferred: String, mode: String, role: String, nation: Dictionary) -> void:
	var col := _bloc(parent, "CreationOptionsClub", "")
	var r := C.h(18)
	col.add_child(r)
	var ecusson: Control = _entry()._creation_crest(selected, C.px(88), preferred == "base")
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(_centrer(ecusson))
	var noms := C.v(0)
	_centrer(noms)
	noms.custom_minimum_size.x = C.px(360)
	noms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	noms.size_flags_stretch_ratio = 1.3
	r.add_child(noms)
	var nom := C.label(G.club_name(selected).to_upper(), 36, Charte.IVOIRE, true, 400)
	nom.name = "CreationClubTitle"
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.max_lines_visible = 2
	noms.add_child(nom)
	var lieu := PackedStringArray()
	for part in [_entry()._territory(selected), str(selected.get("stadium", ""))]:
		if not str(part).strip_edges().is_empty(): lieu.append(str(part).strip_edges())
	noms.add_child(_t(" · ".join(lieu), 18, Charte.IVOIRE_2, 600))
	var tuiles := C.h(10)
	tuiles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tuiles.size_flags_stretch_ratio = 2.6
	r.add_child(tuiles)
	var p := _palier(selected)
	if int(p.get("bas", -1)) >= 0:
		var t := Visuel._tuile(str(p.texte), "Niveau", _couleur_palier(p), "star")
		C.fill(t)
		t.size_flags_stretch_ratio = 1.6
		tuiles.add_child(t)
	var roster: Dictionary = selected.get("startingRoster", {}) if selected.get("startingRoster") is Dictionary else {}
	if not roster.is_empty():
		var t := Visuel._tuile(str(int(roster.get("forwards", 0)) + int(roster.get("backs", 0))), "Joueurs", Charte.MORAL, "people")
		C.fill(t)
		tuiles.add_child(t)
	if selected.has("cashMillions"):
		var t := Visuel._tuile(President.millions(float(selected.cashMillions)), "Trésorerie", Charte.GAIN, "")
		C.fill(t)
		tuiles.add_child(t)
	var defi := Defis.choix(app, int(selected.get("id", -1)))
	var but := str(defi.objectif) if not defi.is_empty() else str(selected.get("goal", "")).strip_edges()
	if not but.is_empty():
		var t := Visuel._tuile(but, "Conseil" + (" · défi" if not defi.is_empty() else ""), _conseil_couleur(but), "trophy")
		C.fill(t)
		t.size_flags_stretch_ratio = 1.4
		tuiles.add_child(t)
	for t: Control in tuiles.get_children():
		_ignorer(t)
		for l: Label in t.find_children("*", "Label", true, false):
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var actions := C.v(8)
	_centrer(actions)
	actions.custom_minimum_size.x = C.px(330)
	r.add_child(actions)
	_actions(app, actions, selected, mode, role, nation, preferred, true)

## « Changer de club » (pilule) et « Prendre les rênes » (le seul aplat doré).
static func _actions(app: Control, parent: Node, selected: Dictionary, mode: String, role: String, nation: Dictionary, preferred: String, empiler: bool = false) -> void:
	var rangee: BoxContainer = C.v(8) if empiler else C.h(10)
	rangee.name = "CreationOptionsActions"
	parent.add_child(rangee)
	var installes: Array = app.pack_manager.installed("creation")
	var indisponible := preferred != "base" and not installes.any(func(pack: Dictionary) -> bool: return str(pack.id) == preferred)
	var peut := role == "club" or not nation.is_empty()
	var debut := _bouton_or("Prendre les rênes  →", func() -> void:
		if peut: Kit.entry().call("_create", app, selected, mode), "CreationStart", not app.waiting and not indisponible and peut, 30)
	var retour := Visuel._pilule("←  Changer de club", Charte.IVOIRE_2, func() -> void:
		app.management_ui["creation_step"] = "club"
		app._render(), "CreationBackToClubs", "", 19)
	retour.disabled = app.waiting
	retour.custom_minimum_size.y = maxi(25, C.px(C.reach(48)))
	if empiler:
		rangee.add_child(debut)
		rangee.add_child(retour)
	else:
		retour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rangee.add_child(retour)
		rangee.add_child(C.fill(debut))
