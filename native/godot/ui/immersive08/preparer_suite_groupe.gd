extends RefCounted
## « Préparer la suite » : le groupe et sa rotation sur les trois rencontres (débute, banc, repos), filtres, joueurs du poste
## choisi, joueurs prêtés ; au pied, repères, raison d'une absence et actions de l'équipe. Les lignes sont construites une
## fois : un clic ne fait que les ranger, les cacher ou refaire leurs repères.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Liste = preload("res://ui/immersive08/tactics_liste.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Poste = preload("res://ui/immersive08/tactics_poste.gd")
const Visuels = preload("res://ui/contextual/training_visuels.gd")
const Etoiles = preload("res://ui/immersive08/liste_etoiles.gd")
const Sante = preload("res://ui/pastilles_sante.gd")
const Survol = preload("res://ui/survol_ligne.gd")
const Feuille = preload("res://ui/immersive08/preparer_suite_feuille.gd")
const Reprise = preload("res://ui/immersive08/preparer_suite_reprise.gd")
const FILTRES := [["tous", "Tous"], ["avants", "Avants"], ["arrieres", "Arrières"], ["repos", "Au repos"]]
const X_MATCH := 692.0
const L_MATCH := 116.0
const Y_LIGNES := 128.0
const PIED := 66.0

var page: Control
var taille := Vector2.ZERO
var bloc: Panel
var tete: Control
var titres: Control
var pied: Control
var defil: ScrollContainer
var corps: Control
var lignes := {}
var ordre: Array = []
var derniere_vue: Array = []

func construire(ecran: Control, zone: Rect2) -> void:
	page = ecran
	taille = zone.size
	bloc = D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	bloc.name = "SuiteGroupe"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	D.rect(bloc, Rect2(0, 62, taille.x, 64), Charte.BANDEAU_ENTETE)
	titres = _couche("SuiteTitres")
	tete = _couche("SuiteTete")
	defil = ScrollContainer.new()
	defil.name = "SuiteDefilement"
	defil.follow_focus = true
	defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bloc.add_child(defil)
	D.place(defil, Rect2(0, Y_LIGNES, taille.x, taille.y - Y_LIGNES - PIED))
	corps = Control.new()
	corps.name = "SuiteLignes"
	corps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defil.add_child(corps)
	D.rect(bloc, Rect2(0, taille.y - PIED, taille.x, 1.5), Charte.FILET)
	pied = _couche("SuitePied")

func _couche(nom: String) -> Control:
	var couche := Control.new()
	couche.name = nom
	couche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(couche)
	couche.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return couche

## Vide la couche si sa clé a changé ; faux quand il n'y a rien à refaire. Le bouton qui avait le focus le retrouve.
func _refaire(couche: Control, cle: Array) -> bool:
	if couche.get_meta("cle", null) == cle: return false
	couche.set_meta("cle", cle)
	var tenu: Control = couche.get_viewport().gui_get_focus_owner() if couche.is_inside_tree() else null
	couche.set_meta("focus", str(tenu.name) if tenu != null and couche.is_ancestor_of(tenu) else "")
	for enfant: Node in couche.get_children():
		couche.remove_child(enfant)
		enfant.queue_free()
	return true

func _rendre_focus(couche: Control) -> void:
	var nom := str(couche.get_meta("focus", ""))
	if nom.is_empty(): return
	var bouton := couche.find_child(nom, true, false) as Control
	if bouton == null: bouton = couche.find_children("*", "BaseButton", true, false).front() as Control
	if bouton != null: bouton.grab_focus()

func maj() -> void:
	_titres()
	_tete()
	_lignes()
	_pied()

# --- Tête -------------------------------------------------------------------------------------------------------------

func _titres() -> void:
	if not _refaire(titres, [page.e.match]): return
	var matchs: Array = page.matchs()
	D.rect(titres, Rect2(X_MATCH + page.e.match * L_MATCH, 62, L_MATCH, taille.y - 62 - PIED), Color(Charte.IVOIRE, .07))
	Kit.texte(titres, 16, 102, "Joueur", Charte.IVOIRE_2, 200, 17)
	Kit.texte(titres, 440, 102, "Niveau", Charte.IVOIRE_2, 90, 17, HORIZONTAL_ALIGNMENT_CENTER)
	Kit.texte(titres, 500, 88, "Condition", Charte.IVOIRE_2, 180, 17)
	Kit.texte(titres, 500, 115, "aujourd’hui", Charte.IVOIRE_2, 180, 16).name = "SuiteConditionDuJour"
	for i in matchs.size():
		var x := X_MATCH + L_MATCH * (i + .5)
		var encre: Color = Charte.IVOIRE if i == page.e.match else Charte.IVOIRE_2
		Kit.texte(titres, x, 88, "Match %d" % (i + 1), encre, L_MATCH, 17, HORIZONTAL_ALIGNMENT_CENTER)
		Kit.texte(titres, x, 115, page.date(str(matchs[i].get("date", "")), true), encre, L_MATCH, 16, HORIZONTAL_ALIGNMENT_CENTER)
	Kit.texte(titres, 1090, 102, "Débuts", Charte.IVOIRE_2, 96, 17, HORIZONTAL_ALIGNMENT_CENTER)

