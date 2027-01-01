extends Control
## Suivi (maquette A de Léo du 14/12/2026) : la liste des joueurs suivis en tableau trié, onglets par catégorie (Cibles,
## Jeunes, À vendre, Adversaires), filtre de poste, barre d'actions du joueur choisi. Affichage seul : le moteur
## (`clubLife.listeSuivi`, native/engine/liste-suivi.cjs) tient la liste, les clics envoient `suivi_epingler` /
## `suivi_retirer`. Étoile = celle du Recrutement (etoile_suivi.gd). Clavier : onglets, pastilles, en-têtes de tri, lignes
## (↑/↓, Entrée = fiche, Suppr ou Y = retirer), barre d'actions.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Etoile = preload("res://ui/immersive08/etoile_suivi.gd")
const Pastille = preload("res://ui/immersive08/pastille_action.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Identity = preload("res://ui/player_identity.gd")
const Portraits = preload("res://ui/game_skin.gd")
const Connaissance = preload("res://ui/player_knowledge_text.gd")
const FocusLater = preload("res://ui/focus_later.gd")
const Propositions = preload("res://ui/immersive08/suivi_propositions.gd")

const ROUTE := "Suivi"
const LARGEUR := 2248.0
const HAUTEUR := 1250.0
const HAUT_TABLEAU := 262.0
const BAS_TABLEAU := 1110.0
const BARRE_Y := 1136.0
## Jusqu’à ce nombre de lignes, la place qui reste sous le tableau montre des joueurs à suivre.
const PEU := 5
const FOCUS_CHAMP := ["JOUEUR", "POSTE", "CLUB", "ÂGE", "NIV.", "CATÉGORIE", "CONTRAT", "DERNIER MOUVEMENT"]
const TRIS := ["joueur", "poste", "club", "age", "niveau", "categorie", "contrat", "mouvement"]
## Colonnes (x, largeur) en unités : étoile et visage devant, « Fiche » à droite.
const COL := {"joueur": [58.0, 440.0], "poste": [520.0, 250.0], "club": [790.0, 330.0], "age": [1130.0, 70.0], "niveau": [1230.0, 70.0],
	"categorie": [1340.0, 230.0], "contrat": [1590.0, 130.0], "mouvement": [1740.0, 360.0], "fiche": [2120.0, 110.0]}
const AVANTS := ["Pilier", "Talonneur", "Deuxième", "Troisième", "Numéro 8"]
const POSTES := ["Tous les postes", "Avants", "Demis", "Trois-quarts"]
const TONS := {"rouge": Charte.PERTE, "or": Charte.DORE, "vert": Charte.VERT_CLAIR}

var app: Control
var etat: Dictionary
var lignes: Array = []
var visibles: Array = []
var table_rows: Control
var h_ligne := 32.0

static func build(owner_app: Control, canvas: Control) -> void:
	var page: Control = load("res://ui/immersive08/suivi_page.gd").new()
	page.app = owner_app
	page.name = "SuiviPage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	canvas.custom_minimum_size.y = maxf(canvas.custom_minimum_size.y, HAUTEUR * C.density)
	D.place(page, Rect2(0, 0, LARGEUR, HAUTEUR))
	page._construire()

static func caption(_owner_app: Control) -> String:
	return ROUTE

static func _poste(ligne: Dictionary) -> int:
	var p := str(ligne.get("pos", ""))
	for mot: String in AVANTS:
		if p.begins_with(mot): return 1
	return 2 if p.begins_with("Demi") else 3

## Un des nôtres : la même lettre que sur la feuille et la fiche (le moteur marque la ligne `own`).
static func _notre(ligne: Dictionary) -> bool:
	return bool(ligne.get("own", false)) or Connaissance.owned(ligne)

static func _niveau(ligne: Dictionary) -> int:
	return int(_lettre(ligne).get("bas", -1))

static func _lettre(ligne: Dictionary) -> Dictionary:
	return Notation.lettre_champ(ligne.get("fiche", ligne), "rating", _notre(ligne))

## La ligne du moteur n'a ni visage ni connaissance du staff : on lui joint le joueur que les autres écrans montrent (effectif,
## libres, marché entre clubs), pour le même visage et la même lettre partout.
func _completer(brutes: Array) -> Array:
	if brutes.is_empty(): return []
	var connus := {}
	for l: Dictionary in brutes: connus[str(l.get("id", ""))] = {}
	var vie: Dictionary = app.model.get("clubLife", {})
	for source: Variant in [app.model.get("squad"), app.model.get("market"), vie.get("interclubMarket", {}).get("candidates")]:
		if not source is Array: continue
		for p: Variant in source:
			if p is Dictionary and connus.has(str(p.get("id", ""))) and (connus[str(p.id)] as Dictionary).is_empty(): connus[str(p.id)] = p
	return brutes.map(func(l: Dictionary) -> Dictionary:
		var fiche: Dictionary = connus[str(l.get("id", ""))]
		if fiche.is_empty(): return l
		var complete := l.duplicate()
		complete["fiche"] = fiche
		return complete)

func _construire() -> void:
	if not app.management_ui.get("suivi") is Dictionary: app.management_ui.suivi = {"cat": "", "poste": 0, "tri": "", "sens": 1, "choisi": ""}
	etat = app.management_ui.suivi
	h_ligne = C.reach(32.0)
	lignes = _completer(Etoile.lignes(app))
	var titre := Kit.titre_page(self, 0, 52, "Suivi", 58, 600)
	titre.name = "SuiviTitre"
	var compteur := D.text(self, LARGEUR, 48, "%d / %d" % [Etoile.ids(app).size(), int(Etoile.donnees(app).get("max", 60))], 30, Charte.IVOIRE, 800, 300, HORIZONTAL_ALIGNMENT_RIGHT)
	compteur.name = "SuiviCompte"
	_onglets()
	_base()
	_filtres()
	_filtrer()
	if visibles.is_empty() and _propositions(HAUT_TABLEAU, BARRE_Y + 100.0, "SuiviVide"):
		_rendre_focus()
		return
	var peu := visibles.size() <= PEU and not visibles.is_empty()
	var bas := HAUT_TABLEAU + C.reach(36.0) + visibles.size() * h_ligne + 8.0 if peu else BAS_TABLEAU
	if peu and not _propositions(bas + 16.0, BAS_TABLEAU, "SuiviSuite"): bas = BAS_TABLEAU
	_tableau(bas)
	_barre()
	_rendre_focus()

## Joueurs à suivre entre `haut` et `bas`, dans la catégorie ouverte. Faux si le club n’a personne à proposer.
func _propositions(haut: float, bas: float, nom: String) -> bool:
	var bloc := Control.new()
	bloc.name = nom
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(bloc)
	D.place(bloc, Rect2(0, haut, LARGEUR, bas - haut))
	var poste := int(etat.poste)
	if Propositions.construire(app, bloc, Rect2(0, 0, LARGEUR, bas - haut), str(etat.cat), func(p: Dictionary) -> bool: return poste == 0 or _poste(p) == poste) > 0: return true
	remove_child(bloc)
	bloc.queue_free()
	return false

## Le chemin vers tous les autres joueurs du Monde.
func _base() -> void:
	var b := Button.new()
	b.name = "SuiviBase"
	b.text = "Base des joueurs"
	C.style_bouton_ivoire_plein(b, 25)
	b.pressed.connect(func():
		app.management_ui.market.immersive_tab = load("res://ui/immersive08/recrutement_onglets.gd").BASE
		app.management_ui.market.navigation_id = ""
		app.management_ui.erase("recrutement_page")
		app._navigate("Recrutement"))
	add_child(b)
	var h := C.reach(56.0)
	D.place(b, Rect2(LARGEUR - 300, 152 - h / 2.0, 300, h))

func _compte(cat: String) -> int:
	var n := 0
	for l: Dictionary in lignes:
		if cat.is_empty() or str(l.get("categorie", "")) == cat: n += 1
	return n

func _onglets() -> void:
	var x := 0.0
	var tous: Array = [["", "Tous"]]
	for c: String in Etoile.CATEGORIES: tous.append([c, Etoile.NOMS[c]])
	for t: Array in tous:
		var libelle := "%s %d" % [t[1], _compte(t[0])]
		var choisi: bool = str(etat.cat) == t[0]
		var largeur := Kit.largeur(libelle, 19) + 44
		var b := Button.new()
		b.name = "SuiviOnglet_" + (t[0] if not t[0].is_empty() else "tous")
		b.text = libelle
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Charte.TITRE_GRAS if choisi else Charte.TITRE)
		b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(21)))
		var h := C.reach(44.0)
		D.tab_state(b, Vector2(largeur, h), choisi, "")
		var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 18)
		focus.set_border_width_all(2)
		focus.set_expand_margin_all(2)
		b.add_theme_stylebox_override("focus", focus)
		b.toggle_mode = true
		b.button_pressed = choisi
		var cible: String = t[0]
		b.pressed.connect(func():
			etat.cat = cible
			etat.choisi = ""
			app._render(false))
		add_child(b)
		D.place(b, Rect2(x, 152 - h / 2.0, largeur, h))
		x += largeur + 8

