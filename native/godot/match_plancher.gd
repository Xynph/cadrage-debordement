extends RefCounted
## Plancher des joueurs (Léo, 24/11/2026 : « attention aux joueurs qui traversent le terrain »).
##
## Dernière pose de chaque image, pour chaque joueur : si une partie du corps passe sous la
## pelouse (y = 0, marges ci-dessous), elle est relevée au plus juste, sans toucher la racine :
##   - bras, tête, jambes : rotation de l'os pivot le plus proche dont l'origine est au-dessus du
##     sol (coude ou épaule, cou ou buste, genou ou hanche), dans le plan vertical, juste assez ;
##   - pied (os indépendant du rig) : remonté ;
##   - bassin, buste ou hanches eux-mêmes sous la marge : le modèle (pas la racine) est remonté ;
##   - joueur au sol dont un os resterait sous la pelouse (bras coincé sous le corps) : le modèle
##     est remonté juste assez.
## Dégagement (25/11/2026, défaut du ruck : jambes d'un soutien dans le porteur couché) : après le
## plancher, un joueur debout dont une jambe entre dans le corps d'un joueur couché a son modèle
## (pas sa racine) écarté à l'horizontale juste assez ; l'écart revient doucement à zéro.
## Retiré au début de l'image suivante (`restaurer`), comme les autres poses de présentation.
## Présentation seule : aucune place, aucun cap ni résultat ne change.

## Marges (m) au-dessus de la pelouse : extrémités (doigts, haut de la tête), articulations, tronc.
const MARGE_BOUT := 0.025
const MARGE_ARTICULATION := 0.035
const MARGE_PIED := 0.03
## Haut de la tête : à cette distance (m) de l'origine de l'os Head, le long de son axe.
const TETE := 0.2
## Chaînes : [pivots du plus proche au plus éloigné de l'extrémité], [points contrôlés].
const CHAINES := [
	[["LowerArm.L", "UpperArm.L", "Shoulder.L"], ["Fingers.L", "Thumb2.L", "MiddleHand.L", "Palm.L", "LowerArm.L"]],
	[["LowerArm.R", "UpperArm.R", "Shoulder.R"], ["Fingers.R", "Thumb2.R", "MiddleHand.R", "Palm.R", "LowerArm.R"]],
	[["Neck", "Torso"], ["Head", "Neck"]],
	[["LowerLeg.L", "UpperLeg.L"], ["LowerLeg.L"]],
	[["LowerLeg.R", "UpperLeg.R"], ["LowerLeg.R"]],
]
## Tronc et hanches : os -> marge (m) ; en dessous, le modèle est remonté.
const TRONC := {"Hips": 0.09, "Abdomen": 0.09, "Torso": 0.09, "Neck": 0.09, "UpperLeg.L": 0.035, "UpperLeg.R": 0.035}
const EXCLUS := ["Bone", "PoleTarget.L", "PoleTarget.R"]
## Dernier recours, joueur bas seulement (bassin sous BAS m) : si un os reste sous la pelouse
## (bras coincé sous le corps…), le modèle est remonté juste assez.
const BAS := 0.6
const PLANCHER := 0.002
const PIEDS := ["Foot.L", "Foot.R"]
## Passes au plus par chaîne (un pivot relevé peut laisser un point plus loin sous le sol).
const PASSES := 3
## Dégagement : joueur couché (buste sous COUCHE m), volumes capsules [os, os d'arrivée ou longueur
## le long de l'axe, rayon] du corps couché et des jambes debout, jeu laissé (m), portée (m) entre
## racines, retour de l'écart (m/s), passes au plus par joueur.
const COUCHE := 0.45
const CORPS_COUCHE := [["Hips", "Abdomen", 0.13], ["Abdomen", "Torso", 0.14], ["Torso", "Neck", 0.14], ["Head", 0.22, 0.1],
	["UpperLeg.L", "LowerLeg.L", 0.08], ["UpperLeg.R", "LowerLeg.R", 0.08], ["LowerLeg.L", "Foot.L", 0.06], ["LowerLeg.R", "Foot.R", 0.06],
	["UpperArm.L", "LowerArm.L", 0.06], ["UpperArm.R", "LowerArm.R", 0.06], ["LowerArm.L", "Palm.L", 0.05], ["LowerArm.R", "Palm.R", 0.05]]
const JAMBES_DEBOUT := [["UpperLeg.L", "LowerLeg.L", 0.08], ["UpperLeg.R", "LowerLeg.R", 0.08], ["LowerLeg.L", "Foot.L", 0.06],
	["LowerLeg.R", "Foot.R", 0.06], ["Foot.L", 0.16, 0.045], ["Foot.R", 0.16, 0.045]]
const JEU := 0.025
const PORTEE := 3.0
const RETOUR := 1.2
const PASSES_DEGAGEMENT := 6
const PRISE := 0.25
## Séparation des joueurs debout : volumes (tronc, tête, cuisses ; bras exclus), jeu laissé (m),
## portée (m) entre racines, passes au plus.
const TRONC_DEBOUT := [["Hips", "Abdomen", 0.13], ["Abdomen", "Torso", 0.14], ["Torso", "Neck", 0.14], ["Head", 0.22, 0.1],
	["UpperLeg.L", "LowerLeg.L", 0.08], ["UpperLeg.R", "LowerLeg.R", 0.08]]
## Corps entier (bras et bas des jambes compris, rayons de la sonde des contacts) : pour un joueur que
## personne ne doit toucher (n° 8 qui sort de la mêlée avec le ballon, 25/11/2026 : des avant-bras
## d'avants qui se déliaient entraient de 13 à 18 cm dans son buste).
const CORPS_ENTIER := TRONC_DEBOUT + [["LowerLeg.L", "Foot.L", 0.06], ["LowerLeg.R", "Foot.R", 0.06],
	["UpperArm.L", "LowerArm.L", 0.06], ["UpperArm.R", "LowerArm.R", 0.06], ["LowerArm.L", "Palm.L", 0.05], ["LowerArm.R", "Palm.R", 0.05]]
## Buste et tête seuls (demis liés au tunnel contre les avants liés).
const BUSTE_TETE := [["Hips", "Abdomen", 0.13], ["Abdomen", "Torso", 0.14], ["Torso", "Neck", 0.14], ["Head", 0.22, 0.1]]
## Joueur debout près d'un joueur couché : jambes, buste et tête (bras exclus : mains au ballon, liaisons).
const DEBOUT_SUR_COUCHE := JAMBES_DEBOUT + BUSTE_TETE
const JEU_DEBOUT := 0.01
## Bras (26/11/2026, sonde des contacts : bras dans les corps par milliers en mêlée, ballon porté,
## plaquage et ruck, jusqu'à 20 cm) : corps des autres que les bras ne traversent pas (tout sauf leurs
## bras), segments du bras [os, os d'arrivée, rayon, pivots du plus proche au plus éloigné], pénétration
## tolérée (m, bras au contact), jeu visé (m), passes au plus par bras, rotation au plus par passe (rad).
const CORPS_SANS_BRAS := TRONC_DEBOUT + [["LowerLeg.L", "Foot.L", 0.06], ["LowerLeg.R", "Foot.R", 0.06]]
const BRAS := {
	"L": [["UpperArm.L", "LowerArm.L", 0.06, ["UpperArm.L"]], ["LowerArm.L", "Palm.L", 0.05, ["LowerArm.L", "UpperArm.L"]]],
	"R": [["UpperArm.R", "LowerArm.R", 0.06, ["UpperArm.R"]], ["LowerArm.R", "Palm.R", 0.05, ["LowerArm.R", "UpperArm.R"]]],
}
const VOLUMES_BRAS := [["UpperArm.L", "LowerArm.L", 0.06], ["UpperArm.R", "LowerArm.R", 0.06],
	["LowerArm.L", "Palm.L", 0.05], ["LowerArm.R", "Palm.R", 0.05]]
