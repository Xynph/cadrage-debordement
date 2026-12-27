extends RefCounted
## Plaquage, ruck et joie d'essai montrés avec les clips du modèle de joueur (chute,
## applaudissements), dans le direct et les temps forts, sans bibliothèque d'animations.
## Présentation seulement : le moteur dit où la course s'arrête, pas qui plaque ni qui entre
## dans le ruck. La vue choisit le défenseur le plus proche du point d'arrêt (il rejoint le
## porteur à son allure plafonnée, Motion.ALLURE_MAX), puis les soutiens les plus proches.
##
## Déroulé d'une progression balle en main (fait « carry ») :
##   « course »  : le plaqueur va attendre le porteur juste devant le point d'arrêt ;
##   « contact » : porteur arrivé et plaqueur à moins de CONTACT_MAX -> le porteur joue la chute,
##                 puis 2 à 4 joueurs par camp se regroupent penchés sur le ballon (ruck) ;
##   fait suivant : le ruck se défait, le porteur se relève (chute jouée à l'envers).
## Essai : les coéquipiers proches du marqueur applaudissent une fois arrivés à leur place.

const Motion = preload("res://match_motion.gd")

const CLIP_CHUTE := "Man_Death"
const CLIP_APPLAUDIR := "Man_Clapping"
## Défenseur le plus proche du point d'arrêt, au plus à cette distance (m).
const PLAQUEUR_PORTEE := 20.0
## Le plaqueur attend le porteur à cette distance devant le point d'arrêt (m).
const PLAQUEUR_ECART := 0.95
## 27/12/2026 (Léo : « que les plaquages soient convaincants ») : le porteur s'agenouillait seul pendant 0,8 s et le
## plaqueur le contournait sans le toucher. Il attend désormais décalé de PLAQUEUR_COTE m sur le côté, se baisse à
## l'approche (PLAQUEUR_BAISSE, distances en m), frappe à la taille, ceinture le bassin et tombe avec le porteur ;
## il le tient au sol, puis se relève à sa place du ruck. Tout suit le bassin affiché du porteur : aucun contact à vide.
const PLAQUEUR_COTE := 0.6
const PLAQUEUR_BAISSE := [3.2, 1.3]
## Inclinaison du plaqueur (rad) : à l'approche, au choc, couché.
const PLAQUEUR_PENCHE := [0.45, 0.75, 1.42]
## Instants (s après le contact) : fin du choc, au sol, début et fin du relevé.
const PLAQUEUR_TEMPS := [0.15, 0.62, 1.05, 1.8]
## Écart (m) entre ses épaules et l'axe du bassin tenu ; hauteur des épaules, en part de celle de la tête.
const PLAQUEUR_PRISE := 0.66
const EPAULES := 0.86
const PLAQUEUR_CUISSES := 0.12
## Direction du plaqueur vu du bassin du porteur au sol : [dans l'axe de la chute, sur le côté].
const PLAQUEUR_ANGLE := [0.64, 0.77]
const PLAQUEUR_ALLURE := 6.5
## Chute du porteur : clip accéléré jusqu'à CHUTE_RAPIDE[1] s du clip (à plat ventre), allure normale ensuite.
const CHUTE_RAPIDE := [1.9, 1.25]
## Pieds du porteur au sol : le clip lance les tibias en l'air ; au-dessus de PIEDS_BAS m, ils sont presque retenus.
const PIEDS_BAS := 0.14
## Le contact a lieu quand porteur et plaqueur sont à moins de cette distance (m).
const CONTACT_MAX := 1.5
## Porteur arrivé : à moins de cette distance du point d'arrêt (m).
const ARRIVEE := 0.6
## Plaqueur pas au contact ce délai après l'arrivée du porteur : pas de plaquage (s).
const ATTENTE_CONTACT := 1.2
## Instant du clip de chute où la lecture commence (s), et durée jouée à l'envers pour se relever.
const CHUTE_DEBUT := 0.2
const RELEVE_VITESSE := -2.6
const RELEVE_FIN := 0.15
## Au sol au plus ce temps après la fin du clip si aucun fait ne suit (s).
const AU_SOL_MAX := 3.0
## Ruck : délai après le contact, rayon de recrutement (m), soutiens par camp (le plaqueur compte
## pour la défense), places (le long de l'axe d'attaque, en travers) autour du ballon.
const RUCK_DELAI := 0.3
const RUCK_RAYON := 18.0
const RUCK_ATTAQUE := 3
const RUCK_DEFENSE := 2
## Le porteur tombe vers l'avant (clip de chute) : le ballon et le centre du ruck sont à
## RUCK_CENTRE m devant son point d'arrêt ; le plaqueur se dégage à RUCK_PLAQUEUR m au-delà.
const RUCK_CENTRE := 1.2
const RUCK_PLAQUEUR := 0.95
const RUCK_PLACES_ATTAQUE := [[-0.55, -0.75], [-0.55, 0.75], [-1.35, 0.85]]
const RUCK_PLACES_DEFENSE := [[0.8, -0.8], [0.8, 0.8]]
## Hauteur minimale du ballon posé au sol (m) : demi-épaisseur du ballon couché.
const BALLON_AU_SOL := 0.115
## Ballon du porteur couché : posé à BALLON_COTE m de son buste, du côté opposé au plaqueur.
const BALLON_COTE := 0.36
## Buste penché (rad) et abaissement (m) d'un joueur au ruck ; vitesse d'entrée et de sortie.
const RUCK_PENCHE := [0.62, -0.1]
const RUCK_POSE_VITESSE := 3.0
const RUCK_BUSTE := 0.15
## Pose prise une fois le joueur à moins de cette distance de sa place (m).
const RUCK_EN_PLACE := 0.35
## La régie attend le plaquage et le ruck au plus ce temps après le contact (s, cadence ×1).
const TENUE := 2.4
## Joie d'essai : coéquipiers à moins de APPLAUDIR_RAYON m du ballon, au plus APPLAUDIR_MAX,
## pendant APPLAUDIR_SECONDES.
const APPLAUDIR_RAYON := 30.0
const APPLAUDIR_MAX := 6
const APPLAUDIR_SECONDES := 3.3
const NOMS := ["chute", "releve", "applaudir"]