func _filtres() -> void:
	var x := 0.0
	for i in POSTES.size():
		var texte: String = POSTES[i]
		var actif: bool = int(etat.poste) == i
		var cible := i
		var p := Pastille.creer(self, x, 188, texte, "", "SuiviPoste_%d" % i, Charte.IVOIRE_2, func():
			etat.poste = cible
			etat.choisi = ""
			app._render(false), actif, false, true)
		# Au plancher (1280 × 720), la coche de la pastille choisie l'élargit : la suivante part de sa vraie largeur.
		x += (maxf(Pastille.largeur(texte, actif), p.size.x / C.density) if C.plancher > C.px(18) else Pastille.largeur(texte, actif)) + 10
		p.name = "SuiviPoste_%d" % i

func _filtrer() -> void:
	visibles = []
	for l: Dictionary in lignes:
		if not str(etat.cat).is_empty() and str(l.get("categorie", "")) != str(etat.cat): continue
		if int(etat.poste) > 0 and l.get("available", false) and _poste(l) != int(etat.poste): continue
		visibles.append(l)
	var tri := str(etat.tri)
	if not tri.is_empty():
		var sens := int(etat.sens)
		visibles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var va: Variant = _valeur(a, tri)
			var vb: Variant = _valeur(b, tri)
			return (va < vb) if sens > 0 else (va > vb))
	var trouve := false
	for l: Dictionary in visibles:
		if str(l.id) == str(etat.choisi): trouve = true
	if not trouve: etat.choisi = str(visibles[0].id) if not visibles.is_empty() else ""

