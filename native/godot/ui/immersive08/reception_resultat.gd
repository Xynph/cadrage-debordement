extends RefCounted
## Réception : courrier « Résultat international ». Score en géant entre les deux drapeaux, marqueurs en visages sous leur
## sélection, homme du match au centre. Données : international_event.resultat (international-native.cjs, avecResultats).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Selections = preload("res://ui/international_view.gd")
const Tableau = preload("res://ui/immersive08/reception_tableau.gd")
const Conseil = preload("res://ui/immersive08/reception_conseil.gd")

const HAUT_SCORE := 300.0
const ECART := 16.0

static func donnees(message: Dictionary) -> Dictionary:
	var event: Variant = message.get("international_event")
	return event.resultat if event is Dictionary and event.get("resultat") is Dictionary else {}

static func _equipe(app: Control, id: Variant) -> Dictionary:
	var e := Selections.team_by_id(app.model, str(id))
	return e if not e.is_empty() else {"id": str(id), "name": str(id)}

static func _texte(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, poids: int, largeur: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, base, texte, taille, couleur, poids, largeur, align)
	l.tooltip_text = ""
	return l

static func _titre(parent: Control, centre: float, base: float, texte: String, taille: int, couleur: Color, largeur: float, nom: String = "") -> void:
	var police: Font = Charte.TITRE_FICHE
	while taille > 24 and police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density > largeur - 6.0: taille -= 2
	var l := _texte(parent, centre, base, texte, taille, couleur, 800, largeur, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", police)
	var px := l.get_theme_font_size("font_size")
	l.size = Vector2(C.px(largeur), police.get_height(px))
	l.position = Vector2(C.px(centre - largeur / 2.0), C.px(base) - police.get_ascent(px))
	if not nom.is_empty(): l.name = nom

static func _visage(parent: Control, fiche: Dictionary, zone: Rect2, anneau: Color) -> void:
	var personne := fiche.duplicate()
	personne.id = str(fiche.joueur) if fiche.get("joueur") != null else ""
	personne.name = str(fiche.get("nom", ""))
	Tableau._visage(parent, personne, zone, anneau)
	for n: Node in parent.find_children("*", "TextureRect", true, false): (n as Control).tooltip_text = ""

## Bloc à la place du texte ; null si le courrier n'est pas un résultat connu. Hauteur connue (meta « hauteur_px »).
static func bloc_mail(app: Control, message: Dictionary, largeur: float) -> Control:
	var r := donnees(message)
	if r.is_empty(): return null
	var bloc := Control.new()
	bloc.name = "InboxResultat"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var haut := _score(app, bloc, message, r, largeur)
	if bool(r.get("compteRendu", false)):
		haut += ECART
		haut += _marqueurs(app, bloc, r, largeur, haut)
	bloc.custom_minimum_size.y = C.px(haut)
	bloc.set_meta("hauteur_px", float(C.px(haut)))
	return bloc

static func _score(app: Control, bloc: Control, message: Dictionary, r: Dictionary, largeur: float) -> float:
	var carte := D.rect(bloc, Rect2(0, 0, largeur, HAUT_SCORE), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "InboxResultatScore"
	var centre := largeur / 2.0
	_texte(carte, centre, 40, str(r.get("competition", "")), 22, C.MUTED, 700, largeur - 80, HORIZONTAL_ALIGNMENT_CENTER)
	_titre(carte, centre, 186, "%d – %d" % [int(r.score[0]), int(r.score[1])], 128, C.IVORY, 480, "InboxResultatChiffres")
	var ids := [r.home, r.away]
	for i in 2:
		var equipe := _equipe(app, ids[i])
		var cx := 190.0 if i == 0 else largeur - 190.0
		var drapeau := Selections.nation_badge(equipe, C.px(210))
		carte.add_child(drapeau)
		D.place(drapeau, Rect2(cx - 105, 72, 210, 140))
		_titre(carte, cx, 262, str(equipe.get("name", "")), 36, C.IVORY, 340, "InboxResultatEquipe%d" % i)
	var mienne := str(message.international_event.get("nation", ""))
	if mienne in [str(r.home), str(r.away)]:
		var k := 0 if mienne == str(r.home) else 1
		var ecart := int(r.score[k]) - int(r.score[1 - k])
		var gagne: bool = ecart > 0 or ecart == 0 and str(r.get("vainqueur", "")) == mienne
		var nul: bool = ecart == 0 and not bool(r.get("tirs", false))
		var mot := "MATCH NUL" if nul else ("VICTOIRE" if gagne else "DÉFAITE") + (" AUX TIRS AU BUT" if bool(r.get("tirs", false)) else "")
		var teinte: Color = Charte.GRIS_VERT if nul else Charte.GAIN if gagne else Charte.PERTE
		var w := C.font(800).get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(24)).x / C.density + 48.0
		var pilule := D.rect(carte, Rect2(centre - w / 2.0, 220, w, 44), teinte, Charte.RAYON_PILULE)
		pilule.name = "InboxResultatIssue"
		_texte(pilule, w / 2.0, 31, mot, 24, Charte.PANNEAU, 800, w - 12, HORIZONTAL_ALIGNMENT_CENTER)
	elif bool(r.get("tirs", false)): _texte(carte, centre, 250, _equipe(app, r.vainqueur).get("name", "") + " aux tirs au but", 24, C.IVORY, 700, 480, HORIZONTAL_ALIGNMENT_CENTER)
	return HAUT_SCORE

## Marqueurs de chaque camp, sous leur drapeau ; homme du match entre les deux.
static func _marqueurs(app: Control, bloc: Control, r: Dictionary, largeur: float, y: float) -> float:
	var homme: Dictionary = r.homme if r.get("homme") is Dictionary else {}
	var milieu := 300.0 if not homme.is_empty() else 0.0
	var w := (largeur - milieu - ECART * (2.0 if milieu > 0.0 else 1.0)) / 2.0
	var camps := [[], []]
	for e: Dictionary in r.get("essais", []): (camps[0 if str(e.get("nation")) == str(r.home) else 1] as Array).append(e)
	var n := maxi((camps[0] as Array).size(), (camps[1] as Array).size())
	var ligne := 74.0 if n <= 4 else 62.0 if n <= 5 else 52.0
	var hauteur := maxf(64.0 + n * ligne + 14.0, 292.0 if milieu > 0.0 else 150.0)
	for i in 2:
		var carte := D.rect(bloc, Rect2(0.0 if i == 0 else largeur - w, y, w, hauteur), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = "InboxResultatMarqueurs%d" % i
		_texte(carte, 22, 38, "ESSAIS", 18, C.MUTED, 800, w - 44)
		var liste: Array = camps[i]
		if liste.is_empty(): _texte(carte, 22, 90, "Aucun essai", 24, C.MUTED, 600, w - 44)
		for k in liste.size():
			var e: Dictionary = liste[k]
			var cote := ligne - 10.0
			var haut := 58.0 + k * ligne
			_visage(carte, e, Rect2(22, haut, cote, cote), Charte.MORAL)
			var fois := int(e.get("n", 1))
			Conseil._valeur(carte, 22.0 + cote + 16.0, haut + cote / 2.0 + 10.0, str(e.nom), 28, C.IVORY, w - cote - 60.0 - (76.0 if fois > 1 else 0.0))
			if fois > 1:
				var pastille := D.rect(carte, Rect2(w - 82, haut + cote / 2.0 - 17, 60, 34), Charte.GAIN, Charte.RAYON_PILULE)
				_texte(pastille, 30, 25, "× %d" % fois, 22, Charte.PANNEAU, 800, 56, HORIZONTAL_ALIGNMENT_CENTER)
	if milieu > 0.0:
		var carte := D.rect(bloc, Rect2(w + ECART, y, milieu, hauteur), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = "InboxResultatHomme"
		var c := milieu / 2.0
		var decale := (hauteur - 292.0) / 2.0
		_texte(carte, c, 38, "Homme du match", 22, Charte.DORE, 800, milieu - 24, HORIZONTAL_ALIGNMENT_CENTER)
		_visage(carte, homme, Rect2(c - 78, 56 + decale, 156, 156), Charte.DORE)
		_titre(carte, c, 250 + decale, str(homme.nom), 30, C.IVORY, milieu - 24, "InboxResultatHommeNom")
		if homme.get("nation") != null: _texte(carte, c, 278 + decale, str(_equipe(app, homme.nation).get("name", "")), 20, C.MUTED, 600, milieu - 24, HORIZONTAL_ALIGNMENT_CENTER)
	return hauteur
