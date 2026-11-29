extends RefCounted
## Lecture des pistes du chorégraphe de temps forts (CD_MATCH_CHOREGRAPHE=1).
##
## Le moteur Node (native/engine/match-choregraphe.cjs) envoie avec le temps fort des
## pistes continues : position, cap, vitesse et état d'animation de chaque joueur,
## position et porteur du ballon, au pas de 0,2 s. Cette classe les suit dans la vue 3D
## (interpolation de Catmull-Rom entre deux échantillons). Elle ne décide rien : ni
## trajectoire, ni résultat. Les déplacements gardent les animations par palier de
## vitesse de la vue ; les états (plaquage, chute, relevé, aplati, joie) jouent les
## gestes de la bibliothèque adaptée quand CD_MATCH_ANIMATIONS est défini, sinon une
## pose procédurale simple (buste incliné, joueur au sol, mêlée liée, sauteur levé en touche,
## avants liés d'un ballon porté, botteur qui pose le ballon d'une pénalité).
## Les pistes peuvent couvrir tout le temps fort (remise en jeu formée, temps de jeu, jeu au
## pied) : `coupe` vrai, la première image est posée d'emblée (coupe de réalisation), sans raccord.
##
## Sans pistes valides, `charger` rend faux et la vue garde son interpolation habituelle.
## Conception : docs/match-choregraphe-20261112.md.

const VERSION := 2
## Les premières images rejoignent les pistes depuis la place réelle de chaque joueur
## (la scène précédente a pu être mise en scène autrement) : fondu de position.
const RACCORD := 0.6
## Pose procédurale (sans bibliothèque) : inclinaison du buste et abaissement.
const POSES := {
	"plaquage": [1.15, 0.05], "plaquage_rate": [1.25, 0.08], "plaque": [1.0, 0.0], "au_sol": [1.45, 0.12],
	"aplati": [1.35, 0.1], "ruck": [0.55, -0.12], "ramassage": [0.7, -0.1], "se_relever": [0.6, 0.0],
	"melee": [1.1, -0.3], "soutien_saut": [0.3, -0.08], "saut": [0.0, 1.0],
	# Ballon porté : liés debout, buste penché vers l'avant ; botteur accroupi qui pose le ballon.
	"maul": [0.7, -0.15], "placement": [0.85, -0.35],
	# Liaison entre deux temps forts (match_liaison.gd) : piliers en flexion avant la liaison,
	# joueur qui renoue un strap, joueur essoufflé mains sur les genoux.
	"flexion": [0.62, -0.24], "strap": [1.0, -0.5], "souffle": [0.55, -0.06],
	# Quatrième tranche : demi qui tape la pénalité, joueur qui laisse échapper le ballon, gratteur
	# penché au-dessus du ballon, soutiens qui le nettoient (épaule en avant, très bas).
	"tape": [0.45, -0.05], "en_avant": [0.3, 0.0], "grattage": [1.05, -0.38], "nettoyage": [1.25, -0.28],
}
## Bras posés par l'état (liaison) : mains sur les hanches, bras tendu qui indique, main
## qui accompagne la parole, avants liés. Cibles des mains dans le repère du joueur
## (x : gauche, y : haut, z : avant) ; l'autre bras suit l'animation.
const BRAS := {
	"mains_hanches": {"L": Vector3(0.21, 1.0, -0.02), "R": Vector3(-0.21, 1.0, -0.02), "coude": Vector3(1.0, 0.0, -0.6)},
	"montre": {"R": Vector3(-0.2, 1.95, 0.62), "coude": Vector3(-0.6, -1.0, 0.0)},
	"explique": {"R": Vector3(-0.12, 1.3, 0.42), "coude": Vector3(-0.8, -0.8, 0.0)},
	"flexion": {"L": Vector3(0.3, 1.0, 0.5), "R": Vector3(-0.3, 1.0, 0.5), "coude": Vector3(0.9, -0.6, 0.0)},
}
const Presentation = preload("res://match_presentation.gd")
const Athlete = preload("res://match_athlete.gd")
const JoueurV5 = preload("res://match_joueur_v5.gd")
## Arbitre (quatrième tranche) : tenue sombre à liseré vif, distincte des deux équipes.
const ARBITRE_TENUE := {"shirt": Color("1d2b24"), "detail": Color("d8e04a"), "shorts": Color("121212")}
const CARTONS := {"yellow": Color("f2c230"), "red20": Color("d23a2f"), "red": Color("d23a2f")}
## Sauteur de touche : levé et redescendu vite (les leveurs le portent), le reste à vitesse bornée.
const LEVEE := 3.0
const SOL := ["plaquage", "plaquage_rate", "plaque", "au_sol", "aplati"]
## États dont la fin du geste est tenue tant qu'ils durent (au sol, lié).
const TENUS := ["au_sol", "melee", "ruck", "maul"]
## Plaquage : l'impact au sol du plaqueur et celui du porteur tombent ensemble, 0,45 s après le
## contact (le plongeon du plaqueur part un peu avant, il va chercher la taille).
const PLONGEON_IMPACT := 0.55
const CHUTE_IMPACT := 0.45

