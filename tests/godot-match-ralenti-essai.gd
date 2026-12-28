extends SceneTree
## Ralenti de l'essai (19 novembre 2026), sans moteur ni carrière, sans bibliothèque d'animations :
##  1. réglages : ralenti à environ la moitié de la vitesse réelle, au plus REJEU_MAX s ajoutées,
##     seulement pour un temps fort avec un essai, jamais avec les animations réduites ;
##  2. angle du ralenti : caméra relevée (Rejeu.HAUTEUR, au moins 2,5 m, regard rasant) sur le côté du
##     ballon, jamais dans une tribune ni collée à un montant, autre angle que la vue TV ; marqueur
##     contre un poteau avec un défenseur devant, joueur en gros plan au bord de l'image ;
##  3. mention « RALENTI » : discrète, en haut à droite, sous le score et les commandes, transparente
##     à la souris, cachée au départ ;
##  4. vue 3D : un essai couru puis plongé (0-11, 15 m) ; la vue enregistre, l'essai est repéré à
##     l'aplati, la célébration se joue, puis le ralenti rejoue la course et l'aplati à ~0,5 sous la
##     caméra basse, vue suspendue (célébration et arbitre figés) ; à la fin, l'état exact d'avant est
##     remis (poses, ballon, caméra), un seul ralenti par essai ; abrégé, il remet aussi l'état d'avant.
## Coordonnées de test (repère du moteur : x de 0 à 100, y de 0 à 70), jamais un vrai match.

const View = preload("res://match_view.gd")
const Gestes = preload("res://match_gestes.gd")
const Cadrage = preload("res://match_cadrage.gd")
const Arbitre = preload("res://match_arbitre.gd")
const Rejeu = preload("res://match_rejeu.gd")
const Regie = preload("res://ui/contextual/match_temps_forts.gd")
const STEP := 1.0 / 30.0

var failures: Array[String] = []
var checks := 0
var mesures := {}
var fins := 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("FAIL: ", label)


func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 720)
	reglages()
	angle()
	await mention()
	await ralenti_complet()
	await ralenti_abrege()
	await sans_enregistrement()
	print("MATCH_RALENTI_ESSAI ", JSON.stringify(mesures))
	print("MATCH_RALENTI_ESSAI_CHECKS %d failures=%d" % [checks, failures.size()])
	for failure in failures:
		printerr(failure)
	quit(0 if failures.is_empty() else 1)


## 1. Vitesse, durée, déclenchement.
func reglages() -> void:
	check(Rejeu.VITESSE >= 0.4 and Rejeu.VITESSE <= 0.6, "Ralenti à environ la moitié de la vitesse réelle (%.2f)" % Rejeu.VITESSE)
	var ajoute := (Rejeu.AVANT + Rejeu.APRES) / Rejeu.VITESSE
	check(ajoute <= Regie.REJEU_MAX + 0.001 and ajoute >= 2.5, "Ralenti de %.1f s au plus (%.1f s ajoutées)" % [Regie.REJEU_MAX, ajoute])
	check(Rejeu.AVANT >= 1.2 and Rejeu.APRES > 0.0, "Il montre la fin de la course jusqu'à l'aplati (%.1f s avant, %.1f s après)" % [Rejeu.AVANT, Rejeu.APRES])
	var essai := [{"kind": "carry"}, {"kind": "try"}, {"kind": "transformation"}]
	check(Regie.rejeu_voulu(essai, false), "Temps fort avec un essai : la vue enregistre pour le ralenti")
	check(not Regie.rejeu_voulu([{"kind": "carry"}, {"kind": "penalty"}, {"kind": "goal"}], false), "Sans essai : aucun ralenti (pas pour chaque action)")
	check(not Regie.rejeu_voulu(essai, true), "Animations réduites : aucun ralenti")
	check(not Regie.rejeu_voulu([], false), "Temps fort vide : aucun ralenti")


## 2. Caméra du ralenti, pour des essais partout le long des deux lignes.
func angle() -> void:
	var cas := 0
	var hors := 0
	var hauts := 0
	var poteaux := 0
	var loins := 0
	for sens: float in [1.0, -1.0]:
		for z: float in [-34.0, -20.0, -2.8, 0.0, 2.8, 15.0, 27.0, 34.0]:
			for profondeur: float in [-3.0, 0.5, 4.0, 9.0]:
				var ballon := Vector3(sens * (50.0 + profondeur), 0.3, z)
				var cote := Cadrage.cote_rejeu(ballon)
				var plan: Dictionary = Rejeu.plan_ralenti(ballon, cote)
				var camera: Vector3 = plan.camera
				cas += 1
				if absf(camera.x) > Cadrage.REJEU_BORNE.x + 0.001 or absf(camera.z) > Cadrage.REJEU_BORNE.y + 0.001: hors += 1
				if camera.y > 3.5 or camera.y < 2.5: hauts += 1
				for pz: float in [-Cadrage.POTEAUX_Z, Cadrage.POTEAUX_Z]:
					if Vector2(camera.x - sens * 50.0, camera.z - pz).length() < Cadrage.REJEU_POTEAU - 0.001: poteaux += 1
				var ecart := Vector2(camera.x - ballon.x, camera.z - ballon.z).length()
				if ecart < 6.0 or ecart > 16.0: loins += 1
	check(hors == 0, "Caméra du ralenti jamais dans un panneau ni une tribune (%d cas sur %d)" % [hors, cas])
	check(hauts == 0, "Caméra du ralenti relevée au-dessus des épaules et des protections, entre 2,5 et 3,5 m (%d cas hors)" % hauts)
	check(poteaux == 0, "Caméra du ralenti jamais collée à un montant (%d cas)" % poteaux)
	check(loins == 0, "Caméra du ralenti de 6 à 16 m du ballon (%d cas hors)" % loins)
	# Côté de la tribune principale, sauf ballon contre la touche proche.
	check(Cadrage.cote_rejeu(Vector3(50.0, 0.0, 0.0)).y > 0.0 and Cadrage.cote_rejeu(Vector3(50.0, 0.0, 33.0)).y < 0.0, "Côté de la tribune principale, contrechamp près de la touche proche")
	check(Cadrage.cote_rejeu(Vector3(51.0, 0.0, 0.0)).x > 0.0 and Cadrage.cote_rejeu(Vector3(-51.0, 0.0, 0.0)).x < 0.0, "Sens de l'en-but de l'essai")
	# Défenseurs alignés sur la ligne d'en-but entre la caméra par défaut et le marqueur (match filmé
	# du 19/11 : un dos plein écran à l'aplati) : l'angle par défaut est gêné, un autre retrait non.
	var aplati := Vector3(51.0, 0.3, 0.0)
	var ligne := PackedVector3Array()
	for k in 6: ligne.append(Vector3(50.0, 0.0, 2.0 + 1.6 * k))
	var cote_aplati := Cadrage.cote_rejeu(aplati)
	var gene_defaut := Cadrage.gene_rejeu(Cadrage.plan_rejeu(aplati, cote_aplati), ligne)
	var gene_autre := INF
	for retrait: float in Rejeu.RETRAITS:
		for lateral: float in [1.0, -1.0]:
			gene_autre = minf(gene_autre, Cadrage.gene_rejeu(Cadrage.plan_rejeu(aplati, Vector2(cote_aplati.x, lateral), retrait), ligne))
	check(gene_defaut > 1.0 and gene_autre < 0.2, "Ralenti : un angle sans défenseur entre caméra et marqueur existe (gêne %.2f → %.2f)" % [gene_defaut, gene_autre])
	check(Cadrage.gene_rejeu(Cadrage.plan_rejeu(aplati, cote_aplati), PackedVector3Array()) == 0.0, "Ralenti : gêne nulle sans personne autour")
	# Pied de poteau (19/11/2026) : essai au pied des poteaux, l'angle par défaut aligne un montant entre
	# la caméra et le marqueur ; l'angle retenu l'évite.
	var vide: Array = []
	for k in 20: vide.append(pose_test(k * 0.1, aplati, {}))
	var poteau_defaut := Cadrage.gene_poteaux(Cadrage.plan_rejeu(aplati, cote_aplati))
	var choix: Dictionary = Rejeu.meilleur_angle(vide, 0.0, cote_aplati)
	var poteau_choisi := Cadrage.gene_poteaux(Cadrage.plan_rejeu(aplati, choix.cote, choix.retrait))
	check(poteau_defaut > 0.3 and poteau_choisi < poteau_defaut * 0.5, "Ralenti : pas de montant au premier plan (gêne %.2f → %.2f)" % [poteau_defaut, poteau_choisi])
	# Défenseur au premier plan au DÉBUT du ralenti (puis parti) : toute la fenêtre rejouée compte, pas
	# seulement la fin (avant le 19/11, seule la dernière 0,8 s était jugée et l'angle par défaut restait).
	var loin_poteaux := Vector3(51.0, 0.3, -15.0)
	var cote_loin := Cadrage.cote_rejeu(loin_poteaux)
	var defaut_plan: Dictionary = Cadrage.plan_rejeu(loin_poteaux, cote_loin)
	var devant: Vector3 = (defaut_plan.camera as Vector3).lerp(loin_poteaux, 0.3)
	devant.y = 0.0
	var clip_test: Array = []
	for k in 20:
		var t := k * 0.1
		clip_test.append(pose_test(t, loin_poteaux, {"d": devant if t < 0.7 else Vector3(10.0, 0.0, 30.0)}))
	var choix_debut: Dictionary = Rejeu.meilleur_angle(clip_test, 1.6 - Rejeu.AVANT, cote_loin)
	check(not (choix_debut.cote == cote_loin and is_equal_approx(float(choix_debut.retrait), Cadrage.REJEU_RETRAIT)), "Ralenti : un défenseur au premier plan en début de ralenti écarte l'angle par défaut")
	pied_de_poteau_en_fin()
	course_devant_les_poteaux()
	survol_du_defenseur()
	contre_un_poteau_avec_defenseur()
	gros_plan_au_bord()
	course_le_long_d_un_poteau()
	porteur_trop_loin()


