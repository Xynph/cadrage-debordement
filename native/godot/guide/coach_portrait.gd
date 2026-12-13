extends TextureRect
## Gabi : une image fixe, partout (choix de Léo du 10/12/2026 : plus de Gabi animé ni en 3D). Une image détourée par
## pose (scripts/detourer-gabi.py), choisie selon la page ou le moment : seule la pose affichée est en mémoire. Le
## cadrage « visage » ou « medaillon » serre la tête et suit la forme du cadre (rond, ovale du bandeau).

const IMAGE := "res://guide/assets/gabi/pose-%02d.png"
## Repère des cadrages (unités, indépendant de la taille des images) : largeur d'une pose, et bas de la silhouette
## (l'image s'arrête net, sans marge sous le pull).
const CASE := 313.5
const BAS := 302.0
## Milieu de la tête (le même à 1,5 près sur les sept poses).
const TETE_X := 160.0
## La bouche, la distance du milieu du visage au dehors des oreilles, et les bords gauche et droit de la silhouette
## entière : une pointe de bulle arrive à hauteur de la bouche, à côté du visage, sans que la bulle le couvre.
const BOUCHE := Vector2(160.0, 111.0)
const DEMI_VISAGE := 56.0
const EPAULES := Vector2(26.0, 292.0)
## Cadrages serrés : [haut, hauteur].
const CADRAGES := {"visage": [19.0, 142.0], "medaillon": [16.0, 182.0]}
const REPOS := 3
const POSES_PAGES := {"composition": 8, "premier-match": 8, "entrainement": 6, "tactique": 6, "staff": 6,
	"resultat": 10, "finances": 10, "recrutement": 10, "formation": 14, "classements": 14, "calendrier": 14,
	"territoire": 12, "effectif": 0}
## Catégories de gabi_moments.gd.
const POSES_MOMENTS := {"accueil": 3, "consigne": 6, "mise_en_garde": 8, "question": 10, "approbation": 14,
	"bonne_nouvelle": 14, "mauvaise_nouvelle": 12, "souvenir": 10, "regret": 12}

## « portrait » (Gabi entier), « visage » ou « medaillon ».
var framing := "portrait":
	set(value):
		framing = value
		_cadrer()
var pose_index := REPOS
var frame_texture := AtlasTexture.new()

func _init() -> void:
	frame_texture.filter_clip = true
	texture = frame_texture
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_cadrer)
	_cadrer()

## Pose d'une page.
func set_context(id: String) -> void:
	_poser(int(POSES_PAGES.get(id, REPOS)))

## Pose d'un moment {id, categorie, ton}.
func set_moment(moment: Dictionary) -> void:
	_poser(int(POSES_MOMENTS.get(str(moment.get("categorie", "")), REPOS)))

## Bout d'une pointe de bulle, dans le contrôle : à côté de la bouche (cote -1 à gauche à l'écran, +1 à droite).
func au_coin_de_la_bouche(cote: float) -> Vector2:
	var echelle := frame_texture.atlas.get_size() / Vector2(CASE, BAS)
	var zone := Rect2(frame_texture.region.position / echelle, frame_texture.region.size / echelle)
	var k := minf(size.x / zone.size.x, size.y / zone.size.y)
	return (size - zone.size * k) / 2.0 + (BOUCHE + Vector2(cote * DEMI_VISAGE, 0.0) - zone.position) * k

func _poser(index: int) -> void:
	pose_index = index
	_cadrer()

func _cadrer() -> void:
	var zone := Rect2(0, 0, CASE, BAS)
	if CADRAGES.has(framing):
		var hauteur: float = CADRAGES[framing][1]
		var rapport := size.x / size.y if size.x > 0.0 and size.y > 0.0 else 1.0
		var largeur := minf(CASE, hauteur * rapport)
		hauteur = largeur / rapport
		zone = Rect2(clampf(TETE_X - largeur / 2.0, 0.0, CASE - largeur), CADRAGES[framing][0], largeur, minf(hauteur, BAS - CADRAGES[framing][0]))
	var chemin := IMAGE % pose_index
	if frame_texture.atlas == null or frame_texture.atlas.resource_path != chemin: frame_texture.atlas = load(chemin)
	var echelle := frame_texture.atlas.get_size() / Vector2(CASE, BAS)
	frame_texture.region = Rect2(zone.position * echelle, zone.size * echelle)
