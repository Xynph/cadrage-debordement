extends RefCounted
## Recrutement › Plan d'effectif et Meilleur XV (maquettes du 16/12/2026). Aucune donnée propre : projection, ordre
## par poste et lettres viennent du Planificateur (planificateur.gd). Un joueur n'est placé qu'une fois sur le terrain
## (on sert d'abord le mieux noté). Un clic choisit un poste ; un clic sur un joueur ouvre sa fiche ; « Chercher un
## joueur à ce poste » ouvre la recherche préremplie.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const Onglets = preload("res://ui/immersive08/recrutement_onglets.gd")
# Noms des postes : ceux de l'Effectif (maillots de la fiche club, abrégés de la liste de l'effectif).
const Maillots = preload("res://ui/immersive08/club_sheet_canvas.gd")
const Effectif = preload("res://ui/squad_views_socle.gd")

const LARGEUR := 2248.0
const HAUTEUR := 1288.0 # hauteur visible depuis les nouveaux espacements (#2068) : au-delà, le bas est rogné
const PELOUSE := Color("1f4a34")
const ORANGE := Color("ffb257")
const VERT := Color("7fd08a")
const AGE_ESPOIR_XV := 21
const MARGE_ETOILES := 12.0         ## marge à droite d'une rangée d'étoiles dans une carte
# Colonnes de la liste du poste (centres, unités de la ligne) : deux rangées d'étoiles tiennent côte à côte.
const X_POSTE := 510.0
const LARGE_POSTE := 140.0
const X_NIV := 644.0
const X_POT := 768.0
const X_CONTRAT := 840.0
const CORPS_POSTE := 26
const DIAMETRE_HORS_POSTE := 36.0   ## rond « hors poste » : 18 px en 720p, numéro de 13 px
## Place de chaque maillot sur le terrain (fractions de la pelouse).
const PLACES := {1: Vector2(.22, .08), 2: Vector2(.50, .08), 3: Vector2(.78, .08), 4: Vector2(.36, .24), 5: Vector2(.64, .24),
	6: Vector2(.14, .33), 8: Vector2(.50, .40), 7: Vector2(.86, .33), 9: Vector2(.32, .52), 10: Vector2(.66, .57),
	11: Vector2(.10, .74), 12: Vector2(.37, .72), 13: Vector2(.63, .75), 14: Vector2(.90, .72), 15: Vector2(.50, .90)}

## Meilleur XV : chaque maillot porte sa carte, son espoir dessous et son numéro au-dessus ; deux maillots proches en largeur
## sont écartés d'au moins 0,19 de la hauteur utile (la plus petite, en 720p, laisse encore passer toute la pièce).
const PLACES_XV := {1: Vector2(.22, .0), 2: Vector2(.50, .0), 3: Vector2(.78, .0), 4: Vector2(.36, .19), 5: Vector2(.64, .19),
	6: Vector2(.10, .30), 8: Vector2(.50, .38), 7: Vector2(.90, .30), 9: Vector2(.30, .38), 10: Vector2(.66, .57),
	11: Vector2(.10, .76), 12: Vector2(.37, .76), 13: Vector2(.63, .76), 14: Vector2(.90, .76), 15: Vector2(.50, .95)}

# ---------------------------------------------------------------- données

## Hauteur utile de la page : sous 900 px de haut, le pied des raccourcis prend sa place, rien ne doit passer dessous.
static func hauteur(app: Control) -> float:
	if app.get_window().size.y < 900: return 1210.0
	return HAUTEUR + preload("res://ui/immersive08/barre_qui_mene.gd").place_en_plus(app, HAUTEUR)

static func poste_de(numero: int) -> int:
	for i in Plan.POSTES.size():
		if numero in (Plan.POSTES[i].n as Array): return i
	return 8

