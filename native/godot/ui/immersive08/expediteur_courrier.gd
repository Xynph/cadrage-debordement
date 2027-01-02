extends RefCounted
## Visage d'un courrier du club : règle UNIQUE de la Réception (liste), du Bureau (carte COURRIER) et de la fenêtre
## TRAITEMENT de Continuer (ui/continue_progress.gd), choix de Léo du 04/12/2026 :
##  - courrier médical (infirmerie, commotion, tests) qui concerne UN joueur de l'effectif (champ moteur `joueur`,
##    native/engine/club-mail.cjs) : le visage de ce joueur ; plusieurs joueurs (le moteur n'en nomme alors aucun) ou
##    aucun : le médecin (portrait « staff-medecin » de la banque d'images) ;
##  - autre courrier : le joueur de l'effectif qui le signe (son nom est l'expéditeur) ;
##  - sinon rien : chaque écran garde son repli (agent, Gabi, blason, portrait de fonction, pictogramme du service).
## Exemple :
##   var v := ExpediteurCourrier.visage(message.club_mail, app.model.get("squad", []))
##   # {"joueur": fiche} | {"portrait": "staff-medecin"} | {}
##   ExpediteurCourrier.poser(ligne, Rect2(x, 12, 30, 30), v, "InboxRow")  # rond : InboxRowFace ou InboxRowDoctor

# Seuls des scripts sans dépendance en preload : main.gd charge ce fichier par ui/continue_progress.gd, avant la coque
# (components, primitives, game_skin sont chargés à l'appel, sinon cycle de preload jusqu'à office_canvas.gd).
const BanqueImages = preload("res://ui/banque_images.gd")
const Charte = preload("res://ui/charte.gd")

const CATEGORIES_MEDICALES := ["infirmerie", "commotion", "tests"]
const MEDECIN := "staff-medecin"

## Vrai pour un courrier du staff médical (catégorie du moteur).
static func medical(mail: Dictionary) -> bool:
	return str(mail.get("categorie", "")) in CATEGORIES_MEDICALES

## Visage à montrer pour ce courrier (`mail` : champs moteur categorie, joueur, expediteur) ; voir l'en-tête.
static func visage(mail: Dictionary, squad: Variant) -> Dictionary:
	if mail.is_empty(): return {}
	var joueur := _joueur(mail, squad)
	if medical(mail):
		if not joueur.is_empty(): return {"joueur": joueur}
		return {"portrait": MEDECIN} if BanqueImages.texture(MEDECIN) != null else {}
	var nom := str(joueur.get("name", ""))
	if not nom.is_empty() and str(mail.get("expediteur", "")).contains(nom): return {"joueur": joueur}
	return {}

## Fiche de l'effectif du joueur nommé par le courrier (champ `joueur`, ou `player`), {} s'il n'y en a pas.
static func _joueur(mail: Dictionary, squad: Variant) -> Dictionary:
	var brut: Variant = mail.get("joueur", mail.get("player"))
	if brut == null: return {}
	var id := str(int(brut)) if brut is float and is_equal_approx(brut, floorf(brut)) else str(brut)
	if id.is_empty() or not squad is Array: return {}
	for p: Variant in squad:
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {}

## Pose le visage en rond dans `zone` (unités du gabarit de la coque) : `prefixe` + "Face" (joueur, méta `joueur_id`) ou
## + "Doctor" (médecin). Rend null si `v` est vide.
static func poser(parent: Control, zone: Rect2, v: Dictionary, prefixe: String) -> Control:
	if v.is_empty(): return null
	var C: Script = load("res://ui/immersive08/components.gd")
	var D: Script = load("res://ui/immersive08/primitives.gd")
	var G: Script = load("res://ui/game_skin.gd")
	var cadre: Panel = D.rect(parent, zone, Charte.PANNEAU_3, 999)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image: TextureRect
	if v.get("joueur") is Dictionary:
		var joueur: Dictionary = v.joueur
		cadre.name = prefixe + "Face"
		cadre.set_meta("joueur_id", str(joueur.get("id", "")))
		image = G.portrait_lazy(int(joueur.get("portraitIndex", 0)), C.px(zone.size.x), joueur)
		cadre.add_child(image)
		# Photo calée en haut du cercle, un peu plus grande vers le bas (comme les portraits ronds du Bureau).
		D.place(image, Rect2(-zone.size.x * .04, 0, zone.size.x * 1.08, zone.size.y * 1.12))
	else:
		cadre.name = prefixe + "Doctor"
		# Le médecin du club, comme dans la lettre ouverte ; sans lui, le portrait de fonction.
		image = TextureRect.new()
		var homme: Dictionary = load("res://ui/visages.gd").fonction("doctor") if str(v.get("portrait", MEDECIN)) == MEDECIN else {}
		if homme.is_empty(): image.texture = BanqueImages.texture(str(v.get("portrait", MEDECIN)))
		else: G.fill_portrait(image, 0, homme)
		image.tooltip_text = ""
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		cadre.add_child(image)
		D.place(image, Rect2(Vector2.ZERO, zone.size))
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cadre