func _tete() -> void:
	var s: Array = page.slots(page.e.match)
	var slot: int = page.e.slot
	var tenue: bool = slot >= 0 and s[slot] != null
	var repos: int = page.joueurs.keys().filter(func(id: String): return not s.has(id)).size()
	if not _refaire(tete, [slot, tenue, page.e.filtre, page.e.poste, page.e.echange, page.e.message, repos]): return
	var filtres: Array = FILTRES
	if slot >= 18: filtres = [["poste", "Pour le n° %d" % (slot + 1)]]
	elif slot >= 0: filtres = [["poste", "Au poste n° %d" % (slot + 1)], ["tous", "Tous"]]
	var x := 14.0
	for f: Array in filtres:
		var actif: bool = page.e.filtre == f[0] if slot < 0 else (f[0] == "poste") == (page.e.poste or slot >= 18)
		var l: float = page.large(str(f[1]).to_upper(), C.DISPLAY, 20) + 40
		load("res://ui/immersive08/tactics_canvas.gd").pilule(tete, Rect2(x, 10, l, 42), f[1], "SuiteFiltre_" + str(f[0]), actif, _filtrer.bind(str(f[0])))
		x += l + 6
	var droite := taille.x - 14
	if slot >= 0 and tenue and page.modifiable and not page.e.echange:
		Kit.bouton_ivoire(tete, Rect2(droite - 150, 9, 150, 44), "Retirer", func(): page.retirer(slot), "SuiteRetirer")
		Kit.bouton_ivoire(tete, Rect2(droite - 330, 9, 170, 44), "Échanger", _echanger, "SuiteEchanger")
		droite -= 344
	elif page.e.echange:
		Kit.bouton_ivoire(tete, Rect2(droite - 150, 9, 150, 44), "Annuler", _echanger, "SuiteEchangeAnnuler")
		droite -= 164
	var texte := "%d joueur%s au repos" % [repos, "s" if repos > 1 else ""]
	if not str(page.e.message).is_empty(): texte = page.e.message
	elif page.e.echange: texte = "Choisis l’autre place"
	elif slot >= 0: texte = "" if tenue else "Clique un joueur pour le placer"
	if not texte.is_empty():
		Kit.texte(tete, droite - 8, 39, texte, Charte.D if not str(page.e.message).is_empty() else Charte.IVOIRE_2, droite - 16 - x, 18, HORIZONTAL_ALIGNMENT_RIGHT).name = "SuiteAide"
	_rendre_focus(tete)

func _filtrer(cle: String) -> void:
	if page.e.slot >= 0: page.e.poste = cle == "poste"
	else: page.e.filtre = cle
	page.e.message = ""
	page.maj()

func _echanger() -> void:
	page.e.echange = not page.e.echange
	page.e.message = ""
	page.maj()

# --- Lignes -----------------------------------------------------------------------------------------------------------

func _note(p: Dictionary, numero: int) -> float:
	return float(p.get("positionRatings", {}).get(str(numero), 0))

## Joueurs montrés, dans l'ordre : par poste et niveau, ou les hommes du poste choisi, les absents du jour en dernier.
func _montres() -> Array:
	var slot: int = page.e.slot
	var s: Array = page.slots(page.e.match)
	var au_poste: bool = slot >= 0 and (page.e.poste or slot >= 18)
	var rangs := {}
	for id: String in page.joueurs:
		var p: Dictionary = page.joueurs[id]
		var principal := int(p.primaryPosition) if p.get("primaryPosition") != null else 99
		var metier := 0
		if slot >= 0:
			if not page.peut_jouer(id, slot): continue
			if slot < 15:
				metier = Selection.familiarite(page.app.model, p, slot)
				if au_poste and metier < 2: continue
				rangs[id] = [int(page.absent(page.e.match, id)), -metier, -_note(p, slot + 1), id]
				continue
		else:
			if page.e.filtre == "avants" and principal > 8 or page.e.filtre == "arrieres" and principal <= 8: continue
			if page.e.filtre == "repos" and s.has(id): continue
		rangs[id] = [int(slot >= 0 and page.absent(page.e.match, id)), principal, -_note(p, principal), id]
	var ids: Array = rangs.keys()
	ids.sort_custom(func(a: String, b: String): return rangs[a] < rangs[b])
	# Prêtés : visibles à la fin du groupe entier, sans pouvoir être placés.
	if slot < 0 and page.e.filtre == "tous":
		for id: String in page.hors:
			if page.hors[id].motif == "pret": ids.append(id)
	return ids

