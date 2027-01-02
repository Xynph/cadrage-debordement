extends RefCounted
## Composition, « la feuille, comme FM » (maquette A choisie par Léo, 07/12/2026) : à droite du terrain, UNE liste —
## Titulaires, Remplaçants, Hors groupe — avec le niveau lisible de haut en bas (une lettre, jamais deux), la condition,
## la forme (moyenne des dernières notes de match), le moral, les autres postes et l'état. Face à l'adversaire,
## doublures (avec les candidats du poste) et première ligne sont des onglets du même panneau.
## Chaque ligne se glisse et reçoit un glisser (comme les maillots) ; clic = choisir la place (XV, banc) ou mettre le
## joueur à la place choisie (hors groupe) ; clic sur le nom = fiche ; (i) = mini-fiche.
## La feuille de la sélection (tactics_nation.gd) n'a ni moral ni notes de match : ces deux colonnes n'y sont pas.
## Exemple : `Liste.build(app, page, 1301.0, {"choisir":..., "candidats":..., "clavier":..., "avis":{}, "bleus":{}, "premiere":..., "adversaire":""})`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Poste = preload("res://ui/immersive08/tactics_poste.gd")
const Sante = preload("res://ui/pastilles_sante.gd")
const Candidats = preload("res://ui/immersive08/tactics_candidats.gd")
const Impact = preload("res://ui/immersive08/tactics_impact.gd")
const Vertical = preload("res://ui/immersive08/tactics_vertical.gd")
const SousPages = preload("res://ui/immersive08/tactics_sous_pages.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Etoiles = preload("res://ui/immersive08/liste_etoiles.gd")
const Notation = preload("res://ui/notation_staff.gd")
const NotesMatch = preload("res://ui/notes_match.gd")
const ColonnesVue = preload("res://ui/immersive08/colonnes_vue.gd")
const Visuels = preload("res://ui/contextual/training_visuels.gd")
const TableOrder = preload("res://ui/player_table_order.gd")
const FocusLater := preload("res://ui/focus_later.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")

const GAUCHE := 794.0
const HAUT := 192.0
const LARGEUR := 1454.0
const FILTRES := [["tous", "Tous", []], ["avants", "Avants", [1, 2, 3, 4, 5, 6, 7, 8]], ["arrieres", "Arrières", [9, 10, 11, 12, 13, 14, 15]]]
## Colonnes triables : [clé, titre, titre court].
const TRIS := [["slot", "N°", "N°"], ["pos", "Poste", "Pte"], ["name", "Joueur", "Joueur"], ["note", "Niveau", "Niveau"],
	["condition", "Condition", "Condition"], ["forme", "Forme", "Forme"], ["moral", "Moral", "Moral"], ["potentiel", "Potentiel", "Pot."],
	["age", "Âge", "Âge"], ["fatigue", "Fatigue", "Fat."], ["minutes", "Minutes", "Min."], ["moyenne", "Moyenne", "Moy."],
	["contrat", "Contrat", "Fin"], ["salaire", "Salaire", "Salaire"], ["taille", "Taille", "Taille"], ["poids", "Poids", "Poids"]]
## Colonnes qu'on peut composer (colonnes_vue.gd) : clé → [nom de la tuile, largeur, largeur minimale]. La poignée et
## le numéro de la feuille restent au bord gauche ; « name » (portrait et nom) est toujours là.
const CATALOGUE := {
	"pos": ["Poste", 54.0, 50.0], "autres": ["Autres postes", 120.0, 90.0], "name": ["Nom", 270.0, 224.0], "info": ["Info", 62.0, 56.0],
	"note": ["Niveau", 96.0, 70.0], "potentiel": ["Potentiel", 72.0, 56.0], "condition": ["Condition", 200.0, 150.0],
	"forme": ["Forme", 80.0, 68.0], "moral": ["Moral", 148.0, 56.0], "moyenne": ["Moyenne", 70.0, 60.0], "fatigue": ["Fatigue", 70.0, 56.0],
	"minutes": ["Minutes", 70.0, 60.0], "age": ["Âge", 54.0, 46.0], "contrat": ["Fin de contrat", 76.0, 66.0],
	"salaire": ["Salaire", 148.0, 140.0], "taille": ["Taille", 82.0, 74.0], "poids": ["Poids", 76.0, 70.0], "etat": ["État", 232.0, 150.0],
}
## La feuille de la sélection : ni moral, ni notes de match, ni contrat de club.
const CATALOGUE_NATION := ["pos", "autres", "name", "info", "note", "condition", "age", "taille", "poids", "etat"]
const ECART_COLONNES := 8.0
## Petite fenêtre : les corps au plancher de 12 px élargissent les colonnes, l'écart cède la place.
static func ecart_colonnes() -> float: return 6.0 if C.dense() else ECART_COLONNES
## Bande des colonnes composées, après le numéro de la feuille.
const BANDE := Vector2(88.0, LARGEUR - 24.0)

## Vue du panneau : "feuille", "face" (club seulement), "doublures", "premiere".
static func vue(app: Control) -> String:
	var v := str(Selection.state(app).get("vue", "feuille"))
	if v not in ["feuille", "face", "doublures", "premiere"] or (v == "face" and Selection.nation(app)): return "feuille"
	return v

static func build(app: Control, page: Control, bas: float, ctx: Dictionary) -> void:
	var courante := vue(app)
	var bloc := D.rect(page, Rect2(GAUCHE, HAUT, LARGEUR, bas - HAUT), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	bloc.name = "TacticsFeuille"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	_onglets(app, bloc, courante, ctx)
	D.line(bloc, Vector2(8, 54), Vector2(LARGEUR - 8, 54), Charte.FILET)
	match courante:
		"face":
			Impact.colore = true
			Impact.build(app, page, Rect2(GAUCHE, HAUT + 56, LARGEUR, bas - HAUT - 56), str(ctx.adversaire), ctx.candidats)
			Impact.colore = false
		"doublures":
			Vertical.doublures(app, page, Rect2(GAUCHE, HAUT + 56, LARGEUR, 124), ctx.candidats)
			var titre := func(b: Control): _titre_candidats(app, b)
			Candidats.build(app, page, Rect2(GAUCHE, HAUT + 184, LARGEUR, bas - HAUT - 184), ctx.premiere, ctx.candidats, 0.0, 560.0, titre)
		"premiere": _premiere(app, bloc, ctx)
		_: _feuille(app, bloc, bas - HAUT, ctx)

## Titre des candidats : « CANDIDATS · N° 10 · OUVREUR » (le numéro de la place choisie).
static func _titre_candidats(app: Control, bloc: Control) -> void:
	var slot: int = clampi(int(app.selected_slot), 0, 22)
	var libelle := str(Selection.slot(app.model, slot).get("label", ""))
	var texte := "CANDIDATS · N° %d" % (slot + 1) + ("" if libelle.is_empty() else " · " + libelle.to_upper())
	var t := Kit.titre(bloc, 24, 34, texte, 24, 700)
	t.name = "TacticsCandidatesTitle"

# --- Onglets, filtres, recherche -------------------------------------------------------------------------------------

static func _onglets(app: Control, bloc: Control, courante: String, ctx: Dictionary) -> void:
	var entrees: Array = [["feuille", "Feuille", []]]
	if not Selection.nation(app):
		var adversaire := str(ctx.adversaire)
		var nom := "Adversaire" if C.dense() or adversaire.is_empty() else "Face à " + adversaire
		if Kit.largeur(nom, 18) > 300: nom = "Face à " + adversaire.get_slice(" ", 0)
		entrees.append(["face", nom, _ecarts(app)])
	var doubles := Vertical.postes_doubles(app)
	entrees.append(["doublures", "Doublures", [["%d/15" % doubles, Charte.CONDITION if doubles >= 15 else Charte.INTENSIF]]])
	var premiere: Dictionary = ctx.premiere
	var formes := mini(int(premiere.formes), int(premiere.cible))
	entrees.append(["premiere", "1re ligne", [["%d/%d" % [formes, int(premiere.cible)], Charte.CONDITION if formes >= int(premiere.cible) else Charte.PERTE]]])
	var x := 10.0
	for entree: Array in entrees:
		var cle: String = entree[0]
		var actif := cle == courante
		var texte := str(entree[1]).to_upper()
		var l := Kit.largeur(texte, 18) + 34
		for suite: Array in entree[2]: l += Kit.largeur(str(suite[0]), 18) + 8
		var bouton := Button.new()
		bouton.name = "TacticsVue_" + cle
		Vertical.styler_pilule(bouton, actif)
		bouton.accessibility_name = str(entree[1]) + "".join((entree[2] as Array).map(func(s: Array): return " " + str(s[0])))
		bloc.add_child(bouton)
		D.place(bouton, Rect2(x, 9, l, 38))
		var libelle := D.text(bouton, 17, 26, texte, 18, Charte.ENCRE if actif else Charte.IVOIRE, 700, Kit.largeur(texte, 18) + 4, HORIZONTAL_ALIGNMENT_LEFT, true)
		libelle.add_theme_font_override("font", Kit.texte_gras())
		var sx := 17 + Kit.largeur(texte, 18) + 8
		for suite: Array in entree[2]:
			var teinte: Color = suite[1]
			var s := D.text(bouton, sx, 26, str(suite[0]), 18, teinte.darkened(.45) if actif else teinte, 700, Kit.largeur(str(suite[0]), 18) + 4, HORIZONTAL_ALIGNMENT_LEFT, true)
			s.add_theme_font_override("font", Kit.texte_gras())
			sx += Kit.largeur(str(suite[0]), 18) + 8
		bouton.pressed.connect(func():
			var etat := Selection.state(app)
			etat.vue = cle
			etat.message = ""
			etat.focus = "TacticsVue_" + cle
			app._render()
			var cible: Control = app.root_content.find_child("TacticsVue_" + cle, true, false)
			if cible != null: FocusLater.grab(cible))
		x += l + 8
	if courante == "feuille": _bouton_colonnes(app, bloc, x)

## Écarts face à l'adversaire (mêmes duels que le détail) : [["▲2", vert], ["▼3", rouge]] ; vide sans rapport.
static func _ecarts(app: Control) -> Array:
	var preparation: Dictionary = Impact.rapport(app)
	if preparation.is_empty(): return []
	var ref := Notation.reference_effectif(app.model)
	var mieux := 0
	var moins := 0
	for domaine: Variant in preparation.get("domains", []):
		if not domaine is Dictionary: continue
		if not Impact.DUELS.any(func(d: Array): return d[0] == str(domaine.get("key", ""))): continue
		var nous: Variant = domaine.get("own")
		var eux: Variant = domaine.get("opponent")
		if not ((nous is int or nous is float) and (eux is int or eux is float)): continue
		var ecart := Notation.indice(float(nous), ref) - Notation.indice(float(eux), ref)
		if ecart > 0: mieux += 1
		elif ecart < 0: moins += 1
	var resultat: Array = []
	if mieux > 0: resultat.append(["▲%d" % mieux, Charte.GAIN])
	if moins > 0: resultat.append(["▼%d" % moins, Charte.PERTE])
	return resultat

static func _recherche(app: Control, bloc: Control, remplir: Callable) -> void:
	var etat := Selection.state(app)
	var champ := LineEdit.new()
	champ.name = "TacticsListeRecherche"
	champ.placeholder_text = "Nom…"
	champ.text = str(etat.get("recherche", ""))
	champ.add_theme_font_override("font", Charte.TEXTE)
	champ.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(18)))
	champ.add_theme_color_override("font_color", Charte.IVOIRE)
	champ.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_2)
	champ.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 8))
	var focus := C.box(Charte.PANNEAU_3, Charte.IVOIRE, Charte.RAYON_PILULE, 8)
	focus.set_border_width_all(2)
	champ.add_theme_stylebox_override("focus", focus)
	champ.accessibility_name = "Rechercher un joueur de la feuille ou de l’effectif"
	champ.text_changed.connect(func(texte: String):
		etat.recherche = texte
		remplir.call())
	bloc.add_child(champ)
	D.place(champ, Rect2(LARGEUR - 10 - 170, 10, 170, 36))
	if C.dense(): return
	var x := LARGEUR - 10 - 170 - 10
	for i in range(FILTRES.size() - 1, -1, -1):
		var cle: String = FILTRES[i][0]
		var texte := str(FILTRES[i][1]).to_upper()
		var l := Kit.largeur(texte, 17) + 32
		x -= l
		var actif := str(etat.get("filtre", "tous")) == cle
		var bouton := Button.new()
		bouton.name = "TacticsFiltre_" + cle
		Vertical.styler_pilule(bouton, actif)
		bouton.accessibility_name = str(FILTRES[i][1])
		bloc.add_child(bouton)
		D.place(bouton, Rect2(x, 10, l, 36))
		var libelle := D.text(bouton, l / 2.0, 25, texte, 17, Charte.ENCRE if actif else Charte.IVOIRE_2, 700, l - 4, HORIZONTAL_ALIGNMENT_CENTER, true)
		libelle.add_theme_font_override("font", Kit.texte_gras())
		bouton.pressed.connect(func():
			etat.filtre = cle
			app._render())
		x -= 6

