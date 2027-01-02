extends RefCounted
## Réception : courriers d'arrivée dans un club (02/01/2027). Une fiche visuelle à la place de la lettre ; données figées à
## l'envoi dans `club_mail.arrivee`. Ce fichier aiguille par type et porte les outils communs ; les fiches sont dans
## reception_arrivee_club.gd (club, visite, légende, promesse, bilan) et reception_arrivee_groupe.gd (effectif, vestiaire,
## contrats, santé, centre, saison, accueil, prédécesseur). Champ indispensable absent : null, la lettre affiche `corps`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Link = preload("res://ui/entity_link.gd")
const Charte = preload("res://ui/charte.gd")
const Note = preload("res://ui/notation_staff.gd")
const Gabi = preload("res://ui/immersive08/reception_lettre_haut.gd").PortraitGabi

const E := 16.0
const CLUB := "res://ui/immersive08/reception_arrivee_club.gd"
const GROUPE := "res://ui/immersive08/reception_arrivee_groupe.gd"
const ENVELOPPE := "res://ui/immersive08/reception_enveloppe.gd"
## Type → script de la fiche, champs sans lesquels elle n'a pas de sens (les autres, absents ou null, retirent leur tuile)
## et libellé du bouton principal (vide : pas de bouton, les réponses en pied sont l'action).
const FICHES := {
	"arrivee_club": [CLUB, ["president", "mot"], "Voir le club"],
	"arrivee_visite": [CLUB, ["stade", "mot"], "Voir le club"],
	"arrivee_legende": [CLUB, ["legende"], "Voir les Légendes"],
	"arrivee_promesse": [CLUB, ["president", "mot", "options"], ""],
	"arrivee_bilan": [CLUB, ["president", "choix", "tenue"], "Voir le club"],
	"arrivee_effectif": [GROUPE, ["mot", "lignes", "xv", "noms"], "Voir l’effectif"],
	"arrivee_vestiaire": [GROUPE, ["capitaine", "mot", "cadres"], "Ouvrir le vestiaire"],
	"arrivee_contrats": [GROUPE, ["directeur"], "Voir le recrutement"],
	"arrivee_sante": [GROUPE, ["medecin"], "Voir l’infirmerie"],
	"arrivee_centre": [GROUPE, ["responsable", "pepites"], "Voir la formation"],
	"arrivee_saison": [GROUPE, ["analyste"], "Voir les classements"],
	"arrivee_accueil": [GROUPE, ["attentes"], "Lire la revue de presse"],
	"arrivee_predecesseur": [GROUPE, ["mot"], "Voir le calendrier"],
}

static func est(mail: Variant) -> bool:
	return mail is Dictionary and FICHES.has(str(mail.get("type", "")))

static func bouton(mail: Variant) -> String:
	return str(FICHES[str(mail.type)][2]) if est(mail) else ""

## Fiches du club : `remplir(app, bloc, mail, d, w) -> float` rend la hauteur dessinée. Fiches du groupe :
## `dessiner(app, bloc, type, d, w) -> bool`, puis `hauteur(type, d)`. Zéro ou faux : la fiche est impossible, la lettre reste.
static func bloc_mail(app: Control, mail: Variant, largeur: float, _sujet: String = "") -> Control:
	if not est(mail) or not mail.get("arrivee") is Dictionary: return null
	var d: Dictionary = mail.arrivee
	var fiche: Array = FICHES[str(mail.type)]
	for cle: String in fiche[1]:
		var v: Variant = d.get(cle)
		if v == null or ((v is Array or v is Dictionary or v is String) and v.is_empty()): return null
	if not ResourceLoader.exists(fiche[0]): return null
	var bloc := Control.new()
	bloc.name = "InboxArrivee"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var script: Script = load(fiche[0])
	var hauteur: float
	if fiche[0] == CLUB: hauteur = script.remplir(app, bloc, mail, d, largeur)
	else: hauteur = script.hauteur(str(mail.type), d) if script.dessiner(app, bloc, str(mail.type), d, largeur) else 0.0
	if hauteur <= 0.0:
		bloc.free()
		return null
	# La lettre de l'ancien coach arrive sous enveloppe.
	if str(mail.type) == "arrivee_predecesseur": load(ENVELOPPE).poser(app, bloc, mail, largeur)
	bloc.custom_minimum_size = Vector2(C.px(largeur), C.px(hauteur))
	bloc.set_meta("hauteur_px", float(C.px(hauteur)))
	return bloc