## 19 novembre 2026 : film mf3 (images 0041, 0152, 0198) : angle propre à l'aplati, mais au début et au
## milieu du ralenti la protection d'un poteau cache le porteur. Ici, le marqueur court dans l'en-but
## parallèlement à la ligne de ballon mort (x = COURSE_X) de COURSE_DEPART_Z à COURSE_APLATI_Z et passe
## derrière les deux montants. Avant ce jour, ces images ne pesaient que dans la gêne moyenne : l'angle
## retenu (côté par défaut, retrait de 8 m) masquait le porteur six images sur vingt. L'angle retenu ne
## doit le masquer à aucune image de l'action, aplati compris.
const COURSE_X := 51.0
const COURSE_DEPART_Z := 4.0
const COURSE_APLATI_Z := -10.0
func course_devant_les_poteaux() -> void:
	var marque := Vector3(COURSE_X, 0.15, COURSE_APLATI_Z)
	var depart := Vector3(COURSE_X, 1.0, COURSE_DEPART_Z)
	var cote := Cadrage.cote_rejeu(marque)
	var clip_test: Array = []
	for k in 20:
		var t := k * 0.1
		var ballon := depart.lerp(marque, minf(t / Rejeu.AVANT, 1.0))
		clip_test.append(pose_test(t, ballon, {"m": Vector3(ballon.x + 0.5, 0.0, ballon.z)}))
	# Le cas reproduit bien le défaut : l'angle par défaut est propre à l'aplati (les 0,4 dernières
	# secondes), mais un montant masque le porteur pendant la course.
	var defaut_fin := 0
	var defaut_course := 0
	for k in 20:
		var pose: Dictionary = clip_test[k]
		var plan := Cadrage.plan_rejeu((pose.b[0] as Transform3D).origin, cote)
		if Cadrage.masque_rejeu(plan, places_test(pose)):
			if k >= 16: defaut_fin += 1
			else: defaut_course += 1
	check(defaut_fin == 0 and defaut_course >= 4, "Course devant les poteaux : l'angle par défaut est propre à l'aplati mais masque le porteur pendant la course (%d images, %d à l'aplati)" % [defaut_course, defaut_fin])
	var choix: Dictionary = Rejeu.meilleur_angle(clip_test, 1.6 - Rejeu.AVANT, cote)
	var masquees := PackedStringArray()
	for k in 20:
		var pose: Dictionary = clip_test[k]
		var plan := Cadrage.plan_rejeu((pose.b[0] as Transform3D).origin, choix.cote, choix.retrait)
		if Cadrage.masque_rejeu(plan, places_test(pose)):
			masquees.append("%.1f s" % (k * 0.1))
	mesures["course_devant_les_poteaux"] = {"cote": choix.cote.y, "retrait": choix.retrait, "gene": snappedf(float(choix.gene), 0.01)}
	check(masquees.is_empty(), "Course devant les poteaux : porteur jamais masqué, du début du ralenti à l'aplati (côté %d, retrait %.0f m ; masqué à %s)" % [int(choix.cote.y), float(choix.retrait), ", ".join(masquees)])
	essai_entre_les_poteaux()