var view: Node3D
var actif := false
var fige := false
## Facteur de lecture (la régie peut accélérer les temps forts pour les tests).
var vitesse := 1.0
var temps := 0.0
var duree := 0.0
var pas := 0.2
var marqueur := ""
var aplati_a := -1.0
var _pistes: Dictionary = {}
var _ballon: Dictionary = {}
var _porteurs: Array = []
## Passes des pistes : [{t (lâcher), de, vers}], pour armer la passe avant le lâcher.
var _passes: Array = []
## Plaquages réussis des pistes : [{t, plaqueur, porteur, cote, releve}] (présentation du contact).
var _plaquages: Array = []
## Décalage affiché du plaqueur par rapport à sa piste, et instant de sa dernière mise à jour.
var _decalages: Dictionary = {}
## Plaquage (12 novembre 2026, retours de Léo) : le plaqueur rejoint la taille du porteur, à son
## côté et un peu en retrait, juste avant le contact, et tombe avec lui dans le sens de sa course,
## au lieu de le traverser sur sa propre trajectoire.
const PLAQUAGE_APPROCHE := 0.8
## Le rapprochement est borné en allure (m/s) : jamais de glissade visible ; au sol, l'écart
## restant avec la taille du porteur se résorbe à PLAQUAGE_RESORPTION m/s.
const PLAQUAGE_RAPPROCHE := 3.0
const PLAQUAGE_RESORPTION := 2.0
## Au contact, l'écart restant est repris dans le plongeon : en PLAQUAGE_RESORPTION_DUREE s au plus
## (16 novembre 2026 : l'approche bornée laissait jusqu'à 1 m d'écart, plaqueur à plus d'1 m du porteur).
const PLAQUAGE_RESORPTION_DUREE := 0.3
const PLAQUAGE_ECART := 0.42
const PLAQUAGE_RETRAIT := 0.3
var _raccord: Dictionary = {}
var _etat_vu: Dictionary = {}
var _chute: Dictionary = {}
var _modeles: Dictionary = {}
## Pose procédurale affichée par joueur (inclinaison, abaissement, instant) : elle change en douceur.
var _poses: Dictionary = {}
## Poids des bras posés par joueur : [état, poids] (entrée et sortie en douceur).
var _bras: Dictionary = {}
var _ballon_depart := Vector3.ZERO
## Raccord du ballon entre deux sources (mains d'un porteur, trajectoire des pistes).
var source_ballon := ""
var source_depuis := 0.0
var source_de := Vector3.ZERO
var coupe_ballon := false
## Arbitre des pistes : nœud créé à la première piste qui en porte un, caché hors des pistes.
var _arbitre: Dictionary = {}
var _piste_arbitre: Dictionary = {}
var _cartons_vus: Array = []


func _init(owner: Node3D) -> void:
	view = owner


