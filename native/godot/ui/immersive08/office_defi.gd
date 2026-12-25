extends "res://ui/immersive08/office_bureau_socle.gd"
## « Défi du conseil » (défis de 4 à 6 semaines, chantier jeu-addictif) : une ligne, un état. Lecture seule du moteur
## (`model.clubLife.defisConseil`, native/engine/defis-conseil.cjs) ; une donnée absente = rien de dessiné.
## Variante choisie par Léo (19/12/2026) : tuiles chiffres (objectif, actuel, matchs restants) sous la frise du Bureau, nom du
## défi, « Le conseil → », état ; un défi tenu qui vient de se clore garde une ligne fine « ✓ DÉFI TENU » au-dessus du
## nouveau. Le détail est dans Club › Vue d'ensemble (ligne « Défi · … », club_conseil.gd).
## Aucun doré plein (celui de l'écran reste « Préparation »), aucun son, aucune bulle au survol, aucune phrase explicative.

const VOILE_N := Color("2d2a20")
const VOILE_D := Color("2d2321")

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
	return not lignes(model).is_empty()

static func ligne_tenu_h() -> float:
	return atteinte(maxf(48.0, lh(22) + 14.0))

static func defi_h(model: Dictionary = {}, compact: bool = false) -> float:
	var l := lignes(model)
	var plein := 0.0 if l.is_empty() or l.tenu.is_empty() else ligne_tenu_h()
	if compact: return atteinte(maxf(46.0, lh(22, 800) + 14.0)) + plein
	return atteinte(maxf(76.0, lh(28, 800) + lh(19, 800) + 18.0)) + plein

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
static func bandeau(page: Control, app: Control, r0: Rect2, l: Dictionary, compact: bool = false) -> void:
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
	var avance: Dictionary = d.get("progres", {}) if d.get("progres") is Dictionary else {}
	var x := 28.0
	var droite := w - 24.0
	droite = _pilule_etat(card, droite, cy, etat)
	droite = _lien_conseil(card, app, droite, cy, r.size.y)
	if compact:
		_compact(card, d, x, droite, cy, etat)
		return
	var libelle := "DÉFI DU CONSEIL · %s" % str(avance.get("texte", "")).to_upper()
	var titre := str(d.get("titre", ""))
	var h1 := lh(26)
	var h2 := lh(19, 800)
	var haut := cy - (h1 + h2) / 2.0 - 2.0
	# Tuiles propres à chaque genre, déjà formatées par le moteur : objectif, actuel (vert quand l'objectif tient), puis matchs ou semaines restants.
	var tuiles: Array = d.get("tuiles", []) if d.get("tuiles") is Array else []
	var th := r.size.y - 16.0
	var taille_v := 28
	for k in range(tuiles.size() - 1, -1, -1):
		var tuile: Dictionary = tuiles[k]
		var valeur := str(tuile.get("v", ""))
		var etiquette := str(tuile.get("l", ""))
		var teinte: Color = Charte.IVOIRE
		if k == 1: teinte = Charte.PERTE if etat == "manque" else (Charte.GAIN if bool(tuile.get("ok", false)) else Charte.IVOIRE)
		var tw := maxf(lw(etiquette, 19, 800), lw(valeur, taille_v, 800)) + 36.0
		var tx := droite - tw
		var fond := D.rect(card, Rect2(tx, decal_y + 8.0, tw, th), Charte.PANNEAU_3, maxi(3, C.px(12)))
		fond.name = "OfficeDefiTuile%d" % k
		_t(card, tx + tw / 2.0, decal_y + 8.0 + 4.0 + asc(taille_v, 800), valeur, taille_v, teinte, 800, tw, HORIZONTAL_ALIGNMENT_CENTER).name = "OfficeDefiValeur%d" % k
		_t(card, tx + tw / 2.0, decal_y + 8.0 + th - lh(19, 800) + asc(19, 800) - 4.0, etiquette, 19, Charte.GRIS_VERT, 800, tw, HORIZONTAL_ALIGNMENT_CENTER)
		droite = tx - 10.0
	droite -= 10.0
	var largeur_t := maxf(60.0, droite - x)
	_t(card, x, haut + asc(19, 800), libelle, 19, Charte.CONFIANCE, 800, minf(lw(libelle, 19, 800), largeur_t) + 2.0).name = "OfficeDefiTitre"
	_t(card, x, haut + h2 + 2.0 + asc(26), titre, 26, Charte.IVOIRE, 700, minf(lw(titre, 26), largeur_t) + 2.0).name = "OfficeDefiLibelle"

## Petites fenêtres : une seule ligne (titre, objectif et valeur actuelle) pour que le classement garde toute la ligue.
static func _compact(card: Control, d: Dictionary, x: float, droite: float, cy: float, etat: String) -> void:
	var tuiles: Array = d.get("tuiles", []) if d.get("tuiles") is Array else []
	var resume := ""
	for k in range(mini(2, tuiles.size())):
		var tu: Dictionary = tuiles[k]
		resume += ("   " if k > 0 else "") + "%s %s" % [str(tu.get("l", "")).capitalize(), str(tu.get("v", ""))]
	var rw := lw(resume, 22, 800) + 4.0
	_t(card, droite - rw, cy - lh(22, 800) / 2.0 + asc(22, 800), resume, 22, Charte.IVOIRE, 800, rw)
	droite -= rw + 24.0
	var libelle := "DÉFI DU CONSEIL · %s" % str(d.get("titre", ""))
	_t(card, x, cy - lh(22, 800) / 2.0 + asc(22, 800), libelle, 22, Charte.IVOIRE, 800, minf(lw(libelle, 22, 800), maxf(60.0, droite - x)) + 2.0).name = "OfficeDefiLibelle"

## Défi tenu, coché tout seul : coche verte, nom, état. Ligne fine au-dessus du nouveau défi.
static func _ligne_tenue(card: Control, w: float, h: float, d: Dictionary) -> void:
	var cy := h / 2.0
	var dd := minf(h - 12.0, 32.0)
	D.rect(card, Rect2(24.0, cy - dd / 2.0, dd, dd), Charte.GAIN, 999).name = "OfficeDefiTenuCoche"
	_t(card, 28.0 + dd / 2.0, cy - lh(22, 800) / 2.0 + asc(22, 800), "✓", 22, Charte.PANNEAU, 800, dd, HORIZONTAL_ALIGNMENT_CENTER)
	var droite := _pilule_etat(card, w - 24.0, cy, "tenu")
	var libelle := "DÉFI TENU · %s" % str(d.get("titre", ""))
	_t(card, 28.0 + dd + 16.0, cy - lh(22, 800) / 2.0 + asc(22, 800), libelle, 22, Charte.GAIN, 800, minf(lw(libelle, 22, 800), droite - dd - 60.0) + 2.0).name = "OfficeDefiTenu"
