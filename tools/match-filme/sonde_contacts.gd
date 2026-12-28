extends Node
## Sonde des contacts (CD_MESURE_CONTACTS=1, match filmé seulement ; Léo, 25/11/2026 : « pas
## d'interpénétration franche » entre joueurs). À chaque image, après toutes les poses de la vue 3D
## (plancher et dégagement compris), mesure pour chaque couple de joueurs proches la plus forte
## pénétration entre leurs corps entiers (tronc, tête, bras, jambes ; volumes capsules, mêmes rayons
## que la sonde du ruck), et la range par phase : mêlée, maul (ballon porté), plaquage, touche,
## ruck/joueur au sol, joueurs debout entre eux. Images du ralenti de l'essai non comptées (elles
## rejouent des poses déjà vues).
## Rend, par phase : couples-images et épisodes au-delà de FRANC (franc) et de LEGER, images touchées,
## pénétration maximale, os les plus en cause ; et les pires épisodes (instant simulé, couple, os).
## CD_CONTACTS_CAPTURES=<dossier> : les premiers épisodes francs de chaque phase (au plus
## CAPTURES_PAR_PHASE) sont photographiés sous deux angles par deux vues secondaires du même monde.

const FRANC := 0.08
const LEGER := 0.03
const FIN := 0.04
const PORTEE := 2.6
const COUCHE := 0.45
const CORPS := [["Hips", "Abdomen", 0.13], ["Abdomen", "Torso", 0.14], ["Torso", "Neck", 0.14], ["Head", 0.22, 0.1],
	["UpperLeg.L", "LowerLeg.L", 0.08], ["UpperLeg.R", "LowerLeg.R", 0.08], ["LowerLeg.L", "Foot.L", 0.06], ["LowerLeg.R", "Foot.R", 0.06],
	["UpperArm.L", "LowerArm.L", 0.06], ["UpperArm.R", "LowerArm.R", 0.06], ["LowerArm.L", "Palm.L", 0.05], ["LowerArm.R", "Palm.R", 0.05]]
const PHASES := ["melee", "maul", "plaquage", "touche", "ruck_sol", "debout"]
## Bustes et têtes (bras et jambes exclus) : en mêlée et au ballon porté, les bras liés et les
## épaules au contact sont voulus ; seuls les bustes et les têtes qui se confondent sont des fautes.
const TRONC_TETE := ["Hips", "Abdomen", "Torso", "Head"]
## Membres en cause (26/11/2026, contacts 3D 2e étape : bras dans les corps, jambes au ruck), par couple
## d'os : bras dans le corps de l'autre (tronc, tête ou jambes), épaule dans le corps de l'autre (haut du
## bras touché à moins de EPAULE de l'articulation : le tronc lui-même, qu'aucune pose du bras ne sort),
## bras contre bras, jambe dans l'autre (hors bras), tronc ou tête contre tronc ou tête. Pour chacune, par
## phase : couples-images, épisodes et images au-delà de FRANC, pénétration maximale et moyenne.
const CATEGORIES := ["bras_corps", "epaule", "bras_bras", "jambes", "tronc_tete"]
const EPAULE := 0.06
const CAPTURES_PAR_PHASE := 2
## Vitrines (25/11/2026) : mêlée et ballon porté photographiés formés, VITRINE_DELAI s après leur début,
## au plus VITRINES fois chacun, quels que soient les contacts (pour juger l'allure, pas une faute).
const VITRINE_DELAI := 1.6
const VITRINES := 2
const PIRES_MAX := 80