## 19 novembre 2026, second film (mfin, images 0142, 0146, 0338) : essai sous les poteaux, le porteur
## court droit entre les deux montants (z = ENTRE_Z) à ENTRE_VITESSE m/s et aplatit ENTRE_PROFONDEUR m
## derrière la ligne. Avec le premier correctif, l'action pesait trop peu (ACTION_VETO de 4) : l'angle
## retenu (caméra dans l'en-but, retrait de -3 m) laissait la protection d'un poteau devant le porteur
## sept images sur 58, en pleine course, propre à l'aplati. Poses à la cadence réelle (Rejeu.CADENCE).
## L'angle retenu ne doit le masquer à aucune image, ni sous la caméra du plan ni sous la caméra
## amortie réellement filmée (Rejeu.cameras_filmees).
const ENTRE_Z := 1.0
const ENTRE_VITESSE := 7.0
const ENTRE_PROFONDEUR := 3.5
const ENTRE_RETRAIT_EN_BUT := -3.0
func essai_entre_les_poteaux() -> void:
	var marque := Vector3(50.0 + ENTRE_PROFONDEUR, 0.15, ENTRE_Z)
	var depart := Vector3(marque.x - ENTRE_VITESSE * Rejeu.AVANT, 1.0, ENTRE_Z)
	var cote := Cadrage.cote_rejeu(marque)
	var clip_test: Array = []
	var retenues: Array = []
	var n := int(round((Rejeu.AVANT + Rejeu.APRES) / Rejeu.CADENCE))
	for k in n:
		var t := k * Rejeu.CADENCE
		var ballon := depart.lerp(marque, minf(t / Rejeu.AVANT, 1.0))
		clip_test.append(pose_test(t, ballon, {"m": Vector3(ballon.x + 0.5, 0.0, ballon.z)}))
		retenues.append({"t": t, "ballon": ballon})
	# Le cas reproduit bien le défaut : sous l'angle du premier correctif (côté par défaut, caméra dans
	# l'en-but), un montant masque le porteur pendant la course, pas à l'aplati (CLE s avant et après).
	var avant_course := 0
	var avant_fin := 0
	for k in n:
		var pose: Dictionary = clip_test[k]
		var plan := Cadrage.plan_rejeu((pose.b[0] as Transform3D).origin, cote, ENTRE_RETRAIT_EN_BUT)
		if Cadrage.masque_rejeu(plan, places_test(pose)):
			if float(pose.t) >= Rejeu.AVANT - Rejeu.CLE - 0.001: avant_fin += 1
			else: avant_course += 1
	check(avant_fin == 0 and avant_course >= 5, "Essai entre les poteaux : caméra dans l'en-but propre à l'aplati mais protection devant le porteur pendant la course (%d images, %d à l'aplati)" % [avant_course, avant_fin])
	var choix: Dictionary = Rejeu.meilleur_angle(clip_test, 1.6 - Rejeu.AVANT, cote)
	var filmees: PackedVector3Array = Rejeu.cameras_filmees(retenues, choix.cote, choix.retrait)
	var masquees := PackedStringArray()
	for k in n:
		var pose: Dictionary = clip_test[k]
		var places := places_test(pose)
		var plan := Cadrage.plan_rejeu((pose.b[0] as Transform3D).origin, choix.cote, choix.retrait)
		var filme := {"camera": filmees[k], "vise": plan.vise, "champ": plan.champ}
		if Cadrage.masque_rejeu(plan, places) or Cadrage.masque_rejeu(filme, places):
			masquees.append("%.2f s" % float(pose.t))
	mesures["essai_entre_les_poteaux"] = {"cote": choix.cote.y, "retrait": choix.retrait, "gene": snappedf(float(choix.gene), 0.01)}
	check(masquees.is_empty(), "Essai entre les poteaux : porteur jamais derrière une protection, caméra du plan ou filmée (côté %d, retrait %.0f m ; masqué à %s)" % [int(choix.cote.y), float(choix.retrait), ", ".join(masquees)])


## Caméra relevée (19/11/2026, film2, images 0310-0313) : un défenseur debout à 3 m de l'objectif, sur
## la ligne de visée, masque le marqueur sous la caméra au ras de la pelouse ; la visée relevée passe
## au-dessus de sa tête. Plus loin (aux trois cinquièmes du chemin), il le masque toujours.
func survol_du_defenseur() -> void:
	var marque := Vector3(51.0, 0.15, -15.0)
	var cote := Cadrage.cote_rejeu(marque)
	var haut_plan: Dictionary = Rejeu.plan_ralenti(marque, cote)
	var bas_plan: Dictionary = Cadrage.plan_rejeu(marque, cote)
	var camera: Vector3 = haut_plan.camera
	var pres := camera.lerp(marque, 3.0 / sol(camera, marque))
	pres.y = 0.0
	var milieu := camera.lerp(marque, 0.6)
	milieu.y = 0.0
	var seul_pres := PackedVector3Array([pres])
	check(Rejeu.HAUTEUR >= 2.5 and camera.y >= 2.5, "Caméra du ralenti relevée à %.1f m (2,5 m au moins)" % camera.y)
	check(Rejeu.masque_ralenti(bas_plan, seul_pres) and not Rejeu.masque_ralenti(haut_plan, seul_pres), "Défenseur à 3 m de l'objectif : il masque le marqueur sous la caméra basse, la caméra relevée passe au-dessus")
	check(Rejeu.masque_ralenti(haut_plan, PackedVector3Array([milieu])), "Défenseur aux trois cinquièmes du chemin : il masque toujours le marqueur")


## 19 novembre 2026, film2 (images 0310-0313) : le marqueur court vers un poteau et aplatit à un mètre
## de son pied (POTEAU_MARQUE), un défenseur debout entre lui et la caméra par défaut (DEFENSEUR_PART
## du chemin). Sous l'angle par défaut, protection et défenseur le cachent. L'angle retenu, caméra
## relevée (2,5 m au moins), le montre à l'aplati et sur l'image finale, caméra du plan comme caméra
## filmée (amortie).
const POTEAU_MARQUE := Vector3(51.0, 0.15, 1.8)
const POTEAU_COURSE := 6.0
const DEFENSEUR_PART := 0.55
func contre_un_poteau_avec_defenseur() -> void:
	var marque := POTEAU_MARQUE
	var depart := Vector3(marque.x - POTEAU_COURSE, 1.0, marque.z)
	var cote := Cadrage.cote_rejeu(marque)
	var defaut: Dictionary = Rejeu.plan_ralenti(marque, cote)
	var camera_defaut: Vector3 = defaut.camera
	var defenseur := camera_defaut.lerp(marque, DEFENSEUR_PART)
	defenseur.y = 0.0
	var clip_test: Array = []
	var retenues: Array = []
	var n := int(round((Rejeu.AVANT + Rejeu.APRES) / Rejeu.CADENCE))
	for k in n:
		var t := k * Rejeu.CADENCE
		var ballon := depart.lerp(marque, minf(t / Rejeu.AVANT, 1.0))
		clip_test.append(pose_test(t, ballon, {"m": Vector3(ballon.x + 0.5, 0.0, ballon.z), "d": defenseur}))
		retenues.append({"t": t, "ballon": ballon})
	# Le cas reproduit bien le défaut : sous l'angle par défaut (même relevé), la protection du poteau
	# et le défenseur se trouvent entre l'objectif et le marqueur aplati.
	var seul := PackedVector3Array([defenseur])
	check(Cadrage.masque_rejeu(defaut, PackedVector3Array()) and entre(camera_defaut, marque, defenseur, 0.6) and Rejeu.masque_ralenti(defaut, seul), "Contre un poteau : l'angle par défaut est masqué par la protection et par le défenseur")
	var choix: Dictionary = Rejeu.meilleur_angle(clip_test, 1.6 - Rejeu.AVANT, cote)
	var filmees: PackedVector3Array = Rejeu.cameras_filmees(retenues, choix.cote, choix.retrait)
	var i_aplati := n - 1
	for k in n:
		var pose: Dictionary = clip_test[k]
		if float(pose.t) >= Rejeu.AVANT - 0.001:
			i_aplati = k
			break
	var masquees := PackedStringArray()
	var plus_bas := INF
	for k: int in [i_aplati, n - 1]:
		var pose: Dictionary = clip_test[k]
		var places := places_test(pose)
		var vu: Dictionary = Rejeu.plan_ralenti((pose.b[0] as Transform3D).origin, choix.cote, choix.retrait)
		var filme := {"camera": filmees[k], "vise": vu.vise, "champ": vu.champ}
		plus_bas = minf(plus_bas, minf((vu.camera as Vector3).y, filmees[k].y))
		if Rejeu.masque_ralenti(vu, places) or Rejeu.masque_ralenti(filme, places):
			masquees.append("%.2f s" % float(pose.t))
	mesures["contre_un_poteau"] = {"cote": choix.cote.y, "retrait": choix.retrait, "gene": snappedf(float(choix.gene), 0.01), "hauteur": snappedf(plus_bas, 0.01)}
	check(plus_bas >= 2.5, "Contre un poteau : caméra du ralenti relevée (%.2f m)" % plus_bas)
	check(masquees.is_empty(), "Contre un poteau : marqueur visible à l'aplati et sur l'image finale, ni protection ni défenseur devant (côté %d, retrait %.0f m, gêne %.2f ; masqué à %s)" % [int(choix.cote.y), float(choix.retrait), float(choix.gene), ", ".join(masquees)])


