extends RefCounted
## Réception : le courrier du matin (accord de Léo du 30/12/2026, « moins de clics pour le courrier »). La routine du jour tient
## sur une page à la place de la lettre ouverte : une ligne par message, chaque ligne s'ouvre en entier. « Continuer », Espace et
## « Non lu suivant » ouvrent la page une fois et tout ce qu'elle montre est lu (reception_canvas.gd `ouvrir_non_lu`).
## Le premier jour, les messages d'installation du club deviennent la note d'arrivée de Gabi.
##
## Seuls les types de ROUTINE y entrent : liste fermée, un type inconnu ou nouveau garde donc son arrêt à lui. Jamais une lettre
## du conseil, un souvenir, une affaire de joueur, une décision ou un rendez-vous. Tour des championnats, article, arbitre et
## anniversaires : décision de Léo du 30/12/2026 ; séance, kiné, analyse vidéo, plan adverse et entraîneurs restent à part.
## Réponse facultative (affluence, article, arbitre, anniversaire, tour) : la lettre reste dans « À traiter », et sa ligne le dit ;
## réponse attendue (`arret`) : elle garde son arrêt.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const U = preload("res://ui/management_state.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Memoire = preload("res://ui/immersive08/reception_memoire.gd")
const Haut = preload("res://ui/immersive08/reception_lettre_haut.gd")
const ROUTINE := ["meteo", "pelouse", "affluence", "rivaux", "echos_mercato", "rapport_centre", "tour_championnats", "article", "arbitre", "anniversaire"]
## Nouvelles sans suite du lundi, une phrase chacune, écrite en entier sur sa ligne : homme du match, XV de la journée.
const NOUVELLES := "^(homme du match : |xv de la [0-9]+(re|e) journee )"
## Messages d'installation du premier jour (dist/development.js, world-career.cjs) : débuts de phrase, sans accents. Le budget
## des salaires et la lettre du président n'y sont pas : ils viennent du conseil.
const INSTALLATION := ["le centre accueille ", "quinze nouveaux espoirs ", "le vestiaire t’attend", "le vestiaire t'attend",
	"le directeur sportif a engage ", "contrat prolonge : ", "contrats prolonges : ", "fin de la preparation : "]
const INSTALLATION_CONTIENT := ["contrats expirent a la fin de cette saison", "contrat expire a la fin de cette saison"]
## Accroche de Gabi en tête de page : la moins récemment servie de l'occasion (reception_memoire.gd `accroche`).
const ACCROCHES := {
	"veille": ["Veille de match : voilà ce qui peut changer tes plans.", "Avant de faire ta feuille, jette un œil là-dessus.", "J’ai trié. Le reste attendra que le match soit passé.",
		"Deux minutes de lecture, et on parle de demain.", "Rien d’urgent, mais ça compte pour demain.", "Le match approche, le courrier aussi.", "À savoir avant de poser le pied sur le terrain.",
		"Les dernières nouvelles avant le coup d’envoi.", "Demain on joue. Voilà le décor."],
	"lendemain": ["Le match est passé, les chiffres arrivent.", "On souffle, et on lit.", "Ce qui reste d’hier, en quelques lignes.", "Hier, vu des bureaux.", "Le club a fait ses comptes.",
		"Les gars récupèrent, le courrier non.", "Café, courrier, et on refait le match après.", "Rien là-dedans qui t’oblige à trancher."],
	"ordinaire": ["Rien qui brûle là-dedans.", "J’ai mis le petit courrier ensemble.", "Tu peux lire ça d’un trait.", "Des nouvelles sans urgence.", "De quoi accompagner ton café.",
		"Le tour des popotes, coach.", "Ce qui se dit autour du club.", "Tout ça tient en une page.", "Un coup d’œil, et on attaque la journée."],
	"arrivee": ["Bienvenue, coach. L’essentiel pour commencer.", "J’ai fait le tour de la maison avant toi.", "Pose ton sac : voilà où on en est.", "Premier jour : juste ce qu’il faut savoir."]
}

static func _type(message: Dictionary) -> String:
	return str(message.club_mail.get("type", "")) if message.get("club_mail") is Dictionary else ""

## Actualité simple : ni courrier du club, ni invitation, ni avis, ni sélection.
static func _actualite(message: Dictionary) -> bool:
	return not ["club_mail", "press_invitation", "scene_invitation", "calendar_notice", "international_event"].any(func(cle: String): return message.has(cle))

static func nouvelle(message: Dictionary) -> bool:
	return _actualite(message) and RegEx.create_from_string(NOUVELLES).search(U.fold(str(message.get("text", "")))) != null

static func installation(message: Dictionary) -> bool:
	if not _actualite(message): return false
	var texte := U.fold(str(message.get("text", "")))
	return INSTALLATION.any(func(d: String): return texte.begins_with(d)) or INSTALLATION_CONTIENT.any(func(d: String): return texte.contains(d))

