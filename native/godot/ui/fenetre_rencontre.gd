extends RefCounted
## Fenêtre de détail d'une rencontre (choix 45 de Léo, 07/12/2026 : la frise du match avec le bandeau face à face, taille
## réduite ≈ 1170 × 760 à 1920 × 1080). Fenêtre ardoise sur voile sombre, pour tous les championnats et les sélections.
## Appelants : Compétitions (competition_canvas.gd, rencontre ouverte) et l'agenda (agenda_calendrier.gd `_detail`).
## Aucune donnée inventée : sans essais datés, pas de frise ; sans statistiques, pas de barres ; le score au fil du match
## n'est écrit que s'il se déduit exactement des essais (ni pénalité ni drop, transformations toutes réussies ou toutes
## manquées).
##
## Exemple :
##   var calque := FenetreRencontre.construire(app, {"calque": "AgendaFenetre", "cadre": "AgendaFenetreCadre",
##       "croix": "AgendaFenetreFermer", "fermer": fermer, "comp_nom": "Élite", "phase": "J1",
##       "dom": {"nom": "A", "brut": club_a}, "ext": {"nom": "B", "brut": club_b}, "joue": true, "score": [28, 14],
##       "essais": [{"minute": 9, "side": 0, "nom": "D. Arakawa", "joueur": {...}}], "stats": [{...}, {...}]})