# --- Textes --------------------------------------------------------------------------------------------------------------

## Mot ou chiffre en police de titre, réduit jusqu'à tenir dans sa largeur. `base` : ligne de base.
static func _titre(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, largeur: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var police: Font = Charte.TITRE_FICHE
	while taille > 20 and largeur_titre(texte, taille) > largeur - 4.0: taille -= 1
	var l := D.text(parent, x, base, texte, taille, couleur, 800, largeur, align)
	l.add_theme_font_override("font", police)
	var px := l.get_theme_font_size("font_size")
	l.size = Vector2(C.px(largeur), police.get_height(px))
	l.position.y = C.px(base) - police.get_ascent(px)
	l.tooltip_text = ""
	return l

static func largeur_titre(texte: String, taille: int) -> float:
	return Charte.TITRE_FICHE.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / C.density

static func _petit(parent: Control, x: float, base: float, texte: String, couleur: Color = C.MUTED, taille := 18, largeur := 600.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, base, texte, taille, couleur, 700, largeur, align)
	l.tooltip_text = ""
	return l

## Hauteur (unités du gabarit) d'un texte courant sur plusieurs lignes : à demander avant de dessiner la carte qui le porte.
static func hauteur_phrase(texte: String, taille: int, largeur: float) -> float:
	var px := C.font_px(taille)
	var h := C.BODY.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, float(C.px(largeur)), px).y
	return (h + roundf(h / C.BODY.get_height(px)) * 4.0) / C.density + 2.0

## Texte courant centré en hauteur dans sa zone, réduit s'il le faut pour y tenir.
static func _phrase(parent: Control, zone: Rect2, texte: String, taille := 25, couleur: Color = C.IVORY) -> Label:
	while C.px(taille) > C.plancher and hauteur_phrase(texte, taille, zone.size.x) > zone.size.y: taille -= 1
	var l := C.wrap(texte, taille, couleur)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	D.place(l, zone)
	return l

static func _ordinal(n: int) -> String: return "1er" if n == 1 else "%de" % n

static func _milliers(v: Variant) -> String:
	var t := str(absi(int(v)))
	var out := ""
	while t.length() > 3:
		out = "\u202f" + t.right(3) + out
		t = t.left(-3)
	return ("−" if int(v) < 0 else "") + t + out

## Nom de famille seul, sans ses capitales (« Davit MAISURADZE » → « Maisuradze ») ; traits d'union et apostrophes gardés.
static func _famille(nom: String) -> String:
	var mots := nom.split(" ", false)
	var seul := nom if mots.size() < 2 else " ".join(mots.slice(1))
	if seul != seul.to_upper(): return seul
	var out := ""
	for i in seul.length(): out += seul[i] if i == 0 or seul[i - 1] in " -'’" else seul[i].to_lower()
	return out

static func poste_court(poste: String) -> String:
	return poste.replace("Deuxième", "2e").replace("Troisième", "3e")

# --- Cartes et photos ------------------------------------------------------------------------------------------------------

static func _carte(parent: Control, zone: Rect2, nom := "") -> Panel:
	var p := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	if not nom.is_empty(): p.name = nom
	return p