## CD_CONTACTS_PHASES : phases mesurées, séparées par des virgules (film long plus rapide) ; vide : toutes.
var phases_voulues: PackedStringArray = OS.get_environment("CD_CONTACTS_PHASES").split(",", false)
var vue: Node
var temps := 0.0
var images := 0
var images_rejeu := 0
var par_phase: Dictionary = {}
var _precedents: Dictionary = {}
var pires: Array = []
var dossier_captures := ""
var vues: Array = []
var captures: Array = []
var _captures_phase: Dictionary = {}
var _capture_due := -1
var _capture_info: Dictionary = {}
## Mêlée : épisodes de bustes ou têtes confondus, avec l'état de chaque joueur (diagnostic).
var melee_tt: Array = []
## Ballon porté : mêmes épisodes (26/11/2026 : têtes l'une dans l'autre en arrivant au ballon porté).
var maul_tt: Array = []
## Bras contre bras au-delà de FIN en mêlée et au ballon porté : les pires, avec le rôle de chacun.
var bras_pires: Array = []
var bras_pires_max := 400
var _vitrine_debut: Dictionary = {}
var _vitrines: Dictionary = {}
var _precedents_tt: Dictionary = {}
## Os -> os -> catégorie (CATEGORIES) ; couples « a>b:catégorie » au-delà de FRANC à l'image précédente.
var _categories: Dictionary = {}
var _precedents_membres: Dictionary = {}
## Sortie de mêlée par un avant détaché avec le ballon (n° 8 ; Léo, 25/11/2026 : il traversait les
## paquets encore liés). Fenêtre de SORTIE_FENETRE s depuis l'annonce : couples de ce porteur avec
## tout autre joueur (corps entiers), et tous les couples de la mêlée pendant la fenêtre.
const SORTIE_FENETRE := 3.0
var _sortie_id := ""
var _sortie_debut := -INF
var _sortie_vus: Dictionary = {}
const SORTIE_VITRINES := [0.6, 1.4]
const SORTIE_VITRINES_MAX := 6
var _sortie_photos: Dictionary = {}
var _sortie_vitrines := 0
var sortie_n8 := {"sorties": 0, "images": 0, "couples_franc": 0, "episodes_franc": 0, "couples_franc_tronc_tete": 0,
	"penetration_max_m": 0.0, "os": {}, "pires": [], "couples_franc_en_course": 0, "en_course_max_m": 0.0}


func _init() -> void:
	process_priority = 100002
	dossier_captures = OS.get_environment("CD_CONTACTS_CAPTURES")
	for p: String in PHASES:
		var membres := {}
		for c: String in CATEGORIES:
			membres[c] = {"couples": 0, "episodes": 0, "images": 0, "max_m": 0.0, "somme_m": 0.0, "fins": 0}
		par_phase[p] = {"images_couples": 0, "images_franc": 0, "couples_franc": 0, "episodes_franc": 0, "couples_leger": 0,
			"episodes_leger": 0, "penetration_max_m": 0.0, "somme_franc_m": 0.0, "os": {}, "couples_franc_tronc_tete": 0,
			"tronc_tete_max_m": 0.0, "os_tronc_tete": {}, "membres": membres}
	for x: Array in CORPS:
		var ligne := {}
		for y: Array in CORPS:
			ligne[str(y[0])] = categorie(str(x[0]), str(y[0]))
		_categories[str(x[0])] = ligne


## Catégorie (CATEGORIES) du contact entre l'os `x` d'un joueur et l'os `y` d'un autre (noms de CORPS).
static func categorie(x: String, y: String) -> String:
	var bras_x := x.begins_with("UpperArm") or x.begins_with("LowerArm")
	var bras_y := y.begins_with("UpperArm") or y.begins_with("LowerArm")
	if bras_x and bras_y:
		return "bras_bras"
	if bras_x or bras_y:
		return "bras_corps"
	if x in TRONC_TETE and y in TRONC_TETE:
		return "tronc_tete"
	return "jambes"


func _ready() -> void:
	if dossier_captures.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(dossier_captures)
	for i in 2:
		var v := SubViewport.new()
		v.size = Vector2i(960, 720)
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var c := Camera3D.new()
		c.fov = 38.0
		v.add_child(c)
		add_child(v)
		vues.append(v)


static func segments(rig: Skeleton3D) -> Array:
	var g := rig.global_transform
	var liste: Array = []
	for v: Array in CORPS:
		var i := rig.find_bone(v[0])
		if i < 0:
			continue
		var a := g * rig.get_bone_global_pose(i)
		var b: Vector3
		if v[1] is String:
			var j := rig.find_bone(v[1])
			if j < 0:
				continue
			b = (g * rig.get_bone_global_pose(j)).origin
		else:
			b = a.origin + a.basis.y.normalized() * float(v[1])
		liste.append([a.origin, b, float(v[2]), str(v[0])])
	return liste


func _couche(rig: Skeleton3D) -> bool:
	var t := rig.find_bone("Torso")
	return t >= 0 and (rig.global_transform * rig.get_bone_global_pose(t)).origin.y < COUCHE