const TOLERANCE_BRAS := 0.02
const JEU_BRAS := 0.005
const PASSES_BRAS := 12
const ROTATION_BRAS_MAX := 0.6
## Bras croisés des liaisons (27/12/2026, sonde des contacts : bras l'un dans l'autre jusqu'à 12 cm en mêlée et au
## ballon porté) : après le corps, les bras des joueurs liés sortent aussi des bras de leurs voisins liés, en
## BALAYAGES tours (chacun son tour, sur les bras déjà déplacés).
const BALAYAGES := 5
const TOLERANCE_FINALE := 0.028
## Continuité (27/12/2026 : résolue de zéro à chaque image, la sortie changeait de côté et la main sautait de
## plusieurs dizaines de cm) : chaque image repart de la correction de la précédente, qui s'efface à OUBLI_BRAS par
## seconde, et une correction ne tourne pas de plus de TOUR_BRAS rad/s (mêlée et ballon porté seulement).
const OUBLI_BRAS := 5.0
const TOUR_BRAS := 18.0
## Borne des REPRISES_BRAS sorties suivantes, quand un bras freiné est encore dans un autre.
const TOUR_BRAS_COINCE := 26.0
const REPRISES_BRAS := 3
## Part de la sortie faite à chaque passe : un bras pris entre deux corps se pose entre les deux au lieu d'osciller.
const PAS_BRAS := 0.6
## Longueur du bras, rayons compris (m) : au-delà, un volume ne peut pas toucher ce bras.
const PORTEE_BRAS := 0.9
const OS_BRAS := ["UpperArm.L", "LowerArm.L", "UpperArm.R", "LowerArm.R"]
## Haut du bras touché à moins de EPAULE_BRAS (m) de l'épaule : contact du tronc, laissé (sonde : « epaule »).
const EPAULE_BRAS := 0.06
## Bras coincé (28/12/2026, banc des contacts : bras croisés de 10 à 12 cm plusieurs secondes, quand la sortie d'un corps
## ramène au bras voisin et inversement) : enfoncé de plus de COINCE m après les balayages, il prend la pose libre la plus
## proche parmi des rotations essayées à l'épaule puis au coude (rad), à DIRECTIONS caps autour de l'os.
const COINCE := 0.032
const DIRECTIONS := 8
const ESSAIS_EPAULE := [0.2, 0.45, 0.75, 1.1]
const ESSAIS_COUDE := [0.35, 0.8, 1.3]
## Meilleures poses d'épaule reprises avec le coude ; coude jamais plus plié que COUDE_MIN (rad entre les deux os).
const EPAULES_GARDEES := 4
const COUDE_MIN := 0.7
## Prix d'une rotation (m d'enfoncement par rad) : de deux poses libres, la plus proche.
const PRIX_ROTATION := 0.004
## Prix d'une main au-dessus de l'épaule (m d'enfoncement par m) : lié, on tient un maillot, on ne lève pas le bras.
const PRIX_MAIN_LEVEE := 0.06
## 25/11/2026 : 2,6 m (comme la sonde des contacts) au lieu de 1,8 m : penché en mêlée, un avant a la
## tête 1,1 m devant ses pieds ; à 1,8 m, le demi qui se tourne contre un flanker n'était pas vu.
const PORTEE_DEBOUT := 2.6
## 28/12/2026 (banc des contacts) : 4 passes laissaient de 8 à 10 cm de buste dans un autre quand plusieurs joueurs se
## replient ensemble au milieu du paquet qui s'ouvre ; la boucle s'arrête d'elle-même dès que plus personne ne se touche.
const PASSES_SEPARATION := 12
## Deux joueurs liés (27/12/2026) : contact serré, têtes et bustes mêlés de LIES_SERRES m au plus (un joueur poussé en
## arrivant, ou qui change de place dans le paquet, y entrait de 9 à 20 cm pendant quelques images).
const LIES_SERRES := 0.055
## Bustes plus éloignés que cela (m) : ni têtes ni bustes ne se touchent.
const LIES_PORTEE := 1.25
## Écart d'un avant de mêlée : PAS_MELEE m/s au plus, il glisse autour de son voisin sans sauter. Pas à la sortie du
## n° 8 (`entiers`) : il doit s'écarter aussitôt.
const PAS_MELEE := 4.0
## Épaules de deux joueurs serrés (28/12/2026, banc des contacts : 9 bras croisés sur 10 au ballon porté étaient deux
## épaules l'une dans l'autre) : aucune pose du bras ne les sépare, ce sont les modèles qui s'écartent de quelques cm.
const EPAULES := [["UpperArm.L", 0.02, 0.045], ["UpperArm.R", 0.02, 0.045]]

## id -> {"rotations": {os: Quaternion}, "positions": {os: Vector3}, "y": float}
var _origines: Dictionary = {}
## id -> écart horizontal du modèle (monde) appliqué à l'image précédente (dégagement).
var _ecarts: Dictionary = {}
## id -> écart horizontal du modèle (monde) de la séparation des joueurs debout.
var _separations: Dictionary = {}
## id -> {os: correction du bras (rotation locale) de l'image précédente}.
var _bras_corriges: Dictionary = {}
## Part de l'écart du porteur suivie par le ballon tenu (0 à la prise, 1 après PRISE s).
var _poids_ballon := 0.0
## Corrections faites (tests, mesures).
var corrections := 0


## Début d'image : poses d'origine remises (à appeler avant les autres retraits de poses).
func restaurer(id: String, entry: Dictionary) -> void:
	if not _origines.has(id):
		return
	var o: Dictionary = _origines[id]
	_origines.erase(id)
	var rig: Skeleton3D = entry.get("rig")
	if rig != null:
		for os_id: int in o.rotations:
			rig.set_bone_pose_rotation(os_id, o.rotations[os_id])
		for os_id: int in o.positions:
			rig.set_bone_pose_position(os_id, o.positions[os_id])
	if o.has("modele") and is_instance_valid(entry.get("model")):
		(entry.model as Node3D).position.x = (o.modele as Vector3).x
		(entry.model as Node3D).position.z = (o.modele as Vector3).z
	if o.has("y") and is_instance_valid(entry.get("model")):
		(entry.model as Node3D).position.y = float(o.y)


## L'état des poses a été remis d'ailleurs (fin du ralenti) : rien à retirer. Les écarts et les corrections des bras d'avant
## le ralenti restent, pour être reposés tels quels.
func oublier() -> void:
	_origines.clear()


