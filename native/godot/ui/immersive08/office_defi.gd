extends "res://ui/immersive08/office_bureau_socle.gd"
## « Défi du conseil » (défis de 4 à 6 semaines, chantier jeu-addictif) : une ligne, un état. Lecture seule du moteur
## (`model.clubLife.defisConseil`, native/engine/defis-conseil.cjs) ; une donnée absente = rien de dessiné.
## Trois propositions visuelles pour le choix de Léo (`variante`) :
##   A : bandeau fin sous la frise du Bureau (titre, une pastille par match, état) ;
##   B : ligne dans le panneau « Le conseil » (Club › Vue d'ensemble), sous le rang, avant les jalons ;
##   C : défi posé sur la frise elle-même (accolade sous les journées concernées), aucune hauteur de plus.
## Aucun doré plein (celui de l'écran reste « Préparation »), aucun son, aucune bulle au survol, aucune phrase explicative.

const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const VOILE_N := Color("2d2a20")
const VOILE_D := Color("2d2321")
## Variante montrée ; les captures la fixent (CD_DEFI_VARIANTE). Une seule sera gardée après le choix de Léo.
static var variante := "A"
## Posé par le Bureau avant de mesurer la frise : un défi est à montrer (variante C : la frise grandit d'une ligne).
static var present := false