## Valide et charge les pistes ; rend faux (et ne change rien) si elles sont inutilisables.
func charger(donnees: Dictionary) -> bool:
	arreter()
	if int(donnees.get("version", 0)) != VERSION or not donnees.get("joueurs") is Array or not donnees.get("ballon") is Dictionary:
		return false
	var coupe := bool(donnees.get("coupe", false))
	var p := float(donnees.get("pas", 0.0))
	var d := float(donnees.get("duree", 0.0))
	if p <= 0.0 or d <= 0.0:
		return false
	var n := int(round(d / p)) + 1
	var pistes: Dictionary = {}
	for joueur: Variant in donnees.joueurs:
		if not joueur is Dictionary:
			return false
		var id := str(joueur.get("id", ""))
		var piste := {}
		for cle in ["x", "y", "v", "cap"]:
			var valeurs: Variant = joueur.get(cle)
			if not valeurs is Array or valeurs.size() != n:
				return false
			piste[cle] = PackedFloat32Array(valeurs)
		piste["etats"] = joueur.get("etats", []) if joueur.get("etats") is Array else []
		piste["side"] = int(joueur.get("side", 0))
		pistes[id] = piste
	var b: Dictionary = donnees.ballon
	for cle in ["x", "y", "h"]:
		if not b.get(cle) is Array or b[cle].size() != n:
			return false
	pistes.make_read_only()
	_pistes = pistes
	_ballon = {"x": PackedFloat32Array(b.x), "y": PackedFloat32Array(b.y), "h": PackedFloat32Array(b.h)}
	_porteurs = b.get("porteurs", []) if b.get("porteurs") is Array else []
	pas = p
	duree = d
	temps = 0.0
	fige = false
	marqueur = str(donnees.get("marqueur", ""))
	aplati_a = -1.0
	_passes = []
	_plaquages = []
	_cartons_vus = []
	_decalages = {}
	for e: Variant in donnees.get("evenements", []):
		if e is Dictionary and str(e.get("type", "")) == "aplati":
			aplati_a = float(e.get("t", -1.0))
		if e is Dictionary and str(e.get("type", "")) == "passe":
			_passes.append({"t": float(e.get("t", 0.0)), "de": str(e.get("de", "")), "vers": str(e.get("vers", ""))})
		if e is Dictionary and str(e.get("type", "")) == "plaquage" and pistes.has(str(e.get("plaqueur", ""))) and pistes.has(str(e.get("porteur", ""))):
			_plaquages.append({"t": float(e.get("t", 0.0)), "plaqueur": str(e.get("plaqueur", "")), "porteur": str(e.get("porteur", ""))})
		if e is Dictionary and str(e.get("type", "")) == "carton":
			_cartons_vus.append([float(e.get("t", 0.0)), str(e.get("couleur", "yellow"))])
	for k: Dictionary in _plaquages:
		var porteur_ := _point(k.porteur, k.t)
		var cap := _angle(_pistes[k.porteur].cap, k.t)
		var avant := Vector3(cos(cap), 0.0, sin(cap))
		k["cap"] = cap
		k["cote"] = 1.0 if (_point(k.plaqueur, k.t) - porteur_).dot(Vector3(-avant.z, 0.0, avant.x)) >= 0.0 else -1.0
		k["releve"] = k.t + 3.0
		for paire: Variant in _pistes[k.plaqueur].etats:
			if paire is Array and paire.size() >= 2 and float(paire[0]) > k.t + 0.05 and str(paire[1]) not in SOL:
				k.releve = float(paire[0])
				break
	# Arbitre : piste facultative (pistes d'avant la quatrième tranche : pas d'arbitre).
	_piste_arbitre = {}
	var a: Variant = donnees.get("arbitre")
	if a is Dictionary and a.get("x") is Array and a.x.size() == n and a.get("y") is Array and a.y.size() == n and a.get("cap") is Array and a.cap.size() == n:
		_piste_arbitre = {"x": PackedFloat32Array(a.x), "y": PackedFloat32Array(a.y), "cap": PackedFloat32Array(a.cap),
			"etats": a.get("etats", []) if a.get("etats") is Array else []}
	# Écart entre la place réelle de chaque joueur et le début de sa piste (aucun sur une coupe).
	for id: String in _pistes:
		if view._actors.has(id) and not coupe:
			var depart := _point(id, 0.0)
			var actor: Node3D = view._actors[id].node
			_raccord[id] = Vector3(actor.position.x - depart.x, 0.0, actor.position.z - depart.z)
	_ballon_depart = view._ball.global_position if view._ball.visible and not coupe else Vector3.ZERO
	source_ballon = ""
	source_depuis = 0.0
	source_de = _ballon_depart
	# Coupe : le ballon est posé d'emblée à sa place des pistes (pas de raccord depuis l'image d'avant).
	coupe_ballon = coupe
	actif = true
	return true


