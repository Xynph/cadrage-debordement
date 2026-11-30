extends RefCounted
## Dossier d'un joueur d'un autre club : celui qu'ouvre le clic sur un joueur de l'effectif d'un club (page club), c'est-à-dire
## le marché entre clubs filtré sur son nom puis la fenêtre « Dossier · Nom » (prospect_profile.gd). Décision de Léo, 25/11/2026 :
## sur l'écran Préparation, un clic sur un joueur adverse ouvre sa fiche (avant-match et après-match gardent la mini-fiche).
const Profil = preload("res://ui/prospect_profile.gd")

static func disponible(app: Control, id: String) -> bool:
	return not id.is_empty() and Profil.target_available(app, "interclub", id)

## Vrai si le dossier s'est ouvert ; faux sinon (l'appelant ouvre alors le club).
static func ouvrir(app: Control, id: String, nom: String) -> bool:
	if not disponible(app, id): return false
	# Page du dossier (sous-page du Recrutement) ; son retour mène au marché entre clubs filtré sur ce nom.
	var etat: Dictionary = load("res://ui/immersive08/marche_entre_clubs.gd").etat(app)
	etat.nom = nom
	etat.club = -1
	return load("res://ui/immersive08/recruitment_pages.gd").ouvrir_dossier(app, "interclub", id)
