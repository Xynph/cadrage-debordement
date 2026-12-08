extends RefCounted
## Joueurs 3D v5 (25/11/2026, choix de Léo) : dix gabarits CC0 construits sur le squelette Quaternius
## (mêmes os, mêmes clips Man_*), 156 peaux sur un même dépliage, trois coupes à teinter.
## Gabarit choisi par le poste (slot 0..14 = n° 1..15) ; le moteur ne connaît ni la taille ni le poids
## des joueurs : chacun prend la taille de son gabarit (taille_m du manifeste). Apparence (peau, coupe)
## tirée de l'identifiant, stable d'un match à l'autre. Aucune règle ni décision sportive ici.
## Sans assets/match3d/joueurs/joueurs.json, la vue garde l'ancien athlète (match_athlete.gd).

const Athlete = preload("res://match_athlete.gd")
const DOSSIER := "res://assets/match3d/joueurs/"
const MANIFESTE := DOSSIER + "joueurs.json"
## Gabarit par poste, slot 0 = n° 1. Le n° 15 : ailier ou ouvreur selon l'identifiant.
const GABARIT_PAR_SLOT := ["prop-trapu", "prop-talon", "prop-grand", "lock-long", "lock-long",
	"flank-7", "flank-7", "flank-8", "back-demi", "back-ouvreur", "back-ailier", "back-centre",
	"back-centre", "back-ailier", ""]
const ARRIERE := ["back-ailier", "back-ouvreur"]
## Répartition des carnations (poids sur 100), toutes présentes ; teinte moyenne mesurée sur les peaux.
## Les règles des tenues (match_kit.gd) gardent Athlete.SKINS : chaque teinte ci-dessous en est à moins
## de 0,14 en RVB (contrôlé par tests/godot-match-joueurs-v5.gd).
const TEINTES := [["pale", 20], ["claire", 27], ["mate", 15], ["olive", 12], ["metisse", 10], ["foncee", 9], ["ebene", 7]]
const TEINTES_RVB := ["d9ab8f", "d3a080", "b17e60", "a27355", "774b32", "583625", "472c1f"]
## Crâne : cheveux sous une coupe, rasé, dégarni, chauve.
const CRANES := [["cheveux", 55], ["rase", 25], ["degarni", 10], ["chauve", 10]]
const COUPES := ["court", "dessus", "brosse"]
## Échelle de l'ancien athlète à 1,90 m (1,9 / 4,841 unités) : les paliers de locomotion
## (match_animations.gd) et les allures des clips d'origine sont calés dessus. Os des jambes au même
## endroit dans le squelette : la foulée d'un gabarit = son échelle / celle-ci.
const ECHELLE_REFERENCE := 1.9 / 4.841252
const TISSUS := ["Shirt2", "Shirt", "ShirtHoop", "Collar", "Pants", "Socks", "SockTurn", "Shoes", "Sole"]

static var _catalogue: Dictionary = {}
static var _lu := false
static var _scenes: Dictionary = {}
static var _textures: Dictionary = {}
static var _materiaux: Dictionary = {}


static func disponible() -> bool:
	return not catalogue().is_empty()


## Manifeste lu une fois. Il ne compte que si chaque gabarit qu'il nomme est une ressource importée :
## manifeste copié sans import Godot (ou GLB manquant), la vue garde l'ancien athlète, sans erreur
## de chargement.
static func catalogue() -> Dictionary:
	if not _lu:
		_lu = true
		if FileAccess.file_exists(MANIFESTE):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFESTE))
			if data is Dictionary and (data as Dictionary).get("profils") is Dictionary and (data as Dictionary).get("peaux") is Array and _gabarits_importes((data as Dictionary).profils):
				_catalogue = data
	return _catalogue


static func _fichier(profil: String, fiche: Dictionary) -> String:
	return DOSSIER + str(fiche.get("fichier", "joueur-" + profil + ".glb"))


static func _gabarits_importes(profils: Dictionary) -> bool:
	for profil: String in GABARIT_PAR_SLOT + ARRIERE:
		if not profil.is_empty() and not (profils.get(profil) is Dictionary and ResourceLoader.exists(_fichier(profil, profils[profil]), "PackedScene")):
			return false
	return true