## 19 novembre 2026, film2 (image 0165) : un joueur tout près de l'objectif, au bord du cadre, occupe
## le tiers de l'image. Joueur immobile pendant toute la fenêtre, centré sur le bord droit de l'image
## de l'angle par défaut, à 1,5 m puis à 3 m de l'objectif. À 1,5 m : gros plan sous la caméra basse,
## hors de l'image sous la caméra relevée (il sort par le bas). À 3 m : encore dans l'image, la gêne de
## l'angle par défaut en porte la pénalité (Rejeu.ENCOMBRE). Dans les deux cas, l'angle retenu n'a
## aucun joueur en gros plan.
func gros_plan_au_bord() -> void:
	var marque := Vector3(51.0, 0.15, -15.0)
	var cote := Cadrage.cote_rejeu(marque)
	var haut_plan: Dictionary = Rejeu.plan_ralenti(marque, cote)
	var bas_plan: Dictionary = Cadrage.plan_rejeu(marque, cote)
	var camera: Vector3 = haut_plan.camera
	var regard := Vector2(marque.x - camera.x, marque.z - camera.z).normalized()
	var droite := Vector2(-regard.y, regard.x)
	var demi_h := atan(tan(deg_to_rad(Cadrage.REJEU_CHAMP) * 0.5) * Rejeu.ASPECT)
	for distance: float in [1.5, 3.0]:
		var bord := Vector2(camera.x, camera.z) + regard * distance + droite * distance * tan(demi_h)
		var joueur := Vector3(bord.x, 0.0, bord.y)
		var seul := PackedVector3Array([joueur])
		var bas_part := Rejeu.encombrement(bas_plan, seul)
		var haut_part := Rejeu.encombrement(haut_plan, seul)
		if distance < 2.0:
			check(bas_part > 0.1 and haut_part < 0.01, "Joueur à %.1f m au bord du cadre : gros plan sous la caméra basse (%.2f de l'image), hors de l'image sous la caméra relevée (%.3f)" % [distance, bas_part, haut_part])
		else:
			check(haut_part > 0.02 and bas_part > haut_part, "Joueur à %.1f m au bord du cadre : encore dans l'image sous la caméra relevée (%.3f ; caméra basse %.2f)" % [distance, haut_part, bas_part])
		var avec: Array = []
		var sans: Array = []
		for k in 20:
			var porteur := Vector3(marque.x + 0.5, 0.0, marque.z)
			avec.append(pose_test(k * 0.1, marque, {"m": porteur, "j": joueur}))
			sans.append(pose_test(k * 0.1, marque, {"m": porteur}))
		var gene_avec := Rejeu.gene_de(avec, 0.0, cote, cote, Cadrage.REJEU_RETRAIT)
		var gene_sans := Rejeu.gene_de(sans, 0.0, cote, cote, Cadrage.REJEU_RETRAIT)
		var penalite := minf(Rejeu.ENCOMBRE * haut_part, Rejeu.ENCOMBRE_PLAFOND)
		check(gene_avec >= gene_sans + penalite - 0.001 and gene_avec > gene_sans + 0.5, "Joueur à %.1f m au bord du cadre : angle par défaut pénalisé (gêne %.2f → %.2f, dont %.2f de gros plan)" % [distance, gene_sans, gene_avec, penalite])
		var choix: Dictionary = Rejeu.meilleur_angle(avec, 0.0, cote)
		var pire := 0.0
		for k in 20:
			var pose: Dictionary = avec[k]
			var vu: Dictionary = Rejeu.plan_ralenti(marque, choix.cote, choix.retrait)
			pire = maxf(pire, Rejeu.encombrement(vu, places_test(pose)))
		mesures["gros_plan_%.1f" % distance] = {"cote": choix.cote.y, "retrait": choix.retrait, "gene": snappedf(float(choix.gene), 0.01), "encombrement": snappedf(pire, 0.001)}
		var par_defaut: bool = choix.cote == cote and is_equal_approx(float(choix.retrait), Cadrage.REJEU_RETRAIT)
		check(not par_defaut and pire < 0.01, "Joueur à %.1f m au bord du cadre : l'angle retenu l'évite (côté %d, retrait %.0f m, encombrement %.3f)" % [distance, int(choix.cote.y), float(choix.retrait), pire])