## Dernière pose de l'image.
func poser(id: String, entry: Dictionary) -> void:
	var rig: Skeleton3D = entry.get("rig")
	var model: Node3D = entry.get("model")
	if rig == null or model == null or not rig.is_visible_in_tree():
		return
	var o: Dictionary = _origines.get(id, {"rotations": {}, "positions": {}})
	# Tronc sous sa marge : le modèle est remonté (la racine reste à sa place).
	var deficit := 0.0
	for nom: String in TRONC:
		var i := rig.find_bone(nom)
		if i >= 0:
			deficit = maxf(deficit, float(TRONC[nom]) - _monde(rig, i).origin.y)
	if deficit > 0.0:
		o["y"] = model.position.y
		model.position.y += deficit
		corrections += 1
	for chaine: Array in CHAINES:
		for passe in PASSES:
			var bas := _plus_bas(rig, chaine[1])
			if bas.is_empty():
				break
			var marge: float = MARGE_BOUT if bas.bout else MARGE_ARTICULATION
			if float(bas.point.y) >= marge - 0.0005:
				break
			if not _relever(rig, chaine[0], bas.point, marge, o):
				break
			corrections += 1
	for nom: String in PIEDS:
		var i := rig.find_bone(nom)
		if i < 0:
			continue
		var y := _monde(rig, i).origin.y
		if y < MARGE_PIED:
			if not o.positions.has(i):
				o.positions[i] = rig.get_bone_pose_position(i)
			# Hauteur monde -> repère du parent de l'os (racine du rig).
			var parent := rig.get_bone_parent(i)
			var repere := rig.global_transform * (rig.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY)
			var haut := repere.basis.inverse() * Vector3(0.0, MARGE_PIED - y, 0.0)
			rig.set_bone_pose_position(i, rig.get_bone_pose_position(i) + haut)
			corrections += 1
	var bassin := rig.find_bone("Hips")
	if bassin >= 0 and _monde(rig, bassin).origin.y < BAS:
		var reste := PLANCHER - _plus_bas_tout(rig)
		if reste > 0.0:
			if not o.has("y"):
				o["y"] = model.position.y
			model.position.y += reste
			corrections += 1
	if not o.rotations.is_empty() or not o.positions.is_empty() or o.has("y") or o.has("modele"):
		_origines[id] = o


## Dégagement, après `poser` (écart horizontal seul : le plancher reste acquis) : les jambes des joueurs debout sortent du corps des joueurs couchés.
## `ballon` : ballon tenu par `porteur` (null s'il n'est pas dans ses mains) ; il suit l'écart du
## porteur, avec un poids qui monte en PRISE s après la prise (aucun bond du ballon). À la passe, le
## vol part de la place montrée. Présentation seule.
func degager(actors: Dictionary, delta: float, porteur: String = "", ballon: Node3D = null) -> void:
	_poids_ballon = move_toward(_poids_ballon, 1.0, delta / PRISE) if ballon != null else 0.0
	var couches: Array = []
	for id: String in actors:
		var rig: Skeleton3D = actors[id].get("rig")
		if rig == null or not rig.is_visible_in_tree():
			continue
		var torse := rig.find_bone("Torso")
		if torse >= 0 and _monde(rig, torse).origin.y < COUCHE:
			couches.append(id)
	for id: String in actors.keys():
		var entry: Dictionary = actors[id]
		var model: Node3D = entry.get("model")
		var rig: Skeleton3D = entry.get("rig")
		var ecart: Vector3 = (_ecarts.get(id, Vector3.ZERO) as Vector3).move_toward(Vector3.ZERO, RETOUR * delta)
		if id in couches or model == null or rig == null or not rig.is_visible_in_tree():
			_ecarts.erase(id)
			continue
		var racine: Vector3 = (entry.node as Node3D).global_position
		var voisins: Array = []
		for c: String in couches:
			if (actors[c].node as Node3D).global_position.distance_to(racine) <= PORTEE:
				voisins.append(actors[c].rig)
		if voisins.is_empty() and ecart.is_zero_approx():
			_ecarts.erase(id)
			continue
		var origine := model.position
		model.global_position += ecart
		for passe in PASSES_DEGAGEMENT:
			var pousse := _poussee(rig, voisins, id != porteur)
			if pousse.is_zero_approx():
				break
			model.global_position += pousse
			ecart += pousse
		if ecart.is_zero_approx():
			model.position = origine
			_ecarts.erase(id)
			continue
		_ecarts[id] = ecart
		if id == porteur and ballon != null:
			var reel := model.global_position - (model.get_parent() as Node3D).global_transform * origine
			reel.y = 0.0
			ballon.global_position += reel * _poids_ballon
		var o: Dictionary = _origines.get(id, {"rotations": {}, "positions": {}})
		o["modele"] = origine
		_origines[id] = o
		corrections += 1