static func _tirage(id: String, sel: String) -> int:
	return Athlete.stable_identity(id + ":" + sel)


static func _pondere(table: Array, valeur: int) -> String:
	var total := 0
	for ligne: Array in table:
		total += int(ligne[1])
	var t := valeur % total
	for ligne: Array in table:
		t -= int(ligne[1])
		if t < 0:
			return str(ligne[0])
	return str(table[-1][0])


## Gabarit d'un joueur selon son poste (slot hors 0..14 : arrière de ligne, ailier).
static func profil_pour(id: String, slot: int) -> String:
	if slot < 0 or slot >= GABARIT_PAR_SLOT.size():
		return "back-ailier"
	var profil: String = GABARIT_PAR_SLOT[slot]
	if profil.is_empty():
		profil = ARRIERE[_tirage(id, "arriere") % ARRIERE.size()]
	return profil


static func taille(profil: String) -> float:
	return float((catalogue().profils as Dictionary).get(profil, {}).get("taille_m", 1.85))


static func scene(profil: String) -> PackedScene:
	if not _scenes.has(profil):
		var fiche: Dictionary = (catalogue().profils as Dictionary).get(profil, {})
		var chemin := _fichier(profil, fiche)
		_scenes[profil] = load(chemin) as PackedScene if ResourceLoader.exists(chemin, "PackedScene") else null
	return _scenes[profil]


## Apparence stable : peau (teinte, couleur de cheveux, crâne, barbe) et coupe visible ("" si aucune).
static func apparence(id: String) -> Dictionary:
	var peaux: Array = catalogue().get("peaux", [])
	var teinte := _pondere(TEINTES, _tirage(id, "teinte"))
	var crane := _pondere(CRANES, _tirage(id, "crane"))
	var choix: Array = []
	for nom: String in peaux:
		if nom.begins_with("peau-" + teinte + "-") and nom.split("-")[3] == crane:
			choix.append(nom)
	if choix.is_empty():
		for nom: String in peaux:
			if nom.begins_with("peau-" + teinte + "-"):
				choix.append(nom)
	if choix.is_empty():
		choix = peaux
	var peau := str(choix[_tirage(id, "peau") % choix.size()])
	var parts := peau.get_basename().split("-")
	var cheveux: String = parts[2] if parts.size() > 2 else "noir"
	crane = parts[3] if parts.size() > 3 else "rase"
	var coupe: String = COUPES[_tirage(id, "coupe") % COUPES.size()] if crane == "cheveux" else ""
	var couleur := Color(str((catalogue().get("couleurs_cheveux", {}) as Dictionary).get(cheveux, "#2c1d14")))
	return {"peau": peau, "teinte": teinte, "cheveux": cheveux, "crane": crane,
		"barbe": int(parts[4]) if parts.size() > 4 else 0, "coupe": coupe, "couleur_cheveux": couleur}