## 19 novembre 2026, film4 (images 0361-0363, 0405, 0472-0478) : aplati net, mais dans la fin de
## course le porteur qui longe un poteau disparaît derrière un défenseur ou la protection. Ici, il court
## à LONGE_VITESSE m/s le long de l'axe du terrain, LONGE_ECART m à l'extérieur d'un montant, et aplatit
## en LONGE_APLATI_X ; un défenseur immobile se trouve sur la ligne de visée de l'angle par défaut quand
## le porteur passe à hauteur des poteaux (x = 50), DEFENSEUR_RECUL m en deçà de sa course. Sous l'angle
## par défaut, l'aplati et l'image finale sont nets, mais le porteur est caché quelques images juste
## avant (dilué avant ce jour dans la part d'images masquées). L'angle retenu ne le cache à aucune image
## des Rejeu.COURSE dernières secondes avant l'aplati ni après, caméra du plan comme caméra filmée.
const LONGE_ECART := 1.3
const LONGE_APLATI_X := 52.0
const LONGE_VITESSE := 7.0
const DEFENSEUR_RECUL := 5.0
func course_le_long_d_un_poteau() -> void:
	var z := Cadrage.POTEAUX_Z + LONGE_ECART
	var marque := Vector3(LONGE_APLATI_X, 0.15, z)
	var depart := Vector3(marque.x - LONGE_VITESSE * Rejeu.AVANT, 1.0, z)
	var cote := Cadrage.cote_rejeu(marque)
	# Défenseur sur la visée par défaut quand le porteur passe à x = 50.
	var passage := Vector3(50.0, 0.15, z)
	var camera_passage: Vector3 = Rejeu.plan_ralenti(passage, cote).camera
	var vers_camera := Vector2(camera_passage.x - passage.x, camera_passage.z - passage.z)
	var pas_z := DEFENSEUR_RECUL / absf(vers_camera.y)
	var defenseur := Vector3(passage.x + vers_camera.x * pas_z, 0.0, passage.z + vers_camera.y * pas_z)
	var clip_test: Array = []
	var retenues: Array = []
	var n := int(round((Rejeu.AVANT + Rejeu.APRES) / Rejeu.CADENCE))
	for k in n:
		var t := k * Rejeu.CADENCE
		var ballon := depart.lerp(marque, minf(t / Rejeu.AVANT, 1.0))
		clip_test.append(pose_test(t, ballon, {"m": Vector3(ballon.x + 0.5, 0.0, ballon.z), "d": defenseur}))
		retenues.append({"t": t, "ballon": ballon})
	var i_aplati := n - 1
	for k in n:
		var pose: Dictionary = clip_test[k]
		if float(pose.t) >= Rejeu.AVANT - 0.001:
			i_aplati = k
			break
	# Le cas reproduit bien le défaut : angle par défaut net à l'aplati et sur l'image finale, porteur
	# caché dans la fin de course.
	var defaut_course := 0
	var defaut_fin := 0
	for k in n:
		var pose: Dictionary = clip_test[k]
		var vu: Dictionary = Rejeu.plan_ralenti((pose.b[0] as Transform3D).origin, cote)
		if not Rejeu.masque_ralenti(vu, places_test(pose)): continue
		if k == i_aplati or k == n - 1: defaut_fin += 1
		elif float(pose.t) >= Rejeu.AVANT - Rejeu.COURSE - 0.001: defaut_course += 1
	check(defaut_fin == 0 and defaut_course >= 3, "Course le long d'un poteau : l'angle par défaut est net à l'aplati mais cache le porteur en fin de course (%d images, %d à l'aplati)" % [defaut_course, defaut_fin])
	var choix: Dictionary = Rejeu.meilleur_angle(clip_test, 1.6 - Rejeu.AVANT, cote)
	var filmees: PackedVector3Array = Rejeu.cameras_filmees(retenues, choix.cote, choix.retrait)
	var masquees := PackedStringArray()
	for k in n:
		var pose: Dictionary = clip_test[k]
		if float(pose.t) < Rejeu.AVANT - Rejeu.COURSE - 0.001: continue
		var places := places_test(pose)
		var vu: Dictionary = Rejeu.plan_ralenti((pose.b[0] as Transform3D).origin, choix.cote, choix.retrait)
		var filme := {"camera": filmees[k], "vise": vu.vise, "champ": vu.champ}
		if Rejeu.masque_ralenti(vu, places) or Rejeu.masque_ralenti(filme, places):
			masquees.append("%.2f s" % float(pose.t))
	mesures["course_le_long_d_un_poteau"] = {"cote": choix.cote.y, "retrait": choix.retrait, "gene": snappedf(float(choix.gene), 0.01)}
	check(masquees.is_empty(), "Course le long d'un poteau : porteur jamais caché en fin de course ni à l'aplati (côté %d, retrait %.0f m ; caché à %s)" % [int(choix.cote.y), float(choix.retrait), ", ".join(masquees)])


## 19 novembre 2026, film4 (images 0472-0478, 0525-0531) : caméra très reculée, ciel et tribune, porteur
## minuscule. Un retrait long coûte Rejeu.LOIN_POIDS par mètre de distance au ballon au-delà de
## Rejeu.LOIN_DEBUT ; sans aucune gêne, l'angle par défaut (près) reste retenu.
func porteur_trop_loin() -> void:
	var marque := Vector3(51.0, 0.15, -15.0)
	var cote := Cadrage.cote_rejeu(marque)
	var vide: Array = []
	for k in 20: vide.append(pose_test(k * 0.1, marque, {}))
	var loin_retrait := 16.0
	var camera_loin: Vector3 = Rejeu.plan_ralenti(marque, cote, loin_retrait).camera
	var camera_pres: Vector3 = Rejeu.plan_ralenti(marque, cote).camera
	var distance := sol(camera_loin, marque)
	var attendu := minf(maxf(0.0, distance - Rejeu.LOIN_DEBUT) * Rejeu.LOIN_POIDS, Rejeu.LOIN_PLAFOND)
	var gene_pres := Rejeu.gene_de(vide, 0.0, cote, cote, Cadrage.REJEU_RETRAIT)
	var gene_loin := Rejeu.gene_de(vide, 0.0, cote, cote, loin_retrait)
	check(sol(camera_pres, marque) <= Rejeu.LOIN_DEBUT and attendu > 1.0 and gene_loin >= gene_pres + attendu - 0.01, "Porteur trop loin : caméra à %.1f m du ballon pénalisée (gêne %.2f → %.2f, dont %.2f de distance)" % [distance, gene_pres, gene_loin, attendu])
	var choix: Dictionary = Rejeu.meilleur_angle(vide, 0.0, cote)
	check(choix.cote == cote and is_equal_approx(float(choix.retrait), Cadrage.REJEU_RETRAIT), "Porteur trop loin : sans gêne, l'angle par défaut (caméra proche) reste retenu (côté %d, retrait %.0f m)" % [int(choix.cote.y), float(choix.retrait)])


## Pieds des personnes visibles d'une pose de test (comme `meilleur_angle`).
func places_test(pose: Dictionary) -> PackedVector3Array:
	var places := PackedVector3Array()
	for cle: String in pose.e:
		if bool(pose.e[cle][2]): places.append((pose.e[cle][0] as Transform3D).origin)
	return places


## Match filmé après la PR #962 (image-0218) : le marqueur court le long de l'en-but et aplatit à 1,1 m
## derrière le pied d'un poteau, exactement dans l'axe caméra par défaut → montant ; un défenseur entre
## dans le champ, à 5 m de cette caméra, pendant la dernière demi-seconde. La gêne moyenne sur 1,9 s
## diluait ces images (angle par défaut ou retrait de 8 m gardés, tous deux masqués à l'aplati). L'angle
## retenu ne laisse ni protection ni défenseur entre la caméra et le ballon, à l'aplati comme sur
## l'image finale, et aucun défenseur à moins de 6 m de l'objectif.
func pied_de_poteau_en_fin() -> void:
	var poteau := Vector3(50.0, 0.0, -Cadrage.POTEAUX_Z)
	# Ballon posé tel que le montant soit aux 9/10 du chemin caméra par défaut → ballon.
	var depart := Vector3(50.0 - 3.6, Cadrage.REJEU_HAUTEUR, -Cadrage.POTEAUX_Z + 9.9)
	var marque := Vector3(depart.x + Cadrage.REJEU_RETRAIT, 0.15, depart.z - Cadrage.REJEU_RECUL)
	var cote := Cadrage.cote_rejeu(marque)
	var defaut: Dictionary = Cadrage.plan_rejeu(marque, cote)
	var camera_defaut: Vector3 = defaut.camera
	var regard := Vector3(marque.x - camera_defaut.x, 0.0, marque.z - camera_defaut.z).normalized()
	var gauche := Vector3(regard.z, 0.0, -regard.x)
	var arrivee := Vector3(camera_defaut.x, 0.0, camera_defaut.z) + regard * 5.0 + gauche * 1.2
	var loin := Vector3(40.0, 0.0, 15.0)
	var clip_test: Array = []
	for k in 20:
		var t := k * 0.1
		var avance := minf(t / 1.6, 1.0)
		var ballon := Vector3(marque.x - 8.0 * (1.0 - avance), lerpf(1.0, marque.y, avance), marque.z)
		var defenseur := loin.lerp(arrivee, clampf((t - 1.0) / 0.5, 0.0, 1.0))
		clip_test.append(pose_test(t, ballon, {"m": Vector3(ballon.x - 0.5, 0.0, ballon.z), "d": defenseur}))
	# Le cas reproduit bien le défaut : sous l'angle par défaut, montant devant le marqueur à l'aplati,
	# défenseur à 5 m de l'objectif.
	check(entre(camera_defaut, marque, poteau, 0.6) and sol(camera_defaut, arrivee) < 6.0, "Pied de poteau en fin : l'angle par défaut est masqué (montant et défenseur au premier plan)")
	var choix: Dictionary = Rejeu.meilleur_angle(clip_test, 1.6 - Rejeu.AVANT, cote)
	var propre := true
	var detail := ""
	for k: int in [16, 19]:
		var pose: Dictionary = clip_test[k]
		var ballon: Vector3 = (pose.b[0] as Transform3D).origin
		var defenseur: Vector3 = (pose.e["d"][0] as Transform3D).origin
		var camera: Vector3 = Cadrage.plan_rejeu(ballon, choix.cote, choix.retrait).camera
		for x: float in [-50.0, 50.0]:
			for z: float in [-Cadrage.POTEAUX_Z, Cadrage.POTEAUX_Z]:
				if entre(camera, ballon, Vector3(x, 0.0, z), 0.6):
					propre = false
					detail += " montant (%d, %.1f) à %.1f s" % [int(x), z, k * 0.1]
		if entre(camera, ballon, defenseur, 0.6):
			propre = false
			detail += " défenseur devant le ballon à %.1f s" % (k * 0.1)
		if sol(camera, defenseur) < 6.0:
			propre = false
			detail += " défenseur à %.1f m de l'objectif à %.1f s" % [sol(camera, defenseur), k * 0.1]
	mesures["pied_de_poteau"] = {"cote": choix.cote.y, "retrait": choix.retrait, "gene": snappedf(float(choix.gene), 0.01)}
	check(propre, "Pied de poteau en fin : ni protection ni défenseur entre la caméra et le ballon à l'aplati et à la dernière image (côté %d, retrait %.0f m)%s" % [int(choix.cote.y), float(choix.retrait), detail])