func _valeur(l: Dictionary, tri: String) -> Variant:
	match tri:
		"joueur": return str(l.get("name", "")).to_lower()
		"poste": return str(l.get("pos", ""))
		"club": return str(l.get("club", ""))
		"age": return int(l.get("age", 0))
		"niveau": return _niveau(l)
		"categorie": return Etoile.CATEGORIES.find(str(l.get("categorie", "")))
		"contrat": return int(l.get("contractEnd", 0)) if l.get("contractEnd") != null else 9999
		_: return int(l.get("mouvement", {}).get("season", 0)) * 1000 + int(l.get("mouvement", {}).get("week", 0)) if l.get("mouvement") is Dictionary else 0
	return 0

func _tableau(bas: float) -> void:
	var panneau := D.rect(self, Rect2(0, HAUT_TABLEAU, LARGEUR, bas - HAUT_TABLEAU), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "SuiviTableau"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	var h_entete := C.reach(36.0)
	var entete := D.rect(panneau, Rect2(0, 0, LARGEUR, h_entete), Charte.BANDEAU_ENTETE, 0)
	entete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in TRIS.size():
		var k: String = TRIS[i]
		var col: Array = COL[k]
		var b := Button.new()
		b.name = "SuiviTri_" + k
		b.flat = true
		b.focus_mode = Control.FOCUS_ALL
		var fleche := (" ▲" if int(etat.sens) > 0 else " ▼") if str(etat.tri) == k else ""
		b.text = FOCUS_CHAMP[i] + fleche
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT if k != "age" else HORIZONTAL_ALIGNMENT_RIGHT
		b.add_theme_font_override("font", Charte.TITRE_GRAS)
		b.add_theme_font_size_override("font_size", C.font_px(19))
		for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(e, Charte.IVOIRE if str(etat.tri) == k else Charte.IVOIRE_3)
		var foc := C.box(Color.TRANSPARENT, Charte.DORE, 6, 0)
		foc.set_border_width_all(2)
		b.add_theme_stylebox_override("focus", foc)
		b.add_theme_stylebox_override("normal", C.box(Color.TRANSPARENT, Color.TRANSPARENT, 6, 0))
		b.pressed.connect(func():
			if str(etat.tri) == k: etat.sens = -int(etat.sens)
			else:
				etat.tri = k
				etat.sens = 1
			app._render(false))
		panneau.add_child(b)
		D.place(b, Rect2(col[0] - (6.0 if k == "joueur" else 0.0), 0, col[1] + (6.0 if k == "joueur" else 0.0), h_entete))
	var defile := ScrollContainer.new()
	defile.name = "SuiviDefile"
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panneau.add_child(defile)
	D.place(defile, Rect2(0, h_entete, LARGEUR, bas - HAUT_TABLEAU - h_entete))
	table_rows = Control.new()
	table_rows.name = "SuiviLignes"
	table_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(table_rows)
	table_rows.custom_minimum_size = Vector2(LARGEUR * C.density, maxf(1.0, visibles.size() * h_ligne * C.density))
	for i in visibles.size(): _ligne(visibles[i], i)
	if visibles.is_empty():
		var vide := D.text(table_rows, LARGEUR / 2.0, 120, "☆", 64, Charte.IVOIRE_3, 800, 200, HORIZONTAL_ALIGNMENT_CENTER)
		vide.name = "SuiviVide"
		vide.set_meta("ligne_vide", true)

func _ligne(l: Dictionary, index: int) -> void:
	var id := str(l.id)
	var choisi := id == str(etat.choisi)
	var row := Button.new()
	row.name = "SuiviLigne_" + id.replace(":", "_")
	row.set_meta("player_id", id)
	row.focus_mode = Control.FOCUS_ALL
	row.accessibility_name = "%s, %s" % [l.get("name", ""), l.get("pos", "")]
	load("res://ui/survol_ligne.gd").appliquer(row, choisi, Color.TRANSPARENT, app.accent)
	table_rows.add_child(row)
	var h := h_ligne
	D.place(row, Rect2(0, index * h, LARGEUR, h))
	if index % 2 == 1:
		var bande := D.rect(row, Rect2(0, 0, LARGEUR, h), Color(Charte.CREME, 0.045))
		bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.line(row, Vector2(0, h - 1), Vector2(LARGEUR, h - 1), Color(Charte.FILET, .5))
	var dy := (h - 32.0) / 2.0
	var dispo: bool = l.get("available", false)
	var gris := Charte.IVOIRE_2
	# Visage + drapeau + nom.
	var tete: Dictionary = l.get("fiche", l)
	var portrait: Variant = tete.get("portraitIndex")
	var visage := Portraits.portrait_lazy(int(portrait) if portrait != null else int(abs(hash(id)) % 16), C.px(31), tete)
	if visage is Control:
		row.add_child(visage)
		D.place(visage, Rect2(COL.joueur[0], 2 + dy, 28, 28))
	var drapeau := Identity.flag_texture(str(l.get("playerFacts", {}).get("flagCode", "")) if l.get("playerFacts") is Dictionary else "")
	var x_nom: float = COL.joueur[0] + 70.0
	if drapeau != null:
		var image := TextureRect.new()
		image.texture = drapeau
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(image)
		D.place(image, Rect2(COL.joueur[0] + 36.0, 7 + dy, 26, 18))
	var nom := D.text(row, x_nom, 22 + dy, str(l.get("name", "—")), 20, Charte.IVOIRE if dispo else gris, 700, COL.joueur[1] - 76.0)
	nom.name = "SuiviNom"
	if dispo:
		D.text(row, COL.poste[0], 22 + dy, str(l.get("pos", "—")), 20, Charte.IVOIRE, 500, COL.poste[1])
		D.text(row, COL.club[0], 22 + dy, str(l.get("club", "")) if not l.get("libre", false) else "Libre", 20, gris, 500, COL.club[1])
		D.text(row, COL.age[0], 22 + dy, str(int(l.get("age", 0))), 20, Charte.IVOIRE, 500, COL.age[1], HORIZONTAL_ALIGNMENT_RIGHT)
		Notation.pastille_note(row, COL.niveau[0] + 14.0, 16.0 + dy, _lettre(l), 26.0, "SuiviNiveau")
		var fin: Variant = l.get("contractEnd")
		D.text(row, COL.contrat[0], 22 + dy, Portraits.contract_year(fin) if fin != null else "—", 20, gris, 500, COL.contrat[1])
	var cat := str(l.get("categorie", "cibles"))
	var tag := D.rect(row, Rect2(COL.categorie[0], 4 + dy, minf(COL.categorie[1], Kit.largeur(Etoile.NOMS.get(cat, cat), 18) + 30), 24), Color(Charte.VERT_FRANC, 0.5), Charte.RAYON_PETIT)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.name = "SuiviCategorie"
	D.text(tag, 14, 18, str(Etoile.NOMS.get(cat, cat)), 18, Charte.VERT_CLAIR, 700, COL.categorie[1])
	var mv: Variant = l.get("mouvement")
	if mv is Dictionary:
		var m := D.text(row, COL.mouvement[0], 22 + dy, str(mv.get("texte", "")), 20, TONS.get(str(mv.get("ton", "vert")), Charte.VERT_CLAIR), 600, COL.mouvement[1])
		m.name = "SuiviMouvement"
	D.text(row, COL.fiche[0], 22 + dy, "Fiche", 19, Charte.IVOIRE, 800, COL.fiche[1], HORIZONTAL_ALIGNMENT_RIGHT)
	row.pressed.connect(func():
		etat.choisi = id
		etat.focus_id = id
		app._render(false))
	row.gui_input.connect(_touche.bind(row, id, l))
	Etoile.poser(app, row, id, str(l.get("name", "")), cat, Rect2(2, 0, maxf(48.0, C.reach(48.0)), h))

## Entrée = fiche, Suppr ou Y = retirer du suivi, ↑/↓ = ligne voisine.
func _touche(event: InputEvent, row: Button, id: String, l: Dictionary) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo: return
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if l.get("available", false): _fiche(id)
			row.accept_event()
		KEY_DELETE, KEY_Y:
			if not event.ctrl_pressed and not event.alt_pressed:
				# Le retrait redessine la page : le focus passe à la ligne voisine (suivante, sinon précédente), sinon au tableau.
				var i := visibles.find(l)
				var voisine: Dictionary = visibles[i + 1] if i >= 0 and i + 1 < visibles.size() else (visibles[i - 1] if i > 0 else {})
				etat.focus_id = str(voisine.get("id", ""))
				if str(etat.choisi) == id: etat.choisi = etat.focus_id
				Etoile.basculer(app, id, str(l.get("categorie", "cibles")))
			row.accept_event()

## Rend le focus clavier à la ligne voulue (après un clic de ligne ou un retrait) ; liste vide : en-tête du tri.
func _rendre_focus() -> void:
	if not etat.has("focus_id"): return
	var voulu := str(etat.focus_id)
	# Gardé tant que le moteur répond (le retrait redessine la page deux fois), rendu seulement une fois la réponse reçue.
	if not app.waiting: etat.erase("focus_id")
	var cible: Control = null
	for ligne: Node in table_rows.get_children():
		if ligne is Button and str(ligne.get_meta("player_id", "")) == voulu and not voulu.is_empty(): cible = ligne
	if cible == null: cible = find_child("SuiviTri_joueur", true, false) as Control
	if cible == null: cible = find_child("SuiviOnglet_tous", true, false) as Control
	if cible != null: FocusLater.grab(cible)

func _fiche(id: String) -> void:
	load("res://ui/immersive08/transfert_kit.gd").ouvrir_fiche(app, id, "suivi")

func _choisi() -> Dictionary:
	for l: Dictionary in visibles:
		if str(l.id) == str(etat.choisi): return l
	return {}

## Barre d'actions du joueur choisi : Approcher, Observer, Fiche, Changer de catégorie, Retirer du suivi.
func _barre() -> void:
	var barre := D.rect(self, Rect2(0, BARRE_Y, LARGEUR, 100), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	barre.name = "SuiviBarre"
	barre.mouse_filter = Control.MOUSE_FILTER_PASS
	var l := _choisi()
	if l.is_empty(): return
	var id := str(l.id)
	var dispo: bool = l.get("available", false)
	D.text(barre, 24, 34, str(l.get("name", "")).to_upper(), 30, Charte.IVOIRE, 800, 900).name = "SuiviChoisi"
	if dispo:
		var detail := "%s · %d ans%s" % [l.get("pos", ""), int(l.get("age", 0)), " · " + str(l.club) if not str(l.get("club", "")).is_empty() else ""]
		D.text(barre, 24, 74, detail, 19, Charte.IVOIRE_2, 500, 900)
	var x := LARGEUR - 28.0
	var actions: Array = []
	if dispo and not l.get("own", false):
		var obs: Variant = l.get("scouting")
		var cout := ""
		if obs is Dictionary and obs.get("available", false) and not obs.get("pending", false) and obs.get("context") is Dictionary:
			cout = "Observer · %d k€" % int(round(float(obs.get("cost", 0)) / 1000.0))
		actions.append(["Approcher le joueur", "SuiviApprocher", true, func(): load("res://ui/immersive08/transfert_kit.gd").approcher(app, id, {})])
		if not cout.is_empty():
			var ctx: Dictionary = obs.get("context")
			actions.append([cout, "SuiviObserver", false, func(): app._command("observe_player", {"playerId": id, "confirmed": true, "context": ctx.duplicate(true)})])
	if dispo: actions.append(["Fiche", "SuiviFiche", false, func(): _fiche(id)])
	actions.append(["Changer de catégorie", "SuiviCategorie_Suivante", false, func(): Etoile.classer(app, id, Etoile.categorie_suivante(str(l.get("categorie", "cibles"))))])
	actions.append(["Retirer du suivi", "SuiviRetirer", false, func(): Etoile.basculer(app, id, str(l.get("categorie", "cibles")))])
	actions.reverse()
	for a: Array in actions:
		var texte: String = a[0]
		var larg := Pastille.largeur(texte, false) + 20
		x -= larg
		var p := Pastille.creer(barre, x + larg, 33, texte, "", a[1], Charte.DORE if a[2] else Charte.IVOIRE, a[3], false, true, true)
		p.name = a[1]
		x -= 12.0