func arreter() -> void:
	if actif:
		for id: String in _modeles:
			if view._actors.has(id):
				(view._actors[id].model as Node3D).transform = _modeles[id]
	actif = false
	_pistes = {}
	_raccord.clear()
	_etat_vu.clear()
	_chute.clear()
	_modeles.clear()
	_poses.clear()
	_bras.clear()
	_cartons_vus.clear()
	_piste_arbitre = {}
	if not _arbitre.is_empty() and is_instance_valid(_arbitre.node):
		(_arbitre.node as Node3D).visible = false


func stages(id: String) -> bool:
	return actif and _pistes.has(id)


func finie() -> bool:
	return actif and temps >= duree


func avancer(delta: float) -> void:
	if actif and not fige:
		temps = minf(duree, temps + delta * vitesse)


## Valeur d'une piste à l'instant `t` (Catmull-Rom entre les échantillons voisins).
func _valeur(valeurs: PackedFloat32Array, t: float) -> float:
	var n := valeurs.size()
	var u := clampf(t / pas, 0.0, float(n - 1))
	var i := mini(int(floor(u)), n - 2)
	var f := u - float(i)
	var p0 := valeurs[maxi(i - 1, 0)]
	var p1 := valeurs[i]
	var p2 := valeurs[i + 1]
	var p3 := valeurs[mini(i + 2, n - 1)]
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f * f + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f * f * f)


func _angle(valeurs: PackedFloat32Array, t: float) -> float:
	var n := valeurs.size()
	var u := clampf(t / pas, 0.0, float(n - 1))
	var i := mini(int(floor(u)), n - 2)
	return lerp_angle(valeurs[i], valeurs[i + 1], u - float(i))


## Position au sol (repère de la vue : x - 50, z = y - 35).
func _point(id: String, t: float) -> Vector3:
	var piste: Dictionary = _pistes[id]
	return Vector3(_valeur(piste.x, t) - 50.0, 0.0, _valeur(piste.y, t) - 35.0)


func etat(id: String, t: float = -1.0) -> String:
	var instant := temps if t < 0.0 else t
	var courant := "course"
	for paire: Variant in _pistes[id].etats:
		if paire is Array and paire.size() >= 2 and float(paire[0]) <= instant + 0.0001:
			courant = str(paire[1])
	return courant


func porteur(t: float = -1.0) -> String:
	var instant := temps if t < 0.0 else t
	var courant := ""
	for paire: Variant in _porteurs:
		if paire is Array and paire.size() >= 2 and float(paire[0]) <= instant + 0.0001:
			courant = "" if paire[1] == null else str(paire[1])
	return courant


## Passe de `id` dont le lâcher tombe entre `avant` secondes avant maintenant et `apres` après.
func passe_de(id: String, avant: float = 0.0, apres: float = 0.45) -> Dictionary:
	for p: Dictionary in _passes:
		if p.de == id and float(p.t) >= temps - avant and float(p.t) <= temps + apres:
			return p
	return {}


## Instant où `id` reçoit le ballon dans les `horizon` prochaines secondes (négatif sinon).
func reception_de(id: String, horizon: float = 0.5) -> float:
	var avant := porteur()
	for paire: Variant in _porteurs:
		if paire is Array and paire.size() >= 2 and float(paire[0]) > temps + 0.0001 and float(paire[0]) <= temps + horizon:
			if paire[1] != null and str(paire[1]) == id and avant != id:
				return float(paire[0])
	return -1.0


## Position du ballon d'après sa piste (hauteur comprise).
func ballon_piste(t: float = -1.0) -> Vector3:
	var instant := temps if t < 0.0 else t
	var p := Vector3(_valeur(_ballon.x, instant) - 50.0, maxf(0.1, _valeur(_ballon.h, instant)), _valeur(_ballon.y, instant) - 35.0)
	# Raccord : le ballon part d'où il était à l'écran.
	if _ballon_depart != Vector3.ZERO and instant < RACCORD:
		p = _ballon_depart.lerp(p, smoothstep(0.0, RACCORD, instant))
	return p


## Point de chute (au sol) du ballon en vol : là où il retombe ou est reçu dans les `horizon`
## prochaines secondes. null si un joueur le porte ou s'il ne retombe pas dans ce délai.
func chute_ballon(horizon: float = 5.0) -> Variant:
	if not actif or _ballon.is_empty() or not porteur().is_empty():
		return null
	var t := temps
	var fin := minf(duree, temps + horizon)
	while t < fin:
		t = minf(fin, t + pas * 0.5)
		if not porteur(t).is_empty() or _valeur(_ballon.h, t) < 0.4:
			var p := ballon_piste(t)
			return Vector3(p.x, 0.0, p.z)
	return null


