extends RefCounted
## Réception › bandeau « débuts d'un jeune » (maquette B du 14/12/2026, choix de Léo) : quand un jeune du club vit un
## premier moment (convocation, titularisation, essai), un bandeau pleine largeur, liseré et mot doré, s'installe au pied
## du Courrier tant que son courrier n'est pas lu : le moment et sa minute, le nom, le score du match, le Niveau.
## Un clic ouvre le Parcours de sa fiche. Aucune phrase, aucune infobulle.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/creation_options/kit.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Parcours = preload("res://ui/immersive08/fiche_parcours.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")

const TYPE := "debut_jeune"
const HAUTEUR := 214.0
const MOTS := {1: "Convocation", 2: "Titulaire", 3: "Essai"}

## Courrier « débuts » le plus récent encore non lu ({} s'il n'y en a pas).
static func courrier(messages: Array, marks: Dictionary) -> Dictionary:
	var trouve := {}
	for message: Dictionary in messages:
		var mail: Dictionary = message.get("club_mail", {})
		if str(mail.get("type", "")) != TYPE or marks.get(message.id, {}).get("read", false): continue
		if trouve.is_empty() or str(message.id).trim_prefix("mail-").to_int() > str(trouve.id).trim_prefix("mail-").to_int(): trouve = message
	return trouve

## Moment du courrier dans le journal du moteur : celui du genre annoncé (1, 2 ou 3) pour ce joueur.
static func _moment(app: Control, mail: Dictionary) -> Dictionary:
	var genre := int(mail.get("debut", {}).get("genre", 0))
	var trouve := {}
	for m: Dictionary in Parcours.moments(app, str(mail.get("joueur", ""))):
		if int(m.moment) == genre: trouve = m
	return trouve

static func _t(parent: Node, x: float, base: float, texte: String, taille: int, couleur: Color, poids: int, largeur: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, base, texte, taille, couleur, poids, largeur, align)
	l.tooltip_text = ""
	return l

## Bandeau posé dans `zone` (unités de la page) ; `ouvrir` est appelé au clic ou à Entrée.
static func construire(page: Control, app: Control, message: Dictionary, zone: Rect2, ouvrir: Callable) -> Panel:
	var mail: Dictionary = message.get("club_mail", {})
	var id := str(mail.get("joueur", ""))
	var genre := int(mail.get("debut", {}).get("genre", 0))
	var m := _moment(app, mail)
	var bandeau := D.panel(page, zone, "", "", "", "InboxDebutBandeau")
	bandeau.add_theme_stylebox_override("panel", Charte.style_panneau(C.PANEL, maxi(3, C.px(24)), 0))
	bandeau.set_meta("joueur", id)
	var largeur := zone.size.x
	# Liseré doré à gauche (le seul doré plein du bandeau), mot du moment et sa minute.
	D.rect(bandeau, Rect2(0, 0, 16, zone.size.y), Charte.OR)
	_t(bandeau, 64, 128, str(MOTS.get(genre, "")).to_upper(), 120, Charte.OR, 700, 640).name = "DebutMoment"
	var quand := ""
	if not m.is_empty():
		quand = "%de minute" % int(m.minute) if int(m.minute) >= 0 and genre == 3 else "S%d" % (int(m.semaine) + 1)
	_t(bandeau, 68, 178, quand, 32, Charte.IVOIRE_2, 600, 640).name = "DebutQuand"
	# Nom du jeune et ce qu'on sait de lui.
	var joueur: Dictionary = Commune.trouver(app, id, "squad")
	var x := 700.0
	_t(bandeau, x, 56, str(Parcours.MOMENTS.get(genre, "")).to_upper(), 26, Charte.OR, 600, 640)
	_t(bandeau, x, 126, str(joueur.get("name", str(mail.get("sujet", "")).split(" : ")[-1])), 68, Charte.IVOIRE, 600, 900).name = "DebutNom"
	var details: Array[String] = []
	var poste := str(mail.get("debut", {}).get("poste", ""))
	if poste != "": details.append(poste)
	var age := str(int(float(mail.get("debut", {}).get("age", 0)))) if str(mail.get("debut", {}).get("age", "")) != "" else ""
	if age != "": details.append("%s ans" % age)
	details.append("Académie" if id.begins_with("academy-") or id.begins_with("youth-") else "Formé au club")
	_t(bandeau, x, 176, " · ".join(details), 28, Charte.IVOIRE_2, 500, 900)
	# Score du match, de notre point de vue.
	if not m.is_empty():
		var sx := 1150.0
		var nous := str(app.model.get("club", {}).get("name", ""))
		var eux := Kit.club_name(app, m.adversaire, "")
		_t(bandeau, sx, 84, nous, 36, Charte.VERT_CLAIR, 600, 420)
		_t(bandeau, sx + 560.0, 90, str(m.pour), 68, Charte.IVOIRE, 600, 130, HORIZONTAL_ALIGNMENT_RIGHT).name = "DebutPour"
		_t(bandeau, sx, 162, eux, 36, Charte.IVOIRE_2, 600, 420)
		_t(bandeau, sx + 560.0, 168, str(m.contre), 68, Charte.IVOIRE_2, 600, 130, HORIZONTAL_ALIGNMENT_RIGHT).name = "DebutContre"
	# Niveau : de l'arrivée au moment, en lettres.
	var nx := largeur - 330.0
	_t(bandeau, nx + 150.0, 56, "NIVEAU", 26, Charte.IVOIRE_2, 600, 300, HORIZONTAL_ALIGNMENT_CENTER)
	var etapes: Array = []
	var venue := Parcours.arrivee(app, id)
	if not joueur.is_empty():
		if not venue.is_empty() and int(venue.niveau) >= 0: etapes.append(Notation.lettre_passee(app.model, joueur, venue.niveau, true))
		if not m.is_empty() and int(m.niveau) >= 0: etapes.append(Notation.lettre_passee(app.model, joueur, m.niveau, true))
	var retenues: Array = []
	for l: Dictionary in etapes:
		if int(l.get("bas", -1)) < 0: continue
		if retenues.is_empty() or Notation.texte_note(retenues[retenues.size() - 1]) != Notation.texte_note(l): retenues.append(l)
	var taille := 80.0
	var total := 0.0
	for k in retenues.size(): total += Notation.largeur_note(retenues[k], taille) + (60.0 if k > 0 else 0.0)
	var cx := nx + 150.0 - total / 2.0
	for k in retenues.size():
		if k > 0:
			_t(bandeau, cx, 150, "→", 48, Charte.IVOIRE_2, 500, 60, HORIZONTAL_ALIGNMENT_CENTER)
			cx += 60.0
		Notation.pastille_note(bandeau, cx, 128, retenues[k], taille, "DebutNiveau%d" % k)
		cx += Notation.largeur_note(retenues[k], taille)
	# Toute la surface est un bouton (clic, Entrée, manette) ; focus doré.
	var bouton := Button.new()
	bouton.name = "InboxDebutOuvrir"
	bouton.flat = true
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	bouton.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	bouton.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	var focus := C.box(Color.TRANSPARENT, Charte.OR, maxi(3, C.px(24)), 0)
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bandeau.add_child(bouton)
	D.place(bouton, Rect2(0, 0, zone.size.x, zone.size.y))
	bouton.pressed.connect(ouvrir)
	Parcours.sans_infobulle(bandeau)
	return bandeau