## Phase du couple (a, b) à cette image.
func _phase(a: String, b: String, couches: Dictionary) -> String:
	var ch = vue.get("_choregraphie")
	if ch != null and bool(ch.actif) and (ch.stages(a) or ch.stages(b)):
		# Un seul des deux peut avoir une piste (l'autre reste sur la vue) : pas d'état pour lui.
		var etats := [str(ch.etat(a)) if ch.stages(a) else "", str(ch.etat(b)) if ch.stages(b) else ""]
		if "melee" in etats:
			return "melee"
		if "maul" in etats:
			return "maul"
		for e: String in etats:
			if e in ["plaquage", "plaquage_rate", "plaque"]:
				return "plaquage"
		for e: String in etats:
			if e in ["ruck", "au_sol", "aplati"]:
				return "ruck_sol"
		return "ruck_sol" if couches.has(a) or couches.has(b) else "debout"
	var f = vue.get("_formations")
	var type := ""
	if f != null:
		type = str(f.formation.get("type", ""))
		if type in ["melee", "sortie_melee"] and ((f.formation.places as Dictionary).has(a) or (f.formation.places as Dictionary).has(b)):
			return "melee"
	var m = vue.mise_en_scene()
	var ph := str(m.get("phase")) if m != null else ""
	if ph in ["maul", "essai_maul"] and (m.stages(a) or m.stages(b)):
		return "maul"
	if type == "touche" or ph == "touche" or str(vue._kind) == "lineout":
		return "touche"
	var imp = vue.get("_impacts")
	if imp != null:
		if str(imp.phase) != "" and (a in [imp.plaqueur, imp.porteur] or b in [imp.plaqueur, imp.porteur]):
			return "plaquage"
		if (imp.ruck as Dictionary).has(a) or (imp.ruck as Dictionary).has(b):
			return "ruck_sol"
	if couches.has(a) or couches.has(b):
		return "ruck_sol"
	return "debout"


func _etat_melee(id: String) -> Dictionary:
	var e := {"id": id.right(6)}
	var f = vue.get("_formations")
	if f != null:
		e["type"] = str(f.formation.get("type", ""))
		e["role"] = str(f.formation.roles.get(id, ""))
		e["posture"] = f.posture_de(id)
		e["temps"] = snappedf(float(f.temps), 0.01)
		e["libere"] = bool(f.libere)
		if (f.formation.places as Dictionary).has(id):
			var p: Vector2 = f.formation.places[id]
			var n: Vector3 = (vue._actors[id].node as Node3D).position
			e["ecart_place"] = snappedf(Vector2(n.x + 50.0, n.z + 35.0).distance_to(p), 0.01)
			e["place"] = [snappedf(p.x - float(f.formation.centre.x), 0.01), snappedf(p.y - float(f.formation.centre.y), 0.01)]
	e["pitch"] = snappedf((vue._actors[id].model as Node3D).rotation.x, 0.01)
	e["lacet"] = snappedf((vue._actors[id].node as Node3D).rotation.y, 0.01)
	e["mis_en_scene"] = f._mis_en_scene(id) if f != null else false
	e["geste"] = not (vue._actors[id].get("geste", {}) as Dictionary).is_empty()
	return e


## Ballon porté : rôle, équipe, liaison et instant du geste de chaque joueur (diagnostic des bustes/têtes).
func _etat_maul(id: String) -> Dictionary:
	var e := {"id": id.right(6)}
	var m = vue.mise_en_scene()
	if m != null:
		var membre: Dictionary = (m.get("cast") as Dictionary).get(id, {}) if m.get("cast") is Dictionary else {}
		e["role"] = str(membre.get("role", ""))
		e["camp"] = int(membre.get("team", -1))
		e["rejoint"] = snappedf(float(membre.get("join", -1.0)), 0.01)
		e["lie"] = bool(m.lie(id)) if m.has_method("lie") else false
		e["temps"] = snappedf(float(m.get("time")), 0.01)
		e["phase"] = str(m.get("phase"))
	var ch = vue.get("_choregraphie")
	if ch != null and bool(ch.actif) and ch.stages(id):
		e["etat_chore"] = str(ch.etat(id))
	e["pitch"] = snappedf((vue._actors[id].model as Node3D).rotation.x, 0.01)
	return e


