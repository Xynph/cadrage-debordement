extends RefCounted
## Purely visual pose layer over the licensed athlete. No sporting decisions.
## The two-bone solver preserves the imported limb lengths; unreachable targets
## are clamped, never stretched. Source locomotion supplies the swing phases;
## short ground-support locks reduce visible skating without moving any actor.

## Hauteur de la tête de l'ancien athlète de 1,90 m (os Head au repos, en mètres) : les places des
## regroupements (match_gestes.gd) sont calées sur ce corps.
const HAUTEUR_TETE_REFERENCE := 1.66

static func rig_for(model: Node3D) -> Skeleton3D:
	for child in model.find_children("*", "Skeleton3D", true, false):
		return child as Skeleton3D
	return null

## Porteur désigné par place (slot) quand la scène n'en nomme pas : mêlée = demi de mêlée (qui
## introduit) puis n°8 ; mise en place de touche = talonneur lanceur sur la ligne, à défaut le
## sauteur (même 2e ligne que match_gestes.gd, n° 5 puis n° 4) puis le demi. Après le lancer, la
## touche gagnée suit le porteur que le moteur désigne (sauteur, puis demi ou ballon porté).
const PORTEURS_PAR_PLACE := {"scrum": [8, 7], "lineout": [1, 4, 3, 8]}

static func carrier_id(scene: Dictionary) -> String:
	var kind := str(scene.get("kind", ""))
	if PORTEURS_PAR_PLACE.has(kind):
		var camp := int(scene.get("possession", scene.get("team", -2)))
		for slot: int in PORTEURS_PAR_PLACE[kind]:
			for player: Dictionary in scene.get("players", []):
				if int(player.get("side", -1)) == camp and int(player.get("slot", -1)) == slot:
					return str(player.get("id", ""))
		return ""
	# Coup de pied de jeu : le joueur nommé au point de chute reçoit le ballon dans les mains.
	if kind == "kick":
		return str(scene.get("receiver", ""))
	if kind not in ["carry", "reception", "turnover", "setpiece-win", "setpiece-loss", "quick-tap"]:
		return ""
	for player: Dictionary in scene.get("players", []):
		if player.get("featured", false) and int(player.get("side", -1)) == int(scene.get("possession", -2)):
			return str(player.get("id", ""))
	return ""

static func ball_anchor(actor: Node3D, rig: Skeleton3D) -> Vector3:
	var torso := rig.find_bone("Torso")
	var chest := rig.to_global(rig.get_bone_global_pose(torso).origin)
	# Forward is +Z in the original CC0 athlete. Close two-handed protection.
	return chest + actor.global_basis * Vector3(0.0, -0.015, 0.29)

static func hold_ball(actor: Node3D, rig: Skeleton3D, center: Vector3, weight: float) -> void:
	for side in ["L", "R"]:
		var sign_ := 1.0 if side == "L" else -1.0
		var hand := center + actor.global_basis * Vector3(sign_ * PRISE_POINTES, -0.045, 0.015)
		var pole := actor.global_basis * Vector3(sign_ * 0.7, -0.8, -0.15)
		_solve_arm(rig, side, hand, pole, weight)
		var palm := rig.find_bone("Palm." + side)
		var middle := rig.find_bone("MiddleHand." + side)
		var pose := rig.get_bone_global_pose(palm)
		var direction := (rig.get_bone_global_pose(middle).origin - pose.origin).normalized()
		var tangent := rig.global_basis.inverse() * actor.global_basis * Vector3(-sign_ * 0.6, 0.25, 0.8).normalized()
		_orient(rig, palm, Basis(Quaternion(direction, tangent.normalized())) * pose.basis, weight)

## Port du ballon (12 novembre 2026, demande de Léo : « qu'on ait plus la sensation que le
## joueur a le ballon dans les mains »). Le ballon est tenu à deux mains devant le ventre, ou
## calé sous un bras en course (`tuck` 0 à 1, `side` 1 = bras gauche, -1 = bras droit) ; `swing`
## (0 à 1, négatif sinon) : armé puis lancer d'une passe à deux mains vers `toward` (côté du
## receveur, 1 = gauche du passeur). Les bras sont posés sur la pose d'animation, puis le ballon
## est replacé d'après les poignets réellement atteints : il ne flotte jamais hors des mains.
## Rend [centre du ballon, orientation du ballon].
## 27/12/2026 : poignets rapprochés avec le ballon tenu, presque ramené à sa vraie taille (match_vue_ballon.gd, TAILLE_TENU) ;
## PRISE_POINTES : écart des poignets au centre quand le ballon est tenu en travers, par ses pointes.
const POIGNET := Vector3(0.14, -0.035, -0.045)
const PRISE_POINTES := 0.165

