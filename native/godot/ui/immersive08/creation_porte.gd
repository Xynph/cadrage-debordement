extends RefCounted
## Étape Club : deux portes (maquette C choisie par Léo, captures/nuit-20261207/creer-club/C.png).
## « Reprendre un club » (par défaut) : l'écran habituel. « + Créer mon club » : à gauche le panneau « Ton club » (blason
## et maillots encore à dessiner, nom, club dont on prend la place, Trésorerie, Joueurs, Rival, « Dessiner mon club »),
## à droite la liste des clubs de l'étape (colonne « La place de »). « Dessiner mon club » ouvre l'écran Identité
## (creation_club.gd) sur ce club et ce nom ; « Fonder » y mène à l'étape Carrière, et `_create` envoie `clubCree`
## seulement depuis cette porte. Le brouillon (`management_ui.club_cree`) reste quand on change de porte.
## Le moteur refuse le club créé en sélectionneur seul et avec un défi : porte Créer = rôle « Sélection seule » grisé,
## défis masqués.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Kit = preload("res://ui/creation_options/kit.gd")
const President = preload("res://ui/creation_options/president_word.gd")

## Clé de `management_ui` : « creer » quand la porte Créer est ouverte ; absente = Reprendre.
const PORTE := "creation_porte"

static func _cadre() -> GDScript: return load("res://ui/immersive08/creation_club.gd")
static func _lignes() -> GDScript: return load("res://ui/creation_lignes.gd")
static func _canvas() -> GDScript: return load("res://ui/immersive08/creation_canvas.gd")
static func _entry() -> GDScript: return load("res://ui/entry_screens.gd")

static func creer(app: Control) -> bool:
	return str(app.management_ui.get(PORTE, "")) == "creer"

## Champ `clubCree` à envoyer avec `new_career` : celui du brouillon depuis la porte Créer, {} sinon.
static func champ(app: Control, club_id: int, role: String) -> Dictionary:
	if not creer(app) or role == "nation": return {}
	var p: Dictionary = _cadre().payload(app)
	return p if not p.is_empty() and int(p.clubId) == club_id else {}

static func ouvrir(app: Control, porte: String) -> void:
	if porte == "creer": app.management_ui[PORTE] = "creer"
	else: app.management_ui.erase(PORTE)
	app.management_ui.erase(_canvas().FORMAT)
	app._render(false)

## Bascule à deux pilules : la porte ouverte en aplat crème.
static func bascule(app: Control) -> Control:
	var cadre := PanelContainer.new()
	cadre.name = "CreationPortes"
	var s := StyleBoxFlat.new()
	s.bg_color = Charte.ENCRE
	s.border_color = Charte.PANNEAU_3
	s.set_border_width_all(1)
	s.set_corner_radius_all(Charte.RAYON_PILULE)
	s.set_content_margin_all(C.px(3))
	cadre.add_theme_stylebox_override("panel", s)
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rang := C.h(4)
	cadre.add_child(rang)
	var occupe: bool = app.waiting and app.last_command == "new_career"
	for p: Array in [["reprendre", "Reprendre un club"], ["creer", "+  Créer mon club"]]:
		var actif: bool = creer(app) == (p[0] == "creer")
		var b := Button.new()
		b.name = "CreationPorte_" + p[0]
		b.text = str(p[1]).to_upper()
		b.toggle_mode = true
		b.button_pressed = actif
		b.disabled = occupe
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.set_meta("immersive_style_applied", true)
		b.add_theme_font_override("font", Charte.TITRE_EXTRA)
		b.add_theme_font_size_override("font_size", C.font_px(24))
		# Hauteur du champ de recherche voisin : l'en-tête de l'étape garde sa hauteur.
		b.custom_minimum_size = Vector2(C.px(330), maxi(25, C.px(C.reach(36))))
		for look in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			var f := StyleBoxFlat.new()
			# Porte ouverte en aplat crème (onglet de la charte §7.1 ; l'or reste à l'action principale).
			f.bg_color = C.IVORY if actif else (Charte.PANNEAU_2 if look in ["hover", "hover_pressed"] else Color.TRANSPARENT)
			f.set_corner_radius_all(Charte.RAYON_PILULE)
			f.content_margin_left = C.px(24)
			f.content_margin_right = C.px(24)
			if look == "focus":
				f.bg_color = Color.TRANSPARENT
				f.border_color = Charte.IVOIRE
				f.set_border_width_all(2)
			b.add_theme_stylebox_override(look, f)
		var encre: Color = Charte.PANNEAU if actif else Charte.IVOIRE
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]: b.add_theme_color_override(k, encre)
		b.accessibility_description = "Sélectionné" if actif else ""
		var cle: String = p[0]
		b.pressed.connect(func():
			if creer(app) == (cle == "creer"):
				b.set_pressed_no_signal(true)
				return
			ouvrir(app, cle))
		rang.add_child(b)
	return cadre