# --- La liste --------------------------------------------------------------------------------------------------------

## Colonnes [x, largeur] dans la liste ; écran compact : moral en visage seul, pas d'autres postes (maquette A à 1280).
## Vue d'origine : les autres postes juste après le poste (Léo, 10/12/2026), aux deux tailles.
static func colonnes(nation: bool) -> Dictionary:
	if nation:
		if C.dense():
			return {"grip":[4, 18], "slot":[24, 52], "pos":[84, 54], "autres":[142, 170], "face":[322, 36], "name":[368, 270], "info":[642, 74],
				"note":[720, 96], "condition":[828, 292], "etat":[1144, 286]}
		return {"grip":[4, 18], "slot":[26, 50], "pos":[88, 54], "autres":[152, 170], "face":[332, 32], "name":[374, 260], "info":[640, 58],
			"note":[704, 96], "condition":[820, 244], "etat":[1090, 342]}
	if C.dense():
		return {"grip":[4, 18], "slot":[24, 52], "pos":[84, 54], "autres":[142, 104], "face":[252, 36], "name":[298, 248], "info":[546, 74],
			"note":[620, 96], "condition":[728, 196], "forme":[936, 86], "moral":[1030, 84], "etat":[1124, 306]}
	return {"grip":[4, 18], "slot":[26, 50], "pos":[88, 54], "autres":[152, 118], "face":[280, 32], "name":[322, 228], "info":[552, 58],
		"note":[612, 96], "condition":[722, 196], "forme":[930, 80], "moral":[1022, 160], "etat":[1200, 232]}

# --- Vue composée (colonnes_vue.gd) ----------------------------------------------------------------------------------

static func _cle_vue(app: Control) -> String:
	return "tactique_nation" if Selection.nation(app) else "tactique"

static func _connues(app: Control) -> Array:
	return CATALOGUE_NATION if Selection.nation(app) else CATALOGUE.keys()

static func _tailles(app: Control) -> Dictionary:
	var tailles := {}
	var k := 1.12 if C.dense() else 1.0
	for cle: String in CATALOGUE: tailles[cle] = [CATALOGUE[cle][1] * k, CATALOGUE[cle][2] * (1.04 if C.dense() and cle != "info" else k)]
	# Une valeur n'est jamais coupée : aux petites fenêtres le plancher de police élargit le texte, la colonne suit
	# (« 200 cm » devenait « 200 c » à 1280, 10/12/2026).
	var corps := maxi(C.plancher, C.px((23 if C.dense() else 18) - 1))
	var besoins := {"salaire": ["000 €"], "taille": ["200 cm"], "poids": ["150 kg"]}
	for joueur: Dictionary in app.model.get("squad", []):
		var montant: Variant = joueur.get("salary")
		if montant is float or montant is int: besoins.salaire.append(G.salary_amount(montant) + " " + G.salary_period(true))
	for cle: String in besoins:
		var large := 0.0
		for texte: String in besoins[cle]: large = maxf(large, C.BODY.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x)
		large = ceilf(large / C.density) + 4.0
		tailles[cle] = [maxf(tailles[cle][0], large), maxf(tailles[cle][1], large)]
	# Jamais plus étroite que son en-tête : deux titres voisins ne se collent pas (« MORALÂGE »).
	for colonne: Array in TRIS:
		if not tailles.has(colonne[0]): continue
		var titre := Kit.largeur(str(colonne[2] if C.dense() else colonne[1]).to_upper(), 15) + 8.0
		tailles[colonne[0]] = [maxf(tailles[colonne[0]][0], titre), maxf(tailles[colonne[0]][1], titre)]
	return tailles

