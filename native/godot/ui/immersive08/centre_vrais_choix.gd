extends RefCounted
## Centre de formation › ce que le moteur annonce avant un choix (carrières à vrais choix, 22/12/2026) :
## data.vraisChoix = {stage: {xp, fatigue, condition}, accompagnement / specialisation: {choix: [qualités]},
## convoites: [{id, clubId?, clubName?}], proteges: [id]} (academy.cjs, vueVraisChoix). Absent des anciennes carrières :
## tout rend vide et rien ne s'affiche. Le club intéressé n'est nommé que si le courrier du centre l'a annoncé.
const Attributs = preload("res://ui/player_attributes.gd")
const Charte = preload("res://ui/charte.gd")

const CONVOITE := Charte.INTENSIF
const PROTEGE := Charte.DORE
## Rouge des coûts, un peu moins saturé que l'alerte (comme le bilan de semaine de l'entraînement).
const COUT := Color("d98271")
## Noms trop longs pour une colonne de la fenêtre du jeune.
const COURTS := {"kickAccuracy": "Précision pied", "topSpeed": "Vitesse pointe", "decisions": "Décision"}
const TRACES := {
	"convoite": '<path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
	"protege": '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 018 0v3"/>',
}

static var _noms: Dictionary = {}
static var _textures: Dictionary = {}

static func donnees(data: Dictionary) -> Dictionary:
	var v: Variant = data.get("vraisChoix")
	return v if v is Dictionary else {}

## "convoite" (peut partir à la fin de la saison), "protege" (suivi, mais fidélisé ou engagé au-delà), ou "".
static func etat(data: Dictionary, id: String) -> String:
	var v := donnees(data)
	if v.get("proteges", []).has(id): return "protege"
	for c: Dictionary in v.get("convoites", []):
		if str(c.get("id", "")) == id: return "convoite"
	return ""

## Club intéressé quand le manager le connaît : {clubId, clubName}, vide sinon.
static func club(data: Dictionary, id: String) -> Dictionary:
	for c: Dictionary in donnees(data).get("convoites", []):
		if str(c.get("id", "")) == id and c.get("clubId") != null: return c
	return {}

## Noms courts des qualités visées par un choix (`section` : "accompagnement" ou "specialisation").
static func qualites(data: Dictionary, section: String, choix: String) -> Array:
	if _noms.is_empty():
		for groupe: Array in Attributs.GROUPS:
			for paire: Array in groupe[1]: _noms[str(paire[0])] = str(paire[1])
		for cle: String in Attributs.COURTS: _noms[cle] = str(Attributs.COURTS[cle])
		for cle: String in COURTS: _noms[cle] = str(COURTS[cle])
	var out: Array = []
	for cle: Variant in donnees(data).get(section, {}).get(choix, []): out.append(str(_noms.get(str(cle), str(cle))))
	return out

static func teinte(etat_: String) -> Color:
	return CONVOITE if etat_ == "convoite" else PROTEGE

static func texture(etat_: String) -> Texture2D:
	if not _textures.has(etat_):
		var c := teinte(etat_)
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 24 24" fill="none" stroke="#%s" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [c.to_html(false), TRACES[etat_]]
		var image := Image.new()
		if image.load_svg_from_string(svg) != OK: return null
		image.generate_mipmaps()
		_textures[etat_] = ImageTexture.create_from_image(image)
	return _textures[etat_]

## Signe d'une ligne de liste (œil : convoité ; cadenas : protégé), de `cote` pixels ; null si le jeune n'est pas suivi.
static func signe(data: Dictionary, id: String, cote: float) -> TextureRect:
	var e := etat(data, id)
	if e.is_empty(): return null
	var t := TextureRect.new()
	t.name = "CentreConvoite"
	t.set_meta("etat", e)
	t.texture = texture(e)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(cote, cote)
	t.size = Vector2(cote, cote)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