const Presentation = preload("res://match_presentation.gd")

var view
## Plaqueur en action : id, base (modèle au repos), pitch, lift, etat (approche, plaque, fin ; « fin » : il lâche et se
## redresse là où il est), t, penche (au contact), de et cap (racine affichée), vers (direction vue du porteur).
var prise: Dictionary = {}
var cote := 1.0
## Poses d'os de l'image (id -> {os: [rotation, position]}), rendues au début de la suivante.
var _os: Dictionary = {}
var phase := ""
var porteur := ""
var plaqueur := ""
## Point d'arrêt de la course (monde) et axe d'attaque (+x pour le camp 0).
var arret := Vector3.ZERO
var axe := Vector3.RIGHT
## Centre du ruck : où le ballon finit au sol.
var centre := Vector3.ZERO
var attente := 0.0
var depuis := 0.0
var au_sol := ""
## id -> {"place": Vector3, "poids": float, "base": Transform3D, "lache": bool}
var ruck: Dictionary = {}
## Coéquipiers du marqueur qui applaudiront une fois arrivés.
var joie: Array[String] = []
## Compteurs de contrôle (tests).
var plaquages := 0
var distance_contact := -1.0


func _init(owner) -> void:
	view = owner


## Fait reçu par la vue. Rend la scène à projeter : le plaqueur et les joueurs du ruck y sont
## placés à leur place de contact, pour que les images suivantes du même fait ne les renvoient
## pas ailleurs. `actif` : mouvement d'action à la cadence ×1, hors pause et hors pistes.
func observer(scene: Dictionary, new_action: bool, actif: bool) -> Dictionary:
	if new_action:
		_relacher()
		joie.clear()
		if actif:
			_preparer(scene)
	if phase.is_empty():
		return scene
	if not actif:
		_relacher()
		return scene
	return _reecrire(scene)


## Vrai pendant le plaquage et la formation du ruck : la régie attend avant le fait suivant.
func tient() -> bool:
	return phase == "contact" and depuis < TENUE


## Joueurs du ruck : leurs bras ne se traversent pas (match_plancher.gd, rentrer_bras). Le plaqueur en action n'en est
## pas : ses bras ceinturent le porteur, seuls les corps les arrêtent.
func au_contact() -> Dictionary:
	var ids := {}
	for id: String in ruck:
		if prise.is_empty() or prise.id != id:
			ids[id] = false
	return ids


## Le joueur joue un geste de contact (chute, relevé, applaudissements) : il n'a pas de
## déplacement en retard, la régie ne l'attend pas.
func occupe(id: String) -> bool:
	if not view._actors.has(id):
		return false
	var geste: Dictionary = view._actors[id].get("geste", {})
	return not geste.is_empty() and str(geste.get("nom", "")) in NOMS


func annuler() -> void:
	for id: String in ruck:
		if view._actors.has(id):
			(view._actors[id].model as Node3D).transform = ruck[id].base
	if not prise.is_empty() and view._actors.has(prise.id):
		(view._actors[prise.id].model as Node3D).transform = prise.base
	prise = {}
	for id: String in _os.keys():
		if view._actors.has(id):
			restaurer(id, view._actors[id])
	_os.clear()
	ruck.clear()
	joie.clear()
	phase = ""
	porteur = ""
	plaqueur = ""
	au_sol = ""


## Début d'image : poses d'os remises (avant la nouvelle animation).
func restaurer(id: String, entry: Dictionary) -> void:
	if not _os.has(id):
		return
	var rig: Skeleton3D = entry.get("rig")
	if is_instance_valid(rig):
		for os_id: int in _os[id]:
			rig.set_bone_pose_rotation(os_id, _os[id][os_id][0])
			rig.set_bone_pose_position(os_id, _os[id][os_id][1])
	_os.erase(id)


