extends RefCounted
## Réception : lettres du conseil (avertissement, ultimatum, sursis, renvoi) et des clubs (banc proposé). Le président du
## club au moment de la lettre, son blason, et sous la carte ce que la lettre dit déjà en chiffres : rang contre objectif,
## confiance jugée, échéance. Données : club_mail.conseil (club-mail.cjs, conseilDuMail) ; rien n'est calculé ici.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Arbitre = preload("res://ui/immersive08/reception_arbitre.gd")

const HAUTEUR := 136.0
const ECART := 16.0
const BADGE := 108.0

static func donnees(message: Dictionary) -> Dictionary:
	var mail: Variant = message.get("club_mail")
	if not mail is Dictionary or not mail.get("conseil") is Dictionary: return {}
	return mail.conseil

static func club(app: Control, conseil: Dictionary) -> Dictionary:
	var id: Variant = conseil.get("club")
	var actuel: Variant = app.model.get("club")
	if actuel is Dictionary and actuel.get("id") != null and id != null and int(actuel.id) == int(id): return actuel
	var trouve := Arbitre._club(app, id)
	return trouve if not trouve.is_empty() else load("res://ui/immersive08/career_mobilite.gd")._identite(app, int(id))

static func _nom_club(app: Control, conseil: Dictionary) -> String:
	var fiche := club(app, conseil)
	return G.club_name(fiche) if not fiche.is_empty() else str(conseil.get("nom", ""))

## Sujet de la carte à grand visage : le président d'alors ; s'il a changé depuis, le blason du club, jamais un autre visage.
static func sujet(app: Control, message: Dictionary) -> Dictionary:
	var conseil := donnees(message)
	if conseil.is_empty(): return {}
	var nom := _nom_club(app, conseil)
	var fiche := club(app, conseil)
	if not conseil.get("president") is Dictionary: return {"ecusson": fiche, "titre": nom, "role": "Le président"} if not fiche.is_empty() else {}
	return {"personne": {"id": str(conseil.president.id), "name": str(conseil.president.nom), "age": 61}, "role": "Président · " + nom, "club": fiche}

## Blason du club posé au bord du grand visage, sur un disque de la couleur de la carte.
static func badge(carte: Control, fiche: Dictionary, zone: Rect2) -> void:
	if fiche.is_empty(): return
	var disque := D.rect(carte, Rect2(zone.end.x - BADGE + 10.0, zone.end.y - BADGE + 10.0, BADGE, BADGE), Charte.PANNEAU_2, Charte.RAYON_PILULE)
	disque.name = "InboxConseilBlason"
	Arbitre._blason(disque, fiche, Rect2(13, 13, BADGE - 26, BADGE - 26))
	for n: Node in disque.find_children("*", "Control", true, false): (n as Control).tooltip_text = ""

static func ordinal(n: int) -> String: return "1er" if n == 1 else "%de" % n

static func _n(conseil: Dictionary, cle: String) -> int:
	var v: Variant = conseil.get(cle)
	return int(v) if v is int or v is float else -1

## Chiffre ou mot en grand, réduit jusqu'à tenir dans sa largeur. Rend la largeur écrite.
static func _valeur(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, largeur: float, nom: String = "") -> float:
	var police: Font = Charte.TITRE_FICHE
	while taille > 24 and police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density > largeur - 4.0: taille -= 2
	var l := D.text(parent, x, base, texte, taille, couleur, 800, largeur)
	l.add_theme_font_override("font", police)
	var px := l.get_theme_font_size("font_size")
	l.size = Vector2(C.px(largeur), police.get_height(px))
	l.position.y = C.px(base) - police.get_ascent(px)
	l.tooltip_text = ""
	if not nom.is_empty(): l.name = nom
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / C.density

