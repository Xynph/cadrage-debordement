extends RefCounted
## Réception : courrier « Il y a un an » (19/12/2026), en fiche à la place de la lettre. structure A « carte-photo »
## (choix de Léo, 19/12/2026) : stade voilé, écussons, score, puis la rangée « il y a un an → aujourd'hui ». Données : `souvenir` du courrier (club-mail.cjs). Un clic ouvre l'Histoire du club ou la fiche du joueur.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Notation = preload("res://ui/notation_staff.gd")

static var Mail: Script:
	get: return load("res://ui/club_mail.gd")
static var Commune: Script:
	get: return load("res://ui/immersive08/fiche_commune.gd")
static var Recit: Script:
	get: return load("res://ui/immersive08/recit_defaite.gd")
static var TK: Script:
	get: return load("res://ui/immersive08/transfert_kit.gd")

const TYPE := "souvenir"
const HAUTEUR := 650.0
const PAS_MOT := 38.0

## Texte coupé aux mots pour tenir dans la largeur ; les retours à la ligne de la lettre sont gardés.
static func _lignes(texte: String, largeur: float) -> PackedStringArray:
	var out := PackedStringArray()
	for bloc: String in texte.split("\n", false):
		var ligne := ""
		for mot: String in bloc.split(" ", false):
			var essai := mot if ligne.is_empty() else ligne + " " + mot
			if not ligne.is_empty() and R.largeur(essai, 26, 600) > largeur:
				out.append(ligne)
				essai = mot
			ligne = essai
		if not ligne.is_empty(): out.append(ligne)
	return out

static func bloc_mail(app: Control, mail: Variant, largeur: float, sujet: String) -> Control:
	if not mail is Dictionary or str(mail.get("type", "")) != TYPE or not mail.get("souvenir") is Dictionary: return null
	var s: Dictionary = mail.souvenir.duplicate()
	s["joueur_id"] = str(mail.get("joueur", "")) if mail.get("joueur") is String else ""
	var bloc := Control.new()
	bloc.name = "InboxSouvenir"
	# Mémoire longue (30/12/2026) : le mot de l'expéditeur sous la photo, différent d'une lettre à l'autre.
	var mot := _lignes(str(mail.get("corps", "")), largeur - 24.0) if s.has("tour") else PackedStringArray()
	var haut := 0.0 if mot.is_empty() else 66.0 + mot.size() * PAS_MOT
	bloc.custom_minimum_size = Vector2(C.px(largeur), C.px(HAUTEUR + haut))
	bloc.set_meta("hauteur_px", float(C.px(HAUTEUR + haut)))
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	_carte(app, bloc, s, largeur, haut)
	if not mot.is_empty():
		D.text(bloc, 12, 524, sujet, 34, Charte.IVOIRE, 800, largeur - 24.0).name = "SouvenirSujet"
		for i in mot.size(): D.text(bloc, 12, 524 + (i + 1) * PAS_MOT + 4.0, mot[i], 26, Charte.IVOIRE_2, 600, largeur - 24.0).name = "SouvenirMot%d" % i
	return bloc

static func _saison(s: Dictionary) -> String:
	var an := int(s.get("saison", 0))
	return "%d-%02d" % [2025 + an - 1, (2025 + an) % 100]

static func _pilule(parent: Control, x: float, y: float, texte: String, couleur: Color, taille: int = 20) -> float:
	var l := R.largeur(texte, taille, 800) + 26.0
	var p := D.rect(parent, Rect2(x, y, l, taille + 16.0), Color(couleur, .18), 99, Color(couleur, .7))
	D.text(p, l / 2.0, taille + 4.0, texte, taille, couleur, 800, l, HORIZONTAL_ALIGNMENT_CENTER)
	return l

static func _lien(app: Control, cible: Control, s: Dictionary, nom: String) -> void:
	R.cliquable(cible, func(): Mail.open_screen(app, "histoire", ""), nom, "").tooltip_text = ""