func _garder(id: String, rig: Skeleton3D, noms: Array) -> void:
	if not _os.has(id):
		_os[id] = {}
	for nom: String in noms:
		var i := rig.find_bone(nom)
		if i >= 0 and not _os[id].has(i):
			_os[id][i] = [rig.get_bone_pose_rotation(i), rig.get_bone_pose_position(i)]


func avancer(delta: float) -> void:
	_poser_ruck(delta)
	_poser_plaqueur(0.0 if view._paused else delta)
	_poser_plaque()
	_applaudir()
	_tenir_au_sol()
	if phase == "course":
		if not view._actors.has(porteur) or not view._actors.has(plaqueur):
			phase = ""
			return
		var a: Vector3 = view._actors[porteur].node.position
		if Vector2(a.x - arret.x, a.z - arret.z).length() > ARRIVEE:
			return
		attente += delta
		var b: Vector3 = view._actors[plaqueur].node.position
		var ecart := Vector2(a.x - b.x, a.z - b.z).length()
		if ecart < CONTACT_MAX and not view._is_pass_player(porteur):
			_plaquer(ecart)
		elif attente > ATTENTE_CONTACT:
			# Personne au contact : pas de plaquage inventé, le porteur ne tombe pas seul.
			phase = ""
	elif phase == "contact":
		depuis += delta
		# La chute remplace la pose de contact debout (bustes en appui).
		view._contact_plan.clear()
		if depuis >= RUCK_DELAI and ruck.size() <= 1:
			_former_ruck()


func _preparer(scene: Dictionary) -> void:
	var kind := str(scene.get("kind", ""))
	var possession := int(scene.get("possession", -1))
	if possession not in [0, 1]:
		return
	var vedette := ""
	for player: Dictionary in scene.get("players", []):
		if player.get("featured", false) and int(player.get("side", -1)) == possession:
			if not vedette.is_empty():
				return
			vedette = str(player.get("id", ""))
	if vedette.is_empty() or not view._actors.has(vedette):
		return
	var ball: Dictionary = scene.get("ball", {})
	if not ball.has("x") or not ball.has("y"):
		return
	var point: Vector3 = view._world(ball)
	if kind == "try":
		_preparer_joie(scene, vedette, possession, point)
		return
	if kind != "carry" or float(ball.x) <= 0.5 or float(ball.x) >= 99.5:
		return
	if view.mise_en_scene().stages(vedette):
		return
	var proche := PLAQUEUR_PORTEE
	var choisi := ""
	for player: Dictionary in scene.get("players", []):
		var id := str(player.get("id", ""))
		if int(player.get("side", -1)) != 1 - possession or not view._actors.has(id):
			continue
		var distance := Vector2(float(player.get("x", 0.0)) - 50.0 - point.x, float(player.get("y", 0.0)) - 35.0 - point.z).length()
		if distance < proche or (is_equal_approx(distance, proche) and id < choisi):
			proche = distance
			choisi = id
	if choisi.is_empty():
		return
	phase = "course"
	porteur = vedette
	plaqueur = choisi
	arret = Vector3(point.x, 0.0, point.z)
	axe = Vector3.RIGHT if possession == 0 else Vector3.LEFT
	# Il plaque du côté d'où il vient ; droit devant, du côté de la caméra (z croissants).
	var venu: float = (view._actors[plaqueur].node as Node3D).position.z - arret.z
	cote = 1.0 if venu > -0.3 else -1.0
	attente = 0.0
	depuis = 0.0


func _preparer_joie(scene: Dictionary, marqueur: String, camp: int, point: Vector3) -> void:
	var proches: Array = []
	for player: Dictionary in scene.get("players", []):
		var id := str(player.get("id", ""))
		if id == marqueur or int(player.get("side", -1)) != camp or not view._actors.has(id):
			continue
		var distance := Vector2(float(player.get("x", 0.0)) - 50.0 - point.x, float(player.get("y", 0.0)) - 35.0 - point.z).length()
		if distance <= APPLAUDIR_RAYON:
			proches.append([distance, id])
	proches.sort()
	for paire: Array in proches.slice(0, APPLAUDIR_MAX):
		joie.append(str(paire[1]))


func _reecrire(scene: Dictionary) -> Dictionary:
	var places: Dictionary = {}
	if view._actors.has(plaqueur) and not ruck.has(plaqueur):
		places[plaqueur] = arret + axe * PLAQUEUR_ECART + Vector3(0.0, 0.0, cote * PLAQUEUR_COTE)
	for id: String in ruck:
		if not ruck[id].lache:
			places[id] = ruck[id].place
	if places.is_empty():
		return scene
	var copie := scene.duplicate()
	var joueurs: Array = []
	for player: Dictionary in scene.get("players", []):
		var id := str(player.get("id", ""))
		if places.has(id):
			var place := player.duplicate()
			var at: Vector3 = places[id]
			place.x = at.x + 50.0
			place.y = at.z + 35.0
			joueurs.append(place)
		else:
			joueurs.append(player)
	copie.players = joueurs
	return copie