## « routine », « arrivee » (note d'arrivée, premier jour de la carrière seulement) ou "" : la lettre garde son arrêt.
static func famille(app: Control, message: Dictionary) -> String:
	if _type(message) in ROUTINE: return "" if bool(message.club_mail.get("arret", false)) else "routine"
	if nouvelle(message): return "routine"
	return "arrivee" if installation(message) and Canvas._day(message) == Memoire.debut_regle(app) else ""

## Lettres non lues de la même page que `message`, la plus ancienne d'abord ; [] quand il n'y a pas de page à faire (une seule
## lettre : elle s'ouvre comme les autres).
static func page_de(app: Control, message: Dictionary) -> Array:
	var genre := famille(app, message)
	if genre.is_empty(): return []
	var jour := Canvas._day(message)
	var marks: Dictionary = Canvas._state(app).marks
	var result: Array = Canvas.display_order(app).filter(func(m: Dictionary): return Canvas._day(m) == jour and Canvas._any_unread(marks, m) and famille(app, m) == genre)
	if result.size() < 2: return []
	result.sort_custom(func(a: Dictionary, b: Dictionary): return Canvas._plus_recent(b, a))
	return result

static func ouvrir(state: Dictionary, page: Array, ancre: String) -> void:
	state.matin = {"ids": page.map(func(m: Dictionary): return str(m.id)), "ancre": ancre, "ouverte": true}

static func fermer(state: Dictionary) -> void:
	if state.get("matin") is Dictionary: state.matin.ouverte = false

## La page est-elle à l'écran à la place de la lettre choisie ?
static func ouverte(state: Dictionary) -> bool:
	return state.get("matin") is Dictionary and bool(state.matin.ouverte) and str(state.matin.ancre) == str(state.selected)

static func contient(state: Dictionary, id: String) -> bool:
	return state.get("matin") is Dictionary and id in state.matin.ids

static func revenir(app: Control) -> void:
	var state := Canvas._state(app)
	state.selected = state.matin.ancre
	state.matin.ouverte = true
	Canvas._redraw(app, "InboxMatinLigne_" + str(state.selected).validate_node_name())

static func _occasion(app: Control, page: Array) -> String:
	if famille(app, page[0]) == "arrivee": return "arrivee"
	var types: Array = page.map(func(m: Dictionary): return _type(m))
	if "affluence" in types or "article" in types: return "lendemain"
	var next: Variant = app.model.get("next")
	if types.any(func(t: String): return t in ["meteo", "pelouse", "arbitre"]) and next is Dictionary and str(next.get("date", "")).left(10) == Canvas._shift(Canvas._day(page[0]), 1): return "veille"
	return "ordinaire"

## Ce que dit la ligne : l'objet, puis le message. Une liste (échos du mercato) garde ses deux premières lignes et le compte du reste.
static func contenu(message: Dictionary) -> Array:
	if not message.has("club_mail"):
		var texte := str(message.get("text", "")).strip_edges()
		var fin := texte.find(". ")
		return [texte.trim_suffix("."), ""] if fin < 0 else [texte.left(fin), texte.substr(fin + 2).strip_edges()]
	var corps := str(message.club_mail.get("corps", "")).strip_edges()
	var puces: Array = Array(corps.split("\n")).filter(func(l: String): return l.begins_with("• ")).map(func(l: String): return l.trim_prefix("• ").strip_edges())
	if not puces.is_empty():
		corps = " · ".join(PackedStringArray(puces.slice(0, 2)))
		if puces.size() > 2: corps += " · la suite dans la lettre"
	# Arbitre : le résumé et le conseil suffisent sur la page, les notes par domaine restent dans la lettre.
	if _type(message) == "arbitre": corps = RegEx.create_from_string(" ?[^.]*\\([1-5]/5\\)\\.").sub(corps, "", true).strip_edges()
	return [str(message.get("subject", "")), corps.replace("\n\n", " ").replace("\n", " ")]

