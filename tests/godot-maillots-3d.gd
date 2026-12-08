extends SceneTree
## Maillots à motifs des joueurs 3D (08/12/2026, lot 7 de « Créer mon club ») : match_joueur_v5.gd, match_kit.gd,
## match_view.gd, vestiaire (ui/contextual/rooms/locker_room.gd), shaders/maillot_motif.gdshader.
## - clubs existants strictement inchangés : tenues = Kit.resolve, aplats StandardMaterial3D, aucun shader, vestiaire uni ;
## - corps des dix gabarits : copie avec la position de repos par sommet (côté, hauteur, devant), original intact ;
## - club créé : même choix de tenue qu'au terrain 2D (ui/maillot.gd `tenues_du_match`), motif, couleurs, col, manches,
##   short, chaussettes et blason passés au shader ; col et revers en aplats ; adversaire existant changé comme en 2D ;
## - vestiaire du club créé : maillots dessinés dans les 23 casiers.
## Imprime MAILLOTS_3D {checks, failures}. Rendu graphique (CD_MAILLOTS3D_CAPTURES=<dossier>) : captures de près, vue
## match, vestiaire, et mesure du temps GPU (MAILLOTS_3D_PERF).
const JoueurV5 = preload("res://match_joueur_v5.gd")
const Kit = preload("res://match_kit.gd")
const Maillot = preload("res://ui/maillot.gd")
const View = preload("res://match_view.gd")
const RoomFactory = preload("res://ui/contextual/rooms/room_factory.gd")
const Terrain2D = preload("res://ui/contextual/match_terrain_2d.gd")
const SHADER := "res://shaders/maillot_motif.gdshader"
const MORVELLE := {"forme": "moderne", "partition": "chevron", "c1": "#13264d", "c2": "#c8202f", "c3": "#f4f1e8", "embleme": "ballon",
	"inscription": "ruban_annee", "contour": "double", "etoiles": 2, "ruban": "Morvelle XV", "initiales": "MXV", "annee": "1907"}
const DOM := {"motif": "cerceaux", "c1": "#13264d", "c2": "#c8202f", "c3": "#f4f1e8", "col": "polo", "manches": "corps", "short": "c3", "chaussettes": "cerclees", "blason": "coeur"}
const EXT := {"motif": "chevron", "c1": "#f4f1e8", "c2": "#13264d", "c3": "#c8202f", "col": "rond", "manches": "c2", "short": "c1", "chaussettes": "revers", "blason": "centre"}
const ALT := {"motif": "echarpe", "c1": "#111315", "c2": "#c8202f", "c3": "#d9a52b", "col": "v", "manches": "c3", "short": "noir", "chaussettes": "bicolores", "blason": "coeur"}
const PROFILS := ["prop-trapu", "prop-grand", "prop-talon", "lock-long", "flank-7", "flank-8", "back-demi", "back-ouvreur", "back-centre", "back-ailier"]
const MOTIF_SURFACES := ["Shirt2", "ShirtHoop", "Shirt", "Pants", "Socks"]

var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_MAILLOTS3D_CAPTURES")


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)


func paire(a: String, b: String) -> Array[Color]:
	return [Color(a), Color(b)]


func graphique() -> bool:
	return DisplayServer.get_name() != "headless"


func club_cree(dom: Dictionary = DOM, ext: Dictionary = EXT, alt: Dictionary = ALT) -> Dictionary:
	return {"color": "#13264d", "presentation": {"name": "Morvelle XV", "abbr": "MXV", "color": "#13264d", "color2": "#c8202f",
		"slug": "cree-29", "blason": MORVELLE, "maillots": {"domicile": dom, "exterieur": ext, "alternatif": alt, "nomDos": "", "numero": 10}}}


func scene_joueurs(cle: String) -> Dictionary:
	var players: Array = []
	for side in 2:
		for slot in 15:
			players.append({"id": "m3d_%d_%d" % [side, slot], "side": side, "slot": slot, "featured": side == 0 and slot == 0,
				"x": 34.0 + side * 21.0 + (slot % 3) * 2.5, "y": 7.0 + slot * 4.0})
	return {"key": cle, "kind": "carry", "possession": 0, "players": players, "ball": {"x": 51.0, "y": 35.0}}