## Séparation, après `degager` (25/11/2026, sonde des contacts du match filmé : deux joueurs debout
## qui marchent l'un dans l'autre, têtes qui se fondent au ruck, plaqueur dont le buste entre dans
## celui du porteur) : deux joueurs debout dont le tronc, les cuisses ou la tête se pénètrent ont
## leurs modèles (pas leurs racines) écartés à l'horizontale, chacun de la moitié, juste assez ;
## l'écart revient à zéro à RETOUR m/s. Bras exclus (liaisons, plaquages : contact voulu).
## `exclus` : joueurs liés à une phase où le contact est voulu (mêlée, ballon porté), jamais écartés
## entre eux ni repoussés ; 25/11/2026 : ils restent des obstacles pour les autres (demi qui longe le
## paquet à la sortie de mêlée, joueur qui rejoint le ballon porté, repli après l'essai), qui sont
## écartés seuls, de tout l'écart.
## `entiers` : joueurs que personne ne traverse, bras et jambes compris (CORPS_ENTIER, pour tout couple
## où l'un d'eux figure).
## Le ballon tenu suit l'écart de son porteur. Présentation seule.
## `demis` (parmi les `exclus`) : demis de mêlée liés au tunnel ; 26/11/2026 (sonde des contacts : tête du
## demi qui introduit dans le buste de son pilier, jusqu'à 23 cm, pendant qu'il s'accroupit) : leur buste et
## leur tête sortent de ceux des avants liés, et c'est le demi seul qui s'écarte (les paquets ne bougent pas).
## `serres` : joueurs d'une même mêlée ou d'un même ballon porté, liés ou non, dont les épaules ne se mêlent pas (EPAULES).
## `melee` : paquets formés sur des places fixes ; deux avants s'écartent toujours chacun du côté de sa place.
## `passants` : joueurs de passage au contact d'un paquet ; ils en contournent aussi les bras et les jambes.
func separer(actors: Dictionary, delta: float, exclus: Dictionary = {}, porteur: String = "", ballon: Node3D = null, entiers: Dictionary = {}, demis: Dictionary = {}, serres: Dictionary = {}, melee: bool = false, passants: Dictionary = {}) -> void:
	var ids: Array = []
	var epaules: Dictionary = {}
	var volumes: Dictionary = {}
	var complets: Dictionary = {}
	var bustes: Dictionary = {}
	var racines: Dictionary = {}
	for id: String in actors:
		var entry: Dictionary = actors[id]
		var rig: Skeleton3D = entry.get("rig")
		var model: Node3D = entry.get("model")
		var ecart: Vector3 = (_separations.get(id, Vector3.ZERO) as Vector3).move_toward(Vector3.ZERO, RETOUR * delta)
		_separations[id] = ecart
		if model == null or rig == null or not rig.is_visible_in_tree():
			_separations.erase(id)
			continue
		var torse := rig.find_bone("Torso")
		if torse < 0 or _monde(rig, torse).origin.y < COUCHE:
			_separations.erase(id)
			continue
		ids.append(id)
		volumes[id] = _volumes(rig, TRONC_DEBOUT)
		if not entiers.is_empty() or not passants.is_empty() and (exclus.has(id) or passants.has(id)):
			complets[id] = _volumes(rig, CORPS_ENTIER)
		if exclus.has(id):
			bustes[id] = _volumes(rig, BUSTE_TETE)
		if serres.has(id):
			epaules[id] = _volumes(rig, EPAULES)
		racines[id] = (entry.node as Node3D).global_position
	# Écart de cette image : l'écart précédent (qui revient doucement) puis les poussées.
	var poussees: Dictionary = {}
	for id: String in ids:
		poussees[id] = _separations.get(id, Vector3.ZERO)
	# 26/11/2026 (sonde des contacts : tibia dans la tête du plaqué jusqu'à 10 cm) : les poussées entre joueurs
	# debout ramenaient au ruck les jambes que `degager` venait de sortir du joueur couché. Les couchés restent
	# donc des obstacles fixes pour les jambes, le buste et la tête des joueurs debout proches (plaqueur penché
	# sur le ballon dont le ventre recevait la tête du plaqué), à chaque passe.
	var couches: Array = []
	for id: String in actors:
		var rig: Skeleton3D = actors[id].get("rig")
		if rig == null or not rig.is_visible_in_tree() or ids.has(id):
			continue
		var torse := rig.find_bone("Torso")
		if torse >= 0:
			couches.append([(actors[id].node as Node3D).global_position, _volumes(rig, CORPS_COUCHE)])
	var jambes: Dictionary = {}
	for id: String in ids:
		if exclus.has(id):
			continue
		var proches: Array = []
		for c: Array in couches:
			if (c[0] as Vector3).distance_to(racines[id]) <= PORTEE:
				proches.append(c[1])
		if not proches.is_empty():
			jambes[id] = [_volumes(actors[id].rig, DEBOUT_SUR_COUCHE), proches]
	# Couples proches ; ceux d'un joueur gardé entier en dernier : à chaque passe, c'est lui qui a le
	# dernier mot (ses voisins ne repoussent pas dans lui celui qu'il vient d'écarter).
	var couples: Array = []
	var couples_entiers: Array = []
	var couples_demis: Array = []
	var couples_lies: Array = []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: String = ids[i]
			var b: String = ids[j]
			if (racines[a] as Vector3).distance_to(racines[b]) > PORTEE_DEBOUT:
				continue
			if exclus.has(a) and exclus.has(b):
				if demis.has(a) != demis.has(b):
					couples_demis.append([b, a] if demis.has(a) else [a, b])
				elif not demis.has(a) and (bustes[a][1][1] as Vector3).distance_to(bustes[b][1][1]) < LIES_PORTEE:
					couples_lies.append([a, b])
				continue
			(couples_entiers if entiers.has(a) or entiers.has(b) else couples).append([a, b])
	couples.append_array(couples_entiers)
	# Couple sans contact dont aucun des deux n'a été poussé depuis (`poussees` à ce moment-là) : pas recalculé.
	var libres: Dictionary = {}
	for passe in PASSES_SEPARATION * (2 if not couples_entiers.is_empty() else 1):
		var bouge := false
		for couple: Array in couples:
			var a: String = couple[0]
			var b: String = couple[1]
			if libres.has(couple) and libres[couple][0] == poussees[a] and libres[couple][1] == poussees[b]:
				continue
			var fixe_a := exclus.has(a)
			var fixe_b := exclus.has(b)
			var entier := entiers.has(a) or entiers.has(b) or (fixe_a and passants.has(b)) or (fixe_b and passants.has(a))
			var p := _poussee_mutuelle(complets[a] if entier else volumes[a], poussees[a], complets[b] if entier else volumes[b], poussees[b], racines[a] - racines[b])
			if p.is_zero_approx() and epaules.has(a) and epaules.has(b):
				p = _poussee_mutuelle(epaules[a], poussees[a], epaules[b], poussees[b], racines[a] - racines[b])
			if p.is_zero_approx():
				libres[couple] = [poussees[a], poussees[b]]
				continue
			if melee and serres.has(a) and serres.has(b):
				p = _de_son_cote(p, racines[a] - racines[b])
			# Lié (exclu) : jamais déplacé ; gardé entier : l'autre s'écarte de tout l'écart.
			var part_a := 0.0 if fixe_a else (1.0 if fixe_b else (0.0 if entiers.has(a) and not entiers.has(b) else (1.0 if entiers.has(b) and not entiers.has(a) else 0.5)))
			poussees[a] += p * part_a
			poussees[b] -= p * (1.0 - part_a)
			bouge = true
		for id: String in jambes:
			var p := _hors_des_couches(jambes[id][0], poussees[id], jambes[id][1], racines[id])
			if not p.is_zero_approx():
				poussees[id] += p
				bouge = true
		# Deux liés : ils restent serrés ; seul l'excès de têtes ou de bustes l'un dans l'autre est rendu.
		for couple: Array in couples_lies:
			var a: String = couple[0]
			var b: String = couple[1]
			if libres.has(couple) and libres[couple][0] == poussees[a] and libres[couple][1] == poussees[b]:
				continue
			var exces := _penetration(bustes[a], poussees[a], bustes[b], poussees[b]) - LIES_SERRES
			var p := Vector3.ZERO
			if exces > 0.0:
				p = _poussee_mutuelle(bustes[a], poussees[a], bustes[b], poussees[b], racines[a] - racines[b]).normalized() * exces
				if melee:
					p = _de_son_cote(p, racines[a] - racines[b])
			elif epaules.has(a) and epaules.has(b):
				p = _poussee_mutuelle(epaules[a], poussees[a], epaules[b], poussees[b], racines[a] - racines[b])
			if p.is_zero_approx():
				libres[couple] = [poussees[a], poussees[b]]
				continue
			poussees[a] += p * 0.5
			poussees[b] -= p * 0.5
			bouge = true
		# [avant lié, demi] : le demi s'écarte de tout l'écart, buste et tête seulement, toujours du côté
		# où il se tient (de la racine de l'avant vers la sienne) : jamais poussé à travers le paquet.
		for couple: Array in couples_demis:
			var a: String = couple[0]
			var b: String = couple[1]
			var dehors: Vector3 = racines[b] - racines[a]
			dehors.y = 0.0
			var p := _penetration(bustes[a], poussees[a], bustes[b], poussees[b])
			if p > 0.0 and dehors.length() > 0.001:
				poussees[b] += dehors.normalized() * p
				bouge = true
		if not bouge:
			break
	for id: String in ids:
		var ecart: Vector3 = poussees[id]
		if melee and entiers.is_empty() and epaules.has(id) and not demis.has(id) and delta > 0.0:
			var precedent: Vector3 = _separations.get(id, Vector3.ZERO)
			ecart = precedent + (ecart - precedent).limit_length(PAS_MELEE * delta)
		# Joueur qui vient de se lier (ballon porté, mêlée) : plus poussé, son écart d'arrivée se résorbe (27/12/2026 :
		# il revenait d'un coup à sa place, dans les liés).
		if ecart.is_zero_approx():
			_separations.erase(id)
			continue
		_separations[id] = ecart
		var entry: Dictionary = actors[id]
		var model: Node3D = entry.model
		var o: Dictionary = _origines.get(id, {"rotations": {}, "positions": {}})
		if not o.has("modele"):
			o["modele"] = model.position
		_origines[id] = o
		model.global_position += ecart
		if id == porteur and ballon != null:
			ballon.global_position += Vector3(ecart.x, 0.0, ecart.z) * _poids_ballon
		corrections += 1


