extends SceneTree
## Banc des contacts du match 3D : la sonde du match filmé (sonde_contacts.gd) sur des phases posées exprès, sans match à
## jouer (ballons portés rares dans un film) : mêlées formées de plusieurs façons, ballons portés variés jusqu'aux
## replis d'après l'essai. Rapide (sans affichage) et identique d'une version à l'autre : avant/après comparables.
##   godot --headless --path native/godot --script <dépôt>/tools/match-filme/banc_contacts.gd -- [--cas melee,maul] [--graines 1,2,3] [--ips 30] [--sortie x.json]

## Durée d'une image (s), option --ips.
var pas := 1.0 / 30.0
const TICK := 0.32

var sonde: Node
var tirage := RandomNumberGenerator.new()


func _initialize() -> void:
	call_deferred("run")


func _option(nom: String, defaut: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find(nom)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else defaut


func _vue():
	var view = load("res://match_view.gd").new()
	root.add_child(view)
	view.set_process(false)
	view.set_gestes(true)
	view.set_live_cadence(1)
	sonde.vue = view
	return view


func _pas(view, n: int) -> void:
	# `n` : images à 30 par seconde.
	for i in roundi(n / 30.0 / pas):
		_image(view)


func _image(view) -> void:
	var coupe: bool = view._camera_cut
	var debut := Time.get_ticks_usec()
	view._process(pas)
	calcul_us += Time.get_ticks_usec() - debut
	sonde._process(pas)
	_continuite(view, coupe)


## Continuité d'une image à l'autre des joueurs de la mêlée ou du ballon porté : main (repère du joueur) et corps écarté
## de sa place, mesuré au sol. phase -> [plus grand saut de main (m), sauts de plus de 10 cm, plus grand saut du corps (m),
## mains mesurées, sauts du corps de plus de 15 cm].
var continuite := {}
var sauts_corps: Array = []
var _avant := {}
var calcul_us := 0
func _continuite(view, coupe: bool) -> void:
	var qui := {}
	var f = view._formations
	if f != null and f.active() and str(f.formation.type) in ["melee", "sortie_melee"]:
		for id: String in f.formation.places:
			qui[id] = "melee"
	if str(view.mise_en_scene().phase) in ["maul", "essai_maul"]:
		for id: String in view.mise_en_scene().cast:
			qui[id] = "maul"
	var vus := {}
	for id: String in view._actors:
		var entry: Dictionary = view._actors[id]
		if entry.rig == null:
			continue
		var node: Node3D = entry.node
		var places: Array = [(entry.model as Node3D).global_position - node.global_position]
		for main: String in ["Palm.L", "Palm.R"]:
			places.append(node.to_local(entry.rig.to_global(entry.rig.get_bone_global_pose(entry.rig.find_bone(main)).origin)))
		vus[id] = places
		if coupe or not _avant.has(id) or not qui.has(id) or id == view._carrier_id:
			continue
		var c: Array = continuite.get(qui[id], [0.0, 0, 0.0, 0, 0])
		var pas_corps := snappedf((places[0] as Vector3).distance_to(_avant[id][0]), 0.001)
		c[2] = maxf(c[2], pas_corps)
		c[4] += 1 if pas_corps > 0.15 else 0
		if pas_corps > 0.1:
			sauts_corps.append([pas_corps, qui[id], id, sonde.images, snappedf((places[0] as Vector3).length(), 0.01)])
		for k in [1, 2]:
			var saut: float = (places[k] as Vector3).distance_to(_avant[id][k])
			c[0] = maxf(c[0], snappedf(saut, 0.001))
			c[1] += 1 if saut > 0.1 else 0
			c[3] += 1
		continuite[qui[id]] = c
	_avant = vus


## Mêlée du moteur (mêmes places que tests/godot-match-formations.gd), avec du jeu courant avant et après.
func _scene(kind: String, cle: String, bx: float, by: float, possession: int, featured: String, ecart: float) -> Dictionary:
	var players: Array = []
	for side in 2:
		var dir := 1.0 if possession == 0 else -1.0
		var attack := side == possession
		for slot in 15:
			var x := bx + (-dir if attack else dir) * (13.0 + (slot - 8) * 2.8)
			var y := 7.0 + (slot - 8) * 9.3
			if slot < 8:
				x = bx + (-1.0 if side == 0 else 1.0) * (1.5 + slot % 3 * 2.1)
				y = by + (floorf(slot / 3.0) - 1.0) * 2.7
			players.append({"id": "s%d_%d" % [side, slot], "side": side, "slot": slot, "x": x + tirage.randf_range(-ecart, ecart),
				"y": clampf(y + tirage.randf_range(-ecart, ecart), 0.0, 70.0), "featured": "s%d_%d" % [side, slot] == featured})
	return {"key": JSON.stringify([1, cle]), "kind": kind, "possession": possession, "players": players,
		"ball": {"x": bx, "y": by}, "origin": {"x": bx, "y": by}}


func _melee(graine: int) -> void:
	tirage.seed = graine
	var view = _vue()
	var bx := 40.0 + graine % 5 * 5.0
	var possession := graine % 2
	# Départ : jeu courant autour du point (les avants arrivent en courant), ou loin (coupe sur la mêlée formée).
	var loin := graine % 3 == 0
	view.apply_frame({"scene": _scene("carry", "jeu%d" % graine, bx + (25.0 if loin else 0.0), 35.0, possession, "s%d_12" % possession, 4.0)})
	_pas(view, 60)
	view.apply_frame({"scene": _scene("scrum", "melee%d" % graine, bx, 35.0, possession, "", 0.0)})
	_pas(view, 130)
	var porteur: String = ["s%d_7", "s%d_12", ""][graine % 3]
	view.apply_frame({"scene": _scene("setpiece-win", "sortie%d" % graine, bx, 35.0, possession, porteur % possession if "%" in porteur else "", 0.0)})
	_pas(view, 60)
	view.apply_frame({"scene": _scene("carry", "suite%d" % graine, bx + 8.0, 30.0, possession, "s%d_12" % possession, 3.0)})
	_pas(view, 60)
	_avant = {}
	view.free()


func _direct(frames: Array, index: int) -> Dictionary:
	var events: Array = []
	for earlier in index + 1:
		events.append_array(frames[earlier].events)
	return {"scene": frames[index].scene, "teams": frames[index].teams, "events": events, "paused": false}


## Séquence du moteur (touche, ballon porté, essai), avec les places de chacun dérangées et un autre porteur désigné.
func _maul(graine: int) -> void:
	tirage.seed = graine
	var frames: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../../tests/fixtures/match-gestes-sequence.json"))).frames
	if graine > 0:
		var porteur := graine % 8
		for frame: Dictionary in frames:
			var kind: String = frame.scene.kind
			for player: Dictionary in frame.scene.players:
				if kind in ["setpiece-win", "try"] and int(player.side) == int(frame.scene.possession):
					player.featured = int(player.slot) == porteur
				if kind != "lineout":
					player.x = clampf(float(player.x) + tirage.randf_range(-2.5, 2.5), 0.0, 100.0)
					player.y = clampf(float(player.y) + tirage.randf_range(-2.5, 2.5), 0.0, 70.0)
	var view = _vue()
	var gestes: RefCounted = view._gestes
	view.apply_frame(_direct(frames, 0))
	view._process(1.0)
	var index := 0
	var since := 0.0
	var clock := 0.0
	while (index < frames.size() - 1 or gestes.active()) and clock < 60.0:
		since += pas
		clock += pas
		if index < frames.size() - 1 and since >= TICK and not view.is_presenting_extended_pass():
			index += 1
			since = 0.0
			view.apply_frame(_direct(frames, index))
		_image(view)
	_avant = {}
	view.free()


func run() -> void:
	sonde = load(ProjectSettings.globalize_path("res://").path_join("../../tools/match-filme/sonde_contacts.gd")).new()
	root.add_child(sonde)
	sonde.set_process(false)
	sonde.bras_pires_max = 1000000
	var debut := Time.get_ticks_msec()
	pas = 1.0 / float(_option("--ips", "30"))
	var cas := _option("--cas", "melee,maul").split(",")
	for g: String in _option("--graines", "0,1,2,3").split(","):
		if "melee" in cas:
			_melee(int(g))
		if "maul" in cas:
			_maul(int(g))
	var bilan: Dictionary = sonde.bilan()
	bilan["bras_croises_tous"] = sonde.bras_pires
	bilan["continuite"] = continuite
	sauts_corps.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	bilan["sauts_corps"] = sauts_corps.slice(0, 40)
	var sortie := _option("--sortie", "")
	if not sortie.is_empty():
		FileAccess.open(sortie, FileAccess.WRITE).store_string(JSON.stringify(bilan))
	for p: String in bilan.resume:
		var r: Dictionary = bilan.resume[p]
		if int(r.couples_images_proches) > 0:
			print("BANC_CONTACTS ", p, " couples=", r.couples_images_proches, " bras_bras=", r.membres.bras_bras.max_m, "/", r.membres.bras_bras.au_dela_4_cm,
				" bras_corps=", r.membres.bras_corps.max_m, "/", r.membres.bras_corps.couples, " bustes_tetes=", r.tronc_tete_max_m, "/", r.couples_franc_tronc_tete,
				" jambes=", r.membres.jambes.max_m, "/", r.membres.jambes.couples)
	print("BANC_CONTACTS_MAINS ", JSON.stringify(continuite))
	print("BANC_CONTACTS_FIN images=", sonde.images, " calcul_ms_par_image=", snappedf(calcul_us / 1000.0 / maxf(1.0, sonde.images), 0.01), " duree_s=", (Time.get_ticks_msec() - debut) / 1000.0)
	quit()