func vue(teams: Array, taille := Vector2i(640, 360)) -> Array:
	var viewport := SubViewport.new()
	viewport.size = taille
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var view: NativeMatchView = View.new()
	viewport.add_child(view)
	view.set_process(false)
	view.apply_frame({"paused": true, "scene": scene_joueurs("a"), "teams": teams})
	view._process(1.0)
	return [viewport, view]


func liberer(pair: Array) -> void:
	root.remove_child(pair[0])
	pair[0].free()


func surfaces(model: Node3D) -> Dictionary:
	var sortie := {}
	var corps := model.find_child("Corps", true, false) as MeshInstance3D
	for i in corps.mesh.get_surface_count():
		sortie[corps.mesh.surface_get_material(i).resource_name] = corps.get_surface_override_material(i)
	return sortie


# ---------------------------------------------------------------- clubs existants

func clubs_existants() -> void:
	var couleurs_catalogue: Array[Color] = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/clubs.json"))
	var clubs: Array = data.get("clubs", data) if data is Dictionary else (data if data is Array else [])
	for club: Variant in clubs:
		if club is Dictionary and Color.html_is_valid(str(club.get("color", ""))):
			couleurs_catalogue.append(Color(str(club.color)))
	check(couleurs_catalogue.size() >= 20, "Catalogue des clubs lu : %d couleurs" % couleurs_catalogue.size())
	var ecarts := 0
	for a in couleurs_catalogue.size():
		for b in [0, 7, 13, a]:
			if b >= couleurs_catalogue.size(): continue
			var paire: Array[Color] = [couleurs_catalogue[a], couleurs_catalogue[b]]
			var teams := [{"color": paire[0].to_html(false)}, {"presentation": {"color": paire[1].to_html(false)}}]
			if Kit.resolve_clubs(paire, teams) != Kit.resolve(paire): ecarts += 1
			if not Kit.cle_maillots(teams).is_empty(): ecarts += 1
	check(ecarts == 0, "Clubs existants : tenues identiques à Kit.resolve (%d écarts)" % ecarts)
	var pair := vue([{"color": "#a12f41"}, {"color": "#5a92bd"}])
	var view: NativeMatchView = pair[1]
	check(view._equipes.is_empty() and view._kits == Kit.resolve(paire("a12f41", "5a92bd")), "Vue : tenues existantes par Kit.resolve")
	var shaders := 0
	var aplats_faux := 0
	for entry: Dictionary in view._actors.values():
		var attendu := JoueurV5.couleurs_tenue(view._kits[entry.side])
		var corps := (entry.model as Node3D).find_child("Corps", true, false) as MeshInstance3D
		if corps.has_meta("maillage_origine") or corps.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0 != 0: shaders += 1
		for nom: String in surfaces(entry.model):
			var m: Variant = surfaces(entry.model)[nom]
			if m is ShaderMaterial: shaders += 1
			if attendu.has(nom) and not (m is StandardMaterial3D and (m as StandardMaterial3D).albedo_color.is_equal_approx(attendu[nom]) and (m as StandardMaterial3D).albedo_texture == null):
				aplats_faux += 1
	check(view._actors.size() == 30, "30 joueurs : %d" % view._actors.size())
	check(shaders == 0, "Clubs existants : aucun maillot à motif (%d)" % shaders)
	check(aplats_faux == 0, "Clubs existants : aplats d'avant (%d écarts)" % aplats_faux)
	liberer(pair)
	var salle := RoomFactory.build("locker", {"color": "#a12f41", "name": "Club existant"})
	root.add_child(salle)
	check(salle.find_children("Maillot dessine", "", true, false).is_empty(), "Vestiaire d'un club existant : maillots unis d'avant")
	salle.queue_free()


# ---------------------------------------------------------------- corps à motif des gabarits

func correlation(paires: Array) -> float:
	var ma := 0.0
	var mb := 0.0
	for h: Array in paires:
		ma += h[0]
		mb += h[1]
	ma /= maxf(1.0, paires.size())
	mb /= maxf(1.0, paires.size())
	var cov := 0.0
	var va := 0.0
	var vb := 0.0
	for h: Array in paires:
		cov += (h[0] - ma) * (h[1] - mb)
		va += (h[0] - ma) * (h[0] - ma)
		vb += (h[1] - mb) * (h[1] - mb)
	return cov / maxf(0.000001, sqrt(va * vb))


