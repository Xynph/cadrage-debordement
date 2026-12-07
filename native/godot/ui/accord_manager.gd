extends RefCounted
## Accord des textes de l'interface qui parlent du manager ou s'adressent à lui (identité choisie à la création,
## `model.meta.identiteManager.genre`, moteur identite-manager.cjs). Forme féminine pour une manager ; masculine sinon,
## dont toutes les carrières d'avant (sans identité) : textes inchangés. Côté moteur : `accordManager(m, f)`
## (native-systems.cjs). Gabi est un homme : ses accords à lui ne passent jamais par ici.

## La carrière est-elle tenue par une manager ?
static func feminin(model: Dictionary) -> bool:
	var identite: Variant = model.get("meta", {}).get("identiteManager") if model.get("meta") is Dictionary else null
	return identite is Dictionary and str(identite.get("genre", "")) == "f"

## `masculin` ou `feminin` selon le manager de la carrière.
static func a(model: Dictionary, masculin: String, feminin_: String) -> String:
	return feminin_ if feminin(model) else masculin
