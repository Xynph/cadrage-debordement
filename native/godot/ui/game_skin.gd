extends RefCounted

const T = preload("res://theme.gd")
const Knowledge = preload("res://ui/player_knowledge_text.gd")
const POTENTIAL_COLOR = Knowledge.POTENTIAL_COLOR
const W = preload("res://visual_widgets.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const Art = preload("res://ui/art_widgets.gd")
# Jetons communs du bureau du manager : seule source des couleurs d'encre et d'or.
# carnet_skin.gd (papier clair) et contextual/skin.gd (salles du club) les reprennent.
## Depuis la charte finale, ces noms pointent sur les jetons de `Charte` (ui/charte.gd), seule source des couleurs.
const Charte = preload("res://ui/charte.gd")
const Accord = preload("res://ui/accord.gd")
const Blason = preload("res://ui/blason.gd")
const Visages = preload("res://ui/visages.gd")
const BG = Charte.FOND
const PANEL = Charte.PANNEAU
const LINE = Charte.FILET
const INK = Charte.IVOIRE
const MUTED = Charte.IVOIRE_2
const GOLD = Charte.OR
## Or lisible sur papier clair uniquement (carnet) ; sur fond sombre, toujours GOLD.
const PAPER_GOLD = Charte.OR_ENCRE
const GOOD = Charte.V
## Trois rayons d'angle seulement (charte) : pastilles et cases, cartes, panneaux. Boutons et onglets : pilule.
const RADIUS_CHIP := Charte.RAYON_PETIT
const RADIUS_CONTROL := Charte.RAYON_CARTE
const RADIUS_PANEL := Charte.RAYON_PANNEAU
const RADII := {"chip": RADIUS_CHIP, "control": RADIUS_CONTROL, "panel": RADIUS_PANEL}
# Assez large pour un groupe pro entier (60 photos de 512 px) : plus petit, le cache
# se renouvelle à chaque ouverture de l'effectif. Les plus anciens partent en premier (LRU).
const PACK_TEXTURES := 128
static var textures: Dictionary = {}

# Dense carnet scale: explicit legacy sizes keep their role, without enlarging
# every heading and number into a second page at native desktop resolutions.
static func reading_size(requested: int) -> int:
	if requested >= 44: return 26
	if requested >= 34: return 20
	if requested >= 27: return 18
	if requested >= 23: return 16
	if requested >= 18: return 13
	if requested >= 15: return 12
	return mini(requested, 12)

## Rayon d'angle d'un rôle : "chip" (6), "control" (12, cartes) ou "panel" (18).
## Exemple : `G.radius("panel")` vaut 18 ; un rôle inconnu prend le rayon des cartes.
static func radius(kind: String) -> int:
	return int(RADII.get(kind, RADIUS_CONTROL))

## Fond à angles communs, seul point d'entrée des habillages pour T.box.
## Exemple : `G.box(G.PANEL, "panel", G.LINE)`.
static func box(color: Color, kind: String = "control", border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	return T.box(color, radius(kind), border)

static func label(text: Variant, size: int = 14, color: Color = INK, title: bool = false) -> Label:
	var l := Label.new()
	l.text = Accord.texte(str(text))
	l.add_theme_font_size_override("font_size", reading_size(size))
	l.add_theme_color_override("font_color", color)
	if title: l.add_theme_font_override("font", T.DISPLAY)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrap(text: Variant, size: int = 14, color: Color = MUTED) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, callback: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 32
	b.add_theme_font_size_override("font_size", 14)
	# Charte : pilule. Principal = aplat doré, texte PANNEAU ; secondaire = pilule du thème (contour FILET sur le
	# sombre, T.make ; papier clair, T.paper).
	if primary:
		b.add_theme_stylebox_override("normal", T.pilule(Charte.OR))
		b.add_theme_stylebox_override("hover", T.pilule(Charte.OR_VIF))
		b.add_theme_stylebox_override("pressed", T.pilule(Charte.OR.darkened(.15)))
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(key, Charte.PANNEAU)
	b.pressed.connect(callback)
	return b

static func h(gap: int = 6) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation", mini(gap, 8))
	return c

static func nav_button(text:String,callback:Callable,accent:Color,selected:bool,chapter:String="") -> Button:
	var b:=button(text,callback)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y=30
	b.add_theme_font_size_override("font_size",13)
	# Entrée de menu (charte) : pilule ; active = aplat crème, texte PANNEAU ; les autres sans fond, survol PANNEAU_2.
	# La couleur du club (`accent`) n'habille plus le menu.
	var normal:=T.pilule(Charte.CREME if selected else Color.TRANSPARENT)
	normal.content_margin_top=4
	normal.content_margin_bottom=4
	normal.content_margin_left=34 if not chapter.is_empty() else 12
	b.add_theme_stylebox_override("normal",normal)
	var hover:=normal.duplicate()
	if not selected: hover.bg_color=Charte.PANNEAU_2
	b.add_theme_stylebox_override("hover",hover)
	var pressed:=normal.duplicate()
	if not selected: pressed.bg_color=Charte.PANNEAU_3
	b.add_theme_stylebox_override("pressed",pressed)
	var focus:=T.pilule(Color.TRANSPARENT,Charte.OR)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	b.add_theme_stylebox_override("focus",focus)
	var ink:=Charte.PANNEAU if selected else MUTED
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:b.add_theme_color_override(state,ink)
	if not chapter.is_empty():
		var icon:=Art.glyph(chapter,ink,18)
		icon.name="ChapterIcon"
		b.add_child(icon)
		icon.position=Vector2(10,5)
		b.resized.connect(func():icon.position=Vector2(10,(b.size.y-18)*.5))
		b.set_meta("art_icon",icon)
	return b

static func v(gap: int = 6) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", mini(gap, 8))
	return c

static func fill(c: Control, vertical: bool = false, ratio: float = 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if vertical: c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c

static func margin(padding: int = 8) -> MarginContainer:
	var m := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + edge, padding)
	return m

static func panel(parent: Node, ratio: float = 1.0, color: Color = PANEL) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = ratio
	# Panneau de la charte : sans bordure, rayon 18, ombre des jetons.
	p.add_theme_stylebox_override("panel",Charte.ombrer(box(color,"panel"),Charte.RAYON_PANNEAU))
	parent.add_child(p)
	var m := margin(4)
	p.add_child(m)
	var c := v()
	m.add_child(c)
	return c

static func section(title: String, subtitle: String = "") -> VBoxContainer:
	var c := v(3)
	c.add_child(label(title, 23, INK, true))
	if not subtitle.is_empty(): c.add_child(label(subtitle, 12, MUTED))
	return c

static func separator() -> HSeparator:
	var s := HSeparator.new()
	s.modulate = LINE
	return s

static func metric(number: Variant, caption: String, color: Color = INK) -> VBoxContainer:
	var c := v(0)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(label(number, 37, color, true))
	c.add_child(label(caption.to_upper(), 12, MUTED))
	return c

static func n(number: Variant) -> String:
	return str(int(number)) if number is float or number is int else str(number)

static func euros(amount: Variant) -> String:
	var value := int(amount) if amount != null else 0
	var digits := str(absi(value))
	var formatted := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0: formatted += " "
		formatted += digits[i]
	return ("−" if value < 0 else "") + formatted + " €"

static func identity(club: Dictionary) -> Dictionary:
	return club.get("presentation", club) if club.get("presentation") is Dictionary else club

## Équipe du manager : son club ; sans club, le jour du match de sa sélection, la nation dirigée ; {} sinon.
static func equipe_dirigee(model: Dictionary) -> Dictionary:
	if model.get("club") is Dictionary: return model.club
	var next: Variant = model.get("next")
	if not next is Dictionary: return {}
	var cote: Variant = next.get("away" if load("res://ui/amicaux.gd").cote_nous(model, next) == 1 else "home")
	return cote if cote is Dictionary else {}

static func club_name(club: Dictionary) -> String:
	return str(identity(club).get("name", club.get("name", "—")))

static func club_abbr(club: Dictionary) -> String:
	return str(identity(club).get("abbr", "XV"))

## `seuil_initiales` : corps (px) sous lequel les initiales sont masquées (11 par défaut ; plus bas pour les écrans de transfert).
static func crest(club: Dictionary, width: int = 56, seuil_initiales: float = 11.0) -> Control:
	var c := identity(club)
	# Nation (match de la sélection joué avec les écrans du club) : son drapeau à la place de l'écusson.
	if not str(c.get("flagCode", "")).is_empty(): return load("res://ui/international_view.gd").nation_badge(c, width)
	# Club créé (clé `blason`, absente des clubs existants) : blason dessiné par ui/blason.gd, avant tout pack.
	if c.get("blason") is Dictionary: return Blason.controle(c.blason, width)
	var provided := _pack_texture(str(c.get("logoPath", club.get("logoPath", "")))) != null
	var texture := crest_texture(club)
	if texture != null:
		var image := TextureRect.new()
		image.texture = texture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(width, width)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.tooltip_text = "Blason du fichier personnalisé" if provided else "Blason de Rugby Legacy 27"
		return image
	# Sans blason : écusson de la banque d'images aux couleurs du club, initiales dessus.
	var recolore: Control = load("res://ui/tenue_club.gd").ecusson(club, width, seuil_initiales)
	if recolore != null:
		recolore.custom_minimum_size = Vector2(width, width)
		recolore.tooltip_text = "Blason de Rugby Legacy 27"
		return recolore
	var w := W.new()
	w.initials = str(c.get("abbr", "XV"))
	w.accent = Color(c.get("color", "#b94850"))
	w.custom_minimum_size = Vector2(width, width)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return w

## Blason des surfaces 3D (stade, salles) : blason du pack > écusson officiel du championnat > écusson recoloré
## aux couleurs et initiales du club. Ce dernier est le rendu exact de crest() (même code que l'interface : shader
## de recoloration et initiales), dessiné hors écran dans une SubViewport gardée sous la racine, une par club.
const CREST_RENDER_SIZE := 256
static var _crest_renders: Node

static func crest_surface_texture(club: Dictionary) -> Texture2D:
	var real := crest_texture(club)
	if real != null: return real
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return null
	if not is_instance_valid(_crest_renders):
		_crest_renders = Node.new()
		_crest_renders.name = "ClubCrestRenders"
		tree.root.add_child.call_deferred(_crest_renders)
	var c := identity(club)
	var key := JSON.stringify([c.get("slug", ""), c.get("name", club.get("name", "")), c.get("abbr", ""), str(c.get("color", club.get("color", ""))), str(c.get("color2", ""))])
	for existing in _crest_renders.get_children():
		if existing.get_meta("crest_key", "") == key: return (existing as SubViewport).get_texture()
	var viewport := SubViewport.new()
	viewport.name = "ClubCrestRender"
	viewport.set_meta("crest_key", key)
	viewport.size = Vector2i(CREST_RENDER_SIZE, CREST_RENDER_SIZE)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Un rendu à l'entrée dans l'arbre, un autre une fois les initiales réglées (leur visibilité est différée).
	viewport.tree_entered.connect(func() -> void:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		viewport.set_deferred("render_target_update_mode", SubViewport.UPDATE_ONCE))
	var shown := crest(club, CREST_RENDER_SIZE)
	shown.position = Vector2.ZERO
	shown.size = Vector2(CREST_RENDER_SIZE, CREST_RENDER_SIZE)
	viewport.add_child(shown)
	_crest_renders.add_child(viewport)
	return viewport.get_texture()

## Contrôle d'interface dont une texture de surface est le rendu (null pour un blason de pack ou officiel).
static func crest_render_control(texture: Texture2D) -> Control:
	if not texture is ViewportTexture or not is_instance_valid(_crest_renders): return null
	for viewport in _crest_renders.get_children():
		if (viewport as SubViewport).get_texture() == texture and viewport.get_child_count() > 0: return viewport.get_child(0) as Control
	return null

## Blason réel du club : celui du pack actif, sinon l'écusson officiel du championnat ; null sinon.
static func crest_texture(club: Dictionary) -> Texture2D:
	var c := identity(club)
	if c.get("blason") is Dictionary: return Blason.texture(c.blason, CREST_RENDER_SIZE)
	var texture := _pack_texture(str(c.get("logoPath", club.get("logoPath", ""))))
	if texture != null: return texture
	var slug := str(c.get("slug", ""))
	var badge := "res://art/pacific/badges/%s.svg" % slug if slug.begins_with("srp-") else "res://art/japan/badges/%s.svg" % slug if slug.begins_with("jlo-") else "res://art/nationale/badges/%s.svg" % slug if slug.begins_with("nat-") else "res://art/champ/badges/%s.svg" % slug if slug.begins_with("champ-") else ""
	if not badge.is_empty() and ResourceLoader.exists(badge): return load(badge) as Texture2D
	return null

static func _pack_texture(path: String) -> Texture2D:
	if path.is_empty() or not path.is_absolute_path() or not FileAccess.file_exists(path): return null
	if textures.has(path):
		var known: Texture2D = textures[path]
		textures.erase(path)
		textures[path] = known
		return known
	var image := Image.new()
	if image.load(path) != OK: return null
	var longest := maxi(image.get_width(), image.get_height())
	if longest > 512:
		var ratio := 512.0 / longest
		image.resize(maxi(1, roundi(image.get_width() * ratio)), maxi(1, roundi(image.get_height() * ratio)), Image.INTERPOLATE_LANCZOS)
	var texture := ImageTexture.create_from_image(image)
	if textures.size() >= PACK_TEXTURES: textures.erase(textures.keys()[0])
	textures[path] = texture
	return texture

## Photo de pack recadrée sur le visage pour une case carrée (ui/recadrage_visage.gd) ; null sans photo.
static var portrait_textures: Dictionary = {}

static func _pack_portrait_texture(path: String) -> Texture2D:
	if portrait_textures.has(path):
		var known: Texture2D = portrait_textures[path]
		portrait_textures.erase(path)
		portrait_textures[path] = known
		return known
	var photo := _pack_texture(path)
	if photo == null: return null
	var zone: Rect2 = preload("res://ui/recadrage_visage.gd").region(path, photo.get_image())
	var texture: Texture2D = photo
	if zone != Rect2(0, 0, 1, 1):
		var atlas := AtlasTexture.new()
		atlas.atlas = photo
		var taille := photo.get_size()
		atlas.region = Rect2(zone.position * taille, zone.size * taille)
		atlas.filter_clip = true
		texture = atlas
	if portrait_textures.size() >= PACK_TEXTURES: portrait_textures.erase(portrait_textures.keys()[0])
	portrait_textures[path] = texture
	return texture

static func portrait(index: int, width: int = 60, player: Dictionary = {}) -> TextureRect:
	var r := _portrait_rect(width, player)
	fill_portrait(r, index, player)
	return r

static func _portrait_rect(width: int, player: Dictionary) -> TextureRect:
	var r := TextureRect.new()
	var caption := str(player.get("name", "Portrait"))
	r.tooltip_text = caption if not caption.is_empty() else "Portrait"
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(width, width)
	return r

static func _pack_path(player: Dictionary) -> String:
	return Visages.photo(player)

## Apparence demandée à la source commune (ui/visages.gd) : la même personne a le même visage sur tous les écrans.
## Applique la photo du pack, sinon le visage composé, sinon la planche
## éditoriale, sinon l'initiale. Même résultat qu'un portrait créé d'un coup.
static func fill_portrait(r: TextureRect, index: int, player: Dictionary) -> void:
	player = Visages.de(player)
	r.set_meta("visage", [str(player.get("id", "")), Visages.dessin(player)])
	var caption := str(player.get("name", "Portrait"))
	if caption.is_empty(): caption = "Portrait"
	var path := _pack_path(player)
	var texture := _pack_portrait_texture(path)
	if texture != null:
		r.texture = texture
	elif str(player.get("id", "")).is_empty() and not player.has("portraitPath"):
		# Personne (place vide) ou quelqu'un que la carrière ne connaît pas : initiales ou « ? », jamais le visage d'un autre.
		var lettres := _initial_label(str(player.get("name", "")))
		lettres.add_theme_font_size_override("font_size", 20)
		r.add_child(lettres)
		r.remove_meta("visage")
	elif str(player.get("id", "")).is_empty() or not preload("res://ui/regen_portrait.gd").apply(r, player):
		index = posmod(index, 32)
		var atlas_path := "res://assets/editorial/portraits-%d.webp" % (index / 16)
		# Planche absente (projet non importé, fichier retiré) : on garde l'initiale, sans erreur de chargement.
		var sheet := load(atlas_path) as Texture2D if ResourceLoader.exists(atlas_path) else null
		if sheet != null:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			var cell := sheet.get_size() / 4.0
			atlas.region = Rect2(Vector2(index % 4, (index % 16) / 4) * cell, cell)
			r.texture = atlas
		else:
			r.add_child(_initial_label(caption))
	r.tooltip_text = caption

## Préchauffe le cache d'un portrait sans créer de nœud (ui/portrait_warmup.gd) : mêmes étapes coûteuses et
## mêmes clés de cache que fill_portrait — photo du pack recadrée (portrait_textures[chemin]), sinon visage composé
## (regen_portrait.gd : base recadrée par planche et case, puis composition par profil). La planche éditoriale
## du dernier repli est une ressource déjà gardée par Godot : rien à préparer.
## Exemple : `G.warm_portrait(player)` puis `G._portrait_ready(player)` est vrai.
static func warm_portrait(player: Dictionary) -> void:
	player = Visages.de(player)
	if _pack_portrait_texture(_pack_path(player)) != null: return
	if str(player.get("id", "")).is_empty(): return
	if preload("res://ui/regen_portrait.gd").texture(player) != null: preload("res://ui/regen_portrait.gd").material(player)

## Portrait d'une liste longue : tout de suite s'il est déjà prêt (cache), sinon
## case vide et chargement progressif par `portrait_loader.gd`, lignes visibles d'abord.
static func portrait_lazy(index: int, width: int = 60, player: Dictionary = {}) -> TextureRect:
	if _portrait_ready(player): return portrait(index, width, player)
	var r := _portrait_rect(width, player)
	preload("res://ui/portrait_loader.gd").request(r, index, player)
	return r

static func _portrait_ready(player: Dictionary) -> bool:
	player = Visages.de(player)
	var path := _pack_path(player)
	if not path.is_empty() and portrait_textures.has(path): return true
	if not path.is_empty() and path.is_absolute_path() and FileAccess.file_exists(path): return false
	if str(player.get("id", "")).is_empty(): return true
	return preload("res://ui/regen_portrait.gd").cached(player)

static func _initial_label(caption: String) -> Label:
	var words := caption.strip_edges().split(" ", false)
	var initials := ""
	for word in words.slice(0, 2): initials += word.substr(0, 1).to_upper()
	var label := Label.new()
	label.text = initials if not initials.is_empty() else "?"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.add_theme_color_override("font_color", MUTED)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

static var venue_textures: Dictionary = {}
const TERRITORY_STANDALONE := [30, 61, 70]

static func _venue_texture(path: String) -> Texture2D:
	if path.is_empty() or not path.is_absolute_path() or not FileAccess.file_exists(path): return null
	if venue_textures.has(path): return venue_textures[path]
	var image := Image.new()
	if image.load(path) != OK or image.is_empty(): return null
	var texture := ImageTexture.create_from_image(image)
	if venue_textures.size() >= 6: venue_textures.erase(venue_textures.keys()[0])
	venue_textures[path] = texture
	return texture

## Photo de stade par défaut. « stadium » a « Stade des Brumes » peint sur sa tribune : un club créé (clé `blason`)
## reçoit un terrain sans aucune inscription.
static func photo_stade(club: Dictionary) -> String:
	return "entry-ground" if identity(club).get("blason") is Dictionary else "stadium"

static func _territory_texture(club: Dictionary, kind: String, allow_fallback: bool) -> Texture2D:
	# Club créé (clé `blason`) : les photos rangées par numéro sont celles du club remplacé ; visuel neutre.
	var id := -1 if club.get("blason") is Dictionary else int(club.get("id", -1))
	var direct := "res://art/territories/%d-%s.png" % [id, kind]
	if ResourceLoader.exists(direct): return load(direct) as Texture2D
	if id >= 0 and id < 116 and id not in TERRITORY_STANDALONE:
		# Atlas order follows club IDs, skipping the standalone high-resolution views.
		var index := id
		for standalone: int in TERRITORY_STANDALONE:
			if id > standalone: index -= 1
		var path := "res://art/territories/%02d.png" % floori(index / 8.0)
		if ResourceLoader.exists(path):
			var atlas := load(path) as Texture2D
			var cell := atlas.get_size() / 4.0
			var slot := (index % 8) * 2 + (1 if kind == "city" else 0)
			var texture := AtlasTexture.new()
			texture.atlas = atlas
			texture.region = Rect2(Vector2(slot % 4, floori(slot / 4.0)) * cell + Vector2(4, 4), cell - Vector2(8, 8))
			texture.filter_clip = true
			return texture
	if not allow_fallback: return null
	var fallback := "club-forest" if kind == "city" else photo_stade(club)
	return load("res://art/immersive08/%s.png" % fallback) as Texture2D

static func club_picture(club: Dictionary, kind: String = "stadium", dark: bool = true, allow_fallback: bool = true) -> Control:
	var identity_data := identity(club)
	var supplied: Dictionary = identity_data.get("photos", {}).get(kind, {})
	var base := Control.new()
	base.clip_contents = true
	base.custom_minimum_size = Vector2(0, 140)
	var image := TextureRect.new()
	image.texture = _venue_texture(str(supplied.get("path", "")))
	var from_pack := image.texture != null
	if not from_pack and identity_data.get("licensedTerritoryArchive", false):
		var path := "res://assets/club-atlas/%s-%s.webp" % [identity_data.get("slug", ""), kind]
		if ResourceLoader.exists(path): image.texture = load(path)
	var from_archive := image.texture != null and not from_pack
	if image.texture == null: image.texture = _territory_texture(identity_data, kind, allow_fallback)
	base.set_meta("has_photo", image.texture != null)
	base.set_meta("photo_from_pack", from_pack)
	base.set_meta("photo_kind", "pack" if from_pack else "archive" if from_archive else "generated")
	if from_pack:
		base.tooltip_text = ("%s\n%s\n%s" % [supplied.get("credit", ""), supplied.get("source", ""), supplied.get("license", "")]).rstrip("\n")
	elif from_archive:
		base.tooltip_text = "Photographie d’archive · Crédits et licences"
	else:
		base.tooltip_text = "Vue du club"
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.add_child(image)
	if dark:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0.02, 0.04, 0.06, 0.70))
		gradient.set_color(1, Color(0.02, 0.04, 0.06, 0.98))
		gradient.add_point(0.40, Color(0.02, 0.04, 0.06, 0.12))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill_from = Vector2(0.5, 0)
		texture.fill_to = Vector2(0.5, 1)
		var shade := TextureRect.new()
		shade.texture = texture
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		base.add_child(shade)
	var overlay := margin(12)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.add_child(overlay)
	var content := v(8)
	overlay.add_child(content)
	base.set_meta("content", content)
	return base