## Place et cap d'un joueur suivi ; appelé par la vue à la place de sa trajectoire.
func place(id: String, actor: Node3D) -> void:
	var p := _point(id, temps)
	if _raccord.has(id):
		p += (_raccord[id] as Vector3) * (1.0 - smoothstep(0.0, RACCORD, temps))
	var cap := _angle(_pistes[id].cap, temps)
	# Plaqueur : il rejoint la taille du porteur (allure de rapprochement bornée), tombe avec lui
	# dans le sens de sa course (attaché au porteur, l'écart restant se résorbe), puis rejoint sa piste.
	var voulu := Vector3.ZERO
	var attache := false
	var cible := Vector3.ZERO
	for k: Dictionary in _plaquages:
		if k.plaqueur != id or temps < float(k.t) - PLAQUAGE_APPROCHE or temps > float(k.releve) + 1.5:
			continue
		var avant := Vector3(cos(float(k.cap)), 0.0, sin(float(k.cap)))
		cible = _point(k.porteur, temps) + Vector3(-avant.z, 0.0, avant.x) * float(k.cote) * PLAQUAGE_ECART - avant * PLAQUAGE_RETRAIT
		if _raccord.has(k.porteur):
			cible += (_raccord[k.porteur] as Vector3) * (1.0 - smoothstep(0.0, RACCORD, temps))
		if temps < float(k.t):
			voulu = (cible - p) * smoothstep(float(k.t) - PLAQUAGE_APPROCHE, float(k.t), temps)
		elif temps <= float(k.releve):
			attache = true
		if temps <= float(k.releve) + 0.3:
			cap = lerp_angle(cap, float(k.cap), smoothstep(float(k.t) - PLAQUAGE_APPROCHE, float(k.t), temps))
	var vu: Array = _decalages.get(id, [Vector3.ZERO, temps, null])
	var dt := clampf(temps - float(vu[1]), 0.0, 0.1)
	if attache:
		# Résidu entre la place affichée au contact et la taille du porteur : il se résorbe.
		var residu: Vector3 = vu[2] if vu[2] is Vector3 else (p + (vu[0] as Vector3)) - cible
		var allure_residu: float = vu[3] if vu.size() > 3 else maxf(PLAQUAGE_RESORPTION, residu.length() / PLAQUAGE_RESORPTION_DUREE)
		residu = residu.move_toward(Vector3.ZERO, allure_residu * dt)
		_decalages[id] = [cible + residu - p, temps, residu, allure_residu]
		p = cible + residu
	elif _decalages.has(id) or voulu != Vector3.ZERO:
		var decalage := (vu[0] as Vector3).move_toward(voulu, PLAQUAGE_RAPPROCHE * dt)
		_decalages[id] = [decalage, temps, null]
		p += decalage
		if decalage == Vector3.ZERO and voulu == Vector3.ZERO:
			_decalages.erase(id)
	actor.position = p
	# Cap du moteur (angle sur le terrain, depuis l'axe des x) vers le lacet de la vue.
	actor.rotation.y = atan2(cos(cap), sin(cap))
	_gestes_de_l_etat(id)