## Vue composée, sinon les colonnes d'origine de gauche à droite (point de départ d'un premier changement).
static func _ordre_vue(app: Control) -> Array:
	var vue := ColonnesVue.lire(app, _cle_vue(app), _connues(app), "name")
	if not vue.is_empty(): return vue
	var origine := colonnes(Selection.nation(app))
	vue = origine.keys().filter(func(c: String): return CATALOGUE.has(c))
	vue.sort_custom(func(a: String, b: String): return origine[a][0] < origine[b][0])
	return vue

## Places des colonnes à l'écran : la vue d'origine réglée à la main, ou la vue composée posée de gauche à droite.
static func places(app: Control) -> Dictionary:
	var vue := ColonnesVue.lire(app, _cle_vue(app), _connues(app), "name")
	var origine := colonnes(Selection.nation(app))
	if vue.is_empty(): return origine
	var tailles := _tailles(app)
	var ordre := vue.duplicate()
	vue = ColonnesVue.qui_tiennent(ordre, tailles, BANDE.y - BANDE.x, ecart_colonnes(), "name")
	var bande := _bande(vue)
	if bande != BANDE: vue = ColonnesVue.qui_tiennent(vue, tailles, bande.y - bande.x, ecart_colonnes(), "name")
	var posees := ColonnesVue.disposer(vue, tailles, bande.x, bande.y, ecart_colonnes(), 40.0)
	var resultat := {"grip": origine.grip, "slot": origine.slot}
	for cle: String in vue: resultat[cle] = posees[cle]
	var cote: float = origine.face[1]
	resultat.face = [resultat.name[0], cote]
	resultat.name = [resultat.name[0] + cote + 10.0, resultat.name[1] - cote - 10.0]
	return resultat

static func _deplacer_colonne(app: Control, source: String, cible: String) -> void:
	ColonnesVue.enregistrer(app, _cle_vue(app), ColonnesVue.deplacer(_ordre_vue(app), source, cible))
	app._render()

static func _basculer_colonne(app: Control, cle: String) -> void:
	var ordre := _ordre_vue(app)
	if cle in ordre:
		ordre.erase(cle)
		var lecture: Variant = app.management_ui.get("bench_reading")
		if lecture is Dictionary and lecture.get("key") == cle:
			lecture.key = "slot"
			lecture.descending = false
	# Les autres postes arrivent juste à côté du poste, le reste avant l'état, qui ferme la ligne.
	elif cle == "autres" and "pos" in ordre: ordre.insert(ordre.find("pos") + 1, cle)
	else: ordre.insert(ordre.find("etat") if "etat" in ordre else ordre.size(), cle)
	ColonnesVue.enregistrer(app, _cle_vue(app), ordre)
	_rouvrir_colonnes(app, "ColonnesTuile_" + cle)

static func _colonnes_d_origine(app: Control) -> void:
	ColonnesVue.oublier(app, _cle_vue(app))
	_rouvrir_colonnes(app, "ColonnesDefaut")

## L'écran est reconstruit avec la nouvelle vue, la fenêtre reste ouverte sur la tuile cliquée.
static func _rouvrir_colonnes(app: Control, focus: String) -> void:
	app._render()
	var entete: Node = app.root_content.find_child("TacticsListeEntete", true, false)
	if entete == null: return
	var page: Control = entete.get_parent().get_parent()
	fenetre_colonnes(app, page)
	var cible := page.find_child(focus, true, false) as Control
	if cible != null and cible.is_inside_tree(): cible.grab_focus()

## Sans la colonne « État », « Candidats → » et « ✕ » gardent leur place au bout de la ligne, hors des colonnes.
static func _bande(cles: Array) -> Vector2:
	if "etat" in cles: return BANDE
	return Vector2(BANDE.x, BANDE.y - Kit.largeur("Candidats →", 20 if C.dense() else 16) - Kit.largeur("✕", 20) - 40.0)

static func fenetre_colonnes(app: Control, page: Control) -> void:
	var ordre := _ordre_vue(app)
	var tailles := _tailles(app)
	var entrees: Array = []
	for cle: String in _connues(app):
		var coche: bool = cle in ordre
		var avec := _bande(ordre + [cle])
		var plein: bool = not coche and ColonnesVue.largeur_mini(ordre + [cle], tailles, ecart_colonnes()) > avec.y - avec.x
		entrees.append({"cle": cle, "titre": CATALOGUE[cle][0], "coche": coche, "bloque": cle == "name" or plein})
	var bande := _bande(ordre)
	ColonnesVue.ouvrir(page, entrees, ColonnesVue.largeur_mini(ordre, tailles, ecart_colonnes()) / (bande.y - bande.x),
		func(cle: String): _basculer_colonne(app, cle), func(): _colonnes_d_origine(app))

## Bouton « Colonnes » après les onglets de la feuille ; étroit (icône seule) si les filtres arrivent jusque-là.
static func _bouton_colonnes(app: Control, bloc: Control, x: float) -> void:
	var limite := LARGEUR - 190.0
	if not C.dense():
		for f: Array in FILTRES: limite -= Kit.largeur(str(f[1]).to_upper(), 17) + 38.0
	var large := Kit.largeur("▥ Colonnes", 18) + 30.0
	var etroit := x + large > limite
	var bouton := ColonnesVue.bouton(bloc, Rect2(x, 10, 44.0 if etroit else large, 36), "TacticsColumnsOpen", func(): fenetre_colonnes(app, bloc.get_parent()))
	if etroit: bouton.text = "▥"

static func _hauteur_ligne() -> float:
	return 44.0 if C.dense() else 35.0

static func _hauteur_groupe() -> float:
	return 40.0 if C.dense() else 34.0

static func _feuille(app: Control, bloc: Control, hauteur: float, ctx: Dictionary) -> void:
	var etat := Selection.state(app)
	var cols := places(app)
	var entete := Control.new()
	entete.name = "TacticsListeEntete"
	entete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(entete)
	D.place(entete, Rect2(4, 58, LARGEUR - 8, 28))
	_entete(app, entete, cols)
	var contenu_ctx := ctx.duplicate()
	contenu_ctx.cols = cols
	contenu_ctx.scores = _relations(app)
	var pris: Variant = etat.get("pris")
	contenu_ctx.pris = pris if pris is Dictionary else {}

	var haut := 88.0
	var dessous := 8.0
	# Écran trop court pour voir l'en-tête « Hors groupe » : barre épinglée en bas (maquette A à 1280).
	var avant_hors := 2 * _hauteur_groupe() + 23 * _hauteur_ligne()
	var pied := avant_hors + _hauteur_groupe() > hauteur - haut - dessous
	var vue_h := hauteur - haut - dessous - (46.0 if pied else 0.0)
	var defilement := ScrollContainer.new()
	defilement.name = "TacticsOutsideScroll"
	defilement.follow_focus = true
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.mouse_filter = Control.MOUSE_FILTER_PASS
	bloc.add_child(defilement)
	D.place(defilement, Rect2(4, haut, LARGEUR - 8, vue_h))
	var liste := Control.new()
	liste.name = "TacticsListe"
	liste.mouse_filter = Control.MOUSE_FILTER_PASS
	defilement.add_child(liste)
	var remplir := func(): _remplir(app, liste, contenu_ctx)
	remplir.call()
	_recherche(app, bloc, remplir)
	var auto := DefilementGlisser.new()
	auto.zone = defilement
	bloc.add_child(auto)
	if pied: _pied(app, bloc, Rect2(4, hauteur - 50, LARGEUR - 8, 44), defilement, liste)
	_message(app, bloc, hauteur - (96.0 if pied else 48.0))
	# Place choisie : sa ligne reste visible après un clic (terrain, banc, liste).
	var defile := int(etat.get("scroll_hors", 0))
	if bool(etat.get("defiler", false)):
		etat.erase("defiler")
		var slot: int = clampi(int(app.selected_slot), 0, 22)
		var ligne: Control = liste.find_child(("TacticsRow%02d" if slot < 15 else "LineupSlot%02d") % (slot + 1), true, false)
		if ligne != null:
			var y := float(ligne.get_meta("y", 0.0))
			if y < defile / C.density: defile = int(maxf(0.0, y - _hauteur_groupe()) * C.density)
			elif y + _hauteur_ligne() > defile / C.density + vue_h: defile = int((y + _hauteur_ligne() - vue_h) * C.density)
			etat.scroll_hors = defile
	defilement.set_deferred("scroll_vertical", defile)
	defilement.get_v_scroll_bar().value_changed.connect(func(valeur: float): etat.scroll_hors = int(valeur))