func _plaquer(ecart: float) -> void:
	phase = "contact"
	depuis = 0.0
	plaquages += 1
	distance_contact = ecart
	var entry: Dictionary = view._actors[porteur]
	# Un geste adapté déjà lancé (bibliothèque d'animations) garde la main.
	if entry.get("geste", {}).is_empty():
		var clip := _clip(entry, CLIP_CHUTE)
		if not clip.is_empty():
			# Pas d'ancre : le contact a lieu jusqu'à ARRIVEE avant le point d'arrêt, le porteur
			# tombe sur son élan et finit sa course au point canonique du moteur (centre du ruck).
			entry.geste = {"nom": "chute", "clip": clip, "t": CHUTE_DEBUT, "fin": INF, "ancre": false, "suite": [], "lance": false, "vitesse": CHUTE_RAPIDE[0], "avance": true}
			au_sol = porteur
	# Le porteur tombe vers l'avant : le ballon finit au sol devant lui, centre du ruck.
	var cap: float = (entry.node as Node3D).rotation.y
	axe = Vector3(sin(cap), 0.0, cos(cap))
	centre = arret + axe * RUCK_CENTRE
	# Le plaqueur, pris sous la chute, se dégage côté défense et reste penché sur le ballon.
	var place := centre + axe * RUCK_PLAQUEUR
	var tackler: Dictionary = view._actors[plaqueur]
	# Chute physique (match_chute_physique.gd) : le haut du corps du porteur part vers l'avant, loin du plaqueur.
	if view.get("_chute_physique") != null:
		var oppose: Vector3 = (entry.node as Node3D).position - (tackler.node as Node3D).position
		oppose.y = 0.0
		view._chute_physique.declencher(porteur, axe + oppose.normalized() * 0.5, plaqueur)
	if prise.is_empty() or prise.id != plaqueur:
		if not prise.is_empty() and view._actors.has(prise.id):
			(view._actors[prise.id].model as Node3D).transform = prise.base
		prise = {"id": plaqueur, "base": (tackler.model as Node3D).transform, "pitch": 0.0, "lift": 0.0}
	prise.etat = "plaque"
	prise.t = 0.0
	prise.penche = float(prise.pitch)
	prise.de = (tackler.node as Node3D).position
	prise.cap = (tackler.node as Node3D).rotation.y
	_rejoindre(tackler, place)
	ruck[plaqueur] = {"place": place, "poids": 0.0, "base": prise.base, "lache": false}


func _former_ruck() -> void:
	var attaque := int(view._actors[porteur].side)
	var lateral := Vector3(-axe.z, 0.0, axe.x)
	for camp in [attaque, 1 - attaque]:
		var places: Array = RUCK_PLACES_ATTAQUE if camp == attaque else RUCK_PLACES_DEFENSE
		var candidats: Array = []
		for id: String in view._actors:
			var entry: Dictionary = view._actors[id]
			if id == porteur or ruck.has(id) or int(entry.side) != camp or occupe(id):
				continue
			if view._is_pass_player(id) or view.mise_en_scene().stages(id):
				continue
			var distance := (entry.node as Node3D).position.distance_to(arret)
			if distance <= RUCK_RAYON:
				candidats.append([distance, id])
		candidats.sort()
		for i in mini(places.size(), candidats.size()):
			var id := str(candidats[i][1])
			var place: Vector3 = centre + axe * float(places[i][0]) + lateral * float(places[i][1])
			var entry: Dictionary = view._actors[id]
			_rejoindre(entry, place)
			ruck[id] = {"place": place, "poids": 0.0, "base": (entry.model as Node3D).transform, "lache": false}


## Trajet vers une place de contact, à l'allure plafonnée de la vue.
func _rejoindre(entry: Dictionary, place: Vector3) -> void:
	var at: Vector3 = (entry.node as Node3D).position
	entry.from = at
	entry.target = place
	entry.duree = Motion.duree(at, place)
	entry.tangent = Motion.tangent(entry.velocity, place - at, entry.duree)
	entry.elapsed = 0.0


## Dernière place du ballon de l'image : tant que le porteur tombe, dans ses mains, jamais sous la pelouse ; à plat
## ventre, posé sur l'herbe à côté de son buste, une main dessus (27/12/2026 : il restait posé sur son dos).
func poser_ballon() -> void:
	if au_sol.is_empty() or view._carrier_id != au_sol or not view._ball.visible:
		return
	var ball: Node3D = view._ball
	var entry: Dictionary = view._actors[au_sol]
	var rig: Skeleton3D = entry.rig
	var torse := rig.find_bone("Torso") if rig != null else -1
	if torse >= 0:
		var buste := rig.to_global(rig.get_bone_global_pose(torse).origin)
		var couche := 1.0 - smoothstep(0.28, 0.62, buste.y)
		if couche > 0.0:
			var lateral := Vector3(-axe.z, 0.0, axe.x)
			if lateral.z < 0.0:
				lateral = -lateral
			var pose := Vector3(buste.x, BALLON_AU_SOL, buste.z) - lateral * cote * BALLON_COTE + axe * 0.12
			ball.global_position = ball.global_position.lerp(pose, couche)
			var long := axe.normalized()
			ball.global_basis = ball.global_basis.orthonormalized().slerp(Basis(long, Vector3.UP, long.cross(Vector3.UP)).orthonormalized(), couche)
			var bras := "L" if (entry.node as Node3D).global_basis.x.dot(-lateral * cote) > 0.0 else "R"
			_garder(au_sol, rig, ["UpperArm." + bras, "LowerArm." + bras])
			Presentation._solve_arm(rig, bras, ball.global_position + Vector3.UP * 0.12 + lateral * cote * 0.05, Vector3.UP * 0.6 - lateral * cote, couche)
	if ball.global_position.y < BALLON_AU_SOL:
		ball.global_position.y = BALLON_AU_SOL