## Poussée de deux avants d'une mêlée, arrivée comprise : jamais contre le sens de leurs racines, ils glissent l'un autour
## de l'autre vers leur côté. 28/12/2026 : poussés du mauvais côté dans la cohue, ils restaient bloqués (27 cm l'un dans
## l'autre toute la mêlée au banc à 60 images par seconde).
static func _de_son_cote(p: Vector3, racines: Vector3) -> Vector3:
	racines.y = 0.0
	if racines.length() < 0.2 or p.dot(racines) >= 0.0:
		return p
	var sens := racines.normalized()
	var cote := p - sens * p.dot(sens)
	if cote.length() < 0.01:
		cote = sens.cross(Vector3.UP)
	return cote.normalized() * p.length()


## Bras, après `separer` (dernière pose de l'image) : le haut du bras ou l'avant-bras d'un joueur qui entre
## dans le corps d'un autre (CORPS_SANS_BRAS, à moins de PORTEE_DEBOUT) au-delà de TOLERANCE_BRAS est tourné
## au coude ou à l'épaule, juste assez pour revenir au contact (JEU_BRAS) : liaisons de mêlée et de ballon
## porté, bras du plaqueur et des joueurs du ruck posés sur le corps, pas dedans. Ni racine ni modèle ne
## bougent (aucun joueur écarté), têtes et bustes inchangés. `garder` : joueurs dont les bras restent tels
## quels (porteur qui tient le ballon). `lies` : joueurs serrés (vrai : mêlée ou ballon porté, faux : plaquage ou
## ruck), dont les bras ne se traversent pas non plus entre eux ; `tiennent` : liés qui ont le ballon en main, leurs
## bras restent dessus et ce sont ceux des autres qui s'écartent. Retiré au début de l'image suivante (`restaurer`).
## `coupe` : la caméra vient de couper, rien à raccorder à l'image précédente.
func rentrer_bras(actors: Dictionary, garder: Dictionary = {}, lies: Dictionary = {}, tiennent: Dictionary = {}, delta: float = 0.0, coupe: bool = false) -> void:
	if coupe:
		_bras_corriges.clear()
		delta = 0.0
	var ids: Array = []
	var corps: Dictionary = {}
	var racines: Dictionary = {}
	for id: String in actors:
		var rig: Skeleton3D = actors[id].get("rig")
		if rig == null or not rig.is_visible_in_tree():
			continue
		ids.append(id)
		corps[id] = _volumes(rig, CORPS_SANS_BRAS)
		racines[id] = (actors[id].node as Node3D).global_position
	var voisins: Dictionary = {}
	var proches: Dictionary = {}
	var bases: Dictionary = {}
	for a: String in ids:
		if bool(lies.get(a, false)) and not garder.has(a):
			bases[a] = _reprendre_bras(a, actors[a].rig, delta)
	_sortir_les_bras(actors, ids, corps, racines, voisins, garder, lies, tiennent, proches)
	for a: String in _bras_corriges.keys():
		if not bases.has(a):
			_bras_corriges.erase(a)
	var precedentes := _bras_corriges.duplicate()
	# Bras freiné en chemin (28/12/2026 : deux joueurs serrés qui arrivent au contact ou se quittent) : de là où il est, il
	# sort encore de ce qu'il touche, au plus court, et ses voisins s'écartent de lui.
	for reprise in REPRISES_BRAS + 1:
		var freines := false
		for a: String in bases:
			freines = _retenir_bras(a, actors[a].rig, bases[a], (TOUR_BRAS if reprise == 0 else TOUR_BRAS_COINCE) * delta, precedentes) or freines
		if not freines or reprise == REPRISES_BRAS:
			break
		_sortir_les_bras(actors, ids, corps, racines, voisins, garder, lies, tiennent, proches)


## Bras remis à la correction de l'image précédente (en partie effacée) ; rend leurs rotations d'avant.
func _reprendre_bras(a: String, rig: Skeleton3D, delta: float) -> Dictionary:
	var base := {}
	var avant: Dictionary = _bras_corriges.get(a, {})
	for nom: String in OS_BRAS:
		var i := rig.find_bone(nom)
		if i < 0:
			continue
		base[i] = rig.get_bone_pose_rotation(i)
		if avant.has(i):
			var reste := Quaternion.IDENTITY.slerp(avant[i], exp(-OUBLI_BRAS * delta))
			avant[i] = reste
			_tourner(a, rig, i, (reste * (base[i] as Quaternion)).normalized())
	return base


## Correction de cette image, à `tour` rad au plus (nul : sans borne) de celle de l'image précédente (`precedentes`), gardée
## pour la suivante ; rend vrai si elle a été freinée.
func _retenir_bras(a: String, rig: Skeleton3D, base: Dictionary, tour: float, precedentes: Dictionary) -> bool:
	var freine := false
	var avant: Dictionary = precedentes.get(a, {})
	var garde := {}
	for i: int in base:
		var voulue := (rig.get_bone_pose_rotation(i) * (base[i] as Quaternion).inverse()).normalized()
		var de: Quaternion = avant.get(i, Quaternion.IDENTITY)
		var angle := de.angle_to(voulue)
		if tour > 0.0 and angle > tour:
			freine = true
			voulue = de.slerp(voulue, tour / angle).normalized()
			_tourner(a, rig, i, (voulue * (base[i] as Quaternion)).normalized())
		if voulue.angle_to(Quaternion.IDENTITY) > 0.002:
			garde[i] = voulue
	if garde.is_empty():
		_bras_corriges.erase(a)
	else:
		_bras_corriges[a] = garde
	return freine


func _tourner(a: String, rig: Skeleton3D, i: int, rotation_: Quaternion) -> void:
	var o: Dictionary = _origines.get(a, {"rotations": {}, "positions": {}})
	if not o.rotations.has(i):
		o.rotations[i] = rig.get_bone_pose_rotation(i)
	rig.set_bone_pose_rotation(i, rotation_)
	_origines[a] = o