## {numéro: entrée de l'ordre du poste} : le mieux noté d'abord, une seule place par joueur.
static func placer(ordres: Array) -> Dictionary:
	var paires: Array = []
	for i in ordres.size():
		for item: Dictionary in ordres[i].liste:
			if float(item.rang) < 0.0: continue
			paires.append({"item": item, "i": i})
	paires.sort_custom(func(a: Dictionary, b: Dictionary):
		var x: Dictionary = a.item
		var y: Dictionary = b.item
		if x.rang != y.rang: return x.rang > y.rang
		if x.niveau != y.niveau: return x.niveau > y.niveau
		return Notation.nom_avant(x.e.p, y.e.p))
	var pris := {}
	var places := {}
	for paire: Dictionary in paires:
		var id := str(paire.item.e.p.get("id", ""))
		if pris.has(id): continue
		for n: int in Plan.POSTES[paire.i].n:
			if not places.has(n):
				places[n] = paire.item
				pris[id] = true
				break
	return places

## La note du joueur : la lettre de son Niveau (jamais une lettre « au poste »), posée dans un rond centré en (`cx`, `cy`) ;
## réglage Lettres ou Étoiles du profil. Un joueur placé hors de son poste naturel porte en plus un signal sans lettre.
static func poser_note(app: Control, parent: Control, cx: float, cy: float, item: Dictionary, taille: float, nom: String = "", haut: bool = false) -> void:
	var montree := Plan.note_item(app.model, item)
	Notation.pastille_centree(parent, cx, cy, montree, taille, nom)
	if Plan.hors_poste(item): signal_hors_poste(parent, cx, cy, taille, item, Notation.demi_encre(montree, taille), haut)

## Signal « pas à son poste naturel » : petit rond ivoire avec le maillot de son poste naturel (choix de la direction
## artistique, 22/12/2026), en haut ou en bas à droite de la note, toujours à côté de la lettre ou des étoiles (`encre` :
## leur demi-taille), jamais dessus.
static func signal_hors_poste(parent: Control, cx: float, cy: float, taille: float, item: Dictionary, encre: Vector2, haut: bool = false) -> void:
	var d := DIAMETRE_HORS_POSTE
	var x := minf(cx + maxf(taille * 0.5, encre.x), cx + encre.x + d * 0.5)
	var libre := d * 0.5 + 2.0 / C.density   # écart voulu entre le centre du rond et l'encre
	var dx := maxf(0.0, x - cx - encre.x)
	var dy := maxf(taille * 0.42, encre.y + sqrt(maxf(0.0, libre * libre - dx * dx)))
	rond_hors_poste(parent, Vector2(x, cy - dy if haut else cy + dy), item)

static func rond_hors_poste(parent: Control, centre: Vector2, item: Dictionary) -> void:
	var d := DIAMETRE_HORS_POSTE
	var pastille := D.rect(parent, Rect2(centre - Vector2(d, d) / 2.0, Vector2(d, d)), Charte.IVOIRE, ceili(d / 2.0), Charte.PANNEAU)
	pastille.name = "NoteHorsPoste"
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texte(pastille, d / 2.0, d * 0.76, str(Familiarite.principal(item.e.p)), 26, Charte.PANNEAU, 800, d, HORIZONTAL_ALIGNMENT_CENTER)

## Nom du poste naturel au maillot `numero` : en entier s'il tient dans `place` (unités du gabarit), sinon l'abrégé de
## l'Effectif. Jamais un numéro.
static func poste_naturel(numero: int, place: float, corps: int) -> String:
	if numero < 1 or numero > 15: return "—"
	var plein := Effectif.position_label(str(Maillots.JERSEYS[numero - 1]))
	if _largeur_texte(plein, corps) <= place: return plein
	return Effectif.position_label(str(Maillots.JERSEYS[numero - 1]), true)

static func _largeur_texte(valeur: String, corps: int) -> float:
	return C.font(800).get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(corps))).x / C.density

static func _saison_texte(saison: int) -> String:
	return "%d-%02d" % [2025 + saison, (26 + saison) % 100]

