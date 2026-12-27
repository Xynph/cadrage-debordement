extends RefCounted
## Décor du match 3D dans le vrai match (match_filme.gd, CD_PHOTOS_DECOR=<secondes de jeu 3D>).
## 1. À chaque image de jeu 3D : distance des joueurs, de l'arbitre et du ballon aux objets du bord de
##    terrain (poteaux, drapeaux, abris).
## 2. Passé le délai : le match est figé et les mêmes vues sont photographiées aux trois tailles, jour et
##    soir (décor-<vue>-<ambiance>-<taille>.png), puis le coût de rendu est mesuré en qualité basse et haute.
## Lancement avant/après : tools/match-filme/photos-decor.sh.

const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
## Vues prises aux trois tailles ; les autres en 1280 × 720 seulement.
const VUES_COMPLETES := ["large", "mi-temps", "sortie", "abri"]
## « en-face » : essai de placement, les abris reportés sur la touche opposée, devant la caméra TV.
const VUES := ["large", "touche-proche", "coin", "poteaux", "en-face", "mi-temps", "abri", "sortie"]
const MESUREES := ["large", "mi-temps", "sortie"]
const IMAGES_MESURE := 40
const ABRIS: Array[Vector2] = [Vector2(-18.0, 43.1), Vector2(18.0, 43.1)]
const RAYON := 0.25

var delai := float(OS.get_environment("CD_PHOTOS_DECOR"))
var vu := 0.0
var images := 0
var proches := {"poteau": INF, "drapeau": INF, "abri": INF, "ballon_drapeau": INF}
var traversees: Array = []
var mesures: Array = []
var _large: Transform3D
var _champ := 0.0


func observer(regie: Node, delta: float) -> bool:
	if regie == null or regie.etat != regie.JEU:
		return false
	var stage: Node3D = regie.stage
	# Carton ou blessé : moins de trente joueurs, la photo se fait quand même.
	if stage._actors.size() < 20:
		return false
	vu += delta
	images += 1
	for id: String in stage._actors:
		_mesurer(id, (stage._actors[id].node as Node3D).position, stage)
	if stage._ball.visible and stage._ball.position.y < 1.5:
		for d in _drapeaux(stage):
			proches.ballon_drapeau = minf(proches.ballon_drapeau, d.distance_to(Vector2(stage._ball.position.x, stage._ball.position.z)))
	return vu >= delai and regie.phase != "" and not stage.rejeu_actif()


func _drapeaux(stage: Node3D) -> Array[Vector2]:
	var places: Array[Vector2] = []
	for x: float in [-55.0, -50.0, 50.0, 55.0]:
		for z: float in [-35.0, 35.0]:
			places.append(Vector2(x, z))
	for x: float in [-28.0, 0.0, 28.0]:
		for z: float in [-37.0, 37.0]:
			if x != 0.0 or z < 0.0 or not stage.sortie:
				places.append(Vector2(x, z))
	return places


func _mesurer(id: String, p: Vector3, stage: Node3D) -> void:
	var ici := Vector2(p.x, p.z)
	var poteau := INF
	for x: float in [-50.0, 50.0]:
		for z: float in [-2.8, 2.8]:
			poteau = minf(poteau, ici.distance_to(Vector2(x, z)))
	var drapeau := INF
	for d in _drapeaux(stage):
		drapeau = minf(drapeau, ici.distance_to(d))
	var abri := INF
	for a in ABRIS:
		var ecart := Vector2(maxf(absf(ici.x - a.x) - 5.75, 0.0), maxf(absf(ici.y - a.y) - 1.1, 0.0))
		abri = minf(abri, ecart.length())
	proches.poteau = minf(proches.poteau, poteau)
	proches.drapeau = minf(proches.drapeau, drapeau)
	proches.abri = minf(proches.abri, abri)
	for cas: Array in [["poteau", poteau, 0.21 + RAYON], ["drapeau", drapeau, RAYON], ["abri", abri, RAYON]]:
		if float(cas[1]) < float(cas[2]) and traversees.size() < 40:
			traversees.append({"s": snappedf(vu, 0.1), "joueur": id, "objet": cas[0], "m": snappedf(cas[1], 0.01)})