func _lignes() -> void:
	var haut := 50.0 if C.dense() else 43.0
	var ids := _montres()
	var vue := [page.e.slot, page.e.filtre, page.e.poste]
	var montres := {}
	for k in ids.size():
		var id: String = ids[k]
		montres[id] = true
		if not lignes.has(id): lignes[id] = _ligne(id, Vector2(taille.x - 16, haut))
		var b: Button = lignes[id]
		b.visible = true
		b.position.y = C.px(haut) * k
		var fond = b.get_node_or_null(Survol.NOM)
		if fond != null and fond.rang_fixe != k:
			fond.rang_fixe = k
			fond.queue_redraw()
		if page.joueurs.has(id): _reperes(b, id, haut)
	for id: String in lignes:
		if not montres.has(id): lignes[id].visible = false
	corps.custom_minimum_size = Vector2(10, C.px(haut) * ids.size())
	ordre = ids
	if vue != derniere_vue: defil.scroll_vertical = 0
	derniere_vue = vue

func focus_premier() -> void:
	if not ordre.is_empty(): lignes[ordre[0]].grab_focus()

## Partie fixe d'une ligne : poste, visage, nom, santé.
func _ligne(id: String, zone: Vector2) -> Button:
	var p: Dictionary = page.fiche(id)
	var b := Button.new()
	b.name = "SuiteLigne_" + id.validate_node_name()
	b.set_meta("player_id", id)
	corps.add_child(b)
	Survol.appliquer(b, false, Color.TRANSPARENT, page.app.accent)
	Kit.focus_clavier(b)
	D.place(b, Rect2(0, 0, zone.x, zone.y))
	b.set_meta("cible_posee", true)
	b.pressed.connect(func(): if page.joueurs.has(id): page.choisir_joueur(id))
	b.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and page.joueurs.has(id):
			b.accept_event()
			page.choisir_joueur(id, true))
	var h := zone.y
	var base := h / 2.0 + (8.0 if C.dense() else 6.0)
	var ici: bool = page.joueurs.has(id)
	var court := Feuille.nom_court(page.nom(id), 232, 18)
	Kit.texte(b, 116, base, court[0], Charte.IVOIRE if ici else Charte.IVOIRE_3, 236, court[1]).name = "SuiteNom"
	b.accessibility_name = page.nom(id)
	if not ici:
		var a: Dictionary = page.absence(0, id)
		b.accessibility_name += ", " + page.phrase_absence(a)
		page.gras(Kit.texte(b, 412, base, page.phrase_absence(a).left(1).to_upper() + page.phrase_absence(a).substr(1), Charte.PERTE, 660, 17)).name = "SuiteEtat"
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		return b
	page.gras(D.text(b, 16, base, Etoiles.abrege(p), 17, Charte.IVOIRE_2, 700, 52, HORIZONTAL_ALIGNMENT_LEFT, true))
	var visage := G.portrait(int(p.get("portraitIndex", 0)), C.px(h - 7), p)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(visage)
	D.place(visage, Rect2(70, 3.5, h - 7, h - 7))
	Sante.une(page.app, b, 356, (h - Sante.taille().y) / 2.0, p)
	return b

