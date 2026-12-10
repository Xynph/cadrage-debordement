extends SceneTree
## Gabi est une image, partout (choix de Léo du 10/12/2026) : ni 3D ni animation. Le visage du bandeau et les petits
## ronds serrent la tête de la planche détourée ; aucun script du jeu n'ouvre plus le portrait 3D.
const Medaillon = preload("res://guide/gabi_medaillon.gd")
const Portrait = preload("res://guide/coach_portrait.gd")
## Boîte de la tête dans une case de la planche (cheveux, barbe, oreilles), la même à quelques pixels près.
const TETE := Rect2(106, 28, 104, 122)
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func _case(portrait: TextureRect) -> Rect2:
	var zone: Rect2 = portrait.frame_texture.region
	zone.position -= Vector2((portrait.pose_index % 4) * Portrait.CASE, int(portrait.pose_index / 4) * Portrait.CASE)
	return zone

func _scripts(dossier: String) -> Array[String]:
	var trouves: Array[String] = []
	for fichier in DirAccess.get_files_at(dossier):
		if fichier.ends_with(".gd"): trouves.append(dossier.path_join(fichier))
	for sous in DirAccess.get_directories_at(dossier):
		if not sous.begins_with("."): trouves.append_array(_scripts(dossier.path_join(sous)))
	return trouves

func _run() -> void:
	var planche := Image.load_from_file(ProjectSettings.globalize_path(Portrait.PLANCHE))
	for i in 16:
		var coin := Vector2i((i % 4) * 313.5, int(i / 4) * 313.5)
		_check(planche.get_pixelv(coin + Vector2i(8, 8)).a == 0.0 and planche.get_pixelv(coin + Vector2i(305, 40)).a == 0.0, "Vue %d : fond transparent" % i)
		_check(planche.get_pixelv(coin + Vector2i(158, 90)).a == 1.0, "Vue %d : visage opaque" % i)
	# Cadrages : la tête entière et centrée, dans un rond comme dans l'ovale 3:2 du bandeau.
	for forme: Vector2 in [Vector2(48, 48), Vector2(72, 48), Vector2(200, 200)]:
		for cadrage in ["visage", "medaillon"]:
			var visage := Portrait.new()
			visage.framing = cadrage
			root.add_child(visage)
			visage.size = forme
			var zone := _case(visage)
			_check(zone.encloses(TETE), "%s %s : tête entière (%s)" % [cadrage, forme, zone])
			_check(absf(zone.get_center().x - Portrait.TETE_X) < 1.0 and absf(zone.size.x / zone.size.y - forme.x / forme.y) < .02, "%s %s : tête centrée, forme du cadre" % [cadrage, forme])
			_check(zone.end.y < 215.0, "%s %s : mains et carnet hors du cadre" % [cadrage, forme])
			visage.free()
	var entier := Portrait.new()
	root.add_child(entier)
	_check(_case(entier) == Rect2(0, 0, Portrait.CASE, Portrait.BAS), "Gabi entier : toute la case, sans marge sous le pull")
	entier.free()
	for ovale in [false, true]:
		var medaillon: Control = Medaillon.new()
		medaillon.ovale = ovale
		medaillon.size = Vector2(120, 80) if ovale else Vector2(120, 120)
		root.add_child(medaillon)
		for i in 3: await process_frame
		var image: TextureRect = medaillon.find_child("GabiVisageImage", true, false)
		var disque: Control = medaillon.find_child("GabiDisque", true, false)
		_check(image != null and disque != null and disque.clip_children == CanvasItem.CLIP_CHILDREN_ONLY and image.get_parent() == disque, "Médaillon : visage découpé")
		_check(image != null and image.texture is AtlasTexture and image.framing == "visage" and image.size == disque.size, "Médaillon : la tête de l'image remplit le disque")
		_check(medaillon.find_children("*", "SubViewport", true, false).is_empty(), "Médaillon sans scène 3D")
		if image != null:
			var avant: Rect2 = image.frame_texture.region
			var place := image.get_global_rect()
			for i in 40: await process_frame
			_check(image.frame_texture.region == avant and image.get_global_rect() == place and image.scale == Vector2.ONE, "Médaillon immobile")
		medaillon.free()
	var restes: Array = _scripts("res://").filter(func(chemin: String) -> bool:
		return chemin != "res://guide/coach_portrait_3d.gd" and "coach_portrait_3d" in FileAccess.get_file_as_string(chemin))
	_check(restes.is_empty(), "Aucun écran n'ouvre le Gabi 3D : %s" % [restes])
	print("GABI_REPLI %d controles, %d echec%s" % [checks, failures, "s" if failures > 1 else ""])
	quit(1 if failures > 0 else 0)
