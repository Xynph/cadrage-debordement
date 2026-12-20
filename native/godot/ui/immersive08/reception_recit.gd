extends RefCounted
## Réception, variante A « le mot du vestiaire » : le courrier d'une défaite marquante en fiche à la place de la lettre. Le
## visage de celui qui parle et sa phrase (bulle crème, comme Gabi au point de crise), puis une carte « souvenir » (fil, écusson
## de l'adversaire, score) qui mène à Club › Histoire, puis la ligne de sa fiche. Données : mail.recit (club-mail.cjs).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Recit = preload("res://ui/immersive08/recit_defaite.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")

const HAUTEUR := 750.0
const HAUTEUR_DENSE := 680.0

static func bloc_mail(app: Control, mail: Variant, largeur: float, sujet: String) -> Control:
	if not mail is Dictionary or str(mail.get("type", "")) != Recit.TYPE or not mail.get("recit") is Dictionary: return null
	var recit: Dictionary = mail.recit
	var dense: bool = C.dense()
	var haut := HAUTEUR_DENSE if dense else HAUTEUR
	var bloc := Control.new()
	bloc.name = "InboxRecit"
	bloc.custom_minimum_size = Vector2(C.px(largeur), C.px(haut))
	bloc.set_meta("hauteur_px", float(C.px(haut)))
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var titre := sujet.to_upper()
	var taille := 44
	while taille > 26 and Charte.TITRE_FICHE.get_string_size(titre, HORIZONTAL_ALIGNMENT_LEFT, -1, C.px(taille)).x > C.px(largeur): taille -= 2
	D.text(bloc, 0, 36 if dense else 44, titre, taille, Charte.CREME, 800, largeur).name = "InboxTitle"
	var id := str(mail.get("joueur", "")) if mail.get("joueur") is String else ""
	# Celui qui parle : visage et phrase (corps du courrier).
	var y := 62.0 if dense else 76.0
	var bulle_h := 240.0 if dense else 290.0
	Recit.visage(app, bloc, Rect2(0, y, 200, 230), id, "RecitVisage")
	var bulle := D.rect(bloc, Rect2(228, y, largeur - 228, bulle_h), Charte.CREME, 24)
	bulle.name = "RecitBulle"
	var pointe := Polygon2D.new()
	pointe.polygon = PackedVector2Array([Vector2(C.px(232), C.px(y + 52)), Vector2(C.px(206), C.px(y + 78)), Vector2(C.px(232), C.px(y + 92))])
	pointe.color = Charte.CREME
	bloc.add_child(pointe)
	var texte := C.wrap(str(mail.get("corps", "")), 27, Charte.ENCRE)
	texte.name = "RecitPhrase"
	texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bulle.add_child(texte)
	D.place(texte, Rect2(30, 6, largeur - 228 - 60, bulle_h - 12))
	_souvenir(app, bloc, mail, recit, Rect2(0, y + bulle_h + 24, largeur, 200))
	if not id.is_empty(): _fiche(app, bloc, recit, id, Rect2(0, y + bulle_h + 24 + 200 + 18, largeur, 92))
	Recit.sans_infobulle(bloc)
	return bloc

## Carte « souvenir ajouté à la mémoire du club » : toute la carte ouvre Club › Histoire.
static func _souvenir(app: Control, bloc: Control, mail: Dictionary, recit: Dictionary, zone: Rect2) -> void:
	var carte := D.rect(bloc, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "RecitSouvenir"
	var genre := str(recit.get("genre", "lourde"))
	var l := zone.size.x
	Recit.ecusson(app, carte, Rect2(30, 36, 118, 118), recit.get("club"), str(recit.get("adversaire", "")))
	Recit.pastille(carte, Rect2(180, 30, 150, 38), genre, "RecitFil")
	D.text(carte, 350, 61, "MÉMOIRE DU CLUB", 22, Charte.GRIS_VERT, 700, 400)
	var libelle := _libelle(genre, str(recit.get("adversaire", "")))
	D.text(carte, 180, 126, libelle, 42, Charte.CREME, 800, l - 176 - 560).name = "RecitLibelle"
	D.text(carte, 180, 166, "face à " + str(recit.get("adversaire", "")), 24, Charte.GRIS_VERT, 600, l - 176 - 560)
	Recit.score(carte, l - 250.0, 122.0, recit.get("pour", 0), recit.get("contre", 0), 70, "RecitScore")
	var bouton := D.button(carte, Rect2(l - 214, 70, 190, 50), "Histoire", Recit.ouvrir_histoire.bind(app), false, "arrow", true, app.accent, "RecitBoutonHistoire")
	C.style_bouton_contour(bouton, 23)
	# Toute la carte est cliquable (sans bulle ni son), le bouton en est l'indice.
	var surface := Button.new()
	surface.name = "RecitSurface"
	surface.flat = true
	surface.focus_mode = Control.FOCUS_ALL
	for look: String in ["normal", "focus"]: surface.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	surface.add_theme_stylebox_override("hover", C.box(Color(Charte.CREME, 0.06), Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	surface.add_theme_stylebox_override("pressed", C.box(Color(Charte.CREME, 0.1), Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	carte.add_child(surface)
	carte.move_child(surface, 0)
	D.place(surface, Rect2(0, 0, l, zone.size.y))
	surface.pressed.connect(Recit.ouvrir_histoire.bind(app))

static func _libelle(genre: String, adversaire: String) -> String:
	match genre:
		"rival": return "À rendre à " + adversaire
		"suspense": return "Perdu d’un rien"
		"lourde": return "Une soirée à oublier"
		"blessure": return "Blessé dans le match"
		"serie": return "Deux défaites de suite"
	return ""

## Ligne « sa fiche » : visage, nom, poste, lien vers la fiche (onglet Parcours).
static func _fiche(app: Control, bloc: Control, recit: Dictionary, id: String, zone: Rect2) -> void:
	var ligne := D.rect(bloc, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	ligne.name = "RecitFiche"
	var joueur: Dictionary = Commune.trouver(app, id).get("joueur", {})
	Recit.visage(app, ligne, Rect2(14, 12, 68, 68), id, "RecitFicheVisage")
	D.text(ligne, 104, 44, str(joueur.get("name", recit.get("joueur", ""))), 28, Charte.CREME, 800, zone.size.x - 104 - 240)
	D.text(ligne, 104, 74, str(joueur.get("pos", "")), 22, Charte.GRIS_VERT, 600, zone.size.x - 104 - 240)
	var bouton := D.button(ligne, Rect2(zone.size.x - 214, 21, 190, 50), "Sa fiche", Recit.ouvrir_fiche.bind(app, id), false, "arrow", true, app.accent, "RecitBoutonFiche")
	C.style_bouton_contour(bouton, 23)