static func _nombre(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

# ---------------------------------------------------------------- briques

static func _texte(parent: Node, x: float, base: float, valeur: String, taille: int, couleur: Color = Charte.IVOIRE, gras: int = 700, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, base, valeur, taille, couleur, gras, largeur, align)
	l.tooltip_text = ""
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## `cartes` : blocs posés sur le terrain ; les lignes s'arrêtent à leur bord.
static func _pelouse(page: Control, zone: Rect2, nom: String, cartes: Array[Rect2] = []) -> void:
	var fond := D.rect(page, zone, PELOUSE, 18)
	fond.name = nom
	for k in [.16, .36, .5, .64, .84]:
		var y: float = zone.position.y + zone.size.y * k
		var x := zone.position.x + 16.0
		var fin := zone.end.x - 16.0
		var coupes: Array = cartes.filter(func(r: Rect2): return y + 2.0 > r.position.y and y < r.end.y)
		coupes.sort_custom(func(a: Rect2, b: Rect2): return a.position.x < b.position.x)
		for r: Rect2 in coupes + [Rect2(fin, y, 0, 0)]:
			if r.position.x - x >= 24.0: D.rect(page, Rect2(x, y, r.position.x - x, 2), Color(1, 1, 1, .14), 0)
			x = maxf(x, r.end.x)

## Bouton transparent posé sur un dessin : survol discret, focus = contour ivoire.
static func _zone(parent: Node, zone: Rect2, id: String, libelle: String, action: Callable, rayon: int = 14, choisi: bool = false, fond: Color = Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.name = id
	b.flat = false
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = libelle
	b.add_theme_stylebox_override("normal", C.box(Color(Charte.IVOIRE, .12) if choisi else fond, Charte.IVOIRE if choisi else Color.TRANSPARENT, rayon, 0))
	b.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .12) if choisi else fond.blend(Color(1, 1, 1, .06)), Charte.IVOIRE if choisi else Color(Charte.IVOIRE, .35), rayon, 0))
	b.add_theme_stylebox_override("pressed", C.box(Color(Charte.IVOIRE, .16), Charte.IVOIRE, rayon, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, rayon, 0)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

static func _visage(parent: Control, p: Dictionary, zone: Rect2) -> void:
	load("res://ui/immersive08/recruitment_socle.gd")._portrait(parent, zone, p, str(p.get("id", "")))

static func _regler(app: Control, cle: String, valeur: int, focus: String) -> void:
	app.management_ui.market[cle] = valeur
	app.management_ui.market.focus = focus
	app._render(false)

# ---------------------------------------------------------------- Plan d'effectif

static func construire_plan(page: Control, app: Control) -> void:
	var state: Dictionary = app.management_ui.market
	var decalage := clampi(int(state.get("plan_saison", 0)), 0, 2)
	var proj := Plan.projection(app.model, decalage)
	var ordres := Plan.ordres(proj)
	var places := placer(ordres)
	var saison := int(proj.saison)
	var numero := clampi(int(state.get("plan_numero", 12)), 1, 15)
	var choisi := poste_de(numero)

	var x := 0.0
	var h := C.reach(58.0)
	for k in 3:
		var libelle: String = "%s  %s" % [Plan.SAISONS[k], _saison_texte(int(app.model.get("meta", {}).get("season", 1)) + k)]
		var largeur := Kit.largeur(libelle, 26) + 50.0
		var actif := k == decalage
		var b := Button.new()
		b.name = "PlanEffectifSaison%d" % k
		b.text = libelle
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", Charte.TITRE_GRAS)
		b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(26)))
		D.tab_state(b, Vector2(largeur, h), actif, "")
		b.icon = null
		if not actif:
			b.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PILULE, 8))
		b.pressed.connect(func(): _regler(app, "plan_saison", k, "PlanEffectifSaison%d" % k))
		page.add_child(b)
		D.place(b, Rect2(x, Onglets.HAUT, largeur, h))
		x += largeur + 8.0

	var zone := Rect2(0, Onglets.HAUT + 68.0, 1232, hauteur(app) - Onglets.HAUT - 68.0)
	_pelouse(page, zone, "PlanEffectifTerrain")
	var numeros_choisis: Array = Plan.POSTES[choisi].n
	for n: int in PLACES:
		var c: Vector2 = zone.position + Vector2(PLACES[n]) * zone.size
		var i := poste_de(n)
		var actif := n in numeros_choisis
		var libelle := "Numéro %d, %s" % [n, Plan.POSTES[i].nom]
		_zone(page, Rect2(c.x - 108, c.y - 76, 216, 174), "PlanPoste_%d" % n, libelle, _regler.bind(app, "plan_numero", n, "PlanPoste_%d" % n), 18, actif)
		if places.has(n):
			var item: Dictionary = places[n]
			var p: Dictionary = item.e.p
			poser_note(app, page, c.x, c.y - 22, item, 84, "PlanNotePoste_%d" % n, true)
			var bandeau := D.rect(page, Rect2(c.x - 102, c.y + 24, 204, 40), Charte.PANNEAU, 20)
			var nom := _texte(bandeau, 102, 29, Plan.nom_court(p), 26, Charte.IVOIRE, 800, 192, HORIZONTAL_ALIGNMENT_CENTER)
			nom.name = "PlanNomPoste_%d" % n
			nom.set_meta("joueur", str(p.get("id", "")))
			var fin: Variant = p.get("contractEnd")
			var finit: bool = not bool(item.e.espoir) and _nombre(fin) and int(fin) <= saison
			_texte(page, c.x, c.y + 90, "fin %s" % G.contract_year(fin) if finit else "%d au poste" % Plan.profondeur(ordres[i]), 24, ORANGE if finit else Color(Charte.IVOIRE, .8), 800, 200, HORIZONTAL_ALIGNMENT_CENTER).name = "PlanSousPoste_%d" % n
		else:
			D.rect(page, Rect2(c.x - 42, c.y - 64, 84, 84), Color(0, 0, 0, .25), 42, Color(Charte.IVOIRE, .35))
			_texte(page, c.x, c.y + 54, "Personne", 24, ORANGE, 800, 200, HORIZONTAL_ALIGNMENT_CENTER)
		# Numéro du maillot : contre le bord gauche de la note, sans la recouvrir (une note à deux signes, « B+ », le touchait).
		var rond := D.rect(page, Rect2(c.x - 89, c.y - 62, 44, 44), Charte.PANNEAU, 22)
		_texte(rond, 22, 31, str(n), 26, Charte.IVOIRE, 800, 44, HORIZONTAL_ALIGNMENT_CENTER)
	_liste_poste(page, app, ordres[choisi], choisi, saison, decalage)

