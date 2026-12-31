extends RefCounted
## Effectif › Planificateur (revue FM27, idée 11 ; maquette « terrain + profondeur en visages » validée par Léo le
## 07/12/2026). Ce fichier : données (moteur seulement), entrée, rangée des saisons et des totaux.
## planificateur_terrain.gd : le XV sur le terrain, à chaque poste les visages dans l’ordre (titulaires, doublures),
## trous, départs ; anneau vert = espoir, jaune = dernière année, bleu = négociation. planificateur_poste.gd : liste du
## poste choisi et les 3 saisons (colonne de droite ; petite fenêtre sous 1600 px de large).
## Un clic choisit un poste ou une saison (rien à valider). Note au poste en lettre du staff, jamais de chiffre
## (décision de Léo du 24/11).
## Projection faite avec les seules données du moteur : fin de contrat (contractEnd : le joueur quitte la saison d’après,
## sauf prolongation en négociation), départ vendu, âge (+1 par saison), espoirs du centre (19 ans et plus cette
## saison-là), familiarité au poste (familiarite_poste.gd) et note au poste (positionRatings).
## Note future (saisons prochaine et suivante) : estimation simple et déterministe (note_future), selon l’âge et le
## potentiel (milieu de la fourchette affichée) ; la familiarité reste celle d’aujourd’hui.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Etat = preload("res://ui/management_state.gd")
const PersonName = preload("res://ui/person_name.gd")

## Postes du XV regroupés (paires : 2 titulaires) : nom, sigle, numéros, place sur le terrain (colonne 0-1, rangée 0-3).
const POSTES := [
	{"nom": "Pilier gauche", "sigle": "PG", "n": [1], "b": Vector2(.0, .0)},
	{"nom": "Talonneur", "sigle": "T", "n": [2], "b": Vector2(.5, .0)},
	{"nom": "Pilier droit", "sigle": "PD", "n": [3], "b": Vector2(1.0, .0)},
	{"nom": "Deuxième ligne", "sigle": "2L", "n": [4, 5], "b": Vector2(.5, 1.0)},
	{"nom": "3e ligne aile", "sigle": "3L", "n": [6, 7], "b": Vector2(.0, 1.0)},
	{"nom": "Numéro 8", "sigle": "N8", "n": [8], "b": Vector2(1.0, 1.0)},
	{"nom": "Demi de mêlée", "sigle": "DM", "n": [9], "b": Vector2(.25, 2.0)},
	{"nom": "Demi d’ouverture", "sigle": "DO", "n": [10], "b": Vector2(.75, 2.0)},
	{"nom": "Centre", "sigle": "C", "n": [12, 13], "b": Vector2(.5, 3.0)},
	{"nom": "Ailier", "sigle": "AL", "n": [11, 14], "b": Vector2(.0, 3.0)},
	{"nom": "Arrière", "sigle": "AR", "n": [15], "b": Vector2(1.0, 3.0)},
]
const SAISONS := ["ACTUELLE", "PROCHAINE", "SUIVANTE"]
const AGE_ESPOIR := 19
const AGE_JEUNE := 21
const AGE_VETERAN := 33
const CLE_SAISON := "plan_saison"
const CLE_POSTE := "plan_poste"
## Mode « Après le 1er juillet » de la saison PROCHAINE (planificateur_juillet.gd) : 1 = tableau de l'effectif de la bascule.
const CLE_MODE := "plan_mode"

# ---------------------------------------------------------------- données (moteur seulement)