## Partie vivante : niveau (au poste choisi), condition ou absence, rôle dans chaque rencontre, nombre de débuts.
func _reperes(b: Button, id: String, h: float) -> void:
	var p: Dictionary = page.joueurs[id]
	var numero: int = page.e.slot if page.e.slot < 15 else -1
	var a: Dictionary = page.absence(page.e.match, id)
	var roles: Array = range(page.matchs().size()).map(func(i: int): return page.slots(i).find(id))
	var cle := [numero, a, roles, p.get("condition")]
	if b.get_meta("cle", null) == cle: return
	b.set_meta("cle", cle)
	var ancien := b.get_node_or_null("SuiteReperes")
	if ancien != null:
		b.remove_child(ancien)
		ancien.queue_free()
	var c := Control.new()
	c.name = "SuiteReperes"
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var base := h / 2.0 + (8.0 if C.dense() else 6.0)
	Poste.poser(c, Rect2(420, h / 2.0 - 12.5, 40, 25), Selection.lettre(page.app.model, p, numero) if numero >= 0 else Selection.lettre_principale(page.app.model, p), 3, "SuiteNiveau")
	if a.is_empty():
		var v := float(p.get("condition", 0))
		var teinte := Visuels.couleur_condition(v)
		D.rect(c, Rect2(500, h / 2.0 - 4, 96, 8), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		if v > 0: D.rect(c, Rect2(500, h / 2.0 - 4, maxf(8.0, 96 * v / 100.0), 8), teinte, Charte.RAYON_PILULE)
		page.gras(D.text(c, 678, base, "%d %%" % roundi(v), 18, teinte, 700, 76, HORIZONTAL_ALIGNMENT_RIGHT, true)).name = "SuiteEtat"
	else: page.gras(Kit.texte(c, 500, base, page.mot_absence(a), Charte.PERTE if a.get("sur", false) else Charte.INTENSIF, 186, 17)).name = "SuiteEtat"
	var debuts := 0
	for i in roles.size():
		var x := X_MATCH + L_MATCH * (i + .5)
		if roles[i] < 0: D.text(c, x, base, "–", 18, Charte.IVOIRE_3, 600, 40, HORIZONTAL_ALIGNMENT_CENTER, true)
		else: repere(c, Rect2(x - 23, 5, 46, h - 10), roles[i] >= 15, str(roles[i] + 1))
		if roles[i] >= 0 and roles[i] < 15: debuts += 1
	page.gras(D.text(c, 1090, base, str(debuts) if debuts > 0 else "–", 18, Charte.INTENSIF if debuts >= 3 else Charte.IVOIRE if debuts > 0 else Charte.IVOIRE_3, 700, 60, HORIZONTAL_ALIGNMENT_CENTER, true)).name = "SuiteDebuts"

## Numéro plein : débute ; cerclé : banc.
func repere(parent: Control, zone: Rect2, sur_le_banc: bool, texte: String) -> void:
	var n := Liste.Numero.new()
	n.genre = 1 if sur_le_banc else 0
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	D.place(n, zone)
	page.gras(D.text(parent, zone.position.x + zone.size.x / 2.0, zone.position.y + zone.size.y / 2.0 + (8 if C.dense() else 6), texte, 18, Charte.IVOIRE if sur_le_banc else Charte.ENCRE, 700, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER, true))

# --- Pied -------------------------------------------------------------------------------------------------------------

func _pied() -> void:
	var i: int = page.e.match
	var s: Array = page.slots(i)
	var faits: int = page.remplis(i)
	var id := str(s[page.e.slot]) if page.e.slot >= 0 and s[page.e.slot] != null else ""
	var a: Dictionary = page.absence(i, id) if not id.is_empty() else {}
	var retour: bool = page.e.defaire.get("id", "") == page.matchs()[i].id
	var avant: int = page.remplis(i - 1) if i > 0 else 0
	var posee: bool = i == 0 and page.e.attente.is_empty() and page.e.envoi.is_empty() and page.data.get("reprise") is Dictionary and bool(page.data.reprise.pareil)
	if not _refaire(pied, [i, faits > 0, id, a, retour, avant > 0, posee]): return
	var y := taille.y - PIED
	if a.is_empty():
		repere(pied, Rect2(18, y + 17, 42, 32), false, "7")
		Kit.texte(pied, 70, y + 40, "débute", Charte.IVOIRE_2, 90, 17)
		repere(pied, Rect2(182, y + 17, 42, 32), true, "19")
		Kit.texte(pied, 234, y + 40, "banc", Charte.IVOIRE_2, 80, 17)
		Kit.texte(pied, 318, y + 40, "–  repos", Charte.IVOIRE_2, 124, 17)
	else: Kit.texte(pied, 18, y + 40, page.nom(id) + " : " + page.phrase_absence(a), Charte.PERTE if a.get("sur", false) else Charte.INTENSIF, 590, 17).name = "SuiteRaison"
	if not page.modifiable: return
	var droite := taille.x - 14
	if retour:
		Kit.bouton_ivoire(pied, Rect2(droite - 170, y + 11, 170, 44), "Annuler", page.annuler, "SuiteAnnuler")
		droite -= 182
	elif faits > 0:
		Kit.bouton_ivoire(pied, Rect2(droite - 170, y + 11, 170, 44), "Tout vider", page.vider, "SuiteVider")
		droite -= 182
	if i > 0 and avant > 0 and not retour: Kit.bouton_ivoire(pied, Rect2(droite - 326, y + 11, 326, 44), "Reprendre le match %d" % i, page.reprendre_precedent, "SuiteReprendre")
	elif posee: Kit.texte(pied, droite - 8, y + 40, "✓ Déjà sur ta feuille", Charte.V, 320, 18, HORIZONTAL_ALIGNMENT_RIGHT).name = "SuiteDejaPosee"
	elif i == 0 and faits > 0: Kit.bouton_ivoire(pied, Rect2(droite - 340, y + 11, 340, 44), "Reprendre dans ma feuille", func(): Reprise.demander(page.app, page), "SuiteFeuille")
	_rendre_focus(pied)