static func _liste_poste(page: Control, app: Control, o: Dictionary, i: int, saison: int, decalage: int) -> void:
	var zone := Rect2(1248, Onglets.HAUT, LARGEUR - 1248, hauteur(app) - Onglets.HAUT)
	var panneau := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "PlanEffectifListe"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	var titre := Kit.titre_page(panneau, 24, 64, Effectif.position_label(str(Plan.POSTES[i].nom)).to_upper(), 44, 640)
	titre.name = "PlanEffectifPoste"
	titre.tooltip_text = ""
	for entete: Array in [["Poste", X_POSTE], ["Niv.", X_NIV], ["Pot.", X_POT]]:
		_texte(panneau, entete[1] + 14.0, 136, entete[0], 24, Charte.IVOIRE_2, 800, 80, HORIZONTAL_ALIGNMENT_CENTER)
	_texte(panneau, X_CONTRAT + 14.0, 136, "Contrat", 24, Charte.IVOIRE_2, 800, 120)
	var defile := ScrollContainer.new()
	defile.name = "PlanEffectifDefile"
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panneau.add_child(defile)
	D.place(defile, Rect2(14, 148, zone.size.x - 28, zone.size.y - 148 - 116))
	var lignes := Control.new()
	lignes.name = "PlanEffectifLignes"
	lignes.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(lignes)
	var entrees: Array = []
	for rang in o.liste.size(): entrees.append([o.liste[rang], rang, ""])
	for parti: Dictionary in o.partis:
		entrees.append([{"e": {"p": parti.d.p, "age": int(parti.d.p.get("age", 0)) + decalage, "espoir": false}, "note": parti.note, "niveau": parti.niveau}, -1,
			"Vendu" if parti.d.vente else "Parti"])
	var largeur := zone.size.x - 28.0 - 12.0
	for k in entrees.size():
		var item: Dictionary = entrees[k][0]
		var rang: int = entrees[k][1]
		var p: Dictionary = item.e.p
		var parti: bool = rang < 0
		var y := k * 108.0
		var id := str(p.get("id", ""))
		var ligne := _zone(lignes, Rect2(0, y, largeur, 98), "PlanRang_%d" % k, str(p.get("name", "")), Plan.ouvrir_nom.bind(app, id, bool(item.e.espoir)), 14, false, Charte.PANNEAU_2)
		ligne.set_meta("joueur", id)
		var encre := Charte.IVOIRE_3 if parti else Charte.IVOIRE
		_visage(ligne, p, Rect2(16, 11, 76, 76))
		var large_nom := X_POSTE - LARGE_POSTE / 2.0 - 6.0 - 112.0
		_texte(ligne, 112, 42, str(p.get("name", "")), 30, encre, 800, large_nom).name = "PlanRangNom_%d" % k
		var role := str(entrees[k][2]) if parti else "Titulaire" if rang < int(o.titulaires) else "Doublure" if rang < int(o.titulaires) * 2 else "Réserve"
		var age: String = "%d ans · " % int(item.e.age) if int(item.e.age) > 0 else ""
		_texte(ligne, 112, 80, age + ("Espoir" if bool(item.e.espoir) else role), 24, Plan.ROUGE_FRANC if parti else Charte.IVOIRE_2, 600, large_nom)
		if float(item.note) >= 0.0:
			# Liste filtrée par poste : presque tout le monde y est « hors poste » ; une colonne « Poste » (nom du poste
			# naturel, clair quand il diffère) remplace les ronds numérotés du terrain.
			_texte(ligne, X_POSTE, 58, poste_naturel(Familiarite.principal(p), LARGE_POSTE, CORPS_POSTE), CORPS_POSTE, Charte.IVOIRE if Plan.hors_poste(item) else Charte.IVOIRE_3, 800, LARGE_POSTE, HORIZONTAL_ALIGNMENT_CENTER).name = "PlanRangPoste_%d" % k
			Notation.pastille_centree(ligne, X_NIV, 49, Plan.note_item(app.model, item), 58, "PlanRangNote_%d" % k)
		var resume := Notation.resume(app.model, p, true)
		Notation.pastille_centree(ligne, X_POT, 49, resume.potentiel_note, 48, "PlanRangPot_%d" % k)
		var fin: Variant = p.get("contractEnd")
		var texte := "Centre" if bool(item.e.espoir) else "Juin %s" % G.contract_year(fin) if _nombre(fin) else "—"
		_texte(ligne, X_CONTRAT, 59, texte, 28, ORANGE if not bool(item.e.espoir) and _nombre(fin) and int(fin) <= saison else encre, 800, 150)
	lignes.custom_minimum_size = Vector2(0, C.px(maxf(1.0, entrees.size()) * 108.0))
	if entrees.is_empty(): _texte(lignes, 20, 50, "Personne", 30, ORANGE, 800, 300)
	var chercher := Button.new()
	chercher.name = "PlanEffectifChercher"
	chercher.text = "Chercher un joueur à ce poste"
	chercher.focus_mode = Control.FOCUS_ALL
	chercher.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Pilule crème, jamais dorée : « Continuer » porte le seul aplat doré de l'écran.
	for etat: String in ["normal", "hover", "pressed"]:
		chercher.add_theme_stylebox_override(etat, C.box(Charte.IVOIRE if etat == "normal" else Charte.IVOIRE.lerp(Color.WHITE, .4), Color.TRANSPARENT, Charte.RAYON_PILULE, 10))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(4)
	chercher.add_theme_stylebox_override("focus", focus)
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: chercher.add_theme_color_override(etat, Charte.PANNEAU)
	chercher.add_theme_font_override("font", Charte.TITRE_GRAS)
	chercher.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(32)))
	chercher.pressed.connect(func():
		var maillot := int(app.management_ui.market.get("plan_numero", 12))
		ouvrir_recherche(app, maillot, "Depuis le plan d’effectif · %s" % Plan.POSTES[i].nom))
	panneau.add_child(chercher)
	D.place(chercher, Rect2(24, zone.size.y - 96, zone.size.x - 48, 72))