const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const S = preload("res://ui/data_semantics.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
## Essai de pénalité (loi 8) : ni marqueur ni transformation à tirer, 7 points à l'équipe.
const ESSAI_PENALITE := "Essai de pénalité"

## Gabarits en unités de la maquette validée : grand (1920 et plus) et compact (hauteur sous 900 px).
const GRAND := {"w": 1540.0, "h": 1004.0, "x": 40.0, "haut": 20.0, "barre": 36.0, "tete": 206.0, "ecart_tete": 14.0, "centre": 400.0,
	"blason": 100.0, "nom": 32.0, "essai": 17.0, "score": 112.0, "res": 20.0, "puce": 15.0, "ligne": 42.0, "valeur": 22.0,
	"libelle": 15.0, "col_v": 70.0, "col_l": 214.0, "disque": 50.0, "visage": 54.0, "n": 18.0, "minute": 20.0, "tige": 22.0,
	"marque": 116.0, "bas": 18.0}
const COMPACT := {"w": 1200.0, "h": 696.0, "x": 24.0, "haut": 12.0, "barre": 30.0, "tete": 124.0, "ecart_tete": 8.0, "centre": 300.0,
	"blason": 62.0, "nom": 23.0, "essai": 15.0, "score": 70.0, "res": 16.0, "puce": 14.0, "ligne": 29.0, "valeur": 18.0,
	"libelle": 14.0, "col_v": 60.0, "col_l": 190.0, "disque": 28.0, "visage": 36.0, "n": 14.0, "minute": 15.0, "tige": 12.0,
	"marque": 96.0, "bas": 10.0}

## Retire la fenêtre `nom` posée sur l'application (tout de suite, pour qu'une nouvelle puisse porter le même nom).
static func retirer(app: Node, nom: String) -> void:
	var ancien := app.get_node_or_null(nom)
	if ancien == null: return
	ancien.remove_from_group(PetiteFenetre.GROUPE)
	app.remove_child(ancien)
	ancien.queue_free()
	# Le clavier revient là où il était à l'ouverture.
	if ancien.has_meta(&"focus_avant"): _rendre_focus.call_deferred(ancien.get_meta(&"focus_avant"))

## Différé : le contrôle peut avoir quitté l'écran entre-temps (lien cliqué dans la fenêtre).
static func _rendre_focus(ref: WeakRef) -> void:
	var cible: Variant = ref.get_ref()
	if not cible is Control: return
	var controle := cible as Control
	if controle.is_inside_tree() and not controle.is_queued_for_deletion() and controle.is_visible_in_tree() and controle.focus_mode != Control.FOCUS_NONE:
		controle.grab_focus(true)

## Gardien de la fenêtre ouverte : le clavier y reste (un focus qui s'échappe revient à la croix) et un changement de
## taille de l'écran la recompose (`refaire` de l'appelant) ou, à défaut, la referme.
class Garde extends Node:
	var calque: Control
	var repli: Control
	var refaire: Callable
	var fermer: Callable
	var taille := Vector2.ZERO
	func _ready() -> void:
		taille = calque.get_viewport_rect().size
		get_viewport().gui_focus_changed.connect(_focus_change)
		get_viewport().size_changed.connect(func(): _taille_changee.call_deferred())
		_reprendre.call_deferred()
	func _vivante() -> bool:
		return is_inside_tree() and calque.is_inside_tree() and not calque.is_queued_for_deletion()
	func _reprendre() -> void:
		if _vivante() and repli.is_inside_tree(): repli.grab_focus(true)
	func _focus_change(controle: Control) -> void:
		if not _vivante() or calque.is_ancestor_of(controle): return
		if PetiteFenetre.ouverte(get_tree()) == calque: _reprendre.call_deferred()
	func _taille_changee() -> void:
		if not _vivante() or calque.get_viewport_rect().size == taille: return
		taille = calque.get_viewport_rect().size  # une seule réponse par changement
		if refaire.is_valid(): refaire.call()
		else: fermer.call()

## Tab et flèches tournent sur les boutons de la fenêtre.
static func _retenir_clavier(calque: Control, croix: Button, d: Dictionary) -> void:
	var boutons: Array = [croix]
	for b: Button in calque.find_children("*", "Button", true, false):
		if b != croix and not b.disabled and b.focus_mode != Control.FOCUS_NONE: boutons.append(b)
	for i in boutons.size():
		var b: Button = boutons[i]
		var suivant: NodePath = b.get_path_to(boutons[(i + 1) % boutons.size()])
		var precedent: NodePath = b.get_path_to(boutons[(i - 1 + boutons.size()) % boutons.size()])
		b.focus_next = suivant
		b.focus_previous = precedent
		b.focus_neighbor_right = suivant
		b.focus_neighbor_bottom = suivant
		b.focus_neighbor_left = precedent
		b.focus_neighbor_top = precedent
	var garde := Garde.new()
	garde.calque = calque
	garde.repli = croix
	garde.refaire = d.get("refaire", Callable())
	garde.fermer = d.fermer
	calque.add_child(garde)

static func construire(app: Control, d: Dictionary) -> Control:
	# Recomposée (taille changée) : le point de retour du clavier reste celui de la première ouverture.
	var ancien := app.get_node_or_null(str(d.calque))
	var focus_avant: Variant = ancien.get_meta(&"focus_avant") if ancien != null and ancien.has_meta(&"focus_avant") else null
	retirer(app, str(d.calque))
	if focus_avant == null and app.get_viewport().gui_get_focus_owner() != null: focus_avant = weakref(app.get_viewport().gui_get_focus_owner())
	var vue := app.get_viewport_rect().size
	var compact := vue.y < 900.0
	var g: Dictionary = (COMPACT if compact else GRAND).duplicate()
	# Match à jouer : ni essais ni résultat sous les noms, le bandeau se resserre.
	if not d.get("joue", false): g.tete = g.blason + (20.0 if compact else 30.0)
	var m := minf(.88, minf((vue.x - 24.0) / g.w, (vue.y - 16.0) / g.h)) if compact else .76 * minf(vue.x / 1920.0, vue.y / 1080.0)

	var calque := Control.new()
	calque.name = str(d.calque)
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.z_index = 10  # au-dessus des boutons (i) de la page (z 1)
	app.add_child(calque)
	calque.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var voile := ColorRect.new()
	voile.name = str(d.calque) + "ACote"
	voile.color = Color(0.016, 0.045, 0.048, .74)
	calque.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fermer: Callable = d.fermer
	voile.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: fermer.call())

	var joue: bool = d.get("joue", false)
	var essais: Array = d.get("essais", [])
	var lignes := _lignes_stats(d) if joue else []
	var frise := joue and not essais.is_empty()
	var tete_y: float = g.haut + g.barre + g.ecart_tete
	var puces_y: float = tete_y + g.tete + 6.0
	var puces_h: float = g.puce * 2.1
	var corps_y: float = puces_y + puces_h + 8.0
	var stats_h: float = g.ligne * ceili(lignes.size() / 2.0)
	var hauteur: float = g.h
	if not joue: hauteur = corps_y + (130.0 if not (d.get("actions", []) as Array).is_empty() else 70.0)
	elif not frise: hauteur = corps_y + stats_h + g.bas + 10.0

	var cadre := Panel.new()
	cadre.name = str(d.cadre)
	for cle: String in d.get("meta", {}): cadre.set_meta(cle, d.meta[cle])
	var satin = load("res://ui/contextual/match_menu_joueur.gd").style_satin(true)
	cadre.add_theme_stylebox_override("panel", satin)
	calque.add_child(cadre)
	var taille := Vector2(roundf(g.w * m), roundf(hauteur * m))
	cadre.size = taille
	cadre.position = ((vue - taille) / 2.0).floor()
	var ctx := {"app": app, "d": d, "g": g, "m": m, "compact": compact, "cadre": cadre,
		"couleurs": [_couleur_cote(d.dom, Charte.DORE), _couleur_cote(d.ext, Charte.VERT_CLAIR)]}
	var contenu := Control.new()
	contenu.name = str(d.get("match", "RencontreContenu"))
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(contenu)
	contenu.size = taille
	ctx.contenu = contenu

	_barre(ctx)
	_tete(ctx, tete_y)
	_puces(ctx, puces_y, puces_h)
	if not joue:
		var attente := _texte(ctx, contenu, "Match à jouer", Rect2(g.x, corps_y + 8, g.w - 2 * g.x, 40), 28, Charte.IVOIRE_2, HORIZONTAL_ALIGNMENT_CENTER)
		attente.name = "RencontreAttente"
		var actions: Array = d.get("actions", [])
		for bouton: Button in actions:
			contenu.add_child(bouton)
			_place(ctx, bouton, Rect2((g.w - 360) / 2.0, corps_y + 58, 360, 48))
	else:
		var stats_y: float = hauteur - g.bas - stats_h
		if frise: _frise(ctx, Rect2(g.x, corps_y, g.w - 2 * g.x, stats_y - corps_y - 8.0), essais)
		else: stats_y = corps_y
		_stats(ctx, stats_y, lignes)

	var croix := Button.new()
	croix.name = str(d.croix)
	croix.text = "✕"
	croix.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	croix.accessibility_name = "Fermer · Échap"
	croix.tooltip_text = croix.accessibility_name
	croix.add_theme_font_override("font", C.BOLD)
	croix.add_theme_font_size_override("font_size", maxi(13, roundi(19 * m)))
	_style_pilule(croix, Color(Charte.IVOIRE, .08))
	croix.pressed.connect(fermer)
	cadre.add_child(croix)
	var cote := maxf(26.0, 40.0 * m)
	croix.position = Vector2(taille.x - cote - 14.0 * m, g.haut * m + g.barre * m / 2.0 - cote / 2.0)
	croix.size = Vector2(cote, cote)

	Visuel.marquer(calque)
	PetiteFenetre.enregistrer(calque, fermer)
	calque.set_meta(&"fenetre_modale", true)
	if focus_avant != null: calque.set_meta(&"focus_avant", focus_avant)
	_retenir_clavier(calque, croix, d)
	return calque

# ---------------------------------------------------------------- données

## Résultat de l'historique (`model.history`) d'une rencontre du calendrier ; {} sans correspondance unique.
static func resultat_de(model: Dictionary, fixture: Dictionary) -> Dictionary:
	var paire := [fixture.get("home", {}).get("id"), fixture.get("away", {}).get("id")]
	var proches: Array = []
	for r: Dictionary in model.get("history", []):
		if r.get("pair") != paire: continue
		if r.has("fixtureId") and str(r.fixtureId) == str(fixture.get("id", "")): return r
		if r.get("score") == fixture.get("score") and r.get("phase") == fixture.get("phase"): proches.append(r)
	return proches[0] if proches.size() == 1 else {}