## Geste adapté au changement d'état (bibliothèque CD_MATCH_ANIMATIONS) ; sans lui, la
## pose procédurale de `pose` s'applique.
func _gestes_de_l_etat(id: String) -> void:
	var nom := etat(id)
	var avant := str(_etat_vu.get(id, "course"))
	if nom == avant:
		# Au sol, ou lié (mêlée, ruck, ballon porté) : la fin du clip est tenue tant que la piste le dit.
		if nom in TENUS and _chute.has(id) and view.has_method("geste_adapte") and not view.geste_adapte(id):
			var clip := str(_chute[id])
			var fin: float = view._animations_adaptees.duree(clip) if view._animations_adaptees != null else 0.0
			if fin > 0.0:
				view.jouer_geste(id, clip, maxf(0.0, fin - 0.12), fin)
		return
	_etat_vu[id] = nom
	if nom == "plaque" and view.get("_chute_physique") != null:
		_declencher_chute(id)
	if not view.has_method("jouer_geste"):
		return
	match nom:
		"plaquage", "plaquage_rate":
			# Plaqueur : plongeon bras tendus vers la taille du porteur, puis à plat ventre
			# (12 novembre 2026) ; sinon l'ancien geste.
			if view.jouer_geste(id, "plongeon_avant", maxf(0.0, view.instant_geste("plongeon_avant") - PLONGEON_IMPACT), view.instant_geste("plongeon_avant"),
					false, [["plaque_avant", view.instant_geste("plaque_avant") + 0.1, -1.0]]):
				_chute[id] = "plaque_avant"
			elif view.jouer_geste(id, "plaquage", maxf(0.0, view.instant_geste("plaquage") - 0.3)):
				_chute[id] = "plaquage"
		"plaque":
			# Porteur plaqué : il tombe vers l'avant, dans le sens de sa course, avec le plaqueur.
			if view.jouer_geste(id, "plaque_avant", maxf(0.0, view.instant_geste("plaque_avant") - CHUTE_IMPACT)):
				_chute[id] = "plaque_avant"
			else:
				var clip := "plaque_jambes" if id.hash() % 2 == 1 else "plaque_cote"
				if view.jouer_geste(id, clip, maxf(0.0, view.instant_geste(clip) - 0.35)):
					_chute[id] = clip
		"aplati":
			# Aplati : plongeon vers l'avant, ballon posé au sol, puis à plat ventre.
			if view.jouer_geste(id, "plongeon_avant", maxf(0.0, view.instant_geste("plongeon_avant") - 0.6), view.instant_geste("plongeon_avant"),
					false, [["plaque_avant", view.instant_geste("plaque_avant") + 0.1, -1.0]]):
				_chute[id] = "plaque_avant"
			elif view.jouer_geste(id, "plaque_jambes", maxf(0.0, view.instant_geste("plaque_jambes") - 0.35)):
				_chute[id] = "plaque_jambes"
		"se_relever":
			var ventre := str(_chute.get(id, "")) == "plaque_avant"
			_chute.erase(id)
			if not (ventre and view.jouer_geste(id, "se_relever_ventre", view.instant_geste("se_relever_ventre") - 1.5)):
				view.jouer_geste(id, "se_relever", 0.2)
		"melee", "ruck", "maul":
			# Liaison : mise en poussée, buste penché et bras tendus, tenue tant que la piste le dit.
			if view.jouer_geste(id, "poussee", maxf(0.0, view.instant_geste("poussee") - 1.2), view.instant_geste("poussee")):
				_chute[id] = "poussee"
		"reception":
			view.jouer_geste(id, "reception", maxf(0.0, view.instant_geste("reception") - 0.3), view.instant_geste("reception") + 0.25)
		"saut":
			view.jouer_geste(id, "reception_haute", maxf(0.0, view.instant_geste("reception_haute") - 0.8), view.instant_geste("reception_haute") + 0.4)
		"lancer":
			view.jouer_geste(id, "lancer", maxf(0.0, view.instant_geste("lancer") - 0.6), view.instant_geste("lancer") + 0.3)
		"jeu_au_pied":
			view.jouer_geste(id, "coup_de_pied", maxf(0.0, view.instant_geste("coup_de_pied") - 0.45), view.instant_geste("coup_de_pied") + 0.35)
		"tape":
			# Pénalité jouée vite : petit coup de pied du bout du pied, le ballon reste dans les mains.
			view.jouer_geste(id, "coup_de_pied", maxf(0.0, view.instant_geste("coup_de_pied") - 0.25), view.instant_geste("coup_de_pied") + 0.15)
		"en_avant":
			view.jouer_geste(id, "reception", maxf(0.0, view.instant_geste("reception") - 0.1), view.instant_geste("reception") + 0.35)
		"joie":
			view.jouer_geste(id, "joie_poing" if id == marqueur else "joie", 0.35, 2.4)
		"deception":
			view.jouer_geste(id, "deception", 0.3, 2.6)
		"course":
			if _chute.has(id) and str(_chute[id]) == "poussee":
				view.arreter_geste(id)
			_chute.erase(id)


## Chute physique (match_chute_physique.gd) : le porteur plaqué des pistes part dans le sens de
## sa course, à l'opposé du plaqueur (présentation seule, racine sur sa piste).
func _declencher_chute(id: String) -> void:
	for k: Dictionary in _plaquages:
		if k.porteur == id and absf(float(k.t) - temps) < 0.6:
			var avant := Vector3(cos(float(k.cap)), 0.0, sin(float(k.cap)))
			var oppose := -Vector3(-avant.z, 0.0, avant.x) * float(k.cote)
			view._chute_physique.declencher(id, avant + oppose * 0.5, str(k.plaqueur))
			return


