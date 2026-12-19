extends "res://ui/immersive08/office_bureau_socle.gd"
## « Défi du conseil » (défis de 4 à 6 semaines, chantier jeu-addictif) : une ligne, un état. Lecture seule du moteur
## (`model.clubLife.defisConseil`, native/engine/defis-conseil.cjs) ; une donnée absente = rien de dessiné.
## Trois propositions visuelles pour le choix de Léo (`variante`) :
##   A : bandeau fin sous la frise du Bureau (titre, une pastille par match, état) ;
##   B : tuiles chiffres (objectif, actuel, matchs restants) ; le détail est toujours dans Club › Vue d'ensemble ;
##   C : défi dans la colonne CALENDRIER du Bureau (une ligne en tête du tableau).
## Aucun doré plein (celui de l'écran reste « Préparation »), aucun son, aucune bulle au survol, aucune phrase explicative.

const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const VOILE_N := Color("2d2a20")
const VOILE_D := Color("2d2321")
## Variante montrée ; les captures la fixent (CD_DEFI_VARIANTE). Une seule sera gardée après le choix de Léo.
static var variante := "A"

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
	return {"en-cours": Charte.IVOIRE, "tenu": Charte.GAIN, "manque": Charte.PERTE}.get(etat, Charte.IVOIRE)

static func fond_etat(etat: String) -> Color:
	return {"en-cours": Charte.PANNEAU_3, "tenu": Charte.VOILE_VERT, "manque": VOILE_D}.get(etat, Charte.PANNEAU_3)