static func carry_ball(actor: Node3D, rig: Skeleton3D, weight: float, tuck: float, side: float, swing: float = -1.0, toward: float = 1.0) -> Array:
	var torso := rig.find_bone("Torso")
	var chest := rig.to_global(rig.get_bone_global_pose(torso).origin)
	var b := body_frame(actor, rig, torso)
	var centre := chest + b * Vector3(0.0, -0.2, 0.27)
	var axe := Vector3(0.0, -0.45, 1.0)
	if swing >= 0.0:
		# Passe à deux mains : le ballon part de la hanche opposée et file vers le receveur.
		var k := smoothstep(0.0, 1.0, swing)
		centre = chest + b * Vector3(-toward * 0.26, -0.26, 0.18).lerp(Vector3(toward * 0.36, -0.08, 0.44), k)
		axe = Vector3(toward * 0.5 * k, -0.35, 1.0)
		tuck = 0.0
	var cale := chest + b * Vector3(side * 0.215, -0.17, 0.17)
	centre = centre.lerp(cale, tuck)
	axe = axe.lerp(Vector3(side * 0.12, -0.25, 1.0), tuck)
	var long := (b * axe).normalized()
	var ecart := Vector3.ZERO
	var poids := 0.0
	for cote in ["L", "R"]:
		var sg := 1.0 if cote == "L" else -1.0
		var main := centre + b * Vector3(sg * POIGNET.x, POIGNET.y, POIGNET.z)
		var pole := b * Vector3(sg * 0.7, -0.8, -0.15)
		var w := weight
		if tuck > 0.0:
			if sg == side:
				# Bras qui cale le ballon contre les côtes : main sur la pointe avant, coude en arrière.
				main = main.lerp(centre + long * 0.13 + b * Vector3(side * 0.01, -0.1, 0.0), tuck)
				pole = pole.lerp(b * Vector3(side * 0.45, -0.55, -0.75), tuck)
			else:
				w = weight * (1.0 - tuck)
		if w <= 0.001:
			continue
		_solve_arm(rig, cote, main, pole, w)
		_palm(actor, rig, cote, w)
		var poignet := rig.find_bone("Palm." + cote)
		if poignet >= 0:
			ecart += (rig.to_global(rig.get_bone_global_pose(poignet).origin) - main) * w
			poids += w
	# Le ballon suit les poignets réellement atteints (bras trop courts, geste en cours).
	if poids > 0.0:
		centre += (ecart / poids).limit_length(0.3)
	var haut := b.y
	var cote_axe := long.cross(haut)
	if cote_axe.length_squared() < 0.0001:
		cote_axe = b.x
	cote_axe = cote_axe.normalized()
	return [centre, Basis(long, cote_axe.cross(long).normalized(), cote_axe)]


## Fin d'une passe : les bras finissent le geste vers le receveur, puis rendent la main.
static func pass_follow(actor: Node3D, rig: Skeleton3D, toward: float, weight: float) -> void:
	if weight <= 0.0:
		return
	var torso := rig.find_bone("Torso")
	var chest := rig.to_global(rig.get_bone_global_pose(torso).origin)
	var b := body_frame(actor, rig, torso)
	var centre := chest + b * Vector3(toward * 0.42, -0.04, 0.48)
	for cote in ["L", "R"]:
		var sg := 1.0 if cote == "L" else -1.0
		_solve_arm(rig, cote, centre + b * Vector3(sg * POIGNET.x, POIGNET.y, POIGNET.z), b * Vector3(sg * 0.7, -0.8, -0.15), weight)


## Réception : les deux mains vont chercher le ballon qui arrive, à portée de bras.
static func reach_ball(actor: Node3D, rig: Skeleton3D, ball: Vector3, weight: float) -> void:
	if weight <= 0.0:
		return
	var torso := rig.find_bone("Torso")
	var chest := rig.to_global(rig.get_bone_global_pose(torso).origin)
	var vers := ball - chest
	var b := actor.global_basis
	var devant := chest + b * Vector3(0.0, -0.05, 0.4)
	var cible := chest + vers.limit_length(0.55) if vers.dot(b.z) > 0.0 else devant
	hold_ball(actor, rig, cible, weight)