## Carte d'un chiffre : surtitre, valeur en grand, détail (facultatif).
static func tuile(parent: Control, zone: Rect2, surtitre: String, valeur: String, detail := "", couleur: Color = C.IVORY, nom := "") -> Panel:
	var t := _carte(parent, zone, nom)
	var l := zone.size.x - 44.0
	var bas := (zone.size.y - (148.0 if not detail.is_empty() else 112.0)) / 2.0
	_petit(t, 22, bas + 30, surtitre, C.MUTED, 18, l)
	_titre(t, 22, bas + 90, valeur, 42, couleur, l)
	if not detail.is_empty(): _petit(t, 22, bas + 130, detail, C.MUTED, 21, l)
	return t

## Rangée de tuiles [surtitre, valeur, détail, couleur] de même largeur : une valeur absente ne laisse pas de trou.
static func rangee(parent: Control, zone: Rect2, tuiles: Array) -> void:
	if tuiles.is_empty(): return
	var l := (zone.size.x - E * (tuiles.size() - 1)) / tuiles.size()
	for i in tuiles.size():
		var t: Array = tuiles[i]
		tuile(parent, Rect2(zone.position.x + i * (l + E), zone.position.y, l, zone.size.y), str(t[0]), str(t[1]), str(t[2]), t[3])

static func _cadre(parent: Control, zone: Rect2) -> Panel:
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_CARTE)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	return cadre

## Vue du club (« stadium » ou « city ») dans un cadre arrondi.
static func _photo_club(app: Control, parent: Control, zone: Rect2, genre := "stadium") -> Control:
	var cadre := _cadre(parent, zone)
	var vue := G.club_picture(app.model.club, genre, false)
	for n: Node in [vue] + vue.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(n as Control).tooltip_text = ""
	vue.custom_minimum_size = Vector2.ZERO
	cadre.add_child(vue)
	D.place(vue, Rect2(Vector2.ZERO, zone.size))
	return cadre

## Photo de la banque d'images dans un cadre arrondi. `cadrage` : 0 en haut, 1 en bas.
static func _photo(parent: Control, id: String, zone: Rect2, cadrage := .4) -> Control:
	var cadre := _cadre(parent, zone)
	D.photo(cadre, id, Rect2(Vector2.ZERO, zone.size), cadrage).tooltip_text = ""
	return cadre

static func _voile(parent: Control, zone: Rect2, debut: Color, fin: Color, vertical := true) -> void:
	var gr := Gradient.new()
	gr.set_color(0, debut)
	gr.set_color(1, fin)
	var t := GradientTexture2D.new()
	t.gradient = gr
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	var image := TextureRect.new()
	image.texture = t
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

## Surtitre doré et valeur au bas d'une photo.
static func legende(cadre: Control, w: float, h: float, surtitre: String, valeur: String) -> void:
	_voile(cadre, Rect2(0, h * .3, w, h * .7), Color(Charte.PANNEAU, 0), Color(Charte.PANNEAU, .96))
	_petit(cadre, 20, h - 62, surtitre, Charte.DORE, 18, w - 40)
	_titre(cadre, 20, h - 20, valeur, 32, C.IVORY, w - 40)

## Calque libre au-dessus d'une photo découpée : un visage rond ne se découpe pas dans un cadre déjà découpé.
static func _calque(parent: Control, zone: Rect2) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	D.place(c, zone)
	return c

# --- Personnes -------------------------------------------------------------------------------------------------------------

## Joueur d'une entrée du contrat (id seul, ou {joueur, nom, poste, age…}) : sa fiche du jour s'il est encore au club (effectif
## ou centre), sinon ce que le courrier a gardé de lui (`parti`).
static func _joueur(app: Control, entree: Variant) -> Dictionary:
	var id := str(entree.get("joueur", "")) if entree is Dictionary else str(entree)
	if id.is_empty(): return {}
	for liste: Array in [app.model.get("squad", []), app.model.get("clubLife", {}).get("academyPathways", {}).get("players", [])]:
		for p: Dictionary in liste:
			if str(p.get("id", "")) == id: return p
	if not entree is Dictionary or str(entree.get("nom", "")).is_empty(): return {}
	# L'apparence posée par le moteur sur l'entrée suit (un joueur parti garde son visage).
	return (entree as Dictionary).merged({"id": id, "name": str(entree.nom), "pos": str(entree.get("poste", "")), "age": entree.get("age"), "parti": true}, true)

