extends RefCounted
## Création de carrière, rôle « Sélection seule » (27/12/2026) : même cadre que « Choisir son club » (barre du haut à étapes,
## dossier à gauche, liste à lignes à droite). Un clic choisit la sélection ; le bouton du dossier lance la carrière.
## Exemple : `CreationSelection.page(app, ctx)` rend la page montée par creation_canvas.workspace.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Lignes = preload("res://ui/creation_lignes.gd")
const SelVue = preload("res://ui/selections_vue.gd")
const Visuel = preload("res://ui/selections_visuel.gd")

static func _canvas() -> GDScript: return load("res://ui/immersive08/creation_canvas.gd")
static func _entry() -> GDScript: return load("res://ui/entry_screens.gd")
static func _badge(equipe: Dictionary, largeur: int) -> Control:
	var d: Control = load("res://ui/international_view.gd").nation_badge(equipe, C.px(largeur))
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return d

static func page(app: Control, ctx: Dictionary) -> Control:
	var ecran: Vector2i = app.get_window().size
	C.configure(ecran.y, ecran.x)
	var racine := C.v(16)
	racine.name = "CarnetCreation"
	racine.set_meta("creation_club_step", true)
	racine.set_meta("creation_ctx", ctx)
	C.fill(racine, true)
	var titre := SelVue._anton("CHOISIR SA SÉLECTION", 37, Charte.IVOIRE)
	titre.name = "CreationTitle"
	racine.add_child(titre)
	var rang := C.h(32)
	rang.name = "CreationMainRow"
	C.fill(rang, true)
	racine.add_child(rang)
	_dossier(app, rang, ctx, ecran)
	_liste(app, rang, ctx, ecran)
	Visuel.marquer(racine)
	return racine

static func _dossier(app: Control, rang: Control, ctx: Dictionary, ecran: Vector2i) -> void:
	var canvas := _canvas()
	var nation: Dictionary = ctx.nation
	var cadre: PanelContainer = canvas._surface(Charte.PANNEAU, 0, Charte.RAYON_PANNEAU)
	cadre.name = "CreationNationalDossier"
	cadre.custom_minimum_size.x = roundf(ecran.x * (.28 if ecran.y < 1000 else .2375))
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rang.add_child(cadre)
	var colonne := C.v(0)
	cadre.add_child(colonne)
	var bandeau := Control.new()
	bandeau.name = "CreationBanner"
	bandeau.clip_contents = true
	bandeau.custom_minimum_size.y = clampf(ecran.y * .19, 130, 280)
	colonne.add_child(bandeau)
	var photo := C.photo("entry-ground", Vector2.ZERO, true, .55)
	bandeau.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var voile := ColorRect.new()
	voile.color = Color(Charte.NUIT, .58)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var marge := C.margin(24)
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ligne := C.h(24)
	ligne.size_flags_vertical = Control.SIZE_SHRINK_END
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.add_child(ligne)
	ligne.add_child(_badge(nation, 96))
	var noms := C.v(0)
	noms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(C.fill(noms))
	noms.add_child(canvas._etiquette("Mandat international", Charte.IVOIRE))
	var nom: Label = canvas._titre(str(nation.get("name", "Ta sélection")), 50)
	nom.name = "CreationNationTitle"
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.max_lines_visible = 2
	noms.add_child(nom)
	var corps := C.margin(24)
	C.fill(corps, true)
	colonne.add_child(corps)
	var contenu := C.v(16)
	corps.add_child(contenu)
	var niveau := Lignes._rangee(contenu, "CreationLevelSection", 60, 0)
	niveau.add_child(C.fill(Lignes._centrer(Lignes._caps("Niveau de départ", 17))))
	var varie := bool(app.management_ui.get("creation_vary_current", true))
	var bascule := Lignes._bascule("Varie ±3", "Tel quel", varie, Charte.MORAL, "CreationVaryCurrent", func(v: bool) -> void: app.management_ui.creation_vary_current = v)
	bascule.tooltip_text = "±3 · potentiel ±5"
	niveau.add_child(Lignes._centrer(bascule))
	var pret: bool = not app.waiting and not nation.is_empty()
	contenu.add_child(Lignes._bouton_or("Diriger %s  →" % str(nation.get("name", "ta sélection")),
		func() -> void: _entry()._create(app, {}, str(ctx.mode)), "CreationStart", pret, 30))

static func _liste(app: Control, rang: Control, ctx: Dictionary, ecran: Vector2i) -> void:
	var equipes: Array = (ctx.teams as Array).duplicate()
	equipes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _canvas().normaliser(str(a.name)) < _canvas().normaliser(str(b.name)))
	var colonnes := 2 if ecran.x < 1600 else 3
	var grille := GridContainer.new()
	grille.name = "CreationNationGrid"
	grille.columns = colonnes
	grille.add_theme_constant_override("h_separation", C.px(16))
	grille.add_theme_constant_override("v_separation", 0)
	C.fill(grille, true)
	for i in equipes.size():
		var equipe: Dictionary = equipes[i]
		var choisie: bool = equipe.id == (ctx.nation as Dictionary).get("id")
		var pieces: Array = Lignes._ligne_bouton(grille, "CreationNation_" + str(equipe.id).validate_node_name(), 88, 1,
			func() -> void:
				app.management_ui.creation_nation = str(equipe.id)
				app._render(false), choisie)
		# Rayure par rangée de la grille ; les rangées se partagent la hauteur du panneau.
		(pieces[0] as Button).get_node("SurvolLigne").rang_fixe = int(i / float(colonnes))
		(pieces[0] as Button).size_flags_vertical = Control.SIZE_EXPAND_FILL
		(pieces[0] as Button).accessibility_name = str(equipe.name)
		(pieces[0] as Button).disabled = app.waiting and app.last_command == "new_career"
		var rangee: HBoxContainer = pieces[1]
		rangee.add_theme_constant_override("separation", C.px(16))
		rangee.add_child(_badge(equipe, 56))
		rangee.add_child(Lignes._t(str(equipe.name), 28, Charte.IVOIRE, 800))
		Lignes._ignorer(rangee)
	var defile: ScrollContainer = Visuel._defilant(grille)
	defile.name = "CreationNationScroll"
	defile.follow_focus = true
	var colonne := C.v(0)
	C.fill(colonne, true)
	var entete := PanelContainer.new()
	var fond := Visuel._boite(Charte.BANDEAU_ENTETE, Color.TRANSPARENT, 0, 12)
	entete.add_theme_stylebox_override("panel", fond)
	entete.add_child(Lignes._caps("Sélections · %d" % equipes.size(), 17, Charte.IVOIRE_3))
	colonne.add_child(entete)
	colonne.add_child(defile)
	var cadre: PanelContainer = Visuel._habiller_liste(colonne)
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rang.add_child(cadre)