## Repère du buste : celui du joueur, tourné comme le buste l'est par rapport à sa pose de
## repos (penché en course, couché dans une chute) ; le ballon suit le buste, pas la verticale.
static func body_frame(actor: Node3D, rig: Skeleton3D, torso: int) -> Basis:
	if torso < 0:
		return actor.global_basis
	var pose := (rig.global_basis * rig.get_bone_global_pose(torso).basis).orthonormalized()
	# Repère du squelette au repos par rapport au joueur (posé à la création) : une bascule
	# procédurale du modèle (chute sans bibliothèque) compte alors aussi.
	var relatif: Basis = rig.get_meta("repos_relatif", actor.global_basis.inverse() * rig.global_basis)
	var repos := (actor.global_basis * relatif * rig.get_bone_global_rest(torso).basis).orthonormalized()
	return (pose * repos.inverse()).orthonormalized() * actor.global_basis.orthonormalized()


static func _palm(actor: Node3D, rig: Skeleton3D, side: String, weight: float) -> void:
	var sign_ := 1.0 if side == "L" else -1.0
	var palm := rig.find_bone("Palm." + side)
	var middle := rig.find_bone("MiddleHand." + side)
	if palm < 0 or middle < 0:
		return
	var pose := rig.get_bone_global_pose(palm)
	var direction := (rig.get_bone_global_pose(middle).origin - pose.origin).normalized()
	var tangent := rig.global_basis.inverse() * actor.global_basis * Vector3(-sign_ * 0.6, 0.25, 0.8).normalized()
	_orient(rig, palm, Basis(Quaternion(direction, tangent.normalized())) * pose.basis, weight)


static func restore_contact(rig: Skeleton3D, base: Dictionary) -> void:
	# Source clips need their original pose before the next layer is evaluated.
	# In particular, advance(0) during a pause must never accumulate a lean.
	for index: int in base:
		rig.set_bone_pose_rotation(index, base[index])
	base.clear()

static func brace_contact(actor: Node3D, rig: Skeleton3D, other: Node3D, other_rig: Skeleton3D, weight: float, carrying: bool, base: Dictionary) -> void:
	var direction := other.global_position - actor.global_position
	direction.y = 0.0
	if weight <= 0.0 or direction.length_squared() < 0.01: return
	direction = direction.normalized()
	var torso := rig.find_bone("Torso")
	if torso < 0: return
	base[torso] = rig.get_bone_pose_rotation(torso)
	var pose := rig.get_bone_global_pose(torso)
	var axis := (rig.global_basis.inverse() * Vector3.UP.cross(direction)).normalized()
	# A compact upright brace, with no fall, root shift or knee-drop.
	_orient(rig, torso, Basis(Quaternion(axis, (0.16 if carrying else 0.22) * weight)) * pose.basis, 1.0)
	if carrying: return # The real ball and its grip are solved after this lean.
	var chest := rig.to_global(rig.get_bone_global_pose(torso).origin)
	var other_torso := other_rig.find_bone("Torso")
	var other_chest := other_rig.to_global(other_rig.get_bone_global_pose(other_torso).origin)
	var lateral := Vector3.UP.cross(direction).normalized()
	var distance := actor.global_position.distance_to(other.global_position)
	var surface := other_chest - direction * 0.24 + Vector3.UP * 0.25
	# At anticipation distance keep hands in a reachable guard. Only interpolate
	# towards the actual other chest when the two bodies are already close.
	var close := 1.0 - smoothstep(0.9, 1.35, distance)
	var target := (chest + direction * 0.42 + Vector3(0, -0.08, 0)).lerp(surface, close)
	for side in ["L", "R"]:
		var sign_ := 1.0 if side == "L" else -1.0
		for bone in ["UpperArm.", "LowerArm."]:
			var index := rig.find_bone(bone + side)
			base[index] = rig.get_bone_pose_rotation(index)
		_solve_arm(rig, side, target + lateral * sign_ * 0.26, lateral * sign_ * 0.6 + Vector3.DOWN * 0.85, weight)

static func support_feet(actor: Node3D, rig: Skeleton3D, feet: Dictionary, speed: float, turn: float) -> void:
	# A distant scene reformation is not a plausible stride. Never pin a leg
	# across a sharp pivot or a long root translation, and never move the root.
	if speed > 8.0 or absf(turn) > 0.055:
		feet.clear()
		return
	if not feet.has("source"):
		feet.source = {}
	for side in ["L", "R"]:
		var foot := rig.find_bone("Foot." + side)
		if foot < 0:
			continue
		var source := rig.to_global(rig.get_bone_global_pose(foot).origin)
		var relative := actor.to_local(source)
		var previous: Vector3 = feet.source.get(side, relative)
		feet.source[side] = relative
		if source.y > 0.15:
			feet.erase(side)
			continue
		if not feet.has(side):
			# A low foot can still be swinging forwards just before heel strike.
			# Pin only its rearward support phase, never that incoming swing.
			if source.y > 0.065 or relative.z > previous.z + 0.0001:
				continue
			feet[side] = Vector3(source.x, 0.025, source.z)
		var anchor: Vector3 = feet[side]
		var correction := anchor - source
		# Keep corrections small relative to the imported athlete's limb length.
		var weight := 1.0 - smoothstep(0.065, 0.15, source.y)
		var target := source + correction.limit_length(0.24) * weight
		_solve_leg(rig, side, target, actor.global_basis * Vector3(0, 0, 1))

