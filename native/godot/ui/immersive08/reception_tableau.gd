extends RefCounted
## Réception, courrier ouvert « le tableau » (proposition D choisie par Léo le 10/12/2026) : joueurs du courrier en lignes
## façon Effectif (visage, sélection, poste, âge, niveau, condition), convocations lues ligne par ligne, comparaison au
## poste pour une décision. Présentation seule : les notes suivent la notation du staff (masquages compris).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const G = preload("res://ui/game_skin.gd")
const Link = preload("res://ui/entity_link.gd")
const Identity = preload("res://ui/player_identity.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Concerne = preload("res://ui/immersive08/reception_concerne.gd")

const ENTETE := 46.0
const LIGNE := 60.0
const LIGNE_GRANDE := 96.0
## Colonnes : [clé, titre, largeur] ; la colonne du nom prend le reste.
const COL_CONVOCATION := [["selection", "SÉLECTION", 310.0], ["pos", "POSTE", 200.0], ["age", "ÂGE", 80.0], ["niveau", "NIVEAU", 110.0], ["condition", "CONDITION", 230.0]]
const COL_COMPARAISON := [["age", "ÂGE", 90.0], ["niveau", "NIVEAU", 120.0], ["potentiel", "MARGE", 150.0], ["condition", "CONDITION", 220.0], ["contrat", "CONTRAT", 240.0]]
const COL_ECHEANCES := [["pos", "POSTE", 220.0], ["age", "ÂGE", 80.0], ["niveau", "NIVEAU", 110.0], ["condition", "CONDITION", 200.0], ["contrat", "CONTRAT", 240.0]]

static func _nombre(valeur: Variant) -> bool:
	return valeur is int or valeur is float

## Joueur dont parle le courrier : de l'effectif, sinon du centre de formation ({} sinon).
static func joueur(app: Control, message: Dictionary) -> Dictionary:
	var trouve: Dictionary = Concerne._concerned(app, message).get("player", {})
	if not trouve.is_empty() or app.Immersive.Selections.nation_only(app.model): return trouve
	var mail: Dictionary = message.get("club_mail", {})
	var id := str(mail.get("joueur", "")) if mail.get("joueur") is String else ""
	if id.is_empty(): return {}
	return par_id(app, id)

static func par_id(app: Control, id: String) -> Dictionary:
	var international: Variant = app.model.get("international")
	var listes: Array = [app.model.get("squad", []), app.model.get("decisions", {}).get("development", {}).get("academy", [])]
	if international is Dictionary:
		listes.append(international.get("squad", []))
		for camp: Dictionary in international.get("callups", []): listes.append(camp.get("players", []))
	for liste: Array in listes:
		for person: Dictionary in liste:
			if str(person.get("id", "")) == id: return person
	return {}

## « notre » : de l'effectif ou du centre du club (connaissance complète).
static func _notre(app: Control, id: String) -> bool:
	return not P.player(app.model, id).is_empty() or app.model.get("decisions", {}).get("development", {}).get("academy", []).any(func(p: Dictionary) -> bool: return str(p.get("id", "")) == id)

static func drapeau_joueur(player: Dictionary) -> Texture2D:
	var facts: Dictionary = player.get("playerFacts", {}) if player.get("playerFacts") is Dictionary else {}
	var code: Variant = facts.get("flagCode", player.get("flagCode"))
	return Identity.flag_texture(str(code) if code is String else "")

static func _drapeau_nation(app: Control, nom: String) -> Texture2D:
	var international: Variant = app.model.get("international")
	if international is Dictionary:
		for team: Dictionary in international.get("teams", []):
			if str(team.get("name", "")) == nom: return Identity.flag_texture(str(team.get("flagCode", "")) if team.get("flagCode") is String else "")
	return null

## Convocations et retours des internationaux du club : le moteur écrit une ligne par sélection
## « Pays (compétition) : Nom, Nom ; dates. ». Rend {lignes, pastilles, complet} ; {} si le courrier ne nomme aucun joueur.
## `complet` : toutes les lignes du texte sont dans le tableau, le texte n'est pas répété.
static func selection(app: Control, message: Dictionary) -> Dictionary:
	var event: Dictionary = message.get("international_event", {})
	var ids: Array = event.get("players", []) if event.get("players") is Array else []
	if ids.is_empty(): return {}
	var par_nom := {}
	var personnes: Array = []
	for id: Variant in ids:
		var person := par_id(app, str(id))
		if person.is_empty(): continue
		personnes.append(person)
		par_nom[str(person.get("name", ""))] = person
	var motif := RegEx.create_from_string("^(.+?) \\((.+)\\) : (.+) ; (.+)\\.$")
	var groupes: Array = []
	var complet := true
	for ligne: String in str(event.get("body", "")).split("\n", false):
		var m := motif.search(ligne)
		if m == null:
			complet = false
			break
		groupes.append({"nation":m.get_string(1), "competition":m.get_string(2), "noms":m.get_string(3).split(", ", false), "dates":m.get_string(4)})
	var lignes: Array = []
	var pastilles: Array = []
	if complet and not groupes.is_empty():
		var competitions: Array = []
		var dates: Array = []
		for g: Dictionary in groupes:
			if not g.competition in competitions: competitions.append(g.competition)
			if not g.dates in dates: dates.append(g.dates)
		for g: Dictionary in groupes:
			var precisions: Array[String] = []
			if competitions.size() > 1: precisions.append(str(g.competition))
			if dates.size() > 1: precisions.append(str(g.dates))
			for nom: String in g.noms:
				var person: Dictionary = par_nom.get(nom, {})
				lignes.append({"player":person, "nom":nom, "nation":str(g.nation), "precisions":precisions})
		for competition: String in competitions: pastilles.append([competition, C.Charte.MORAL, "flag"])
		if dates.size() == 1: pastilles.append_array(_pastilles_dates(str(dates[0])))
		return {"lignes":lignes, "pastilles":pastilles, "complet":true}
	var nation := str(event.get("nation", ""))
	var international: Variant = app.model.get("international")
	if international is Dictionary: nation = str(international.get("teamNames", {}).get(nation, nation))
	for person: Dictionary in personnes:
		lignes.append({"player":person, "nom":str(person.get("name", "")), "nation":nation, "precisions":[]})
	return {} if lignes.is_empty() else {"lignes":lignes, "pastilles":[], "complet":false}

## Dates d'une ligne de vague, en pastilles courtes (mots du moteur conservés).
static func _pastilles_dates(dates: String) -> Array:
	var m := RegEx.create_from_string("^du (.+) au (.+) inclus$").search(dates)
	if m != null: return [["Départ " + m.get_string(1), C.Charte.GRIS_VERT, "arrow"], ["Jusqu’au " + m.get_string(2) + " inclus", C.Charte.GAIN, "calendar"]]
	m = RegEx.create_from_string("^départ le (.+), retour selon le parcours$").search(dates)
	if m != null: return [["Départ " + m.get_string(1), C.Charte.GRIS_VERT, "arrow"], ["Retour selon le parcours", C.Charte.GAIN, "calendar"]]
	m = RegEx.create_from_string("^mise à disposition terminée le (.+)$").search(dates)
	if m != null: return [["Retour " + m.get_string(1), C.Charte.GAIN, "calendar"]]
	return [[dates, C.Charte.GRIS_VERT, "calendar"]]

static func _largeur_texte(texte: String, taille: int, poids: int = 700) -> float:
	return C.font(poids).get_string_size(C.Base.Accord.texte(texte), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / C.density

## Rangée de pastilles (compétition, dates), à la ligne si la place manque.
static func pastilles(liste: Array, largeur: float) -> Control:
	var zone := Control.new()
	zone.name = "InboxFacts"
	var x := 0.0
	var y := 0.0
	var haut := maxf(40.0, C.font(700).get_height(C.font_px(18)) / C.density + 10.0)
	for index in liste.size():
		var fait: Array = liste[index]
		var couleur: Color = fait[1]
		var w := minf(largeur, _largeur_texte(str(fait[0]), 18) + 60.0)
		if x > 0.0 and x + w > largeur:
			x = 0.0
			y += haut + 10.0
		var fond := D.rect(zone, Rect2(x, y, w, haut), Color(couleur, .18), ceili(haut / 2.0))
		fond.name = "InboxFact_%d" % index
		var picto := C.icon(str(fait[2]), C.px(20), couleur.lightened(.2))
		fond.add_child(picto)
		D.place(picto, Rect2(16, (haut - 20.0) / 2.0, 20, 20))
		D.text(fond, 44, haut / 2.0 + 6.5, str(fait[0]), 18, couleur.lightened(.3), 700, w - 52.0)
		x += w + 12.0
	zone.custom_minimum_size.y = C.px(y + haut)
	zone.set_meta("hauteur_px", float(C.px(y + haut)))
	return zone

static func _visage(parent: Control, player: Dictionary, zone: Rect2, anneau: Color) -> void:
	var cadre := D.rect(parent, zone, C.Charte.PANNEAU_3, floori(zone.size.x / 2.0) - 1, anneau)
	C.Charte.sans_ombre(cadre.get_theme_stylebox("panel") as StyleBoxFlat)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if player.is_empty(): return
	var image: Control = G.portrait_lazy(int(player.get("portraitIndex", 0)), C.px(zone.size.x), player)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(image)
	D.place(image, Rect2(0, zone.size.y * .03, zone.size.x, zone.size.y * 1.1))

static func _style_ligne(fond: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.border_color = C.Charte.FILET
	style.border_width_bottom = 1
	return style

## Ligne cliquable (fiche du joueur) ; simple panneau quand aucune fiche n'existe (jamais un faux lien).
static func _ligne(app: Control, message: Dictionary, parent: Control, zone: Rect2, player: Dictionary, nom: String, choisie: bool) -> Control:
	var id := str(player.get("id", ""))
	var fond := C.Charte.SELECTION if choisie else Color.TRANSPARENT
	if id.is_empty() or not Link.available(app, "player", id):
		var inerte := Panel.new()
		inerte.add_theme_stylebox_override("panel", _style_ligne(fond))
		parent.add_child(inerte)
		D.place(inerte, zone)
		return inerte
	var bouton := Button.new()
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.accessibility_name = "Ouvrir la fiche de " + nom
	for etat in ["normal", "hover", "pressed"]:
		bouton.add_theme_stylebox_override(etat, _style_ligne(fond if etat == "normal" else C.Charte.PANNEAU_3))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = C.Charte.OR
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.pressed.connect(func():
		if is_instance_valid(app.navigation_controller): Canvas._open_related(app, message, func(): app.navigation_controller.open_entity({"kind":"player", "id":id})))
	parent.add_child(bouton)
	D.place(bouton, zone)
	return bouton

## Tableau : bande d'en-têtes puis une ligne par joueur. `lignes` : [{player, nom, nation, precisions, choisie}].
## Les lignes sont des enfants directs du tableau, nommées `prefixe` + rang.
static func table(app: Control, message: Dictionary, titre: String, colonnes: Array, lignes: Array, largeur: float, anneau: Color, nom: String, prefixe: String) -> Control:
	var zone := Control.new()
	zone.name = nom
	var grande := lignes.size() <= 6 and colonnes == COL_CONVOCATION
	var h := LIGNE_GRANDE if grande else LIGNE
	var face := h - 18.0
	var fixes := 0.0
	for colonne: Array in colonnes: fixes += float(colonne[2])
	var large_nom := largeur - fixes
	var bande := D.rect(zone, Rect2(0, 0, largeur, ENTETE), C.Charte.BANDEAU_ENTETE)
	bande.name = "InboxTableHead"
	D.text(bande, 20, 31, titre, 16, C.IVORY, 800, large_nom - 24.0).name = "InboxTableTitle"
	var x := large_nom
	for colonne: Array in colonnes:
		D.text(bande, x, 31, str(colonne[1]), 16, C.MUTED, 700, float(colonne[2]) - 6.0)
		x += float(colonne[2])
	var y := ENTETE
	for index in lignes.size():
		var ligne: Dictionary = lignes[index]
		var player: Dictionary = ligne.get("player", {})
		var nom_joueur := str(ligne.get("nom", player.get("name", "")))
		var rangee := _ligne(app, message, zone, Rect2(0, y, largeur, h), player, nom_joueur, bool(ligne.get("choisie", false)))
		rangee.name = "%s%d" % [prefixe, index]
		rangee.set_meta("player_id", str(player.get("id", "")))
		_visage(rangee, player, Rect2(18, (h - face) / 2.0, face, face), anneau)
		var base := h / 2.0 + 7.5
		D.text(rangee, 18 + face + 16, base, nom_joueur, 22 if grande else 20, C.IVORY, 700, large_nom - face - 44.0).name = "InboxTableName"
		x = large_nom
		for colonne: Array in colonnes:
			_cellule(app, rangee, str(colonne[0]), ligne, player, x, h, float(colonne[2]) - 8.0, prefixe)
			x += float(colonne[2])
		y += h
	zone.custom_minimum_size.y = C.px(y)
	zone.set_meta("hauteur_px", float(C.px(y)))
	return zone

static func _cellule(app: Control, rangee: Control, cle: String, ligne: Dictionary, player: Dictionary, x: float, h: float, large: float, prefixe: String) -> void:
	var base := h / 2.0 + 7.0
	var id := str(player.get("id", ""))
	match cle:
		"selection":
			var precisions: Array = ligne.get("precisions", [])
			var haut := base - (12.0 if not precisions.is_empty() else 0.0)
			var drapeau := _drapeau_nation(app, str(ligne.get("nation", "")))
			if drapeau != null:
				_image(rangee, drapeau, Rect2(x, haut - 18, 32, 22))
			var dx := 42.0 if drapeau != null else 0.0
			D.text(rangee, x + dx, haut, str(ligne.get("nation", "")), 19, C.IVORY, 700, large - dx)
			if not precisions.is_empty(): D.text(rangee, x, base + 16, " · ".join(PackedStringArray(precisions)), 15, C.MUTED, 600, large).name = "InboxTableDetail"
		"pos": D.text(rangee, x, base, str(player.get("pos", "—")), 18, C.MUTED, 600, large)
		"age": D.text(rangee, x, base, "%d" % int(player.age) if _nombre(player.get("age")) else "—", 18, C.MUTED, 600, large)
		"niveau":
			if player.is_empty(): D.text(rangee, x, base, "—", 18, C.FAINT, 600, large)
			else:
				var pastille := Notation.pastille_note(rangee, x, h / 2.0, Notation.resume(app.model, player, _notre(app, id)).niveau_note, 32, prefixe.trim_suffix("_") + "Note")
				pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		"potentiel":
			# Marge de progression en mots vagues du staff, jamais une lettre (20/12/2026) ; « — » si le staff ne sait pas.
			var avis := {} if player.is_empty() else Notation.appreciation(app.model, player, _notre(app, id))
			if avis.is_empty(): D.text(rangee, x, base, "—", 18, C.FAINT, 600, large)
			else: D.text(rangee, x, base, str(avis.mot), 17, avis.couleur, 700, large)
		"condition":
			var blesse := float(player.get("injury", 0)) if _nombre(player.get("injury")) else 0.0
			if blesse > 0.0: D.text(rangee, x, base, "Blessé", 18, C.Charte.PERTE, 700, large)
			elif _nombre(player.get("condition")) and _notre(app, id):
				var valeur := float(player.condition)
				var teinte: Color = C.Charte.CONDITION if valeur >= 85.0 else C.Charte.INTENSIF
				var barre := maxf(40.0, large - 80.0)
				D.bar(rangee, Rect2(x, h / 2.0 - 4, barre, 8), valeur, teinte)
				D.text(rangee, x + barre + 12, base, "%d %%" % roundi(valeur), 19, teinte, 800, large - barre - 12)
			else: D.text(rangee, x, base, "—", 18, C.FAINT, 600, large)
		"contrat":
			# La colonne dit déjà « contrat » : la saison seule.
			var contrat := str(player.get("contractLabel", "")).trim_prefix("Fin saison ")
			if contrat.is_empty() and not player.is_empty() and P.player(app.model, id).is_empty() and _notre(app, id): contrat = "Espoirs"
			D.text(rangee, x, base, contrat if not contrat.is_empty() else "—", 18, C.MUTED, 700, large)

static func _image(parent: Control, texture: Texture2D, zone: Rect2) -> void:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

## « À SON POSTE » : quand le joueur concerné manque (ses remplaçants) ou quand le courrier demande une décision sur lui
## (lui en tête, surligné). 3 coéquipiers au plus ; null sinon.
static func comparaison(app: Control, message: Dictionary, player: Dictionary, largeur: float) -> Control:
	var mail: Dictionary = message.get("club_mail", {})
	var manque := float(player.get("injury", 0)) > 0.0 if _nombre(player.get("injury")) else false
	var decision: bool = not (mail.get("reponses", []) as Array).is_empty() and str(mail.get("categorie", "")) != "meteo"
	if not manque and not decision: return null
	var lignes: Array = []
	for autre: Dictionary in load("res://ui/immersive08/reception_lettre_haut.gd").remplacants(app, player):
		lignes.append({"player":autre})
	if not manque: lignes.push_front({"player":player, "choisie":true})
	if lignes.is_empty(): return null
	var zone := table(app, message, "À SON POSTE", COL_COMPARAISON, lignes, largeur, C.Charte.REPOS, "InboxSamePosition", "InboxSamePosition_")
	zone.set_meta("decision", not manque)
	return zone

## Joueurs en fin de contrat du courrier de la direction.
static func echeances(app: Control, message: Dictionary, largeur: float) -> Control:
	var liste: Array = Concerne._concerned(app, message).get("expiring", [])
	if liste.is_empty(): return null
	var lignes: Array = liste.map(func(p: Dictionary) -> Dictionary: return {"player":p})
	var zone := table(app, message, "%d JOUEUR%s" % [liste.size(), "S" if liste.size() > 1 else ""], COL_ECHEANCES, lignes, largeur, C.Charte.CONFIANCE, "InboxExpiryTable", "InboxExpiryPlayer_")
	# Le (i) de la carte joueur suit le nom, comme sur le courrier du joueur concerné.
	for index in liste.size():
		var rangee := zone.find_child("InboxExpiryPlayer_%d" % index, false, false) as Button
		var nom := null if rangee == null else rangee.find_child("InboxTableName", false, false) as Label
		if nom == null: continue
		var large := minf(nom.size.x, nom.get_theme_font("font").get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x)
		rangee.set_meta("info_a", Vector2(nom.position.x + large + 8.0, rangee.size.y / 2.0 - maxf(14.0, float(C.px(18))) / 2.0))
		CarteSurvol.lier_info(app, rangee, str(liste[index].get("id", "")), "squad", Callable(), false)
	return zone

## Les textes du moteur qui chiffrent la note du joueur concerné sont lus avec la lettre du staff ; un potentiel chiffré
## devient l'avis vague du staff, jamais une lettre (une seule note à l'écran, aucun chiffre caché).
static func texte_en_lettres(app: Control, player: Dictionary, texte: String) -> String:
	if player.is_empty(): return texte
	var resume: Dictionary = Notation.resume(app.model, player, _notre(app, str(player.get("id", ""))))
	var sortie := _remplacer(texte, "(\\b[Nn]ote (?:actuelle )?)\\d{2}\\b", Notation.texte_note(resume.niveau_note))
	var avis := Notation.appreciation(app.model, player, _notre(app, str(player.get("id", ""))))
	return RegEx.create_from_string("\\b[Pp]otentiel (?:que j.estime à |estimé )?\\d{2}\\b").sub(sortie, str(avis.get("texte", "")).to_lower() if not avis.is_empty() else "marge à confirmer", true)

static func _remplacer(texte: String, motif: String, lettre: String) -> String:
	return RegEx.create_from_string(motif).sub(texte, "${1}" + lettre, true)
