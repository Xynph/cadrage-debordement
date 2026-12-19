extends "res://ui/immersive08/office_bureau_socle.gd"
## « Défi du conseil » (défis de 4 à 6 semaines, chantier jeu-addictif) : une ligne, un état. Lecture seule du moteur
## (`model.clubLife.defisConseil`, native/engine/defis-conseil.cjs) ; une donnée absente = rien de dessiné.
## Trois propositions visuelles pour le choix de Léo (`variante`) :
##   A : bandeau fin sous la frise du Bureau (titre, une pastille par match, état) ;
##   B : ligne dans le panneau « Le conseil » (Club › Vue d'ensemble), sous le rang, avant les jalons ;
##   C : défi posé sur la frise elle-même (accolade sous les journées concernées), aucune hauteur de plus.
## Aucun doré plein (celui de l'écran reste « Préparation »), aucun son, aucune bulle au survol, aucune phrase explicative.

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
	return variante == "A" and not defi(model).is_empty()

static func defi_h() -> float:
	return atteinte(maxf(52.0, lh(22) + 20.0))

## Une pastille par match de la fenêtre : V, D (ou N) joués, vide à venir, cernée la prochaine.
static func _pastille_match(card: Control, x: float, cy: float, w: float, h: float, etat: String, nom: String) -> void:
	var fond := Charte.PANNEAU_3
	var couleur := Charte.IVOIRE_3
	var texte := ""
	var bord := Color.TRANSPARENT
	match etat:
		"V": fond = Charte.VOILE_VERT; couleur = Charte.GAIN; texte = "V"
		"N": fond = VOILE_N; couleur = Charte.INTENSIF; texte = "N"
		"D": fond = VOILE_D; couleur = Charte.PERTE; texte = "D"
		"prochain": fond = Charte.SELECTION; bord = Charte.IVOIRE
	var plaque := D.rect(card, Rect2(x, cy - h / 2.0, w, h), fond, maxi(2, C.px(6)), bord)
	plaque.name = nom
	plaque.set_meta("etat", etat)
	if not texte.is_empty(): _t(card, x + w / 2.0, cy - lh(20, 800) / 2.0 + asc(20, 800), texte, 20, couleur, 800, w, HORIZONTAL_ALIGNMENT_CENTER)

## Variante A : bandeau sous la frise.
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
	var u := 22.0
	var x := 28.0
	var titre_bloc := "DÉFI DU CONSEIL"
	_t(card, x, cy - lh(19) / 2.0 + asc(19), titre_bloc, 19, Charte.CONFIANCE, 800, lw(titre_bloc, 19, 800) + 2.0).name = "OfficeDefiTitre"
	x += lw(titre_bloc, 19, 800) + 20.0
	var droite := w - 20.0
	# Droite : l'état, puis l'échéance.
	var mot := mot_etat(etat)
	var pw := lw(mot, 20, 800) + 28.0
	var ph := lh(20) + 10.0
	D.rect(card, Rect2(droite - pw, cy - ph / 2.0, pw, ph), fond_etat(etat), maxi(3, C.px(10))).name = "OfficeDefiEtat"
	_t(card, droite - pw / 2.0, cy - lh(20, 800) / 2.0 + asc(20, 800), mot, 20, teinte_etat(etat), 800, pw, HORIZONTAL_ALIGNMENT_CENTER)
	droite -= pw + 18.0
	var echeance := "avant la sem. %d" % int(d.get("echeance", 0))
	var lecheance := lw(echeance, u, 600)
	_t(card, droite - lecheance, cy - lh(u) / 2.0 + asc(u), echeance, u, Charte.IVOIRE_2, 600, lecheance + 2.0).name = "OfficeDefiEcheance"
	droite -= lecheance + 22.0
	# Milieu : une pastille par match, à droite du libellé.
	var etapes: Array = d.get("etapes", []) if d.get("etapes") is Array else []
	if not etapes.is_empty():
		var pm := lw("0", 20, 800) + 18.0
		var largeur_p := (pm + 4.0) * etapes.size()
		if x + 200.0 < droite - largeur_p:
			var hp := lh(20, 800) + 6.0
			for i in etapes.size(): _pastille_match(card, droite - largeur_p + i * (pm + 4.0), cy, pm, hp, str(etapes[i]), "OfficeDefiMatch%d" % i)
			droite -= largeur_p + 22.0
	var libelle := str(d.get("titre", ""))
	var largeur_l := minf(lw(libelle, u, 800), maxf(60.0, droite - x))
	_t(card, x, cy - lh(u) / 2.0 + asc(u), libelle, u, Charte.IVOIRE, 800, largeur_l + 2.0).name = "OfficeDefiLibelle"

## Variante C : accolade sous les pastilles des journées du défi, ouverte vers le Calendrier ; une seule ligne dessous.
## Appelée par la frise, qui connaît la position de ses pastilles (`x0` de la 1re journée du défi, `x1` fin de la dernière).
static func accolade(card: Control, x0: float, x1: float, y: float, d: Dictionary) -> void:
	var etat := str(d.get("etat", "en-cours"))
	var teinte := teinte_etat(etat) if etat != "en-cours" else Charte.CONFIANCE
	var trait := D.rect(card, Rect2(x0, y, maxf(4.0, x1 - x0), maxi(2, C.px(5))), teinte, 2)
	trait.name = "OfficeDefiAccolade"
	var texte := "DÉFI · %s" % str(d.get("progres", {}).get("texte", mot_etat(etat)))
	var largeur := lw(texte, 19, 800)
	var cx := (x0 + x1) / 2.0
	_t(card, clampf(cx, largeur / 2.0 + 4.0, card.size.x / maxf(.1, C.density) - largeur / 2.0 - 4.0), y + lh(19) / 2.0 + asc(19) - lh(19) / 2.0 + 4.0, texte, 19, teinte, 800, largeur + 2.0, HORIZONTAL_ALIGNMENT_CENTER).name = "OfficeDefiAccoladeTexte"
