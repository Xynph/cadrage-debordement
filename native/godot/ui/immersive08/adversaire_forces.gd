extends RefCounted
## Points forts / points faibles de l'adversaire (revue FM27, idée 29 ; choix de Léo du 23/11/2026 : option A).
## Calculs, styles et petites fenêtres ; la sous-page « Rapport adverse » de la Préparation (preparation_rapport.gd)
## les pose : leurs armes, leurs failles, hommes clés, entraîneur et son style.
## Fort ou faible = comparé à la moyenne du championnat, sur les matchs joués (club-sheet.cjs `forces`) ; un titulaire
## habituel blessé ou suspendu reste signalé « Absent : X » dans les points faibles.
## Tout est cliquable : un point ouvre une petite fenêtre (eux contre la moyenne), un joueur ouvre sa fiche.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Link = preload("res://ui/entity_link.gd")
const Notes = preload("res://ui/notes_match.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")

## Indicateurs du moteur : clé → [libellé fort, libellé faible, icône, unité (format du chiffre)].
const INDICATEURS := {
	"essais": ["Attaque prolifique", "Attaque stérile", "ball", "%s essais/match"],
	"encaisses": ["Défense hermétique", "Défense poreuse", "shield", "%s encaissés/match"],
	"touches": ["Touche solide", "Touche fragile", "target", "%s %% gagnées"],
	"melees": ["Mêlée dominante", "Mêlée fragile", "lock", "%s %% gagnées"],
	"penalites": ["Discipliné", "Indiscipliné", "flag", "%s pén./match"],
	"porte": ["Ballon porté", "", "people", "%s %% des essais"],
	"fin": ["Finit fort", "", "clock", "%s %% après 60′"],
	"loin": ["Contre-attaque", "", "arrow", "%s %% de +50 m"],
	"porteContre": ["", "Subit le ballon porté", "people", "%s %% des encaissés"],
	"finContre": ["", "Craque en fin de match", "clock", "%s %% après 60′"],
}
## Style de jeu de l'entraîneur (identité du club dans le moteur de match) : [libellé, couleur, icône].
const STYLES := {"conquete": ["Jeu au près", R.ORANGE, "people"], "large": ["Jeu au large", R.BLEU, "arrow"],
	"occupation": ["Jeu au pied", R.VIOLET, "ball"], "equilibre": ["Jeu varié", R.TURQUOISE, "renew"]}
const MAX_LIGNES := 5

static func _n(v: Variant) -> float:
	return float(v) if v is int or v is float else 0.0

static func _v(x: float) -> String:
	return ("%.1f" % x).replace(".", ",").trim_suffix(",0") if absf(x) >= 10.0 else ("%.1f" % x).replace(".", ",")

## Points relevés : {fort, icone, libelle, chiffre, moyenne, valeur, ligue, joueur}. Moteur d'abord (du plus net au
## moins net), puis les titulaires habituels absents (deux au plus) en fin de colonne des faibles.
static func points(donnees: Dictionary) -> Array:
	var out: Array = []
	var forces: Dictionary = donnees.get("forces") if donnees.get("forces") is Dictionary else {}
	for p: Variant in forces.get("points", []):
		if not p is Dictionary or not INDICATEURS.has(str(p.get("cle", ""))): continue
		var def: Array = INDICATEURS[str(p.cle)]
		var fort := bool(p.get("fort", false))
		var libelle := str(def[0] if fort else def[1])
		if libelle.is_empty(): continue
		var unite := str(def[3])
		out.append({"fort": fort, "icone": def[2], "libelle": libelle, "chiffre": unite % _v(_n(p.get("valeur"))),
			"moyenne": "moy. " + _v(_n(p.get("ligue"))) + (" %" if unite.begins_with("%s %%") else ""),
			"valeur": _n(p.get("valeur")), "ligue": _n(p.get("ligue")), "joueur": "", "cle": str(p.cle)})
	var absents: Array = []
	for j: Variant in donnees.get("squad", []):
		if j is Dictionary and int(_n(j.get("starts"))) >= 3 and (_n(j.get("injury")) > 0 or _n(j.get("suspension")) > 0):
			absents.append(j)
	absents.sort_custom(func(a: Dictionary, b: Dictionary): return int(_n(a.get("starts"))) > int(_n(b.get("starts"))))
	var place := mini(2, absents.size())
	var garde := MAX_LIGNES - place
	var gardes: Array = []
	var faibles := 0
	for p: Dictionary in out:
		if not p.fort:
			faibles += 1
			if faibles > garde: continue
		gardes.append(p)
	out = gardes
	for j: Dictionary in absents.slice(0, place):
		out.append({"fort": false, "icone": "heart" if _n(j.get("injury")) > 0 else "warning", "libelle": "Absent : %s" % str(j.get("name", "")).split(" ")[-1],
			"chiffre": "%s · %d tit." % [str(j.get("pos", "")), int(_n(j.get("starts")))], "moyenne": "", "joueur": str(j.get("id", "")), "nom": str(j.get("name", "")), "cle": "absent"})
	return out