## Défi à montrer : le premier défi en cours, sinon le dernier clos de la semaine ; {} = rien à dessiner.
static func defi(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var d: Variant = vie.get("defisConseil") if vie is Dictionary else null
	if not d is Dictionary: return {}
	var actif: Variant = d.get("actif")
	if actif is Array and not actif.is_empty() and actif[0] is Dictionary: return actif[0]
	return {}

static func mot_etat(etat: String) -> String:
	return {"en-cours": "En cours", "tenu": "Tenu", "manque": "Manqué"}.get(etat, "En cours")

static func teinte_etat(etat: String) -> Color:
	return {"en-cours": Charte.IVOIRE_2, "tenu": Charte.GAIN, "manque": Charte.PERTE}.get(etat, Charte.IVOIRE_2)

static func fond_etat(etat: String) -> Color:
	return {"en-cours": Charte.PANNEAU_3, "tenu": Charte.VOILE_VERT, "manque": VOILE_D}.get(etat, Charte.PANNEAU_3)

static func visible(model: Dictionary) -> bool:
	return variante in ["A", "B"] and not defi(model).is_empty()

static func defi_h() -> float:
	if variante == "B": return atteinte(maxf(100.0, lh(40, 800) + lh(19, 800) + 26.0))
	return atteinte(maxf(86.0, lh(31) + lh(25) + 14.0))

## Rond numéroté d'une étape (comme les pas de « Premiers pas ») : FAIT vert, perdu rouge, nul orange, MAINTENANT bleu, ENSUITE gris.
static func _rond_etape(card: Control, x: float, cy: float, d: float, etat: String, numero: int, nom: String) -> void:
	var fond := Charte.PANNEAU_3
	var encre := Charte.IVOIRE
	match etat:
		"V": fond = Charte.GAIN; encre = Charte.PANNEAU
		"N": fond = Charte.INTENSIF; encre = Charte.PANNEAU
		"D": fond = Charte.PERTE; encre = Charte.PANNEAU
		"prochain": fond = Pastilles.BLEU; encre = Charte.PANNEAU
	var rond := D.rect(card, Rect2(x, cy - d / 2.0, d, d), fond, 999)
	rond.name = nom
	rond.set_meta("etat", etat)
	_t(card, x + d / 2.0, cy - lh(26, 800) / 2.0 + asc(26, 800), str(numero), 26, encre, 800, d, HORIZONTAL_ALIGNMENT_CENTER)

static func _pilule_etat(card: Control, droite: float, cy: float, etat: String) -> float:
	var mot := mot_etat(etat).to_upper()
	var pw := lw(mot, 22, 800) + 32.0
	var ph := lh(22) + 12.0
	D.rect(card, Rect2(droite - pw, cy - ph / 2.0, pw, ph), fond_etat(etat), 999).name = "OfficeDefiEtat"
	_t(card, droite - pw / 2.0, cy - lh(22, 800) / 2.0 + asc(22, 800), mot, 22, teinte_etat(etat), 800, pw, HORIZONTAL_ALIGNMENT_CENTER)
	return droite - pw - 20.0

static func _lien_conseil(card: Control, app: Control, droite: float, cy: float, h: float) -> float:
	var texte := "Le conseil →"
	var pw := lw(texte, 22, 800) + 36.0
	var ph := lh(22) + 14.0
	D.rect(card, Rect2(droite - pw, cy - ph / 2.0, pw, ph), Charte.PANNEAU_3, 999).name = "OfficeDefiConseil"
	_t(card, droite - pw / 2.0, cy - lh(22, 800) / 2.0 + asc(22, 800), texte, 22, Charte.IVOIRE, 800, pw, HORIZONTAL_ALIGNMENT_CENTER)
	return droite - pw - 20.0

## Variantes A (pastilles-étapes) et B (tuiles chiffres) : carte sous la frise, à la place des « Premiers pas ».
static func bandeau(page: Control, app: Control, r: Rect2, d: Dictionary) -> void:
	var card := Panel.new()
	card.name = "OfficeDefi"
	card.add_theme_stylebox_override("panel", Charte.style_panneau(PANNEAU_BUREAU, maxi(3, C.px(20)), 0))
	page.add_child(card)
	D.place(card, r)
	var w := r.size.x
	var cy := r.size.y / 2.0
	_ligne(card, Rect2(0, 0, w, r.size.y), func(): app._navigate("Club"), "OfficeDefiOuvrir", "")
	var etat := str(d.get("etat", "en-cours"))
	var etapes: Array = d.get("etapes", []) if d.get("etapes") is Array else []
	var avance: Dictionary = d.get("progres", {}) if d.get("progres") is Dictionary else {}
	var x := 28.0
	var droite := w - 24.0
	droite = _pilule_etat(card, droite, cy, etat)
	droite = _lien_conseil(card, app, droite, cy, r.size.y)
	var libelle := "DÉFI DU CONSEIL · %s" % str(avance.get("texte", "")).to_upper()
	var titre := str(d.get("titre", ""))
	var h1 := lh(31)
	var h2 := lh(19, 800)
	var haut := cy - (h1 + h2) / 2.0 - 2.0
	if variante == "A":
		var dd := 42.0
		var largeur_r := etapes.size() * (dd + 8.0)
		if not etapes.is_empty():
			for i in etapes.size(): _rond_etape(card, droite - largeur_r + 8.0 + i * (dd + 8.0), cy, dd, str(etapes[i]), i + 1, "OfficeDefiMatch%d" % i)
			droite -= largeur_r + 20.0
	else:
		var fait := int(avance.get("fait", 0))
		var sur := int(avance.get("sur", 0))
		var restant := 0
		for e in etapes:
			if str(e) in ["prochain", "avenir"]: restant += 1
		var tuiles := [["OBJECTIF", str(sur), Charte.IVOIRE], ["ACTUEL", str(fait), Charte.GAIN if etat != "manque" else Charte.PERTE], ["MATCHS", str(restant), Charte.IVOIRE]]
		var tw := lw("MATCHS", 19, 800) + 36.0
		var th := r.size.y - 24.0
		for k in range(tuiles.size() - 1, -1, -1):
			var tx := droite - tw
			var fond := D.rect(card, Rect2(tx, 12.0, tw, th), Charte.PANNEAU_3, maxi(3, C.px(12)))
			fond.name = "OfficeDefiTuile%d" % k
			_t(card, tx + tw / 2.0, 12.0 + 6.0 + asc(40, 800), str(tuiles[k][1]), 40, tuiles[k][2], 800, tw, HORIZONTAL_ALIGNMENT_CENTER)
			_t(card, tx + tw / 2.0, 12.0 + th - lh(19, 800) + asc(19, 800) - 4.0, str(tuiles[k][0]), 19, Charte.GRIS_VERT, 800, tw, HORIZONTAL_ALIGNMENT_CENTER)
			droite = tx - 10.0
		droite -= 10.0
	var largeur_t := maxf(60.0, droite - x)
	_t(card, x, haut + asc(19, 800), libelle, 19, Charte.CONFIANCE, 800, minf(lw(libelle, 19, 800), largeur_t) + 2.0).name = "OfficeDefiTitre"
	_t(card, x, haut + h2 + 2.0 + asc(31), titre, 31, Charte.IVOIRE, 700, minf(lw(titre, 31), largeur_t) + 2.0).name = "OfficeDefiLibelle"

## Variante C : accolade sous les pastilles des journées du défi, ouverte vers le Calendrier ; une seule ligne dessous.
## Appelée par la frise, qui connaît la position de ses pastilles (`x0` de la 1re journée du défi, `x1` fin de la dernière).
static func accolade(card: Control, x0: float, x1: float, y: float, d: Dictionary) -> void:
	var etat := str(d.get("etat", "en-cours"))
	var teinte := teinte_etat(etat) if etat != "en-cours" else Charte.CONFIANCE
	var barre_defi := D.rect(card, Rect2(x0, y, maxf(4.0, x1 - x0), maxi(2, C.px(5))), teinte, 2)
	barre_defi.name = "OfficeDefiAccolade"
	var texte := "DÉFI · %s" % str(d.get("progres", {}).get("texte", mot_etat(etat)))
	var largeur := lw(texte, 19, 800)
	var cx := (x0 + x1) / 2.0
	_t(card, clampf(cx, largeur / 2.0 + 4.0, card.size.x / maxf(.1, C.density) - largeur / 2.0 - 4.0), y + lh(19) / 2.0 + asc(19) - lh(19) / 2.0 + 4.0, texte, 19, teinte, 800, largeur + 2.0, HORIZONTAL_ALIGNMENT_CENTER).name = "OfficeDefiAccoladeTexte"