func _sortir_les_bras(actors: Dictionary, ids: Array, corps: Dictionary, racines: Dictionary, voisins: Dictionary, garder: Dictionary,
		lies: Dictionary, tiennent: Dictionary, proches: Dictionary) -> void:
	for a: String in ids:
		if garder.has(a):
			continue
		# Racines et corps ne bougent pas d'une reprise à l'autre : voisins cherchés une seule fois.
		if not proches.has(a):
			var corps_voisins: Array = []
			var lies_voisins: Array = []
			for b: String in ids:
				if b != a and (racines[a] as Vector3).distance_to(racines[b]) <= PORTEE_DEBOUT:
					corps_voisins.append_array(corps[b])
					if lies.has(b):
						lies_voisins.append(b)
			voisins[a] = corps_voisins
			proches[a] = lies_voisins
		var autres: Array = voisins[a]
		var pres: Array = proches[a]
		# Un lié est sorti des corps et des bras à la fois, plus bas.
		if not autres.is_empty() and (not bool(lies.get(a, false)) or tiennent.has(a) or pres.is_empty()):
			_rentrer(a, actors[a].rig, autres, racines[a])
	var liaisons: Array = ids.filter(func(id: String) -> bool: return lies.has(id) and voisins.has(id) and not (proches[id] as Array).is_empty())
	if liaisons.size() < 2:
		return
	var bras: Dictionary = {}
	for id: String in ids:
		if lies.has(id):
			bras[id] = _volumes(actors[id].rig, VOLUMES_BRAS)
	# Au tour suivant, seulement ceux dont un voisin vient de bouger les bras.
	var a_revoir: Dictionary = {}
	for a: String in liaisons:
		a_revoir[a] = true
	var tournes: Dictionary = {}
	for balayage in BALAYAGES:
		var suivants: Dictionary = {}
		for a: String in liaisons:
			if tiennent.has(a) or not a_revoir.has(a):
				continue
			var autres: Array = (voisins[a] as Array).duplicate()
			for b: String in proches[a]:
				autres.append_array(bras[b])
			if _rentrer(a, actors[a].rig, autres, racines[a], TOLERANCE_BRAS, PAS_BRAS):
				bras[a] = _volumes(actors[a].rig, VOLUMES_BRAS)
				tournes[a] = true
				for b: String in proches[a]:
					suivants[b] = true
		if suivants.is_empty():
			break
		a_revoir = suivants
	for a: String in liaisons:
		if tiennent.has(a):
			# Porteur du ballon : ses bras ne bougent que si un voisin n'a pas pu s'en écarter.
			var autres: Array = []
			for b: String in proches[a]:
				autres.append_array(bras[b])
			_rentrer(a, actors[a].rig, autres, racines[a], TOLERANCE_FINALE)
		elif tournes.has(a):
			# Le corps d'abord : un bras écarté d'un autre ne reste pas dans un buste.
			_rentrer(a, actors[a].rig, voisins[a], racines[a], TOLERANCE_FINALE)
	for a: String in liaisons:
		if tournes.has(a):
			bras[a] = _volumes(actors[a].rig, VOLUMES_BRAS)
	for a: String in liaisons:
		# Plaquage et ruck (`lies` faux) : pas de raccord à l'image précédente, la pose libre changerait d'une image à l'autre.
		if tiennent.has(a) or not tournes.has(a) or not lies[a]:
			continue
		var autres: Array = []
		for b: String in proches[a]:
			autres.append_array(bras[b])
		if _decoincer(a, actors[a].rig, voisins[a], autres):
			bras[a] = _volumes(actors[a].rig, VOLUMES_BRAS)


## Bras de `a` encore enfoncés de plus de COINCE m dans les corps ou les `bras` voisins : pose libre la plus proche ; rend
## vrai si un bras a tourné.
func _decoincer(a: String, rig: Skeleton3D, corps: Array, bras_voisins: Array) -> bool:
	var tourne := false
	for cote: String in BRAS:
		var haut := rig.find_bone(BRAS[cote][0][0])
		var coude := rig.find_bone(BRAS[cote][1][0])
		var main := rig.find_bone(BRAS[cote][1][1])
		if haut < 0 or coude < 0 or main < 0:
			continue
		var p0 := _monde(rig, haut).origin
		var bras := _monde(rig, coude).origin - p0
		var avant := _monde(rig, main).origin - p0 - bras
		# [volume, distance à l'épaule en deçà de laquelle le contact est celui du tronc] : contre un autre bras, tout compte.
		var a_portee: Array = []
		for liste: Array in [[corps, EPAULE_BRAS], [bras_voisins, 0.0]]:
			for v: Array in liste[0]:
				var portee := PORTEE_BRAS + (v[0] as Vector3).distance_to(v[1]) * 0.5
				if (((v[0] as Vector3) + (v[1] as Vector3)) * 0.5).distance_squared_to(p0) < portee * portee:
					a_portee.append([v[0], v[1], v[2], liste[1]])
		var depart := _enfoncement(p0, bras, avant, a_portee)
		if depart <= COINCE:
			continue
		var essais: Array = [[depart, Quaternion.IDENTITY, Quaternion.IDENTITY]]
		for axe: Vector3 in _axes(bras):
			for angle: float in ESSAIS_EPAULE:
				var q := Quaternion(axe, angle)
				essais.append([_enfoncement(p0, q * bras, q * avant, a_portee) + angle * PRIX_ROTATION + _main_levee(q * (bras + avant)), q, Quaternion.IDENTITY])
		essais.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		var meilleur: Array = essais[0]
		for essai: Array in essais.slice(0, EPAULES_GARDEES):
			var q: Quaternion = essai[1]
			for axe: Vector3 in _axes(avant):
				for angle: float in ESSAIS_COUDE:
					var e := Quaternion(axe, angle)
					var plie: Vector3 = e * avant
					if (-bras).angle_to(plie) < COUDE_MIN:
						continue
					var prix := _enfoncement(p0, q * bras, q * plie, a_portee) + (q.get_angle() + angle) * PRIX_ROTATION + _main_levee(q * (bras + plie))
					if prix < float(meilleur[0]):
						meilleur = [prix, q, e]
		if float(meilleur[0]) > depart - 0.01:
			continue
		_tourner_monde(a, rig, haut, meilleur[1])
		# Le coude a déjà suivi l'épaule : sa rotation est exprimée après elle.
		_tourner_monde(a, rig, coude, (meilleur[1] as Quaternion) * (meilleur[2] as Quaternion) * (meilleur[1] as Quaternion).inverse())
		tourne = true
	if tourne:
		corrections += 1
	return tourne


## Prix (m) d'une pose dont la main est à `main` de l'épaule.
static func _main_levee(main: Vector3) -> float:
	return maxf(0.0, main.y) * PRIX_MAIN_LEVEE


## DIRECTIONS axes de rotation autour d'un os, perpendiculaires à lui.
static func _axes(os_: Vector3) -> Array:
	var d := os_.normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var sortie: Array = []
	for i in DIRECTIONS:
		sortie.append(u.rotated(d, TAU * i / DIRECTIONS))
	return sortie


## Plus fort enfoncement (m) d'un bras (épaule `p0`, os `bras` puis `avant`) dans `autres`, ou main sous la pelouse.
static func _enfoncement(p0: Vector3, bras: Vector3, avant: Vector3, autres: Array) -> float:
	var p1 := p0 + bras
	var p2 := p1 + avant
	var pire := maxf(0.0, 0.1 - p2.y)
	for v: Array in autres:
		var r := Geometry3D.get_closest_points_between_segments(p0, p1, v[0], v[1])
		if (r[0] as Vector3).distance_to(p0) >= float(v[3]):
			pire = maxf(pire, 0.06 + float(v[2]) - (r[0] as Vector3).distance_to(r[1]))
		r = Geometry3D.get_closest_points_between_segments(p1, p2, v[0], v[1])
		pire = maxf(pire, 0.05 + float(v[2]) - (r[0] as Vector3).distance_to(r[1]))
	return pire


## Os tourné de `rotation_` (monde), la pose d'origine gardée pour `restaurer`.
func _tourner_monde(a: String, rig: Skeleton3D, i: int, rotation_: Quaternion) -> void:
	var r := rig.global_basis.orthonormalized().get_rotation_quaternion()
	var voulu := r.inverse() * rotation_ * r * rig.get_bone_global_pose(i).basis.get_rotation_quaternion()
	var parent := rig.get_bone_parent(i)
	var parent_rot := rig.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	_tourner(a, rig, i, (parent_rot.inverse() * voulu).normalized())