## Essais datés d'un résultat, au format de la frise. Le moteur garde la minute et le camp de chaque essai ; le marqueur
## n'est connu que pour le dernier match du manager (`decisions.report`), reconnu à ses essais identiques.
static func essais_de(model: Dictionary, resultat: Dictionary) -> Array:
	var bruts: Variant = resultat.get("essais")
	if not bruts is Array: return []
	var sortie: Array = []
	for e: Variant in bruts:
		if e is Array and e.size() >= 2 and (e[0] is int or e[0] is float) and int(e[1]) in [0, 1]:
			sortie.append({"minute": int(e[0]), "side": int(e[1]), "nom": "", "joueur": {}})
	var rapport: Variant = model.get("decisions", {}).get("report")
	if not rapport is Dictionary or rapport.get("pair") != resultat.get("pair") or rapport.get("score") != resultat.get("score"): return sortie
	var connus: Array = rapport.get("essais", [])
	if connus.size() != sortie.size(): return sortie
	for i in sortie.size():
		if int(connus[i].get("minute", -1)) != sortie[i].minute or int(connus[i].get("side", -1)) != sortie[i].side: return sortie
	var effectif: Array = model.get("squad", [])
	for i in sortie.size():
		var connu: Dictionary = connus[i]
		if connu.get("penalite", false) == true:
			sortie[i].nom = ESSAI_PENALITE
			sortie[i]["penalite"] = true
			continue
		if not connu.get("name") is String or str(connu.get("id", "")).is_empty(): continue
		sortie[i].nom = str(connu.name)
		sortie[i].joueur = connu.get("look", {}).duplicate() if connu.get("look") is Dictionary else {}
		sortie[i].joueur.merge({"id": str(connu.id), "name": str(connu.name)}, true)
		for p: Dictionary in effectif:
			if str(p.get("id", "")) == str(connu.id):
				sortie[i].joueur = p
				break
	return sortie

# ---------------------------------------------------------------- pièces

static func _place(ctx: Dictionary, noeud: Control, zone: Rect2) -> void:
	noeud.position = (zone.position * float(ctx.m)).round()
	noeud.size = (zone.size * float(ctx.m)).round()

static func _px(ctx: Dictionary, corps: float) -> int:
	return maxi(12, roundi(corps * float(ctx.m)))

## Texte placé en unités du gabarit ; le corps se réduit (12 px au moins) avant toute coupe.
static func _texte(ctx: Dictionary, parent: Node, texte: String, zone: Rect2, corps: float, couleur: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, police: Font = null) -> Label:
	var l := Label.new()
	l.text = texte
	var f: Font = police if police != null else C.BOLD
	var taille := _px(ctx, corps)
	var largeur: float = zone.size.x * float(ctx.m)
	while taille > 12 and f.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > largeur: taille -= 1
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	parent.add_child(l)
	_place(ctx, l, zone)
	# Une ligne plus haute que sa zone s'étale autour du centre, sans être rognée.
	var haut := f.get_height(taille)
	if l.size.y < haut:
		l.position.y -= (haut - l.size.y) / 2.0
		l.size.y = haut
	return l

static func _largeur(ctx: Dictionary, texte: String, corps: float, police: Font = null) -> float:
	var f: Font = police if police != null else C.BOLD
	return f.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(ctx, corps)).x / float(ctx.m)

static func _rect(ctx: Dictionary, parent: Node, zone: Rect2, couleur: Color, rayon: float = 0.0, bord: Color = Color.TRANSPARENT, trait_px: float = 2.0) -> Panel:
	var p := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = couleur
	s.set_corner_radius_all(roundi(rayon * float(ctx.m)) if rayon < 500 else 999)
	if bord != Color.TRANSPARENT:
		s.border_color = bord
		s.set_border_width_all(maxi(1, roundi(trait_px * float(ctx.m))))
	s.anti_aliasing = true
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	_place(ctx, p, zone)
	return p

static func _icone(ctx: Dictionary, parent: Node, id: String, zone: Rect2, couleur: Color) -> void:
	var image := TextureRect.new()
	image.texture = C.icon_texture(id, couleur)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	_place(ctx, image, zone)

static func _style_pilule(bouton: Button, fond: Color, contour: Color = Color.TRANSPARENT) -> void:
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = fond if etat == "normal" else Color(Charte.IVOIRE, .16)
		s.border_color = Charte.IVOIRE if etat == "focus" else contour
		s.set_border_width_all(1 if contour != Color.TRANSPARENT or etat == "focus" else 0)
		s.set_corner_radius_all(999)
		s.anti_aliasing = true
		bouton.add_theme_stylebox_override(etat, s)
	for cle: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bouton.add_theme_color_override(cle, Charte.IVOIRE)

static func _couleur_cote(cote: Dictionary, repli: Color) -> Color:
	var brut: Dictionary = cote.get("brut", {})
	var code := str(GameSkin.identity(brut).get("color", brut.get("color", "")))
	if code.is_empty() or not Color.html_is_valid(code): return repli
	return Charte.club_texte(Color.html(code))

## Barre du haut : compétition et phase à gauche, liens (Calendrier, Classement) à droite, avant la croix.
static func _barre(ctx: Dictionary) -> void:
	var d: Dictionary = ctx.d
	var g: Dictionary = ctx.g
	var contenu: Control = ctx.contenu
	var y: float = g.haut
	var droite: float = g.w - 70.0
	var boutons: Array = d.get("boutons", [])
	for i in range(boutons.size() - 1, -1, -1):
		var b: Button = boutons[i]
		var corps := 16.0
		var largeur := _largeur(ctx, b.text, corps) + 62.0
		_style_pilule(b, Color.TRANSPARENT, Color(Charte.IVOIRE, .18))
		for etat: String in ["normal", "hover", "pressed", "focus"]:
			var marge := b.get_theme_stylebox(etat)
			marge.content_margin_left = 16.0 * float(ctx.m)
			marge.content_margin_right = 16.0 * float(ctx.m)
		b.add_theme_font_override("font", C.BOLD)
		b.add_theme_font_size_override("font_size", _px(ctx, corps))
		b.add_theme_constant_override("icon_max_width", maxi(12, roundi(17 * float(ctx.m))))
		contenu.add_child(b)
		droite -= largeur
		_place(ctx, b, Rect2(droite, y, largeur, g.barre))
		droite -= 10.0
	var couleur: Color = d.get("couleur_comp", Charte.DORE)
	var x: float = g.x
	var logo: Variant = d.get("logo")
	if logo is Texture2D:
		var image := TextureRect.new()
		image.texture = logo
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contenu.add_child(image)
		_place(ctx, image, Rect2(x, y + 4, 28, g.barre - 8))
	else:
		_icone(ctx, contenu, "trophy", Rect2(x + 4, y + 8, 20, g.barre - 16), couleur)
	x += 36.0
	var nom := str(d.get("comp_nom", "")).to_upper()
	var place_nom := minf(_largeur(ctx, nom, 17) + 4.0, droite - x - 200.0)
	var titre := _texte(ctx, contenu, nom, Rect2(x, y, place_nom, g.barre), 17, couleur)
	titre.name = "RencontreCompetition"
	x += place_nom + 8.0
	var phase := str(d.get("phase", "")).to_upper()
	if not phase.is_empty():
		_texte(ctx, contenu, "· " + phase, Rect2(x, y, droite - x - 6.0, g.barre), 16, Charte.IVOIRE_2).name = "RencontrePhase"

