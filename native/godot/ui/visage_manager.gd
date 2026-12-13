extends RefCounted
## Visage du manager (identité choisie à la création, `model.meta.identiteManager`, moteur identite-manager.cjs) :
## seul composant qui le résout et l'affiche (création, organigramme, et tous les écrans à venir).
##   visage = {type:"banque", id:"manager-f07"} : banque `art/managers/manager-<f|h><01..32>.webp` (catalogue.json) ;
##     avec `reglages` (atelier du visage) : portrait composé par `ui/visage_atelier.gd` ;
##   visage = {type:"photo", id, fichier:"<sha256>.webp"} : photo importée, copie locale 512×512 dans
##   `user://visages-manager/` ; fichier absent (sauvegarde copiée ailleurs) : repli sur le visage `id` de la banque.
## Un visage se résout ici, nulle part ailleurs.
const Atelier = preload("res://ui/visage_atelier.gd")
const DOSSIER_BANQUE := "res://art/managers/"
const DOSSIER_PHOTOS := "user://visages-manager/"
## Tranches d'âge couvertes : 8 visages par genre et par tranche, numérotés dans l'ordre des tranches
## (f01-f08 : 30-39 ans, f09-f16 : 40-49, f17-f24 : 50-59, f25-f32 : 60-69 ; idem pour h).
const TRANCHES := [30, 40, 50, 60]
const PAR_TRANCHE := 8
const AGE_MIN := 30
const AGE_MAX := 69
static var _cache: Dictionary = {}

## Tranche (30, 40, 50, 60) d'un âge, bornée à ce que couvre la banque.
static func tranche(age: int) -> int:
	return clampi(int(age / 10) * 10, TRANCHES.front(), TRANCHES.back())

## Identifiants des 8 visages d'un genre ("f" ou "h") et d'une tranche d'âge.
static func visages(genre: String, age_tranche: int) -> Array[String]:
	var out: Array[String] = []
	var debut := TRANCHES.find(age_tranche) * PAR_TRANCHE
	if debut < 0 or not genre in ["f", "h"]: return out
	for i in PAR_TRANCHE: out.append("manager-%s%02d" % [genre, debut + i + 1])
	return out

## Le visage `id` convient-il au genre et à l'âge ?
static func convient(id: String, genre: String, age: int) -> bool:
	return id in visages(genre, tranche(age))

## Texture du visage de la banque ; null si l'identifiant est inconnu.
static func banque(id: String) -> Texture2D:
	if not id.begins_with("manager-"): return null
	if _cache.has(id): return _cache[id]
	var path := DOSSIER_BANQUE + id + ".webp"
	var tex: Texture2D = null
	if ResourceLoader.exists(path): tex = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var image := Image.load_from_file(path)
		if image != null: tex = ImageTexture.create_from_image(image)
	_cache[id] = tex
	return tex

## Texture d'une photo importée (nom de fichier `<sha256>.webp`) ; null si absente ou illisible.
static func photo(fichier: String) -> Texture2D:
	if not _fichier_valide(fichier): return null
	var cle := "photo:" + fichier
	if _cache.has(cle) and _cache[cle] != null: return _cache[cle]
	var path := DOSSIER_PHOTOS + fichier
	if not FileAccess.file_exists(path): return null
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null or image.is_empty(): return null
	var tex := ImageTexture.create_from_image(image)
	_cache[cle] = tex
	return tex

static func _fichier_valide(fichier: String) -> bool:
	var re := RegEx.create_from_string("^[0-9a-f]{64}\\.webp$")
	return re.search(fichier) != null

## Texture du visage d'un `visage` ({type, id, fichier?, reglages?}) : photo si présente, sinon visage de la banque,
## avec ses réglages.
static func texture_visage(visage: Dictionary) -> Texture2D:
	if str(visage.get("type", "")) == "photo":
		var tex := photo(str(visage.get("fichier", "")))
		if tex != null: return tex
	var id := str(visage.get("id", ""))
	var reglages: Variant = visage.get("reglages")
	if str(visage.get("type", "")) == "banque" and reglages is Dictionary: return Atelier.texture(id, banque(id), reglages)
	return banque(id)

## Texture du visage du manager d'une carrière (modèle du moteur) ; null sans identité (carrières d'avant).
static func texture(model: Dictionary) -> Texture2D:
	var identite: Variant = model.get("meta", {}).get("identiteManager")
	if not identite is Dictionary: return null
	var visage: Variant = identite.get("visage")
	return texture_visage(visage) if visage is Dictionary else null

## Visage carré, recadré au centre, aux coins arrondis par le parent (clip) : TextureRect prêt à placer.
static func vue(tex: Texture2D, nom: String = "VisageManager") -> TextureRect:
	var rect := TextureRect.new()
	rect.name = nom
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

## Disque du visage (médaillon cerclé) de diamètre `d` : le visage est coupé au disque.
static func disque(tex: Texture2D, d: float, anneau: Color, epaisseur: float = 3.0, nom: String = "VisageManagerDisque") -> Control:
	var m := Medaillon.new()
	m.name = nom
	m.anneau = anneau
	m.epaisseur = epaisseur
	m.custom_minimum_size = Vector2(d, d)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := vue(tex)
	m.disc.add_child(face)
	return m

class Medaillon extends Control:
	var disc := Control.new()
	var anneau := Color.WHITE
	var epaisseur := 3.0
	func _init() -> void:
		disc.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.draw.connect(func() -> void: disc.draw_circle(disc.size / 2.0, minf(disc.size.x, disc.size.y) / 2.0, Color.WHITE))
		add_child(disc)
		resized.connect(_fit)
	func _fit() -> void:
		var gap := epaisseur + 1.0
		disc.position = Vector2(gap, gap)
		disc.size = size - Vector2(gap, gap) * 2.0
		disc.queue_redraw()
		for child in disc.get_children():
			(child as Control).position = Vector2.ZERO
			(child as Control).size = disc.size
		queue_redraw()
	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		draw_arc(size / 2.0, r - epaisseur / 2.0, 0, TAU, 96, anneau, epaisseur, true)