## A : carte-photo, le stade du club voilé, les deux écussons et le score.
static func _carte(app: Control, bloc: Control, s: Dictionary, largeur: float, haut: float = 0.0) -> void:
	var club: Dictionary = app.model.get("club", {})
	var cadre := D.rect(bloc, Rect2(0, 0, largeur, 470), Charte.PANNEAU_2, 16)
	cadre.clip_contents = true
	var photo := G.club_picture({"id": int(club.get("id", 0)), "name": str(club.get("name", ""))}, "stadium", true, true)
	cadre.add_child(photo)
	D.place(photo, Rect2(0, 0, largeur, 470))
	D.rect(cadre, Rect2(0, 0, largeur, 470), Color(Charte.ARDOISE, .66))
	var fin := 28.0 + _pilule(cadre, 28, 24, _temps(s), Charte.IVOIRE_2)
	_pilule(cadre, maxf(228.0, fin + 16.0), 24, "S%d" % (int(s.get("semaine", 0)) + 1), Charte.IVOIRE_2)
	var genre := str(s.get("genre", ""))
	var etiquette: Variant = {"victoire": "PLUS LARGE VICTOIRE", "debut": str(s.get("moment", "")).to_upper(), "arrivee": "SIGNATURE", "depart": "DÉPART",
		"titre": "CHAMPIONS", "montee": "MONTÉE", "record": "RECORD", "selection": "PREMIÈRE SÉLECTION", "marquante": str({"derby": "DERBY GAGNÉ", "large": "LARGE VICTOIRE", "arrachee": "GAGNÉ D’UN RIEN"}.get(str(s.get("sorte", "")), ""))}.get(genre, "")
	D.text(cadre, largeur - 24, 52, etiquette, 22, Charte.VERT_CLAIR, 800, 560, HORIZONTAL_ALIGNMENT_RIGHT)
	var milieu := largeur / 2.0
	var faits_marquants := {"titre": "competition", "montee": "competition", "selection": "joueur", "record": "joueur"}
	if faits_marquants.has(genre) and not str(s.get(faits_marquants[genre], "")).is_empty():
		_moment(app, cadre, club, s, genre, str(s.get(faits_marquants[genre], "")), milieu, largeur)
	elif genre in ["victoire", "marquante", "record"]:
		TK.ecusson(app, cadre, Rect2(milieu - 600, 160, 150, 150), club.get("id", 0), str(club.get("name", "")))
		TK.ecusson(app, cadre, Rect2(milieu + 360, 160, 150, 150), int(s.get("adv", 0)), str(s.get("adversaire", "")))
		_score(cadre, milieu, s)
		_nom_ajuste(cadre, milieu + 435, 350, str(s.get("adversaire", "")).to_upper(), 28, 460.0, Charte.VERT_CLAIR)
	elif genre == "debut":
		TK.ecusson(app, cadre, Rect2(28, 120, 110, 110), club.get("id", 0), str(club.get("name", "")))
		TK.ecusson(app, cadre, Rect2(largeur - 138, 120, 110, 110), int(s.get("adv", 0)), str(s.get("adversaire", "")))
		_nom_ajuste(cadre, milieu, 215, str(s.get("joueur", "")).to_upper(), 84, largeur - 340.0, Charte.IVOIRE)
		var minute := int(s.get("minute", -1))
		if minute >= 0: D.text(cadre, milieu, 330, "%d′" % minute, 120, Charte.VERT_CLAIR, 800, 400, HORIZONTAL_ALIGNMENT_CENTER)
		var lieu := "%d – %d" % [int(s.get("pour", 0)), int(s.get("contre", 0))]
		if not str(s.get("adversaire", "")).is_empty(): lieu += "  ·  " + str(s.get("adversaire", "")).to_upper()
		_nom_ajuste(cadre, milieu, 430, lieu, 34, largeur - 80.0, Charte.IVOIRE_2)
	else:
		TK.ecusson(app, cadre, Rect2(milieu - 75, 110, 150, 150), club.get("id", 0), str(club.get("name", "")))
		_nom_ajuste(cadre, milieu, 340, str(s.get("joueur", "")).to_upper(), 84, largeur - 80.0, Charte.IVOIRE)
		var motif := str(s.get("motif", ""))
		if genre == "depart" and not motif.is_empty(): _nom_ajuste(cadre, milieu, 430, motif, 32, largeur - 80.0, Charte.IVOIRE_2)
	_comparatif(app, bloc, s, 490.0 + haut, largeur)
	_lien(app, cadre, s, "SouvenirOuvrir")

## « IL Y A DEUX ANS » : le délai du fait (absent des lettres d'avant : un an).
static func _temps(s: Dictionary) -> String:
	return str(s.get("temps", "Il y a un an")).to_upper()

