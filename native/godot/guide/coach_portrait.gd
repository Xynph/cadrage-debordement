extends TextureRect
## Gabi : une image fixe, partout (choix de Léo du 10/12/2026 : plus de Gabi animé ni en 3D). La pose vient des seize
## vues de la planche détourée (scripts/detourer-gabi.py), selon la page ou le moment ; le cadrage « visage » ou
## « medaillon » serre la tête et suit la forme du cadre (rond, ovale du bandeau).

const PLANCHE := "res://guide/assets/coach-poses-detoure.png"
const CASE := 313.5
## Bas de la silhouette dans une case : l'image s'arrête net, sans marge sous le pull.
const BAS := 302.0
## Milieu de la tête dans une case (le même à 3 px près sur les seize vues).
const TETE_X := 158.0
## Cadrages serrés : [haut, hauteur] dans la case.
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
	frame_texture.atlas = load(PLANCHE)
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
	zone.position += Vector2((pose_index % 4) * CASE, int(pose_index / 4) * CASE)
	frame_texture.region = zone