static func _petit(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, largeur: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	D.text(parent, x, base, texte, taille, couleur, 700, largeur, align).tooltip_text = ""

static func couleur_confiance(v: float) -> Color:
	return Charte.PERTE if v < 40.0 else Charte.INTENSIF if v < 55.0 else Charte.GAIN

## Tuiles sous la carte ; null si la lettre ne dit aucun chiffre. Hauteur connue (meta « hauteur_px »).
static func tuiles(message: Dictionary, largeur: float) -> Control:
	var c := donnees(message)
	if c.is_empty(): return null
	var liste: Array = []
	if _n(c, "rang") > 0 and _n(c, "total") > 1: liste.append(["rang", 1.75])
	if c.get("confiance") is int or c.get("confiance") is float: liste.append(["confiance", 1.0])
	if _n(c, "aAtteindre") > 0: liste.append(["garder", 1.0])
	if c.get("echeance") is String: liste.append(["echeance", 1.0])
	if c.get("duree") is String: liste.append(["duree", 1.0])
	if _n(c, "matchs") > 0: liste.append(["matchs", .8])
	if c.get("championnat") is String: liste.append(["championnat", 1.2])
	if liste.is_empty(): return null
	var rangee := Control.new()
	rangee.name = "InboxConseilTuiles"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.custom_minimum_size.y = C.px(HAUTEUR)
	rangee.set_meta("hauteur_px", float(C.px(HAUTEUR)))
	var poids := 0.0
	for t: Array in liste: poids += float(t[1])
	var unite := (largeur - ECART * (liste.size() - 1)) / poids
	var x := 0.0
	for t: Array in liste:
		var w := unite * float(t[1])
		var tuile := D.rect(rangee, Rect2(x, 0, w, HAUTEUR), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		tuile.name = "InboxConseil_" + str(t[0])
		_remplir(tuile, str(t[0]), c, w)
		x += w + ECART
	return rangee

static func _remplir(tuile: Control, cle: String, c: Dictionary, w: float) -> void:
	var l := w - 44.0
	match cle:
		"rang": _classement(tuile, c, w)
		"confiance":
			var v := clampf(float(c.confiance), 0.0, 100.0)
			_petit(tuile, 22, 34, "CONFIANCE DU CONSEIL", 17, C.MUTED, l)
			var large := _valeur(tuile, 22, 88, str(roundi(v)), 44, couleur_confiance(v), 90, "InboxConseilConfiance")
			_petit(tuile, 22 + large + 8, 88, "/ 100", 20, C.MUTED, 80)
			D.bar(tuile, Rect2(22, 106, l, 12), v, couleur_confiance(v))
		"garder":
			_petit(tuile, 22, 34, "POUR GARDER TON POSTE", 17, C.MUTED, l)
			_valeur(tuile, 22, 88, ordinal(_n(c, "aAtteindre")) + " au moins", 40, C.IVORY, l)
			if _n(c, "journees") > 0: _petit(tuile, 22, 119, "%d journée%s à jouer" % [_n(c, "journees"), "s" if _n(c, "journees") > 1 else ""], 20, C.MUTED, l)
		"echeance":
			_petit(tuile, 22, 34, "ÉCHÉANCE", 17, C.MUTED, l)
			_valeur(tuile, 22, 88, str(c.echeance), 40, Charte.INTENSIF, l)
			if _n(c, "semaines") > 0: _petit(tuile, 22, 119, "Délai : %d semaine%s" % [_n(c, "semaines"), "s" if _n(c, "semaines") > 1 else ""], 20, C.MUTED, l)
		"duree":
			_petit(tuile, 22, 34, "À LA TÊTE DU CLUB", 17, C.MUTED, l)
			_valeur(tuile, 22, 94, str(c.duree), 40, C.IVORY, l)
		"matchs":
			_petit(tuile, 22, 34, "À JOUER", 17, C.MUTED, l)
			_valeur(tuile, 22, 88, "%d match%s" % [_n(c, "matchs"), "s" if _n(c, "matchs") > 1 else ""], 40, C.IVORY, l)
			_petit(tuile, 22, 119, "de championnat", 20, C.MUTED, l)
		"championnat":
			_petit(tuile, 22, 34, "CHAMPIONNAT", 17, C.MUTED, l)
			_valeur(tuile, 22, 94, str(c.championnat), 36, C.IVORY, l)

## Rang contre objectif : les places du championnat en cases, celles de l'objectif teintées, celle du club pleine.
static func _classement(tuile: Control, c: Dictionary, w: float) -> void:
	var rang := _n(c, "rang")
	var total := _n(c, "total")
	var objectif := _n(c, "objectif")
	var avant := _n(c, "avant")
	var teinte: Color = C.IVORY if objectif < 1 else Charte.GAIN if rang <= objectif else Charte.PERTE
	_petit(tuile, 22, 34, "CLASSEMENT", 17, C.MUTED, 180)
	var large := _valeur(tuile, 22, 88, ordinal(rang), 44, teinte, 110, "InboxConseilRang")
	_petit(tuile, 22 + large + 8, 88, "sur %d" % total, 20, C.MUTED, 90)
	if avant > 0: _petit(tuile, 22 + large + 108, 88, "%s à l’ultimatum" % ordinal(avant), 20, C.MUTED, 190)
	if objectif > 0:
		_petit(tuile, w - 22, 34, "OBJECTIF", 17, C.MUTED, 160, HORIZONTAL_ALIGNMENT_RIGHT)
		var mot: String = load("res://ui/objectif_club.gd").mot(objectif)
		var lo: float = Charte.TITRE_FICHE.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(44))).x / C.density + 8.0
		_valeur(tuile, w - 22 - lo, 88, mot, 44, C.IVORY, lo + 4.0, "InboxConseilObjectif")
	var pas := (w - 44.0 + 4.0) / total
	for i in range(1, total + 1):
		var couleur: Color = Color(Charte.GAIN, .38) if i <= objectif else Charte.FILET.lightened(.1)
		if i == avant: couleur = Charte.GRIS_VERT
		if i == rang: couleur = teinte
		var haut := 16.0 if i == rang else 10.0
		D.rect(tuile, Rect2(22 + (i - 1) * pas, 112 - haut / 2.0, pas - 4.0, haut), couleur, Charte.RAYON_PILULE)