## Retour d'une action au clavier ou d'un choix refusé, au bas de la liste (caché tant qu'il n'y a rien à dire).
static func _message(app: Control, bloc: Control, y: float) -> void:
	var texte := str(Selection.state(app).get("message", ""))
	var label := Kit.texte(bloc, 24, y + 26, texte, Charte.IVOIRE, LARGEUR - 48)
	label.name = "TacticsCandidateMessage"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PETIT, 6))
	label.z_index = 2
	label.visible = not texte.is_empty()

static func _entete(app: Control, entete: Control, cols: Dictionary) -> void:
	var lecture: Dictionary = app.management_ui.get("bench_reading", {"key":"slot", "descending":false})
	app.management_ui.bench_reading = lecture
	D.rect(entete, Rect2(0, 0, LARGEUR - 8, 28), Charte.BANDEAU_ENTETE, Charte.RAYON_PETIT).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for colonne: Array in TRIS:
		var cle: String = colonne[0]
		if not cols.has(cle): continue
		var place: Array = cols[cle]
		var titre := str(colonne[2] if C.dense() else colonne[1])
		var actif: bool = lecture.key == cle
		# Ordre de la feuille (n° croissant) : aucun repère, comme la maquette.
		var fleche: String = (" ▼" if lecture.descending else " ▲") if actif and not (cle == "slot" and not lecture.descending) else ""
		var texte := titre.to_upper() + fleche
		var centre := cle in ["note", "slot"]
		var l := maxf(float(place[1]), Kit.largeur(texte, 15) + 8)
		var x := float(place[0]) + (float(place[1]) - l) / 2.0 if centre else float(place[0])
		var tri := ColonnesVue.Entete.new()
		tri.brancher(_cle_vue(app), cle if CATALOGUE.has(cle) else "", str(CATALOGUE[cle][0]) if CATALOGUE.has(cle) else "",
			func(source: String, cible: String): _deplacer_colonne(app, source, cible), func(): fenetre_colonnes(app, entete.get_parent().get_parent()))
		tri.name = "BenchSort_" + cle
		tri.text = texte
		tri.alignment = HORIZONTAL_ALIGNMENT_CENTER if centre else HORIZONTAL_ALIGNMENT_LEFT
		tri.clip_text = true
		tri.add_theme_font_override("font", Kit.texte_gras())
		tri.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(15)))
		for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			tri.add_theme_color_override(etat, Charte.IVOIRE if actif or cle == "note" else Charte.IVOIRE_3)
		var plat := C.box(Color.TRANSPARENT, Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
		plat.content_margin_left = 0
		plat.content_margin_right = 0
		for etat in ["normal", "pressed", "hover_pressed"]: tri.add_theme_stylebox_override(etat, plat)
		var survol := plat.duplicate() as StyleBoxFlat
		survol.bg_color = Charte.PANNEAU_3
		tri.add_theme_stylebox_override("hover", survol)
		var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 0)
		focus.set_border_width_all(2)
		tri.add_theme_stylebox_override("focus", focus)
		tri.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tri.tooltip_text = "Trier par " + str(colonne[1]).to_lower()
		tri.pressed.connect(func():
			lecture.descending = not lecture.descending if lecture.key == cle else cle in ["note", "condition", "forme", "moral", "potentiel", "fatigue", "minutes", "moyenne", "salaire", "taille", "poids"]
			lecture.key = cle
			app._render()
			var cible: Control = app.root_content.find_child("BenchSort_" + cle, true, false)
			if cible != null: FocusLater.grab(cible))
		entete.add_child(tri)
		D.place(tri, Rect2(x, 0, l, 28))
		# Colonne du niveau : toujours soulignée, c'est celle qu'on lit de haut en bas.
		if cle == "note": D.rect(entete, Rect2(x + 14, 26, l - 28, 2), Charte.IVOIRE, 0)
	if cols.has("autres"): Kit.etiquette(entete, cols.autres[0], 20, "Autres postes" if Kit.largeur("AUTRES POSTES", 15) <= float(cols.autres[1]) else "Autres", cols.autres[1], false, Charte.IVOIRE_3)
	if cols.has("etat"): Kit.etiquette(entete, cols.etat[0], 20, "État", 120, false, Charte.IVOIRE_3)
	if cols.has("info"):
		var info := Kit.etiquette(entete, cols.info[0], 20, "Info", cols.info[1], false, Charte.IVOIRE_3)
		info.name = "TacticsColonneInfo"
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for cle: String in ["autres", "etat", "info"]:
		if not cols.has(cle): continue
		ColonnesVue.poignee(entete, Rect2(cols[cle][0], 0, cols[cle][1], 28), "ColonnePoignee_" + cle, _cle_vue(app), cle, CATALOGUE[cle][0],
			func(source: String, cible: String): _deplacer_colonne(app, source, cible), func(): fenetre_colonnes(app, entete.get_parent().get_parent()))

## Moral et attitude des joueurs (vestiaire du moteur) : id → entrée de clubLife.relationships.players.
static func _relations(app: Control) -> Dictionary:
	var resultat := {}
	if Selection.nation(app): return resultat
	var vie: Variant = app.model.get("clubLife", {})
	var relations: Variant = vie.get("relationships", {}) if vie is Dictionary else {}
	if not relations is Dictionary: return resultat
	for p: Variant in relations.get("players", []):
		if p is Dictionary: resultat[str(p.get("id", ""))] = p
	return resultat

## Forme : moyenne des dernières notes de match (5 au plus), ou null.
static func forme(app: Control, id: String) -> Variant:
	return NotesMatch.forme_moyenne(app.model, id)

static func _valeur(app: Control, entree: Dictionary, cle: String, ctx: Dictionary) -> Variant:
	var person: Dictionary = entree.person
	if cle == "slot": return entree.slot
	if person.is_empty(): return null
	var id := str(person.get("id", ""))
	match cle:
		"pos":
			var p: Variant = person.get("primaryPosition")
			return int(p) if p is int or p is float else null
		"note":
			var rang := Notation.rang_lettre(_lettre(app, person, entree.slot))
			return rang if rang >= 0.0 else null
		"condition":
			var v: Variant = person.get("condition")
			return float(v) if v is int or v is float else null
		"forme": return forme(app, id)
		"moral": return Vertical.palier_moral(ctx.scores.get(id))
		"potentiel":
			var potentiel := int(Notation.resume(app.model, person, true).potentiel)
			return potentiel if potentiel >= 0 else null
		"age", "fatigue", "minutes", "contrat", "salaire", "moyenne", "taille", "poids": return _donnee(app, person, cle)
	return str(person.get("name", ""))

## Valeur chiffrée d'une colonne ajoutée (déjà connue ailleurs dans le jeu), ou null.
static func _donnee(app: Control, person: Dictionary, cle: String) -> Variant:
	var v: Variant = null
	match cle:
		"moyenne": v = NotesMatch.joueur(app.model, str(person.get("id", ""))).get("moyenne")
		"taille", "poids":
			var faits: Variant = person.get("playerFacts")
			if faits is Dictionary: v = faits.get("heightCm" if cle == "taille" else "weightKg")
		_: v = person.get({"age": "age", "fatigue": "physicalLoad", "minutes": "minutes", "contrat": "contractEnd", "salaire": "salary"}[cle])
	return v if v is int or v is float else null

## Cellule d'une colonne ajoutée : texte simple, aligné à gauche sous son en-tête.
static func _cellule_ajoutee(app: Control, contenu: Control, cle: String, place: Array, person: Dictionary, base: float, taille: int, h: float) -> void:
	if cle == "potentiel":
		var rang := int(Notation.resume(app.model, person, true).potentiel)
		Notation.pastille(contenu, float(place[0]) + 4, h / 2.0, rang, h - 12.0, "TacticsRowPotential")
		return
	var v: Variant = _donnee(app, person, cle)
	var texte := "—"
	if v != null:
		match cle:
			"moyenne": texte = NotesMatch.texte_note(v)
			"contrat": texte = G.contract_year(v)
			"salaire": texte = G.salary_amount(v) + " " + G.salary_period(true)
			"taille": texte = "%d cm" % int(v)
			"poids": texte = "%d kg" % int(v)
			_: texte = str(roundi(float(v)))
	D.text(contenu, place[0], base, texte, taille - 1, Charte.IVOIRE_2, 600, place[1], HORIZONTAL_ALIGNMENT_LEFT, true).name = "TacticsRow_" + cle