## Pose procédurale des états sans geste adapté ; appelée après l'animation source.
func pose() -> void:
	if not actif:
		return
	_suivre_arbitre()
	for id: String in _pistes:
		if not view._actors.has(id):
			continue
		var entry: Dictionary = view._actors[id]
		var modele: Node3D = entry.model
		if not _modeles.has(id):
			_modeles[id] = modele.transform
		modele.transform = _modeles[id]
		var nom := etat(id)
		var voulu: Array = [0.0, 0.0]
		if POSES.has(nom) and not (view.has_method("geste_adapte") and view.geste_adapte(id)):
			voulu = POSES[nom]
			if nom == "se_relever":
				voulu = [0.0, 0.0]
		# Le sauteur est levé même quand un geste de prise joue ses bras.
		if nom == "saut":
			voulu = [0.0, POSES.saut[1]]
		# La pose rejoint la pose voulue à vitesse bornée : ni bascule ni redressement d'un coup.
		var vu: Array = _poses.get(id, [0.0, 0.0, temps])
		var dt := clampf(temps - float(vu[2]), 0.0, 0.1)
		var pitch := move_toward(float(vu[0]), float(voulu[0]), 5.0 * dt)
		var lift := move_toward(float(vu[1]), float(voulu[1]), (LEVEE if nom == "saut" or float(vu[1]) > 0.2 else 0.6) * dt)
		if nom == "se_relever":
			pitch = move_toward(float(vu[0]), 0.0, 1.6 * dt)
		_poses[id] = [pitch, lift, temps]
		modele.rotation.x = pitch
		modele.position.y += lift
		_poser_bras(id, entry, nom, dt)


## Bras d'un état de liaison (mains sur les hanches, bras qui indique) : entrée et sortie en
## 0,3 s, jamais pendant un geste adapté ni quand le joueur tient le ballon.
func _poser_bras(id: String, entry: Dictionary, nom: String, dt: float) -> void:
	var vu: Array = _bras.get(id, ["", 0.0])
	var voulu := nom if BRAS.has(nom) and not entry.get("holding", false) and not (view.has_method("geste_adapte") and view.geste_adapte(id)) else ""
	var bras := str(vu[0])
	var poids := float(vu[1])
	if voulu == bras or poids <= 0.0:
		bras = voulu if not voulu.is_empty() else bras
		poids = move_toward(poids, 1.0 if not voulu.is_empty() else 0.0, dt / 0.3)
	else:
		poids = move_toward(poids, 0.0, dt / 0.3)
	_bras[id] = [bras, poids]
	if bras.is_empty() or poids <= 0.0 or not entry.get("rig") is Skeleton3D:
		return
	var actor: Node3D = entry.node
	var repere: Basis = actor.global_basis
	var cibles: Dictionary = BRAS[bras]
	var w := smoothstep(0.0, 1.0, poids)
	for cote in ["L", "R"]:
		if cibles.has(cote):
			var coude: Vector3 = cibles.coude
			if cote == "L": coude.x = absf(coude.x)
			else: coude.x = -absf(coude.x)
			Presentation._solve_arm(entry.rig, cote, actor.global_position + repere * (cibles[cote] as Vector3), actor.global_position + repere * coude, w)