## Bandeau face à face : blasons, noms, marqueurs d'essais ; au centre le score et le résultat.
static func _tete(ctx: Dictionary, y: float) -> void:
	var d: Dictionary = ctx.d
	var g: Dictionary = ctx.g
	var contenu: Control = ctx.contenu
	var aile: float = (g.w - 2 * g.x - g.centre) / 2.0
	for side in 2:
		var cote: Dictionary = d.dom if side == 0 else d.ext
		var couleur: Color = ctx.couleurs[side]
		var droite := side == 1
		var blason_x: float = g.w - g.x - g.blason if droite else g.x
		var embleme: Control = cote.embleme.call(roundi(g.blason * float(ctx.m))) if cote.get("embleme") is Callable else GameSkin.crest(cote.get("brut", {}), roundi(g.blason * float(ctx.m)))
		embleme.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contenu.add_child(embleme)
		_place(ctx, embleme, Rect2(blason_x, y + 2, g.blason, g.blason))
		var texte_x: float = g.w - g.x - aile if droite else g.x + g.blason + 18.0
		var large: float = aile - g.blason - 18.0
		var align := HORIZONTAL_ALIGNMENT_RIGHT if droite else HORIZONTAL_ALIGNMENT_LEFT
		var nom := str(cote.get("nom", "")).to_upper()
		var morceaux := [nom]
		# Grand format : un nom long passe sur deux lignes, comme la maquette.
		if not ctx.compact and _largeur(ctx, nom, g.nom, C.EXTRA_BOLD) > large and nom.contains(" "):
			morceaux = _deux_lignes(nom)
		var ny: float = y
		for ligne: String in morceaux:
			var label := _texte(ctx, contenu, ligne, Rect2(texte_x, ny, large, g.nom * 1.08), g.nom, couleur, align, C.EXTRA_BOLD)
			label.name = "RencontreNom_%d" % side
			ny += g.nom * 1.08
		var lien: Variant = cote.get("lien")
		if lien is Button:
			var b: Button = lien
			for etat: String in ["normal", "hover", "pressed", "focus"]:
				var s := StyleBoxFlat.new()
				s.bg_color = Color(Charte.IVOIRE, .07) if etat in ["hover", "pressed"] else Color.TRANSPARENT
				if etat == "focus":
					s.border_color = Charte.IVOIRE
					s.set_border_width_all(2)
				s.set_corner_radius_all(Charte.RAYON_PETIT)
				b.add_theme_stylebox_override(etat, s)
			b.text = ""
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			contenu.add_child(b)
			var zx: float = g.w - g.x - aile if droite else g.x
			_place(ctx, b, Rect2(zx, y, aile, maxf(g.blason + 4.0, ny - y)))
		ny += 6.0
		var puces: Array = []
		if not ctx.compact and not str(cote.get("lieu", "")).is_empty(): puces.append([str(cote.lieu), "home" if str(cote.lieu) == "Domicile" else "arrow", Charte.IVOIRE_2])
		if not str(cote.get("rang", "")).is_empty(): puces.append([str(cote.rang), "trophy", Charte.MORAL])
		if not puces.is_empty():
			var px_total := 0.0
			for puce: Array in puces: px_total += _largeur(ctx, puce[0], g.puce) + 46.0
			var px_x: float = texte_x + large - px_total + 8.0 if droite else texte_x
			for puce: Array in puces:
				var w := _largeur(ctx, puce[0], g.puce) + 38.0
				_rect(ctx, contenu, Rect2(px_x, ny, w, g.puce * 1.7), Color(Charte.IVOIRE, .08), 999)
				_icone(ctx, contenu, puce[1], Rect2(px_x + 10, ny + g.puce * .35, g.puce, g.puce), puce[2])
				_texte(ctx, contenu, puce[0], Rect2(px_x + 14 + g.puce, ny, w - 18 - g.puce, g.puce * 1.7), g.puce, puce[2])
				px_x += w + 8.0
			ny += g.puce * 1.7 + 6.0
		_marqueurs_tete(ctx, side, Rect2(texte_x, ny, large, y + g.tete - ny))
	var cx: float = g.w / 2.0 - g.centre / 2.0
	var score_h: float = g.score * .94
	var score_noeud := Control.new()
	score_noeud.name = "RencontreScore"
	score_noeud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenu.add_child(score_noeud)
	score_noeud.size = contenu.size
	var score: Array = d.get("score", [])
	if d.get("joue", false) and score.size() == 2:
		var gagnant := 0 if _num(score[0]) > _num(score[1]) else 1 if _num(score[1]) > _num(score[0]) else -1
		var textes := [GameSkin.n(score[0]), "–", GameSkin.n(score[1])]
		var ecart: float = g.score * .13
		var largeurs: Array = textes.map(func(t: String): return _largeur(ctx, t, g.score, C.EXTRA_BOLD) + 2.0)
		var x: float = g.w / 2.0 - (largeurs[0] + largeurs[1] + largeurs[2] + 2 * ecart) / 2.0
		for i in 3:
			var teinte: Color = Charte.IVOIRE_3 if i == 1 else (ctx.couleurs[i / 2] if gagnant == i / 2 else Charte.IVOIRE)
			_texte(ctx, score_noeud, textes[i], Rect2(x, y, largeurs[i] + 2.0, score_h), g.score, teinte, HORIZONTAL_ALIGNMENT_CENTER, C.EXTRA_BOLD)
			x += largeurs[i] + ecart
	else:
		var attente := str(d.get("attente", "contre"))
		if d.get("joue", false): attente = "—"
		_texte(ctx, score_noeud, attente, Rect2(cx, y, g.centre, score_h), g.score * .6, Charte.IVOIRE_2, HORIZONTAL_ALIGNMENT_CENTER, C.EXTRA_BOLD)
	var code := str(d.get("code", ""))
	var yr: float = y + score_h + 12.0
	if code in ["V", "N", "D"]:
		var teinte: Color = {"V": Charte.GAIN, "D": Charte.PERTE, "N": Charte.IVOIRE_2}[code]
		var mot := str(S.RESULTS[code].label).to_upper()
		var h: float = g.res * 1.8
		var w := _largeur(ctx, mot, g.res) + h + 28.0
		var fond := _rect(ctx, contenu, Rect2(g.w / 2.0 - w / 2.0, yr, w, h), Color(teinte, .18), 999)
		fond.name = "CompetitionFixtureResult"
		_rect(ctx, contenu, Rect2(g.w / 2.0 - w / 2.0 + 4, yr + 4, h - 8, h - 8), teinte, 999)
		_texte(ctx, contenu, code, Rect2(g.w / 2.0 - w / 2.0 + 4, yr + 4, h - 8, h - 8), g.res * .9, Charte.NUIT, HORIZONTAL_ALIGNMENT_CENTER, C.EXTRA_BOLD)
		_texte(ctx, contenu, mot, Rect2(g.w / 2.0 - w / 2.0 + h + 6, yr, w - h - 10, h), g.res, teinte)
		yr += h + 8.0
	var tries: Array = d.get("tries", [])
	if not ctx.compact and d.get("joue", false) and tries.size() == 2:
		_texte(ctx, contenu, S.count_text(tries[0]), Rect2(g.w / 2.0 - 100, yr, 40, 26), 20, ctx.couleurs[0], HORIZONTAL_ALIGNMENT_RIGHT)
		_icone(ctx, contenu, "ball", Rect2(g.w / 2.0 - 48, yr + 4, 18, 18), Charte.IVOIRE_2)
		_texte(ctx, contenu, "essais", Rect2(g.w / 2.0 - 26, yr, 70, 26), 19, Charte.IVOIRE_3)
		_texte(ctx, contenu, S.count_text(tries[1]), Rect2(g.w / 2.0 + 56, yr, 40, 26), 20, ctx.couleurs[1])