## Bras de `a` sortis des volumes `autres` ; rend vrai si un bras a tourné.
func _rentrer(a: String, rig: Skeleton3D, autres: Array, racine: Vector3, tolerance: float = TOLERANCE_BRAS, part: float = 1.0) -> bool:
	var o: Dictionary = _origines.get(a, {"rotations": {}, "positions": {}})
	var tourne := false
	for cote: String in BRAS:
		# Seuls les volumes à portée de ce bras (calcul divisé d'autant dans un paquet de seize joueurs).
		var epaule := _monde(rig, rig.find_bone(BRAS[cote][0][0])).origin
		var a_portee: Array = []
		for v: Array in autres:
			var portee := PORTEE_BRAS + (v[0] as Vector3).distance_to(v[1]) * 0.5
			if (((v[0] as Vector3) + (v[1] as Vector3)) * 0.5).distance_squared_to(epaule) < portee * portee:
				a_portee.append(v)
		if a_portee.is_empty():
			continue
		for passe in PASSES_BRAS:
			if not _sortir_bras(rig, BRAS[cote], a_portee, racine, o, tolerance, part):
				break
			tourne = true
	if tourne:
		# Bras tourné : la main ne passe pas sous la pelouse pour autant (chaînes des bras du plancher).
		for chaine: Array in CHAINES.slice(0, 2):
			for passe in PASSES:
				var bas := _plus_bas(rig, chaine[1])
				if bas.is_empty():
					break
				var marge: float = MARGE_BOUT if bas.bout else MARGE_ARTICULATION
				if float(bas.point.y) >= marge - 0.0005 or not _relever(rig, chaine[0], bas.point, marge, o):
					break
		_origines[a] = o
		corrections += 1
	return tourne


## Une passe pour un bras (`segments` de BRAS) : son point le plus enfoncé dans les volumes `autres` est
## ramené au contact par la rotation d'un pivot (coude pour l'avant-bras, sinon épaule). Rend vrai si un
## os a tourné.
func _sortir_bras(rig: Skeleton3D, segments: Array, autres: Array, racine: Vector3, o: Dictionary, tolerance: float = TOLERANCE_BRAS, part: float = 1.0) -> bool:
	var g := rig.global_transform
	var pire := tolerance
	var point := Vector3.ZERO
	var dehors := Vector3.ZERO
	var pivots: Array = []
	for s: Array in segments:
		var i := rig.find_bone(s[0])
		var j := rig.find_bone(s[1])
		if i < 0 or j < 0:
			continue
		var p0 := (g * rig.get_bone_global_pose(i)).origin
		var p1 := (g * rig.get_bone_global_pose(j)).origin
		for v: Array in autres:
			var r := Geometry3D.get_closest_points_between_segments(p0, p1, v[0], v[1])
			var p := float(s[2]) + float(v[2]) - (r[0] as Vector3).distance_to(r[1])
			# Contact à l'articulation de l'épaule : c'est le tronc, aucune rotation du bras ne l'en sort.
			if p <= pire or (r[0] as Vector3).distance_to(p0) < EPAULE_BRAS and str(s[0]).begins_with("UpperArm"):
				continue
			var d: Vector3 = r[0] - r[1]
			if d.length() < 0.01:
				# Bras sur l'axe du volume : ressorti du côté de l'épaule.
				var axe: Vector3 = (v[1] as Vector3) - (v[0] as Vector3)
				d = p0 - (r[1] as Vector3)
				if axe.length() > 0.001:
					d -= axe.normalized() * d.dot(axe.normalized())
				if d.length() < 0.01:
					d = racine - (r[1] as Vector3)
					d.y = 0.0
			if d.length() < 0.001:
				continue
			pire = p
			point = r[0]
			dehors = d.normalized()
			pivots = s[3]
	if pivots.is_empty():
		return false
	var voulu_m := pire + JEU_BRAS
	# Pivot le plus efficace (bras de levier perpendiculaire à la sortie le plus long) : l'épaule quand le
	# point enfoncé est près du coude, le coude quand c'est la main.
	var meilleur := -1
	var effet := 0.05
	var levier := Vector3.ZERO
	var perpendiculaire := Vector3.ZERO
	for nom: String in pivots:
		var i := rig.find_bone(nom)
		if i < 0:
			continue
		var l := point - (g * rig.get_bone_global_pose(i)).origin
		if l.length() < 0.05:
			continue
		var perp := dehors - l.normalized() * dehors.dot(l.normalized())
		if l.length() * perp.length() > effet:
			effet = l.length() * perp.length()
			meilleur = i
			levier = l
			perpendiculaire = perp
	if meilleur >= 0:
		var i := meilleur
		var angle := asin(clampf(voulu_m / effet, 0.0, sin(ROTATION_BRAS_MAX))) * part
		var monde := Quaternion(levier.cross(perpendiculaire).normalized(), angle)
		var r := rig.global_basis.orthonormalized().get_rotation_quaternion()
		var actuel := rig.get_bone_global_pose(i).basis.get_rotation_quaternion()
		var voulu := r.inverse() * monde * r * actuel
		var parent := rig.get_bone_parent(i)
		var parent_rot := rig.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		if not o.rotations.has(i):
			o.rotations[i] = rig.get_bone_pose_rotation(i)
		rig.set_bone_pose_rotation(i, (parent_rot.inverse() * voulu).normalized())
		return true
	return false


## Poussée horizontale (monde) qui sépare les volumes `va` (décalés de `da`) de `vb` (décalés de `db`) :
## à ajouter à a et retirer à b (zéro s'ils ne se pénètrent pas). `racines` : racine de a moins celle de b.
static func _poussee_mutuelle(va: Array, da: Vector3, vb: Array, db: Vector3, racines: Vector3) -> Vector3:
	var pire := 0.0
	var vers := Vector3.ZERO
	for s1: Array in va:
		for s2: Array in vb:
			var r := Geometry3D.get_closest_points_between_segments(s1[0] + da, s1[1] + da, s2[0] + db, s2[1] + db)
			var p := float(s1[2]) + float(s2[2]) + JEU_DEBOUT - (r[0] as Vector3).distance_to(r[1])
			if p <= pire:
				continue
			var d: Vector3 = r[0] - r[1]
			var longueur := d.length()
			d.y = 0.0
			if d.length() >= 0.02 and longueur > 0.001:
				p *= minf(longueur / d.length(), 3.0)
			if d.length() < 0.02:
				d = racines + da - db
				d.y = 0.0
			if d.length() < 0.001:
				d = Vector3.RIGHT
			pire = p
			vers = d.normalized() * p
	return vers


## Plus forte pénétration (m, jeu JEU_DEBOUT compris) entre les volumes `va` (décalés de `da`) et `vb` (de `db`).
static func _penetration(va: Array, da: Vector3, vb: Array, db: Vector3) -> float:
	var pire := 0.0
	for s1: Array in va:
		for s2: Array in vb:
			var r := Geometry3D.get_closest_points_between_segments(s1[0] + da, s1[1] + da, s2[0] + db, s2[1] + db)
			pire = maxf(pire, float(s1[2]) + float(s2[2]) + JEU_DEBOUT - (r[0] as Vector3).distance_to(r[1]))
	return pire