## Transformation d'un nœud dans le repère d'un ancêtre (sans passer par l'arbre de scène).
static func _relatif(node: Node3D, origine: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != origine:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Hauteur de repos du corps (sans cheveux), dans le repère du modèle : le maillage skinné est lu par
## la liaison d'un os (les nœuds du GLB portent l'échelle ×100 de l'armature, pas le maillage).
static func bornes_corps(model: Node3D) -> AABB:
	var corps := model.find_child("Corps", true, false) as MeshInstance3D
	if corps == null:
		return AABB()
	var squelette := corps.get_node_or_null(corps.skeleton) as Skeleton3D
	if corps.skin == null or squelette == null or corps.skin.get_bind_count() == 0:
		return _relatif(corps, model) * corps.get_aabb()
	var os := squelette.find_bone(str(corps.skin.get_bind_name(0)))
	var liaison := _relatif(squelette, model) * squelette.get_bone_global_rest(os) * corps.skin.get_bind_pose(0)
	return liaison * corps.get_aabb()


## Met le modèle à la taille du joueur (mètres, pieds au sol) ; renvoie la foulée relative.
static func calibrer(model: Node3D, taille_m: float) -> float:
	var bornes := bornes_corps(model)
	if bornes.size.y <= 0.001:
		return 1.0
	var echelle := taille_m / bornes.size.y
	model.scale = Vector3.ONE * echelle
	model.position.y = -bornes.position.y * echelle
	return echelle / ECHELLE_REFERENCE


## Peau et coupe du joueur : une seule coupe visible au plus, teintée à la couleur de ses cheveux.
static func appliquer_apparence(model: Node3D, look: Dictionary) -> void:
	for coupe: String in COUPES:
		var cheveux := model.find_child("Cheveux_" + coupe, true, false) as MeshInstance3D
		if cheveux == null:
			continue
		cheveux.visible = coupe == look.coupe
		if cheveux.visible:
			var source := cheveux.mesh.surface_get_material(0)
			var cle := "cheveux|" + coupe + "|" + (look.couleur_cheveux as Color).to_html()
			if not _materiaux.has(cle):
				var m := (source.duplicate() if source is StandardMaterial3D else StandardMaterial3D.new()) as StandardMaterial3D
				m.albedo_color = look.couleur_cheveux
				m.roughness = 0.92
				_materiaux[cle] = m
			cheveux.set_surface_override_material(0, _materiaux[cle])
	var corps := model.find_child("Corps", true, false) as MeshInstance3D
	if corps == null:
		return
	for i in corps.mesh.get_surface_count():
		var source := corps.mesh.surface_get_material(i)
		if source == null or source.resource_name != "Skin":
			continue
		var cle := "peau|" + str(look.peau)
		# Peau non importée : la peau d'origine du gabarit reste.
		if _texture(str(look.peau)) == null:
			continue
		if not _materiaux.has(cle):
			var m := (source.duplicate() if source is StandardMaterial3D else StandardMaterial3D.new()) as StandardMaterial3D
			m.albedo_texture = _texture(str(look.peau))
			m.albedo_color = Color.WHITE
			m.roughness = 0.62
			_materiaux[cle] = m
		corps.set_surface_override_material(i, _materiaux[cle])


static func _texture(peau: String) -> Texture2D:
	if not _textures.has(peau):
		var chemin := DOSSIER + "peaux/" + peau
		_textures[peau] = load(chemin) as Texture2D if ResourceLoader.exists(chemin, "Texture2D") else null
	return _textures[peau]


## Couleur de chaque matériau de la tenue (mêmes règles que l'ancien shader athlete_kit).
static func couleurs_tenue(kit: Dictionary) -> Dictionary:
	var maillot: Color = kit.shirt
	var detail: Color = kit.detail
	return {"Shirt2": maillot, "ShirtHoop": maillot, "Shirt": maillot.darkened(0.16), "Collar": detail,
		"SockTurn": detail, "Pants": kit.get("shorts", Color("202b35")), "Socks": maillot,
		"Shoes": Color(0.032, 0.043, 0.048), "Sole": Color("d9d6cf")}


## Tenue du club : matériaux partagés par club (cache), peau et coupe gardées. Un maillot dessiné (clé `jeu`, club
## créé seulement) passe par le motif ; tout autre club garde exactement ses aplats.
static func habiller(model: Node3D, kit: Dictionary) -> void:
	if kit.get("jeu") is Dictionary and not (kit.jeu as Dictionary).is_empty() and _habiller_motif(model, kit):
		return
	var couleurs := couleurs_tenue(kit)
	var cle_kit := ""
	for nom: String in TISSUS:
		cle_kit += (couleurs[nom] as Color).to_html()
	var corps := model.find_child("Corps", true, false) as MeshInstance3D
	if corps == null:
		return
	# Corps passé par un maillot à motif : maillage d'origine rendu.
	if corps.has_meta("maillage_origine"):
		corps.mesh = corps.get_meta("maillage_origine")
		corps.remove_meta("maillage_origine")
	for i in corps.mesh.get_surface_count():
		var source := corps.mesh.surface_get_material(i)
		if source == null or not couleurs.has(source.resource_name):
			continue
		var cle := "tenue|" + cle_kit + "|" + source.resource_name
		if not _materiaux.has(cle):
			var m := (source.duplicate() if source is StandardMaterial3D else StandardMaterial3D.new()) as StandardMaterial3D
			m.albedo_color = couleurs[source.resource_name]
			m.albedo_texture = null
			# Matière : tissu mat (maille, short), chaussures un peu plus lisses.
			m.roughness = 0.5 if source.resource_name == "Shoes" else (0.7 if source.resource_name == "Sole" else 0.9)
			m.metallic = 0.0
			_materiaux[cle] = m
		corps.set_surface_override_material(i, _materiaux[cle])


## Arbitre (29/11/2026) : même corps v5 que les joueurs (gabarit de l'ouvreur, 1,82 m), peau stable
## tirée de « arbitre », tenue donnée. Rend le modèle ajouté sous `parent` et sa foulée relative
## (échelle du gabarit / échelle de référence), ou null si les joueurs v5 ne sont pas importés.
const PROFIL_ARBITRE := "back-ouvreur"
const TAILLE_ARBITRE := 1.82


static func creer_arbitre(parent: Node3D, tenue: Dictionary) -> Dictionary:
	if not disponible():
		return {}
	var gabarit := scene(PROFIL_ARBITRE)
	if gabarit == null:
		return {}
	var model := gabarit.instantiate() as Node3D
	parent.add_child(model)
	model.set_meta("athlete_id", "arbitre")
	model.set_meta("joueur_v5", PROFIL_ARBITRE)
	var foulee := calibrer(model, TAILLE_ARBITRE)
	appliquer_apparence(model, apparence("arbitre"))
	habiller(model, tenue)
	return {"model": model, "foulee": foulee}


static func vider_palette() -> void:
	for cle: String in _materiaux.keys():
		if cle.begins_with("tenue|") or cle.begins_with("motif|"):
			_materiaux.erase(cle)


# ================================================================ maillot à motif (club créé)
# 08/12/2026, lot 7 de « Créer mon club » : le jeu porté (ui/maillot.gd `tenues_du_match`) est dessiné par
# shaders/maillot_motif.gdshader sur le maillot, le short et les chaussettes ; col et revers en aplats ; chaussures
# inchangées. Le dépliage de texture du modèle existe, mais ses îlots se touchent (bas du maillot contre la ceinture
# du short, bandeau contre le torse) : une carte de texture y bave. Le motif suit donc la position de repos de chaque
# sommet, gardée dans un attribut du maillage (CUSTOM0) : une copie du corps par gabarit, faite une fois, seulement
# pour les joueurs du club créé.

const Maillot = preload("res://ui/maillot.gd")
const Blason = preload("res://ui/blason.gd")
const MOTIF_SHADER := "res://shaders/maillot_motif.gdshader"
## Hauteur rendue du blason posé sur la poitrine (px).
const BLASON_PX := 128
## Zones : surfaces qui partagent un même repère (torse : flancs à u = ±1, encolure à v = 1).
const ZONES_MOTIF := {"Shirt2": 0, "ShirtHoop": 0, "Shirt": 0, "Pants": 1, "Socks": 2}
const REFERENCES := [["Shirt2", "ShirtHoop"], ["Pants"], ["Socks"]]

static var _shader_motif: Shader
static var _maillages: Dictionary = {}


static func _index(liste: Array, cle: String) -> int:
	for i in liste.size():
		if liste[i][0] == cle:
			return i
	return 0


## Couleur du revers de chaussette selon le modèle (le revers est un aplat).
static func couleur_revers(jeu: Dictionary) -> Color:
	match str(jeu.chaussettes):
		"revers": return Color(str(jeu.c3))
		"bicolores": return Color(str(jeu.c2))
	return Color(str(jeu.c1))


## Cadre du blason sur le maillot de face (repère 300 × 330), mêmes repères que ui/maillot.gd `_poser_blason`.
static func cadre_blason(blason: Dictionary, position: String) -> Vector4:
	var centre := position == "centre"
	var cote := 50.0 if centre else 42.0
	var unite := cote / 224.0
	var b := Blason.normaliser(blason)
	var haut := -36.0 if int(b.etoiles) > 0 else 4.0
	var ruban := str(b.inscription) in ["ruban", "ruban_annee"] and not str(b.ruban).is_empty()
	var gauche := -12.0 if ruban else 4.0
	var largeur := 224.0 if ruban else 192.0
	var cx := 150.0 if centre else 196.0
	var cy := 96.0 if centre else 92.0
	return Vector4(cx + (gauche - 100.0) * unite, cy + (haut - 103.0) * unite, largeur * unite, (242.0 - haut) * unite)


static func _nom_surface(mesh: Mesh, i: int) -> String:
	var m := mesh.surface_get_material(i)
	return m.resource_name if m != null else ""


## Copie du corps d'un gabarit avec, par sommet, sa position de repos ramenée à sa zone (CUSTOM0) :
## x = u (côté, ±1 au flanc du torse), y = v (hauteur dans la zone, 0 en bas, 1 en haut), z = devant (> 0) ou dos,
## w = avancée sur la manche (1 au bout). Mêmes surfaces, matières, os et poids ; null si le maillage ne s'y prête pas.
static func maillage_motif(source: Mesh) -> ArrayMesh:
	if not source is ArrayMesh:
		return null
	var cle := source.get_instance_id()
	if _maillages.has(cle):
		return _maillages[cle]
	var tableaux: Array = []
	var noms: Array[String] = []
	for i in source.get_surface_count():
		tableaux.append(source.surface_get_arrays(i))
		noms.append(_nom_surface(source, i))
	var reperes: Array[AABB] = []
	for liste: Array in REFERENCES:
		var boite := AABB()
		var premier := true
		for i in noms.size():
			if noms[i] in liste:
				for p: Vector3 in (tableaux[i][Mesh.ARRAY_VERTEX] as PackedVector3Array):
					boite = AABB(p, Vector3.ZERO) if premier else boite.expand(p)
					premier = false
		if premier or boite.size.y <= 0.0001:
			_maillages[cle] = null
			return null
		reperes.append(boite)
	var demi := maxf(absf(reperes[0].position.x), absf(reperes[0].end.x))
	var bout := demi
	for i in noms.size():
		if noms[i] == "Shirt":
			for p: Vector3 in (tableaux[i][Mesh.ARRAY_VERTEX] as PackedVector3Array):
				bout = maxf(bout, absf(p.x))
	var copie := ArrayMesh.new()
	copie.blend_shape_mode = (source as ArrayMesh).blend_shape_mode
	for b in source.get_blend_shape_count():
		copie.add_blend_shape(source.get_blend_shape_name(b))
	for i in noms.size():
		var arrays: Array = tableaux[i]
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var repos := PackedFloat32Array()
		repos.resize(positions.size() * 4)
		var zone: int = ZONES_MOTIF.get(noms[i], -1)
		if zone >= 0:
			var boite: AABB = reperes[zone]
			var largeur := maxf(absf(boite.position.x), absf(boite.end.x)) if zone > 0 else demi
			var milieu := boite.get_center().z
			for k in positions.size():
				var p := positions[k]
				repos[k * 4] = p.x / largeur
				repos[k * 4 + 1] = (p.y - boite.position.y) / boite.size.y
				repos[k * 4 + 2] = (p.z - milieu) / maxf(0.0001, boite.size.z)
				repos[k * 4 + 3] = clampf((absf(p.x) - demi) / maxf(0.0001, bout - demi), 0.0, 1.0) if noms[i] == "Shirt" else 0.0
		arrays[Mesh.ARRAY_CUSTOM0] = repos
		var format := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var poids: Variant = arrays[Mesh.ARRAY_WEIGHTS]
		if poids is PackedFloat32Array and positions.size() > 0 and (poids as PackedFloat32Array).size() == positions.size() * 8:
			format |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		copie.add_surface_from_arrays(source.surface_get_primitive_type(i), arrays, source.surface_get_blend_shape_arrays(i), {}, format)
		copie.surface_set_material(i, source.surface_get_material(i))
		copie.surface_set_name(i, source.surface_get_name(i))
	copie.custom_aabb = (source as ArrayMesh).custom_aabb
	copie.shadow_mesh = (source as ArrayMesh).shadow_mesh
	_maillages[cle] = copie
	return copie


static func _habiller_motif(model: Node3D, kit: Dictionary) -> bool:
	var corps := model.find_child("Corps", true, false) as MeshInstance3D
	if corps == null:
		return false
	if _shader_motif == null:
		_shader_motif = load(MOTIF_SHADER) as Shader
		if _shader_motif == null:
			return false
	var origine: Mesh = corps.get_meta("maillage_origine") if corps.has_meta("maillage_origine") else corps.mesh
	var copie := maillage_motif(origine)
	if copie == null:
		return false
	if corps.mesh != copie:
		corps.set_meta("maillage_origine", origine)
		# Les matières déjà posées (peau, tenue) restent : même ordre des surfaces.
		var poses: Array[Material] = []
		for i in corps.mesh.get_surface_count():
			poses.append(corps.get_surface_override_material(i))
		corps.mesh = copie
		for i in poses.size():
			corps.set_surface_override_material(i, poses[i])
	var jeu := Maillot.normaliser(kit.jeu)
	var blason: Variant = kit.get("blason") if kit.get("blason") is Dictionary else null
	var cle_jeu := "motif|" + JSON.stringify([jeu, blason]) + "|"
	var couleurs := couleurs_tenue(kit)
	for i in corps.mesh.get_surface_count():
		var nom := _nom_surface(corps.mesh, i)
		if not couleurs.has(nom):
			continue
		if not _materiaux.has(cle_jeu + nom):
			_materiaux[cle_jeu + nom] = _matiere_motif(nom, corps.mesh.surface_get_material(i), jeu, blason, couleurs)
		corps.set_surface_override_material(i, _materiaux[cle_jeu + nom])
	return true


static func _matiere_motif(nom: String, source: Material, jeu: Dictionary, blason: Variant, couleurs: Dictionary) -> Material:
	var zone: int = ZONES_MOTIF.get(nom, -1)
	if zone < 0:
		var aplat: Color = couleurs[nom]
		if nom == "Collar":
			aplat = Color(str(jeu.c3))
		elif nom == "SockTurn":
			aplat = couleur_revers(jeu)
		var m := (source.duplicate() if source is StandardMaterial3D else StandardMaterial3D.new()) as StandardMaterial3D
		m.albedo_color = aplat
		m.albedo_texture = null
		m.roughness = 0.5 if nom == "Shoes" else (0.7 if nom == "Sole" else 0.9)
		m.metallic = 0.0
		return m
	var s := ShaderMaterial.new()
	s.shader = _shader_motif
	s.set_shader_parameter("zone", zone)
	s.set_shader_parameter("manche", nom == "Shirt")
	s.set_shader_parameter("manches", _index(Maillot.MANCHES, str(jeu.manches)))
	s.set_shader_parameter("motif", _index(Maillot.MOTIFS, str(jeu.motif)))
	s.set_shader_parameter("col", _index(Maillot.COLS, str(jeu.col)))
	s.set_shader_parameter("chaussettes", _index(Maillot.CHAUSSETTES, str(jeu.chaussettes)))
	for c: String in ["c1", "c2", "c3"]:
		s.set_shader_parameter(c, Color(str(jeu[c])))
	var short_ := Maillot.couleur_short(jeu)
	s.set_shader_parameter("teinte_short", Color(short_))
	s.set_shader_parameter("liseret_short", Color(str(jeu.c1 if short_ == jeu.c3 else jeu.c3)))
	var ecu: Texture2D = Blason.texture(blason, BLASON_PX) if blason is Dictionary and zone == 0 else null
	s.set_shader_parameter("avec_blason", ecu != null)
	if ecu != null:
		s.set_shader_parameter("blason", ecu)
		s.set_shader_parameter("cadre_blason", cadre_blason(blason, str(jeu.blason)))
	return s