## Deux lignes de longueurs voisines.
static func _deux_lignes(nom: String) -> Array:
	var mots := nom.split(" ", false)
	var meilleur := [nom]
	var ecart := 10000
	for i in range(1, mots.size()):
		var a := " ".join(mots.slice(0, i))
		var b := " ".join(mots.slice(i))
		if maxi(a.length(), b.length()) < ecart:
			ecart = maxi(a.length(), b.length())
			meilleur = [a, b]
	return meilleur

## Sous le nom : les essais du club (marqueur et minute quand le jeu les connaît), en colonnes selon la place. À l'étroit :
## nom de famille, puis sans les ballons, puis les premiers essais et « +N » (la frise les montre tous).
static func _marqueurs_tete(ctx: Dictionary, side: int, zone: Rect2) -> void:
	var g: Dictionary = ctx.g
	var essais: Array = (ctx.d.get("essais", []) as Array).filter(func(e: Dictionary): return int(e.side) == side)
	if essais.is_empty(): return
	var pas: float = g.essai * 1.3
	var rangs := maxi(1, int(floor(zone.size.y / pas)))
	var colonnes := ceili(float(essais.size()) / rangs)
	var libelles: Array = essais.map(func(e: Dictionary):
		var minute := "%d'" % int(e.minute)
		return minute if str(e.get("nom", "")).is_empty() else "%s %s" % [_court(str(e.nom)), minute])
	var large := 0.0
	for t: String in libelles: large = maxf(large, _largeur(ctx, t, g.essai) + g.essai + 22.0)
	var icones := true
	if colonnes * large > zone.size.x:
		libelles = essais.map(func(e: Dictionary):
			var minute := "%d'" % int(e.minute)
			return minute if str(e.get("nom", "")).is_empty() else "%s %s" % [_famille(str(e.nom)), minute])
		var texte := 0.0
		for t: String in libelles: texte = maxf(texte, _largeur_mini(ctx, t))
		large = texte + g.essai + 12.0
		if colonnes * large > zone.size.x:
			icones = false
			large = texte + 10.0
		if colonnes * large > zone.size.x:
			colonnes = maxi(1, int(floor(zone.size.x / large)))
			var places := colonnes * rangs
			if libelles.size() > places:
				var reste := libelles.size() - places + 1
				libelles = libelles.slice(0, places - 1)
				libelles.append("+%d" % reste)
		large = zone.size.x / colonnes
	for i in libelles.size():
		var col := i / rangs
		var x: float = zone.end.x - (colonnes - col) * large if side == 1 else zone.position.x + col * large
		var y: float = zone.position.y + (i % rangs) * pas
		var ballon: bool = icones and not str(libelles[i]).begins_with("+")
		if ballon: _icone(ctx, ctx.contenu, "ball", Rect2(x, y + pas * .18, g.essai * .9, g.essai * .9), ctx.couleurs[side])
		var retrait: float = g.essai + 5.0 if icones else 0.0
		var texte: String = libelles[i]
		var place: float = large - retrait - 3.0
		# Nom hors norme : c'est lui qu'on abrège, jamais la minute.
		if not _tient(ctx, texte, place) and texte.contains(" "):
			var minute := texte.substr(texte.rfind(" "))
			texte = _abrege(ctx, texte.left(texte.rfind(" ")), place - _largeur_mini(ctx, minute)) + minute
		_texte(ctx, ctx.contenu, texte, Rect2(x + retrait, y, place, pas), g.essai, Charte.IVOIRE if icones else ctx.couleurs[side]).name = "RencontreEssai_%d" % side