## Porteur plaqué : chute vive, puis tibias ramenés vers l'herbe (le clip les lance à la verticale).
func _poser_plaque() -> void:
	if au_sol.is_empty() or not view._actors.has(au_sol):
		return
	var entry: Dictionary = view._actors[au_sol]
	var geste: Dictionary = entry.get("geste", {})
	if str(geste.get("nom", "")) != "chute":
		return
	geste.vitesse = CHUTE_RAPIDE[0] if float(geste.t) < CHUTE_RAPIDE[1] else 1.0
	var rig: Skeleton3D = entry.rig
	if rig == null:
		return
	var bassin := rig.find_bone("Hips")
	if bassin < 0:
		return
	var bas := 1.0 - smoothstep(0.4, 0.65, rig.to_global(rig.get_bone_global_pose(bassin).origin).y)
	if bas <= 0.0:
		return
	for jambe in ["L", "R"]:
		var haut := rig.find_bone("UpperLeg." + jambe)
		var genou := rig.find_bone("LowerLeg." + jambe)
		var pied := rig.find_bone("Foot." + jambe)
		if mini(haut, mini(genou, pied)) < 0:
			continue
		var h := rig.to_global(rig.get_bone_global_pose(haut).origin)
		var k := rig.to_global(rig.get_bone_global_pose(genou).origin)
		var f := rig.to_global(rig.get_bone_global_pose(pied).origin)
		if f.y <= PIEDS_BAS:
			continue
		var tibia := f - k
		var longueur := tibia.length()
		# Dans le prolongement de la cuisse, à plat, le peu de hauteur restant en part de celle du clip.
		var sens := Vector3(tibia.x, 0.0, tibia.z) + Vector3(k.x - h.x, 0.0, k.z - h.z) * 0.6
		if sens.length() < 0.01 or longueur < 0.01:
			continue
		var y := lerpf(f.y, PIEDS_BAS + (f.y - PIEDS_BAS) * 0.12, bas)
		var dy := clampf(y - k.y, -longueur, longueur)
		var vise := k + sens.normalized() * sqrt(maxf(0.0, longueur * longueur - dy * dy)) + Vector3.UP * dy
		_garder(au_sol, rig, ["LowerLeg." + jambe, "Foot." + jambe])
		var repere := rig.global_basis.inverse()
		var tour := Quaternion((repere * tibia).normalized(), (repere * (vise - k)).normalized())
		var pose_pied := rig.get_bone_global_pose(pied)
		Presentation._orient(rig, genou, Basis(tour) * rig.get_bone_global_pose(genou).basis, 1.0)
		Presentation._orient(rig, pied, Basis(tour) * pose_pied.basis, 1.0)
		var parent := rig.get_bone_parent(pied)
		var local := rig.to_local(vise)
		rig.set_bone_pose_position(pied, rig.get_bone_global_pose(parent).affine_inverse() * local if parent >= 0 else local)