static func _nombre(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

## Milieu de la fourchette (potentialRange / ratingRange) ou valeur exacte ; -1 si inconnue.
static func _valeur(p: Dictionary, exacte: String, fourchette: String) -> float:
	if _nombre(p.get(exacte)) and float(p.get(exacte)) >= 0.0: return float(p.get(exacte))
	var f: Variant = p.get(fourchette)
	if f is Dictionary and _nombre(f.get("min")) and _nombre(f.get("max")): return (float(f.min) + float(f.max)) / 2.0
	return -1.0

static func note_globale(p: Dictionary) -> float: return _valeur(p, "rating", "ratingRange")
static func potentiel(p: Dictionary) -> float: return _valeur(p, "potential", "potentialRange")

## Note au poste (meilleure des numéros du groupe, positionRatings du moteur) ; -1 si inconnue.
static func note_groupe(p: Dictionary, numeros: Array) -> float:
	var meilleure := -1.0
	for n: int in numeros: meilleure = maxf(meilleure, CarteSurvol.note_poste(p, n))
	return meilleure

## Lettre du staff (Notation.lettre_note, échelle du Niveau) d'une note au poste du groupe : `note` = note d'aujourd'hui
## ou estimée pour la saison affichée (-1 : estimée d'après la fourchette d'observation). Même empreinte que la note au
## poste ailleurs dans le jeu (numéro du groupe où il est le meilleur). Jamais de chiffre à l'écran.
static func lettre_poste(model: Dictionary, p: Dictionary, numeros: Array, note: float, niveau: int) -> Dictionary:
	var meilleur: int = int(numeros[0])
	for n: int in numeros:
		if CarteSurvol.note_poste(p, n) > CarteSurvol.note_poste(p, meilleur): meilleur = n
	return Notation.lettre_note(model, p, note, true, Notation.cle_poste(meilleur), niveau)

## LA note montrée pour une entrée d'un ordre (Plan d'effectif, Meilleur XV) : la lettre du Niveau du joueur, la même que
## dans la Base et sur la fiche. Sur une saison à venir, le Niveau suit l'évolution estimée de la note au poste.
## L'ordre des joueurs, lui, reste celui de la note au poste (`lettre_poste`).
static func note_item(model: Dictionary, item: Dictionary) -> Dictionary:
	var note := float(item.get("note", -1.0))
	var actuelle := float(item.get("actuelle", note))
	return Notation.note_affichee(model, item.e.p, true, note - actuelle if note >= 0.0 and actuelle >= 0.0 else 0.0)

## Joueur placé ailleurs que sur son poste naturel (le Niveau montré est celui de son poste principal).
static func hors_poste(item: Dictionary) -> bool:
	return int(item.get("niveau", Familiarite.NATUREL)) < Familiarite.NATUREL

## Familiarité au poste (la meilleure des numéros du groupe) ; -1 si inconnue.
static func niveau_groupe(p: Dictionary, numeros: Array) -> int:
	var meilleur := -1
	for n: int in numeros: meilleur = maxi(meilleur, Familiarite.niveau(p, n))
	return meilleur

## Note globale estimée après `saisons` saisons, pour un joueur de `age` ans aujourd'hui. Chaque saison :
## jusqu'à 29 ans, il comble une part de l'écart à son potentiel (40 % jusqu'à 20 ans, 30 % jusqu'à 23, 15 % jusqu'à
## 26, 5 % ensuite) ; dès 30 ans, il perd 1 point (30-31 ans), 2 (32-33) puis 3 (34 et plus). Potentiel inconnu :
## pas de progression, le déclin s'applique quand même.
static func globale_future(globale: float, age: int, pot: float, saisons: int) -> float:
	var r := globale
	for k in maxi(0, saisons):
		var a := age + k
		if a >= 34: r -= 3.0
		elif a >= 32: r -= 2.0
		elif a >= 30: r -= 1.0
		elif pot > r:
			var part := .40 if a <= 20 else .30 if a <= 23 else .15 if a <= 26 else .05
			r += part * (pot - r)
	return r

## Note au poste estimée dans `saisons` saisons : la note au poste d'aujourd'hui + l'évolution de la note globale
## (globale_future), entre 1 et 99, arrondie. -1 si la note au poste est inconnue ; inchangée sans âge ni note globale.
static func note_future(note: float, age: int, globale: float, pot: float, saisons: int) -> float:
	if note < 0.0: return -1.0
	if saisons <= 0 or age < 0 or globale < 0.0: return note
	return clampf(roundf(note + globale_future(globale, age, pot, saisons) - globale), 1.0, 99.0)

## Prolongation en cours de négociation (contre-offre de l'agent : renewal.negotiation.status == "counter").
static func en_negociation(p: Dictionary) -> bool:
	var renouvellement: Variant = p.get("renewal")
	if not renouvellement is Dictionary: return false
	var nego: Variant = (renouvellement as Dictionary).get("negotiation")
	return nego is Dictionary and str((nego as Dictionary).get("status", "")) == "counter"

## Projection de la saison `decalage` (0 actuelle, 1 prochaine, 2 suivante) à partir du modèle du jeu :
## {saison, decalage, presents: [{p, age, espoir, derniere, nego}], partis: [{p, fin, vente}]}.
## Un joueur en fin de contrat dont la prolongation est en négociation reste dans l'effectif, marqué « nego ».
static func projection(model: Dictionary, decalage: int) -> Dictionary:
	var saison := int(model.get("meta", {}).get("season", 1))
	var cible := saison + decalage
	var presents: Array = []
	var partis: Array = []
	for v: Variant in model.get("squad", []):
		if not v is Dictionary: continue
		var p: Dictionary = v
		# Emprunté : reparti au plus tard le 1er juillet.
		if decalage > 0 and p.get("pretEntrant") is Dictionary: continue
		var fin: Variant = p.get("contractEnd")
		var vente: Variant = p.get("sale")
		var depart_vente: bool = vente is Dictionary and (vente as Dictionary).get("pending") is Dictionary
		var age := int(p.get("age", 0)) + decalage if _nombre(p.get("age")) else -1
		var nego := en_negociation(p)
		var fin_passee := _nombre(fin) and int(fin) < cible
		if decalage > 0 and (depart_vente or (fin_passee and not nego)):
			partis.append({"p": p, "fin": int(fin) if _nombre(fin) else saison, "vente": depart_vente})
			continue
		presents.append({"p": p, "age": age, "espoir": false, "derniere": _nombre(fin) and int(fin) == cible, "nego": nego and _nombre(fin) and int(fin) <= cible})
	if decalage > 0:
		for v: Variant in model.get("decisions", {}).get("development", {}).get("academy", []):
			if not v is Dictionary or not _nombre(v.get("age")): continue
			if int(v.age) + decalage < AGE_ESPOIR: continue
			presents.append({"p": v, "age": int(v.age) + decalage, "espoir": true, "derniere": false, "nego": false})
	return {"saison": cible, "decalage": decalage, "presents": presents, "partis": partis, "model": model}

## Ordre du poste `i` : {liste: [{e, note, actuelle, niveau, depanne}] triée par note (estimée pour les saisons à
## venir), partis (titulaires naturels qui s'en vont), titulaires}. Entrent dans la liste tous les joueurs qui peuvent
## jouer au poste (Dépanne et mieux) ; les espoirs du centre seulement s'ils sont Confirmés ou Naturels et entrent dans
## les 3 premiers rangs.
static func ordre(proj: Dictionary, i: int) -> Dictionary:
	var numeros: Array = POSTES[i].n
	var decalage := int(proj.get("decalage", 0))
	var liste: Array = []
	for e: Dictionary in proj.presents:
		var niveau := niveau_groupe(e.p, numeros)
		if niveau < Familiarite.DEPANNE: continue
		var actuelle := note_groupe(e.p, numeros)
		var age_aujourdhui := int(e.age) - decalage if int(e.age) >= 0 else -1
		var note := note_future(actuelle, age_aujourdhui, note_globale(e.p), potentiel(e.p), decalage)
		# Ordre = lettre MONTRÉE (estimation du staff), puis familiarité, puis le nom : jamais la note cachée.
		var rang := Notation.rang_lettre(lettre_poste(proj.get("model", Notation.modele), e.p, numeros, note, niveau)) if note >= 0.0 else -1.0
		liste.append({"e": e, "note": note, "rang": rang, "actuelle": actuelle, "niveau": niveau, "depanne": niveau == Familiarite.DEPANNE})
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return a.rang > b.rang or (a.rang == b.rang and (a.niveau > b.niveau or (a.niveau == b.niveau and Notation.nom_avant(a.e.p, b.e.p)))))
	var profondeur_max: int = numeros.size() * 3
	var gardes: Array = []
	for item: Dictionary in liste:
		if not bool(item.e.espoir) or (gardes.size() < profondeur_max and int(item.niveau) >= Familiarite.CONFIRME): gardes.append(item)
	var partis: Array = []
	for d: Dictionary in proj.partis:
		if niveau_groupe(d.p, numeros) == Familiarite.NATUREL:
			partis.append({"d": d, "note": note_groupe(d.p, numeros), "niveau": Familiarite.NATUREL, "numeros": numeros})
	return {"liste": gardes, "partis": partis, "titulaires": numeros.size()}

