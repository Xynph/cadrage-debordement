extends SceneTree
## Plaquage, ruck et joie d'essai de la vue 3D (match_impacts.gd), sans bibliothèque
## d'animations : clips du modèle de joueur. Coordonnées de test, jamais un vrai match.

const ALLURE_TOLERANCE := 0.3

var failures: Array[String] = []
var metrics := {}

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: ", message)

func _initialize() -> void:
	call_deferred("run")

## Progression du porteur « c » (camp 0) de `depuis` à `x` ; la défense est alignée en x = `ligne`,
## les soutiens de chaque camp derrière. `avance` : part de la course faite (images des temps forts).
func carry(key: String, depuis: float, x: float, ligne: float, avance: float = 1.0) -> Dictionary:
	var players: Array = [{"id": "c", "side": 0, "featured": true, "x": lerpf(depuis, x, avance), "y": 35.0}]
	for i in 5:
		players.append({"id": "a%d" % i, "side": 0, "featured": false, "x": lerpf(depuis, x, avance) - 3.0 - i * 1.5, "y": 27.0 + i * 4.0})
		players.append({"id": "d%d" % i, "side": 1, "featured": false, "x": ligne + (i % 2) * 2.0, "y": 25.0 + i * 5.0})
	return {"scene": {"key": key, "kind": "carry", "possession": 0, "players": players,
		"origin": {"x": depuis, "y": 35.0}, "ball": {"x": x, "y": 35.0}}}

## Corps en capsules (os, os d'arrivée ou longueur, rayon), mêmes volumes que la sonde des contacts du match filmé.
const TRONC_TETE := [["Hips", "Abdomen", 0.13], ["Abdomen", "Torso", 0.14], ["Torso", "Neck", 0.14], ["Head", 0.22, 0.1]]
const CORPS := TRONC_TETE + [["UpperLeg.L", "LowerLeg.L", 0.08], ["UpperLeg.R", "LowerLeg.R", 0.08], ["LowerLeg.L", "Foot.L", 0.06],
	["LowerLeg.R", "Foot.R", 0.06], ["UpperArm.L", "LowerArm.L", 0.06], ["UpperArm.R", "LowerArm.R", 0.06], ["LowerArm.L", "Palm.L", 0.05], ["LowerArm.R", "Palm.R", 0.05]]
## Bras (haut du bras, avant-bras) et corps sans les bras, mêmes rayons que la sonde.
const BRAS := [["UpperArm.L", "LowerArm.L", 0.06], ["UpperArm.R", "LowerArm.R", 0.06], ["LowerArm.L", "Palm.L", 0.05], ["LowerArm.R", "Palm.R", 0.05]]
const SANS_BRAS := TRONC_TETE + [["UpperLeg.L", "LowerLeg.L", 0.08], ["UpperLeg.R", "LowerLeg.R", 0.08], ["LowerLeg.L", "Foot.L", 0.06], ["LowerLeg.R", "Foot.R", 0.06]]
const JAMBES := [["UpperLeg.L", "LowerLeg.L", 0.08], ["UpperLeg.R", "LowerLeg.R", 0.08], ["LowerLeg.L", "Foot.L", 0.06], ["LowerLeg.R", "Foot.R", 0.06]]
## Au-delà : interpénétration franche (sonde des contacts, Léo 25/11/2026).
const FRANC := 0.08
## Bras au contact d'un autre corps : 3 cm au plus (seuil « léger » de la sonde ; match_plancher.gd en tolère 2).
const BRAS_TOLERE := 0.03
const EPAULE := 0.06

static func volumes(rig: Skeleton3D, liste: Array) -> Array:
	var sortie: Array = []
	for v: Array in liste:
		var i := rig.find_bone(v[0])
		if i < 0:
			continue
		var a := rig.global_transform * rig.get_bone_global_pose(i)
		var b: Vector3
		if v[1] is String:
			b = (rig.global_transform * rig.get_bone_global_pose(rig.find_bone(v[1]))).origin
		else:
			b = a.origin + a.basis.y.normalized() * float(v[1])
		sortie.append([a.origin, b, float(v[2])])
	return sortie