## Copie du corps de chaque gabarit : mêmes surfaces et sommets, position de repos (CUSTOM0) conforme ; original intact.
func maillages() -> void:
	for profil: String in PROFILS:
		var gabarit := JoueurV5.scene(profil)
		check(gabarit != null, "Gabarit " + profil)
		if gabarit == null: continue
		var model := gabarit.instantiate() as Node3D
		var corps := model.find_child("Corps", true, false) as MeshInstance3D
		var source := corps.mesh
		var copie := JoueurV5.maillage_motif(source)
		check(copie != null and copie == JoueurV5.maillage_motif(source), profil + " : copie du corps faite une fois")
		if copie == null:
			model.free()
			continue
		check(copie.get_surface_count() == source.get_surface_count(), profil + " : mêmes surfaces")
		var cote := [0, 0]
		var face := [0, 0]
		var hors := 0
		var manche_max := 0.0
		var hauteurs := {"Shirt2": [], "Pants": [], "Socks": []}
		for i in source.get_surface_count():
			var nom := JoueurV5._nom_surface(source, i)
			check(JoueurV5._nom_surface(copie, i) == nom, "%s : surface %d %s" % [profil, i, nom])
			check(source.surface_get_format(i) & Mesh.ARRAY_FORMAT_CUSTOM0 == 0, "%s · %s : maillage d'origine sans attribut ajouté" % [profil, nom])
			check(copie.surface_get_format(i) & Mesh.ARRAY_FORMAT_CUSTOM0 != 0, "%s · %s : position de repos dans la copie" % [profil, nom])
			var a := copie.surface_get_arrays(i)
			var b := source.surface_get_arrays(i)
			var positions: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			check(positions.size() == (b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() and a[Mesh.ARRAY_BONES] == b[Mesh.ARRAY_BONES],
				"%s · %s : mêmes sommets et mêmes os" % [profil, nom])
			if not hauteurs.has(nom) and nom != "Shirt": continue
			var repos: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
			var zmin := INF
			var zmax := -INF
			for p: Vector3 in positions:
				zmin = minf(zmin, p.z)
				zmax = maxf(zmax, p.z)
			for k in positions.size():
				var r := Vector4(repos[k * 4], repos[k * 4 + 1], repos[k * 4 + 2], repos[k * 4 + 3])
				if r.y < -0.001 or r.y > 1.001: hors += 1
				if nom == "Shirt":
					manche_max = maxf(manche_max, r.w)
					continue
				if nom == "Shirt2":
					if absf(positions[k].x) > 0.05:
						cote[1] += 1
						if signf(r.x) == signf(positions[k].x) and absf(r.x) <= 1.001: cote[0] += 1
					if absf(positions[k].z - (zmin + zmax) / 2.0) > 0.05:
						face[1] += 1
						if (r.z > 0.0) == (positions[k].z > (zmin + zmax) / 2.0): face[0] += 1
				(hauteurs[nom] as Array).append([positions[k].y, r.y])
		check(cote[1] > 50 and cote[0] == cote[1], "%s : côté du motif (%d/%d)" % [profil, cote[0], cote[1]])
		check(face[1] > 50 and face[0] >= face[1] * 0.98, "%s : devant/dos (%d/%d)" % [profil, face[0], face[1]])
		check(hors == 0, "%s : hauteurs dans leur zone (%d hors)" % [profil, hors])
		check(is_equal_approx(manche_max, 1.0), "%s : bout de manche repéré (%.3f)" % [profil, manche_max])
		for nom: String in hauteurs:
			var r := correlation(hauteurs[nom])
			check(r > 0.999, "%s · %s : hauteur du motif = hauteur réelle (r = %.4f)" % [profil, nom, r])
		model.free()


# ---------------------------------------------------------------- club créé

func matiere_conforme(m: Variant, jeu: Dictionary, nom: String, contexte: String) -> void:
	var j := Maillot.normaliser(jeu)
	if nom in MOTIF_SURFACES:
		var s := m as ShaderMaterial
		check(s != null and s.shader != null and s.shader.resource_path == SHADER, contexte + " · " + nom + " : maillot à motif")
		if s == null: return
		check(s.get_shader_parameter("motif") == JoueurV5._index(Maillot.MOTIFS, j.motif), contexte + " · motif " + j.motif)
		check(s.get_shader_parameter("col") == JoueurV5._index(Maillot.COLS, j.col), contexte + " · col " + j.col)
		check(s.get_shader_parameter("manches") == JoueurV5._index(Maillot.MANCHES, j.manches), contexte + " · manches " + j.manches)
		check(s.get_shader_parameter("chaussettes") == JoueurV5._index(Maillot.CHAUSSETTES, j.chaussettes), contexte + " · chaussettes " + j.chaussettes)
		for c: String in ["c1", "c2", "c3"]:
			check((s.get_shader_parameter(c) as Color).is_equal_approx(Color(str(j[c]))), contexte + " · " + c)
		check((s.get_shader_parameter("teinte_short") as Color).is_equal_approx(Color(Maillot.couleur_short(j))), contexte + " · short " + j.short)
		check(s.get_shader_parameter("manche") == (nom == "Shirt"), contexte + " · manche sur Shirt seulement")
		var zone: int = {"Pants": 1, "Socks": 2}.get(nom, 0)
		check(s.get_shader_parameter("zone") == zone, contexte + " · zone de " + nom)
		check(s.get_shader_parameter("avec_blason") == (zone == 0), contexte + " · blason sur le maillot seulement")
	elif nom == "Collar":
		check(m is StandardMaterial3D and (m as StandardMaterial3D).albedo_color.is_equal_approx(Color(str(j.c3))), contexte + " · col couleur du col")
	elif nom == "SockTurn":
		check(m is StandardMaterial3D and (m as StandardMaterial3D).albedo_color.is_equal_approx(JoueurV5.couleur_revers(j)), contexte + " · revers " + j.chaussettes)


func club_cree_en_match() -> void:
	# Chez lui, face à une couleur proche (bleu nuit) puis lointaine (jaune).
	for adverse: String in ["#162a52", "#e6c229"]:
		var teams := [club_cree(), {"color": adverse}]
		var couleurs: Array[Color] = [Color("13264d"), Color(adverse)]
		var choix := Maillot.tenues_du_match(teams, couleurs)
		var pair := vue(teams)
		var view: NativeMatchView = pair[1]
		check(str(view._kits[0].get("cle", "")) == "domicile", "Chez lui : domicile")
		var attendu: Color = Kit._away_fallback(Color("13264d")) if choix[1].change else Kit.skin_safe(Color(adverse))
		check(view._kits[1].shirt == attendu and not view._kits[1].has("jeu"), "Adversaire %s : change comme en 2D (%s)" % [adverse, choix[1].change])
		for entry: Dictionary in view._actors.values():
			var mats := surfaces(entry.model)
			var corps := (entry.model as Node3D).find_child("Corps", true, false) as MeshInstance3D
			check((entry.side == 0) == (corps.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0 != 0), "Corps à motif pour le club créé seulement · " + str(entry.profil))
			if entry.side == 0:
				for nom: String in mats: matiere_conforme(mats[nom], DOM, nom, "Domicile " + str(entry.profil))
			else:
				for nom: String in mats:
					check(not mats[nom] is ShaderMaterial, "Adversaire existant sans motif · " + nom)
		check(view.alternative_kit_colors().is_empty() != bool(choix[1].change), "Pastilles de tenue %s" % adverse)
		liberer(pair)
	# En déplacement : son domicile s'il se distingue, sinon extérieur, sinon alternatif (même règle qu'en 2D).
	for hote: String in ["#e6c229", "#14284f"]:
		var teams := [{"color": hote}, club_cree()]
		var couleurs: Array[Color] = [Color(hote), Color("13264d")]
		var choix := Maillot.tenues_du_match(teams, couleurs)
		var pair := vue(teams)
		var view: NativeMatchView = pair[1]
		check(str(view._kits[1].get("cle", "")) == str(choix[1].cle), "Déplacement chez %s : %s (2D : %s)" % [hote, view._kits[1].get("cle"), choix[1].cle])
		check(view._kits[0] == Kit.resolve(couleurs)[0], "Hôte existant inchangé chez lui")
		var jeu: Dictionary = {"domicile": DOM, "exterieur": EXT, "alternatif": ALT}[str(choix[1].cle)]
		for entry: Dictionary in view._actors.values():
			if entry.side == 1:
				var mats := surfaces(entry.model)
				for nom: String in mats: matiere_conforme(mats[nom], jeu, nom, "Déplacement " + str(choix[1].cle))
		liberer(pair)
	check(Maillot.tenues_du_match([{"color": "#14284f"}, club_cree()], paire("14284f", "13264d"))[1].cle != "domicile",
		"Cas de test : le domicile se confond bien avec un hôte bleu nuit")
	# Toutes les valeurs du contrat donnent une matière conforme (sur un gabarit).
	var gabarit := JoueurV5.scene("flank-7").instantiate() as Node3D
	root.add_child(gabarit)
	gabarit.set_meta("joueur_v5", "flank-7")
	var jeux: Array = []
	for motif: Array in Maillot.MOTIFS: jeux.append(DOM.merged({"motif": motif[0]}, true))
	for col: Array in Maillot.COLS: jeux.append(DOM.merged({"col": col[0]}, true))
	for manches: Array in Maillot.MANCHES: jeux.append(DOM.merged({"manches": manches[0]}, true))
	for short_: Array in Maillot.SHORTS: jeux.append(DOM.merged({"short": short_[0]}, true))
	for bas: Array in Maillot.CHAUSSETTES: jeux.append(DOM.merged({"chaussettes": bas[0]}, true))
	for jeu: Dictionary in jeux:
		var kit := Kit.resolve_choix(paire("13264d", "e6c229"), [{"jeu": Maillot.normaliser(jeu), "cle": "domicile", "change": false}, {"jeu": {}, "cle": "", "change": false}], [MORVELLE, null])[0]
		JoueurV5.habiller(gabarit, kit)
		var mats := surfaces(gabarit)
		for nom: String in mats: matiere_conforme(mats[nom], jeu, nom, "Valeur " + JSON.stringify(jeu))
	var cadre := JoueurV5.cadre_blason(MORVELLE, "coeur")
	check(cadre.x > 150.0 and cadre.x + cadre.z < 236.0 and cadre.y > 40.0, "Blason au cœur, côté gauche du joueur : %s" % cadre)
	# Revenir à un club existant rend les aplats.
	JoueurV5.habiller(gabarit, Kit.resolve(paire("a12f41", "5a92bd"))[0])
	var aplats := surfaces(gabarit)
	check(aplats.Shirt2 is StandardMaterial3D and (aplats.Shirt2 as StandardMaterial3D).albedo_color.is_equal_approx(Color("a12f41")), "Retour aux aplats d'un club existant")
	var corps_rendu := gabarit.find_child("Corps", true, false) as MeshInstance3D
	check(not corps_rendu.has_meta("maillage_origine") and corps_rendu.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0 == 0, "Retour au corps d'origine")
	gabarit.queue_free()
	# Vestiaire du club créé : 23 maillots dessinés (domicile, de dos avec le numéro du casier).
	var salle := RoomFactory.build("locker", club_cree())
	root.add_child(salle)
	var dessines := salle.find_children("Maillot dessine", "", true, false)
	check(dessines.size() == 23, "Vestiaire du club créé : 23 maillots dessinés (%d)" % dessines.size())
	if not dessines.is_empty():
		var m := (dessines[0] as MeshInstance3D).material_override as StandardMaterial3D
		check(m != null and m.albedo_texture != null, "Vestiaire : maillot texturé")
	salle.queue_free()


## Club créé uni (domicile `couleur`, extérieur blanc, alternatif noir).
func club_uni(couleur: String) -> Dictionary:
	return couleur_club(club_cree(DOM.merged({"motif": "uni", "c1": couleur}, true), EXT.merged({"motif": "uni", "c1": Maillot.BLANC}, true),
		ALT.merged({"motif": "uni", "c1": Maillot.NOIR}, true)), couleur)


func couleur_club(club: Dictionary, couleur: String) -> Dictionary:
	club.color = couleur
	club.presentation.color = couleur
	return club


## Teintes réellement portées en 3D : le jeu dessiné du club créé, l'aplat (skin_safe) d'un club existant.
func portees(kit: Dictionary) -> Array[Color]:
	if kit.has("jeu"): return Maillot.dominantes(kit.jeu)
	var aplat: Array[Color] = [kit.shirt]
	return aplat


## Teintes portées au terrain 2D (ui/contextual/match_terrain_2d.gd `regler_equipes`, couleurs brutes des clubs).
func portees_2d(teams: Array) -> Array:
	var terrain: Control = Terrain2D.new()
	terrain.regler_equipes(teams)
	var sortie := []
	for cote in 2:
		var teintes: Array[Color] = [terrain.couleurs[cote]]
		if not (terrain.tenues[cote] as Dictionary).is_empty(): teintes = Maillot.dominantes(terrain.tenues[cote])
		sortie.append(teintes)
	terrain.free()
	return sortie


## Les deux tenues portées se distinguent (critère strict : `Maillot.se_confondent`), chez lui et en déplacement, en 3D
## (couleurs skin_safe des clubs existants) et au terrain 2D.
func lisibles(cree: Dictionary, nom: String, adverse: Color) -> Array[String]:
	var confusions: Array[String] = []
	for chez_lui: bool in [true, false]:
		var teams := [cree, {"color": "#" + adverse.to_html(false)}] if chez_lui else [{"color": "#" + adverse.to_html(false)}, cree]
		var couleurs: Array[Color] = [Color(str(cree.color)), adverse]
		if not chez_lui: couleurs.reverse()
		var kits := Kit.resolve_clubs(couleurs, teams)
		var lieu := "reçoit" if chez_lui else "chez"
		if Maillot.se_confondent(portees(kits[0]), portees(kits[1])):
			confusions.append("3D %s %s #%s" % [nom, lieu, adverse.to_html(false)])
		var deux_d := portees_2d(teams)
		if Maillot.se_confondent(deux_d[0], deux_d[1]):
			confusions.append("2D %s %s #%s" % [nom, lieu, adverse.to_html(false)])
	return confusions


## Couleurs des clubs du jeu : le monde (data/world/catalogue.json, 58 clubs) et le catalogue du match (assets/clubs.json).
func couleurs_du_jeu() -> Array[Color]:
	var sortie: Array[Color] = []
	for chemin: String in [ProjectSettings.globalize_path("res://").path_join("../../data/world/catalogue.json"), "res://assets/clubs.json"]:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		var clubs: Array = data.get("clubs", []) if data is Dictionary else (data if data is Array else [])
		for club: Variant in clubs:
			if club is Dictionary and Color.html_is_valid(str(club.get("color", ""))) and not sortie.has(Color(str(club.color))):
				sortie.append(Color(str(club.color)))
	return sortie


## Teinte du maillot porté par chaque camp dans la vue 3D (premier joueur de chaque camp).
func teintes_vue(view: NativeMatchView) -> Array:
	var sortie := [null, null]
	for entry: Dictionary in view._actors.values():
		if sortie[entry.side] != null: continue
		var mats := surfaces(entry.model)
		sortie[entry.side] = (mats.Shirt2 as ShaderMaterial).get_shader_parameter("c1") if mats.Shirt2 is ShaderMaterial else (mats.Shirt2 as StandardMaterial3D).albedo_color
	return sortie


func tenues_lisibles() -> void:
	# Cas relevés le 08/12 : rouge uni contre Dax, Aurillac, Lyon ; jaune contre Nevers ; bordeaux contre Bordeaux-Bègles ;
	# plus bordeaux/#844b46 et orange/#aa8746. Vérifiés dans la vraie vue 3D, chez lui et en déplacement.
	for cas: Array in [["#c8202f", "#d45054"], ["#c8202f", "#cf4a51"], ["#c8202f", "#d1494c"], ["#f4cd1e", "#d3bb4c"], ["#741a2b", "#823752"],
			["#741a2b", "#844b46"], ["#ec7420", "#aa8746"]]:
		var confusions := lisibles(club_uni(cas[0]), cas[0], Color(cas[1]))
		check(confusions.is_empty(), "%s contre %s : tenues distinctes %s" % [cas[0], cas[1], confusions])
		for chez_lui: bool in [true, false]:
			var teams := [club_uni(cas[0]), {"color": cas[1]}] if chez_lui else [{"color": cas[1]}, club_uni(cas[0])]
			var pair := vue(teams)
			var teintes := teintes_vue(pair[1])
			var a: Array[Color] = [teintes[0]]
			var b: Array[Color] = [teintes[1]]
			check(not Maillot.se_confondent(a, b), "Vue 3D : %s %s %s, deux tenues distinctes (#%s / #%s)" % [cas[0], "reçoit" if chez_lui else "chez", cas[1], a[0].to_html(false), b[0].to_html(false)])
			if not chez_lui:
				check(str((pair[1] as NativeMatchView)._kits[1].cle) != "domicile", "%s chez %s : change de jeu" % [cas[0], cas[1]])
			liberer(pair)
	# Maillot à motif chez lui (cerceaux rouge et blanc) : l'adversaire qui change ne prend pas la teinte des cerceaux.
	var cerceaux := couleur_club(club_cree(DOM.merged({"c1": "#c8202f", "c2": "#f4f1e8", "c3": "#111315"}, true)), "#c8202f")
	var kits := Kit.resolve_clubs(paire("c8202f", "d45054"), [cerceaux, {"color": "#d45054"}])
	check(not Maillot.se_confondent(portees(kits[0]), portees(kits[1])), "Cerceaux rouge et blanc contre Dax : adversaire en #%s" % (kits[1].shirt as Color).to_html(false))
	var deux_d := portees_2d([cerceaux, {"color": "#d45054"}])
	check(not Maillot.se_confondent(deux_d[0], deux_d[1]), "Cerceaux rouge et blanc contre Dax au 2D : adversaire en #%s" % (deux_d[1][0] as Color).to_html(false))
	# Balayage : chaque teinte unie de la palette contre chaque couleur de club du jeu, 3D et 2D.
	var couleurs := couleurs_du_jeu()
	check(couleurs.size() >= 37, "Couleurs des clubs du jeu lues : %d" % couleurs.size())
	var confusions: Array[String] = []
	for teinte: Array in Maillot.Blason.PALETTE:
		var cree := club_uni(str(teinte[1]))
		for adverse: Color in couleurs:
			confusions.append_array(lisibles(cree, str(teinte[0]), adverse))
	check(confusions.is_empty(), "Palette unie × clubs du jeu : %d tenues confondues %s" % [confusions.size(), confusions.slice(0, 16)])


# ---------------------------------------------------------------- rendu (captures, mesure)

func enregistrer(viewport: SubViewport, nom: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(capture_dir)
	image.save_png(capture_dir.path_join(nom + ".png"))
	print("CAPTURE ", capture_dir.path_join(nom + ".png"))


## Caméra de côté qui cadre les deux équipes.
func camera_deux(view: NativeMatchView) -> Camera3D:
	var centres := [Vector3.ZERO, Vector3.ZERO]
	for entry: Dictionary in view._actors.values():
		centres[entry.side] += (entry.model as Node3D).global_position / 15.0
	var milieu: Vector3 = (centres[0] + centres[1]) / 2.0
	var d: Vector3 = centres[1] - centres[0]
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.global_position = milieu + Vector3(-d.z, 0, d.x).normalized() * 30.0 + Vector3.UP * 12.0
	camera.look_at(milieu, Vector3.UP)
	camera.current = true
	return camera


## Caméra devant (ou derrière) un joueur, à hauteur de poitrine.
func camera_pres(view: NativeMatchView, id: String, dos: bool, distance := 2.4) -> Camera3D:
	var entry: Dictionary = view._actors[id]
	var model: Node3D = entry.model
	var avant := (model.global_transform.basis * Vector3(0, 0, 1)).normalized()
	avant.y = 0.0
	avant = avant.normalized() * (-1.0 if dos else 1.0)
	var cible := model.global_position + Vector3(0, 1.15, 0)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 40.0
	camera.global_position = cible + avant * distance + Vector3(0, 0.15, 0)
	camera.look_at(cible)
	camera.current = true
	return camera


func temps_gpu(viewport: SubViewport, images := 90) -> float:
	var rid := viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in 10: await RenderingServer.frame_post_draw
	var total := 0.0
	for i in images:
		await RenderingServer.frame_post_draw
		total += RenderingServer.viewport_get_measured_render_time_gpu(rid) + RenderingServer.viewport_get_measured_render_time_cpu(rid)
	return total / images


func rendu() -> void:
	# De près : domicile, extérieur, alternatif, puis motifs variés, de face et de dos.
	var essais := {"domicile": DOM, "exterieur": EXT, "alternatif": ALT,
		"rayures": DOM.merged({"motif": "rayures", "col": "v"}, true), "quartiers": EXT.merged({"motif": "quartiers", "manches": "corps"}, true),
		"damier": DOM.merged({"motif": "damier", "c2": "#f4f1e8", "c3": "#c8202f"}, true), "degrade": ALT.merged({"motif": "degrade", "manches": "corps"}, true),
		"demi": DOM.merged({"motif": "demi", "c2": "#2f8f4e"}, true), "empiecement": EXT.merged({"motif": "empiecement", "manches": "corps"}, true)}
	for nom: String in essais:
		var pair := vue([club_cree(essais[nom]), {"color": "#e6c229"}], Vector2i(900, 900))
		var view: NativeMatchView = pair[1]
		for dos: bool in [false, true]:
			var camera := camera_pres(view, "m3d_0_5", dos)
			await enregistrer(pair[0], "pres-%s-%s" % [nom, "dos" if dos else "face"])
			camera.queue_free()
		liberer(pair)
	# Vue match (caméra du match) : club créé chez lui puis en déplacement.
	for cas: Array in [["domicile", [club_cree(), {"color": "#e6c229"}]], ["deplacement", [{"color": "#14284f"}, club_cree()]],
			["rouge-domicile", [club_uni("#c8202f"), {"color": "#d45054"}]], ["rouge-deplacement", [{"color": "#d45054"}, club_uni("#c8202f")]]]:
		var pair := vue(cas[1], Vector2i(1600, 900))
		await enregistrer(pair[0], "match-" + cas[0])
		var view: NativeMatchView = pair[1]
		var camera := camera_pres(view, "m3d_%d_8" % (0 if str(cas[0]).ends_with("domicile") else 1), false, 6.0)
		await enregistrer(pair[0], "match-%s-rapproche" % cas[0])
		camera.queue_free()
		if str(cas[0]).begins_with("rouge"):
			camera = camera_deux(view)
			await enregistrer(pair[0], "match-%s-deux-equipes" % cas[0])
			camera.queue_free()
		liberer(pair)
	# Cas relevés le 08/12 (couleurs de clubs du monde), deux équipes cadrées, chez lui puis en déplacement.
	for cas: Array in [["rouge-aurillac", "#c8202f", "#cf4a51"], ["rouge-lyon", "#c8202f", "#d1494c"], ["jaune-nevers", "#f4cd1e", "#d3bb4c"],
			["bordeaux-bordeaux", "#741a2b", "#823752"]]:
		for chez_lui: bool in [true, false]:
			var teams := [club_uni(cas[1]), {"color": cas[2]}] if chez_lui else [{"color": cas[2]}, club_uni(cas[1])]
			var pair := vue(teams, Vector2i(1200, 675))
			var camera := camera_deux(pair[1])
			await enregistrer(pair[0], "match-%s-%s" % [cas[0], "domicile" if chez_lui else "deplacement"])
			camera.queue_free()
			liberer(pair)
	# Vestiaire.
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(RoomFactory.build("locker", club_cree()))
	await enregistrer(vp, "vestiaire-club-cree")
	root.remove_child(vp)
	vp.free()
	# Mesure : même scène (30 joueurs, caméra du match), deux clubs existants puis club créé.
	var mesures := {}
	for cas: Array in [["existants", [{"color": "#a12f41"}, {"color": "#5a92bd"}]], ["club_cree", [club_cree(), {"color": "#5a92bd"}]],
			["existants_2", [{"color": "#a12f41"}, {"color": "#5a92bd"}]], ["club_cree_2", [club_cree(), {"color": "#5a92bd"}]]]:
		var pair := vue(cas[1], Vector2i(1920, 1080))
		var view: NativeMatchView = pair[1]
		var camera := camera_pres(view, "m3d_0_5", false, 9.0)
		mesures[cas[0]] = snappedf(await temps_gpu(pair[0]), 0.001)
		camera.queue_free()
		liberer(pair)
	print("MAILLOTS_3D_PERF ", JSON.stringify(mesures))


func run() -> void:
	check(JoueurV5.disponible(), "Joueurs v5 importés")
	clubs_existants()
	maillages()
	club_cree_en_match()
	tenues_lisibles()
	if graphique() and not capture_dir.is_empty():
		await rendu()
	print("MAILLOTS_3D ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