static func ordres(proj: Dictionary) -> Array:
	var sortie: Array = []
	for i in POSTES.size(): sortie.append(ordre(proj, i))
	return sortie

## Joueurs titulaires à plusieurs postes la même saison : {id: [indices des postes]} (gardés aux deux, signalés).
static func titulaires_multiples(liste_ordres: Array) -> Dictionary:
	var postes := {}
	for i in liste_ordres.size():
		var o: Dictionary = liste_ordres[i]
		for rang in mini(int(o.titulaires), o.liste.size()):
			var id := str(o.liste[rang].e.p.get("id", ""))
			if id.is_empty(): continue
			if not postes.has(id): postes[id] = []
			postes[id].append(i)
	var sortie := {}
	for id: String in postes:
		if (postes[id] as Array).size() > 1: sortie[id] = postes[id]
	return sortie

## Joueurs Naturels ou Confirmés au poste.
static func profondeur(o: Dictionary) -> int:
	return o.liste.filter(func(x: Dictionary): return int(x.niveau) >= Familiarite.CONFIRME).size()

## Le seuil est celui des postes courts du Planificateur. Les absences connues concernent le présent.
static func _besoin_recrutement(o: Dictionary, decalage: int, saison: int) -> Dictionary:
	var besoin := {"saison": saison, "decalage": decalage, "couverture": profondeur(o), "cible": int(o.titulaires) * 2}
	if decalage == 0:
		var absents := 0
		for item: Dictionary in o.liste:
			if int(item.niveau) < Familiarite.CONFIRME: continue
			if not Etat.indisponibilite(item.e.p).is_empty(): absents += 1
		besoin.absents = absents
	return besoin