## Lignes à montrer sous la frise : le défi tenu qui vient de se clore (si un nouveau a pris sa place) puis le défi en cours.
static func lignes(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var d: Variant = vie.get("defisConseil") if vie is Dictionary else null
	if not d is Dictionary or not d.get("actif") is Array or d.actif.is_empty(): return {}
	var actif: Dictionary = d.actif[0]
	var tenu := {}
	var clos: Variant = d.get("clos")
	if clos is Array and not clos.is_empty() and clos[0] is Dictionary and str(clos[0].get("etat", "")) == "tenu":
		var e := int(clos[0].get("echeance", -99))
		if e >= int(actif.get("debut", 0)) - 2 and e <= int(actif.get("debut", 0)) + 1: tenu = clos[0]
	return {"actif": actif, "tenu": tenu}

static func visible(model: Dictionary) -> bool:
	return variante in ["A", "B"] and not lignes(model).is_empty()

static func ligne_tenu_h() -> float:
	return atteinte(maxf(48.0, lh(22) + 14.0))

static func defi_h(model: Dictionary = {}) -> float:
	var l := lignes(model)
	var plein := 0.0 if l.is_empty() or l.tenu.is_empty() else ligne_tenu_h()
	if variante == "B": return atteinte(maxf(100.0, lh(40, 800) + lh(19, 800) + 26.0)) + plein
	return atteinte(maxf(86.0, lh(31) + lh(25) + 14.0)) + plein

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
static func bandeau(page: Control, app: Control, r0: Rect2, l: Dictionary) -> void:
	var d: Dictionary = l.actif
	var r := Rect2(r0.position, Vector2(r0.size.x, r0.size.y - (0.0 if l.tenu.is_empty() else ligne_tenu_h())))
	var decal_y := 0.0 if l.tenu.is_empty() else ligne_tenu_h()
	var card := Panel.new()
	card.name = "OfficeDefi"
	card.add_theme_stylebox_override("panel", Charte.style_panneau(PANNEAU_BUREAU, maxi(3, C.px(20)), 0))
	page.add_child(card)
	D.place(card, r0)
	var w := r.size.x
	var cy := decal_y + r.size.y / 2.0
	_ligne(card, Rect2(0, 0, w, r0.size.y), func(): app._navigate("Club"), "OfficeDefiOuvrir", "")
	if not l.tenu.is_empty(): _ligne_tenue(card, w, ligne_tenu_h(), l.tenu)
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
			var fond := D.rect(card, Rect2(tx, decal_y + 12.0, tw, th), Charte.PANNEAU_3, maxi(3, C.px(12)))
			fond.name = "OfficeDefiTuile%d" % k
			_t(card, tx + tw / 2.0, decal_y + 12.0 + 6.0 + asc(40, 800), str(tuiles[k][1]), 40, tuiles[k][2], 800, tw, HORIZONTAL_ALIGNMENT_CENTER)
			_t(card, tx + tw / 2.0, decal_y + 12.0 + th - lh(19, 800) + asc(19, 800) - 4.0, str(tuiles[k][0]), 19, Charte.GRIS_VERT, 800, tw, HORIZONTAL_ALIGNMENT_CENTER)
			droite = tx - 10.0
		droite -= 10.0
	var largeur_t := maxf(60.0, droite - x)
	_t(card, x, haut + asc(19, 800), libelle, 19, Charte.CONFIANCE, 800, minf(lw(libelle, 19, 800), largeur_t) + 2.0).name = "OfficeDefiTitre"
	_t(card, x, haut + h2 + 2.0 + asc(31), titre, 31, Charte.IVOIRE, 700, minf(lw(titre, 31), largeur_t) + 2.0).name = "OfficeDefiLibelle"

## Défi tenu, coché tout seul : coche verte, nom, état. Ligne fine au-dessus du nouveau défi.
static func _ligne_tenue(card: Control, w: float, h: float, d: Dictionary) -> void:
	var cy := h / 2.0
	var dd := minf(h - 12.0, 32.0)
	D.rect(card, Rect2(28.0, cy - dd / 2.0, dd, dd), Charte.GAIN, 999).name = "OfficeDefiTenuCoche"
	_t(card, 28.0 + dd / 2.0, cy - lh(22, 800) / 2.0 + asc(22, 800), "✓", 22, Charte.PANNEAU, 800, dd, HORIZONTAL_ALIGNMENT_CENTER)
	var droite := _pilule_etat(card, w - 24.0, cy, "tenu")
	var libelle := "DÉFI TENU · %s" % str(d.get("titre", ""))
	_t(card, 28.0 + dd + 16.0, cy - lh(22, 800) / 2.0 + asc(22, 800), libelle, 22, Charte.GAIN, 800, minf(lw(libelle, 22, 800), droite - dd - 60.0) + 2.0).name = "OfficeDefiTenu"

## Variante C : ligne du défi en tête du tableau CALENDRIER du Bureau (même grammaire que les lignes de rencontre).
static func ligne_calendrier(card: Control, app: Control, r: Rect2, d: Dictionary) -> void:
	var etat := str(d.get("etat", "en-cours"))
	var avance: Dictionary = d.get("progres", {}) if d.get("progres") is Dictionary else {}
	D.rect(card, r, Charte.PANNEAU_3, 4).name = "OfficeDefiCalendrier"
	_ligne(card, r, func(): app._navigate("Club"), "OfficeDefiCalendrierOuvrir", str(d.get("titre", ""))).tooltip_text = ""
	var cy := r.position.y + r.size.y / 2.0
	var mot := mot_etat(etat).to_upper()
	var pw := lw(mot, 18, 800) + 14.0
	_t(card, r.end.x - 8.0 - pw / 2.0, cy - lh(18, 800) / 2.0 + asc(18, 800), mot, 18, teinte_etat(etat), 800, pw, HORIZONTAL_ALIGNMENT_CENTER)
	var tag := "DÉFI"
	_t(card, r.position.x + 10.0, cy - lh(18, 800) / 2.0 + asc(18, 800), tag, 18, Charte.CONFIANCE, 800, lw(tag, 18, 800) + 2.0)
	var x := r.position.x + 10.0 + lw(tag, 18, 800) + 10.0
	# Jamais coupé : le nom entier s'il tient, sinon le progrès seul (« 1 sur 3 »).
	var place := r.end.x - 8.0 - pw - 8.0 - x
	var texte := str(d.get("titre", ""))
	if lw(texte, 18, 700) > place: texte = str(avance.get("texte", ""))
	_t(card, x, cy - lh(18) / 2.0 + asc(18), texte, 18, Charte.IVOIRE, 700, minf(lw(texte, 18, 700), maxf(40.0, place)) + 2.0)