static func penetration(va: Array, vb: Array) -> float:
	var pire := -INF
	for s1: Array in va:
		for s2: Array in vb:
			var r := Geometry3D.get_closest_points_between_segments(s1[0], s1[1], s2[0], s2[1])
			pire = maxf(pire, float(s1[2]) + float(s2[2]) - (r[0] as Vector3).distance_to(r[1]))
	return pire

## Pénétration des bras `va` (BRAS) dans les corps `vb`, hors contacts à l'articulation de l'épaule (moins de
## EPAULE du début du haut du bras : c'est le tronc, compté à part par la sonde).
static func bras_dans(va: Array, vb: Array) -> float:
	var pire := -INF
	for x in va.size():
		for s2: Array in vb:
			var r := Geometry3D.get_closest_points_between_segments(va[x][0], va[x][1], s2[0], s2[1])
			if x < 2 and (r[0] as Vector3).distance_to(va[x][0]) < EPAULE:
				continue
			pire = maxf(pire, float(va[x][2]) + float(s2[2]) - (r[0] as Vector3).distance_to(r[1]))
	return pire

## Pire contact par couple : [pénétration (m), instant après le contact (s), images au-delà de 3 cm].
var couples_pires := {}
func noter(view, genre: String, a: String, b: String, p: float) -> void:
	if p <= BRAS_TOLERE:
		return
	var cle := "%s %s%s>%s%s" % [genre, a, "*" if a == view._impacts.plaqueur else "", b, "*" if b == view._impacts.plaqueur else ""]
	var avant: Array = couples_pires.get(cle, [0.0, 0.0, 0])
	avant[2] = int(avant[2]) + 1
	if p > float(avant[0]):
		avant[0] = snappedf(p, 0.001)
		avant[1] = snappedf(view._impacts.depuis, 0.01)
	couples_pires[cle] = avant

## Plus fortes pénétrations de l'image : buste ou tête dans un buste ou une tête (tous couples), et jambe d'un
## joueur debout dans le corps d'un joueur couché (buste à moins de 0,45 m).
func contacts(view) -> Dictionary:
	var ids: Array = []
	for id: String in view._actors:
		if view._actors[id].rig != null and (view._actors[id].rig as Skeleton3D).is_visible_in_tree():
			ids.append(id)
	var sortie := {"tronc_tete": 0.0, "jambe_couche": 0.0, "bras_corps": 0.0}
	for i in ids.size():
		for j in ids.size():
			if i == j:
				continue
			var ra: Skeleton3D = view._actors[ids[i]].rig
			var rb: Skeleton3D = view._actors[ids[j]].rig
			if ra.global_position.distance_to(rb.global_position) > 2.6:
				continue
			if i < j:
				var tt := penetration(volumes(ra, TRONC_TETE), volumes(rb, TRONC_TETE))
				sortie.tronc_tete = maxf(sortie.tronc_tete, tt)
				noter(view, "buste", ids[i], ids[j], tt)
			var torse_a := (ra.global_transform * ra.get_bone_global_pose(ra.find_bone("Torso"))).origin.y
			var torse_b := (rb.global_transform * rb.get_bone_global_pose(rb.find_bone("Torso"))).origin.y
			if torse_a >= 0.45 and torse_b < 0.45:
				sortie.jambe_couche = maxf(sortie.jambe_couche, penetration(volumes(ra, JAMBES), volumes(rb, CORPS)))
			# Bras dans le corps d'un autre (26/11/2026), porteur du ballon compris.
			var bras := bras_dans(volumes(ra, BRAS), volumes(rb, SANS_BRAS))
			sortie.bras_corps = maxf(sortie.bras_corps, bras)
			noter(view, "bras", ids[i], ids[j], bras)
	return sortie