## Rouge : poste court (moins de deux par maillot, comme le total « postes courts ») ; orange sous 4 joueurs sûrs
## (des places restent vides sur le terrain), jaune à 4, vert au-delà.
static func couleur_profondeur(n: int, titulaires: int) -> Color:
	if n < titulaires * 2: return ROUGE_FRANC
	if n < 4: return ORANGE_FRANC
	if n == 4: return JAUNE_FRANC
	return VERT_FRANC

static func role(rang: int, titulaires: int) -> String:
	if rang < titulaires: return "TIT"
	if rang < titulaires * 2: return "DOUB"
	if rang < titulaires * 3: return "3e"
	return ""

static func couleur_age(age: int) -> Color:
	if age < 0: return Charte.IVOIRE_3
	if age <= AGE_JEUNE: return R.VERT
	if age >= AGE_VETERAN: return R.ORANGE
	return Charte.IVOIRE

## Sens estimé par rapport à aujourd'hui (note future - note actuelle) : « ▲ » / « ▼ » et couleur, jamais l'écart
## chiffré (décision de Léo du 24/11) ; "" si nul ou inconnu.
static func ecart(item: Dictionary) -> Array:
	if float(item.actuelle) < 0.0 or float(item.note) < 0.0: return ["", Charte.IVOIRE_3]
	var d := roundi(float(item.note) - roundf(float(item.actuelle)))
	if d == 0: return ["", Charte.IVOIRE_3]
	return ["▲" if d > 0 else "▼", R.VERT if d > 0 else R.ROUGE]

# ---------------------------------------------------------------- entrée (maquette « terrain + profondeur en visages » du 07/12/2026)

const VERT_FRANC := Color("3fcf7e")
const LIME := Color("b4e05a")
const JAUNE_FRANC := Color("ecca35")
const ORANGE_FRANC := Color("f2933a")
const ROUGE_FRANC := Color("ff5d57")
const BLEU_FRANC := Color("4da3ff")
const VIOLET_FRANC := Color("a47cff")
const FOND_PUCE := Color("0b1517")
## Haut de la rangée des saisons (sous le titre et les onglets) et de la zone du terrain.
const Y_SAISONS := 118.0
const Y_ZONE := 180.0
const LARGEUR_PAGE := 2248.0
const LARGEUR_COTE := 640.0
const CLE_FENETRE := "plan_fenetre"
## « Tester un contrat » ouvert (ui/manager_planning.gd).
const CLE_ESSAI := "plan_essai"
## Sous cette largeur de fenêtre : terrain pleine largeur, liste du poste dans une petite fenêtre.
const LARGEUR_COMPACTE := 1600
const HAUTEUR_MIN := 1100.0

static func compact(app: Control) -> bool:
	return app.get_window().size.x < LARGEUR_COMPACTE

## Mode « Après le 1er juillet » : seulement sur la saison PROCHAINE ; l'état est gardé par l'interface (rien dans la carrière).
static func mode_juillet(state: Dictionary, decalage: int) -> bool:
	return decalage == 1 and int(state.get(CLE_MODE, 0)) == 1

static func basculer_mode(app: Control) -> void:
	app.management_ui.roster[CLE_MODE] = 0 if int(app.management_ui.roster.get(CLE_MODE, 0)) == 1 else 1
	app._render(false)

