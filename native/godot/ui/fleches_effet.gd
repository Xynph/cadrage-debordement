extends RefCounted
## Tendance d'un effet annoncé AVANT d'agir : une à trois flèches (▲ hausse, ▼ baisse, « = » stable) selon l'ampleur, jamais
## le chiffre du moteur (décision de Léo, 23/11/2026 : l'effet exact se découvre après coup). Le sens favorable ou non
## reste porté par la couleur (jetons de charte.gd) et la flèche, jamais par la couleur seule.

## Ampleur qualitative : 0 (nul), 1 (léger, jusqu'à 2), 2 (net, jusqu'à 5), 3 (fort).
static func niveau(valeur: float) -> int:
	var a := absf(valeur)
	if a < 0.05: return 0
	if a <= 2.0: return 1
	if a <= 5.0: return 2
	return 3

## « ▲ », « ▲▲ », « ▲▲▲ », « ▼ »… ou « = ».
static func fleches(valeur: float) -> String:
	var n := niveau(valeur)
	if n == 0: return "="
	return ("▲" if valeur > 0.0 else "▼").repeat(n)

## Mot court pour une infobulle : « hausse légère », « forte baisse », « stable ».
static func mot(valeur: float) -> String:
	match niveau(valeur):
		0: return "stable"
		1: return "hausse légère" if valeur > 0.0 else "baisse légère"
		2: return "hausse nette" if valeur > 0.0 else "baisse nette"
	return "forte hausse" if valeur > 0.0 else "forte baisse"