## Titre, montée, sélection, record d'un joueur : l'écusson du club, le nom en grand, puis la finale, le pays ou le chiffre.
static func _moment(app: Control, cadre: Control, club: Dictionary, s: Dictionary, genre: String, nom: String, milieu: float, largeur: float) -> void:
	var joueur := str(s.get("joueur_id", ""))
	# Le visage du joueur tant que le jeu le connaît, sinon l'écusson du club.
	if not joueur.is_empty() and not (Commune.trouver(app, joueur).get("joueur", {}) as Dictionary).is_empty():
		Recit.visage(app, cadre, Rect2(milieu - 80, 90, 160, 160), joueur, "SouvenirVisage")
	else:
		TK.ecusson(app, cadre, Rect2(milieu - 75, 100, 150, 150), club.get("id", 0), str(club.get("name", "")))
	_nom_ajuste(cadre, milieu, 338, nom.to_upper(), 76, largeur - 80.0, Charte.IVOIRE)
	var ligne := ""
	if genre == "selection": ligne = str(s.get("nation", ""))
	elif genre == "record": ligne = str(s.get("valeur", ""))
	elif int(s.get("adv", -1)) >= 0 and int(s.get("contre", -1)) >= 0: ligne = "FINALE  ·  %d – %d  ·  %s" % [int(s.get("pour", 0)), int(s.get("contre", 0)), str(s.get("adversaire", ""))]
	if not ligne.is_empty(): _nom_ajuste(cadre, milieu, 428, ligne.to_upper(), 36, largeur - 80.0, Charte.VERT_CLAIR)

static func _score(cadre: Control, milieu: float, s: Dictionary) -> void:
	D.text(cadre, milieu - 170, 320, "%d" % int(s.get("pour", 0)), 180, Charte.IVOIRE, 800, 300, HORIZONTAL_ALIGNMENT_RIGHT)
	D.text(cadre, milieu, 310, "–", 120, Charte.IVOIRE_3, 600, 60, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(cadre, milieu + 100, 320, "%d" % int(s.get("contre", 0)), 180, Charte.IVOIRE_2, 800, 300)

## Texte centré en x, jamais coupé : la taille diminue jusqu'à 40 % puis le texte passe sur deux lignes.
static func _nom_ajuste(parent: Control, x: float, y: float, texte: String, taille: int, largeur: float, couleur: Color) -> void:
	var t := taille
	while t > int(taille * 0.4) and R.largeur(texte, t, 800) > largeur: t -= 2
	if R.largeur(texte, t, 800) <= largeur:
		D.text(parent, x, y, texte, t, couleur, 800, largeur, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var mots := texte.split(" ")
	var moitie := int(ceil(mots.size() / 2.0))
	var haut := " ".join(mots.slice(0, moitie))
	var bas := " ".join(mots.slice(moitie))
	D.text(parent, x, y - t * 0.55, haut, t, couleur, 800, largeur, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(parent, x, y + t * 0.55, bas, t, couleur, 800, largeur, HORIZONTAL_ALIGNMENT_CENTER)

## « Il y a un an → aujourd'hui » : bilan de la saison passée et de la saison en cours (mémoire du club), ▲▼ avec le chiffre.
static func _comparatif(app: Control, bloc: Control, s: Dictionary, y: float, largeur: float) -> void:
	var m: Variant = app.model.get("clubLife", {}).get("memoireClub")
	if not m is Dictionary or not (m.get("saisons") is Array) or (m.saisons as Array).is_empty() or not m.get("courant") is Dictionary: return
	var avant: Dictionary = {}
	for l: Variant in m.saisons:
		if l is Dictionary and int(l.get("saison", -1)) == int(s.get("saison", int(m.get("saison", 0)) - 1)): avant = l.get("bilan", {})
	if avant.is_empty(): return
	var apres: Dictionary = m.courant.get("bilan", {})
	var cases := [["VICTOIRES", "v", 1], ["NULS", "n", 0], ["DÉFAITES", "d", -1]]
	var l := (largeur - 2 * 14.0) / 3.0
	for i in cases.size():
		var k := str(cases[i][1])
		var t := D.rect(bloc, Rect2(i * (l + 14.0), y, l, 150), Charte.PANNEAU_2, 12)
		t.name = "SouvenirComparatif%d" % i
		D.text(t, l / 2.0, 36, _temps(s) + "  →  AUJOURD’HUI", 15, Charte.IVOIRE_3, 700, l - 12.0, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(t, l / 2.0 - 60, 100, "%d" % int(avant.get(k, 0)), 60, Charte.IVOIRE_2, 800, 120, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(t, l / 2.0, 98, "→", 40, Charte.IVOIRE_3, 600, 60, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(t, l / 2.0 + 60, 100, "%d" % int(apres.get(k, 0)), 60, _couleur(int(avant.get(k, 0)), int(apres.get(k, 0)), int(cases[i][2])), 800, 120, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(t, l / 2.0, 134, str(cases[i][0]), 18, Charte.IVOIRE_3, 700, l - 12.0, HORIZONTAL_ALIGNMENT_CENTER)

## Bon = vert, mauvais = rouge selon le sens métier (sens 1 : plus c'est haut mieux c'est ; -1 : plus c'est bas mieux c'est ; 0 : neutre).
static func _couleur(avant: int, apres: int, sens: int) -> Color:
	if sens == 0 or avant == apres: return Charte.IVOIRE
	return Charte.GAIN if (apres - avant) * sens > 0 else Charte.PERTE