static func construire(page: Control, app: Control, bas: float) -> void:
	var state: Dictionary = app.management_ui.roster
	var decalage := clampi(int(state.get(CLE_SAISON, 0)), 0, 2)
	var proj := projection(app.model, decalage)
	var liste_ordres := ordres(proj)
	var doubles := titulaires_multiples(liste_ordres)
	# Petite fenêtre (1280, 1600) : toute commande de l'écran garde au moins 24 px de zone de clic.
	C.cibles_suivies(page)
	var juillet := mode_juillet(state, decalage)
	_entete(page, app, decalage, proj, liste_ordres, Y_SAISONS, juillet)
	# Poste par défaut : le premier qui perd un joueur cette saison-là, sinon le centre.
	var defaut := 8
	for k in liste_ordres.size():
		if not (liste_ordres[k].partis as Array).is_empty():
			defaut = k
			break
	var choisi := clampi(int(state.get(CLE_POSTE, defaut)), 0, POSTES.size() - 1)
	page.custom_minimum_size.y = HAUTEUR_MIN * C.density
	var corps := Corps.new()
	corps.name = "PlanCorps"
	corps.app = app
	corps.ordres_postes = liste_ordres
	corps.doubles = doubles
	corps.choisi = choisi
	corps.decalage = decalage
	corps.saison = int(proj.saison)
	corps.bas_defaut = bas
	corps.juillet = juillet
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(corps)
	corps.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	corps.demander()

## Terrain et colonne du poste, dessinés une fois la hauteur réelle de la page connue (ni défilement ni vide sous le
## terrain), et redessinés si elle change.
class Corps extends Control:
	var app: Control
	var ordres_postes: Array
	var doubles: Dictionary
	var choisi := 0
	var decalage := 0
	var saison := 0
	var bas_defaut := 0.0
	var bas_dessine := 0.0
	var juillet := false
	var demande := false

	func _notification(quoi: int) -> void:
		if quoi == NOTIFICATION_RESIZED and is_inside_tree() and not is_queued_for_deletion(): demander()

	func demander() -> void:
		if demande: return
		demande = true
		dessiner.call_deferred()

	func dessiner() -> void:
		demande = false
		if not is_instance_valid(app) or is_queued_for_deletion() or not is_inside_tree(): return
		var Plan: Script = load("res://ui/immersive08/planificateur.gd")
		var h := floorf(size.y / Plan.C.density) - 4.0
		if h < Plan.HAUTEUR_MIN - 4.0: h = bas_defaut
		if absf(h - bas_dessine) < 6.0: return
		bas_dessine = h
		for enfant: Node in get_children():
			remove_child(enfant)
			enfant.queue_free()
		if juillet:
			load("res://ui/immersive08/planificateur_juillet.gd").construire(self, app, Rect2(0, Plan.Y_ZONE, Plan.LARGEUR_PAGE, h - Plan.Y_ZONE))
			return
		var etroit: bool = Plan.compact(app)
		var largeur: float = Plan.LARGEUR_PAGE if etroit else Plan.LARGEUR_PAGE - Plan.LARGEUR_COTE - 18.0
		load("res://ui/immersive08/planificateur_terrain.gd").construire(self, app, ordres_postes, doubles, choisi, decalage, saison, Rect2(0, Plan.Y_ZONE, largeur, h - Plan.Y_ZONE), etroit)
		var Poste: Script = load("res://ui/immersive08/planificateur_poste.gd")
		if not etroit: Poste.colonne(self, app, ordres_postes[choisi], doubles, choisi, decalage, saison, Rect2(largeur + 18.0, Plan.Y_ZONE, Plan.LARGEUR_COTE, h - Plan.Y_ZONE))
		elif bool(app.management_ui.roster.get(Plan.CLE_FENETRE, false)): Poste.fenetre(self, app, ordres_postes[choisi], doubles, choisi, decalage, saison, h)
		Plan.essai(self, app, Rect2(0, Plan.Y_ZONE, largeur, h - Plan.Y_ZONE), h)

## Un clic applique tout de suite (règle de Léo du 23/11 : jamais de bouton Valider).
static func _changer(app: Control, cle: String, valeur: int) -> void:
	app.management_ui.roster[cle] = valeur
	app._render(false)