## « Damien Arakawa » → « Arakawa ».
static func _famille(nom: String) -> String:
	if nom == ESSAI_PENALITE: return "Pénalité"
	var mots := nom.split(" ", false)
	return nom if mots.size() < 2 else " ".join(mots.slice(1))

## Largeur (unités du gabarit) au plus petit corps.
static func _largeur_mini(ctx: Dictionary, texte: String) -> float:
	return C.BOLD.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / float(ctx.m)

## Le texte tient-il dans la largeur au plus petit corps ?
static func _tient(ctx: Dictionary, texte: String, largeur: float) -> bool:
	return _largeur_mini(ctx, texte) <= largeur

## Raccourcit à la place disponible, avec un point.
static func _abrege(ctx: Dictionary, texte: String, largeur: float) -> String:
	if _tient(ctx, texte, largeur): return texte
	var court := texte
	while court.length() > 2 and not _tient(ctx, court + ".", largeur): court = court.left(court.length() - 1)
	return court + "."

## Nom sous un essai de la frise : « D. Arakawa », sinon le nom de famille, sinon sur deux lignes.
static func _lignes_nom(ctx: Dictionary, nom: String, largeur: float) -> Array:
	for forme: String in [_court(nom), _famille(nom)]:
		if _tient(ctx, forme, largeur): return [forme]
	var famille := _famille(nom)
	var coupe := maxi(famille.rfind("-"), famille.rfind(" "))
	var morceaux: Array = [famille] if coupe < 0 else [famille.left(coupe + 1).strip_edges(), famille.substr(coupe + 1)]
	return morceaux.map(func(m: String): return _abrege(ctx, m, largeur))

## « Damien Arakawa » → « D. Arakawa ».
static func _court(nom: String) -> String:
	if nom == ESSAI_PENALITE: return nom
	var mots := nom.split(" ", false)
	if mots.size() < 2: return nom
	return "%s. %s" % [mots[0].left(1), " ".join(mots.slice(1))]
## Pastilles centrées : date, lieu, et ce que le moteur publie en plus (`pastilles` remplit le flux).
static func _puces(ctx: Dictionary, y: float, h: float) -> void:
	var d: Dictionary = ctx.d
	var g: Dictionary = ctx.g
	var flux := HFlowContainer.new()
	flux.name = str(d.get("flux", "RencontrePastilles"))
	flux.alignment = FlowContainer.ALIGNMENT_CENTER
	flux.add_theme_constant_override("h_separation", roundi(10 * float(ctx.m)))
	flux.add_theme_constant_override("v_separation", roundi(6 * float(ctx.m)))
	(ctx.contenu as Control).add_child(flux)
	_place(ctx, flux, Rect2(g.x, y, g.w - 2 * g.x, h))
	var corps := maxi(12, roundi(float(g.puce) * float(ctx.m) / C.density))
	if not str(d.get("date", "")).is_empty():
		var p := Visuel._puce(str(d.date), Charte.MORAL, "calendar", corps)
		p.name = "RencontreDate"
		flux.add_child(p)
	if not str(d.get("lieu", "")).is_empty():
		var p := Visuel._puce(str(d.lieu), Charte.REPOS, str(d.get("lieu_icone", "home")), corps)
		p.name = "RencontreLieu"
		flux.add_child(p)
	if d.get("pastilles") is Callable: (d.pastilles as Callable).call(flux)

static func _num(v: Variant) -> float:
	return float(v) if v is int or v is float else -1.0

## Score après chaque essai, seulement s'il se déduit exactement (voir l'en-tête) ; [] sinon.
static func scores_exacts(essais: Array, stats: Array, score: Array) -> Array:
	if stats.size() != 2 or score.size() != 2: return []
	var valeur := [0, 0]
	for side in 2:
		if not stats[side] is Dictionary: return []
		var s: Dictionary = stats[side]
		if not (s.has("goals") and s.has("conversions") and s.has("conversionAttempts")) or int(s.goals) != 0: return []
		# Essais de pénalité nommés : 7 points à eux seuls, retirés des transformations ; non nommés, comptés comme transformés.
		var penalites := essais.filter(func(e: Dictionary): return int(e.side) == side and e.get("penalite", false) == true).size()
		var retire: int = penalites if penalites == int(s.get("penaltyTries", 0)) else 0
		var reussies := int(s.conversions) - retire
		if reussies != 0 and reussies != int(s.conversionAttempts) - retire: return []
		valeur[side] = 7 if reussies > 0 else 5
	var cumul := [0, 0]
	var sortie: Array = []
	for e: Dictionary in essais:
		cumul[int(e.side)] += 7 if e.get("penalite", false) == true else valeur[int(e.side)]
		sortie.append(cumul.duplicate())
	return sortie if cumul[0] == int(score[0]) and cumul[1] == int(score[1]) else []

## Positions voisines écartées d'au moins `pas`, sans sortir de [mini, maxi].
static func _ecarter(xs: Array, pas: float, mini_x: float, maxi_x: float) -> Array:
	var sortie := xs.duplicate()
	if sortie.is_empty(): return sortie
	var ecart := minf(pas, (maxi_x - mini_x) / maxf(1.0, sortie.size() - 1))
	for i in sortie.size():
		sortie[i] = maxf(sortie[i], mini_x if i == 0 else sortie[i - 1] + ecart)
	for i in range(sortie.size() - 1, -1, -1):
		sortie[i] = minf(sortie[i], maxi_x if i == sortie.size() - 1 else sortie[i + 1] - ecart)
	return sortie

