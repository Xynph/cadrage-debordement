extends RefCounted
## Maillots et écussons de la banque d'images recolorés aux couleurs d'un club (shaders/recoloration.gdshader).
## Couleur de base : la couleur du club ; motif : sa deuxième couleur (ui/couleurs_clubs.json, repli sur l'encre de
## contraste). Motif et forme d'écusson : stables pour un même club.

const BanqueImages = preload("res://ui/banque_images.gd")
const RoomIdentity = preload("res://ui/contextual/rooms/room_identity.gd")
const SHADER = preload("res://shaders/recoloration.gdshader")
const Maillot = preload("res://ui/maillot.gd")
const MOTIFS := ["uni", "cerceaux", "bandes-verticales", "quartiers", "chevron", "ceinture", "manches-contrastees", "col-poignets-contrastes"]
const BAS := ["uni", "bande", "deux-bandes"]
const ECUSSONS := ["bouclier-classique", "bouclier-moderne", "blason-banniere", "rond", "ovale", "hexagone", "losange", "etoile"]

static func _identite(club: Dictionary) -> Dictionary:
	return club.get("presentation", club) if club.get("presentation") is Dictionary else club

static func _graine(club: Dictionary) -> int:
	var c := _identite(club)
	return absi(hash(str(c.get("slug", club.get("id", c.get("name", ""))))))

static func couleurs(club: Dictionary) -> Array[Color]:
	var base := RoomIdentity.primary(_identite(club))
	return [base, RoomIdentity.secondary(_identite(club), base)]

static func motif(club: Dictionary) -> String: return MOTIFS[_graine(club) % MOTIFS.size()]
## Boucliers seuls (choix de Léo, 04/12/2026) : en petit, rond, ovale, hexagone, losange, étoile et bannière passaient
## pour des icônes, et la bannière barrait les initiales en grand. Un club qui avait déjà un bouclier le garde ; les
## autres reçoivent l'un des deux, stable pour le club.
const BLASONS := ["bouclier-classique", "bouclier-moderne"]
static func forme_ecusson(club: Dictionary) -> String:
	var rang := _graine(club) / 7
	var forme: String = ECUSSONS[rang % ECUSSONS.size()]
	return forme if forme in BLASONS else BLASONS[rang % BLASONS.size()]

## TextureRect recoloré ; null si la banque n'a pas l'image ou son masque.
static func image(id: String, base: Color, motif_couleur: Color, taille: Vector2 = Vector2.ZERO, dominer: bool = true) -> TextureRect:
	var carte := BanqueImages.texture(id)
	var masque := BanqueImages.texture(id + "-masque")
	if carte == null or masque == null: return null
	var rect := TextureRect.new()
	rect.texture = carte
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = taille
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Le club doit dominer : si le blanc du masque (zones recolorables) n'est qu'un motif minoritaire
	# (cerceaux, bandes, chevron…), la couleur du club passe sur le corps et l'encre sur le motif.
	if dominer and float(BanqueImages.info(id + "-masque").get("part_blanche", 1.0)) < 0.4:
		var echange := base
		base = motif_couleur
		motif_couleur = echange
	var materiau := ShaderMaterial.new()
	materiau.shader = SHADER
	materiau.set_shader_parameter("masque", masque)
	materiau.set_shader_parameter("couleur_base", base)
	materiau.set_shader_parameter("couleur_motif", motif_couleur)
	materiau.set_shader_parameter("gris_moyen", float(BanqueImages.info(id).get("gris_moyen", 0.62)))
	rect.material = materiau
	rect.set_meta("banque_image", id)
	return rect

## Maillot dessiné d'un club créé (clé `maillots`, ui/maillot.gd) : le domicile, de face avec son blason ou de dos.
## null pour tout club existant : ses images ne changent pas.
static func _dessine(club: Dictionary, piece: String, taille: Vector2) -> TextureRect:
	var jeux := Maillot.jeux_de(_identite(club))
	if jeux.is_empty(): return null
	var largeur := clampi(roundi(maxf(taille.x, taille.y)) if taille != Vector2.ZERO else 256, 96, 640)
	var tex: Texture2D
	match piece:
		"short": tex = Maillot.texture_short(jeux.domicile, largeur)
		"chaussettes": tex = Maillot.texture_chaussettes(jeux.domicile, largeur)
		"dos": tex = Maillot.texture(jeux.domicile, largeur, null, true, int(jeux.get("numero", 10)), str(jeux.get("nomDos", "")))
		_: tex = Maillot.texture(jeux.domicile, largeur, _identite(club).get("blason"))
	var rect := Maillot.controle(tex, taille)
	rect.name = {"face": "ClubKitShirt", "dos": "ClubKitShirtBack"}.get(piece, "ClubKit" + piece.capitalize())
	return rect