static func choisir_poste(app: Control, i: int) -> void:
	app.management_ui.roster[CLE_FENETRE] = compact(app)
	_changer(app, CLE_POSTE, i)

static func fermer_fenetre(app: Control) -> void:
	app.management_ui.roster[CLE_FENETRE] = false
	app._render(false)

static func _fiche(app: Control, id: String, section: String = "") -> void:
	if id.is_empty(): return
	app.selected_player = id
	app.navigation_controller.open_entity({"kind": "player", "id": id, "section": section})

## Clic sur un nom : fiche complète (joueur de l'effectif ou espoir du centre).
static func ouvrir_nom(app: Control, id: String, espoir: bool) -> void:
	if not espoir: _fiche(app, id)
	elif not app.navigation_controller.open_entity({"kind": "academy", "id": id}): app._navigate("Formation")

static func recruter(app: Control, o: Dictionary, i: int, decalage: int, saison: int) -> void:
	# La recherche s'appuie déjà sur les postes du Planificateur : chargement sans préchargement circulaire.
	load("res://ui/immersive08/recherche_ciblee.gd").demander_plan(app, i, _besoin_recrutement(o, decalage, saison))

static func nom_court(p: Dictionary) -> String:
	return PersonName.surname(str(p.get("name", ""))).to_upper()

## Anneau du visage : espoir vert, prolongation en négociation bleu, dernière année jaune, sinon rien.
static func couleur_anneau(e: Dictionary) -> Color:
	if bool(e.espoir): return VERT_FRANC
	if bool(e.nego): return BLEU_FRANC
	if bool(e.derniere): return JAUNE_FRANC
	return Color.TRANSPARENT

## Sens affiché à côté de la lettre (saisons à venir) : [signe, couleur]. « ▲ » / « ▼ » selon `ecart`, doublé quand la
## lettre estimée change d'au moins deux crans, « = » sans écart ; ["", …] si la note est inconnue.
static func sens(model: Dictionary, item: Dictionary, numeros: Array) -> Array:
	if float(item.actuelle) < 0.0 or float(item.note) < 0.0: return ["", Charte.IVOIRE_3]
	var signe := str(ecart(item)[0])
	if signe.is_empty(): return ["=", BLEU_FRANC]
	var apres := Notation.rang_lettre(lettre_poste(model, item.e.p, numeros, float(item.note), int(item.niveau)))
	var avant := Notation.rang_lettre(lettre_poste(model, item.e.p, numeros, float(item.actuelle), int(item.niveau)))
	if signe == "▲": return ["▲▲", VERT_FRANC] if apres - avant >= 2.0 else ["▲", LIME]
	return ["▼▼", ROUGE_FRANC] if avant - apres >= 2.0 else ["▼", ORANGE_FRANC]

static func _noms_postes(indices: Array, sauf: int) -> String:
	var noms: Array = []
	for k: int in indices:
		if k != sauf: noms.append(str(POSTES[k].nom))
	return ", ".join(noms)

## Signes d'un joueur au poste : [{t, c, aide, rond}] (▲ espoir, NÉGO, ⧗ dernière année, DÉP, pastille orange « 2 »).
static func signes(item: Dictionary, i: int, doubles: Dictionary) -> Array:
	var e: Dictionary = item.e
	var sortie: Array = []
	var id := str(e.p.get("id", ""))
	if doubles.has(id): sortie.append({"t": str((doubles[id] as Array).size()), "c": R.ORANGE, "aide": "Titulaire aussi · " + _noms_postes(doubles[id], i), "rond": true})
	if bool(e.espoir): sortie.append({"t": "▲", "c": R.VERT, "aide": "Espoir", "rond": false})
	elif bool(e.nego): sortie.append({"t": "NÉGO", "c": R.BLEU, "aide": "Prolongation en négociation", "rond": false})
	elif bool(e.derniere): sortie.append({"t": "⧗", "c": R.ORANGE, "aide": "Dernière année de contrat", "rond": false})
	if bool(item.depanne): sortie.append({"t": "DÉP", "c": Charte.IVOIRE_3, "aide": "Dépanne", "rond": false})
	return sortie

# ---------------------------------------------------------------- tester un contrat

static func fermer_essai(app: Control) -> void:
	app.management_ui.roster.erase(CLE_ESSAI)
	app._render(false)