static func _solve_leg(rig: Skeleton3D, side: String, target_world: Vector3, pole_world: Vector3) -> void:
	var upper := rig.find_bone("UpperLeg." + side)
	var lower := rig.find_bone("LowerLeg." + side)
	var foot := rig.find_bone("Foot." + side)
	if mini(upper, mini(lower, foot)) < 0:
		return
	var a := rig.get_bone_global_pose(upper)
	var b := rig.get_bone_global_pose(lower)
	var c := rig.get_bone_global_pose(foot)
	var first := a.origin.distance_to(b.origin)
	var second := b.origin.distance_to(c.origin)
	var delta := rig.to_local(target_world) - a.origin
	var distance := clampf(delta.length(), absf(first - second) + 0.00001, (first + second) * 0.998)
	var axis := delta.normalized()
	# Retain the authored bend plane instead of snapping knees to a new pole.
	var pole := b.origin - a.origin
	var bend := pole - axis * pole.dot(axis)
	if bend.length_squared() < 0.000000001:
		pole = rig.global_basis.inverse() * pole_world
		bend = pole - axis * pole.dot(axis)
	var along := (first * first - second * second + distance * distance) / (2.0 * distance)
	var height := sqrt(maxf(0.0, first * first - along * along))
	var knee := a.origin + axis * along + bend.normalized() * height
	var turn := Quaternion((b.origin - a.origin).normalized(), (knee - a.origin).normalized())
	_orient(rig, upper, Basis(turn) * a.basis, 1.0)
	var corrected_knee := rig.get_bone_global_pose(lower).origin
	var target := a.origin + axis * distance
	turn = Quaternion((c.origin - b.origin).normalized(), (target - corrected_knee).normalized())
	_orient(rig, lower, Basis(turn) * b.basis, 1.0)
	# The source asset's foot controls are children of Bone, not LowerLeg.
	# Reposition those controls at the solved ankle; both segment lengths hold.
	var parent := rig.get_bone_parent(foot)
	var local := rig.get_bone_global_pose(parent).affine_inverse() * target if parent >= 0 else target
	rig.set_bone_pose_position(foot, local)

static func _orient(rig: Skeleton3D, index: int, target_basis: Basis, weight: float) -> void:
	var parent := rig.get_bone_parent(index)
	var parent_basis := rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local := (parent_basis.inverse() * target_basis).orthonormalized().get_rotation_quaternion()
	rig.set_bone_pose_rotation(index, rig.get_bone_pose_rotation(index).slerp(local, weight))

static func _solve_arm(rig: Skeleton3D, side: String, target_world: Vector3, pole_world: Vector3, weight: float) -> void:
	var upper := rig.find_bone("UpperArm." + side)
	var lower := rig.find_bone("LowerArm." + side)
	var palm := rig.find_bone("Palm." + side)
	if mini(upper, mini(lower, palm)) < 0: return
	var a := rig.get_bone_global_pose(upper)
	var b := rig.get_bone_global_pose(lower)
	var c := rig.get_bone_global_pose(palm)
	var first := a.origin.distance_to(b.origin)
	var second := b.origin.distance_to(c.origin)
	var delta := rig.to_local(target_world) - a.origin
	var distance := clampf(delta.length(), absf(first - second) + 0.00001, (first + second) * 0.98)
	var axis := delta.normalized()
	var pole := rig.global_basis.inverse() * pole_world
	var bend := (pole - axis * pole.dot(axis)).normalized()
	var along := (first * first - second * second + distance * distance) / (2.0 * distance)
	var height := sqrt(maxf(0.0, first * first - along * along))
	var elbow := a.origin + axis * along + bend * height
	var turn := Quaternion((b.origin - a.origin).normalized(), (elbow - a.origin).normalized())
	_orient(rig, upper, Basis(turn) * a.basis, weight)
	b = rig.get_bone_global_pose(lower)
	c = rig.get_bone_global_pose(palm)
	turn = Quaternion((c.origin - b.origin).normalized(), (rig.to_local(target_world) - b.origin).normalized())
	_orient(rig, lower, Basis(turn) * b.basis, weight)