## Plaqueur : approche baissée, choc à la taille, chute avec le porteur, relevé vers sa place du ruck.
func _poser_plaqueur(delta: float) -> void:
	if prise.is_empty():
		if phase != "course" or not view._actors.has(plaqueur) or not view._actors.has(porteur):
			return
		var ecart: float = (view._actors[plaqueur].node as Node3D).position.distance_to((view._actors[porteur].node as Node3D).position)
		if ecart > float(PLAQUEUR_BAISSE[0]) or not view._actors[plaqueur].get("geste", {}).is_empty():
			return
		prise = {"id": plaqueur, "base": (view._actors[plaqueur].model as Node3D).transform, "pitch": 0.0, "lift": 0.0, "etat": "approche"}
	if not view._actors.has(prise.id):
		prise = {}
		return
	var id: String = prise.id
	var entry: Dictionary = view._actors[id]
	var actor: Node3D = entry.node
	var model: Node3D = entry.model
	var rig: Skeleton3D = entry.rig
	if prise.etat == "approche" and (phase != "course" or id != plaqueur):
		prise.etat = "fin"
	if prise.etat == "plaque" and (phase != "contact" or not view._actors.has(porteur) or view._actors[porteur].rig == null):
		prise.etat = "fin"
	if view.mise_en_scene().stages(id) or not entry.get("geste", {}).is_empty() or rig == null:
		model.transform = prise.base
		prise = {}
		return
	if prise.etat == "fin":
		# Il se redresse, à vitesse bornée, puis rend son modèle.
		prise.pitch = move_toward(float(prise.pitch), 0.0, 2.6 * delta)
		prise.lift = move_toward(float(prise.lift), 0.0, 0.5 * delta)
		_incliner(entry, id, float(prise.pitch), float(prise.lift))
		if float(prise.pitch) <= 0.0 and float(prise.lift) >= 0.0:
			model.transform = prise.base
			prise = {}
		return
	if prise.etat == "approche":
		var ecart: float = actor.position.distance_to((view._actors[porteur].node as Node3D).position)
		var w := 1.0 - smoothstep(float(PLAQUEUR_BAISSE[1]), float(PLAQUEUR_BAISSE[0]), ecart)
		prise.pitch = move_toward(float(prise.pitch), float(PLAQUEUR_PENCHE[0]) * w, 2.5 * delta)
		prise.lift = move_toward(float(prise.lift), -0.1 * w, 0.8 * delta)
		_incliner(entry, id, float(prise.pitch), float(prise.lift))
		_bras_tendus(entry, id, w * 0.8)
		return
	prise.t = float(prise.t) + delta
	var t: float = prise.t
	var cible: Skeleton3D = view._actors[porteur].rig
	var bassin := cible.to_global(cible.get_bone_global_pose(cible.find_bone("Hips")).origin)
	var lateral := Vector3(-axe.z, 0.0, axe.x)
	if lateral.z < 0.0:
		lateral = -lateral
	var choc := smoothstep(0.0, float(PLAQUEUR_TEMPS[0]), t)
	var chute := clampf((t - float(PLAQUEUR_TEMPS[0])) / (float(PLAQUEUR_TEMPS[1]) - float(PLAQUEUR_TEMPS[0])), 0.0, 1.0)
	# Relevé : il se redresse d'abord sur ses appuis (le buste quitte le porteur), puis gagne sa place du ruck.
	var debout: float = lerpf(float(PLAQUEUR_TEMPS[2]), float(PLAQUEUR_TEMPS[3]), 0.45)
	var releve := smoothstep(float(PLAQUEUR_TEMPS[2]), debout, t)
	var marche := smoothstep(lerpf(float(PLAQUEUR_TEMPS[2]), debout, 0.6), float(PLAQUEUR_TEMPS[3]), t)
	var pitch := lerpf(lerpf(float(prise.penche), float(PLAQUEUR_PENCHE[1]), choc), float(PLAQUEUR_PENCHE[2]), chute * chute)
	# Du choc (d'où il vient) vers son angle au sol, à côté du porteur qui tombe devant lui.
	var depart: Vector3 = prise.de - _point_plat(bassin) if not prise.has("vers") else prise.vers
	depart.y = 0.0
	prise.vers = depart
	var angle_de := atan2(depart.x, depart.z)
	var au_sol_vers := axe * float(PLAQUEUR_ANGLE[0]) + lateral * cote * float(PLAQUEUR_ANGLE[1])
	var angle := lerp_angle(angle_de, atan2(au_sol_vers.x, au_sol_vers.z), smoothstep(0.0, float(PLAQUEUR_TEMPS[1]), t))
	var vers := Vector3(sin(angle), 0.0, cos(angle))
	var epaules := float(entry.get("tete_m", Presentation.HAUTEUR_TETE_REFERENCE)) * EPAULES
	# Au sol, il tient les cuisses : sa tête reste à côté du bassin, loin des bras du porteur.
	var place := _point_plat(bassin) - axe * PLAQUEUR_CUISSES * chute + vers * (PLAQUEUR_PRISE + epaules * sin(pitch))
	if releve > 0.0:
		place = prise.pieds
	else:
		prise.pieds = place
	var cap := atan2(-vers.x, -vers.z)
	var tenu: Dictionary = ruck.get(id, {})
	if releve > 0.0 and not tenu.is_empty():
		place = place.lerp(tenu.place, marche)
		var ballon: Vector3 = centre - (tenu.place as Vector3)
		cap = lerp_angle(cap, atan2(ballon.x, ballon.z), marche)
		pitch = lerpf(pitch, float(RUCK_PENCHE[0]), releve)
	# Racine : jamais plus vite qu'une course ; la vue repart d'ici à l'image suivante.
	var avant: Vector3 = prise.de
	prise.de = avant.move_toward(place, PLAQUEUR_ALLURE * delta)
	prise.cap = lerp_angle(float(prise.cap), cap, 1.0 - exp(-14.0 * delta))
	actor.position = prise.de
	actor.rotation.y = prise.cap
	_rejoindre(entry, tenu.place if not tenu.is_empty() else place)
	entry.velocity = Vector3.ZERO
	entry.tangent = Vector3.ZERO
	prise.pitch = pitch
	prise.lift = lerpf(-0.1 * (1.0 - chute), float(RUCK_PENCHE[1]), releve)
	_incliner(entry, id, pitch, float(prise.lift))
	_mains_au_ruck(entry, id, releve)
	# Bras autour du bassin (la pose finale des bras les laisse à la surface du corps), lâchés au relevé.
	var serre := choc * (1.0 - smoothstep(0.0, 0.5, releve))
	if serre > 0.0:
		_garder(id, rig, BRAS)
		var hauteur := lerpf(-0.04, 0.16, chute)
		for cote_bras in ["L", "R"]:
			var signe := 1.0 if cote_bras == "L" else -1.0
			var travers := actor.global_basis.x.normalized() * signe
			Presentation._solve_arm(rig, cote_bras, bassin - axe * PLAQUEUR_CUISSES * chute + vers * 0.03 + travers * 0.13 + Vector3.UP * hauteur, travers * 0.7 + Vector3.UP * lerpf(-0.5, 0.45, chute), serre)
	if t >= float(PLAQUEUR_TEMPS[3]):
		# Debout, penché sur le ballon : le ruck prend la suite.
		if not tenu.is_empty():
			tenu.poids = 1.0
		prise = {}