static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

static func scroll(parent: Node) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.follow_focus = true
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	var c := v(7)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(c)
	return c

static func cell(text: Variant, width: int, color: Color = INK, expand: bool = false) -> Label:
	var l := label(text, 13, color)
	l.custom_minimum_size.x = width
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if expand: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

# Salary amounts always enter these helpers in engine weekly units.
static func salary(weekly: Variant) -> String:
	return preload("res://ui/salary_display.gd").format(weekly)

static func salary_amount(weekly: Variant) -> String:
	return preload("res://ui/salary_display.gd").amount(weekly)

static func salary_gap(weekly: Variant) -> String:
	return preload("res://ui/salary_display.gd").gap(weekly)

static func salary_period(short: bool = false) -> String:
	return preload("res://ui/salary_display.gd").period_label(short)

# Native calendars start season n in 2025+n; contracts end the following year.
# Year only: the model supplies no exact expiry day.
static func season_label(season: Variant) -> String: return SeasonLabel.label(season)

static func contract_year(end_season: Variant) -> String:
	if not (end_season is int or end_season is float) or not is_finite(float(end_season)) or float(end_season) != floorf(float(end_season)) or end_season < 0 or end_season > 7973: return "—"
	return str(2026 + int(end_season))

static func rating_text(person: Dictionary, own_context: bool = false) -> String: return Knowledge.rating_text(person,own_context)
static func potential_text(person: Dictionary) -> String: return Knowledge.potential_text(person)
static func potential_tooltip(person: Dictionary) -> String: return Knowledge.potential_tooltip(person)
static func knowledge_sort_value(person: Dictionary, field: String, own_context: bool = false) -> Variant: return Knowledge.sort_value(person,field,own_context)
static func knowledge_bounds(person: Dictionary, field: String, own_context: bool = false) -> Dictionary: return Knowledge.bounds(person,field,own_context)
static func attributes_known(person: Dictionary, own_context: bool = false) -> bool: return Knowledge.attributes_known(person,own_context)
static func knowledge_delta(left: Dictionary, right: Dictionary, field: String, own_context: bool = false) -> String: return Knowledge.range_delta(left,right,field,own_context)
