extends SubViewportContainer
## Haie d'honneur d'un joueur marquant qui raccroche (hommage_retraite.gd) : ses coéquipiers du jour, sur deux rangs, l'applaudissent
## pendant qu'il remonte la haie, projecteurs de face. Mêmes corps, mêmes clips et mêmes tenues que le match 3D (match_joueur_v5.gd).
## Présentation seule. Toute l'image dépend du seul `temps` (`aller`) ; les joueurs sont posés deux par image (`avancer`), écran noir.
const JoueurV5 = preload("res://match_joueur_v5.gd")
const Kit = preload("res://match_kit.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Maillot = preload("res://ui/maillot.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const PELOUSE := preload("res://shaders/haie_pelouse.gdshader")
const TRIBUNE := preload("res://shaders/haie_tribune.gdshader")
const LUEUR := preload("res://shaders/haie_lueur.gdshader")

const DUREE := 6.4
const PAIRES := 8
const ECART := 1.02
const COULOIR := 1.55
const ALLURE := 1.15
## Trois façons de la filmer : derrière lui, depuis le rang, face à lui. Une par scène, à tour de rôle.
const PLANS := 3

var plan := 0
var _monde := Node3D.new()
var _vue := SubViewport.new()
var _camera := Camera3D.new()
var _attente: Array = []
var _haie: Array = []
var _heros: Dictionary = {}
var _kit: Dictionary = {}
var _depart := 0.0

static func possible() -> bool: return JoueurV5.disponible()

static func _clip(model: Node, fin: String) -> Array:
	for n: Node in model.find_children("*", "AnimationPlayer", true, false):
		for c: StringName in (n as AnimationPlayer).get_animation_list():
			if str(c).ends_with(fin): return [n, c]
	return []

static func kit(club: Dictionary) -> Dictionary:
	var c := Tenue.couleurs(club)
	var identite: Dictionary = Tenue._identite(club)
	var jeux := Maillot.jeux_de(identite)
	var choix := [{"jeu": jeux.domicile if not jeux.is_empty() else {}, "cle": "domicile", "change": false}, {"jeu": {}, "cle": "", "change": false}]
	var couleurs: Array[Color] = [c[0], Color("e8e5dc")]
	var k: Dictionary = Kit.resolve_choix(couleurs, choix, [identite.get("blason"), null])[0]
	# Club existant : sa vraie couleur et son liseré, jamais la tenue de repli qui évite une confusion en match.
	if jeux.is_empty(): k = {"shirt": c[0], "detail": c[1], "shorts": c[1] if c[1].get_luminance() < .2 or c[1].get_luminance() > .6 else Color("20252b")}
	return k

## `rangs` : identifiants des coéquipiers, [id, n° de poste 0..14]. `dos` : [nom, numéro] du joueur.
func preparer(club: Dictionary, rangs: Array, heros: Array, dos: Array, plan_: int) -> void:
	name = "HommageHaie"
	plan = posmod(plan_, PLANS)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kit = kit(club)
	_vue.own_world_3d = true
	_vue.msaa_3d = Viewport.MSAA_4X
	_vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vue)
	_vue.add_child(_monde)
	_decor()
	for i in mini(PAIRES * 2, rangs.size()):
		var gauche := i % 2 == 0
		_attente.append({"id": str(rangs[i][0]), "slot": int(rangs[i][1]), "x": -COULOIR if gauche else COULOIR, "z": -float(i / 2) * ECART + (.18 if gauche else -.12), "cap": PI / 2 if gauche else -PI / 2})
	_attente.append({"id": str(heros[0]), "slot": int(heros[1]), "heros": true, "dos": dos})
	_depart = 2.1 if plan != 2 else -float(PAIRES - 1) * ECART - .2

func pret() -> bool: return _attente.is_empty()

## Pose deux joueurs ; vrai quand tout est là.
func avancer() -> bool:
	for k in 2:
		if _attente.is_empty(): break
		_poser(_attente.pop_front())
	return _attente.is_empty()