## La frise du match : le club qui reçoit au-dessus, le visiteur au-dessous, chaque essai à sa minute.
static func _frise(ctx: Dictionary, zone: Rect2, essais: Array) -> void:
	var d: Dictionary = ctx.d
	var g: Dictionary = ctx.g
	var contenu: Control = ctx.contenu
	var fond := Control.new()
	fond.name = "RencontreFrise"
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenu.add_child(fond)
	fond.size = contenu.size
	var milieu: float = zone.position.y + zone.size.y / 2.0
	_rect(ctx, fond, Rect2(zone.position.x, zone.position.y, zone.size.x, zone.size.y / 2.0), Color(ctx.couleurs[0], .07), 14)
	_rect(ctx, fond, Rect2(zone.position.x, milieu, zone.size.x, zone.size.y / 2.0), Color(ctx.couleurs[1], .10), 14)
	for side in 2:
		var cote: Dictionary = d.dom if side == 0 else d.ext
		var y: float = zone.position.y + 6.0 if side == 0 else zone.end.y - 28.0
		_texte(ctx, fond, str(cote.get("nom", "")).to_upper(), Rect2(zone.position.x + 12, y, 420, 22), 15, ctx.couleurs[side])
	var fin := 80.0
	for e: Dictionary in essais: fin = maxf(fin, float(e.minute))
	var x0: float = zone.position.x + 40.0
	var long: float = zone.size.x - 80.0
	var pos := func(minute: float) -> float: return x0 + long * clampf(minute / fin, 0.0, 1.0)
	_rect(ctx, fond, Rect2(x0, milieu - 4, long, 8), Color(Charte.IVOIRE, .2), 999)
	_rect(ctx, fond, Rect2(pos.call(40.0) - 1.5, milieu - 9, 3, 18), Color(Charte.IVOIRE, .45))
	for minute: int in [0, 10, 20, 30, 40, 50, 60, 70, 80]:
		_texte(ctx, fond, "MT" if minute == 40 else "%d'" % minute, Rect2(pos.call(float(minute)) - 24, milieu + g.tige * .4 + 6, 48, 18), 14, Charte.DORE if minute == 40 else Charte.IVOIRE_3, HORIZONTAL_ALIGNMENT_CENTER)

	for side in 2:
		var miens: Array = essais.filter(func(e: Dictionary): return int(e.side) == side)
		var vrais: Array = miens.map(func(e: Dictionary): return pos.call(float(e.minute)))
		var places := _ecarter(vrais, g.marque, x0 - 10.0, x0 + long + 10.0)
		var large: float = g.marque
		for i in range(1, places.size()): large = minf(large, places[i] - places[i - 1])
		for i in miens.size():
			_marque(ctx, fond, miens[i], side, places[i], vrais[i], milieu, large)

	var scores := scores_exacts(essais, d.get("stats", []), d.get("score", []))
	if scores.is_empty(): return
	var vrais_x: Array = essais.map(func(e: Dictionary): return pos.call(float(e.minute)))
	var xs := _ecarter(vrais_x, 66.0, x0, x0 + long)
	for i in scores.size():
		var side := int(essais[i].side)
		var h := 28.0
		var p := _rect(ctx, fond, Rect2(xs[i] - 30, milieu - h / 2.0, 60, h), Charte.NOIR_PANNEAU, 999, Color(Charte.IVOIRE, .25))
		p.name = "RencontreScoreFil_%d" % i
		_texte(ctx, fond, str(scores[i][0]), Rect2(xs[i] - 30, milieu - h / 2.0, 25, h), 16, ctx.couleurs[0] if side == 0 else Charte.IVOIRE, HORIZONTAL_ALIGNMENT_RIGHT)
		_texte(ctx, fond, "-", Rect2(xs[i] - 5, milieu - h / 2.0, 10, h), 16, Charte.IVOIRE_2, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(ctx, fond, str(scores[i][1]), Rect2(xs[i] + 5, milieu - h / 2.0, 25, h), 16, ctx.couleurs[1] if side == 1 else Charte.IVOIRE)

## Un essai : tige jusqu'à la minute, pastille ballon, puis le visage, le nom et la minute quand le marqueur est connu.
static func _marque(ctx: Dictionary, parent: Control, essai: Dictionary, side: int, x: float, x_vrai: float, milieu: float, large: float) -> void:
	var g: Dictionary = ctx.g
	var m: float = ctx.m
	var couleur: Color = ctx.couleurs[side]
	var sens := -1.0 if side == 0 else 1.0
	var base: float = milieu + sens * (g.tige + (14.0 if side == 0 else 28.0))
	var tige := Line2D.new()
	tige.width = maxf(1.5, 2.0 * m)
	tige.default_color = Color(couleur, .65)
	tige.antialiased = true
	tige.points = PackedVector2Array([Vector2(x, base) * m, Vector2(x_vrai, milieu + sens * (18.0 if side == 0 else minf(36.0, g.tige + 26.0))) * m, Vector2(x_vrai, milieu) * m])
	parent.add_child(tige)
	var disque: float = minf(g.disque, large)
	var curseur := [base]  # tableau : une fonction anonyme ne copie que la référence, la pile avance
	var bloc := func(h: float) -> float:
		var haut: float = curseur[0] - h if side == 0 else curseur[0]
		curseur[0] += sens * h
		return haut
	var dy: float = bloc.call(disque)
	_rect(ctx, parent, Rect2(x - disque / 2.0, dy, disque, disque), couleur, 999).name = "RencontreMarque_%d" % side
	_icone(ctx, parent, "ball", Rect2(x - disque * .28, dy + disque * .22, disque * .56, disque * .56), Charte.NOIR_PANNEAU)
	bloc.call(4.0)
	var nom := str(essai.get("nom", ""))
	var minute := "%d'" % int(essai.minute)
	if nom.is_empty():
		_texte(ctx, parent, minute, Rect2(x - large / 2.0, bloc.call(g.minute * 1.2), large, g.minute * 1.2), g.minute, couleur, HORIZONTAL_ALIGNMENT_CENTER, C.EXTRA_BOLD)
		return
	var joueur: Dictionary = essai.get("joueur", {})
	# En haut, la pile monte : minute, nom puis visage ; en bas elle descend : visage, nom, minute.
	var ordre := ["minute", "nom", "visage"] if side == 0 else ["visage", "nom", "minute"]
	for piece: String in ordre:
		match piece:
			"visage":
				if joueur.is_empty(): continue
				var t: float = minf(g.visage, large)
				var vy: float = bloc.call(t)
				var rond := _rect(ctx, parent, Rect2(x - t / 2.0, vy, t, t), Charte.PANNEAU_3, 999)
				rond.name = "RencontreVisage_%d" % side
				rond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
				var image := GameSkin.portrait_lazy(int(joueur.get("portraitIndex", 0)), roundi(t * m), joueur)
				image.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rond.add_child(image)
				_place(ctx, image, Rect2(-t * .04, 0, t * 1.08, t * 1.12))
				_rect(ctx, parent, Rect2(x - t / 2.0, vy, t, t), Color.TRANSPARENT, 999, couleur, 3.0)
			"nom":
				var lignes := _lignes_nom(ctx, nom, large + 4.0)
				var haut: float = bloc.call(g.n * 1.15 * lignes.size())
				for i in lignes.size():
					_texte(ctx, parent, lignes[i], Rect2(x - large / 2.0 - 2, haut + i * g.n * 1.15, large + 4, g.n * 1.15), g.n, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_CENTER).name = "RencontreMarqueur_%d" % side
			"minute":
				_texte(ctx, parent, minute, Rect2(x - large / 2.0, bloc.call(g.minute * 1.15), large, g.minute * 1.15), g.minute, couleur, HORIZONTAL_ALIGNMENT_CENTER, C.EXTRA_BOLD)

## Lignes de statistiques publiées : [libellé, icône, valeur A, valeur B, texte A, texte B, « le moins est le mieux »].
static func _lignes_stats(d: Dictionary) -> Array:
	var sortie: Array = []
	var tries: Array = d.get("tries", [])
	if tries.size() == 2: sortie.append(["Essais", "ball", _num(tries[0]), _num(tries[1]), S.count_text(tries[0]), S.count_text(tries[1]), false])
	var stats: Array = d.get("stats", [])
	if stats.size() != 2 or not stats[0] is Dictionary or not stats[1] is Dictionary: return sortie
	# Essai de pénalité (7 points) et drop : une ligne quand il y en a, pour que les lignes fassent le score.
	for item: Array in [["Dont essais de pénalité", "ball", "penaltyTries"], ["Drops réussis", "target", "drops"]]:
		var comptes: Array = [int(stats[0].get(item[2], 0)), int(stats[1].get(item[2], 0))]
		if comptes[0] + comptes[1] > 0: sortie.append([item[0], item[1], float(comptes[0]), float(comptes[1]), str(comptes[0]), str(comptes[1]), false])
	for item: Array in [["Transformations", "target", "conversions", "conversionAttempts"], ["Tirs de pénalité", "target", "goals", "goalAttempts"], ["Mêlées conservées", "people", "scrumsWon", "scrums"], ["Touches conservées", "arrow", "lineoutsWon", "lineouts"], ["Pénalités concédées", "warning", "penalties", ""], ["Cartons jaunes", "warning", "yellows", ""]]:
		var valeurs: Array = []
		var textes: Array = []
		for side in 2:
			# Essai de pénalité (penaltyTries) : 7 points sans tentative, retiré des transformations affichées.
			# Drops (drops, dropAttempts) : comptés avec les buts du moteur, retirés des tirs de pénalité affichés.
			var retire: Array = [0, 0]
			if item[2] == "conversions":
				var pt := int(stats[side].get("penaltyTries", 0))
				retire = [pt, pt]
			elif item[2] == "goals":
				retire = [int(stats[side].get("drops", 0)), int(stats[side].get("dropAttempts", 0))]
			var lues: Array = []
			var rang := 0
			for cle: String in [item[2], item[3]]:
				if cle.is_empty(): continue
				var v: Variant = stats[side].get(cle)
				if int(retire[rang]) > 0 and (v is int or v is float): v = int(v) - int(retire[rang])
				rang += 1
				lues.append(v)
			valeurs.append(_num(lues[0]))
			textes.append(" / ".join(lues.map(func(v: Variant): return S.count_text(v))))
		sortie.append([item[0], item[1], valeurs[0], valeurs[1], textes[0], textes[1], item[3].is_empty()])
	return sortie

## Barres face à face sur deux colonnes ; barre pleine = qui a dominé.
static func _stats(ctx: Dictionary, y: float, lignes: Array) -> void:
	var g: Dictionary = ctx.g
	var contenu: Control = ctx.contenu
	var bloc := Control.new()
	bloc.name = "RencontreStats"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenu.add_child(bloc)
	bloc.size = contenu.size
	var colonne: float = (g.w - 2 * g.x - 44.0) / 2.0
	var rangs := ceili(lignes.size() / 2.0)
	for i in lignes.size():
		var ligne: Array = lignes[i]
		var x: float = g.x + (colonne + 44.0) * (i / maxi(1, rangs))
		var ry: float = y + (i % maxi(1, rangs)) * g.ligne
		_rect(ctx, bloc, Rect2(x, ry, colonne, 1.4), Color(Charte.IVOIRE, .1))
		var a: float = ligne[2]
		var b: float = ligne[3]
		var gagnant := -1
		if a >= 0 and b >= 0 and a != b: gagnant = 0 if (a < b if ligne[6] else a > b) else 1
		var barre: float = (colonne - 2 * g.col_v - g.col_l) / 2.0
		var haut: float = maxf(8.0, g.ligne * .27)
		var by: float = ry + (g.ligne - haut) / 2.0
		for side in 2:
			var couleur: Color = ctx.couleurs[side]
			var vx: float = x if side == 0 else x + colonne - g.col_v
			_texte(ctx, bloc, ligne[4 + side], Rect2(vx, ry, g.col_v, g.ligne), g.valeur, couleur if gagnant == side else Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT, C.EXTRA_BOLD)
			var bx: float = x + g.col_v if side == 0 else x + colonne - g.col_v - barre
			_rect(ctx, bloc, Rect2(bx, by, barre, haut), Color(Charte.IVOIRE, .07), 999)
			var valeur: float = a if side == 0 else b
			if valeur > 0:
				var w: float = barre * valeur / maxf(1.0, maxf(a, b))
				_rect(ctx, bloc, Rect2(bx + barre - w if side == 0 else bx, by, w, haut), couleur if gagnant == side else Color.TRANSPARENT, 999, Color.TRANSPARENT if gagnant == side else couleur)
		var libelle := str(ligne[0]).to_upper()
		var lw := minf(_largeur(ctx, libelle, g.libelle), g.col_l - 22.0)
		var lx: float = x + colonne / 2.0 - (lw + 22.0) / 2.0
		_icone(ctx, bloc, ligne[1], Rect2(lx, ry + (g.ligne - 16) / 2.0, 16, 16), Charte.IVOIRE_2)
		_texte(ctx, bloc, libelle, Rect2(lx + 21, ry, lw + 4, g.ligne), g.libelle, Charte.IVOIRE)