## Lettre d'une ligne : au poste de la place pour le XV (la même que sur le maillot), au poste principal sinon.
## Choix surprenant du staff : le titulaire de la place porte une lettre moins bonne qu'un joueur disponible à ce
## poste. Le moteur dit ce qui a fait pencher le staff face à lui (selection.slots[].raisons) et le met en mots
## (raisonsMots : phrase avec le nom du rival, phrase courte, chiffres au survol) ; [] sinon.
static func raison_staff(app: Control, person: Dictionary, slot: int) -> Array:
	if slot < 0 or person.is_empty() or Selection.nation(app): return []
	var place := Selection.slot(app.model, slot)
	var raisons: Dictionary = place.get("raisons", {})
	if raisons.is_empty(): return []
	var meilleur := Notation.rang_lettre(_lettre(app, person, slot))
	if meilleur < 0.0: return []
	var mots: Dictionary = place.get("raisonsMots", {})
	var mot: Array = []
	var ids: Array = place.get("eligibleIds", [])
	for id: String in raisons:
		if not id in ids: continue
		var autre := Selection.player(app.model, id)
		# Le moteur ne publie que des rivaux au poste ; il faut encore qu'ils montrent une meilleure lettre.
		if autre.is_empty(): continue
		var rang := Notation.rang_lettre(Selection.lettre_principale(app.model, autre))
		if rang > meilleur:
			meilleur = rang
			var cause := str(raisons[id])
			mot = (mots.get(id, [cause, cause, cause + "."]) as Array) + [cause]
	return mot

static func _lettre(app: Control, person: Dictionary, slot: int) -> Dictionary:
	return Selection.lettre(app.model, person, slot) if slot >= 0 and slot < 15 else Selection.lettre_principale(app.model, person)

static func _trier(app: Control, entrees: Array, ctx: Dictionary, cle: String, descendant: bool) -> Array:
	for entree: Dictionary in entrees: entree.valeur = _valeur(app, entree, cle, ctx)
	return TableOrder.ordered(entrees, cle, descendant, func(entree: Dictionary, _c: String): return entree.valeur)

static func _remplir(app: Control, liste: Control, ctx: Dictionary) -> void:
	for enfant in liste.get_children():
		liste.remove_child(enfant)
		enfant.queue_free()
	var etat := Selection.state(app)
	var lecture: Dictionary = app.management_ui.bench_reading
	var recherche := str(etat.get("recherche", "")).strip_edges().to_lower()
	var postes_filtre: Array = []
	if not C.dense():
		for f: Array in FILTRES:
			if f[0] == str(etat.get("filtre", "tous")): postes_filtre = f[2]
	var retenu := func(person: Dictionary, numero: int) -> bool:
		if not recherche.is_empty() and not str(person.get("name", "")).to_lower().contains(recherche): return false
		if postes_filtre.is_empty(): return true
		var p: Variant = person.get("primaryPosition")
		return (int(p) if p is int or p is float else numero) in postes_filtre
	var titulaires: Array = []
	var remplacants: Array = []
	var comptes := [0, 0]
	for slot in 23:
		var person := Selection.occupant(app.model, slot)
		if not person.is_empty() and not Selection.a_remplacer(app.model, slot): comptes[0 if slot < 15 else 1] += 1
		if not retenu.call(person, Selection.number(app.model, slot)): continue
		var entree := {"id":str(person.get("id", "vacant")) + "/" + str(slot), "slot":slot, "person":person}
		(titulaires if slot < 15 else remplacants).append(entree)
	titulaires = _trier(app, titulaires, ctx, str(lecture.key), bool(lecture.descending))
	remplacants = _trier(app, remplacants, ctx, str(lecture.key), bool(lecture.descending))
	var y := 0.0
	var h := _hauteur_ligne()
	var hg := _hauteur_groupe()
	var largeur := LARGEUR - 22

	var tete_xv := _groupe(liste, Rect2(0, y, largeur, hg), "Titulaires", "%d/15" % comptes[0], Charte.CONDITION if comptes[0] == 15 else Charte.PERTE, "TacticsStartersHeader")
	# À quoi se compare la lettre, juste sous l'en-tête de sa colonne (en sélection : les convoqués, rien à dire du club).
	if not Selection.nation(app):
		var explication: String = Notation.explication(app.model)[0]
		D.text(tete_xv, largeur - 12, hg / 2.0 + 6, explication, 16, Charte.IVOIRE_2, 500, Kit.largeur(explication, 16) + 10, HORIZONTAL_ALIGNMENT_RIGHT, true).name = "NiveauExplication"
	y += hg
	for entree: Dictionary in titulaires:
		_ligne(app, liste, Rect2(0, y, largeur, h), entree, ctx, y)
		y += h

	var banc := Control.new()
	banc.name = "TacticsBench"
	banc.mouse_filter = Control.MOUSE_FILTER_PASS
	liste.add_child(banc)
	D.place(banc, Rect2(0, y, largeur, hg + remplacants.size() * h))
	var tete := _groupe(banc, Rect2(0, 0, largeur, hg), "Remplaçants", "%d/8" % comptes[1], Charte.CONDITION if comptes[1] == 8 else Charte.PERTE, "TacticsBenchHeader")
	tete.find_child("Compte", true, false).name = "BenchCount"
	var premiere: Dictionary = ctx.premiere
	var places: Array = (premiere.postes as Array).map(func(p: Dictionary): return int(p.remplacant) + 1)
	places.sort()
	var formee: bool = int(premiere.formes) >= int(premiere.cible)
	var mention := "1RE LIGNE " + " · ".join(places.map(func(n: int): return str(n)))
	var droite := largeur - 12
	if not Selection.nation(app) and not SousPages.rotation(app).is_empty():
		var lien := Kit.lien(tete, Rect2(droite, 0, 0, hg), "Rotation →", func(): SousPages.ouvrir(app, "rotation"), "TacticsRotationOpen", 17, true)
		droite -= lien.size.x / C.density + 14
	var m := D.text(tete, droite, hg / 2.0 + 6, mention, 16, Charte.IVOIRE_2 if formee else Charte.PERTE, 700, Kit.largeur(mention, 16) + 10, HORIZONTAL_ALIGNMENT_RIGHT, true)
	m.name = "BenchFrontRowCount"
	var rangs := Control.new()
	rangs.name = "BenchPlayerRows"
	rangs.mouse_filter = Control.MOUSE_FILTER_PASS
	banc.add_child(rangs)
	D.place(rangs, Rect2(0, hg, largeur, remplacants.size() * h))
	for i in remplacants.size():
		_ligne(app, rangs, Rect2(0, i * h, largeur, h), remplacants[i], ctx, y + hg + i * h)
	y += hg + remplacants.size() * h
	_hors_groupe(app, liste, y, largeur, ctx, retenu)