static func detail(card: Panel, app: Control, state: Dictionary, messages: Array, height: float) -> void:
	var page: Array = messages.filter(func(m: Dictionary): return str(m.id) in state.matin.ids)
	page.sort_custom(func(a: Dictionary, b: Dictionary): return Canvas._plus_recent(b, a))
	if page.is_empty(): return
	var largeur := Canvas._w - 2.0 * Canvas.PAD
	var occasion := _occasion(app, page)
	Haut.visage_expediteur(card, app, {"club_mail": {"expediteur": "Gabi, ton adjoint"}}, Rect2(Canvas.PAD, 26, 82, 82))
	var hx := Canvas.PAD + 104.0
	var titre := D.text(card, hx, 66, "NOTE D’ARRIVÉE" if occasion == "arrivee" else "LE COURRIER DU MATIN", 42, C.IVORY, 800, largeur - 104.0)
	titre.name = "InboxMatinTitre"
	titre.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	var jour := Canvas._day(page[0])
	var phrases: Array = ACCROCHES[occasion]
	D.text(card, hx, 102, phrases[Memoire.accroche(app, jour, occasion, phrases.size())], 24, C.MUTED, 600, largeur - 104.0 - 180.0).name = "InboxMatinAccroche"
	D.text(card, Canvas.PAD + largeur, 66, Canvas._short_date(jour, Canvas._today(app)), 20, C.MUTED, 600, 170, HORIZONTAL_ALIGNMENT_RIGHT)
	var haut := 134.0
	var pied := 86.0
	var scroll := ScrollContainer.new()
	scroll.name = "InboxMatinScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	D.place(scroll, Rect2(Canvas.PAD, haut, largeur, height - haut - pied))
	var lignes := C.v(0)
	lignes.name = "InboxMatinLignes"
	scroll.add_child(lignes)
	# Page qui déborderait (petite fenêtre) : lignes resserrées, pour tout lire sans défiler.
	var total := 0.0
	for m: Dictionary in page: total += _ligne(lignes, app, state, m, largeur - 14.0)
	if total > height - haut - pied:
		for ligne: Node in lignes.get_children():
			lignes.remove_child(ligne)
			ligne.queue_free()
		for m: Dictionary in page: _ligne(lignes, app, state, m, largeur - 14.0, true)
	load("res://ui/immersive08/reception_lettre.gd")._pied(card, app, page[-1], height)

static func _ligne(lignes: Control, app: Control, state: Dictionary, message: Dictionary, largeur: float, serre := false) -> float:
	var dit := contenu(message)
	var gauche := 78.0
	var place := largeur - gauche - 20.0
	var corps_objet := C.font_px(27)
	var corps_texte := C.font_px(22)
	# Un libellé ne descend jamais sous 23 px de haut (thème du jeu) : compté dans la hauteur de la ligne.
	var h_exp := maxf(24.0, C.font(500).get_height(C.font_px(18)) + 1.0) / C.density
	var drapeaux := TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_MANDATORY
	var mesure := func(texte: String, corps: int, graisse: int) -> float:
		return 0.0 if texte.is_empty() else maxf((C.font(graisse).get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, float(C.px(place)) - 4.0, corps, -1, drapeaux).y + 2.0), 24.0) / C.density
	var h_objet: float = mesure.call(str(dit[0]), corps_objet, 700)
	var h_texte: float = mesure.call(str(dit[1]), corps_texte, 500)
	var haut := 8.0 if serre else 16.0
	var entre := 0.0 if serre else 4.0
	var hauteur := haut + h_exp + entre + h_objet + (entre + h_texte if h_texte > 0.0 else 0.0) + (9.0 if serre else 18.0)
	var id := str(message.id)
	var row := C.button("", func():
		fermer(state)
		state.selected = id
		state.press_opened = ""
		Canvas._redraw(app, Canvas._row_id(message)), false, app.accent)
	row.name = "InboxMatinLigne_" + id.validate_node_name()
	row.custom_minimum_size = Vector2(largeur, hauteur) * C.density
	row.set_meta("message_id", id)
	row.accessibility_name = "%s. %s" % [dit[0], dit[1]]
	lignes.add_child(row)
	var fond = load("res://ui/survol_ligne.gd").appliquer(row, false, Color(C.PANEL, 0), app.accent, 0.0)
	fond.sans_rayure = true
	D.rect(row, Rect2(0, hauteur - 1, largeur, 1), C.Charte.FILET)
	Haut.visage_expediteur(row, app, message, Rect2(10, haut + 2.0, 50, 50))
	var facultatif: bool = message.has("club_mail") and ClubMail.awaiting(app.model, message.club_mail) and _type(message) != "meteo"
	var y := haut
	_texte(row, Rect2(gauche, y, place, h_exp), Canvas._sender(app, message) + ("  ·  réponse possible" if facultatif else ""), C.font_px(18), C.GOLD if facultatif else C.MUTED, 500, "InboxMatinExpediteur")
	y += h_exp + entre
	_texte(row, Rect2(gauche, y, place, h_objet), str(dit[0]), corps_objet, C.IVORY, 700, "InboxMatinObjet")
	y += h_objet + entre
	if h_texte > 0.0: _texte(row, Rect2(gauche, y, place, h_texte), str(dit[1]), corps_texte, C.Charte.IVOIRE_2, 500, "InboxMatinTexte")
	for noeud: Node in row.find_children("*", "Control", true, false): (noeud as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return hauteur

static func _texte(parent: Control, zone: Rect2, valeur: String, corps: int, couleur: Color, graisse: int, nom: String) -> void:
	var label := Label.new()
	label.text = valeur
	label.name = nom
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", C.font(graisse))
	label.add_theme_font_size_override("font_size", corps)
	label.add_theme_color_override("font_color", couleur)
	label.add_theme_constant_override("line_spacing", 0)
	parent.add_child(label)
	D.place(label, zone)