static func _point_plat(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.0, p.z)


const BRAS := ["UpperArm.L", "LowerArm.L", "UpperArm.R", "LowerArm.R"]
const JAMBES := ["UpperLeg.L", "LowerLeg.L", "Foot.L", "UpperLeg.R", "LowerLeg.R", "Foot.R"]


## Corps incliné autour des pieds et abaissé ; tant qu'il est debout, appuis décalés et genoux fléchis sur l'herbe.
func _incliner(entry: Dictionary, id: String, pitch: float, lift: float) -> void:
	var model: Node3D = entry.model
	model.transform = prise.base
	model.rotation.x = pitch
	model.position.y += lift
	# En course (approche, départ), les jambes gardent leur foulée.
	var pose_au_sol := 1.0 if prise.etat == "plaque" else 1.0 - smoothstep(0.6, 2.0, float(entry.get("allure", 0.0)))
	_appuis(entry, id, smoothstep(0.0, 0.3, pitch) * (1.0 - smoothstep(0.85, 1.2, pitch)) * pose_au_sol)


## Pieds à plat, l'un devant l'autre, sous un corps penché : genoux fléchis (longueurs de jambes gardées).
func _appuis(entry: Dictionary, id: String, w: float) -> void:
	var rig: Skeleton3D = entry.rig
	if rig == null or w <= 0.0:
		return
	_garder(id, rig, JAMBES)
	var actor: Node3D = entry.node
	var premier := 1.0 if absi(id.hash()) % 2 == 0 else -1.0
	for jambe in ["L", "R"]:
		var signe := 1.0 if jambe == "L" else -1.0
		var hanche := rig.find_bone("UpperLeg." + jambe)
		var pied := rig.find_bone("Foot." + jambe)
		if mini(hanche, pied) < 0:
			continue
		var h := actor.to_local(rig.to_global(rig.get_bone_global_pose(hanche).origin))
		var source := rig.to_global(rig.get_bone_global_pose(pied).origin)
		var plante := actor.to_global(Vector3(signe * 0.17, 0.0, h.z + (0.12 if signe == premier else -0.42)))
		plante.y = 0.03
		Presentation._solve_leg(rig, jambe, source.lerp(plante, w), actor.global_basis.z)


## Bras ouverts devant lui, à hauteur de taille : prêt à ceinturer.
func _bras_tendus(entry: Dictionary, id: String, w: float) -> void:
	if w <= 0.0:
		return
	var actor: Node3D = entry.node
	var rig: Skeleton3D = entry.rig
	_garder(id, rig, BRAS)
	var poitrine := Presentation.ball_anchor(actor, rig)
	for cote_bras in ["L", "R"]:
		var signe := 1.0 if cote_bras == "L" else -1.0
		Presentation._solve_arm(rig, cote_bras, poitrine + actor.global_basis * Vector3(signe * 0.36, -0.22, 0.12), actor.global_basis * Vector3(signe * 0.8, -0.6, -0.2), w)