## Poussée horizontale (monde) qui sort les jambes `jambes` (décalées de `decal`) des corps couchés
## `corps` (volumes déjà calculés) ; `racine` : pieds du joueur debout, côté où il est écarté si sa jambe
## est juste au-dessus du corps.
static func _hors_des_couches(jambes: Array, decal: Vector3, corps: Array, racine: Vector3) -> Vector3:
	var pire := 0.0
	var vers := Vector3.ZERO
	for volumes: Array in corps:
		for s1: Array in jambes:
			for s2: Array in volumes:
				var r := Geometry3D.get_closest_points_between_segments(s1[0] + decal, s1[1] + decal, s2[0], s2[1])
				var p := float(s1[2]) + float(s2[2]) + JEU - (r[0] as Vector3).distance_to(r[1])
				if p <= pire:
					continue
				var d: Vector3 = r[0] - r[1]
				var longueur := d.length()
				d.y = 0.0
				if d.length() >= 0.02 and longueur > 0.001:
					p *= minf(longueur / d.length(), 3.0)
				if d.length() < 0.02:
					d = _de_cote(racine + decal - (r[1] as Vector3), (s2[1] as Vector3) - (s2[0] as Vector3))
				if d.length() < 0.001:
					d = Vector3.RIGHT
				pire = p
				vers = d.normalized() * p
	return vers


## Jambe en travers d'un membre couché (axe `axe`) : sortie horizontale de côté, perpendiculaire à ce membre,
## du côté de `repli` (pieds du joueur debout ou racine, depuis le point de contact). 26/11/2026 (sonde du
## ruck) : sortie le long de la cuisse quand les pieds étaient dans son axe, écarts de 0,3 à 0,6 m et tibia
## encore 9 à 18 cm dedans. Séparation et dégagement (sauf porteur du ballon, voir `_poussee`).
static func _de_cote(repli: Vector3, axe: Vector3) -> Vector3:
	var d := Vector3(repli.x, 0.0, repli.z)
	var a := Vector3(axe.x, 0.0, axe.z)
	if a.length() < 0.001:
		return d
	a = a.normalized()
	var cote := Vector3(-a.z, 0.0, a.x)
	d -= a * d.dot(a)
	if d.length() < 0.02:
		return cote if cote.dot(repli) >= 0.0 else -cote
	return d


## Plus forte poussée horizontale (monde) qui sort une jambe de `rig` des corps couchés `corps`.
## `de_cote` : jambe en travers d'un membre couché sortie de côté (`_de_cote`) ; faux pour le porteur du ballon
## (il sautait de côté en une image avec lui : ballon à 30 m/s dans godot-match-choregraphie).
static func _poussee(rig: Skeleton3D, corps: Array, de_cote: bool = false) -> Vector3:
	var jambes := _volumes(rig, JAMBES_DEBOUT)
	var pire := 0.0
	var vers := Vector3.ZERO
	for autre: Skeleton3D in corps:
		var volumes := _volumes(autre, CORPS_COUCHE)
		for s1: Array in jambes:
			for s2: Array in volumes:
				var r := Geometry3D.get_closest_points_between_segments(s1[0], s1[1], s2[0], s2[1])
				var p := float(s1[2]) + float(s2[2]) + JEU - (r[0] as Vector3).distance_to(r[1])
				if p <= pire:
					continue
				var d: Vector3 = r[0] - r[1]
				var longueur := d.length()
				d.y = 0.0
				# Écart surtout vertical : l'écart horizontal doit être plus grand pour sortir du volume.
				if d.length() >= 0.02 and longueur > 0.001:
					p *= minf(longueur / d.length(), 3.0)
				if d.length() < 0.02:
					# Jambe au-dessus du corps : écartée du côté où se tient le joueur.
					d = rig.global_position - (r[1] as Vector3)
					d.y = 0.0
				if d.length() < 0.02:
					d = rig.global_position - autre.global_position
					d.y = 0.0
				if de_cote and (Vector3(r[0].x, 0.0, r[0].z) - Vector3(r[1].x, 0.0, r[1].z)).length() < 0.02:
					d = _de_cote(d, (s2[1] as Vector3) - (s2[0] as Vector3))
				if d.length() < 0.001:
					d = Vector3.RIGHT
				pire = p
				vers = d.normalized() * p
	return vers


static func _volumes(rig: Skeleton3D, liste: Array) -> Array:
	var g := rig.global_transform
	var sortie: Array = []
	for v: Array in liste:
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
		sortie.append([a.origin, b, float(v[2])])
	return sortie


## Hauteur (m) du point le plus bas de tout le corps (haut de la tête compris).
func _plus_bas_tout(rig: Skeleton3D) -> float:
	var g := rig.global_transform
	var bas := INF
	for i in rig.get_bone_count():
		var nom := rig.get_bone_name(i)
		if nom in EXCLUS:
			continue
		var pose := g * rig.get_bone_global_pose(i)
		bas = minf(bas, pose.origin.y)
		if nom == "Head":
			bas = minf(bas, (pose.origin + pose.basis.y.normalized() * TETE).y)
	return bas


## Point le plus bas d'une chaîne : {"point": Vector3, "bout": bool} (vide si aucun os trouvé).
func _plus_bas(rig: Skeleton3D, noms: Array) -> Dictionary:
	var bas := {}
	for nom: String in noms:
		var i := rig.find_bone(nom)
		if i < 0:
			continue
		var t := _monde(rig, i)
		var points: Array = [t.origin]
		var bout := nom.begins_with("Fingers") or nom.begins_with("Thumb")
		if nom == "Head":
			points = [t.origin + t.basis.y.normalized() * TETE]
			bout = true
		for p: Vector3 in points:
			var marge := MARGE_BOUT if bout else MARGE_ARTICULATION
			if bas.is_empty() or p.y - marge < float(bas.point.y) - (MARGE_BOUT if bas.bout else MARGE_ARTICULATION):
				bas = {"point": p, "bout": bout}
	return bas


## Tourne le premier pivot au-dessus du sol pour amener `point` à la hauteur `marge`.
func _relever(rig: Skeleton3D, pivots: Array, point: Vector3, marge: float, o: Dictionary) -> bool:
	for nom: String in pivots:
		var i := rig.find_bone(nom)
		if i < 0:
			continue
		var pivot := _monde(rig, i).origin
		var v := point - pivot
		var longueur := v.length()
		if longueur < 0.01 or pivot.y < marge + 0.01 or marge - pivot.y > longueur * 0.98:
			continue
		var axe := v.cross(Vector3.UP)
		if axe.length() < 0.0001:
			continue
		var angle := asin(clampf((marge - pivot.y) / longueur, -1.0, 1.0)) - asin(clampf(v.y / longueur, -1.0, 1.0))
		if angle <= 0.0:
			return false
		var monde := Quaternion(axe.normalized(), angle)
		var r := rig.global_basis.orthonormalized().get_rotation_quaternion()
		var actuel := rig.get_bone_global_pose(i).basis.get_rotation_quaternion()
		var voulu := r.inverse() * monde * r * actuel
		var parent := rig.get_bone_parent(i)
		var parent_rot := rig.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		if not o.rotations.has(i):
			o.rotations[i] = rig.get_bone_pose_rotation(i)
		rig.set_bone_pose_rotation(i, (parent_rot.inverse() * voulu).normalized())
		return true
	return false


## Milieu des deux paumes (monde) : le ballon tenu suit ses mains quand le plancher les relève.
static func mains(rig: Skeleton3D) -> Vector3:
	var g := rig.global_transform
	return (g * rig.get_bone_global_pose(rig.find_bone("Palm.L")).origin + g * rig.get_bone_global_pose(rig.find_bone("Palm.R")).origin) * 0.5


static func _monde(rig: Skeleton3D, i: int) -> Transform3D:
	return rig.global_transform * rig.get_bone_global_pose(i)
