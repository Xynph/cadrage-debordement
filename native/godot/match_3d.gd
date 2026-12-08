extends RefCounted
## INTERRUPTEUR UNIQUE du match en 3D (Léo, 08/12/2026) : « tant que la 3D n'est pas réussie, tous les matchs se
## jouent en 2D ». Repasser ACTIF à true rétablit tout : temps forts 3D et leur niveau, sortie des joueurs, caméras,
## qualité de la scène, éclairage du stade. Les réglages enregistrés restent tels quels : ignorés, jamais réécrits.
## CD_MATCH_3D=1 : réservé aux suites du rendu 3D, pour que ce code reste couvert.
const ACTIF := false

static func actif() -> bool:
	return ACTIF or OS.get_environment("CD_MATCH_3D") == "1"
