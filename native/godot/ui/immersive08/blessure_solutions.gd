extends RefCounted
## Solutions à la blessure (choix A de Léo, 16/12/2026) : sous la carte du blessé, dans le courrier du médecin, qui
## peut jouer à son poste (effectif, puis centre de formation), « Recruter un … » et le joker médical s'il est ouvert.
## Rien si le joueur n'est plus blessé ou n'est plus au club.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Fam = preload("res://ui/familiarite_poste.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Decisions = preload("res://ui/decision_views.gd")
const Joker = preload("res://ui/immersive08/joker_medical_page.gd")
const Etat = preload("res://ui/management_state.gd")

const MOIS := ["JANV.", "FÉVR.", "MARS", "AVRIL", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
const UNITES := {"Pilier gauche": "PILIER GAUCHE", "Talonneur": "TALONNEUR", "Pilier droit": "PILIER DROIT",
	"Deuxième ligne": "DEUXIÈME LIGNE", "Troisième ligne": "TROISIÈME LIGNE", "Troisième ligne aile": "TROISIÈME LIGNE AILE",
	"Troisième ligne centre": "TROISIÈME LIGNE CENTRE", "Numéro 8": "NUMÉRO 8", "Demi de mêlée": "DEMI DE MÊLÉE",
	"Demi d’ouverture": "OUVREUR", "Demi d'ouverture": "OUVREUR", "Ailier": "AILIER", "Centre": "CENTRE", "Arrière": "ARRIÈRE"}
const COURTS := {"Demi d’ouverture": "Ouvreur", "Demi d'ouverture": "Ouvreur", "Demi de mêlée": "Mêlée",
	"Troisième ligne aile": "3e ligne aile", "Troisième ligne centre": "3e ligne centre", "Troisième ligne": "3e ligne",
	"Deuxième ligne": "2e ligne"}
const HAUT_TITRE := 88.0
const PAS_LIGNE := 74.0
const HAUT_LIGNE := 68.0
const NB_LIGNES := 3

static func bloc_mail(app: Control, message: Dictionary, largeur: float) -> Control:
	var mail: Variant = message.get("club_mail")
	if not mail is Dictionary or str(mail.get("type", "")) != "blessure": return null
	var blesse := {}
	for p: Dictionary in app.model.get("squad", []):
		if str(p.get("id", "")) == str(mail.get("joueur", "")): blesse = p
	if blesse.is_empty() or int(blesse.get("injury", 0)) <= 0: return null
	var numero := int(blesse.get("primaryPosition", 0))
	if numero < 1 or numero > 15: return null
	var doublures := _choisis(app, app.model.get("squad", []), str(blesse.id), numero, Fam.DEPANNE)
	var centre: Array = app.model.get("decisions", {}).get("development", {}).get("academy", [])
	var espoirs := _choisis(app, centre, str(blesse.id), numero, Fam.CONFIRME)

	var lignes := maxi(1, maxi(doublures.size(), espoirs.size()))
	var y_boutons := HAUT_TITRE + lignes * PAS_LIGNE + 4.0
	var hauteur := y_boutons + 56.0
	var racine := Control.new()
	racine.name = "BlessureSolutions"
	racine.custom_minimum_size = Vector2(C.px(largeur), C.px(hauteur))
	racine.set_meta("hauteur_px", float(C.px(hauteur)))
	var titre := D.text(racine, 0, 34, "QUI JOUE EN %d ?" % numero, 32, Charte.DORE, 800, largeur)
	titre.name = "BlessureTitre"
	var colonne := (largeur - 12.0) / 2.0
	_colonne(app, message, racine, 0.0, colonne, "DANS L’EFFECTIF", doublures, numero, "BlessureDoublure_", "player")
	_colonne(app, message, racine, colonne + 12.0, colonne, "AU CENTRE DE FORMATION", espoirs, numero, "BlessureEspoir_", "academy")

	var recruter := _bouton(racine, 0.0, y_boutons, "RECRUTER UN %s  →" % str(UNITES.get(str(blesse.pos), str(blesse.pos).to_upper())), Charte.CREME, "BlessureRecruter")
	var libres := _libres(app.model)
	if not libres.get("open", true):
		recruter.disabled = true
		recruter.mouse_default_cursor_shape = Control.CURSOR_ARROW
		var date := str(libres.get("reopens", ""))
		recruter.text = "RECRUTER · DÈS LE %d %s" % [int(date.substr(8, 2)), MOIS[clampi(int(date.substr(5, 2)) - 1, 0, 11)]] if date.length() >= 10 else "RECRUTEMENT FERMÉ"
		_ajuster(recruter)
	else:
		recruter.pressed.connect(func():
			app.management_ui.market["poste_groupe"] = ""
			app.management_ui.market["position_libre"] = true
			Decisions.open_market_position(app, str(blesse.pos)))
	if _joker_ouvert(app.model, str(blesse.id)):
		var joker := _bouton(racine, recruter.get_meta("fin_x") + 14.0, y_boutons, "✚  JOKER MÉDICAL", Joker.VERT, "BlessureJoker")
		joker.pressed.connect(func():
			Joker.preparer(app, str(blesse.id))
			app._navigate("Recrutement", false))
	return racine

## Disponibles seulement (ni blessé, ni suspendu, ni en sélection : règle de l'Effectif), aisance au poste d'abord, puis la lettre de niveau que le joueur lit à côté du nom.
static func _choisis(app: Control, source: Array, blesse: String, numero: int, seuil: int) -> Array:
	var cles := {}
	var choisis := source.filter(func(p: Dictionary): return str(p.get("id", "")) != blesse and Etat.indisponibilite(p).is_empty() and Fam.niveau(p, numero) >= seuil)
	for p: Dictionary in choisis:
		var lettre: Dictionary = Notation.lettre_niveau(app.model, p, true)
		cles[str(p.id)] = Fam.niveau(p, numero) * 1000 + int(lettre.get("bas", -1)) + int(lettre.get("haut", -1))
	choisis.sort_custom(func(a: Dictionary, b: Dictionary): return cles[str(a.id)] > cles[str(b.id)] if cles[str(a.id)] != cles[str(b.id)] else str(a.name) < str(b.name))
	return choisis.slice(0, NB_LIGNES)

static func _colonne(app: Control, message: Dictionary, racine: Control, x: float, largeur: float, titre: String, joueurs: Array, numero: int, prefixe: String, genre: String) -> void:
	D.text(racine, x, 70, titre, 17, Charte.IVOIRE_2, 800, largeur)
	if joueurs.is_empty():
		D.text(racine, x + 14, HAUT_TITRE + 42, "AUCUN", 21, Charte.IVOIRE_3, 700, largeur - 28)
		return
	for i in joueurs.size():
		_ligne(app, message, racine, Rect2(x, HAUT_TITRE + i * PAS_LIGNE, largeur, HAUT_LIGNE), joueurs[i], numero, prefixe, genre)

## Visage, nom, poste d'origine et âge, aisance au poste (barres + mot), lettre de niveau. Un clic ouvre la fiche.
static func _ligne(app: Control, message: Dictionary, racine: Control, zone: Rect2, joueur: Dictionary, numero: int, prefixe: String, genre: String) -> void:
	var id := str(joueur.id)
	var bouton := Button.new()
	bouton.name = prefixe + id.replace(":", "_").replace(".", "_")
	bouton.set_meta("player_id", id)
	bouton.accessibility_name = str(joueur.name)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, 10, 0))
	bouton.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, 10, 0))
	bouton.add_theme_stylebox_override("pressed", C.box(Charte.SELECTION, Color.TRANSPARENT, 10, 0))
	bouton.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, 10, 0))
	racine.add_child(bouton)
	D.place(bouton, zone)
	bouton.pressed.connect(func():
		if not is_instance_valid(app.navigation_controller): return
		load("res://ui/immersive08/reception_canvas.gd")._open_related(app, message, func(): app.navigation_controller.open_entity({"kind": genre, "id": id})))
	var h := zone.size.y
	Joker._visage(bouton, joueur, Rect2(8, 8, h - 16, h - 16))
	var mots := str(joueur.name).split(" ")
	var nom := " ".join(mots.slice(1)) if mots.size() > 1 else str(joueur.name)
	var x := h + 4.0
	var place := maxf(60.0, zone.size.x - x - 210.0)
	_texte(bouton, x, 31, nom, 23, Charte.IVOIRE, 800, place)
	var age: Variant = joueur.get("age")
	var sous := str(COURTS.get(str(joueur.pos), str(joueur.pos))) + (" · %d ans" % int(age) if age is int or age is float else "")
	_texte(bouton, x, 55, sous, 17, Charte.IVOIRE_2, 600, place)
	Fam.poser(bouton, zone.size.x - 196.0, h / 2.0 + 8.0, Fam.niveau(joueur, numero), 17, "Aisance")
	Notation.pastille_note(bouton, zone.size.x - 48.0, h / 2.0, Notation.lettre_niveau(app.model, joueur, true), 36)
	for enfant: Node in bouton.find_children("*", "Control", true, false): (enfant as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _texte(parent: Control, x: float, base: float, valeur: String, taille: int, couleur: Color, poids: int, largeur: float) -> void:
	var t := D.text(parent, x, base, valeur, taille, couleur, poids, largeur)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

## Bouton à contour (l'aplat doré de l'écran reste au bandeau).
static func _bouton(parent: Control, x: float, y: float, texte: String, teinte: Color, id: String) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.accessibility_name = texte
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Charte.TITRE)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(22)))
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(etat, teinte)
	b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	b.add_theme_stylebox_override("normal", C.box(Color.TRANSPARENT, Color(teinte, .55), 26, 1))
	b.add_theme_stylebox_override("hover", C.box(Color(teinte, .10), teinte, 26, 1))
	b.add_theme_stylebox_override("pressed", C.box(Color(teinte, .18), teinte, 26, 1))
	b.add_theme_stylebox_override("disabled", C.box(Color.TRANSPARENT, Charte.FILET, 26, 1))
	b.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, 26, 1))
	parent.add_child(b)
	b.set_meta("zone", Vector2(x, y))
	_ajuster(b)
	return b

static func _ajuster(b: Button) -> void:
	var origine: Vector2 = b.get_meta("zone")
	# Petite fenêtre : la police est au plancher et les marges du bouton ne rétrécissent pas, la largeur suit.
	var largeur := maxf(Kit.largeur(b.text, 22) + 64.0, b.get_combined_minimum_size().x / C.density + 16.0)
	D.place(b, Rect2(origine.x, origine.y, largeur, 52))
	b.set_meta("fin_x", origine.x + largeur)

static func _libres(model: Dictionary) -> Dictionary:
	var calendrier: Variant = model.get("mutations")
	if not calendrier is Dictionary or not calendrier.get("available", false): return {}
	var libres: Variant = calendrier.get("freeAgents")
	return libres if libres is Dictionary else {}

static func _joker_ouvert(model: Dictionary, blesse: String) -> bool:
	if not Joker.disponible(model): return false
	return Joker.absents(model).any(func(a: Dictionary): return str(a.get("playerId", "")) == blesse and a.get("ouvert", false) == true)
