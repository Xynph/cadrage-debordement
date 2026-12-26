extends RefCounted
## Réception › courrier « débuts d'un jeune » (premier moment d'un jeune formé au club : convocation, titularisation, essai).
## Le bandeau du pied de la Réception n'existe plus (Léo, 22/12/2026) : ce qu'il disait est dans ce courrier, sous la carte
## du joueur (nom, poste, âge, Niveau) : le moment et sa minute, le score du match, le centre ou « Formé au club », et le
## Niveau de l'arrivée à aujourd'hui. « Ouvrir · Parcours du joueur » reste au pied du courrier. Aucune phrase ni infobulle.
const SemaineDate = preload("res://ui/semaine_date.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/creation_options/kit.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Parcours = preload("res://ui/immersive08/fiche_parcours.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")

const TYPE := "debut_jeune"
const HAUTEUR := 150.0
const MOTS := {1: "Convocation", 2: "Titulaire", 3: "Essai"}

## Le jeune est-il du club actuel (effectif ou centre) ? Un courrier non lu d'un ancien club n'a plus cette fiche.
static func du_club(app: Control, mail: Dictionary) -> bool:
	# Courrier estampillé du club du manager au moment de l'annonce : un autre club (jeune recruté depuis) = pas formé ici.
	var annonce: Variant = mail.get("debut", {}).get("club")
	var actuel: Variant = app.model.get("club", {}).get("id")
	if annonce != null and actuel != null and int(annonce) != int(actuel): return false
	var id := str(mail.get("joueur", ""))
	return not Commune.trouver(app, id, "squad").is_empty() or not Commune.trouver(app, id, "academy").is_empty()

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

## Texte qui tient dans `largeur` sans être coupé : taille réduite jusqu'à `mini`, puis deux lignes ; `base_sur_deux` (si
## positif) = base de la première ligne quand il passe sur deux lignes (sinon la première garde `base`, la seconde descend).
static func tenir(parent: Node, x: float, base: float, texte: String, taille: int, mini: int, couleur: Color, poids: int, largeur: float, base_sur_deux: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := _t(parent, x, base, texte, taille, couleur, poids, largeur, align)
	var police: Font = l.get_theme_font("font")
	var choisie := taille
	while choisie > mini and police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(choisie))).x > C.px(largeur):
		choisie -= 2
	var px := maxi(C.plancher, C.px(choisie))
	l.add_theme_font_size_override("font_size", px)
	var haut := police.get_height(px)
	var sur_deux := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > C.px(largeur)
	l.position.y = C.px(base_sur_deux if sur_deux and base_sur_deux >= 0.0 else base) - police.get_ascent(px)
	if sur_deux:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		l.size = Vector2(C.px(largeur), haut * 2.0)
	else:
		l.size = Vector2(C.px(largeur), haut)
	return l