## Bouton « Tester un contrat » dans le coin libre du terrain (rang des demis), et sa petite fenêtre : prolonger, recruter ou
## promouvoir pour voir, sans rien signer.
static func essai(page: Control, app: Control, terrain: Rect2, bas: float) -> void:
	var l := R.largeur("Tester un contrat", 20) + 2.0 + 24.0 + 29.0
	var pilule := R.pastille(page, terrain.end.x - l - 14.0, terrain.position.y + terrain.size.y / 2.0 + 40.0, "Tester un contrat", Charte.IVOIRE, "search", "PlanTester", 20)
	R.cliquable(pilule, func():
		app.management_ui.roster[CLE_ESSAI] = true
		app._render(false), "PlanTesterOuvrir", "Tester un contrat")
	if not bool(app.management_ui.roster.get(CLE_ESSAI, false)): return
	var voile := _bouton(page, Rect2(0, 0, LARGEUR_PAGE, bas), fermer_essai.bind(app), "PlanEssaiVoile", "", 22)
	var sombre := StyleBoxFlat.new()
	sombre.bg_color = Color(0, 0, 0, .6)
	sombre.set_corner_radius_all(C.px(22))
	for etat: String in ["normal", "hover", "pressed"]: voile.add_theme_stylebox_override(etat, sombre)
	voile.mouse_default_cursor_shape = Control.CURSOR_ARROW
	voile.accessibility_name = "Fermer"
	# Au-dessus des (i) des noms, dessinés devant leur page.
	voile.z_index = 20
	# Bords assez larges pour couvrir en entier les étiquettes de l'en-tête, pas à moitié.
	var zone := Rect2(40, 40, LARGEUR_PAGE - 80.0, minf(bas - 80.0, 1040.0))
	var cadre := D.rect(page, zone, Charte.FOND, 24, Color(Charte.DORE, .6))
	cadre.name = "PlanEssai"
	cadre.z_index = 20
	cadre.mouse_filter = Control.MOUSE_FILTER_STOP
	D.text(cadre, 32, 60, "TESTER UN CONTRAT", 36, Charte.IVOIRE, 800, zone.size.x - 160.0)
	var fermer := _bouton(cadre, Rect2(zone.size.x - 80, 18, 52, 52), fermer_essai.bind(app), "PlanEssaiFermer", "Fermer", 999)
	D.text(fermer, 26, 37, "✕", 30, Charte.IVOIRE, 800, 52, HORIZONTAL_ALIGNMENT_CENTER)
	var hote := Control.new()
	hote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(hote)
	D.place(hote, Rect2(32, 92, zone.size.x - 64.0, zone.size.y - 116.0))
	load("res://ui/manager_planning.gd").embed(app, hote)
	load("res://ui/petite_fenetre.gd").enregistrer(cadre, fermer_essai.bind(app))

# ---------------------------------------------------------------- rangée des saisons et des totaux

## « 2027-2028 » devient « 2027-28 ».
static func saison_courte(saison: int) -> String:
	var libelle := str(G.season_label(saison))
	var m := RegEx.create_from_string("^(\\d{4})-(\\d{2})(\\d{2})$").search(libelle)
	return m.get_string(1) + "-" + m.get_string(3) if m != null else libelle