## « Dessiner mon club » : l'écran Identité s'ouvre sur le club choisi (place déjà prise) et le nom saisi.
static func dessiner(app: Control, ctx: Dictionary) -> void:
	var selected: Dictionary = ctx.get("selected", {})
	if selected.is_empty(): return
	var e: Dictionary = _cadre().etat(app)
	if int(e.clubId) != int(selected.id): _cadre().changer(app, "clubId", int(selected.id))
	e.erase("fonde")
	e.propose = true
	e.pays = _entry()._creation_country(selected)
	e.division = str(selected.get("division", ""))
	e.montrer = true
	e.onglet = "identite"
	app.management_ui[_entry().CREATION_STEP] = _cadre().ETAPE
	app._render()

# ================================================================ panneau « Ton club »

static func panneau(app: Control, row: HBoxContainer, ctx: Dictionary, screen: Vector2i) -> void:
	var selected: Dictionary = ctx.selected
	var e: Dictionary = _cadre().etat(app)
	# La place choisie dans la liste est celle du club créé (le nom se contrôle contre les autres clubs).
	if not selected.is_empty() and int(e.clubId) != int(selected.id): _cadre().changer(app, "clubId", int(selected.id))
	var compacte := screen.y <= 720
	var cadre := PanelContainer.new()
	cadre.name = "CreationPorteCreer"
	var s := StyleBoxFlat.new()
	s.bg_color = Charte.PANNEAU
	s.border_color = Charte.OR
	s.set_border_width_all(maxi(1, C.px(3)))
	s.set_corner_radius_all(Charte.RAYON_PANNEAU)
	s.content_margin_left = C.px(30)
	s.content_margin_right = C.px(30)
	s.content_margin_top = C.px(22)
	s.content_margin_bottom = C.px(22)
	cadre.add_theme_stylebox_override("panel", s)
	cadre.custom_minimum_size.x = roundf(screen.x * .2375)
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(cadre)
	var col := C.v(10 if compacte else 14)
	cadre.add_child(col)
	col.add_child(_lignes()._caps("Ton club", 17))
	var ecu := Pointilles.new()
	ecu.name = "CreationPorteBlason"
	ecu.forme = "blason"
	ecu.custom_minimum_size.y = C.px(80)
	C.fill(ecu, true, 1.4)
	col.add_child(ecu)
	col.add_child(_champ_nom(app, ctx))
	var maillots := C.h(10)
	maillots.name = "CreationPorteMaillots"
	C.fill(maillots, true, 1.0)
	col.add_child(maillots)
	for jeu in ["Domicile", "Extérieur", "Alternatif"]:
		var m := C.v(4)
		C.fill(m, true)
		maillots.add_child(m)
		var dessin := Pointilles.new()
		dessin.forme = "maillot"
		dessin.custom_minimum_size.y = C.px(50)
		C.fill(dessin, true)
		m.add_child(dessin)
		var l: Label = _lignes()._caps(jeu, 17, Charte.IVOIRE_3)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m.add_child(l)
	col.add_child(_lignes()._caps("Prend la place de", 17))
	col.add_child(_carte(app, ctx))
	col.add_child(_chiffres(app, selected))
	var occupe: bool = app.waiting and app.last_command not in ["club_preview", "start_challenges"]
	var texte := "Dessiner mon club  →" if not selected.is_empty() else "Choisis un club"
	var go: Button = _lignes()._bouton_or(texte.to_upper() if not selected.is_empty() else texte, func(): dessiner(app, ctx), "CreationPorteDessiner", not selected.is_empty() and not occupe, 26)
	col.add_child(go)
	col.add_child(_gabi())

static func _champ_nom(app: Control, ctx: Dictionary) -> LineEdit:
	var champ := LineEdit.new()
	champ.name = "CreationPorteNom"
	champ.placeholder_text = "Nom du club"
	champ.text = str(_cadre().etat(app).nom)
	champ.max_length = int(_cadre().LIMITES.nom[1])
	champ.accessibility_name = "Nom du club"
	champ.add_theme_font_override("font", C.BODY)
	champ.add_theme_font_size_override("font_size", C.font_px(28))
	champ.add_theme_color_override("font_color", Charte.IVOIRE)
	champ.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_3)
	champ.add_theme_color_override("caret_color", Charte.OR)
	champ.custom_minimum_size.y = maxi(28, C.px(C.reach(64)))
	_liser(app, champ)
	champ.text_changed.connect(func(t: String):
		_cadre().changer(app, "nom", t)
		_liser(app, champ))
	champ.text_submitted.connect(func(_t: String): dessiner(app, ctx))
	return champ