func _poser(d: Dictionary) -> void:
	var gabarit := JoueurV5.scene(JoueurV5.profil_pour(d.id, d.slot))
	if gabarit == null: return
	var acteur := Node3D.new()
	_monde.add_child(acteur)
	var model := gabarit.instantiate() as Node3D
	acteur.add_child(model)
	var foulee := JoueurV5.calibrer(model, JoueurV5.taille(JoueurV5.profil_pour(d.id, d.slot)))
	JoueurV5.appliquer_apparence(model, JoueurV5.apparence(d.id))
	JoueurV5.habiller(model, _kit)
	var heros: bool = d.get("heros", false)
	var clip := _clip(model, "Man_Walk" if heros else "Man_Clapping")
	var e := {"acteur": acteur, "foulee": foulee, "lecteur": null, "duree": 1.0, "phase": float(absi(str(d.id).hash()) % 97) / 97.0, "cadence": .88 + float(absi(str(d.id).hash()) % 23) / 92.0}
	if not clip.is_empty():
		var lecteur: AnimationPlayer = clip[0]
		lecteur.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		lecteur.play(clip[1])
		e.lecteur = lecteur
		e.duree = maxf(.1, lecteur.get_animation(clip[1]).length)
	if heros:
		_heros = e
		_numero(model, d.dos)
	else:
		acteur.position = Vector3(d.x, 0, d.z)
		# Ils le suivent un peu des yeux : chacun est tourné vers le couloir, jamais au garde-à-vous.
		acteur.rotation.y = float(d.cap) + (float(e.phase) - .5) * .34
		_haie.append(e)

## Son nom et son numéro au dos, tenus par la colonne.
func _numero(model: Node3D, dos: Array) -> void:
	var rig: Skeleton3D = null
	for n: Node in model.find_children("*", "Skeleton3D", true, false): rig = n
	if rig == null: return
	var os := -1
	for nom: String in ["Torso", "Chest", "Spine", "Abdomen"]:
		os = rig.find_bone(nom)
		if os >= 0: break
	if os < 0: return
	var attache := BoneAttachment3D.new()
	attache.name = "Dos"
	rig.add_child(attache)
	attache.bone_name = rig.get_bone_name(os)
	attache.set_meta("dos", dos)
	attache.set_meta("rig", rig)

func _lettrer() -> void:
	# Une fois dans l'arbre : repère du monde connu, le texte est posé à plat dans le dos puis suit l'os.
	if _heros.is_empty() or _heros.has("lettre"): return
	_heros.lettre = true
	var attache := _monde.find_child("Dos", true, false) as BoneAttachment3D
	if attache == null: return
	var dos: Array = attache.get_meta("dos")
	var encre := (_kit.detail as Color) if absf((_kit.detail as Color).get_luminance() - (_kit.shirt as Color).get_luminance()) > .25 else (Color("f4f1e8") if (_kit.shirt as Color).get_luminance() < .45 else Color("15181c"))
	var base: Transform3D = (_heros.acteur as Node3D).global_transform
	var haut := attache.global_position.y - base.origin.y
	for item: Array in [[str(dos[1]), 220, Vector3(0, haut + .02, -.155), .00115], [str(dos[0]).to_upper(), 64, Vector3(0, haut + .185, -.150), .00115]]:
		var l := Label3D.new()
		l.text = item[0]
		l.font = preload("res://fonts/BarlowCondensed-SemiBold.ttf")
		l.font_size = item[1]
		l.pixel_size = item[3]
		l.modulate = encre
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		attache.add_child(l)
		l.global_transform = base * Transform3D(Basis(Vector3.UP, PI), item[2])