func _qui(id: String) -> String:
	var g = vue.mise_en_scene()
	if g != null and (g.cast as Dictionary).has(id):
		return "%s %s%s %s" % [id.right(5), g.cast[id].get("role", ""), g.cast[id].get("team", ""), g.cast[id].get("slot", "")]
	var f = vue.get("_formations")
	if f != null and (f.formation.get("places", {}) as Dictionary).has(id):
		var p: Vector2 = f.formation.places[id]
		return "%s %s (%.2f, %.2f)" % [id.right(5), f.formation.roles.get(id, ""), p.x - float(f.formation.centre.x), p.y - float(f.formation.centre.y)]
	return id.right(5)


func _photographier(info: Dictionary) -> void:
	var p: Vector3 = info.point
	var a: Node3D = vue._actors[info.a].node
	var b: Node3D = vue._actors[info.b].node
	var axe := b.global_position - a.global_position
	axe.y = 0.0
	axe = axe.normalized() if axe.length() > 0.05 else Vector3.RIGHT
	var cote := Vector3(-axe.z, 0.0, axe.x)
	var poses := [[p + cote * 3.4 + Vector3.UP * 1.2, p], [p + cote * -2.6 + axe * 1.6 + Vector3.UP * 0.6, p]]
	for i in 2:
		(vues[i] as SubViewport).world_3d = (vue as Node).get_viewport().find_world_3d()
		var cam: Camera3D = vues[i].get_child(0)
		cam.global_transform = Transform3D(Basis.IDENTITY, poses[i][0]).looking_at(poses[i][1], Vector3.UP)
		vues[i].render_target_update_mode = SubViewport.UPDATE_ONCE
	_capture_info = info
	_capture_due = images + 2


func _enregistrer() -> void:
	var n := captures.size() + 1
	var fichiers: Array = []
	for i in 2:
		var nom := "contact-%02d-%s-%s.png" % [n, _capture_info.phase, ["cote", "face"][i]]
		(vues[i] as SubViewport).get_texture().get_image().save_png(dossier_captures.path_join(nom))
		fichiers.append(nom)
	var c := _capture_info.duplicate()
	c.erase("point")
	c["fichiers"] = fichiers
	captures.append(c)
	_capture_due = -1