## Visage rond cerclé. Dictionnaire vide : Gabi. `staff` : visage d'adulte de l'organigramme.
static func _visage(parent: Control, personne: Dictionary, zone: Rect2, anneau: Color, staff := false) -> void:
	D.rect(parent, zone.grow(4), anneau, Charte.RAYON_PILULE)
	var rond := D.rect(parent, zone, Charte.PANNEAU_3, ceili(zone.size.x / 2.0))
	rond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	if personne.is_empty():
		var g := Gabi.new()
		g.framing = "visage"
		rond.add_child(g)
		D.place(g, Rect2(Vector2.ZERO, zone.size))
		return
	var p := personne.duplicate()
	if staff: p.portraitRole = "staff"
	var image: Control = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(zone.size.x), p)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.tooltip_text = ""
	# Le visage remplit tout le rond, sans bande vide au-dessus des cheveux.
	if image is TextureRect: image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rond.add_child(image)
	D.place(image, Rect2(0, 0, zone.size.x, zone.size.y * 1.1))

## Membre du staff d'un courrier : sa fiche du jour s'il est encore là, sinon ce que le courrier a gardé de lui.
static func equipe(app: Control, qui: Dictionary) -> Dictionary:
	for equipe_club: Dictionary in app.model.get("staff", {}).get("teams", []):
		for m: Dictionary in equipe_club.get("members", []):
			if str(m.get("id", "")) == str(qui.get("id", "-")): return m
	return qui

## Un nom, un visage : la personne de la fiche dont le nom signe le courrier, pour le petit visage de l'en-tête et de la liste.
## Vide (pictogramme du service) pour le président, comme dans les lettres du conseil, et pour qui n'est pas nommé.
static func signataire(app: Control, mail: Dictionary) -> Dictionary:
	var d: Variant = mail.get("arrivee")
	if not d is Dictionary: return {}
	for cle: String in d:
		if cle == "president" or not d[cle] is Dictionary: continue
		var qui: Dictionary = d[cle]
		var nom := str(qui.get("name", qui.get("nom", "")))
		if nom.is_empty() or not qui.has("id") or not str(mail.get("expediteur", "")).contains(nom): continue
		var p: Dictionary = equipe(app, qui).duplicate() if qui.has("name") else {"id": str(qui.id), "name": nom, "age": 61}
		p.portraitRole = "staff"
		return p
	return {}

## Président ou directeur sportif {id, nom} : le même visage que dans l'organigramme et les lettres du conseil.
static func dirigeant(parent: Control, personne: Dictionary, zone: Rect2, anneau: Color) -> void:
	_visage(parent, {"id": str(personne.get("id", "")), "name": str(personne.get("nom", "")), "age": 61}, zone, anneau, true)

## Lettre de Niveau habituelle (« ? » si non observé), rien pour un joueur parti.
static func _niveau(app: Control, parent: Control, p: Dictionary, cx: float, cy: float, taille: float) -> void:
	if p.is_empty() or p.get("parti", false): return
	D.rect(parent, Rect2(cx - taille / 2.0 - 3, cy - taille / 2.0 - 3, taille + 6, taille + 6), Charte.PANNEAU, Charte.RAYON_PILULE)
	Note.pastille_centree(parent, cx, cy, Note.lettre_niveau(app.model, p, true), taille)