func _decor() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("070a0f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("6d7f9c")
	env.ambient_light_energy = .34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color("3a3226")
	env.fog_density = .018
	var monde := WorldEnvironment.new()
	monde.environment = env
	_monde.add_child(monde)
	var sol := MeshInstance3D.new()
	var plan_ := PlaneMesh.new()
	plan_.size = Vector2(80, 80)
	sol.mesh = plan_
	var herbe := ShaderMaterial.new()
	herbe.shader = PELOUSE
	sol.material_override = herbe
	_monde.add_child(sol)
	# La tribune derrière la haie et, pour les autres plans, celles des côtés.
	var photo := BanqueImages.texture("tribune-pleine-jour")
	for cap: float in [0.0, PI / 2, -PI / 2, PI]:
		if photo == null: break
		var mur := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(64, 17)
		mur.mesh = q
		var m := ShaderMaterial.new()
		m.shader = TRIBUNE
		m.set_shader_parameter("photo", photo)
		mur.material_override = m
		_monde.add_child(mur)
		mur.rotation.y = cap
		mur.position = Basis(Vector3.UP, cap) * Vector3(0, 8.2, -27) + Vector3(0, 0, -4)
	# Projecteurs : contre-jour chaud au fond, appoint froid près de la caméra.
	for x: float in [-9.5, -3.4, 3.4, 9.5]:
		for sens: float in [-1.0, 1.0]:
			var lueur := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(9, 9)
			lueur.mesh = q
			var m := ShaderMaterial.new()
			m.shader = LUEUR
			m.set_shader_parameter("force", .9 if absf(x) > 5 else 1.15)
			lueur.material_override = m
			_monde.add_child(lueur)
			lueur.position = Vector3(x, 9.3, -4 + sens * 25.0)
			lueur.rotation.y = 0.0 if sens < 0 else PI
	var contre := DirectionalLight3D.new()
	contre.light_color = Color("ffd9a3")
	contre.light_energy = 2.3
	contre.shadow_enabled = true
	contre.directional_shadow_max_distance = 22.0
	contre.shadow_blur = 1.6
	_monde.add_child(contre)
	contre.rotation = Vector3(deg_to_rad(-24), deg_to_rad(194), 0)
	var appoint := DirectionalLight3D.new()
	appoint.light_color = Color("a9c0e6")
	appoint.light_energy = .42
	_monde.add_child(appoint)
	appoint.rotation = Vector3(deg_to_rad(-38), deg_to_rad(-28), 0)
	_monde.add_child(_camera)
	_camera.fov = 36
	_camera.current = true

static func _doux(t: float) -> float:
	var x := clampf(t, 0, 1)
	return x * x * (3.0 - 2.0 * x)

## Pose toute la scène à `t` secondes.
func aller(t: float) -> void:
	if not is_inside_tree() or not pret(): return
	for e: Dictionary in _haie:
		if e.lecteur == null: continue
		(e.lecteur as AnimationPlayer).seek(fmod((float(e.phase) * 3.0 + t) * float(e.cadence), e.duree), true)
	var chemin := ALLURE * t
	if not _heros.is_empty():
		var a: Node3D = _heros.acteur
		a.position = Vector3(.05 * sin(t * .9), 0, _depart - chemin if plan != 2 else _depart + chemin)
		a.rotation.y = PI if plan != 2 else 0.0
		if _heros.lecteur != null: (_heros.lecteur as AnimationPlayer).seek(fmod(chemin / (1.6 * float(_heros.foulee)), _heros.duree), true)
		_lettrer()
	var p := _doux(t / DUREE)
	match plan:
		0: _viser(Vector3(lerpf(.55, .25, p), lerpf(1.45, 1.75, p), lerpf(6.3, 2.6, p)), Vector3(0, lerpf(1.2, 1.35, p), -5))
		1: _viser(Vector3(lerpf(-3.9, -3.3, p), 1.5, lerpf(3.4, -2.2, p)), Vector3(.5, 1.15, lerpf(-.6, -5.2, p)))
		_: _viser(Vector3(lerpf(-.5, .3, p), lerpf(1.15, 1.45, p), lerpf(3.3, 4.6, p)), Vector3(0, 1.2, -4))
	_vue.render_target_update_mode = SubViewport.UPDATE_ONCE

func _viser(de: Vector3, vers: Vector3) -> void:
	_camera.position = de
	_camera.look_at(vers, Vector3.UP)