## Liseré doré ; rouge si le moteur refuserait ce nom (déjà porté, trop court, signes refusés).
static func _liser(app: Control, champ: LineEdit) -> void:
	var valide: bool = champ.text.strip_edges().is_empty() or _cadre().champ_valide(app, "nom")
	for look in ["normal", "focus", "read_only"]:
		var f := StyleBoxFlat.new()
		f.bg_color = Color(Charte.OR, .07)
		f.border_color = Charte.OR if valide else Charte.PERTE
		f.set_border_width_all(maxi(1, C.px(3 if look == "focus" else 2)))
		f.set_corner_radius_all(Charte.RAYON_PETIT)
		f.content_margin_left = C.px(20)
		f.content_margin_right = C.px(20)
		champ.add_theme_stylebox_override(look, f)

static func _carte(app: Control, ctx: Dictionary) -> Control:
	var selected: Dictionary = ctx.selected
	var carte := PanelContainer.new()
	carte.name = "CreationPorteCarte"
	var s := StyleBoxFlat.new()
	s.bg_color = Charte.SELECTION
	s.set_corner_radius_all(Charte.RAYON_PETIT)
	s.content_margin_left = C.px(18)
	s.content_margin_right = C.px(18)
	s.content_margin_top = C.px(10)
	s.content_margin_bottom = C.px(10)
	carte.add_theme_stylebox_override("panel", s)
	var rang := C.h(14)
	carte.add_child(rang)
	if selected.is_empty():
		var vide: Label = _lignes()._t("—", 26, Charte.IVOIRE_3, 800)
		vide.name = "CreationPorteCarteNom"
		rang.add_child(vide)
		return carte
	var ecusson: Control = _entry()._creation_crest(selected, C.px(52), str(ctx.get("preferred", "base")) == "base")
	ecusson.tooltip_text = ""
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(_lignes()._centrer(ecusson))
	var noms := C.v(0)
	C.fill(noms)
	_lignes()._centrer(noms)
	rang.add_child(noms)
	var nom: Label = _lignes()._t(G.club_name(selected).to_upper(), 30, Charte.IVOIRE, 400)
	nom.name = "CreationPorteCarteNom"
	nom.add_theme_font_override("font", Charte.TITRE_FICHE)
	nom.clip_text = true
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	noms.add_child(nom)
	var division := str(selected.get("division", ""))
	var identite: Dictionary = _entry()._competition_identity(app, division)
	var parts := PackedStringArray()
	for part in [str(selected.get("city", "")).strip_edges(), str(identite.get("shortName", identite.get("name", ""))).strip_edges()]:
		if not part.is_empty(): parts.append(part)
	var lieu: Label = _lignes()._t(" · ".join(parts), 17, Charte.IVOIRE_2, 600)
	lieu.clip_text = true
	lieu.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	noms.add_child(lieu)
	return carte

## Trésorerie, joueurs et rival repris (catalogue de création et aperçu moteur ; absent = « — »).
static func _chiffres(app: Control, selected: Dictionary) -> Control:
	var rang := C.h(12)
	rang.name = "CreationPorteChiffres"
	var rival := ""
	var attente := false
	if not selected.is_empty():
		var data := Kit.preview(app, int(selected.id))
		attente = data.is_empty() and Kit.preview_state(app, int(selected.id)) == "pending"
		var rivaux: Array = data.get("rivals", []) if data.get("rivals") is Array else []
		for r: Variant in rivaux:
			if not r is Dictionary: continue
			var autre := Kit.club_by_id(app, int(r.get("id", -1)))
			rival = str(autre.get("city", "")).strip_edges()
			if rival.is_empty(): rival = Kit.club_name(app, int(r.get("id", -1)), str(r.get("name", "")))
			break
	var joueurs: int = _canvas()._joueurs(selected) if not selected.is_empty() else 0
	var cases := [
		["tresorerie", "Trésorerie", President.millions(float(selected.cashMillions)) if selected.has("cashMillions") else "—", Charte.GAIN],
		["joueurs", "Joueurs", str(joueurs) if joueurs > 0 else "—", Charte.OR],
		["rival", "Rival", rival if not rival.is_empty() else ("" if attente else "—"), Charte.INTENSIF],
	]
	for c: Array in cases:
		var bloc := C.v(2)
		bloc.name = "CreationPorteChiffre_" + c[0]
		C.fill(bloc, false, 1.3 if c[0] == "rival" else 1.0)
		rang.add_child(bloc)
		bloc.add_child(_lignes()._caps(c[1], 17, Charte.IVOIRE_3))
		if c[0] == "rival" and attente:
			bloc.add_child(Kit.ghost(90, 24))
			continue
		var valeur: Label = _lignes()._t(str(c[2]), 36, c[3] if str(c[2]) != "—" else Charte.IVOIRE_3, 800)
		valeur.name = "Valeur"
		valeur.add_theme_font_override("font", Charte.TITRE_EXTRA)
		if c[0] == "rival":
			# Un rival sans ville porte un nom long : deux lignes plus petites plutôt qu'une coupe.
			if str(c[2]).length() > 10:
				valeur.add_theme_font_size_override("font_size", C.font_px(26))
				valeur.add_theme_constant_override("line_spacing", -C.px(4))
			# Sans rognage : un libellé rogné à retour automatique garde une hauteur nulle.
			valeur.clip_text = false
			valeur.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			valeur.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			valeur.clip_text = true
			valeur.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bloc.add_child(valeur)
	return rang