static func maillot(club: Dictionary, taille: Vector2 = Vector2.ZERO) -> TextureRect:
	var cree := _dessine(club, "face", taille)
	if cree != null: return cree
	var c := couleurs(club)
	var rect := image("maillot-%s-face" % motif(club), c[0], c[1], taille)
	if rect != null: rect.name = "ClubKitShirt"
	return rect

## Écusson recoloré avec les initiales du club ; null sans image.
static func ecusson(club: Dictionary, largeur: int = 56, seuil_initiales: float = 11.0) -> Control:
	# Club créé (clé `blason`) : son blason dessiné (ui/blason.gd), simplifié en petit ; les autres clubs ne changent pas.
	if _identite(club).get("blason") is Dictionary: return load("res://ui/blason.gd").controle(_identite(club).blason, largeur)
	# Nation (match de la sélection) : son drapeau.
	if not str(_identite(club).get("flagCode", "")).is_empty(): return load("res://ui/international_view.gd").nation_badge(_identite(club), largeur)
	var c := couleurs(club)
	var rect := image("ecusson-%s" % forme_ecusson(club), c[0], c[1], Vector2(largeur, largeur))
	if rect == null: return null
	rect.name = "ClubCrestRecolored"
	# Écusson sans initiales (seuil démesuré, ex. Bureau : moins de 140 px) : aucun Label créé, pas seulement masqué.
	if seuil_initiales >= 1.0e8: return rect
	var initiales := Label.new()
	initiales.text = str(_identite(club).get("abbr", "XV"))
	initiales.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initiales.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initiales.add_theme_font_size_override("font_size", maxi(8, roundi(largeur * 0.26)))
	initiales.add_theme_color_override("font_color", c[1])
	initiales.add_theme_color_override("font_outline_color", c[0].darkened(0.5))
	initiales.add_theme_constant_override("outline_size", maxi(1, roundi(largeur * 0.03)))
	initiales.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	initiales.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_child(initiales)
	# Écusson réduit (tableaux, fiches à 1280) : des initiales sous 11 px seraient illisibles ; l'écusson garde
	# alors ses seules couleurs, le nom du club étant toujours écrit à côté. Jamais sous le plancher de 12 px réels
	# de la charte, quel que soit le seuil demandé.
	# Référence faible : une lambda qui capture le Label lui-même lève « Lambda capture was freed » si l'écusson est
	# détruit entre l'appel différé et son exécution (écran reconstruit dans la même image).
	var faible: WeakRef = weakref(initiales)
	var lisible := func() -> void:
		var etiquette := faible.get_ref() as Label
		if etiquette != null and etiquette.is_inside_tree():
			etiquette.visible = float(etiquette.get_theme_font_size("font_size")) * etiquette.get_global_transform().get_scale().y >= maxf(seuil_initiales, 11.95)
	initiales.ready.connect(func() -> void: lisible.call_deferred())
	rect.item_rect_changed.connect(func() -> void: lisible.call_deferred())
	return rect

## Short et chaussettes : short dans l'encre de contraste (liseré à la couleur du club), chaussettes à la
## couleur du club (bandes dans l'encre). Variante stable par club.
static func bas(club: Dictionary, piece: String, taille: Vector2 = Vector2.ZERO) -> TextureRect:
	var cree := _dessine(club, piece, taille)
	if cree != null: return cree
	var c := couleurs(club)
	var variante: String = BAS[(_graine(club) / 11) % BAS.size()]
	var id := "%s-%s-face" % [piece, variante]
	var rect: TextureRect
	if piece == "short": rect = image(id, c[1] if variante == "uni" else c[0], c[1], taille, false)
	else: rect = image(id, c[0], c[1], taille, true)
	if rect != null: rect.name = "ClubKit" + piece.capitalize()
	return rect

## Planche de la tenue complète : maillot de face et de dos, short, chaussettes ; null sans images.
static func planche(club: Dictionary, hauteur: float = 300.0) -> Control:
	var face := maillot(club, Vector2(hauteur, hauteur))
	if face == null: return null
	var rangee := HBoxContainer.new()
	rangee.name = "ClubKitBoard"
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c := couleurs(club)
	var dos := _dessine(club, "dos", Vector2(hauteur, hauteur))
	if dos == null: dos = image("maillot-%s-dos" % motif(club), c[0], c[1], Vector2(hauteur, hauteur))
	for piece: Control in [face, dos, bas(club, "short", Vector2(hauteur * 0.8, hauteur * 0.8)), bas(club, "chaussettes", Vector2(hauteur * 0.6, hauteur * 0.8))]:
		if piece != null:
			piece.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rangee.add_child(piece)
	return rangee