## Fiche du moment, à la place du texte du courrier ; null si le journal ne le connaît plus ou si le jeune est parti (le
## texte du courrier reste alors). Hauteur connue (meta « hauteur_px »).
static func bloc_mail(app: Control, message: Dictionary, largeur: float) -> Control:
	var mail: Dictionary = message.club_mail if message.get("club_mail") is Dictionary else {}
	if str(mail.get("type", "")) != TYPE or not du_club(app, mail): return null
	var m := _moment(app, mail)
	if m.is_empty(): return null
	var id := str(mail.get("joueur", ""))
	var genre := int(mail.get("debut", {}).get("genre", 0))
	var bloc := Control.new()
	bloc.name = "InboxDebutFiche"
	bloc.set_meta("joueur", id)
	bloc.custom_minimum_size = Vector2(0, C.px(HAUTEUR))
	bloc.set_meta("hauteur_px", float(C.px(HAUTEUR)))
	var fond := D.rect(bloc, Rect2(0, 0, largeur, HAUTEUR), Charte.PANNEAU_2, 12)
	Charte.sans_ombre(fond.get_theme_stylebox("panel") as StyleBoxFlat)
	var trouve := Commune.trouver(app, id)
	var joueur: Dictionary = trouve.get("joueur", {}) if trouve.get("joueur") is Dictionary else {}
	# Le moment, sa minute (essai) ou sa semaine, et d'où vient le jeune.
	_t(bloc, 24, 54, str(MOTS.get(genre, "")).to_upper(), 38, Charte.IVOIRE, 700, 330).name = "DebutMoment"
	_t(bloc, 24, 90, "%de minute" % int(m.minute) if int(m.minute) >= 0 and genre == 3 else SemaineDate.debut(app.model, int(m.semaine)), 24, Charte.IVOIRE_2, 600, 330).name = "DebutQuand"
	# « Académie » tant qu'il est au centre (appelé pour un match compris) ; promu sous contrat pro : « Formé au club ».
	var au_centre := str(trouve.get("source", "")) == "academy" or bool(joueur.get("espoirLoan", false)) or bool(joueur.get("academy", false))
	_t(bloc, 28, 124, "Académie" if au_centre else "Formé au club", 22, Charte.IVOIRE_2, 500, 330).name = "DebutDetails"
	# Score du match, de notre point de vue.
	var sx := 390.0
	var eux := Kit.club_name(app, m.adversaire, "")
	tenir(bloc, sx, 62, str(app.model.get("club", {}).get("name", "")), 28, 22, Charte.VERT_CLAIR, 600, 440).name = "DebutClubNous"
	_t(bloc, sx + 530.0, 64, str(m.pour), 42, Charte.IVOIRE, 600, 80, HORIZONTAL_ALIGNMENT_RIGHT).name = "DebutPour"
	tenir(bloc, sx, 114, eux, 28, 22, Charte.IVOIRE_2, 600, 440).name = "DebutClubEux"
	_t(bloc, sx + 530.0, 116, str(m.contre), 42, Charte.IVOIRE_2, 600, 80, HORIZONTAL_ALIGNMENT_RIGHT).name = "DebutContre"
	# Niveau, en lettres : de l'arrivée à aujourd'hui (la même note que sur la fiche).
	var etapes: Array = []
	var venue := Parcours.arrivee(app, id)
	if not joueur.is_empty():
		if not venue.is_empty() and int(venue.niveau) >= 0: etapes.append(Notation.lettre_passee(app.model, joueur, venue.niveau, true))
		etapes.append(Notation.lettre_niveau(app.model, joueur, true))
	var retenues: Array = []
	for l: Dictionary in etapes:
		if int(l.get("bas", -1)) < 0: continue
		if retenues.is_empty() or Notation.texte_note(retenues[retenues.size() - 1]) != Notation.texte_note(l): retenues.append(l)
	var taille := 56.0
	var total := 0.0
	for k in retenues.size(): total += Notation.largeur_note(retenues[k], taille) + (50.0 if k > 0 else 0.0)
	var centre := largeur - 200.0
	if not retenues.is_empty(): _t(bloc, centre, 44, "DEPUIS L'ARRIVÉE" if retenues.size() > 1 else "NIVEAU", 18, Charte.IVOIRE_2, 700, 300, HORIZONTAL_ALIGNMENT_CENTER)
	var cx := centre - total / 2.0
	for k in retenues.size():
		if k > 0:
			_t(bloc, cx + 25, 108, "→", 32, Charte.IVOIRE_2, 500, 50, HORIZONTAL_ALIGNMENT_CENTER)
			cx += 50.0
		Notation.pastille_note(bloc, cx, 94, retenues[k], taille, "DebutNiveau%d" % k)
		cx += Notation.largeur_note(retenues[k], taille)
	Parcours.sans_infobulle(bloc)
	for noeud: Node in bloc.find_children("*", "Control", true, false): (noeud as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bloc
