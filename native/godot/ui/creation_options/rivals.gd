extends RefCounted
## Création de carrière · rivalités : tension d'une rivalité ramenée sur 100 (pastilles des rivaux, creation_lignes.gd
## et panneau du club de l'étape Club).

## Tension ramenée sur 100 (le moteur peut la donner sur 1, 5, 10 ou 100).
static func tension(value: Variant) -> float:
	var raw := float(value) if value is float or value is int else 0.0
	if raw <= 1.0: raw *= 100.0
	elif raw <= 5.0: raw *= 20.0
	elif raw <= 10.0: raw *= 10.0
	return clampf(raw, 0.0, 100.0)
