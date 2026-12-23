extends RefCounted
## Été vécu jour après jour : aucune séance ne se joue avant l'ouverture du calendrier (moteur : avant-saison.cjs,
## seancesSuspendues ; modèle : clubLife.clubSupport.training.ete.reprise = jour de la première séance). Les écrans
## d'entraînement n'y proposent ni « Effectuer la séance » ni réglage de charge : un seul mot dit quand elles reprennent.

const MOIS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]

## Jour de la première séance (AAAA-MM-JJ) pendant l'été vécu, sinon "".
static func reprise(model: Dictionary) -> String:
	var ete: Variant = model.get("clubLife", {}).get("clubSupport", {}).get("training", {}).get("ete")
	return str(ete.get("reprise", "")) if ete is Dictionary else ""

static func actif(model: Dictionary) -> bool:
	return not reprise(model).is_empty()

## « Séances dès le 17 août », ou "" hors de l'été vécu.
static func mot(model: Dictionary) -> String:
	var parts := reprise(model).split("-")
	if parts.size() != 3 or not parts[1].is_valid_int() or not parts[2].is_valid_int(): return ""
	var jour := int(parts[2])
	return "Séances dès le %s %s" % ["1er" if jour == 1 else str(jour), MOIS[clampi(int(parts[1]) - 1, 0, 11)]]

## Mot d’une commande fermée l’été (ui/ferme.gd, 12 caractères au plus) : « Dès le 17/08 », ou "" hors de l’été vécu.
static func court(model: Dictionary) -> String:
	var parts := reprise(model).split("-")
	return "" if parts.size() != 3 else "Dès le %s/%s" % [parts[2], parts[1]]
