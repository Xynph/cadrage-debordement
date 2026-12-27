extends Node
## Planches de gestes du match filmé (CD_FILM_PLANCHES=<dossier>, 27/12/2026) : ballon porté, plaquage, mêlée et
## porteur en course, image par image, sans regarder le film entier. Au début d'un geste, une planche de COLONNES ×
## LIGNES vignettes prises tous les PAS s de jeu : « pres » (caméra de côté, à 5 m) et « match » (vue du jeu, recadrée
## autour du geste, au plan habituel). Le rendu n'est demandé que pour ces images (`RenderingServer.force_draw`) :
## avec --rendu-rare, le film se calcule sans dessiner le reste. Mêmes graine et réglages : mêmes instants, donc
## planches avant/après comparables.

const COLONNES := 4
const LIGNES := 6
const VIGNETTE := Vector2i(320, 240)
## Genre -> [nombre de planches par film, pas entre deux vignettes (s)].
const GENRES := {"maul": [3, 0.15], "plaquage": [4, 0.1], "melee": [2, 0.2], "porteur": [2, 0.1]}

var dossier := ""
var liste: Array = []
var _comptes := {}
var _cours: Dictionary = {}
var _armes := {}
var _camera_pres: Camera3D
var _vue_pres: SubViewport


## CD_FILM_GENRES : genres voulus, séparés par des virgules (tous par défaut).
var genres: PackedStringArray = OS.get_environment("CD_FILM_GENRES").split(",", false)


func _init() -> void:
	dossier = OS.get_environment("CD_FILM_PLANCHES")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	_vue_pres = SubViewport.new()
	_vue_pres.size = VIGNETTE * 2
	_vue_pres.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_camera_pres = Camera3D.new()
	_camera_pres.fov = 40.0
	_vue_pres.add_child(_camera_pres)
	add_child(_vue_pres)


## Appelé à chaque début d'image (les poses de l'image précédente sont définitives).
func observer(temps: float) -> void:
	var vue: Node = get_tree().root.find_child("NativeMatchView", true, false) if _cours.is_empty() or not is_instance_valid(_cours.vue) else _cours.vue
	if vue == null or not vue.is_visible_in_tree() or bool(vue._rejeu.actif):
		_cours = {}
		return
	if _cours.is_empty():
		_guetter(vue, temps)
	if not _cours.is_empty() and temps >= float(_cours.prochaine):
		_prendre(temps)


func _guetter(vue: Node, temps: float) -> void:
	var trouves := {}
	var gestes: RefCounted = vue.mise_en_scene()
	if str(gestes.phase) == "maul":
		trouves["maul"] = str(gestes.jumper)
	var impacts: RefCounted = vue._impacts
	if str(impacts.phase) == "course" and vue._actors.has(impacts.porteur) and vue._actors.has(impacts.plaqueur):
		var a: Vector3 = vue._actors[impacts.porteur].node.position
		if a.distance_to(vue._actors[impacts.plaqueur].node.position) < 3.0:
			trouves["plaquage"] = str(impacts.porteur)
	if vue._formations != null and vue._formations.active() and str(vue._formations.formation.type) == "melee":
		for id: String in vue._formations.formation.places:
			if str(vue._formations.formation.roles.get(id, "")) == "pack":
				trouves["melee"] = id
				break
	var porteur := str(vue._carrier_id)
	if trouves.is_empty() and vue._ball_attached and vue._actors.has(porteur) and float(vue._actors[porteur].get("allure", 0.0)) > 3.0:
		trouves["porteur"] = porteur
	for genre: String in GENRES:
		if not genres.is_empty() and genre not in genres:
			continue
		if not trouves.has(genre):
			_armes.erase(genre)
			continue
		if _armes.has(genre) or int(_comptes.get(genre, 0)) >= int(GENRES[genre][0]):
			continue
		_armes[genre] = true
		_comptes[genre] = int(_comptes.get(genre, 0)) + 1
		var qui: Node3D = vue._actors[trouves[genre]].node
		# Côté de la caméra du match, axe du terrain en travers de l'image.
		_cours = {"vue": vue, "genre": genre, "id": trouves[genre], "prochaine": temps, "debut": temps, "n": 0,
			"pres": Image.create_empty(VIGNETTE.x * COLONNES, VIGNETTE.y * LIGNES, false, Image.FORMAT_RGB8),
			"match": Image.create_empty(VIGNETTE.x * COLONNES, VIGNETTE.y * LIGNES, false, Image.FORMAT_RGB8), "centre": qui.global_position}
		return


func _prendre(temps: float) -> void:
	var vue: Node = _cours.vue
	if not vue._actors.has(_cours.id):
		_cours = {}
		return
	var qui: Vector3 = (vue._actors[_cours.id].node as Node3D).global_position
	var centre: Vector3 = qui + Vector3.UP * 0.85
	var recul := 5.6 if _cours.genre in ["maul", "melee"] else 4.2
	_camera_pres.global_transform = Transform3D(Basis.IDENTITY, centre + Vector3(0.8, 0.9, recul)).looking_at(centre, Vector3.UP)
	_vue_pres.world_3d = (vue as Node3D).get_world_3d()
	_vue_pres.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	var case_ := Vector2i(int(_cours.n) % COLONNES, int(_cours.n) / COLONNES) * VIGNETTE
	_coller(_cours.pres, _vue_pres.get_texture().get_image(), Rect2i(Vector2i.ZERO, VIGNETTE * 2), case_)
	var ecran := vue.get_viewport().get_texture().get_image()
	var camera: Camera3D = vue.get_viewport().get_camera_3d()
	if ecran != null and camera != null:
		var taille: Vector2 = vue.get_viewport().get_visible_rect().size
		var p := camera.unproject_position(centre) * Vector2(ecran.get_size()) / taille
		var coin := Vector2i(p) - VIGNETTE / 2
		coin = coin.clamp(Vector2i.ZERO, ecran.get_size() - VIGNETTE)
		_coller(_cours.match, ecran, Rect2i(coin, VIGNETTE), case_)
	_cours.n = int(_cours.n) + 1
	_cours.prochaine = float(_cours.debut) + float(_cours.n) * float(GENRES[_cours.genre][1])
	if int(_cours.n) >= COLONNES * LIGNES:
		var nom := "%s-%d" % [_cours.genre, int(_comptes[_cours.genre])]
		(_cours.pres as Image).save_png(dossier.path_join(nom + "-pres.png"))
		(_cours.match as Image).save_png(dossier.path_join(nom + "-match.png"))
		liste.append({"nom": nom, "debut_s": snappedf(float(_cours.debut), 0.01), "pas_s": GENRES[_cours.genre][1], "joueur": _cours.id})
		_cours = {}


static func _coller(planche: Image, source: Image, zone: Rect2i, en: Vector2i) -> void:
	if source == null or source.is_empty():
		return
	var vignette := source.get_region(zone)
	vignette.convert(Image.FORMAT_RGB8)
	if vignette.get_size() != VIGNETTE:
		vignette.resize(VIGNETTE.x, VIGNETTE.y, Image.INTERPOLATE_BILINEAR)
	planche.blit_rect(vignette, Rect2i(Vector2i.ZERO, VIGNETTE), en)
