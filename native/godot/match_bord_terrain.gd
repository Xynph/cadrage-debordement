extends RefCounted
## Bord du terrain de la vue 3D : abris de touche, protections des poteaux et drapeaux (27/12/2026).
## Modèles originaux du projet (tools/blender/abri_touche.py, provenance dans
## art/bord_terrain/PROVENANCE.md), posés en instances : une matière et un appel de dessin par pièce.
## Fonctions statiques sur la vue (`v`, NativeMatchView), qui garde le nœud `_bord_terrain`.

const MODELE := "res://art/bord_terrain/bord_terrain.glb"
const TOILE := "res://shaders/drapeau_touche.gdshader"

## Centre au sol des abris, ouverts vers le terrain (z décroissant) ; 11,5 × 2,2 × 2,2 m.
const ABRIS: Array[Vector3] = [Vector3(-18.0, 0.0, 43.1), Vector3(18.0, 0.0, 43.1)]
const ABRI_TAILLE := Vector3(11.5, 2.23, 2.2)
const SIEGES := 12
const SIEGES_LARGEUR := 10.5
## Pieds des poteaux de but. Protection de 0,42 m de côté, 1,60 m de haut : volume connu des caméras
## (match_vue_visee.gd, POTEAU_DEMI ; match_rejeu.gd, PROTECTION_HAUT).
const POTEAUX: Array[Vector3] = [Vector3(-50.0, 0.0, -2.8), Vector3(-50.0, 0.0, 2.8), Vector3(50.0, 0.0, -2.8), Vector3(50.0, 0.0, 2.8)]
## Règle 1 (1.8 à 1.10) : 14 drapeaux de 1,20 m au moins. Huit aux coins des en-buts ; six à 2 m hors
## de la touche, dans le prolongement des lignes de 22 m et de la ligne médiane.
const DRAPEAUX: Array[Vector3] = [
	Vector3(-55.0, 0.0, -35.0), Vector3(-50.0, 0.0, -35.0), Vector3(50.0, 0.0, -35.0), Vector3(55.0, 0.0, -35.0),
	Vector3(-55.0, 0.0, 35.0), Vector3(-50.0, 0.0, 35.0), Vector3(50.0, 0.0, 35.0), Vector3(55.0, 0.0, 35.0),
	Vector3(-28.0, 0.0, -37.0), Vector3(0.0, 0.0, -37.0), Vector3(28.0, 0.0, -37.0),
	Vector3(-28.0, 0.0, 37.0), Vector3(28.0, 0.0, 37.0),
]
## Le quatorzième, devant le tunnel : retiré pendant la sortie des joueurs, qui passent là.
const DRAPEAU_TUNNEL := Vector3(0.0, 0.0, 37.0)
## Clarté tenue par la couleur du club : ni sièges noyés dans le dossier sombre, ni blanc brûlé.
const CLARTE_MIN := 0.3
const CLARTE_MAX := 0.74


static func construire(v: NativeMatchView) -> void:
	var racine := Node3D.new()
	racine.name = "BordTerrain"
	v._bord_terrain = racine
	var modele := (load(MODELE) as PackedScene).instantiate()
	var neutre := StandardMaterial3D.new()
	neutre.vertex_color_use_as_albedo = true
	neutre.vertex_color_is_srgb = true
	neutre.roughness = 0.8
	var club := StandardMaterial3D.new()
	club.roughness = 0.6
	var vitre := StandardMaterial3D.new()
	vitre.albedo_color = Color(0.81, 0.87, 0.89, 0.26)
	vitre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vitre.cull_mode = BaseMaterial3D.CULL_DISABLED
	vitre.roughness = 0.2
	var toile := ShaderMaterial.new()
	toile.shader = load(TOILE) as Shader
	# Le modèle regarde vers +Z ; le terrain est du côté des z décroissants.
	var face := Basis(Vector3.UP, PI)
	var abris: Array[Transform3D] = []
	var sieges: Array[Transform3D] = []
	for abri in ABRIS:
		abris.append(Transform3D(face, abri))
		for i in SIEGES:
			sieges.append(Transform3D(face, abri + Vector3(SIEGES_LARGEUR * ((i + 0.5) / SIEGES - 0.5), 0.0, 0.0)))
	_poser(racine, modele, "Abri", neutre, abris)
	_poser(racine, modele, "Vitre", vitre, abris, false)
	_poser(racine, modele, "Siege", club, sieges)
	# Sans ombre portée : la mousse s'ombrait elle-même (stries de bois) ; le poteau garde la sienne.
	_poser(racine, modele, "Protection", club, _droits(POTEAUX), false)
	_poser(racine, modele, "Bande", neutre, _droits(POTEAUX), false)
	_poser(racine, modele, "Hampe", neutre, _droits(DRAPEAUX))
	_poser(racine, modele, "Toile", toile, _droits(DRAPEAUX), false)
	var tunnel := Node3D.new()
	tunnel.name = "DrapeauTunnel"
	racine.add_child(tunnel)
	_poser(tunnel, modele, "Hampe", neutre, _droits([DRAPEAU_TUNNEL]))
	_poser(tunnel, modele, "Toile", toile, _droits([DRAPEAU_TUNNEL]), false)
	modele.free()
	v.add_child(racine)
	colorer(v)


## Sièges et protections à la couleur du club qui reçoit.
static func colorer(v: NativeMatchView) -> void:
	if not is_instance_valid(v._bord_terrain):
		return
	var sieges := v._bord_terrain.get_node("Siege") as MultiMeshInstance3D
	(sieges.material_override as StandardMaterial3D).albedo_color = couleur_lisible(v._team_colors[0])


## Même teinte, clarté ramenée entre CLARTE_MIN et CLARTE_MAX.
static func couleur_lisible(couleur: Color) -> Color:
	var clarte := couleur.get_luminance()
	if clarte < CLARTE_MIN:
		return couleur.lerp(Color.WHITE, (CLARTE_MIN - clarte) / (1.0 - clarte))
	if clarte > CLARTE_MAX:
		return couleur.lerp(Color.BLACK, 1.0 - CLARTE_MAX / clarte)
	return couleur


## Drapeau devant le tunnel : absent tant que les joueurs sortent.
static func suivre_sortie(v: NativeMatchView) -> void:
	if is_instance_valid(v._bord_terrain):
		(v._bord_terrain.get_node("DrapeauTunnel") as Node3D).visible = not v.sortie


static func _droits(places: Array[Vector3]) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for place in places:
		poses.append(Transform3D(Basis.IDENTITY, place))
	return poses


static func _poser(parent: Node3D, modele: Node, piece: String, matiere: Material, poses: Array[Transform3D], ombre: bool = true) -> void:
	var lot := MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.mesh = (modele.find_child(piece, true, false) as MeshInstance3D).mesh
	lot.instance_count = poses.size()
	for i in poses.size():
		lot.set_instance_transform(i, poses[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = piece
	instance.multimesh = lot
	instance.material_override = matiere
	if not ombre:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