func _process(delta: float) -> void:
	temps += delta
	if vue == null or not is_instance_valid(vue):
		vue = get_tree().root.find_child("NativeMatchView", true, false)
		if vue == null:
			return
	if not vue.is_visible_in_tree():
		return
	if _capture_due >= 0 and images >= _capture_due:
		_enregistrer()
	if bool(vue._rejeu.actif):
		images_rejeu += 1
		return
	images += 1
	var ids: Array = []
	var corps: Dictionary = {}
	var racines: Dictionary = {}
	var couches: Dictionary = {}
	for id: String in vue._actors:
		var rig: Skeleton3D = vue._actors[id].rig
		if rig == null or not rig.is_visible_in_tree():
			continue
		ids.append(id)
		corps[id] = segments(rig)
		racines[id] = (vue._actors[id].node as Node3D).global_position
		if _couche(rig):
			couches[id] = true
	_suivre_sortie()
	var sortie_vus: Dictionary = {}
	var vus: Dictionary = {}
	var vus_tt: Dictionary = {}
	var touchees: Dictionary = {}
	var touchees_m: Dictionary = {}
	var vus_m: Dictionary = {}
	var vus_phase: Dictionary = {}
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: String = ids[i]
			var b: String = ids[j]
			if (racines[a] as Vector3).distance_to(racines[b]) > PORTEE:
				continue
			var phase := _phase(a, b, couches)
			if not phases_voulues.is_empty() and phase not in phases_voulues:
				continue
			par_phase[phase].images_couples += 1
			if phase in ["melee", "maul"]:
				var v: Array = vus_phase.get(phase, [Vector3.ZERO, 0, a, b])
				v[0] = (v[0] as Vector3) + (racines[a] as Vector3) + (racines[b] as Vector3)
				v[1] = int(v[1]) + 2
				vus_phase[phase] = v
			var max_p := -INF
			var detail := ""
			var point := Vector3.ZERO
			var max_t := -INF
			var detail_t := ""
			var max_m := {}
			var max_os := {}
			var max_ou: Array = []
			for s1: Array in corps[a]:
				var ligne: Dictionary = _categories[s1[3]]
				for s2: Array in corps[b]:
					var r := Geometry3D.get_closest_points_between_segments(s1[0], s1[1], s2[0], s2[1])
					var p := float(s1[2]) + float(s2[2]) - (r[0] as Vector3).distance_to(r[1])
					var cat: String = ligne[s2[3]]
					if cat == "bras_corps" and p > FRANC and ((str(s1[3]).begins_with("UpperArm") and (r[0] as Vector3).distance_to(s1[0]) < EPAULE)
							or (str(s2[3]).begins_with("UpperArm") and (r[1] as Vector3).distance_to(s2[0]) < EPAULE)):
						cat = "epaule"
					if p > float(max_m.get(cat, -INF)):
						max_m[cat] = p
						max_os[cat] = "%s/%s" % [s1[3], s2[3]]
						if cat == "bras_bras":
							# Distance (cm) du contact au haut de chaque os : 0 = épaule contre épaule, qu'aucune pose du bras ne sépare.
							max_ou = [roundi((r[0] as Vector3).distance_to(s1[0]) * 100.0), roundi((r[1] as Vector3).distance_to(s2[0]) * 100.0)]
					if p > max_p:
						max_p = p
						detail = "%s/%s" % [s1[3], s2[3]]
						point = ((r[0] as Vector3) + (r[1] as Vector3)) * 0.5
					if p > max_t and str(s1[3]) in TRONC_TETE and str(s2[3]) in TRONC_TETE:
						max_t = p
						detail_t = "%s/%s" % [s1[3], s2[3]]
			if max_t > FRANC and phase == "melee" and _precedents_tt.get(a + ">" + b, false) == false and melee_tt.size() < 40:
				melee_tt.append({"t": snappedf(temps, 0.01), "image": images, "os": detail_t, "p": snappedf(max_t, 0.001),
					"a": _etat_melee(a), "b": _etat_melee(b)})
			if max_t > FRANC and phase == "maul" and _precedents_tt.get(a + ">" + b, false) == false and maul_tt.size() < 40:
				maul_tt.append({"t": snappedf(temps, 0.01), "image": images, "os": detail_t, "p": snappedf(max_t, 0.001),
					"a": _etat_maul(a), "b": _etat_maul(b)})
			vus_tt[a + ">" + b] = max_t > FRANC
			for cat: String in max_m:
				var m: Dictionary = par_phase[phase].membres[cat]
				# Maximum relevé même sous FRANC, et couples-images au-delà de FIN (bras croisés des liaisons).
				m.max_m = maxf(float(m.max_m), snappedf(float(max_m[cat]), 0.001))
				if float(max_m[cat]) > FIN:
					m.fins += 1
					if cat == "bras_bras" and phase in ["melee", "maul"]:
						bras_pires.append({"t": snappedf(temps, 0.01), "phase": phase, "p": snappedf(float(max_m[cat]), 0.001), "os": max_os[cat],
							"a": _qui(a), "b": _qui(b), "ou_cm": max_ou, "porteur": str(vue._carrier_id) in [a, b]})
						if bras_pires.size() > bras_pires_max:
							bras_pires.sort_custom(func(x, y): return x.p > y.p)
							bras_pires.resize(60)
				if float(max_m[cat]) <= FRANC:
					continue
				var cle_m := a + ">" + b + ":" + cat
				m.couples += 1
				m.somme_m = float(m.somme_m) + float(max_m[cat])
				touchees_m[phase + ":" + cat] = true
				vus_m[cle_m] = true
				if not _precedents_membres.has(cle_m):
					m.episodes += 1
			if not _sortie_id.is_empty() and _sortie_id in [a, b] and max_p > FRANC:
				_compter_sortie(a, b, max_p, max_t, detail, sortie_vus, phase)
			if max_t > FRANC:
				var st: Dictionary = par_phase[phase]
				st.couples_franc_tronc_tete += 1
				st.tronc_tete_max_m = maxf(float(st.tronc_tete_max_m), snappedf(max_t, 0.001))
				st.os_tronc_tete[detail_t] = int(st.os_tronc_tete.get(detail_t, 0)) + 1
			if max_p <= LEGER:
				continue
			var s: Dictionary = par_phase[phase]
			var cle := a + ">" + b
			var nouveau := not _precedents.has(cle)
			if max_p > FRANC:
				s.couples_franc += 1
				touchees[phase] = true
				s.penetration_max_m = maxf(float(s.penetration_max_m), snappedf(max_p, 0.001))
				s.somme_franc_m = float(s.somme_franc_m) + max_p
				var cle_os := detail
				s.os[cle_os] = int(s.os.get(cle_os, 0)) + 1
				vus[cle] = "franc"
				if nouveau or _precedents[cle] != "franc":
					s.episodes_franc += 1
					var e := {"phase": phase, "t": snappedf(temps, 0.01), "image": images, "a": a, "b": b, "os": detail,
						"penetration": snappedf(max_p, 0.001), "a_couche": couches.has(a), "b_couche": couches.has(b),
						"porteur": str(vue._carrier_id), "kind": str(vue._kind)}
					if pires.size() < PIRES_MAX:
						pires.append(e)
					if not vues.is_empty() and _capture_due < 0 and int(_captures_phase.get(phase, 0)) < CAPTURES_PAR_PHASE and max_p >= 0.12:
						_captures_phase[phase] = int(_captures_phase.get(phase, 0)) + 1
						var info := e.duplicate()
						info["point"] = point
						_photographier(info)
			else:
				s.couples_leger += 1
				vus[cle] = "leger"
				if nouveau:
					s.episodes_leger += 1
	for phase: String in touchees:
		par_phase[phase].images_franc += 1
	for cle: String in touchees_m:
		var parts := cle.split(":")
		par_phase[parts[0]].membres[parts[1]].images += 1
	_precedents_membres = vus_m
	_precedents = vus
	_precedents_tt = vus_tt
	_sortie_vus = sortie_vus
	for phase: String in ["melee", "maul"]:
		if not vus_phase.has(phase):
			_vitrine_debut.erase(phase)
			continue
		if not _vitrine_debut.has(phase):
			_vitrine_debut[phase] = temps
		elif temps - float(_vitrine_debut[phase]) >= VITRINE_DELAI and int(_vitrines.get(phase, 0)) < VITRINES and _capture_due < 0 and not vues.is_empty():
			var v: Array = vus_phase[phase]
			_vitrines[phase] = int(_vitrines.get(phase, 0)) + 1
			_vitrine_debut[phase] = INF
			_photographier({"phase": "vitrine-" + phase, "t": snappedf(temps, 0.01), "image": images, "a": v[2], "b": v[3],
				"point": (v[0] as Vector3) / float(v[1]) + Vector3.UP * 0.9})


