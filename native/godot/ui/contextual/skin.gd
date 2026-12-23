extends RefCounted
# Contextual views only render career projections. They never compute outcomes.
const G = preload("res://ui/carnet_skin.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const RoomIdentity = preload("res://ui/contextual/rooms/room_identity.gd")
const Base = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
# Jetons de la charte (design/art/art-bible.md) : crème, gris-vert et doré sur panneaux noirs.
const TEXT = Charte.CREME
const MUTED = Charte.GRIS_VERT
const GOLD = Charte.DORE
const PRIMARY_FILL = Charte.DORE
const PANEL = Charte.PANNEAU

static func label(text: Variant, size: int = 16, color: Color = TEXT) -> Label:
	return G.label(text, size, color)

static func wrap(text: Variant, size: int = 15, color: Color = MUTED) -> Label:
	return G.wrap(text, size, color)

## Bouton pilule : à contour (secondaire) ou doré (l'unique bouton principal).
static func button(text: String, callback: Callable, enabled: bool = true, primary: bool = false) -> Button:
	var result := G.button(text, callback, primary)
	result.custom_minimum_size.y = 38
	result.set_meta("contextual_enabled", enabled)
	result.disabled = not enabled
	var fonds := {"normal": PRIMARY_FILL if primary else Color.TRANSPARENT, "hover": Charte.OR_VIF if primary else Charte.PANNEAU_2,
		"pressed": Charte.OR_VIF if primary else Charte.PANNEAU_3}
	var cles := {"normal": "font_color", "hover": "font_hover_color", "pressed": "font_pressed_color"}
	for state in fonds:
		result.add_theme_stylebox_override(state, Charte.style_pilule(fonds[state], PRIMARY_FILL if primary else Charte.FILET, 16, 6))
		result.add_theme_color_override(cles[state], Charte.ENCRE if primary else (TEXT if state == "normal" else GOLD))
	result.add_theme_stylebox_override("disabled", Charte.style_pilule(Color.TRANSPARENT, Charte.FILET, 16, 6))
	result.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	result.add_theme_font_override("font", Charte.TEXTE)
	return result

## Choix retenu : pilule à voile doré, contour et texte dorés (le contour dit l'état, pas seulement la couleur).
static func selected(control: Button, _accent: Color = GOLD) -> void:
	for state in ["normal", "hover", "pressed"]:
		var style := Charte.style_pilule(Charte.VOILE_DORE, GOLD, 16, 6)
		style.set_border_width_all(2)
		control.add_theme_stylebox_override(state, style)
	control.add_theme_color_override("font_color", GOLD)

static func panel(parent: Node, padding: int = 14) -> VBoxContainer:
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", Charte.style_panneau(PANEL, Charte.RAYON_PANNEAU, 0))
	parent.add_child(shell)
	var margin := G.margin(padding)
	shell.add_child(margin)
	var column := G.v(8)
	margin.add_child(column)
	return column

static func full(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func frame(parent: Control, padding: int = 20) -> VBoxContainer:
	var margin := G.margin(padding)
	full(margin)
	parent.add_child(margin)
	var column := G.v(10)
	margin.add_child(column)
	return column

## Fond d'une scène plein écran (Léo, 10/12/2026 : « je veux plus de décor 3D nulle part ») : l'aplat de la charte, une
## image de la banque aux couleurs du club quand elle le permet, et un voile. Les salles 3D (rooms/) restent dans le
## dépôt, plus rien ne les construit dans le jeu.
const FONDS := {"locker": "vestiaire-avant-match", "office": "fond-bureau", "medical": "fond-medical"}
## Voile sur l'image de la causerie.
const VOILE := 0.21
## Infirmerie et entretien (Léo, 10/12/2026 : photos « beaucoup trop sombres ») : pas de voile, les ombres de la photo
## sont relevées (gamma < 1, les lumières ne brûlent pas) et seuls les coins du haut s'assombrissent, derrière l'en-tête.
const CLARTE := 0.68

static func room(parent: Control, kind: String, club: Dictionary, image: String = "", eclaircie: bool = false) -> TextureRect:
	var fond := ColorRect.new()
	fond.name = "ContextualRoomBackdrop"
	fond.color = Charte.FOND
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full(fond)
	parent.add_child(fond)
	var id := image if BanqueImages.existe(image) else str(FONDS.get(kind, "fond-bureau"))
	var photo := TextureRect.new()
	photo.name = "ContextualRoomPhoto"
	photo.texture = BanqueImages.texture(id)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.set_meta("banque_image", id)
	var identite := Base.identity(club).duplicate()
	if not identite.has("color") and club.has("color"): identite["color"] = club.color
	BanqueImages.recolorer(photo, id, RoomIdentity.primary(identite), RoomIdentity.secondary(identite))
	full(photo)
	parent.add_child(photo)
	if eclaircie:
		_eclaircir(photo)
		parent.add_child(_voile_entete())
		return photo
	var shade := ColorRect.new()
	shade.color = Color(Charte.NUIT, VOILE)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full(shade)
	parent.add_child(shade)
	return photo

static func _eclaircir(photo: TextureRect) -> void:
	var materiau := photo.material as ShaderMaterial
	if materiau == null:
		materiau = ShaderMaterial.new()
		materiau.shader = preload("res://shaders/eclaircir_photo.gdshader")
		photo.material = materiau
	materiau.set_shader_parameter("clarte", CLARTE)

## Ombre douce dans les deux coins du haut, seuls endroits où un texte est posé sur la photo (titre à gauche, nom du
## médecin à droite, devant une fenêtre claire). Le reste de la photo n'est pas assombri.
static func _voile_entete() -> Control:
	var voile := Control.new()
	voile.name = "ContextualRoomHeaderShade"
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full(voile)
	for coin: float in [0.0, 1.0]:
		var degrade := Gradient.new()
		degrade.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
		degrade.colors = PackedColorArray([Color(Charte.NUIT, 0.9), Color(Charte.NUIT, 0.76), Color(Charte.NUIT, 0.0)])
		var texture := GradientTexture2D.new()
		texture.gradient = degrade
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(coin, 0)
		texture.fill_to = Vector2(1.0 - coin, 0)
		texture.width = 256
		texture.height = 256
		var ombre := TextureRect.new()
		ombre.texture = texture
		ombre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ombre.anchor_left = 0.0 if coin == 0.0 else 0.62
		ombre.anchor_right = 0.48 if coin == 0.0 else 1.0
		ombre.anchor_bottom = 0.27
		voile.add_child(ombre)
	return voile

static func person(model: Dictionary, id: Variant) -> Dictionary:
	for player: Dictionary in model.get("squad", []):
		if str(player.get("id", "")) == str(id): return player
	var staff: Variant = model.get("staff", [])
	if staff is Dictionary:
		var members: Array = []
		for team: Dictionary in staff.get("teams", []):
			if str(team.get("id", "")) == str(G.equipe_dirigee(model).get("id", "")):
				members.append_array(team.get("members", []))
		staff = members
	if staff is Array:
		for member: Dictionary in staff:
			if str(member.get("id", "")) == str(id) or str(member.get("sourceId", member.get("sourceStaffId", ""))) == str(id): return member
	return {}

static func heading(parent: Node, club: Dictionary, title: String, subtitle: String) -> void:
	var row := G.h(14)
	parent.add_child(row)
	row.add_child(G.crest(club, 42))
	var words := G.v(2)
	G.fill(words)
	row.add_child(words)
	words.add_child(label(title, 25, GOLD))
	if not subtitle.is_empty(): words.add_child(label(subtitle, 13))

static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