## Ruck (26/11/2026, sonde du ruck : tibia d'un joueur debout planté dans la cuisse d'un couché, jusqu'à 14-18 cm,
## avec des écarts de 0,3 à 0,6 m) : tibia vertical en travers de la cuisse, pieds du joueur dans l'axe de la
## cuisse. Une seule poussée doit l'en sortir, de côté (perpendiculaire à la cuisse), pas le long d'elle.
func jambe_en_travers() -> void:
	var Plancher = load("res://match_plancher.gd")
	var cuisse := [[Vector3(0.0, 0.1, 0.0), Vector3(0.45, 0.1, 0.0), 0.08]]
	var tibia := [[Vector3(0.2, 0.5, 0.0), Vector3(0.2, 0.06, 0.0), 0.06]]
	var pousse: Vector3 = Plancher._hors_des_couches(tibia, Vector3.ZERO, [cuisse], Vector3(0.3, 0.0, 0.0))
	var deplace := [[(tibia[0][0] as Vector3) + pousse, (tibia[0][1] as Vector3) + pousse, 0.06]]
	var reste := penetration(deplace, cuisse)
	metrics.crossed_leg_left_m = snappedf(reste, 0.001)
	metrics.crossed_leg_push_m = snappedf(pousse.length(), 0.001)
	check(reste <= 0.0, "Ruck: one push takes a shin out of the grounded thigh it crosses (%.3f m left)" % reste)
	check(absf(pousse.x) < 0.05 and pousse.length() < 0.25, "Ruck: the push is sideways, not along the thigh (%s)" % pousse)

func clip_de(view, id: String) -> String:
	return str((view._actors[id].animation as AnimationPlayer).current_animation)

## Plaquage : plus courte distance des mains du plaqueur au bassin du porteur, buste du plaqueur au plus bas, pied du
## porteur au plus haut une fois couché, instant où le porteur est couché.
var plaquage := {"mains": INF, "buste": INF, "pieds": 0.0, "a_plat": INF}

static func os_monde(rig: Skeleton3D, nom: String) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone(nom)).origin)

func suivre_plaquage(view, id: String, t: float) -> void:
	var a: Skeleton3D = view._actors[id].rig
	var c: Skeleton3D = view._actors.c.rig
	var bassin := os_monde(c, "Hips")
	if t < 1.0:
		plaquage.mains = minf(plaquage.mains, maxf(os_monde(a, "Palm.L").distance_to(bassin), os_monde(a, "Palm.R").distance_to(bassin)))
	plaquage.buste = minf(plaquage.buste, os_monde(a, "Torso").y)
	if os_monde(c, "Torso").y < 0.4:
		plaquage.a_plat = minf(plaquage.a_plat, t)
		plaquage.pieds = maxf(plaquage.pieds, maxf(os_monde(c, "Foot.L").y, os_monde(c, "Foot.R").y))