## Joueur debout dans une rangée : visage, lettre, nom de famille et détail centrés sur `cx` ; clic = sa fiche.
## Rend la hauteur occupée.
static func pion(app: Control, parent: Control, entree: Variant, cx: float, y: float, diametre: float, largeur: float, anneau: Color, detail := "", ton: Color = C.MUTED) -> float:
	var p := _joueur(app, entree)
	if p.is_empty(): return 0.0
	var h := diametre + 38.0 + (26.0 if not detail.is_empty() else 0.0)
	var c := _calque(parent, Rect2(cx - largeur / 2.0, y, largeur, h))
	c.name = "ArriveeJoueur"
	var m := largeur / 2.0
	_visage(c, p, Rect2(m - diametre / 2.0, 4, diametre, diametre), anneau)
	_niveau(app, c, p, m + diametre * .42, diametre * .86, diametre * .37)
	var nom := _famille(str(p.name))
	var taille := 23
	while C.px(taille) > C.plancher and R.largeur(nom, taille, 700) > largeur - 6: taille -= 1
	D.text(c, m, diametre + 32, nom, taille, C.IVORY, 700, largeur - 4, HORIZONTAL_ALIGNMENT_CENTER).tooltip_text = ""
	if not detail.is_empty(): _petit(c, m, diametre + 58, detail, ton, 18, largeur - 4, HORIZONTAL_ALIGNMENT_CENTER)
	lien_joueur(app, c, p)
	return h

## Rend une zone cliquable vers la fiche du joueur (effectif, sinon centre) ; rien s'il n'a plus de fiche.
static func lien_joueur(app: Control, zone: Control, p: Dictionary) -> void:
	for genre: String in ["player", "academy"]:
		if _lien(app, zone, genre, str(p.get("id", ""))): return

static func lien_club(app: Control, zone: Control, id: Variant) -> void:
	if id != null: _lien(app, zone, "club", str(int(id)))

static func _lien(app: Control, zone: Control, genre: String, id: String) -> bool:
	if id.is_empty() or not Link.available(app, genre, id): return false
	R.cliquable(zone, func(): app.navigation_controller.open_entity({"kind": genre, "id": id}), "ArriveeOuvrir").tooltip_text = ""
	return true

## Fiche d'un club du championnat par son identifiant ({} si inconnu), et son blason.
static func club(app: Control, id: Variant) -> Dictionary:
	if id == null: return {}
	if app.model.get("club") is Dictionary and int(app.model.club.get("id", -1)) == int(id): return app.model.club
	for division: Dictionary in app.model.get("leagues", []):
		for r: Dictionary in division.get("rows", []):
			if int(r.get("id", -1)) == int(id): return r
	return {}

static func blason(parent: Control, fiche: Dictionary, zone: Rect2) -> void:
	if fiche.is_empty(): return
	var ecu := G.crest(fiche, C.px(zone.size.x))
	for n: Node in [ecu] + ecu.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(n as Control).tooltip_text = ""
	parent.add_child(ecu)
	D.place(ecu, zone)

# --- Repères dessinés ------------------------------------------------------------------------------------------------------

## Rang parmi `total` en cases : la nôtre pleine, celles de la cible teintées, le reste effacé.
static func _cases(parent: Control, zone: Rect2, rang: int, total: int, couleur: Color, cible := 0) -> void:
	var pas := (zone.size.x + 4.0) / maxi(1, total)
	for i in range(1, total + 1):
		var haut := zone.size.y if i == rang else zone.size.y * .55
		var ton := couleur if i == rang else Color(Charte.GAIN, .45) if i <= cible else Charte.FILET.lightened(.1)
		D.rect(parent, Rect2(zone.position.x + (i - 1) * pas, zone.get_center().y - haut / 2.0, pas - 4.0, haut), ton, Charte.RAYON_PILULE)

## Couleur d'un rang : premier tiers, milieu, dernier tiers.
static func _teinte(rang: int, total: int) -> Color:
	return Charte.GAIN if rang <= ceili(total / 3.0) else Charte.PERTE if rang > floori(total * 2.0 / 3.0) else Charte.INTENSIF