static func _entete(page: Control, app: Control, decalage: int, proj: Dictionary, liste_ordres: Array, y: float, juillet := false) -> void:
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var x := 0.0
	for k in 3:
		var annees := saison_courte(saison + k)
		var lm := R.largeur(SAISONS[k], 19, 700)
		var l := lm + 8.0 + R.largeur(annees, 21, 800) + 34.0
		var actif := k == decalage
		var fond := D.rect(page, Rect2(x, y, l, 48), Charte.CREME if actif else Charte.PANNEAU, Charte.RAYON_PILULE, Color.TRANSPARENT if actif else Color(Charte.CREME, .14))
		fond.name = "PlanSaisonFond%d" % k
		D.text(fond, 17, 31, SAISONS[k], 19, Charte.ENCRE if actif else Charte.IVOIRE_2, 700, lm + 4)
		var t := D.text(fond, 17 + lm + 8, 32, annees, 21, Charte.ENCRE if actif else Charte.IVOIRE, 800, l - lm - 25)
		t.name = "PlanSaison%d" % k
		_bouton(page, Rect2(x, y, l, 48), _changer.bind(app, CLE_SAISON, k), "PlanSaisonOuvrir%d" % k, "Saison " + G.season_label(saison + k), 999)
		x += l + 8.0
	# Mode de la saison prochaine : le tableau de l'effectif après la bascule (les totaux d'ici ne s'y affichent pas : ses chiffres
	# sont ceux de l'alerte, lus sur le moteur).
	if decalage == 1:
		var libelle := "APRÈS LE 1ER JUILLET"
		var taille := 24
		var largeur := R.largeur(libelle, taille, 700) + 46.0
		var pilule := D.rect(page, Rect2(x + 14.0, y, largeur, 48), Charte.CREME if juillet else Charte.PANNEAU, Charte.RAYON_PILULE, Color.TRANSPARENT if juillet else Color(Charte.CREME, .14))
		pilule.name = "PlanModeJuilletFond"
		var etiquette := D.text(pilule, 23, 33, libelle, taille, Charte.ENCRE if juillet else Charte.IVOIRE_2, 700, largeur - 30.0)
		etiquette.name = "PlanModeJuillet"
		etiquette.tooltip_text = ""
		var bouton := _bouton(page, Rect2(x + 14.0, y, largeur, 48), basculer_mode.bind(app), "PlanModeJuilletOuvrir", "", 999)
		bouton.accessibility_name = "Après le 1er juillet" + (" · actif" if juillet else "")
		bouton.tooltip_text = ""
		x += largeur + 28.0
	if juillet: return
	# Totaux de la saison affichée : départs, dernière année, négociations, espoirs, postes courts.
	var vus := {}
	for o: Dictionary in liste_ordres:
		for item: Dictionary in o.liste:
			if bool(item.e.espoir): vus[str(item.e.p.get("id", ""))] = true
	var derniers: int = proj.presents.filter(func(e: Dictionary): return bool(e.derniere) and not bool(e.nego)).size()
	var negos: int = proj.presents.filter(func(e: Dictionary): return bool(e.nego)).size()
	var faibles := 0
	for o: Dictionary in liste_ordres:
		if profondeur(o) < int(o.titulaires) * 2: faibles += 1
	var contrats := func(): app.management_ui.roster.immersive_tab = 2; app._render(false)
	var tuiles := [
		{"v": proj.partis.size(), "l": "départs", "c": ROUGE_FRANC, "act": contrats, "id": "Departs", "aide": "Contrats"},
		{"v": derniers, "l": "dernière année", "c": JAUNE_FRANC, "act": contrats, "id": "Derniers", "aide": "Contrats"},
		{"v": negos, "l": "en négociation", "c": BLEU_FRANC, "act": contrats, "id": "Negos", "aide": "Contrats"},
		{"v": vus.size(), "l": "espoirs", "c": VERT_FRANC, "act": func(): app._navigate("Formation"), "id": "Espoirs", "aide": "Formation"},
		{"v": faibles, "l": "postes courts", "c": ORANGE_FRANC if faibles > 0 else VIOLET_FRANC, "act": func(): app._navigate("Recrutement"), "id": "Courts", "aide": "Recrutement"},
	]
	var fin: float = page.get_meta("plan_liens_x", page.LARGEUR)
	var largeurs: Array = tuiles.map(func(d: Dictionary) -> float: return 14.0 + R.largeur(str(d.v), 32, 800) + 12.0 + R.largeur(str(d.l).to_upper(), 17) + 18.0)
	var total := 0.0
	for l: float in largeurs: total += l
	var jeu := clampf((fin - x - 8.0 - total) / 4.0, 3.0, 8.0)
	var droite := fin
	for i in range(tuiles.size() - 1, -1, -1):
		var d: Dictionary = tuiles[i]
		var l: float = largeurs[i]
		var tuile := R.tuile(page, Rect2(droite - l, y, l, 48), str(d.v), str(d.l), d.c, "PlanTotal" + str(d.id), 32, true)
		R.cliquable(tuile, d.act, "PlanTotalOuvrir" + str(d.id), str(d.aide))
		droite -= l + jeu

static func _bouton(parent: Control, zone: Rect2, action: Callable, id: String, aide: String, rayon := 10) -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.tooltip_text = aide
	bouton.accessibility_name = aide
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(Charte.IVOIRE, {"normal": 0.0, "hover": .08, "pressed": .14, "focus": 0.0}[etat])
		s.set_corner_radius_all(maxi(2, C.px(rayon)))
		if etat == "focus":
			s.border_color = Charte.IVOIRE
			s.set_border_width_all(1)
		bouton.add_theme_stylebox_override(etat, s)
	parent.add_child(bouton)
	D.place(bouton, zone)
	bouton.pressed.connect(action)
	return bouton
