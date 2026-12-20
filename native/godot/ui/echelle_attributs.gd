extends RefCounted
const Charte = preload("res://ui/charte.gd")
## Échelle d'affichage des qualités (attributesV2) : « 100 » (défaut) ou « 20 » (comme FM). Affichage seulement : le moteur,
## les tris, les couleurs de palier et les fourchettes du staff restent sur la valeur stockée 0-100. Un seul endroit calcule
## l'échelle ; aucun écran ne convertit lui-même.
const ECHELLES := ["100", "20"]
static var echelle := "100"

static func configure(valeur: String) -> bool:
	if valeur not in ECHELLES: return false
	echelle = valeur
	return true

static func sur_20() -> bool:
	return echelle == "20"

static func _nombre(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

## Valeur 0-100 -> 1..20 (arrondi de v / 5).
static func vers_20(v: float) -> int:
	return clampi(roundi(v / 5.0), 1, 20)

## Valeur affichée dans l'échelle choisie (entier) ; « — » si inconnue.
static func entier(v: Variant) -> int:
	return vers_20(float(v)) if sur_20() else roundi(float(v))

static func texte(v: Variant) -> String:
	return str(entier(v)) if _nombre(v) else "—"

## Fourchette du staff : « 45-49 » sur 100. Sur 20, deux bornes ; si elles tombent sur le même chiffre alors que la
## fourchette n'est pas exacte, « ~N » (jamais un chiffre nu, qui passerait pour une valeur exacte).
static func texte_plage(bas: float, haut: float) -> String:
	if not sur_20(): return "%d-%d" % [int(bas), int(haut)]
	var b := vers_20(bas)
	var h := vers_20(haut)
	if b != h: return "%d-%d" % [b, h]
	return str(b) if int(bas) == int(haut) else "~%d" % b

## Écart signé entre deux qualités (comparaison de joueurs) ; vide si l'une manque.
static func ecart(gauche: Variant, droite: Variant) -> String:
	if not _nombre(gauche) or not _nombre(droite): return ""
	var d := entier(droite) - entier(gauche) if sur_20() else roundi(float(droite) - float(gauche))
	return ("+" if d > 0 else "−" if d < 0 else "") + str(absi(d))

static func unite() -> String:
	return "20" if sur_20() else "100"

## « sur 100 » / « sur 20 », pour les infobulles et le sous-titre.
static func suffixe() -> String:
	return "sur " + unite()

## Couleur d'une qualité. Sur 100 : palier de la valeur stockée. Sur 20 : palier du chiffre affiché (×5 retombe exactement sur
## les seuils 40/55/65/75/85), pour que deux « 8 » aient la même couleur et que la légende ne contredise jamais le chiffre.
## (La condition, le moral et la fatigue gardent Charte.couleur_attribut.)
static func couleur(v: Variant) -> Color:
	if not _nombre(v): return Charte.couleur_attribut(v)
	return Charte.couleur_attribut(float(vers_20(float(v)) * 5)) if sur_20() else Charte.couleur_attribut(v)

## Libellé du palier k de Charte.BAREME_ATTRIBUTS : « 40-54 » sur 100, « 8-10 » sur 20.
static func legende_palier(k: int) -> String:
	var bareme: Array = Charte.BAREME_ATTRIBUTS
	if not sur_20(): return str(bareme[k][2])
	var bas := maxi(1, roundi(float(bareme[k][0]) / 5.0))
	if k >= bareme.size() - 1: return "%d+" % bas
	return "%d-%d" % [bas, roundi(float(bareme[k + 1][0]) / 5.0) - 1]