static func _gabi() -> Control:
	var rang := C.h(0)
	rang.name = "CreationPorteGabi"
	var medaillon: Control = _canvas().Medaillon.new()
	medaillon.custom_minimum_size = Vector2.ONE * C.px(64)
	medaillon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medaillon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(medaillon)
	var visage := _canvas().PORTRAIT.new() as TextureRect
	medaillon.disc.add_child(visage)
	visage.set_context("territoire")
	var bulle: Control = _lignes().bulle("On part d’une page blanche ?", "CreationPorteGabiTexte", 18)
	bulle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	(bulle.find_child("CreationPorteGabiTexte", true, false) as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
	rang.add_child(bulle)
	return rang

## Blason ou maillot encore à dessiner : contour doré en pointillés (et « ? » dans le blason), à la taille de la case.
class Pointilles extends Control:
	var forme := "blason"
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var ratio := .8 if forme == "blason" else 1.05
		var h := minf(size.y, size.x / ratio) * (1.0 if forme == "blason" else .78)
		var w := h * ratio
		var o := Vector2((size.x - w) / 2.0, (size.y - h) / 2.0)
		var pts := PackedVector2Array()
		if forme == "blason":
			for p: Vector2 in [Vector2(.04, .03), Vector2(.5, 0), Vector2(.96, .03), Vector2(.96, .52)]: pts.append(p)
			for i in range(1, 13): pts.append(_bezier(Vector2(.96, .52), Vector2(.96, .82), Vector2(.5, 1), i / 12.0))
			for i in range(1, 13): pts.append(_bezier(Vector2(.5, 1), Vector2(.04, .82), Vector2(.04, .52), i / 12.0))
			pts.append(Vector2(.04, .03))
		else:
			for p: Vector2 in [Vector2(.36, 0), Vector2(.5, .1), Vector2(.64, 0), Vector2(.9, .1), Vector2(1, .38), Vector2(.82, .45), Vector2(.79, .34),
				Vector2(.79, 1), Vector2(.21, 1), Vector2(.21, .34), Vector2(.18, .45), Vector2(0, .38), Vector2(.1, .1), Vector2(.36, 0)]: pts.append(p)
		for i in pts.size(): pts[i] = o + Vector2(pts[i].x * w, pts[i].y * h)
		var epais := maxf(1.5, h * (.035 if forme == "blason" else .022))
		_pointilles(pts, Color(Charte.OR, .95 if forme == "blason" else .75), epais, epais * 2.6, epais * 1.6)
		if forme == "blason":
			var police: Font = Charte.TITRE_EXTRA
			var corps := roundi(h * .46)
			var t := police.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, corps)
			draw_string(police, o + Vector2((w - t.x) / 2.0, h * .44 + police.get_ascent(corps) * .5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Charte.OR)
	static func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
		return a.lerp(b, t).lerp(b.lerp(c, t), t)
	func _pointilles(pts: PackedVector2Array, couleur: Color, epais: float, tiret: float, vide: float) -> void:
		var reste := tiret
		var plein := true
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var long := a.distance_to(b)
			var fait := 0.0
			while fait < long:
				var pas := minf(reste, long - fait)
				var p0 := a.lerp(b, fait / long)
				var p1 := a.lerp(b, (fait + pas) / long)
				if plein: draw_line(p0, p1, couleur, epais, true)
				fait += pas
				reste -= pas
				if reste <= .001:
					plein = not plein
					reste = tiret if plein else vide