## L'obstacle `obstacle` (pied, repère de la vue) passe entre `camera` et `ballon` sur la pelouse : il se
## projette sur le segment (ou jusqu'à `rayon` m au-delà du ballon, le corps du marqueur s'y étend) à
## moins de `rayon` m de la ligne de visée.
func entre(camera: Vector3, ballon: Vector3, obstacle: Vector3, rayon: float) -> bool:
	var d := Vector2(ballon.x - camera.x, ballon.z - camera.z)
	var longueur := d.length()
	if longueur < 0.01: return false
	var u := d / longueur
	var rel := Vector2(obstacle.x - camera.x, obstacle.z - camera.z)
	var avance := rel.dot(u)
	if avance <= 0.0 or avance > longueur + rayon: return false
	return absf(rel.x * u.y - rel.y * u.x) < rayon


## Pose du tampon du ralenti (format de match_rejeu.gd) : ballon et joueurs visibles.
func pose_test(t: float, ballon: Vector3, joueurs: Dictionary) -> Dictionary:
	var e := {}
	for cle: String in joueurs: e[cle] = [Transform3D(Basis(), joueurs[cle]), null, true]
	return {"t": t, "e": e, "b": [Transform3D(Basis(), ballon), true]}


## 3. Mention « RALENTI » : discrète, en haut à droite de la zone libre.
func mention() -> void:
	var cadre: PanelContainer = Regie.construire_mention()
	root.add_child(cadre)
	check(cadre.mouse_filter == Control.MOUSE_FILTER_IGNORE and not cadre.visible, "Mention cachée au départ, transparente à la souris")
	var titre: Label = cadre.find_child("MatchRalentiTitre", true, false)
	check(titre != null and titre.text == "RALENTI", "Mention « RALENTI »")
	for hauteur: float in [720.0, 1080.0]:
		var k := hauteur / 720.0
		var largeur := 1280.0 * k
		if titre != null: titre.add_theme_font_size_override("font_size", Regie.taille_mention(hauteur))
		cadre.show()
		cadre.reset_size()
		await process_frame
		var taille := cadre.size
		var ecran := Vector2(largeur, hauteur)
		# Mesures de la vue en 720p (comme godot-match-grands-moments.gd) : score en haut à gauche,
		# zone libre sous le score et la bande de commandes.
		var score := Rect2(Vector2(18, 18) * k, Vector2(486, 65) * k)
		var haut_libre := 125.0 * k
		var rect := Rect2(Regie.place_mention(ecran, taille, haut_libre), taille)
		check(Rect2(Vector2.ZERO, ecran).encloses(rect), "%d p : mention entière dans l'image (%s)" % [int(hauteur), str(rect)])
		check(rect.position.x >= largeur * 0.75 and rect.end.y <= hauteur * 0.3, "%d p : mention dans le coin haut droit (%s)" % [int(hauteur), str(rect)])
		check(rect.position.y >= haut_libre and not rect.intersects(score), "%d p : sous le score et les commandes, sans les recouvrir (%s)" % [int(hauteur), str(rect)])
		check(taille.x <= largeur * 0.16 and taille.y <= hauteur * 0.08, "%d p : mention discrète (%s)" % [int(hauteur), str(taille)])
		check(Regie.taille_mention(hauteur) >= 16 and Regie.taille_mention(hauteur) < Regie.tailles_bandeau(hauteur).titre, "%d p : texte lisible, plus petit que le titre « ESSAI »" % int(hauteur))
	cadre.queue_free()
	await process_frame


## Trente joueurs : le camp 0 attaque vers x = 100 (mêmes places que godot-match-apres-essai.gd).
func joueurs(marqueur: String, marqueur_a: Vector2) -> Array:
	var places := {
		"0-0": Vector2(70, 30), "0-1": Vector2(72, 38), "0-2": Vector2(71, 46), "0-3": Vector2(76, 26),
		"0-4": Vector2(77, 52), "0-5": Vector2(80, 33), "0-6": Vector2(83, 47), "0-7": Vector2(88, 52),
		"0-8": Vector2(86, 34), "0-9": Vector2(90, 44), "0-10": Vector2(66, 40), "0-11": Vector2(85, 40),
		"0-12": Vector2(74, 58), "0-13": Vector2(62, 22), "0-14": Vector2(55, 35),
		"1-0": Vector2(92, 30), "1-1": Vector2(93, 38), "1-2": Vector2(91, 48), "1-3": Vector2(89, 24),
		"1-4": Vector2(95, 56), "1-5": Vector2(87, 60), "1-6": Vector2(84, 16), "1-7": Vector2(80, 64),
		"1-8": Vector2(78, 12), "1-9": Vector2(97, 42), "1-10": Vector2(82, 8), "1-11": Vector2(96, 18),
		"1-12": Vector2(75, 40), "1-13": Vector2(94, 64), "1-14": Vector2(98, 34),
	}
	var liste: Array = []
	for camp in 2:
		for slot in 15:
			var id := "%d-%d" % [camp, slot]
			var at: Vector2 = marqueur_a if id == marqueur else places[id]
			liste.append({"id": id, "side": camp, "slot": slot, "featured": id == marqueur, "x": at.x, "y": at.y})
	return liste


