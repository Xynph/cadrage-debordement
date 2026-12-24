extends RefCounted
## Accès au groupe de la sélection sur la feuille de match (choix de Léo, 22/12/2026) : carte en haut à droite, un visage
## par ligne, nombre de convoqués et geste d'échange ; un clic ouvre la petite fenêtre « Groupe » (selections_echange.gd).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Corps = preload("res://ui/effectif_juillet_corps.gd")
const Ferme = preload("res://ui/ferme.gd")

## Place de la carte (unités de la page) : sous « Proposition du staff », au-dessus de la feuille.
const ZONE := Rect2(1716, 66, 532, 104)
## Familles de postes, un visage chacune : première ligne, deuxième ligne, troisième ligne, demis, trois-quarts.
const LIGNES := [[0, 1], [2], [3], [4, 5], [6, 7, 8]]
const COTE := 80.0

## Vrai pendant un rassemblement : la carte est à l'écran.
static func present(inter: Dictionary) -> bool:
	return not load("res://ui/selections_echange.gd").rassemblement(inter).is_empty()

## Un convoqué par ligne, dans l'ordre des noms.
static func _visages(inter: Dictionary, ids: Array) -> Array:
	var joueurs: Array = Array(inter.get("squad", [])).filter(func(p: Variant): return p is Dictionary and p.get("id") in ids)
	joueurs.sort_custom(func(a: Dictionary, b: Dictionary): return [int(a.get("fam", 0)), str(a.get("name", ""))] < [int(b.get("fam", 0)), str(b.get("name", ""))])
	var choisis: Array = []
	for ligne: Array in LIGNES: choisis.append_array(joueurs.filter(func(p: Dictionary): return int(p.get("fam", 0)) in ligne).slice(0, 1))
	return choisis

static func _rond(parent: Control, zone: Rect2) -> Panel:
	return D.rect(parent, zone, Charte.IVOIRE, Charte.RAYON_PILULE)

static func poser(app: Control, page: Control, inter: Dictionary, actif: bool) -> void:
	var Echange: Script = load("res://ui/selections_echange.gd")
	var ids: Array = Echange.rassemblement(inter).get("playerIds", [])
	var cadre := D.rect(page, ZONE, Charte.PANNEAU, Charte.RAYON_CARTE, Color(Charte.IVOIRE, .22))
	cadre.name = "NationalGroupCard"
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	D.text(cadre, 20, 42, "GROUPE", 30, Charte.IVOIRE, 800)
	var nombre := C.label(str(ids.size()), 28, Charte.PANNEAU, true, 800)
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nombre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rond(cadre, Rect2(20, 54, 76, 40)).add_child(nombre)
	var choisis := _visages(inter, ids)
	var pas := (ZONE.size.x - 138.0 - 92.0 - COTE) / maxf(1.0, choisis.size() - 1)
	for i in range(choisis.size() - 1, -1, -1):
		var visage: Control = Corps._visage(choisis[i], str(choisis[i].get("name", "")), Charte.IVOIRE, false, COTE * C.density)
		cadre.add_child(visage)
		D.place(visage, Rect2(138 + i * pas, 12, COTE, COTE))
	_rond(cadre, Rect2(456, 22, 60, 60))
	var geste := C.icon("echange", 36, Charte.PANNEAU)
	cadre.add_child(geste)
	D.place(geste, Rect2(468, 34, 36, 36))
	var bouton := Pieces.rendre_cliquable(cadre, ZONE.size, func(): Echange.ouvrir(app), "NationalSheetGroup", "Groupe, %d convoqués" % ids.size(), "", Charte.RAYON_CARTE)
	# La raison est déjà écrite sur la même feuille (« Proposition du staff ») : la carte est seulement grisée.
	Ferme.si(bouton, not actif and not app.waiting, Ferme.periode(app), "", Ferme.ECRAN)
	Ferme.occupe(bouton, app.waiting)