func run() -> void:
	var Motion = load("res://match_motion.gd")
	jambe_en_travers()
	var view = load("res://match_view.gd").new()
	root.add_child(view)
	await process_frame
	view.set_process(false)
	# Départ : porteur en x = 40, défense en ligne 22 m devant (x = 62), arrêt du porteur à x = 55.
	view.apply_frame(carry("depart", 40.0, 40.0, 62.0))
	view._process(3.0)
	var arret := Vector3(5.0, 0.0, 0.0)
	# Images des temps forts : le porteur avance par pas de 0,2 s, même fait.
	var peak := 0.0
	var previous := {}
	for id: String in view._actors: previous[id] = (view._actors[id].node as Node3D).position
	var contact_at := -1.0
	var ecart_contact := -1.0
	var chute := false
	var seconds := 0.0
	var mouvement := 15.0 / 6.5
	var pires := {"tronc_tete": 0.0, "jambe_couche": 0.0, "bras_corps": 0.0}
	for frame in 60 * 8:
		var t := frame / 60.0
		if frame % 12 == 0 and t <= mouvement + 0.2:
			view.apply_frame(carry("course", 40.0, 55.0, 62.0, clampf(t / mouvement, 0.0, 1.0)))
		view._process(1.0 / 60.0)
		seconds = t
		# Plaquage puis ruck : personne ne traverse personne (Léo, 25/11/2026 : « pas d'interpénétration franche »).
		if contact_at >= 0.0:
			var c := contacts(view)
			for cle: String in pires:
				pires[cle] = maxf(float(pires[cle]), float(c[cle]))
		for id: String in view._actors:
			var at: Vector3 = (view._actors[id].node as Node3D).position
			if id != "c": peak = maxf(peak, at.distance_to(previous[id]) * 60.0)
			previous[id] = at
		if contact_at < 0.0 and view._impacts.plaquages > 0:
			contact_at = t
			ecart_contact = view._impacts.distance_contact
			var porteur: Vector3 = view._actors.c.node.position
			var plaqueur: Vector3 = view._actors[view._impacts.plaqueur].node.position
			metrics.contact_distance_m = snappedf(porteur.distance_to(plaqueur), 0.01)
			check(porteur.distance_to(plaqueur) < 1.5, "The tackler is within 1.5 m of the carrier at contact (%.2f m)" % porteur.distance_to(plaqueur))
			check(porteur.distance_to(arret) < 0.7, "Contact happens where the engine stops the carry, not 15 m before")
		if contact_at >= 0.0 and view._actors.has(view._impacts.plaqueur):
			suivre_plaquage(view, view._impacts.plaqueur, t - contact_at)
		if contact_at >= 0.0 and clip_de(view, "c").ends_with("Man_Death"):
			chute = true
		if contact_at >= 0.0 and t > contact_at + 2.2:
			break
	check(contact_at >= 0.0, "A tackle happens at the end of the carry")
	metrics.tackle_ruck_torso_head_max_m = snappedf(float(pires.tronc_tete), 0.001)
	metrics.ruck_leg_in_grounded_max_m = snappedf(float(pires.jambe_couche), 0.001)
	check(float(pires.tronc_tete) <= FRANC, "Tackle and ruck: no torso or head inside another (%.3f m)" % pires.tronc_tete)
	check(float(pires.jambe_couche) <= FRANC, "Ruck: no standing leg inside the grounded player (%.3f m)" % pires.jambe_couche)
	metrics.tackle_ruck_arm_in_body_max_m = snappedf(float(pires.bras_corps), 0.001)
	check(float(pires.bras_corps) <= BRAS_TOLERE, "Tackle and ruck: no arm inside another body (%.3f m)" % pires.bras_corps)
	check(chute, "The tackled carrier plays the fall clip")
	# 27/12/2026 : le plaqueur ceinture le porteur et tombe avec lui ; personne ne garde les pieds en l'air.
	check(float(plaquage.mains) <= 0.3, "The tackler wraps the carrier: hands on his hips (%.2f m)" % plaquage.mains)
	check(float(plaquage.buste) <= 0.55, "The tackler goes to ground with the carrier (chest %.2f m high)" % plaquage.buste)
	check(float(plaquage.pieds) <= 0.3, "The grounded carrier keeps his feet down (%.2f m)" % plaquage.pieds)
	check(float(plaquage.a_plat) <= 0.9, "The carrier is on the ground within 0.9 s of the hit (%.2f s)" % plaquage.a_plat)
	metrics.tackle = plaquage.duplicate()
	var taille: float = (view._ball.get_node("BallBody") as Node3D).scale.x
	check(absf(taille - 0.8) < 0.01, "The ball in hand has its true size (%.2f)" % taille)
	check(peak <= Motion.ALLURE_MAX + ALLURE_TOLERANCE, "Tackler and ruck support never exceed sprint pace (peak %.1f m/s)" % peak)
	metrics.pires = couples_pires.duplicate()
	metrics.contact_s = snappedf(contact_at, 0.01)
	metrics.support_peak_mps = snappedf(peak, 0.01)
	# Ruck : 2 à 4 joueurs de chaque camp penchés autour du ballon au sol.
	for camp in [0, 1]:
		var n: int = view._impacts.penches(camp)
		check(n >= 2 and n <= 4, "Ruck: side %d has 2-4 players bent over the ball (%d)" % [camp, n])
		metrics["ruck_side_%d" % camp] = n
	var centre: Vector3 = view._impacts.centre
	var loin := 0.0
	for id: String in view._impacts.ruck:
		var at: Vector3 = view._actors[id].node.position
		loin = maxf(loin, Vector2(at.x - centre.x, at.z - centre.z).length())
		check(absf((view._actors[id].model as Node3D).rotation.x) > 0.4, "Ruck player %s leans over the ball" % id)
	check(loin <= 2.5, "Ruck players gather within 2.5 m of the ball on the ground (%.2f m)" % loin)
	metrics.ruck_farthest_m = snappedf(loin, 0.01)
	var ballon: Vector3 = view._ball.global_position
	check(Vector2(ballon.x - centre.x, ballon.z - centre.z).length() < 1.0 and ballon.y < 0.4 and ballon.y > 0.1, "The ball lies on the grass at the centre of the ruck (%.2f m high)" % ballon.y)
	metrics.ball_height_m = snappedf(ballon.y, 0.01)
	var rig: Skeleton3D = view._actors.c.rig
	var tete := rig.find_bone("Head")
	check(tete >= 0, "The tackled carrier rig includes a head bone")
	if tete >= 0:
		var head := rig.to_global(rig.get_bone_global_pose(tete).origin)
		check(head.y < 0.8, "The tackled carrier lies on the ground (head %.2f m high)" % head.y)
		var local: Vector3 = (view._actors.c.node as Node3D).global_basis.inverse() * (head - (view._actors.c.node as Node3D).global_position)
		metrics.fallen_head_local = [snappedf(local.x, 0.01), snappedf(local.y, 0.01), snappedf(local.z, 0.01)]
	check(view.is_presenting_extended_pass() or view._impacts.depuis >= view._impacts.TENUE, "The director waits for the tackle and ruck")
	# Fait suivant : le ruck se défait, le porteur se relève.
	var suite := carry("suite", 55.0, 58.0, 64.0)
	var attendus: Array = (suite.scene.players as Array).map(func(player: Dictionary) -> String: return str(player.id))
	view.apply_frame(suite)
	for frame in 90: view._process(1.0 / 60.0)
	check(not clip_de(view, "c").ends_with("Man_Death"), "The tackled carrier gets up at the next action")
	check(view._impacts.ruck.is_empty(), "The ruck breaks up at the next action")
	check(view._actors.size() == attendus.size(), "Every player is present after the ruck")
	for id: String in attendus:
		var actor: Dictionary = view._actors.get(id, {})
		var node: Node3D = actor.get("node") as Node3D
		var model: Node3D = actor.get("model") as Node3D
		check(is_instance_valid(node) and is_instance_valid(model) and node.is_visible_in_tree() and model.is_visible_in_tree(), "%s is present and visible after the ruck" % id)
	for id: String in view._actors:
		check(absf((view._actors[id].model as Node3D).rotation.x) < 0.01, "%s stands up straight after the ruck" % id)
	for frame in 300: view._process(1.0 / 60.0)
	# Aucun plaquage sans défenseur à portée.
	var seul := carry("seul", 58.0, 70.0, 95.0)
	view.apply_frame(seul)
	var plaquages: int = view._impacts.plaquages
	for frame in 240: view._process(1.0 / 60.0)
	check(view._impacts.plaquages == plaquages, "No tackle is invented when no defender is within reach")
	# Essai : les coéquipiers du marqueur applaudissent une fois arrivés.
	var essai := carry("essai", 90.0, 100.0, 95.0)
	essai.scene.kind = "try"
	view.apply_frame(essai)
	var applaudissent := 0
	for frame in 60 * 6:
		view._process(1.0 / 60.0)
		var n := 0
		for id: String in view._actors:
			if int(view._actors[id].side) == 0 and id != "c" and clip_de(view, id).ends_with("Man_Clapping"): n += 1
		applaudissent = maxi(applaudissent, n)
	check(applaudissent >= 3, "Teammates of the try scorer applaud (%d)" % applaudissent)
	check(not clip_de(view, "d0").ends_with("Man_Clapping"), "Opponents do not applaud the try")
	metrics.try_clapping = applaudissent
	print("MATCH_CONTACTS_CHECKS ", JSON.stringify({"failures": failures, "metrics": metrics}))
	view.queue_free()
	await process_frame
	quit(1 if not failures.is_empty() else 0)