func scene(kind: String, key: String, liste: Array, ballon: Vector2, origine: Vector2) -> Dictionary:
	return {"kind": kind, "key": key, "possession": 0, "team": 0, "players": liste,
		"ball": {"x": ballon.x, "y": ballon.y}, "origin": {"x": origine.x, "y": origine.y}}


func image(valeur: Dictionary, en_pause: bool = false) -> Dictionary:
	return {"scene": valeur, "teams": [{"color": "#a12f41"}, {"color": "#5a92bd"}], "events": [], "paused": en_pause}


func sol(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func compter_fin() -> void:
	fins += 1


## Une image de la boucle de jeu : la vue, puis l'arbitre s'il n'est pas figé (comme le moteur Godot).
func image_de_jeu(view, arbitre) -> void:
	view._process(STEP)
	if arbitre.can_process(): arbitre._process(STEP)


## Essai du 0-11 joué comme en temps forts : enregistrement demandé, essai repéré à l'aplati, moment
## d'essai (ralenti de présentation puis image tenue) de ESSAI_MOMENT s. Rend [vue, arbitre, aplati].
func preparer_essai(enregistrer: bool) -> Array:
	var view = View.new()
	root.add_child(view)
	view.set_process(false)
	view.set_gestes(true)
	view.set_live_cadence(1)
	view.set_camera("tv")
	view.rejeu_fini.connect(compter_fin)
	await process_frame
	var marqueur := "0-11"
	view.apply_frame(image(scene("carry", "[60,\"course\",\"carry\"]", joueurs(marqueur, Vector2(85, 40)), Vector2(85, 40), Vector2(80, 40)), true))
	for k in 5: view._process(STEP)
	var arbitre = Arbitre.new(view)
	view.add_child(arbitre)
	check(arbitre.preparer(), "Arbitre habillé")
	arbitre.set_process(false)
	arbitre.placer(arbitre.place_de_jeu(view._ball.global_position), view._ball.global_position)
	view.inscrire_rejeu(arbitre, arbitre.model, arbitre.rig)
	# Début du temps fort (régie, _demarrer) : enregistrement seulement pour un temps fort avec un essai.
	view.enregistrer_rejeu(enregistrer)
	view.apply_frame(image(scene("try", "[61,\"essai\",\"try\"]", joueurs(marqueur, Vector2(100, 40)), Vector2(100, 40), Vector2(85, 40))))
	var gestes: RefCounted = view._gestes
	var horloge := 0.0
	while not view.essai_aplati() and horloge < 10.0:
		image_de_jeu(view, arbitre)
		horloge += STEP
	check(view.essai_aplati(), "L'essai est aplati à l'écran (%.1f s de course)" % horloge)
	# Régie, _celebrer_essai : la fenêtre du ralenti se cale sur l'aplati.
	var repere: bool = view.reperer_rejeu()
	check(repere == enregistrer, "Essai repéré pour le ralenti seulement si la vue enregistre (%s)" % str(repere))
	var aplati: Vector3 = (view._actors[marqueur].node as Node3D).position
	# Moment d'essai : ralenti de présentation de la régie, puis image tenue.
	var reste: float = Regie.ESSAI_MOMENT
	while reste > 0.0:
		reste = maxf(0.0, reste - STEP)
		view.set_ralenti(Regie.ralenti_essai(reste))
		image_de_jeu(view, arbitre)
	view.set_ralenti(1.0)
	check(gestes.active() or float(gestes.time) > 0.0, "La célébration est en cours quand le moment d'essai finit")
	return [view, arbitre, aplati]


## 4. Ralenti joué jusqu'au bout.
func ralenti_complet() -> void:
	fins = 0
	var prepare: Array = await preparer_essai(true)
	var view = prepare[0]
	var arbitre = prepare[1]
	var aplati: Vector3 = prepare[2]
	var marqueur := "0-11"
	var gestes: RefCounted = view._gestes
	var camera: Camera3D = view._camera
	# État d'avant le ralenti : celui que la célébration et la transformation doivent retrouver.
	var avant: Dictionary = view._rejeu.capturer()
	var camera_avant := camera.global_transform
	var fov_avant := camera.fov
	var temps_gestes := float(gestes.time)
	var arbitre_avant: Vector3 = arbitre.position
	var regard_tv := -camera_avant.basis.z
	check(camera_avant.origin.y > 5.0, "Vue TV en hauteur avant le ralenti (%.1f m)" % camera_avant.origin.y)
	check(view.commencer_rejeu(Rejeu.VITESSE), "Le ralenti part à la fin du moment d'essai")
	check(view.rejeu_actif(), "Ralenti en cours")
	var etat: Dictionary = view.rejeu_etat()
	var source := float(etat.duree_source)
	check(source >= Rejeu.AVANT + Rejeu.APRES - 0.2 and source <= Rejeu.AVANT + Rejeu.APRES + 0.1, "Fenêtre rejouée : %.2f s de jeu autour de l'aplati" % source)
	# Autre angle : caméra relevée (au-dessus des épaules), regard rasant, différente de la vue TV.
	var regard := -camera.global_transform.basis.z
	check(camera.global_position.y >= 2.5 and camera.global_position.y < 3.5, "Caméra du ralenti à hauteur de tribune basse, de 2,5 à 3,5 m (%.2f m)" % camera.global_position.y)
	check(is_equal_approx(float(view.rejeu_etat().hauteur_camera), camera.position.y), "Hauteur de caméra contrôlée cohérente (%.2f m)" % float(view.rejeu_etat().hauteur_camera))
	check(regard.angle_to(regard_tv) > deg_to_rad(15.0) and absf(regard.y) < 0.25, "Autre angle que la vue TV (%.0f° d'écart, regard rasant %.2f)" % [rad_to_deg(regard.angle_to(regard_tv)), regard.y])
	# Première image : la course, avant l'aplati.
	var debut_marqueur: Vector3 = (view._actors[marqueur].node as Node3D).position
	check(sol(debut_marqueur, aplati) > 3.0, "Le ralenti part de la course du marqueur (%.1f m avant l'aplati)" % sol(debut_marqueur, aplati))
	var pas := 0
	var vu_ballon := 0
	var dans_le_plan := 0
	var plus_bas := 0.0
	var max_hauteur := 0.0
	var arbitre_fige := true
	var gestes_figes := true
	var lecture_mi := -1.0
	while view.rejeu_actif() and pas < 600:
		# Image de la boucle de jeu : la vue (parent) avant l'arbitre (enfant) ; l'image où le ralenti
		# finit, l'état remis est comparé avant que l'arbitre ne reprenne sa propre mise à jour.
		view._process(STEP)
		pas += 1
		if not view.rejeu_actif(): break
		if arbitre.can_process():
			arbitre_fige = false
			arbitre._process(STEP)
		if absf(float(gestes.time) - temps_gestes) > 0.0001: gestes_figes = false
		max_hauteur = maxf(max_hauteur, camera.global_position.y)
		if view._ball.visible:
			vu_ballon += 1
			if camera.is_position_in_frustum(view._ball.global_position): dans_le_plan += 1
		if pas == 30: lecture_mi = float(view.rejeu_etat().lecture)
		plus_bas = maxf(plus_bas, sol((view._actors[marqueur].node as Node3D).position, debut_marqueur))
	var duree := pas * STEP
	mesures["ralenti"] = {"duree_s": snappedf(duree, 0.01), "source_s": snappedf(source, 0.01), "camera_m": snappedf(max_hauteur, 0.01), "ballon_dans_le_plan": "%d/%d" % [dans_le_plan, vu_ballon]}
	check(not view.rejeu_actif() and fins == 1, "Le ralenti se termine de lui-même, une seule fin signalée (%d)" % fins)
	check(duree <= Regie.REJEU_MAX + 2.0 * STEP and duree >= source / Rejeu.VITESSE - 2.0 * STEP, "Durée ajoutée : %.2f s (%.1f s au plus)" % [duree, Regie.REJEU_MAX])
	check(lecture_mi > 0.0 and absf(lecture_mi / (30.0 * STEP) - Rejeu.VITESSE) < 0.02, "Lu à %.2f de la vitesse réelle" % (lecture_mi / (30.0 * STEP)))
	check(max_hauteur < 3.5, "Caméra rasante pendant tout le ralenti (%.2f m au plus)" % max_hauteur)
	check(vu_ballon > 0 and dans_le_plan >= int(vu_ballon * 0.9), "La caméra suit le ballon (%d images sur %d)" % [dans_le_plan, vu_ballon])
	check(plus_bas > 3.0, "Les joueurs rejouent l'action (le marqueur repart vers la ligne, %.1f m)" % plus_bas)
	check(gestes_figes, "Célébration suspendue pendant le ralenti (temps du geste inchangé)")
	check(arbitre_fige, "Arbitre figé pendant le ralenti (sa propre mise à jour ne tourne pas)")
	# État final identique à celui d'avant le ralenti.
	var apres: Dictionary = view._rejeu.capturer()
	var ecart := Rejeu.ecart(avant, apres)
	check(ecart < 0.0001, "État d'après identique à celui d'avant : poses, ballon (écart %.6f)" % minf(ecart, 999.0))
	check(camera.global_transform.is_equal_approx(camera_avant) and is_equal_approx(camera.fov, fov_avant), "Caméra TV remise telle quelle")
	check(is_equal_approx(float(gestes.time), temps_gestes) and arbitre.position.is_equal_approx(arbitre_avant) and arbitre.can_process(), "Célébration et arbitre reprennent où ils en étaient")
	check(float(view.rejeu_etat().ecart_restitution) < 0.0001, "La vue mesure elle-même un état remis identique")
	# Un ralenti par essai.
	check(not view.commencer_rejeu(Rejeu.VITESSE), "Un seul ralenti par essai")
	# La célébration reprend son cours.
	for k in 10: image_de_jeu(view, arbitre)
	check(float(gestes.time) > temps_gestes + 0.2, "La célébration reprend après le ralenti (%.2f s de plus)" % (float(gestes.time) - temps_gestes))
	view.queue_free()
	await process_frame


## Abrégé (Échap, Entrée, Espace, clic : régie `passer`) : la vue normale reprend aussitôt, à l'identique.
func ralenti_abrege() -> void:
	fins = 0
	var prepare: Array = await preparer_essai(true)
	var view = prepare[0]
	var arbitre = prepare[1]
	var camera: Camera3D = view._camera
	var avant: Dictionary = view._rejeu.capturer()
	var camera_avant := camera.global_transform
	check(view.commencer_rejeu(Rejeu.VITESSE), "Second essai : le ralenti part")
	for k in 20: image_de_jeu(view, arbitre)
	check(view.rejeu_actif(), "Ralenti encore en cours avant d'être abrégé")
	view.finir_rejeu()
	check(not view.rejeu_actif() and fins == 1, "Ralenti abrégé, fin signalée une fois (%d)" % fins)
	check(Rejeu.ecart(avant, view._rejeu.capturer()) < 0.0001 and camera.global_transform.is_equal_approx(camera_avant), "Abrégé : état d'avant remis à l'identique")
	# 28/12/2026 : deux joueurs serrés l'un contre l'autre avant le ralenti restent écartés à l'image où il rend la main
	# (ils étaient l'un dans l'autre, jusqu'à 21 cm, le temps de cette image).
	view.queue_free()
	await process_frame
	for abrege: bool in [true, false]:
		await ralenti_joueurs_serres(abrege)
	# Une nouvelle image de la régie pendant un ralenti le termine d'abord (aucun mélange d'états).
	fins = 0
	prepare = await preparer_essai(true)
	view = prepare[0]
	check(view.commencer_rejeu(Rejeu.VITESSE), "Troisième essai : le ralenti part")
	view.apply_frame(image(scene("goal", "[61,\"essai\",\"try\"]:transformation", joueurs("0-14", Vector2(100, 40)), Vector2(100, 40), Vector2(78, 40)), true))
	check(not view.rejeu_actif() and fins == 1, "Une nouvelle image termine le ralenti")
	view.queue_free()
	await process_frame


func ralenti_joueurs_serres(abrege: bool) -> void:
	fins = 0
	var prepare: Array = await preparer_essai(true)
	var view = prepare[0]
	# Deux joueurs loin de l'essai, sortis de la scène de célébration pour rester là où le test les met.
	var libres := ["0-13", "0-14"]
	var ici: Vector3 = (view._actors[libres[0]].node as Node3D).position
	for k in 2:
		view._gestes.cast.erase(libres[k])
		view._actors[libres[k]].from = ici + Vector3(0.12 * k, 0.0, 0.0)
		view._actors[libres[k]].target = view._actors[libres[k]].from
	for k in 6: image_de_jeu(view, prepare[1])
	var avant: Dictionary = view._rejeu.capturer()
	var ecarts: float = (view._plancher._separations.get(libres[0], Vector3.ZERO) as Vector3).length() + (view._plancher._separations.get(libres[1], Vector3.ZERO) as Vector3).length()
	check(ecarts > 0.05, "Les deux joueurs serrés sont écartés avant le ralenti (%.3f m)" % ecarts)
	check(view.commencer_rejeu(Rejeu.VITESSE), "Joueurs serrés : le ralenti part")
	if abrege:
		view.finir_rejeu()
	var pas := 0
	while view.rejeu_actif() and pas < 600:
		view._process(STEP)
		pas += 1
	var remis := Rejeu.ecart(avant, view._rejeu.capturer())
	check(not view.rejeu_actif() and remis < 0.005, "Joueurs serrés : montrés comme avant quand le ralenti %s (écart %.3f m)" % ["est abrégé" if abrege else "finit", minf(remis, 999.0)])
	view.queue_free()
	await process_frame


## Sans enregistrement (temps fort sans essai, animations réduites), en vue de dessus : pas de ralenti.
func sans_enregistrement() -> void:
	fins = 0
	var prepare: Array = await preparer_essai(false)
	var view = prepare[0]
	check(not view.commencer_rejeu(Rejeu.VITESSE) and not view.rejeu_actif(), "Sans enregistrement demandé : aucun ralenti")
	view.queue_free()
	await process_frame
	prepare = await preparer_essai(true)
	view = prepare[0]
	view.set_camera("tactical")
	check(not view.commencer_rejeu(Rejeu.VITESSE), "Vue de dessus : aucun ralenti")
	check(fins == 0, "Aucune fin signalée sans ralenti")
	view.queue_free()
	await process_frame
