extends RefCounted
## Une défaite laisse une histoire : données et pièces communes aux trois endroits où le fil se montre (la fiche du courrier,
## la carte de l'après-match, les souvenirs de Club › Histoire). Données du moteur (club-mail.cjs, memoire-club.cjs) :
## mails de type « defaite_recit » (mail.recit : genre, role, joueur, adversaire, pour, contre, club) et souvenirs de la
## mémoire du club (clubLife.memoireClub.souvenirs : libellé, adversaire, score, joueur). L'écran n'en décide rien.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Kit = preload("res://ui/immersive08/transfert_kit.gd")

const TYPE := "defaite_recit"
## [mot de la pastille, couleur d'état] par fil : toujours un mot avec la couleur (charte).
const FILS := {
	"rival": ["DERBY", Charte.DORE],
	"suspense": ["D’UN RIEN", Charte.INTENSIF],
	"lourde": ["LOURDE", Charte.PERTE],
	"blessure": ["BLESSÉ", Charte.PERTE],
	"serie": ["SÉRIE", Charte.INTENSIF],
	# Beaux moments (memoire-club.cjs, moments).
	"titre": ["TITRE", Charte.DORE],
	"montee": ["MONTÉE", Charte.GAIN],
	"finale": ["FINALE", Charte.INTENSIF],
	"record": ["RECORD", Charte.DORE],
	"selection": ["SÉLECTION", Charte.GAIN],
	"derby": ["DERBY", Charte.GAIN],
	"large": ["LARGE", Charte.GAIN],
	"arrachee": ["D’UN RIEN", Charte.GAIN],
}

## Fils des beaux moments (les autres sont des défaites).
const BEAUX := ["titre", "montee", "record", "selection", "derby", "large", "arrachee"]

## Courriers de récit, du plus récent au plus ancien.
static func mails(model: Dictionary) -> Array:
	var box: Variant = model.get("clubLife", {}).get("clubMail")
	var out: Array = []
	if not box is Dictionary or not box.get("mails") is Array: return out
	for m: Variant in box.mails:
		if m is Dictionary and str(m.get("type", "")) == TYPE and m.get("recit") is Dictionary: out.append(m)
	out.reverse()
	return out

static func dernier(model: Dictionary) -> Dictionary:
	var l := mails(model)
	return l[0] if not l.is_empty() else {}

## Souvenirs du club, du plus récent au plus ancien.
static func souvenirs(model: Dictionary) -> Array:
	var m: Variant = model.get("clubLife", {}).get("memoireClub")
	return m.get("souvenirs", []) if m is Dictionary and m.get("souvenirs") is Array else []

## Beaux moments du club (titre, montée, record, sélection, victoire marquante), du plus récent au plus ancien.
static func moments(model: Dictionary) -> Array:
	var m: Variant = model.get("clubLife", {}).get("memoireClub")
	return m.get("moments", []) if m is Dictionary and m.get("moments") is Array else []

static func fil(genre: String) -> Array:
	return FILS.get(genre, FILS.lourde)

## Pastille du fil (mot + couleur d'état), `zone` en unités du gabarit.
static func pastille(parent: Node, zone: Rect2, genre: String, nom: String = "") -> Panel:
	var f := fil(genre)
	var p := D.chip(parent, zone, str(f[0]), f[1])
	if not nom.is_empty(): p.name = nom
	return p

## Visage d'un joueur du club (carte arrondie), vide si le joueur n'est plus connu.
static func visage(app: Control, parent: Node, zone: Rect2, id: String, nom: String = "") -> Panel:
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_CARTE)
	if not nom.is_empty(): cadre.name = nom
	cadre.clip_contents = true
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var joueur: Dictionary = Commune.trouver(app, id).get("joueur", {})
	if joueur.is_empty(): return cadre
	var index := int(joueur.get("portraitIndex", posmod(hash(str(joueur.get("id", ""))), 32)))
	var p := G.portrait(index, int(zone.size.x * C.density), joueur)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(p)
	p.position = Vector2.ZERO
	p.size = zone.size * C.density
	return cadre

## Écusson d'un adversaire (non cliquable : la ligne entière l'est).
static func ecusson(app: Control, parent: Node, zone: Rect2, id: Variant, nom: String) -> Control:
	var blason: Control = G.crest(Kit.club_vue(app, id, nom), C.px(zone.size.x))
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(blason)
	D.place(blason, zone)
	return blason

## « 6 – 41 » : notre score en ton de défaite, celui d'en face en crème.
static func score(parent: Node, droite: float, base: float, pour: Variant, contre: Variant, taille: int, nom: String = "", ton: Color = Charte.PERTE) -> void:
	var l: float = taille * 1.3
	var gauche: float = droite - 20.0 - l
	var s := D.text(parent, gauche, base, str(int(contre)), taille, Charte.CREME, 800, l, HORIZONTAL_ALIGNMENT_LEFT)
	D.text(parent, gauche - 36.0, base - taille * 0.06, "–", taille, Charte.GRIS_VERT, 600, 28, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(parent, gauche - 44.0 - l, base, str(int(pour)), taille, ton, 800, l, HORIZONTAL_ALIGNMENT_RIGHT)
	if not nom.is_empty(): s.name = nom

static func sans_infobulle(racine: Node) -> void:
	for n: Node in racine.find_children("*", "Control", true, false): (n as Control).tooltip_text = ""

## Ouvre Club › Histoire › Souvenirs.
static func ouvrir_histoire(app: Control) -> void:
	load("res://ui/club_mail.gd").open_screen(app, "histoire", "")

## Ouvre la fiche (onglet Parcours) d'un joueur du club.
static func ouvrir_fiche(app: Control, id: String) -> void:
	load("res://ui/club_mail.gd").open_screen(app, "parcours", id)