## Ouvre la fenêtre « Nouvelle recherche » sur l'onglet Recherches, le poste préchoisi (`maillot` > 0) et d'où l'on vient.
static func ouvrir_recherche(app: Control, maillot: int, depuis: String) -> void:
	var etat: Dictionary = app.management_ui.market
	etat.recherche_brouillon = {"maillot": maillot, "depuis": depuis} if maillot > 0 else {}
	etat.recherche_fenetre = true
	Onglets.aller(app, Onglets.RECHERCHES, "RechercheFermer")

# ---------------------------------------------------------------- Meilleur XV

## Espoirs par maillot : les 21 ans et moins (effectif et centre) hors des quinze titulaires.
static func espoirs(app: Control, titulaires: Dictionary) -> Dictionary:
	var pris := {}
	for n: int in titulaires: pris[str(titulaires[n].e.p.get("id", ""))] = true
	var presents: Array = []
	for p: Dictionary in app.model.get("squad", []):
		if _nombre(p.get("age")) and int(p.age) <= AGE_ESPOIR_XV and not pris.has(str(p.get("id", ""))):
			presents.append({"p": p, "age": int(p.age), "espoir": false})
	for v: Variant in app.model.get("decisions", {}).get("development", {}).get("academy", []):
		if v is Dictionary and _nombre(v.get("age")) and int(v.age) <= AGE_ESPOIR_XV:
			presents.append({"p": v, "age": int(v.age), "espoir": true})
	var ordres: Array = []
	for i in Plan.POSTES.size():
		var numeros: Array = Plan.POSTES[i].n
		var liste: Array = []
		for e: Dictionary in presents:
			var niveau := Plan.niveau_groupe(e.p, numeros)
			if niveau < Familiarite.DEPANNE: continue
			var note := Plan.note_groupe(e.p, numeros)
			var lettre := Plan.lettre_poste(app.model, e.p, numeros, note, niveau)
			if int(lettre.bas) < 0: continue
			liste.append({"e": e, "note": note, "niveau": niveau, "rang": Notation.rang_lettre(lettre)})
		ordres.append({"liste": liste})
	return placer(ordres)