## Arbitre des pistes : position, cap, allure (paliers de la vue) et carton levé.
func _suivre_arbitre() -> void:
	if not _arbitre.is_empty() and not is_instance_valid(_arbitre.node):
		_arbitre = {}
	if _piste_arbitre.is_empty():
		if not _arbitre.is_empty():
			(_arbitre.node as Node3D).visible = false
		return
	if _arbitre.is_empty() and not _creer_arbitre():
		return
	var node: Node3D = _arbitre.node
	node.visible = true
	var avant := node.position
	node.position = Vector3(_valeur(_piste_arbitre.x, temps) - 50.0, 0.0, _valeur(_piste_arbitre.y, temps) - 35.0)
	var cap := _angle(_piste_arbitre.cap, temps)
	node.rotation.y = atan2(cos(cap), sin(cap))
	var dt := clampf(temps - float(_arbitre.temps), 0.0, 0.1)
	_arbitre.temps = temps
	var animation: AnimationPlayer = _arbitre.animation
	if animation and dt > 0.0:
		var vitesse_vue := (node.position - avant).length() / dt
		var clip: StringName = _arbitre.idle
		var foulee := 1.6
		if _arbitre.adapte:
			_arbitre.pace = view._animations_adaptees.palier(vitesse_vue, _arbitre.pace) if vitesse_vue > 0.2 else -1
			if int(_arbitre.pace) >= 0:
				clip = view._animations_adaptees.clip(int(_arbitre.pace))
				foulee = view._animations_adaptees.allure(int(_arbitre.pace))
		elif vitesse_vue > 0.2:
			clip = _arbitre.run if vitesse_vue > 3.0 else _arbitre.walk
			foulee = 4.0 if vitesse_vue > 3.0 else 1.6
		if not clip.is_empty() and animation.current_animation != clip:
			animation.play(clip, 0.2)
		animation.advance((node.position - avant).length() / foulee if vitesse_vue > 0.2 else dt)
	# Carton levé au-dessus de la tête pendant l'état « carton » de la piste.
	var etat_a := "course"
	for paire: Variant in _piste_arbitre.etats:
		if paire is Array and paire.size() >= 2 and float(paire[0]) <= temps + 0.0001:
			etat_a = str(paire[1])
	var carton: MeshInstance3D = _arbitre.carton
	carton.visible = etat_a == "carton"
	if carton.visible:
		var couleur := "yellow"
		for c: Array in _cartons_vus:
			if float(c[0]) <= temps + 0.0001:
				couleur = str(c[1])
		(carton.material_override as StandardMaterial3D).albedo_color = CARTONS.get(couleur, CARTONS.yellow)


func _creer_arbitre() -> bool:
	if not ("_athlete_scene" in view) or view._athlete_scene == null or not ("_players" in view) or view._players == null:
		return false
	var node := Node3D.new()
	node.name = "Arbitre"
	view._players.add_child(node)
	var model: Node3D
	var v5: Dictionary = JoueurV5.creer_arbitre(node, ARBITRE_TENUE)
	if not v5.is_empty():
		model = v5.model as Node3D
	else:
		model = view._athlete_scene.instantiate() as Node3D
		node.add_child(model)
		model.set_meta("athlete_id", "arbitre")
		var bounds: AABB = view._model_bounds(model, model)
		if bounds.size.y > 0.001:
			var calibration := 1.86 / bounds.size.y
			model.scale = Vector3.ONE * calibration
			model.position.y = -bounds.position.y * calibration
		Athlete.prepare(model)
		Athlete.dress(model, ARBITRE_TENUE, "arbitre")
	var animation: AnimationPlayer = view._find_animation(model)
	var idle := StringName()
	var run := StringName()
	var walk := StringName()
	var adapte := false
	if animation:
		animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for clip: StringName in animation.get_animation_list():
			if str(clip).ends_with("Man_Idle"):
				idle = clip
				animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			if str(clip).ends_with("Man_Run"):
				run = clip
				animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			if str(clip).ends_with("Man_Walk"):
				walk = clip
				animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if view._animations_adaptees != null and view._animations_adaptees.equiper(animation):
			adapte = true
			idle = view._animations_adaptees.repos()
		if not idle.is_empty():
			animation.play(idle)
	var carton := MeshInstance3D.new()
	carton.name = "Carton"
	var boite := BoxMesh.new()
	boite.size = Vector3(0.09, 0.12, 0.012)
	carton.mesh = boite
	var matiere := StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.albedo_color = CARTONS.yellow
	carton.material_override = matiere
	carton.position = Vector3(0.22, 2.2, 0.12)
	carton.visible = false
	node.add_child(carton)
	_arbitre = {"node": node, "animation": animation, "idle": idle, "run": run, "walk": walk, "adapte": adapte, "pace": -1, "temps": temps, "carton": carton}
	return true


## Pour les tests : position de l'arbitre à l'écran (null sans arbitre) et carton levé.
func arbitre_position() -> Variant:
	return (_arbitre.node as Node3D).position if not _arbitre.is_empty() and (_arbitre.node as Node3D).visible else null


func arbitre_carton_visible() -> bool:
	return not _arbitre.is_empty() and (_arbitre.carton as MeshInstance3D).visible