static func _groupe(parent: Control, zone: Rect2, titre: String, compte: String, couleur: Color, id: String) -> Control:
	var bande := Control.new()
	bande.name = id
	bande.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(bande)
	D.place(bande, zone)
	D.rect(bande, Rect2(0, 1, zone.size.x, zone.size.y - 2), Charte.BANDEAU_ENTETE, Charte.RAYON_PETIT).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := Kit.titre(bande, 12, zone.size.y / 2.0 + 8, titre, 20, 300)
	var largeur := Charte.TITRE_GRAS.get_string_size(titre.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density
	t.name = "Titre"
	var c := D.text(bande, 12 + largeur + 12, zone.size.y / 2.0 + 8, compte, 20, couleur, 700, 90)
	c.add_theme_font_override("font", Charte.TITRE_GRAS)
	c.name = "Compte"
	return bande

## Hors groupe : tout le reste de l'effectif (niveau du meilleur d'abord), filtrable par ligne ; blessés et suspendus
## grisés avec leur état. Une place de la feuille glissée ici la libère.
static func _hors_groupe(app: Control, liste: Control, y: float, largeur: float, ctx: Dictionary, retenu: Callable) -> void:
	var etat := Selection.state(app)
	var h := _hauteur_ligne()
	var hg := _hauteur_groupe()
	var joueurs := Vertical.hors_groupe_joueurs(app)
	var ligne := str(etat.get("ligne", "tous"))
	var postes_ligne: Array = []
	for f: Array in Vertical.LIGNES:
		if f[0] == ligne: postes_ligne = f[2]
	var entrees: Array = []
	var blesses := 0
	var suspendus := 0
	for p: Dictionary in joueurs:
		var dispo: Dictionary = Commune.disponibilite(app, p, "squad")
		if dispo.etat == "blesse": blesses += 1
		elif dispo.etat == "suspendu": suspendus += 1
		if not postes_ligne.is_empty() and Vertical.principal(p) not in postes_ligne: continue
		if not retenu.call(p, Vertical.principal(p)): continue
		entrees.append({"id":str(p.get("id", "")), "slot":-1, "person":p})
	var lecture: Dictionary = app.management_ui.bench_reading
	if str(lecture.key) == "slot": entrees = _trier(app, entrees, ctx, "note", true)
	else: entrees = _trier(app, entrees, ctx, str(lecture.key), bool(lecture.descending))

	var depot := Vertical.DepotHorsGroupe.new()
	depot.app = app
	depot.name = "TacticsHorsGroupe"
	depot.mouse_filter = Control.MOUSE_FILTER_PASS
	depot.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	liste.add_child(depot)
	var total := hg + entrees.size() * h
	D.place(depot, Rect2(0, y, largeur, total))
	liste.custom_minimum_size.y = (y + total) * C.density
	var tete := _groupe(depot, Rect2(0, 0, largeur, hg), "Hors groupe", str(joueurs.size()), Charte.CONDITION, "TacticsOutsideHeader")
	var fx := 12.0 + Charte.TITRE_GRAS.get_string_size("HORS GROUPE", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density + 70.0
	for f: Array in Vertical.LIGNES:
		var cle: String = f[0]
		var texte := str(f[1]).to_upper()
		var l := Kit.largeur(texte, 14) + 20
		var filtre := Button.new()
		filtre.name = "TacticsOutsideLine_" + cle
		Vertical.styler_pilule(filtre, ligne == cle, Charte.MORAL)
		filtre.mouse_filter = Control.MOUSE_FILTER_PASS # un joueur lâché sur un filtre quitte aussi la feuille
		filtre.accessibility_name = "Hors groupe : " + str(f[1])
		tete.add_child(filtre)
		D.place(filtre, Rect2(fx, 3, l, hg - 6))
		var lib := D.text(filtre, l / 2.0, (hg - 6) / 2.0 + 5, texte, 14, Charte.ENCRE if ligne == cle else Charte.IVOIRE_2, 700, l - 4, HORIZONTAL_ALIGNMENT_CENTER, true)
		lib.add_theme_font_override("font", Kit.texte_gras())
		filtre.pressed.connect(func():
			etat.ligne = cle
			app._render())
		fx += l + 4
	var absents: PackedStringArray = []
	if blesses > 0: absents.append("%d BLESSÉ%s" % [blesses, "S" if blesses > 1 else ""])
	if suspendus > 0: absents.append("%d SUSPENDU%s" % [suspendus, "S" if suspendus > 1 else ""])
	if not absents.is_empty():
		var texte := " · ".join(absents)
		D.text(tete, largeur - 12, hg / 2.0 + 6, texte, 16, Charte.IVOIRE_2, 700, minf(largeur - fx - 20, Kit.largeur(texte, 16) + 10), HORIZONTAL_ALIGNMENT_RIGHT, true).name = "TacticsOutsideAbsents"
	var tuiles := Control.new()
	tuiles.name = "TacticsOutsideTiles"
	tuiles.mouse_filter = Control.MOUSE_FILTER_PASS
	depot.add_child(tuiles)
	D.place(tuiles, Rect2(0, hg, largeur, entrees.size() * h))
	for i in entrees.size():
		_ligne(app, tuiles, Rect2(0, i * h, largeur, h), entrees[i], ctx, y + hg + i * h)
	depot.poser_voile()

## Barre épinglée « Hors groupe n ▾ » : un clic y descend ; une place de la feuille lâchée dessus la libère.
static func _pied(app: Control, bloc: Control, zone: Rect2, defilement: ScrollContainer, liste: Control) -> void:
	var depot := Vertical.DepotHorsGroupe.new()
	depot.app = app
	depot.name = "TacticsOutsideFooter"
	depot.mouse_filter = Control.MOUSE_FILTER_PASS
	depot.add_theme_stylebox_override("panel", C.box(Charte.BANDEAU_ENTETE, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	bloc.add_child(depot)
	D.place(depot, zone)
	var joueurs := Vertical.hors_groupe_joueurs(app)
	var bouton := Button.new()
	bouton.name = "TacticsOutsideJump"
	Kit.styler_ligne(bouton, Color.TRANSPARENT)
	bouton.mouse_filter = Control.MOUSE_FILTER_PASS
	bouton.accessibility_name = "Hors groupe : %d joueurs" % joueurs.size()
	depot.add_child(bouton)
	D.place(bouton, Rect2(0, 0, zone.size.x, zone.size.y))
	Kit.titre(bouton, 12, zone.size.y / 2.0 + 8, "Hors groupe %d  ▾" % joueurs.size(), 20, 400)
	var lettres: Array = joueurs.map(func(p: Dictionary): return Selection.lettre_principale(app.model, p))
	lettres.sort_custom(func(a: Dictionary, b: Dictionary): return Notation.rang_lettre(a) > Notation.rang_lettre(b))
	var x := zone.size.x - 12
	for i in range(mini(4, lettres.size()) - 1, -1, -1):
		x -= 36
		Poste.poser(bouton, Rect2(x, zone.size.y / 2.0 - 10, 32, 20), lettres[i], 3, "TacticsOutsideFooterRating%d" % i)
	bouton.pressed.connect(func():
		var tete: Control = liste.find_child("TacticsHorsGroupe", true, false)
		if tete != null: defilement.scroll_vertical = int(tete.position.y))
	depot.poser_voile()

## Pendant un glisser, approcher le bord haut ou bas de la liste la fait défiler.
class DefilementGlisser extends Node:
	var zone: ScrollContainer
	var reste := 0.0
	func _process(delta: float) -> void:
		if not is_instance_valid(zone) or not zone.is_inside_tree() or not zone.get_viewport().gui_is_dragging(): return
		var p := zone.get_local_mouse_position()
		if p.x < 0 or p.x > zone.size.x: return
		var marge := minf(36.0, zone.size.y * .15)
		var sens := 0.0
		if p.y >= 0 and p.y < marge: sens = -1.0
		elif p.y > zone.size.y - marge and p.y <= zone.size.y: sens = 1.0
		if sens == 0.0:
			reste = 0.0
			return
		reste += sens * delta * 420.0
		var pas := int(reste)
		if pas != 0:
			zone.scroll_vertical += pas
			reste -= pas

# --- Une ligne -------------------------------------------------------------------------------------------------------

## Poignée de glisser (six points).
class Poignee extends Control:
	func _draw() -> void:
		var r := maxf(1.0, size.x * .09)
		for i in 3:
			for j in 2:
				draw_circle(Vector2(size.x * (.35 + .32 * j), size.y * (.3 + .2 * i)), r, Charte.IVOIRE_3)

## Numéro : plein pour un titulaire, cerclé pour un remplaçant, pointillé « – » hors groupe.
class Numero extends Control:
	var genre := 0
	func _draw() -> void:
		var boite := StyleBoxFlat.new()
		boite.set_corner_radius_all(int(size.y / 2.0))
		boite.anti_aliasing = true
		if genre == 0: boite.bg_color = Charte.IVOIRE
		else:
			boite.bg_color = Color.TRANSPARENT
			boite.border_color = Charte.IVOIRE if genre == 1 else Charte.IVOIRE_3
			if genre == 1: boite.set_border_width_all(maxi(1, roundi(size.y * .08)))
		draw_style_box(boite, Rect2(Vector2.ZERO, size))
		if genre == 2:
			var r := size.y / 2.0 - 1.0
			for k in 14:
				var a := TAU * k / 14.0
				var centre := Vector2(r + 1.0 if cos(a) < 0 else size.x - r - 1.0, size.y / 2.0)
				draw_arc(centre, r, a, a + TAU / 28.0, 4, Charte.IVOIRE_3, 1.0, true)

static func _ligne(app: Control, parent: Control, zone: Rect2, entree: Dictionary, ctx: Dictionary, y_liste: float) -> void:
	var person: Dictionary = entree.person
	var slot: int = entree.slot
	var id := str(person.get("id", ""))
	var cols: Dictionary = ctx.cols
	var h := zone.size.y
	var w := zone.size.x
	var choisi: bool = slot >= 0 and app.selected_slot == slot
	var bouton := Selection.PlayerButton.new()
	if slot >= 15: bouton.name = "LineupSlot%02d" % (slot + 1)
	elif slot >= 0: bouton.name = "TacticsRow%02d" % (slot + 1)
	else:
		bouton.name = "TacticsOutside_" + id.validate_node_name()
		bouton.set_meta("player_id", id)
	bouton.set_meta("y", y_liste)
	parent.add_child(bouton)
	# Survol commun à toutes les listes du jeu ; la place choisie garde son voile doré, comme son maillot.
	bouton.focus_mode = Control.FOCUS_ALL
	SurvolLigne.appliquer(bouton, choisi, Charte.VOILE_DORE if choisi else Charte.PANNEAU, app.accent)
	D.place(bouton, zone)
	Selection.wire(bouton, app, id, slot, slot, str(person.get("name", "Poste vacant")))
	Vertical.glisser(app, bouton, person, slot >= 0)
	# Laisse remonter le glisser : une place de la feuille lâchée sur une ligne hors groupe quitte aussi la feuille.
	if slot < 0: bouton.mouse_filter = Control.MOUSE_FILTER_PASS
	var dispo: Dictionary = Commune.disponibilite(app, person, "squad") if not person.is_empty() else {"etat":"apte", "texte":""}
	var indispo: bool = dispo.etat in ["blesse", "suspendu"]
	D.line(bouton, Vector2(0, h - 1), Vector2(w, h - 1), Charte.PANNEAU_2)
	if cols.has("note"): D.rect(bouton, Rect2(cols.note[0], 0, cols.note[1], h - 1), Color(Charte.IVOIRE, .045), 0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if choisi: Kit.marqueur(bouton, Rect2(0, 3, 4, h - 6))
	var contenu := Control.new()
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bouton.add_child(contenu)
	D.place(contenu, Rect2(0, 0, w, h))
	if indispo: contenu.modulate = Color(1, 1, 1, .5)
	var taille := 23 if C.dense() else 18
	var base := h / 2.0 + (8.0 if C.dense() else 6.0)

	if not person.is_empty() and Selection.editable(app):
		var poignee := Poignee.new()
		poignee.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contenu.add_child(poignee)
		D.place(poignee, Rect2(cols.grip[0], h / 2.0 - 11, cols.grip[1], 22))
	var numero := Numero.new()
	numero.genre = 2 if slot < 0 else (0 if slot < 15 else 1)
	numero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenu.add_child(numero)
	var hn := h - 9.0
	D.place(numero, Rect2(cols.slot[0] + 4, (h - hn) / 2.0, cols.slot[1] - 8, hn))
	var n := D.text(contenu, cols.slot[0] + cols.slot[1] / 2.0, base, str(slot + 1) if slot >= 0 else "–", taille, Charte.ENCRE if numero.genre == 0 else Charte.IVOIRE, 700, cols.slot[1], HORIZONTAL_ALIGNMENT_CENTER, true)
	n.add_theme_font_override("font", Kit.texte_gras())

	if cols.has("pos"):
		var abrege := Etoiles.abrege(person) if not person.is_empty() else str(Etoiles.SIGLES.get(Selection.number(app.model, slot), ""))
		var sigle := D.text(contenu, cols.pos[0], base, abrege if not abrege.is_empty() else "—", taille - 1, Charte.IVOIRE_2, 700, cols.pos[1], HORIZONTAL_ALIGNMENT_LEFT, true)
		sigle.add_theme_font_override("font", Kit.texte_gras())
		sigle.name = "Sigle"

	var accessible := ("Hors groupe · " if slot < 0 else ("Titulaire n° %d · " if slot < 15 else "Remplaçant n° %d · ") % (slot + 1))
	var xn := float(cols.name[0])
	if person.is_empty():
		var vide := D.text(contenu, xn, base, "Poste vide", taille, Charte.PERTE, 700, cols.name[1], HORIZONTAL_ALIGNMENT_LEFT, true)
		vide.name = "TacticsRowEmpty%02d" % (slot + 1)
		accessible += "place vide"
	else:
		var visage := G.portrait(int(person.get("portraitIndex", 0)), C.px(h - 7), person)
		visage.name = "TacticsPortrait_" + id.validate_node_name()
		visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contenu.add_child(visage)
		D.place(visage, Rect2(cols.face[0], 3.5, h - 7, h - 7))
		var nom_complet := str(person.get("name", ""))
		var court := Kit.casse(nom_complet, true)
		# Place du (i) gardée après le nom ; un nom trop long rétrécit avant d'être coupé.
		var place_nom := float(cols.name[1]) - (maxf(14.0, C.px(18)) + 8.0) / C.density
		var t := taille
		while t > 14 and Kit.largeur(court, t) + 6 > place_nom: t -= 1
		var id_nom := "TacticsOutsideName_" + id.validate_node_name()
		if slot >= 15: id_nom = "BenchName%02d" % (slot + 1)
		elif slot >= 0: id_nom = "TacticsRowName%02d" % (slot + 1)
		var nom := Kit.nom(app, bouton, Rect2(xn, 2, minf(place_nom, Kit.largeur(court, t) + 6), h - 4), court, id, id_nom, Charte.IVOIRE_3 if indispo else Charte.IVOIRE, t)
		nom.accessibility_name = nom_complet + " · fiche joueur"

		var note := _lettre(app, person, slot)
		var d := h - 5.0
		var id_note := "TacticsOutsideRating"
		if slot >= 15: id_note = "TacticsBenchRating%02d" % (slot + 1)
		elif slot >= 0: id_note = "TacticsRowRating%02d" % (slot + 1)
		var dn := maxf(32.0, d)
		if cols.has("note"): Poste.poser(contenu, Rect2(float(cols.note[0]) + (float(cols.note[1]) - dn) / 2.0, h / 2.0 - dn / 3.2, dn, dn / 1.6), note, 3, id_note)
		accessible += "%s · %s" % [nom_complet, Poste.accessible(note, -1)]

		var v: Variant = person.get("condition")
		if cols.has("condition") and (v is int or v is float):
			var teinte := Visuels.couleur_condition(float(v))
			var barre := float(cols.condition[1]) - 82.0
			D.rect(contenu, Rect2(cols.condition[0], h / 2.0 - 5, barre, 10), Charte.PANNEAU_3, Charte.RAYON_PILULE)
			if float(v) > 0: D.rect(contenu, Rect2(cols.condition[0], h / 2.0 - 5, barre * clampf(float(v), 0, 100) / 100.0, 10), teinte, Charte.RAYON_PILULE)
			D.rect(contenu, Rect2(float(cols.condition[0]) + barre * .8, h / 2.0 - 10, 2, 20), Charte.IVOIRE_3, 0)
			var pc := D.text(contenu, float(cols.condition[0]) + float(cols.condition[1]) - 4, base, "%d %%" % roundi(float(v)), taille, teinte, 700, 76, HORIZONTAL_ALIGNMENT_RIGHT, true)
			pc.add_theme_font_override("font", Kit.texte_gras())
			pc.name = "BenchCondition%02d" % (slot + 1) if slot >= 15 else ("TacticsRowCondition%02d" % (slot + 1) if slot >= 0 else "TacticsOutsideCondition")
			accessible += " · condition %d %%" % roundi(float(v))

		if cols.has("forme"):
			var moyenne: Variant = forme(app, id)
			var l := 62.0
			var rect := Rect2(float(cols.forme[0]), h / 2.0 - 13, l, 26)
			if moyenne == null:
				var fond := D.rect(contenu, rect, Charte.PANNEAU_2, Charte.RAYON_PILULE)
				fond.name = "Forme"
				D.text(fond, l / 2.0, 19, "–", 17, Charte.IVOIRE_3, 700, l, HORIZONTAL_ALIGNMENT_CENTER, true)
				accessible += " · aucun match noté"
			else:
				NotesMatch.pastille(contenu, rect, float(moyenne), C.density * .72).name = "Forme"
				accessible += " · forme %s" % NotesMatch.texte_note(moyenne)

		if cols.has("moral"):
			var palier: Variant = Vertical.palier_moral(ctx.scores.get(id))
			if palier != null:
				var cote := h - 12.0
				var humeur := Vertical.humeur(contenu, Rect2(cols.moral[0], (h - cote) / 2.0, cote, cote), int(palier))
				humeur.name = "TacticsRowMood"
				var mot := Vertical.mot_moral(int(palier))
				if not C.dense() and float(cols.moral[1]) >= cote + 70.0:
					var texte := D.text(contenu, float(cols.moral[0]) + cote + 8, base, mot, taille - 1, Vertical.couleur_moral(int(palier)), 600, float(cols.moral[1]) - cote - 8, HORIZONTAL_ALIGNMENT_LEFT, true)
					texte.name = "TacticsRowMoodWord"
				accessible += " · moral : " + mot.to_lower()

		if cols.has("autres"):
			var autres: PackedStringArray = []
			for a: Variant in person.get("secondaryPositions", []):
				if a is int or a is float: autres.append(str(int(a)))
			var texte := " · ".join(autres) if not autres.is_empty() else "—"
			var ta := taille - 1
			var place_autres := float(cols.autres[1]) - 6.0
			while ta > 12 and Kit.largeur("·".join(autres), ta) > place_autres: ta -= 1
			# Resserré (forme de la maquette), puis les premiers et « +n » : jamais coupé au milieu d'un numéro.
			texte = Candidats.texte_postes(texte, place_autres, ta)
			D.text(contenu, cols.autres[0], base, texte, ta, Charte.IVOIRE_2, 600, cols.autres[1], HORIZONTAL_ALIGNMENT_LEFT, true).name = "TacticsRowOthers"
			if not autres.is_empty(): accessible += " · autres postes " + " · ".join(autres)

		for cle: String in ["potentiel", "moyenne", "fatigue", "minutes", "age", "contrat", "salaire", "taille", "poids"]:
			if cols.has(cle): _cellule_ajoutee(app, contenu, cle, cols[cle], person, base, taille, h)

	# Santé et absences : colonne INFO commune à toutes les listes (pastilles_sante.gd), hors du contenu grisé.
	if not person.is_empty():
		if cols.has("info"): Sante.poser(app, bouton, Rect2(cols.info[0], 0, cols.info[1], h - 1), person)
		var sante := Sante.texte(app, person)
		if not sante.is_empty(): accessible += " · " + sante
	accessible += _etats(app, bouton, contenu, zone, entree, ctx, dispo, choisi)
	var pris: Dictionary = ctx.pris
	if slot >= 0 and not pris.is_empty() and str(pris.get("player_id", "")) != id and Selection.can_drop(app, Selection.payload(app, str(pris.get("player_id", "")), int(pris.get("source", -1))), slot):
		D.rect(bouton, Rect2(0, h - 3, w, 3), Charte.CONDITION, Charte.RAYON_PILULE).name = "TacticsCible%02d" % (slot + 1) if slot >= 15 else "TacticsRowCible%02d" % (slot + 1)
	bouton.accessibility_name = accessible
	if slot >= 0:
		bouton.pressed.connect(func(): ctx.choisir.call(slot))
		bouton.gui_input.connect(func(event: InputEvent): ctx.clavier.call(event, slot, bouton))
	else:
		bouton.pressed.connect(func(): Candidats.activer(app, id, clampi(int(app.selected_slot), 0, 22)))

## Colonne « État » : avis du staff, poste d'appoint, liste des 33, formé en première ligne ; sur la
## place choisie, « Candidats » et « Libérer » (✕). Rend le texte lu par l'accessibilité.
static func _etats(app: Control, bouton: Button, contenu: Control, zone: Rect2, entree: Dictionary, ctx: Dictionary, dispo: Dictionary, choisi: bool) -> String:
	var person: Dictionary = entree.person
	var slot: int = entree.slot
	var cols: Dictionary = ctx.cols
	var h := zone.size.y
	# Colonne retirée : plus d'étiquettes, les actions de la place choisie restent au bout de la ligne.
	var avec_colonne := cols.has("etat")
	var x := float(cols.etat[0]) if avec_colonne else zone.size.x
	var fin := float(cols.etat[0]) + float(cols.etat[1]) if avec_colonne else zone.size.x - 4.0
	var taille := 20 if C.dense() else 15
	var lu := ""
	var tags: Array = []
	if slot >= 0 and Selection.a_remplacer(app.model, slot):
		tags.append(["À remplacer", Charte.PERTE, "TacticsRowReplace%02d" % (slot + 1)])
		lu += " · à remplacer"
	var avis: Dictionary = ctx.avis
	if slot >= 0 and avis.has(slot):
		tags.append(["! Avis staff", Charte.INTENSIF, "TacticsStaffAdviceMark%02d" % (slot + 1) if slot >= 15 else "TacticsRowAdvice%02d" % (slot + 1)])
		lu += " · " + str(avis[slot])
	var raison := raison_staff(app, person, slot)
	if not raison.is_empty():
		tags.append([str(raison[0]), Charte.IVOIRE, "TacticsStaffReason%02d" % (slot + 1), [str(raison[1]), str(raison[3])]])
		lu += " · " + str(raison[0])
		# Les chiffres de la cause, au survol de la ligne.
		if bouton.tooltip_text.is_empty(): bouton.tooltip_text = str(raison[2])
	if slot >= 0 and slot < 15 and not person.is_empty():
		var familiarite := Selection.familiarite(app.model, person, slot)
		if familiarite in [1, 2]:
			tags.append([Poste.mot(familiarite), Poste.couleur_familiarite(familiarite), "TacticsRowFamiliarity%02d" % (slot + 1)])
			lu += " · " + Poste.mot(familiarite).to_lower()
	if slot >= 0 and ctx.bleus.has(slot):
		tags.append(["33", Charte.MORAL, "TacticsBleusMark%02d" % (slot + 1) if slot >= 15 else "TacticsRowBleus%02d" % (slot + 1)])
		lu += " · liste des 33 : doit souffler"
	if slot >= 15 and Selection.premiere_ligne_formee(app.model, person):
		tags.append(["1re ligne", Charte.CONFIANCE, "BenchFrontRow%02d" % (slot + 1)])
		lu += " · formé en première ligne"
	if not str(dispo.get("texte", "")).is_empty() and dispo.etat != "apte":
		lu += " · " + str(dispo.texte)
	# Actions de la place choisie, à droite de la colonne.
	if choisi and Selection.editable(app):
		var voile: Panel = null
		if not avec_colonne:
			voile = D.rect(bouton, Rect2(fin - 10, 2, 10, h - 4), Charte.PANNEAU_3, Charte.RAYON_PETIT)
			voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not person.is_empty():
			var retirer := Kit.lien(bouton, Rect2(fin, 0, 0, h), "✕", func(): Candidats.liberer(app, str(person.get("id", "")), slot), "TacticsRowRelease", 20, true)
			retirer.accessibility_name = "Libérer le n° %d" % (slot + 1)
			retirer.focus_mode = Control.FOCUS_NONE
			fin -= retirer.size.x / C.density + 4
		var voir := Kit.lien(bouton, Rect2(fin, 0, 0, h), "Candidats →", func(): ctx.candidats.call(slot), "TacticsRowCandidates", 16 if not C.dense() else 20, true)
		voir.focus_mode = Control.FOCUS_NONE
		fin -= voir.size.x / C.density + 6
		if voile != null: D.place(voile, Rect2(fin - 4, 2, zone.size.x - fin + 4, h - 4))
	for tag: Array in tags:
		var texte := str(tag[0])
		var l := Kit.largeur(texte, taille) + 18
		for court: String in (tag[3] if tag.size() > 3 else []): # place courte : la même raison en moins de mots
			if x + l <= fin: break
			texte = court
			l = Kit.largeur(texte, taille) + 18
		if x + l > fin: continue
		var couleur: Color = tag[1]
		var haut := h - (12.0 if C.dense() else 10.0)
		# « À remplacer » reste franc sur la ligne grisée du blessé.
		var p := D.rect(bouton if str(tag[2]).begins_with("TacticsRowReplace") else contenu, Rect2(x, (h - haut) / 2.0, l, haut), Color(couleur, .2), Charte.RAYON_PILULE)
		p.name = str(tag[2])
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := D.text(p, l / 2.0, haut / 2.0 + (7.0 if C.dense() else 5.0), texte, taille, couleur, 700, l, HORIZONTAL_ALIGNMENT_CENTER, true)
		label.add_theme_font_override("font", Kit.texte_gras())
		x += l + 6
	return lu

# --- Première ligne ---------------------------------------------------------------------------------------------------

static func _premiere(app: Control, bloc: Control, ctx: Dictionary) -> void:
	var slot: int = clampi(int(app.selected_slot), 0, 22)
	if not Selection.place_premiere_ligne(app.model, slot): slot = -1
	var largeur := 1100.0
	Candidats.encart(app, bloc, Rect2(22, 70, largeur, 320), slot, ctx.premiere, ctx.candidats)
	if not Selection.nation(app) and not SousPages.rotation(app).is_empty():
		Kit.lien(bloc, Rect2(24, 410, 0, 40), "Rotation première ligne →", func(): SousPages.ouvrir(app, "rotation"), "TacticsRotationOpen", 20)