static func _place_xv(n: int, zone: Rect2) -> Vector2:
	var v: Vector2 = PLACES_XV[n]
	return Vector2(150 + v.x * (LARGEUR - 300), zone.position.y + 90 + v.y * (zone.size.y - 186))

static func construire_xv(page: Control, app: Control) -> void:
	var places := placer(Plan.ordres(Plan.projection(app.model, 0)))
	var jeunes := espoirs(app, places)
	var bas := hauteur(app)
	var zone := Rect2(0, Onglets.HAUT, LARGEUR, bas - Onglets.HAUT)
	var large_actuel := 340.0 if Notation.en_etoiles() else 300.0
	var cartes: Array[Rect2] = [Rect2(28, zone.position.y + 16, large_actuel + 24, 100), Rect2(LARGEUR - 432, bas - 104, 404, 92)]
	for n: int in places:
		var centre := _place_xv(n, zone)
		cartes.append(Rect2(centre.x - 206, centre.y - 84, 398, 190))
	_pelouse(page, zone, "MeilleurXVTerrain", cartes)
	var somme := 0.0
	var position := 0.0
	var nombre := 0
	for n: int in places:
		var montree := Plan.note_item(app.model, places[n])
		if int(montree.bas) >= 0:
			somme += int(montree.bas)
			position += float(montree.get("u", 0.0))
			nombre += 1
	var etoiles := Notation.en_etoiles()
	var actuel := D.rect(page, Rect2(40, zone.position.y + 28, large_actuel, 76), Charte.PANNEAU, 38)
	actuel.name = "MeilleurXVNote"
	_texte(actuel, 34, 49, "PAR NIVEAU", 28, Charte.IVOIRE, 800, 180)
	var moyenne := roundi(somme / nombre) if nombre > 0 else -1
	var x_actuel := large_actuel - MARGE_ETOILES - Notation.demi_encre({"u": 0.0}, 56).x if etoiles else 250.0
	Notation.pastille_centree(actuel, x_actuel, 38, {"bas": moyenne, "haut": moyenne, "u": position / maxf(1.0, nombre), "conf": "pleine", "marge": 0.05}, 56, "MeilleurXVLettre")
	var legende := D.rect(page, Rect2(LARGEUR - 420, bas - 92, 380, 68), Charte.PANNEAU, 34)
	_texte(legende, 190, 45, "▲  Meilleur espoir", 28, VERT, 800, 360, HORIZONTAL_ALIGNMENT_CENTER)
	for n: int in PLACES_XV:
		var c := _place_xv(n, zone)
		if not places.has(n): continue
		var item: Dictionary = places[n]
		var p: Dictionary = item.e.p
		var id := str(p.get("id", ""))
		var bx := c.x - 180
		var carte := _zone(page, Rect2(bx, c.y - 62, 360, 108), "XVPoste_%d" % n, "%d, %s" % [n, p.get("name", "")], Plan.ouvrir_nom.bind(app, id, false), 18, false, Charte.PANNEAU)
		carte.set_meta("joueur", id)
		_visage(carte, p, Rect2(10, 10, 88, 88))
		_texte(carte, 108, 44, Plan.nom_court(p), 30, Charte.IVOIRE, 800, 218 if etoiles else 176)
		_texte(carte, 108, 84, "%d ans" % int(p.get("age", 0)), 24, Charte.IVOIRE_2, 700, 100)
		# En étoiles, la rangée passe sur la ligne de l'âge, avec une marge à droite ; le signal « hors poste » fait
		# pendant au numéro, au coin haut droit de la carte, dans les deux réglages.
		var montree := Plan.note_item(app.model, item)
		var x_note := 360.0 - MARGE_ETOILES - Notation.demi_encre(montree, 62).x if etoiles else 318.0
		Notation.pastille_centree(carte, x_note, 76.0 if etoiles else 54.0, montree, 62, "XVNote_%d" % n)
		if Plan.hors_poste(item): rond_hors_poste(carte, Vector2(352, 6), item)
		var rond := D.rect(page, Rect2(bx - 14, c.y - 76, 46, 46), Charte.IVOIRE, 23)
		rond.name = "XVNumero_%d" % n
		_texte(rond, 23, 32, str(n), 27, Charte.PANNEAU, 800, 44, HORIZONTAL_ALIGNMENT_CENTER)
		# En étoiles, la pilule de l'espoir prend toute la largeur de la carte.
		var sous := Rect2(bx, c.y + 50, 360, 48) if etoiles else Rect2(bx + 24, c.y + 50, 312, 48)
		if jeunes.has(n):
			var j: Dictionary = jeunes[n]
			var pj: Dictionary = j.e.p
			var idj := str(pj.get("id", ""))
			var pilule := _zone(page, sous, "XVEspoir_%d" % n, "Espoir %s" % pj.get("name", ""), Plan.ouvrir_nom.bind(app, idj, bool(j.e.espoir)), 24, false, Color("0b1517", .92))
			pilule.set_meta("joueur", idj)
			_texte(pilule, 16, 32, "▲ " + Plan.nom_court(pj), 24, VERT, 800, 144 if etoiles else 160)
			_texte(pilule, 168 if etoiles else 184, 32, "%d ans" % int(pj.get("age", 0)), 24, Charte.IVOIRE_2, 700, 64 if etoiles else 76)
			var espoir := Plan.note_item(app.model, j)
			var x_espoir := sous.size.x - MARGE_ETOILES - Notation.demi_encre(espoir, 40).x if etoiles else 284.0
			Notation.pastille_centree(pilule, x_espoir, 24, espoir, 40, "XVNoteEspoir_%d" % n)
		else:
			var vide := D.rect(page, sous, Color("0b1517", .92), 24)
			vide.name = "XVSansEspoir_%d" % n
			_texte(vide, sous.size.x / 2.0, 32, "Aucun espoir", 24, Charte.IVOIRE_3, 700, 280, HORIZONTAL_ALIGNMENT_CENTER)