## Porteur suivi à la sortie de mêlée : l'avant que le moteur détache avec le ballon (pas le demi qui
## ramasse), pendant SORTIE_FENETRE s depuis l'annonce de la sortie.
func _suivre_sortie() -> void:
	var f = vue.get("_formations")
	if f != null and str(f.formation.get("type", "")) == "sortie_melee":
		var p := str(f.formation.get("porteur", ""))
		if not p.is_empty() and str(f.formation.roles.get(p, "")) != "demi_sortie" and p != _sortie_id:
			_sortie_id = p
			_sortie_debut = temps
			sortie_n8.sorties += 1
	if not _sortie_id.is_empty() and (temps - _sortie_debut > SORTIE_FENETRE or not vue._actors.has(_sortie_id)):
		_sortie_id = ""
	if not _sortie_id.is_empty():
		sortie_n8.images += 1
		# Vitrines de la sortie (allure, pas une faute) : n° 8 sur le flanc puis le long du paquet adverse.
		var depuis := temps - _sortie_debut
		var due := SORTIE_VITRINES.filter(func(d: float) -> bool: return depuis >= d and not _sortie_photos.has("%s@%s" % [_sortie_id, d]))
		if not due.is_empty() and _capture_due < 0 and not vues.is_empty() and _sortie_vitrines < SORTIE_VITRINES_MAX and f != null:
			var voisin := ""
			for id: String in f.formation.places:
				if str(f.formation.roles.get(id, "")) == "pack" and vue._actors.has(id):
					voisin = id
					break
			if not voisin.is_empty():
				_sortie_photos["%s@%s" % [_sortie_id, due[0]]] = true
				_sortie_vitrines += 1
				var n8: Vector3 = (vue._actors[_sortie_id].node as Node3D).global_position
				_photographier({"phase": "vitrine-sortie-n8", "t": snappedf(temps, 0.01), "image": images, "a": _sortie_id,
					"b": voisin, "depuis_sortie": snappedf(depuis, 0.01), "point": n8 + Vector3.UP * 0.9})