## Hommes clés : [catégorie, icône, couleur, joueur, chiffre].
static func cles(donnees: Dictionary) -> Array:
	var squad: Array = donnees.get("squad", []).filter(func(j): return j is Dictionary)
	var out: Array = []
	var crit := [["Meilleure note", "rating", R.ORANGE, func(j): return _n(j.get("average")) if _n(j.get("matches")) >= 2 else -1.0, func(j): return Notes.texte_note(_n(j.get("average")))],
		["Meilleur marqueur", "ball", R.VERT, func(j): return _n(j.get("tries")), func(j): return "1 essai" if int(_n(j.get("tries"))) == 1 else "%d essais" % int(_n(j.get("tries")))],
		["Meilleur plaqueur", "shield", R.VIOLET, func(j): return _n(j.get("tackles")), func(j): return "%d plaq." % int(_n(j.get("tackles")))]]
	for c: Array in crit:
		var best: Dictionary = {}
		var bv := 0.0
		for j: Dictionary in squad:
			var v: float = c[3].call(j)
			if v > bv:
				bv = v
				best = j
		if not best.is_empty(): out.append([c[0], c[1], c[2], best, c[4].call(best)])
	return out

# ---- Briques ---------------------------------------------------------------------------------------------------------

static func _portrait(parent: Control, zone: Rect2, joueur: Dictionary, bord: Color) -> void:
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, 999, bord)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(cadre.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3)))
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var im: Control = G.portrait_lazy(int(joueur.get("portraitIndex", 0)), C.px(zone.size.x), joueur)
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(im)
	D.place(im, Rect2(0, zone.size.y * .04, zone.size.x, zone.size.y * 1.12))

static func _rond_icone(parent: Control, zone: Rect2, icone: String, couleur: Color) -> void:
	var rond := D.rect(parent, zone, Color(couleur, .22), zone.size.x / 2.0, couleur)
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cote := zone.size.x * .55
	var ic := C.icon(icone, C.px(cote), couleur)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.add_child(ic)
	D.place(ic, Rect2((zone.size.x - cote) / 2.0, (zone.size.y - cote) / 2.0, cote, cote))

## Clic sur un point : un absent ouvre sa fiche ; sinon petite fenêtre (le point en grand, eux contre la moyenne).
static func _fenetre_point(page, p: Dictionary, ligue: String) -> void:
	var couleur: Color = R.VERT if p.fort else R.ROUGE
	var fond := Fenetre.ouvrir(page, "AdversaireForceFenetre", ("POINT FORT" if p.fort else "POINT FAIBLE"), "", 760, 400)
	_rond_icone(fond, Rect2(40, 100, 140, 140), str(p.icone), couleur)
	var titre := D.text(fond, 210, 152, str(p.libelle).to_upper(), 34, Charte.IVOIRE, 800, 510)
	titre.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
	D.text(fond, 210, 200, str(p.chiffre), 28, couleur, 800, 510)
	# Barres : eux (couleur du point) et la moyenne du championnat (gris), à la même échelle.
	var maxi_v := maxf(0.001, maxf(_n(p.get("valeur")), _n(p.get("ligue"))))
	var lignes := [[G.club_name(page._opponent()) if page.has_method("_opponent") and not page._opponent().is_empty() else "Eux",_n(p.get("valeur")), couleur, "AdversaireForceBarreEux"],
		[ligue if not ligue.is_empty() else "Moyenne", _n(p.get("ligue")), Charte.IVOIRE_2, "AdversaireForceBarreLigue"]]
	for i in lignes.size():
		var l: Array = lignes[i]
		var y := 272.0 + i * 54.0
		D.text(fond, 40, y + 22, str(l[0]), 18, Charte.IVOIRE_2, 700, 230)
		var rail := D.rect(fond, Rect2(280, y + 6, 340, 20), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var plein := D.rect(fond, Rect2(280, y + 6, maxf(20.0, 340.0 * float(l[1]) / maxi_v), 20), l[2], Charte.RAYON_PILULE)
		plein.name = str(l[3])
		plein.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chiffre := D.text(fond, 720, y + 26, _v(float(l[1])), 26, l[2], 800, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		chiffre.add_theme_font_override("font", Charte.TITRE_FICHE)

## Clic sur le style de l'entraîneur : petite fenêtre, les quatre styles, le sien allumé.
static func _fenetre_style(page, coach: String, style: String) -> void:
	var fond := Fenetre.ouvrir(page, "AdversaireForceFenetre", coach.to_upper() if not coach.is_empty() else "ENTRAÎNEUR", "people", 760, 330)
	var x := 40.0
	for cle: String in STYLES.keys():
		var def: Array = STYLES[cle]
		var allume := cle == style
		var couleur: Color = def[1] if allume else Charte.IVOIRE_3
		var carte := D.rect(fond, Rect2(x, 100, 160, 190), Color(couleur, .16 if allume else .06), Charte.RAYON_CARTE, couleur if allume else Color.TRANSPARENT)
		carte.name = "AdversaireStyle_" + cle
		carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rond_icone(carte, Rect2(40, 24, 80, 80), str(def[2]), couleur)
		D.text(carte, 80, 150, str(def[0]), 19, Charte.IVOIRE if allume else Charte.IVOIRE_3, 800, 150, HORIZONTAL_ALIGNMENT_CENTER)
		x += 172.0