func _poser_ruck(delta: float) -> void:
	for id: String in ruck.keys():
		var tenu: Dictionary = ruck[id]
		if not view._actors.has(id):
			ruck.erase(id)
			continue
		if not prise.is_empty() and prise.id == id:
			# Plaqueur encore en action (_poser_plaqueur) ; lâché, il se redresse de lui-même.
			if tenu.lache:
				ruck.erase(id)
			continue
		var entry: Dictionary = view._actors[id]
		var actor: Node3D = entry.node
		var model: Node3D = entry.model
		var en_place: bool = not tenu.lache and Vector2(actor.position.x - tenu.place.x, actor.position.z - tenu.place.z).length() < RUCK_EN_PLACE
		if en_place:
			# Face au ballon, à vitesse bornée.
			var vers := centre - actor.position
			if Vector2(vers.x, vers.z).length() > 0.05:
				var change := angle_difference(actor.rotation.y, atan2(vers.x, vers.z))
				actor.rotation.y += clampf(change, -6.0 * delta, 6.0 * delta)
		tenu.poids = move_toward(float(tenu.poids), 1.0 if en_place else 0.0, delta * RUCK_POSE_VITESSE)
		model.transform = tenu.base
		var w := smoothstep(0.0, 1.0, float(tenu.poids))
		model.rotation.x = float(RUCK_PENCHE[0]) * w
		model.position.y += float(RUCK_PENCHE[1]) * w
		# Appuis au sol et genoux fléchis, mains vers le ballon (27/12/2026 : corps raide penché d'un bloc).
		_appuis(entry, id, w)
		_mains_au_ruck(entry, id, w)
		if tenu.lache and float(tenu.poids) <= 0.0:
			model.transform = tenu.base
			ruck.erase(id)


## Buste fléchi et mains basses, vers le ballon du ruck.
func _mains_au_ruck(entry: Dictionary, id: String, w: float) -> void:
	var rig: Skeleton3D = entry.rig
	if rig == null or w <= 0.0:
		return
	var actor: Node3D = entry.node
	_garder(id, rig, BRAS + ["Abdomen", "Torso"])
	var pivot := (rig.global_basis.inverse() * actor.global_basis.x).normalized()
	for nom in ["Abdomen", "Torso"]:
		var i := rig.find_bone(nom)
		if i >= 0:
			Presentation._orient(rig, i, Basis(Quaternion(pivot, RUCK_BUSTE * 0.5 * w)) * rig.get_bone_global_pose(i).basis, 1.0)
	var poitrine := Presentation.ball_anchor(actor, rig)
	for cote_bras in ["L", "R"]:
		var signe := 1.0 if cote_bras == "L" else -1.0
		Presentation._solve_arm(rig, cote_bras, poitrine + actor.global_basis * Vector3(signe * 0.14, -0.34, 0.1), actor.global_basis * Vector3(signe * 0.3, -1.0, -0.2), w)


## Nombre de joueurs de chaque camp penchés au ruck (poids de pose au moins `seuil`).
func penches(camp: int, seuil: float = 0.9) -> int:
	var n := 0
	for id: String in ruck:
		if view._actors.has(id) and int(view._actors[id].side) == camp and float(ruck[id].poids) >= seuil:
			n += 1
	return n


func _applaudir() -> void:
	for id: String in joie.duplicate():
		if not view._actors.has(id):
			joie.erase(id)
			continue
		var entry: Dictionary = view._actors[id]
		if view.mise_en_scene().stages(id) or id in view.mise_en_scene().cheer:
			joie.erase(id)
			continue
		if not entry.get("geste", {}).is_empty() or float(entry.elapsed) < float(entry.duree):
			continue
		var clip := _clip(entry, CLIP_APPLAUDIR)
		joie.erase(id)
		if clip.is_empty():
			continue
		(entry.animation as AnimationPlayer).get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		# Décalage par joueur : les mains ne frappent pas toutes ensemble.
		var debut := float(absi(id.hash()) % 10) * 0.15
		entry.geste = {"nom": "applaudir", "clip": clip, "t": debut, "fin": debut + APPLAUDIR_SECONDES, "ancre": true, "suite": [], "lance": false}


func _tenir_au_sol() -> void:
	if au_sol.is_empty() or not view._actors.has(au_sol):
		au_sol = ""
		return
	var geste: Dictionary = view._actors[au_sol].get("geste", {})
	if geste.is_empty() or str(geste.get("nom", "")) != "chute":
		au_sol = ""
		return
	var animation: AnimationPlayer = view._actors[au_sol].animation
	if float(geste.t) > animation.get_animation(geste.clip).length + AU_SOL_MAX:
		_relever()


## Fait suivant : le ruck se défait (bustes relevés en 1/RUCK_POSE_VITESSE s), le porteur se relève.
func _relacher() -> void:
	for id: String in ruck:
		ruck[id].lache = true
	if not au_sol.is_empty():
		_relever()
	phase = ""
	porteur = ""
	plaqueur = ""


func _relever() -> void:
	if view._actors.has(au_sol):
		var entry: Dictionary = view._actors[au_sol]
		var geste: Dictionary = entry.get("geste", {})
		if not geste.is_empty() and str(geste.get("nom", "")) == "chute":
			var longueur: float = (entry.animation as AnimationPlayer).get_animation(geste.clip).length
			entry.geste = {"nom": "releve", "clip": geste.clip, "t": minf(float(geste.t), longueur), "fin": RELEVE_FIN,
				"ancre": true, "suite": [], "lance": geste.lance, "vitesse": RELEVE_VITESSE}
	au_sol = ""


func _clip(entry: Dictionary, nom: String) -> StringName:
	var animation: AnimationPlayer = entry.get("animation")
	if animation == null:
		return StringName()
	for clip: StringName in animation.get_animation_list():
		if str(clip).ends_with(nom):
			return clip
	return StringName()
