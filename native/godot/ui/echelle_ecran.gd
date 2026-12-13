extends RefCounted
## Facteur d'échelle commun des éléments posés hors de la coque : bulle flottante de Gabi, entretiens et causerie.
## Même règle que la coque (ui/immersive08/shell.gd, _fit_layout) : 1 jusqu'à 2560 × 1440 (là, la mise en page suit la
## taille de la fenêtre), puis la fenêtre divisée par 2560 × 1440 (1,5 en 3840 × 2160).

## `taille` : taille de la fenêtre en pixels.
static func facteur(taille: Vector2) -> float:
	if taille.x <= 0.0 or taille.y <= 0.0: return 1.0
	return maxf(1.0, minf(taille.y / 1440.0, taille.x / 2560.0))
