extends RefCounted
## Le vrai maillot du club sur les photos des grands moments. Chaque photo a son repère (art/moments/, scripts/reperes-tenues.py) :
## corps, manches, short et chaussettes de chaque joueur. Le tissu vient des maillots du jeu : ceux de la banque pour les clubs
## existants (ui/tenue_club.gd), le domicile dessiné pour un club créé (ui/maillot.gd). Une photo sans repère garde ses tenues grises.
const Banque = preload("res://ui/banque_images.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Maillot = preload("res://ui/maillot.gd")
const DOSSIER := "res://art/moments/"
const PIECES_MAX := 48
## Gris des shorts quand la photo les éclaire plus que les maillots (mesuré sur la photo neutre).
const GRIS_SHORT := {"vestiaire-victoire": .61}
## Place du corps, des manches, du short et d'une chaussette dans l'image du maillot : banque (carré de 1024) et dessin (308 × 324).
const PLACES_BANQUE := {"corps": Vector4(.262, .075, .730, .920), "manche": [Vector4(.325, .130, .255, .350), Vector4(.085, .310, .160, .425)],
	"short": Vector4(.09, .17, .91, .80), "bas": Vector4(.315, .075, .455, .84)}
const PLACES_DESSIN := {"corps": Vector4(.222, .082, .778, .96), "manche": [Vector4(.195, .150, .217, .375), Vector4(.040, .430, .172, .478)],
	"short": Vector4(.1, .1, .9, .9), "bas": Vector4(.055, .03, .26, .78)}
static var _reperes: Dictionary = {}

static func reperes(id: String) -> Array:
	if _reperes.is_empty():
		var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER + "reperes.json"))
		_reperes = lu if lu is Dictionary else {"": []}
	return _reperes.get(id, [])

## Habille le matériau d'une photo ; faux si elle n'a pas de repère.
static func habiller(m: ShaderMaterial, id: String, club: Dictionary) -> bool:
	var pieces := reperes(id)
	var carte := load(DOSSIER + id + ".png") as Texture2D if ResourceLoader.exists(DOSSIER + id + ".png") else null
	if pieces.is_empty() or carte == null or pieces.size() > PIECES_MAX: return false
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	for p: Array in pieces:
		a.append(Vector4(p[1], p[2], p[0], p[7]))
		b.append(Vector4(p[3], p[4], p[5], p[6]))
	a.resize(PIECES_MAX)
	b.resize(PIECES_MAX)
	m.set_shader_parameter("maillots", true)
	m.set_shader_parameter("masque", carte)
	m.set_shader_parameter("numeros", carte)
	m.set_shader_parameter("piece_a", a)
	m.set_shader_parameter("piece_b", b)
	var gris := float(Banque.info(Banque.version_neutre(id)).get("gris_moyen", .46))
	m.set_shader_parameter("gris", gris)
	m.set_shader_parameter("gris_short", float(GRIS_SHORT.get(id, gris)))
	var jeux := Maillot.jeux_de(club)
	var places := PLACES_BANQUE if jeux.is_empty() else PLACES_DESSIN
	m.set_shader_parameter("place_corps", places.corps)
	m.set_shader_parameter("place_short", places.short)
	m.set_shader_parameter("place_bas", places.bas)
	m.set_shader_parameter("manche_haut", places.manche[0])
	m.set_shader_parameter("manche_bas", places.manche[1])
	m.set_shader_parameter("face_miroir", jeux.is_empty())
	m.set_shader_parameter("dessine", not jeux.is_empty())
	if jeux.is_empty():
		var c := Tenue.couleurs(club)
		_tissu(m, "corps", Tenue.image("maillot-%s-dos" % Tenue.motif(club), c[0], c[1]), c[0])
		_tissu(m, "short", Tenue.bas(club, "short"), c[1])
		_tissu(m, "bas", Tenue.bas(club, "chaussettes"), c[0])
	else:
		var k := Maillot.normaliser(jeux.domicile)
		m.set_shader_parameter("tissu_corps", Maillot._texture("moment" + JSON.stringify(k), func() -> Image: return Maillot._image(svg_plat(k))))
		m.set_shader_parameter("tissu_bas", Maillot.texture_chaussettes(k, 380))
		var s := Color(Maillot.couleur_short(k))
		m.set_shader_parameter("base_short", s)
		m.set_shader_parameter("motif_short", s)
	return true

## Masque et couleurs d'une pièce de la banque, lus sur l'image que le jeu affiche ailleurs : même motif, mêmes couleurs.
static func _tissu(m: ShaderMaterial, nom: String, image: TextureRect, repli: Color) -> void:
	var source := image.material as ShaderMaterial if image != null else null
	var base: Color = source.get_shader_parameter("couleur_base") if source != null else repli
	var motif: Color = source.get_shader_parameter("couleur_motif") if source != null else repli
	# Tissu uni : hors de sa silhouette, le masque est noir ; les deux couleurs se valent.
	if image == null or "-uni-" in str(image.get_meta("banque_image", "")): motif = base
	if source != null: m.set_shader_parameter("tissu_" + nom, source.get_shader_parameter("masque"))
	m.set_shader_parameter("base_" + nom, base)
	m.set_shader_parameter("motif_" + nom, motif)
	if image != null: image.free()

## Dos du maillot d'un club créé, à plat : ni ombre, ni nom, ni numéro (le même pour quinze joueurs serait faux).
static func svg_plat(k: Dictionary) -> String:
	var s := Maillot._ouvrir(Maillot.VUE_MAILLOT, 616)
	s += '<defs><linearGradient id="md" x1="0" y1="0" x2="0" y2="1"><stop offset=".25" stop-color="%s" stop-opacity="0"/><stop offset="1" stop-color="%s" stop-opacity="1"/></linearGradient></defs>' % [k.c2, k.c2]
	s += '<rect x="-10" y="-10" width="320" height="340" fill="%s"/>%s' % [k.c1, Maillot._motif(k.motif, k.c2)]
	if k.manches != "corps":
		var manche := '<path d="%s" fill="%s"/>' % [Maillot.MANCHE_G, k[k.manches]]
		s += manche + Maillot._miroir(manche)
	var poignet := '<path d="%s" fill="%s"/>' % [Maillot.POIGNET_G, k.c3]
	s += poignet + Maillot._miroir(poignet)
	return s + '<path d="M60 8H240V30C182 40 118 40 60 30Z" fill="%s"/></svg>' % k.c3