func _compter_sortie(a: String, b: String, max_p: float, max_t: float, detail: String, sortie_vus: Dictionary, phase: String = "") -> void:
	var cle := a + ">" + b
	sortie_vus[cle] = true
	sortie_n8.couples_franc += 1
	# Une fois sorti du paquet (0,2 s) : plus aucun contact voulu (liaison).
	if temps - _sortie_debut > 0.2:
		sortie_n8.couples_franc_en_course += 1
		sortie_n8.en_course_max_m = maxf(float(sortie_n8.en_course_max_m), snappedf(max_p, 0.001))
	if max_t > FRANC:
		sortie_n8.couples_franc_tronc_tete += 1
	sortie_n8.penetration_max_m = maxf(float(sortie_n8.penetration_max_m), snappedf(max_p, 0.001))
	sortie_n8.os[detail] = int(sortie_n8.os.get(detail, 0)) + 1
	if not _sortie_vus.has(cle):
		sortie_n8.episodes_franc += 1
		var autre := b if a == _sortie_id else a
		var f = vue.get("_formations")
		if (sortie_n8.pires as Array).size() < 30:
			(sortie_n8.pires as Array).append({"t": snappedf(temps, 0.01), "depuis_sortie": snappedf(temps - _sortie_debut, 0.01),
				"image": images, "autre": autre.right(6), "role_autre": str(f.formation.roles.get(autre, "")) if f != null else "",
				"os": detail, "penetration": snappedf(max_p, 0.001), "libere": bool(f.libere) if f != null else true,
				"phase": phase, "kind": str(vue._kind), "porteur_n8": str(vue._carrier_id) == _sortie_id,
				"protege": not (f.entiers() as Dictionary).is_empty() if f != null and f.has_method("entiers") else false})


func bilan() -> Dictionary:
	var resume := {}
	for p: String in PHASES:
		var s: Dictionary = par_phase[p]
		var os_tries: Array = []
		for k: String in s.os:
			os_tries.append([k, s.os[k]])
		os_tries.sort_custom(func(x, y): return x[1] > y[1])
		var os_tt: Array = []
		for k: String in s.os_tronc_tete:
			os_tt.append([k, s.os_tronc_tete[k]])
		os_tt.sort_custom(func(x, y): return x[1] > y[1])
		var membres := {}
		for c: String in CATEGORIES:
			var m: Dictionary = s.membres[c]
			membres[c] = {"couples": m.couples, "episodes": m.episodes, "images": m.images, "max_m": m.max_m, "au_dela_4_cm": m.fins,
				"moyenne_m": snappedf(float(m.somme_m) / float(m.couples), 0.001) if int(m.couples) > 0 else 0.0}
		resume[p] = {"images_franc": s.images_franc, "couples_franc": s.couples_franc, "episodes_franc": s.episodes_franc,
			"couples_leger": s.couples_leger, "episodes_leger": s.episodes_leger, "penetration_max_m": s.penetration_max_m,
			"penetration_moyenne_m": snappedf(float(s.somme_franc_m) / float(s.couples_franc), 0.001) if int(s.couples_franc) > 0 else 0.0,
			"membres": membres,
			"couples_images_proches": s.images_couples, "os": os_tries.slice(0, 6),
			"couples_franc_tronc_tete": s.couples_franc_tronc_tete, "tronc_tete_max_m": s.tronc_tete_max_m, "os_tronc_tete": os_tt.slice(0, 6)}
	bras_pires.sort_custom(func(x, y): return x.p > y.p)
	return {"bras_croises": bras_pires.slice(0, 40), "images": images, "images_rejeu_ignorees": images_rejeu, "seuil_franc_m": FRANC, "seuil_leger_m": LEGER,
		"resume": resume, "pires": pires, "captures": captures, "melee_bustes_tetes": melee_tt, "maul_bustes_tetes": maul_tt,
		"sortie_n8": sortie_n8}