func photographier(film: SceneTree, regie: Node, dossier: String) -> void:
	var stage: Node3D = regie.stage
	regie.set_process(false)
	stage.set_process(false)
	stage.finir_rejeu()
	_large = stage._camera.global_transform
	_champ = stage._camera.fov
	for vue: String in VUES:
		if vue == "en-face" and stage.get_node_or_null("BordTerrain") == null:
			continue
		for piece: String in ["Abri", "Vitre", "Siege"]:
			var noeud: Node3D = stage.get_node_or_null("BordTerrain/" + piece)
			if noeud != null:
				noeud.rotation.y = PI if vue == "en-face" else 0.0
		if vue == "sortie":
			stage.sortir_du_terrain(true)
			for i in 60:
				stage._process(1.0 / 30.0)
		for taille in TAILLES:
			if taille != TAILLES[0] and not vue in VUES_COMPLETES:
				continue
			film.root.size = taille
			DisplayServer.window_set_size(taille)
			for i in 6:
				await film.process_frame
			for soir: bool in [false, true]:
				stage.set_stadium_evening(soir)
				_cadrer(stage, vue)
				for i in 3:
					await film.process_frame
				await RenderingServer.frame_post_draw
				film.root.get_texture().get_image().save_png(dossier.path_join("decor-%s-%s-%dx%d.png" % [vue, "soir" if soir else "jour", taille.x, taille.y]))
		stage.set_stadium_evening(false)
		if vue in MESUREES:
			film.root.size = TAILLES[0]
			DisplayServer.window_set_size(TAILLES[0])
			for i in 6:
				await film.process_frame
			_cadrer(stage, vue)
			for qualite: String in ["economy", "detail"]:
				stage.set_quality(qualite)
				await _mesurer_rendu(film, stage, vue, qualite, "complet")
				var vitre: Node3D = stage.get_node_or_null("BordTerrain/Vitre")
				if vitre != null:
					vitre.visible = false
					await _mesurer_rendu(film, stage, vue, qualite, "sans vitre")
					vitre.visible = true
			stage.set_quality("balanced")


func _cadrer(stage: Node3D, vue: String) -> void:
	var camera: Camera3D = stage._camera
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	match vue:
		"large":
			camera.global_transform = _large
			camera.fov = _champ
		"mi-temps":
			stage._plan_large = true
			stage._fit_camera(0.0, true)
			stage._plan_large = false
		"sortie":
			stage._fit_camera(0.0, true)
		"abri":
			# Vue de contrôle, hors des plans du jeu : l'abri vu du bord de la pelouse.
			camera.global_transform = Transform3D(Basis.looking_at(Vector3(18.0, 1.1, 43.1) - Vector3(10.0, 3.0, 33.0), Vector3.UP), Vector3(10.0, 3.0, 33.0))
			camera.fov = 45.0
		_:
			# Vraie caméra TV du jeu, ballon posé près de l'objet regardé.
			var ballon: Vector3 = stage._ball.position
			var cadrage: RefCounted = stage._cadrage
			stage._cadrage = null
			stage._ball.position = {"touche-proche": Vector3(18.0, 0.3, 32.0), "coin": Vector3(47.0, 0.3, -31.0), "poteaux": Vector3(46.0, 0.3, 0.0), "en-face": Vector3(-14.0, 0.3, -8.0)}[vue]
			stage._fit_camera(0.0, true)
			stage._ball.position = ballon
			stage._cadrage = cadrage


func _mesurer_rendu(film: SceneTree, stage: Node3D, vue: String, qualite: String, cas: String) -> void:
	var rid := stage.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in 10:
		await RenderingServer.frame_post_draw
	var durees: Array[float] = []
	var avant := Time.get_ticks_usec()
	for i in IMAGES_MESURE:
		await RenderingServer.frame_post_draw
		var ici := Time.get_ticks_usec()
		durees.append((ici - avant) / 1000.0)
		avant = ici
	durees.sort()
	var info := func(type: int, valeur: int) -> int: return RenderingServer.viewport_get_render_info(rid, type, valeur)
	mesures.append({"vue": vue, "qualite": qualite, "cas": cas, "image_ms": snappedf(durees[IMAGES_MESURE / 2], 0.1), "p95_ms": snappedf(durees[int(IMAGES_MESURE * 0.95)], 0.1),
		"appels": info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"triangles": info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		"appels_ombre": info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"triangles_ombre": info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)})


func bilan() -> Dictionary:
	return {"secondes_3d": snappedf(vu, 0.1), "images": images, "proches_m": proches, "traversees": traversees, "mesures": mesures}
