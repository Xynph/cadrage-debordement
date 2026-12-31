extends RefCounted
## Écran 02 · Création de carrière, le manager en quatre écrans successifs, maquette A « Plein stade » choisie par Léo le
## 07/12/2026 (captures/creation-manager-20261207/v2/A.html) :
## 1. « Qui es-tu ? » (Identité) : genre (Homme d'emblée), prénom, nom, naissance et âge, nationalité, club de cœur ;
## 2. « Ton visage » : les 8 visages du genre et de l'âge saisis (banque art/managers, ui/visage_manager.gd), « Ma photo »
##    (ui/visage_manager_photo.gd) et « Au hasard » ; on ne passe au parcours qu'avec un visage choisi ;
## 3. « Ton parcours » : passé, ancien poste (on clique sur le terrain, tout le groupe s'allume), diplôme en escalier,
##    ton rugby, caractère ;
## 4. « Ton personnage » (facultatif, maquette « Personnalisation » du 07/12/2026) : creation_personnage.gd.
## Stade du soir voilé en fond ; à gauche les choix, à droite le manager présenté comme un joueur à la télé : grand cadre
## (silhouette tant qu'aucun visage n'est choisi), prénom, NOM en Anton, et une fiche de 8 lignes qui ne montre que ce qui
## a été choisi. Un clic choisit ; le bouton doré avance, « ← » revient sans rien perdre (l'état reste dans management_ui).
## Mise en page sur la grille de la maquette : 120 × 63,5 unités sous la barre haute (1 unité = largeur / 120 en 16:9),
## jamais de texte sous 14 px. Les choix du parcours non faits gardent leur valeur par défaut, envoyée au moteur comme
## avant (champ `manager` de new_career, native/engine/identite-manager.cjs) ; rien n'est enregistré avant « Prendre les rênes ».
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Visage = preload("res://ui/visage_manager.gd")
const VisageAtelier = preload("res://ui/visage_atelier.gd")
const Identity = preload("res://ui/player_identity.gd")

const ETAT := "creation_manager"
const ETAPE := "creation_step"
## Écran de l'étape « toi » : identite → visage → parcours → personnage (07/12/2026 : l'écran unique était trop chargé).
const PAGE := "creation_toi"
## [écran, libellé du fil, nom du lien du fil, titre, bouton pour avancer]
const PAGES := [["identite", "Identité", "CreationStepIdentity", "QUI ES-TU ?", "Visage  →"],
	["visage", "Visage", "CreationStepFace", "TON VISAGE", "Ton passé  →"],
	["parcours", "Ton passé", "CreationStepPath", "D’OÙ VIENS-TU ?", "Ta fiche  →"],
	["personnage", "Ta fiche", "CreationStepPersona", "CE QUE TON PASSÉ CHANGE", "Choisir mon club  →"]]
## Chargé à la demande : il précharge ce script.
const PERSONNAGE := "res://ui/immersive08/creation_personnage.gd"
## Début de la carrière Monde (worker.cjs, identite-manager.cjs DEBUT_CARRIERE) : l'âge affiché est celui de ce jour.
const DEBUT := [2026, 7, 13]
const MOIS := ["Janvier", "Février", "Mars", "Avril", "Mai", "Juin", "Juillet", "Août", "Septembre", "Octobre", "Novembre", "Décembre"]
## [code moteur, drapeau, nom] : dix nations en pastilles (ordre de la maquette), les autres dans « + ».
const NATIONS := [["FRA", "fr", "France"], ["ENG", "gb-eng", "Angleterre"], ["IRL", "ie", "Irlande"], ["WAL", "gb-wls", "Pays de Galles"], ["SCO", "gb-sct", "Écosse"],
	["ITA", "it", "Italie"], ["RSA", "za", "Afrique du Sud"], ["NZL", "nz", "Nouvelle-Zélande"], ["AUS", "au", "Australie"], ["ARG", "ar", "Argentine"],
	["FIJ", "fj", "Fidji"], ["SAM", "ws", "Samoa"], ["TGA", "to", "Tonga"], ["JPN", "jp", "Japon"], ["GEO", "ge", "Géorgie"], ["ESP", "es", "Espagne"],
	["POR", "pt", "Portugal"], ["ROU", "ro", "Roumanie"], ["USA", "us", "États-Unis"], ["CAN", "ca", "Canada"]]
const NATIONS_PASTILLES := 10
## Championnat dont viennent les écussons en accès direct du club de cœur, selon la nationalité (sinon l'élite française).
const DIVISION_NATION := {"FRA": "elite", "ENG": "prem", "JPN": "jlo-d1", "IRL": "urc", "SCO": "urc", "WAL": "urc", "ITA": "urc", "RSA": "urc",
	"NZL": "srp", "AUS": "srp", "FIJ": "srp", "SAM": "srp", "TGA": "srp"}
const CLUBS_DIRECTS := 5
## [valeur, masculin, féminin, couleur] ; les trois premiers : passé de joueur (ancien poste demandé).
const PASSES := [["international", "International", "Internationale", Charte.CONFIANCE], ["pro", "Pro", "Pro", Charte.MORAL], ["amateur", "Amateur", "Amatrice", Charte.CONDITION],
	["formateur", "Formateur", "Formatrice", Charte.INTENSIF], ["preparateur", "Préparateur", "Préparatrice", Charte.REPOS], ["analyste", "Analyste", "Analyste", Charte.GRIS_VERT]]
## Postes du moteur (1 à 9) : [numéro, masculin, féminin].
const POSTES := [[1, "Pilier", "Pilière"], [2, "Talonneur", "Talonneuse"], [3, "2e ligne", "2e ligne"], [4, "3e ligne", "3e ligne"],
	[5, "Demi de mêlée", "Demi de mêlée"], [6, "Ouverture", "Ouverture"], [7, "Centre", "Centre"], [8, "Ailier", "Ailière"], [9, "Arrière", "Arrière"]]
## Terrain de l'ancien poste (on attaque vers la droite) : maillot → [x %, y %, poste du moteur].
const MAILLOTS := {1: [70, 32, 1], 2: [70, 50, 2], 3: [70, 68, 1], 4: [60, 42, 3], 5: [60, 58, 3], 6: [50, 24, 4], 7: [50, 76, 4], 8: [48, 50, 4],
	9: [38, 40, 5], 10: [30, 54, 6], 12: [23, 66, 7], 13: [18, 78, 7], 11: [28, 13, 8], 14: [11, 89, 8], 15: [9, 50, 9]}
## Maillot montré pour un poste choisi avant le terrain (carrière reprise sans numéro).
const MAILLOT_DU_POSTE := {1: 1, 2: 2, 3: 4, 4: 6, 5: 9, 6: 10, 7: 12, 8: 11, 9: 15}
## [valeur, nom, couleur] ; hauteurs de l'escalier en part de la place.
const DIPLOMES := [["initial", "Initial", Charte.GRIS_VERT], ["confirme", "Confirmé", Charte.REPOS], ["avance", "Avancé", Charte.CONDITION], ["elite", "Élite", Charte.CONFIANCE]]
const MARCHES := [.34, .54, .76, 1.0]
const RUGBY := [["conquete", "Conquête", Charte.INTENSIF], ["large", "Jeu large", Charte.MORAL], ["occupation", "Occupation", Charte.REPOS], ["equilibre", "Équilibre", Charte.GRIS_VERT]]
## [valeur, masculin, féminin, couleur]
const CARACTERES := [["calme", "Calme", "Calme", Charte.CONDITION], ["passionne", "Passionné", "Passionnée", Charte.PERTE], ["methodique", "Méthodique", "Méthodique", Charte.CONFIANCE], ["franc", "Franc", "Franche", Charte.INTENSIF]]
const NOM_VALIDE := "^[\\p{L}](?:[\\p{L}' ’-]{0,22}[\\p{L}])?$"
## Atelier du visage (07/12/2026) : catégorie ouverte, et réglages par catégorie : [clé, surtitre, valeurs] ; chaque
## valeur : [valeur ou null = comme sur la photo, libellé]. `bascule` : un second clic retire le réglage.
const CATEGORIE := "creation_visage_categorie"
const CATEGORIES := [["cheveux", "Cheveux", "tete"], ["barbe", "Barbe", "barbe"], ["yeux", "Yeux", "yeux"], ["tenue", "Tenue", "tenue"], ["accessoires", "Accessoires", "tete"]]
const GROUPES := {
	"cheveux": [["cheveux", "Coupe", [[null, "D'origine"], ["courte", "Courts"], ["carre", "Carré"], ["tondu", "Tondu"]]],
		["teinte", "Couleur", [[null, "D'origine"], ["blonds", "Blonds"], ["gris", "Gris"]]]],
	"barbe": [["barbe", "Style", [[null, "D'origine"], ["rase", "Rasé"], ["moustache", "Moustache"], ["bouc", "Bouc"]]],
		["barbeGrise", "Couleur", [[null, "D'origine"], [true, "Grise"]]]],
	"yeux": [["yeux", "", [[null, "D'origine"], ["bleus", "Bleus"], ["verts", "Verts"]]]],
	"tenue": [["tenue", "", [[null, "D'origine"], ["rouge", "Rouge"], ["bordeaux", "Bordeaux"], ["vert", "Vert"], ["noir", "Noir"]]]],
	"accessoires": [["lunettes", "bascule", [[true, "Lunettes"]]], ["casquette", "bascule", [[true, "Casquette"]]], ["micro", "bascule", [[true, "Micro"]]]],
}
## Fond voilé : stade du soir de la banque d'images.
const FOND := "stade-grand-interieur-plein-soir"
## Teintes de la maquette hors jetons : case vide de la fiche, fond d'une case de visage.
const POINTILLE := Color("3a4645")
const POINTILLE_TEXTE := Color("6b7774")
const FOND_VISAGE := Color("11191a")

## Pixels par unité de la grille (largeur / 120 en 16:9 ; 16 px en 1920).
static var U := 16.0
static var _polices: Dictionary = {}
static var _icones: Dictionary = {}

# ================================================================ état

## État de la fiche (management_ui) avec ses valeurs de départ : homme, 45 ans, France ; le parcours garde ses valeurs
## par défaut (envoyées au moteur si on n'y touche pas), montrées dans la fiche dès l'écran du parcours ouvert (`choix`).
static func etat(app: Control) -> Dictionary:
	if not app.management_ui.get(ETAT) is Dictionary:
		app.management_ui[ETAT] = {"genre": "h", "prenom": "", "nom": "", "jour": 1, "mois": 1, "annee": DEBUT[0] - 45,
			"nation": "FRA", "visage": "", "photo": "", "passe": "pro", "poste": 5, "diplome": "confirme", "rugby": "equilibre",
			"caractere": "calme", "club": -1, "maillot": 0, "choix": {}, "reglages": {}}
	return app.management_ui[ETAT]

static func feminin(e: Dictionary) -> bool:
	return str(e.get("genre", "")) == "f"

static func _accord(e: Dictionary, masculin: String, feminin_: String) -> String:
	return feminin_ if feminin(e) else masculin

static func jours_du_mois(annee: int, mois: int) -> int:
	if mois == 2: return 29 if (annee % 4 == 0 and annee % 100 != 0) or annee % 400 == 0 else 28
	return 30 if mois in [4, 6, 9, 11] else 31

## Âge révolu au début de la carrière.
static func age(e: Dictionary) -> int:
	var a := DEBUT[0] - int(e.annee)
	if DEBUT[1] < int(e.mois) or (DEBUT[1] == int(e.mois) and DEBUT[2] < int(e.jour)): a -= 1
	return a

## Date bornée : jour valide pour le mois, âge entre 30 et 69 ans au début de la carrière.
static func borner(e: Dictionary) -> void:
	e.annee = clampi(int(e.annee), DEBUT[0] - Visage.AGE_MAX - 1, DEBUT[0] - Visage.AGE_MIN)
	e.mois = clampi(int(e.mois), 1, 12)
	e.jour = clampi(int(e.jour), 1, jours_du_mois(int(e.annee), int(e.mois)))
	if age(e) > Visage.AGE_MAX:
		e.annee = DEBUT[0] - Visage.AGE_MAX - 1
		if age(e) > Visage.AGE_MAX: e.mois = DEBUT[1]; e.jour = DEBUT[2] + 1
	if age(e) < Visage.AGE_MIN:
		e.annee = DEBUT[0] - Visage.AGE_MIN
		if age(e) < Visage.AGE_MIN: e.mois = DEBUT[1]; e.jour = DEBUT[2]
	e.jour = clampi(int(e.jour), 1, jours_du_mois(int(e.annee), int(e.mois)))
	# Jamais un visage de la banque qui ne colle plus au genre ou à l'âge.
	if not str(e.visage).is_empty() and not Visage.convient(str(e.visage), str(e.genre), age(e)): e.visage = ""

## Photo importée et choisie : un visage de la banque cliqué ensuite la laisse dans sa case, re-sélectionnable.
static func photo_active(e: Dictionary) -> bool:
	return not str(e.photo).is_empty() and bool(e.get("photo_choisie", true))

static func passe_joueur(passe: String) -> bool:
	return passe in ["international", "pro", "amateur"]

static func nom_valide(texte: String) -> bool:
	return RegEx.create_from_string(NOM_VALIDE).search(texte) != null

static func complet(e: Dictionary) -> bool:
	return identite_ok(e) and (not str(e.visage).is_empty() or photo_active(e))

## Fiche complète et textes du « Personnage » acceptables : le club peut se choisir.
static func pret(e: Dictionary) -> bool:
	return complet(e) and load(PERSONNAGE).valide(e)

## Ce choix du parcours (passe, poste, diplome, rugby, caractere) a-t-il été fait à l'écran ?
static func choisi(e: Dictionary, cle: String) -> bool:
	return e.get("choix", {}) is Dictionary and (e.get("choix", {}) as Dictionary).has(cle)

## Champ `manager` de new_career ; {} tant que la fiche n'est pas complète (création comme avant).
static func payload(app: Control) -> Dictionary:
	if not app.management_ui.get(ETAT) is Dictionary: return {}
	var e: Dictionary = app.management_ui[ETAT]
	borner(e)
	if not complet(e): return {}
	var visage := {"type": "banque", "id": str(e.visage)}
	var regles := reglages(e, str(e.visage))
	if not regles.is_empty(): visage["reglages"] = regles
	if photo_active(e):
		# Photo importée : le visage de repli (fichier absent) est celui choisi, sinon le premier de la tranche.
		var repli := str(e.visage) if not str(e.visage).is_empty() else Visage.visages(str(e.genre), Visage.tranche(age(e)))[0]
		visage = {"type": "photo", "id": repli, "fichier": str(e.photo)}
	var fiche := {"genre": str(e.genre), "prenom": str(e.prenom).strip_edges(), "nom": str(e.nom).strip_edges(),
		"naissance": "%04d-%02d-%02d" % [int(e.annee), int(e.mois), int(e.jour)], "nation": str(e.nation), "visage": visage,
		"passe": str(e.passe), "poste": int(e.poste) if passe_joueur(str(e.passe)) else null, "diplome": str(e.diplome),
		"rugby": str(e.rugby), "caractere": str(e.caractere), "clubCoeur": int(e.club) if int(e.club) >= 0 else null}
	# Écran « Personnage » jamais touché : pas de clé, carrière écrite comme avant.
	if bool(e.get("perso_touche", false)): fiche["personnage"] = load(PERSONNAGE).donnees(e)
	return fiche

## Réglages de l'atelier retenus pour ce visage de la banque ({} = la photo telle quelle) : chaque visage garde les siens.
static func reglages(e: Dictionary, id: String) -> Dictionary:
	var tous: Variant = e.get("reglages", {})
	if id.is_empty() or not tous is Dictionary or not (tous as Dictionary).get(id) is Dictionary: return {}
	return VisageAtelier.normaliser(id, tous[id])

## Portrait d'un visage de la banque avec ses réglages.
static func portrait_banque(e: Dictionary, id: String) -> Texture2D:
	return VisageAtelier.texture(id, Visage.banque(id), reglages(e, id))

## Un clic dans l'atelier : le réglage s'applique tout de suite.
static func regler(app: Control, cle: String, valeur: Variant) -> void:
	var e := etat(app)
	var id := str(e.visage)
	if id.is_empty() or photo_active(e): return
	if not e.get("reglages") is Dictionary: e.reglages = {}
	(e.reglages as Dictionary)[id] = VisageAtelier.choisir(id, reglages(e, id), cle, valeur)
	app._render(false)

## Texture du visage choisi (photo importée, sinon banque) ; null sans visage.
static func texture(e: Dictionary) -> Texture2D:
	if photo_active(e):
		var tex := Visage.photo(str(e.photo))
		if tex != null: return tex
	return portrait_banque(e, str(e.visage)) if not str(e.visage).is_empty() else null

static func _changer(app: Control, cle: String, valeur: Variant) -> void:
	var e := etat(app)
	e[cle] = valeur
	if cle in ["passe", "diplome", "rugby", "caractere"]: _marquer(e, cle)
	if cle == "club": e.club_vu = true
	if cle == "passe" and passe_joueur(str(valeur)) and int(e.poste) < 1: e.poste = 5
	borner(e)
	app._render(false)

static func _marquer(e: Dictionary, cle: String) -> void:
	if not e.get("choix") is Dictionary: e.choix = {}
	(e.choix as Dictionary)[cle] = true

## Maillot cliqué sur le terrain : le poste du moteur est celui de son groupe.
static func choisir_maillot(app: Control, numero: int) -> void:
	var e := etat(app)
	if not MAILLOTS.has(numero) or not passe_joueur(str(e.passe)): return
	e.maillot = numero
	e.poste = int(MAILLOTS[numero][2])
	_marquer(e, "poste")
	app._render(false)

## Maillot affiché pour le poste choisi (celui cliqué, sinon le premier du groupe).
static func maillot(e: Dictionary) -> int:
	var n := int(e.get("maillot", 0))
	if MAILLOTS.has(n) and int(MAILLOTS[n][2]) == int(e.poste): return n
	return int(MAILLOT_DU_POSTE.get(int(e.poste), 0))

static func nom_poste(e: Dictionary, poste: int) -> String:
	for p: Array in POSTES:
		if int(p[0]) == poste: return _accord(e, p[1], p[2])
	return ""

## « Au hasard » : un visage de la banque tiré parmi ceux du genre et de l'âge (côté écran, jamais le hasard du jeu) ;
## une photo importée reste dans sa case.
static func au_hasard(app: Control) -> void:
	var e := etat(app)
	if not str(e.genre) in ["f", "h"]: return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var choix := Visage.visages(str(e.genre), Visage.tranche(age(e)))
	e.visage = choix[rng.randi_range(0, choix.size() - 1)]
	e.photo_choisie = false
	app._render(false)

# ---------------------------------------------------------------- écrans successifs

## Genre, prénom et nom valides : l'écran « Visage » s'ouvre.
static func identite_ok(e: Dictionary) -> bool:
	return str(e.genre) in ["f", "h"] and nom_valide(str(e.prenom)) and nom_valide(str(e.nom))

## Rang d'un écran dans PAGES (-1 : inconnu).
static func rang(p: String) -> int:
	for k in PAGES.size():
		if PAGES[k][0] == p: return k
	return -1

## Écran de l'étape en cours (identite, visage, parcours, personnage).
static func page(app: Control) -> String:
	var p := str(app.management_ui.get(PAGE, "identite"))
	return p if rang(p) >= 0 else "identite"

static func accessible(e: Dictionary, p: String) -> bool:
	match p:
		"identite": return true
		"visage": return identite_ok(e)
		"club": return pret(e)
	return complet(e)

## L'écran peut-il passer au suivant ?
static func page_ok(e: Dictionary, p: String) -> bool:
	if p == "identite": return identite_ok(e)
	return pret(e) if p == "personnage" else complet(e)

## Ce qui retient le bouton doré, en une phrase ("" quand l'écran est prêt).
static func manque(e: Dictionary, p: String) -> String:
	if page_ok(e, p): return ""
	if p == "personnage" and complet(e): return "Surnom et ville : lettres, tiret ou apostrophe."
	if not identite_ok(e):
		var prenom := str(e.prenom).strip_edges()
		var nom := str(e.nom).strip_edges()
		if prenom.is_empty() and nom.is_empty(): return "Il manque ton prénom et ton nom."
		if prenom.is_empty(): return "Il manque ton prénom."
		if nom.is_empty(): return "Il manque ton nom."
		return "Prénom et nom : lettres, tiret ou apostrophe." if str(e.genre) in ["f", "h"] else "Homme ou femme ? Choisis en haut."
	return "Choisis un visage, ou ta photo."

static func aller(app: Control, p: String) -> void:
	if not accessible(etat(app), p): return
	app.management_ui[ETAPE] = "toi"
	app.management_ui[PAGE] = p
	app._render()

static func suivant(app: Control) -> void:
	var e := etat(app)
	var p := page(app)
	if not page_ok(e, p): return
	match p:
		"identite": aller(app, "visage")
		"visage": aller(app, "parcours")
		"parcours": aller(app, "personnage")
		_:
			app.management_ui[ETAPE] = "club"
			app._render()

## « 5 Club » du fil : seulement une fois la fiche complète.
static func aller_club(app: Control) -> void:
	if not pret(etat(app)): return
	app.management_ui[ETAPE] = "club"
	app._render()

static func precedent(app: Control) -> void:
	match page(app):
		"visage": aller(app, "identite")
		"parcours": aller(app, "visage")
		"personnage": aller(app, "parcours")

# ================================================================ mesures et briques

static func _r(unites: float) -> float:
	return unites * U

static func _ri(unites: float) -> int:
	return roundi(unites * U)

## Corps de texte : jamais sous 14 px.
static func _fs(unites: float) -> int:
	return maxi(14, roundi(unites * U))

## Police avec un espacement de lettres (capitales des surtitres, pilules, fil) ; `graisse` pour DM Sans.
static func _police(base: Font, espace_em: float, taille: int, graisse: int = 0) -> Font:
	var px := roundi(espace_em * taille)
	if px == 0 and graisse == 0: return base
	var cle := "%s:%d:%d" % [base.resource_path, px, graisse]
	if not _polices.has(cle):
		var f := FontVariation.new()
		f.base_font = base
		f.spacing_glyph = px
		if graisse > 0: f.variation_opentype = {Charte.TAG_GRAISSE: graisse}
		_polices[cle] = f
	return _polices[cle]

static func _t(texte: String, unites: float, couleur: Color, police: Font, espace := 0.0) -> Label:
	var l := Label.new()
	l.text = texte
	var taille := _fs(unites)
	l.add_theme_font_override("font", _police(police, espace, taille))
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

## Surtitre d'une section : capitales Barlow ExtraBold, gris-vert, espacées.
static func _sur(texte: String) -> Label:
	return _t(texte.to_upper(), .95, Charte.GRIS_VERT, Charte.TITRE_EXTRA, .09)

static func _boite(fond: Color, rayon: float, bord: Color = Color.TRANSPARENT, epaisseur: int = 1, marge_x: float = 0.0, marge_y: float = 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.draw_center = fond.a > 0.0
	s.set_corner_radius_all(999 if rayon >= 99.0 else _ri(rayon))
	if bord.a > 0.0:
		s.border_color = bord
		s.set_border_width_all(epaisseur)
	s.content_margin_left = _r(marge_x); s.content_margin_right = _r(marge_x)
	s.content_margin_top = _r(marge_y); s.content_margin_bottom = _r(marge_y)
	s.anti_aliasing = true
	return s

## Icône dessinée (SVG 24 × 24 de la maquette) à la taille voulue.
static func _icone(trace: String, couleur: Color, cote: int, epaisseur := 2.0) -> Texture2D:
	var cle := "%s|%s|%d" % [trace, couleur.to_html(), cote]
	if _icones.has(cle): return _icones[cle]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24" fill="none" stroke="#%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [cote, cote, couleur.to_html(false), str(epaisseur), trace]
	var image := Image.new()
	var tex: Texture2D = null
	if image.load_svg_from_string(svg) == OK: tex = ImageTexture.create_from_image(image)
	_icones[cle] = tex
	return tex

const TRACE_DE := '<rect x="3" y="3" width="18" height="18" rx="4"/><circle cx="8" cy="8" r="1.3"/><circle cx="16" cy="16" r="1.3"/><circle cx="12" cy="12" r="1.3"/><circle cx="16" cy="8" r="1.3"/><circle cx="8" cy="16" r="1.3"/>'
const TRACE_PHOTO := '<rect x="3" y="5" width="18" height="15" rx="3"/><circle cx="12" cy="12.5" r="3.6"/><path d="M8 5l1.5-2h5L16 5"/>'
const TRACE_COCHE := '<path d="M5 12.5l4.2 4.2L19 7"/>'

static func _icone_rect(tex: Texture2D, cote: float, nom: String = "Icone") -> TextureRect:
	var r := TextureRect.new()
	r.name = nom
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(cote, cote)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func _drapeau(code: String, hauteur: float) -> TextureRect:
	var r := TextureRect.new()
	r.name = "Drapeau"
	r.texture = Identity.flag_texture(code)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(hauteur * 1.4, hauteur)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func _nation(code: String) -> Array:
	for n: Array in NATIONS:
		if n[0] == code: return n
	return NATIONS[0]

## Gabarits des pilules : [hauteur, corps, marge horizontale] en unités.
const PILULES := {"g": [3.2, 1.35, 1.6], "n": [2.6, 1.15, 1.15], "p": [2.15, .98, .9]}

## Pilule de choix (clic direct). Neutre : crème une fois choisie ; colorée (`couleur`) : teinte pleine une fois choisie.
static func _pil(texte: String, actif: bool, couleur: Variant, action: Callable, id: String, gabarit := "n", icone: Texture2D = null) -> Button:
	var dims: Array = PILULES[gabarit]
	var b := Button.new()
	b.name = id
	b.text = texte.to_upper()
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = texte
	var taille := _fs(dims[1])
	b.add_theme_font_override("font", _police(Charte.TITRE_GRAS, .03, taille))
	b.add_theme_font_size_override("font_size", taille)
	_habiller(b, actif, couleur, dims)
	b.custom_minimum_size.y = maxf(25.0, _r(dims[0]))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.clip_text = false
	b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if icone != null:
		b.icon = icone
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", _ri(1.45))
		b.add_theme_constant_override("h_separation", _ri(.5))
	b.set_meta("choisi", actif)
	b.pressed.connect(action)
	return b

## Habille une pilule (bouton ou menu) : fond, contour, encre, survol et focus.
static func _habiller(b: Button, actif: bool, couleur: Variant, dims: Array) -> void:
	var colore := couleur is Color
	var c: Color = couleur if colore else Charte.CREME
	var fond: Color = c if actif else (Charte.PANNEAU.lerp(c, .12) if colore else Charte.PANNEAU_2)
	var bord: Color = c if actif else (Color(c, .55) if colore else Charte.FILET)
	var encre: Color = Charte.ENCRE if actif else (c if colore else Charte.CREME)
	for look in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var f := fond.lerp(Charte.CREME, .1) if look == "hover" and not actif else fond
		b.add_theme_stylebox_override(look, _boite(f, 99, bord, 1, dims[2], 0))
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 99, Charte.OR, 2))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(k, encre)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color", "icon_disabled_color"]:
		b.add_theme_color_override(k, Color.WHITE)

## Menu déroulant en pilule (« + » des nations, valeurs des pas de la naissance) : sans flèche.
static func _menu(items: Array, choisi_: int, action: Callable, id: String) -> OptionButton:
	var o := OptionButton.new()
	o.name = id
	for t in items: o.add_item(str(t))
	o.select(clampi(choisi_, -1, items.size() - 1))
	o.focus_mode = Control.FOCUS_ALL
	o.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	o.add_theme_icon_override("arrow", ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8)))
	o.add_theme_constant_override("arrow_margin", 0)
	o.clip_text = false
	o.fit_to_longest_item = false
	o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var popup := o.get_popup()
	popup.add_theme_font_override("font", Charte.TITRE_GRAS)
	popup.add_theme_font_size_override("font_size", _fs(1.1))
	popup.add_theme_font_override("font_separator", Charte.TITRE_EXTRA)
	popup.add_theme_font_size_override("font_separator_size", _fs(.95))
	o.item_selected.connect(action)
	return o

## Bouton doré : le seul aplat doré de l'écran (avancer).
static func _bouton_or(texte: String, action: Callable, id: String, actif: bool) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte.to_upper()
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.disabled = not actif
	var taille := _fs(1.6)
	b.add_theme_font_override("font", _police(Charte.TITRE_EXTRA, .03, taille))
	b.add_theme_font_size_override("font_size", taille)
	for look in ["normal", "hover", "pressed", "disabled"]:
		var fond: Color = Charte.PANNEAU_3 if look == "disabled" else (Charte.OR_VIF if look == "hover" else Charte.OR)
		b.add_theme_stylebox_override(look, _boite(fond, 99, Color.TRANSPARENT, 1, 2.6, 0))
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 99, Charte.CREME, 2))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, Color("1a1408"))
	b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	b.custom_minimum_size.y = _r(3.6)
	b.clip_text = false
	b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	b.pressed.connect(action)
	return b

## Bouton de retour (pilule panneau, gris).
static func _retour(texte: String, action: Callable, id: String) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte.to_upper()
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var taille := _fs(1.05)
	b.add_theme_font_override("font", _police(Charte.TITRE_GRAS, .03, taille))
	b.add_theme_font_size_override("font_size", taille)
	for look in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(look, _boite(Charte.PANNEAU_2 if look == "hover" else Charte.PANNEAU, 99, Color.TRANSPARENT, 1, 1.3, 0))
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 99, Charte.OR, 2))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, Charte.GRIS_VERT)
	b.custom_minimum_size.y = _r(2.8)
	b.pressed.connect(action)
	return b

## Panneau de la charte (noir panneau, rayon 18, ombre) posé sur la scène.
static func _panneau(id: String, opacite: float, marge_x: float, marge_y: float) -> PanelContainer:
	var cadre := PanelContainer.new()
	cadre.name = id
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(_boite(Color(Charte.PANNEAU, opacite), 1.125, Color.TRANSPARENT, 1, marge_x, marge_y), Charte.RAYON_PANNEAU))
	return cadre

## Place un contrôle sur la grille de la scène (unités, sous la barre haute) ; `ancre` « droite » ou « gauche » : largeur
## du contenu, collée à ce bord du rectangle.
static func _poser(scene: Control, c: Control, x: float, y: float, l: float, h: float, ancre := "") -> Control:
	c.set_meta("unites", Rect2(x, y, l, h))
	if not ancre.is_empty(): c.set_meta("ancre", ancre)
	scene.add_child(c)
	return c

## Section d'un panneau : surtitre puis contenu (PanelContainer transparent « CreationRow… », contenu dans le VBox).
static func _section(parent: Node, id: String, titre: String) -> VBoxContainer:
	var ligne := PanelContainer.new()
	ligne.name = id
	ligne.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	parent.add_child(ligne)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", _ri(.75))
	ligne.add_child(col)
	if not titre.is_empty(): col.add_child(_sur(titre))
	return col

static func _ressort(parent: Node) -> void:
	var r := Control.new()
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)

# ================================================================ page

static func build(app: Control) -> Control:
	var screen: Vector2i = app.get_window().size
	C.configure(screen.y, screen.x)
	U = 21.3333 * C.density
	var e := etat(app)
	borner(e)
	var scene := Scene.new()
	scene.name = "CarnetCreation"
	scene.u = U
	scene.set_meta("creation_club_step", true)
	scene.set_meta("creation_identite_step", true)
	C.fill(scene, true)
	var installed: Array = app.pack_manager.installed("creation")
	var preferred: String = app.pack_manager.selected_id("creation")
	var pack_label := "Jeu de base"
	for pack: Dictionary in installed:
		if str(pack.get("id", "")) == preferred: pack_label = load("res://ui/pack_views.gd").titre_personnalisation(app, preferred, "creation")
	var p := page(app)
	if not accessible(e, p):
		p = "identite"
		app.management_ui[PAGE] = p
	var index := rang(p)
	scene.set_meta("creation_ctx", {"etape": "toi", "page": p, "selected": {}, "teams": [], "preferred": preferred, "pack_name": pack_label})
	scene.theme = load("res://ui/immersive08/legacy_style.gd").theme(C.IVORY)
	_fond(scene)
	var titre := _t(str(PAGES[index][3]), 3.6, Charte.CREME, Charte.TITRE_FICHE, .01)
	titre.name = "CreationIdentityTitle"
	_poser(scene, titre, 2.5, 1.7, 60, 5.0)
	# Gauche : les choix de l'écran ; droite : le manager (cadre, nom) et sa fiche. « Personnage » : aperçu à gauche.
	match p:
		"identite": _page_identite(app, scene, e)
		"visage": _page_visage(app, scene, e)
		"parcours": load("res://ui/immersive08/proto_manager_passe.gd").passe(app, scene, e)
		_: load("res://ui/immersive08/proto_manager_passe.gd").fiche(app, scene, e)
	if p in ["identite", "visage"]: _manager(app, scene, e, p)
	if index > 0:
		_poser(scene, _retour("←  " + str(PAGES[index - 1][1]), func(): precedent(app), "CreationIdentityBack"), 66.5, 54.8, 30, 2.8, "gauche")
	var go := _bouton_or(str(PAGES[index][4]), func(): suivant(app), "CreationIdentityNext", page_ok(e, p))
	_poser(scene, go, 80, 54.4, 37.5, 3.6, "droite")
	var mot := _t(manque(e, p), 1.05, Charte.IVOIRE_2, Charte.TITRE_GRAS)
	mot.name = "CreationIdentityMissing"
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poser(scene, mot, 80, 52.7, 37.5, 1.6)
	return scene

## Droite des trois premiers écrans : grand cadre, nom, fiche (ou atelier du visage).
static func _manager(app: Control, scene: Control, e: Dictionary, p: String) -> void:
	var cote := Control.new()
	cote.name = "CreationSheet"
	cote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poser(scene, cote, 66.5, 3.6, 51, 54.4)
	_cadre(scene, e, p)
	# Écran « Visage », visage de la banque choisi : l'atelier prend la place de la fiche, et le nom reste sous le portrait.
	var atelier := p == "visage" and not categories(e).is_empty()
	if atelier: _atelier(app, scene, e)
	else: _fiche(app, scene, e)
	_nom(app, scene, e, p, atelier)

## Stade du soir en plein cadre, voilé d'ardoise à gauche et de noir en bas (maquette A).
static func _fond(scene: Control) -> void:
	var photo := C.photo(FOND, Vector2.ZERO, true, .4)
	photo.name = "CreationStadium"
	photo.tooltip_text = ""
	photo.set_meta("plein", true)
	scene.add_child(photo)
	for sens in [[Vector2(0, .5), Vector2(1, .5), [[0.0, .94], [.48, .86], [.70, .5], [1.0, .62]], Charte.ARDOISE],
			[Vector2(.5, 1), Vector2(.5, 0), [[0.0, .8], [.4, 0.0], [1.0, 0.0]], Charte.PANNEAU]]:
		var degrade := Gradient.new()
		var arrets: Array = sens[2]
		degrade.offsets = PackedFloat32Array(arrets.map(func(a: Array) -> float: return a[0]))
		degrade.colors = PackedColorArray(arrets.map(func(a: Array) -> Color: return Color(sens[3], a[1])))
		var tex := GradientTexture2D.new()
		tex.gradient = degrade
		tex.width = 256; tex.height = 256
		tex.fill_from = sens[0]; tex.fill_to = sens[1]
		var voile := TextureRect.new()
		voile.name = "CreationStadiumVeil"
		voile.texture = tex
		voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		voile.stretch_mode = TextureRect.STRETCH_SCALE
		voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		voile.set_meta("plein", true)
		scene.add_child(voile)

## Grille de la maquette : enfants placés en unités (meta « unites »), boîte 120 × 63,5 centrée ; « plein » : tout le cadre.
class Scene extends Container:
	var u := 16.0
	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN: return
		var boite := Vector2(120.0, 63.5) * u
		var origine := ((size - boite) / 2.0).max(Vector2.ZERO)
		for n in get_children():
			var c := n as Control
			if c == null: continue
			if c.has_meta("plein"):
				fit_child_in_rect(c, Rect2(Vector2.ZERO, size))
				continue
			if not c.has_meta("unites"): continue
			var r: Rect2 = c.get_meta("unites")
			var rect := Rect2(origine + r.position * u, r.size * u)
			var ancre := str(c.get_meta("ancre", ""))
			if not ancre.is_empty():
				var l := minf(c.get_combined_minimum_size().x, rect.size.x)
				if ancre == "droite": rect.position.x = rect.end.x - l
				rect.size.x = l
			fit_child_in_rect(c, rect)
	func _get_minimum_size() -> Vector2:
		return Vector2.ZERO

# ---------------------------------------------------------------- 1 · identité

static func _page_identite(app: Control, scene: Control, e: Dictionary) -> void:
	var cadre := _panneau("CreationSheetFields", .93, 2.6, 2.0)
	_poser(scene, cadre, 2.5, 7, 62, 51)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	# Tu es.
	var genre := HBoxContainer.new()
	genre.add_theme_constant_override("separation", _ri(.5))
	_section(col, "CreationRowGender", "Tu es").add_child(genre)
	for g in [["h", "Homme"], ["f", "Femme"]]:
		var valeur: String = g[0]
		genre.add_child(_pil(g[1], str(e.genre) == valeur, null, func(): _changer(app, "genre", valeur), "CreationGenre_" + valeur, "g"))
	_ressort(col)
	# Prénom et nom.
	var noms := _section(col, "CreationRowName", "")
	var duo := HBoxContainer.new()
	duo.add_theme_constant_override("separation", _ri(1.5))
	noms.add_child(duo)
	for champ in [["prenom", "Prénom", "CreationFirstName"], ["nom", "Nom", "CreationLastName"]]:
		var bloc := VBoxContainer.new()
		bloc.add_theme_constant_override("separation", _ri(.75))
		bloc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bloc.add_child(_sur(champ[1]))
		bloc.add_child(_champ(app, champ[0], champ[2]))
		duo.add_child(bloc)
	_ressort(col)
	# Naissance et âge.
	var naissance := HBoxContainer.new()
	naissance.add_theme_constant_override("separation", _ri(.75))
	_section(col, "CreationRowBirth", "Naissance").add_child(naissance)
	var jours: Array = []
	for j in jours_du_mois(int(e.annee), int(e.mois)): jours.append(str(j + 1))
	naissance.add_child(_pas(jours, int(e.jour) - 1, func(k: int): _changer(app, "jour", k + 1), "CreationBirthDay", 4.4))
	naissance.add_child(_pas(MOIS, int(e.mois) - 1, func(k: int): _changer(app, "mois", k + 1), "CreationBirthMonth", 8.0))
	var annees: Array = []
	var premiere := DEBUT[0] - Visage.AGE_MAX - 1
	for a in range(premiere, DEBUT[0] - Visage.AGE_MIN + 1): annees.append(str(a))
	naissance.add_child(_pas(annees, int(e.annee) - premiere, func(k: int): _changer(app, "annee", premiere + k), "CreationBirthYear", 5.6))
	var ecart := Control.new()
	ecart.custom_minimum_size.x = _r(.6)
	naissance.add_child(ecart)
	# « 45 ANS » : les deux mots sur la même ligne de base.
	var age_boite := HBoxContainer.new()
	age_boite.add_theme_constant_override("separation", _ri(.375))
	age_boite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	naissance.add_child(age_boite)
	var age_l := _t(str(age(e)), 3.0, Charte.CREME, Charte.TITRE_FICHE)
	age_l.name = "CreationAge"
	age_l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	age_boite.add_child(age_l)
	var ans := _t("ANS", 1.2, Charte.GRIS_VERT, Charte.TITRE_GRAS, .04)
	var decale := MarginContainer.new()
	decale.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decale.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var police_age: Font = age_l.get_theme_font("font")
	var police_ans: Font = ans.get_theme_font("font")
	decale.add_theme_constant_override("margin_top", maxi(0, roundi(police_age.get_ascent(age_l.get_theme_font_size("font_size")) - police_ans.get_ascent(ans.get_theme_font_size("font_size")))))
	decale.add_child(ans)
	age_boite.add_child(decale)
	_ressort(col)
	# Nationalité : dix pastilles, les autres dans « + ».
	var nations := HFlowContainer.new()
	nations.add_theme_constant_override("h_separation", _ri(.5))
	nations.add_theme_constant_override("v_separation", _ri(.5))
	_section(col, "CreationRowNation", "Nationalité").add_child(nations)
	for k in NATIONS_PASTILLES:
		var n: Array = NATIONS[k]
		var code: String = n[0]
		nations.add_child(_pil(n[2], str(e.nation) == code, null, func(): _changer(app, "nation", code), "CreationNation_" + code, "n", Identity.flag_texture(n[1])))
	nations.add_child(_autres_nations(app, e))
	_ressort(col)
	# Club de cœur (facultatif) : quelques écussons, « Aucun », tous les clubs.
	var ecus := HBoxContainer.new()
	ecus.name = "CreationHeartClubs"
	ecus.add_theme_constant_override("separation", _ri(.375))
	_section(col, "CreationRowHeartClub", "Club de cœur").add_child(ecus)
	_clubs_de_coeur(app, ecus, e)

static func _champ(app: Control, cle: String, id: String) -> LineEdit:
	var e := etat(app)
	var champ := LineEdit.new()
	champ.name = id
	champ.text = str(e[cle])
	champ.max_length = 24
	champ.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var taille := _fs(1.55)
	champ.add_theme_font_override("font", _police(Charte.TEXTE, 0, taille, 600))
	champ.add_theme_font_size_override("font_size", taille)
	champ.custom_minimum_size.y = _r(3.4)
	champ.accessibility_name = "Prénom" if cle == "prenom" else "Nom"
	_style_champ(champ, true)
	champ.text_changed.connect(func(texte: String):
		etat(app)[cle] = texte
		_style_champ(champ, texte.is_empty() or nom_valide(texte.strip_edges()))
		_rafraichir(app))
	return champ

static func _style_champ(champ: LineEdit, valide: bool) -> void:
	champ.add_theme_stylebox_override("normal", _boite(Charte.PANNEAU_3, 99, Charte.FILET if valide else Charte.PERTE, 1 if valide else 2, 1.3, 0))
	champ.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 99, Charte.OR if valide else Charte.PERTE, 2))
	champ.add_theme_color_override("font_color", Charte.CREME)
	champ.add_theme_color_override("caret_color", Charte.OR)

## Pas de la naissance : « ‹ valeur › » ; la valeur ouvre la liste entière (toute date atteignable en deux clics).
static func _pas(items: Array, choisi_: int, action: Callable, id: String, largeur: float) -> PanelContainer:
	var cadre := PanelContainer.new()
	cadre.name = id + "Pas"
	cadre.add_theme_stylebox_override("panel", _boite(Charte.PANNEAU_3, 99, Charte.FILET))
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 0)
	cadre.add_child(r)
	var taille_fleche := _fs(1.5)
	var fleches: Array[Button] = []
	for sens in [-1, 1]:
		var f := Button.new()
		f.name = id + ("Prev" if sens < 0 else "Next")
		f.text = "‹" if sens < 0 else "›"
		f.focus_mode = Control.FOCUS_ALL
		f.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		f.accessibility_name = ("Précédent" if sens < 0 else "Suivant")
		f.add_theme_font_override("font", Charte.TITRE_EXTRA)
		f.add_theme_font_size_override("font_size", taille_fleche)
		for look in ["normal", "pressed", "disabled", "hover_pressed"]: f.add_theme_stylebox_override(look, StyleBoxEmpty.new())
		f.add_theme_stylebox_override("hover", _boite(Charte.PANNEAU_2, 99))
		f.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 99, Charte.OR, 2))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: f.add_theme_color_override(k, Charte.GRIS_VERT)
		f.add_theme_color_override("font_disabled_color", Color(Charte.GRIS_VERT, .3))
		f.custom_minimum_size = Vector2(_r(2.8), _r(3.4))
		var cible: int = choisi_ + int(sens)
		f.disabled = cible < 0 or cible >= items.size()
		f.pressed.connect(func(): action.call(cible))
		fleches.append(f)
	var o := _menu(items, choisi_, action, id)
	var taille := _fs(1.6)
	o.add_theme_font_override("font", Charte.TITRE_GRAS)
	o.add_theme_font_size_override("font_size", taille)
	o.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for look in ["normal", "pressed", "disabled", "hover_pressed"]: o.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	o.add_theme_stylebox_override("hover", _boite(Charte.PANNEAU_2, .4))
	o.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, .4, Charte.OR, 2))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: o.add_theme_color_override(k, Charte.CREME)
	var plus_long := 0.0
	for t in items: plus_long = maxf(plus_long, Charte.TITRE_GRAS.get_string_size(str(t), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x)
	o.custom_minimum_size = Vector2(maxf(_r(largeur), plus_long + _r(.4)), _r(3.4))
	r.add_child(fleches[0])
	r.add_child(o)
	r.add_child(fleches[1])
	return cadre

## « + » des nations : les dix autres ; la nation choisie dedans s'y affiche, drapeau compris, en crème.
static func _autres_nations(app: Control, e: Dictionary) -> OptionButton:
	var autres: Array = ["+ %d" % (NATIONS.size() - NATIONS_PASTILLES)]
	var choisi_ := 0
	for k in range(NATIONS_PASTILLES, NATIONS.size()):
		autres.append(str(NATIONS[k][2]).to_upper())
		if str(e.nation) == NATIONS[k][0]: choisi_ = autres.size() - 1
	var o := _menu(autres, choisi_, func(k: int):
		if k > 0: _changer(app, "nation", NATIONS[NATIONS_PASTILLES + k - 1][0]), "CreationNationOther")
	var dims: Array = PILULES["n"]
	var taille := _fs(dims[1])
	o.add_theme_font_override("font", _police(Charte.TITRE_GRAS, .03, taille))
	o.add_theme_font_size_override("font_size", taille)
	_habiller(o, choisi_ > 0, null, dims)
	o.custom_minimum_size.y = maxf(25.0, _r(dims[0]))
	o.add_theme_constant_override("icon_max_width", _ri(1.45))
	o.add_theme_constant_override("h_separation", _ri(.5))
	o.set_meta("choisi", choisi_ > 0)
	for k in range(1, autres.size()):
		o.set_item_icon(k, Identity.flag_texture(NATIONS[NATIONS_PASTILLES + k - 1][1]))
	return o

## Clubs jouables du jeu, rangés par championnat (ordre du catalogue) puis par nom.
static func _clubs(app: Control) -> Array:
	return app.pack_manager.creation_catalogue().filter(func(c: Dictionary): return c.get("playable", true))

## Cinq écussons en accès direct : les plus forts du championnat de la nationalité ; le club choisi ailleurs passe devant.
static func clubs_directs(clubs: Array, e: Dictionary) -> Array:
	var Canvas: GDScript = load("res://ui/immersive08/creation_canvas.gd")
	var division := str(DIVISION_NATION.get(str(e.nation), "elite"))
	var vivier := clubs.filter(func(c: Dictionary): return str(c.get("division", "")) == division)
	if vivier.size() < CLUBS_DIRECTS: vivier = clubs.filter(func(c: Dictionary): return str(c.get("division", "")) == "elite")
	if vivier.size() < CLUBS_DIRECTS: vivier = clubs.duplicate()
	vivier.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var na: float = Canvas._niveau(a)
		var nb: float = Canvas._niveau(b)
		return na > nb if na != nb else G.club_name(a) < G.club_name(b))
	var directs := vivier.slice(0, CLUBS_DIRECTS)
	if int(e.club) >= 0 and not directs.any(func(c: Dictionary): return int(c.id) == int(e.club)):
		var lui := clubs.filter(func(c: Dictionary): return int(c.id) == int(e.club))
		if not lui.is_empty():
			if directs.size() >= CLUBS_DIRECTS: directs.pop_back()
			directs.push_front(lui[0])
	return directs

static func _clubs_de_coeur(app: Control, ecus: HBoxContainer, e: Dictionary) -> void:
	var clubs := _clubs(app)
	for club: Dictionary in clubs_directs(clubs, e):
		var id := int(club.id)
		var ecusson := G.crest(club, _ri(3.6))
		ecusson.custom_minimum_size = Vector2(_r(3.6), _r(3.6))
		ecus.add_child(_case_club(G.club_name(club), int(e.club) == id, ecusson, func(): _changer(app, "club", id), "CreationHeartClub_%d" % id))
	var aucun := PanelContainer.new()
	aucun.add_theme_stylebox_override("panel", _boite(Color.TRANSPARENT, .6, POINTILLE, 2))
	aucun.custom_minimum_size = Vector2(_r(3.2), _r(3.6))
	var tiret := _t("—", 1.5, Charte.IVOIRE_3, Charte.TITRE_EXTRA)
	tiret.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aucun.add_child(tiret)
	ecus.add_child(_case_club("Aucun", int(e.club) < 0 and bool(e.get("club_vu", false)), aucun, func(): _changer(app, "club", -1), "CreationHeartClub_none"))
	ecus.add_child(_tous_les_clubs(app, clubs, e))

## Case d'écusson : écusson centré, nom en capitales dessous (deux lignes au plus) ; choisie : fond et contour crème.
static func _case_club(nom: String, actif: bool, visuel: Control, action: Callable, id: String, b: Button = null) -> Button:
	if b == null:
		b = Button.new()
		b.pressed.connect(action)
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = nom
	b.set_meta("choisi", actif)
	var fond: Color = Charte.PANNEAU_3 if actif else Color.TRANSPARENT
	for look in ["normal", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(look, _boite(fond, .75, Charte.CREME if actif else Color.TRANSPARENT, 2))
	b.add_theme_stylebox_override("hover", _boite(Charte.PANNEAU_3 if actif else Charte.PANNEAU_2, .75, Charte.CREME if actif else Color.TRANSPARENT, 2))
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, .75, Charte.OR, 2))
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.add_theme_constant_override("margin_top", _ri(.75))
	marge.add_theme_constant_override("margin_bottom", _ri(.5))
	marge.add_theme_constant_override("margin_left", _ri(.25))
	marge.add_theme_constant_override("margin_right", _ri(.25))
	b.add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", _ri(.5))
	marge.add_child(col)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(visuel)
	visuel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(centre)
	var l := _t(nom.to_upper(), .92, Charte.CREME if actif else Charte.GRIS_VERT, Charte.TITRE_GRAS, .02)
	l.name = "Nom"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("line_spacing", -_ri(.15))
	col.add_child(l)
	var police: Font = l.get_theme_font("font")
	var corps := l.get_theme_font_size("font_size")
	var ligne := police.get_height(corps)
	# Nom entier, jamais « … » : deux lignes d'ordinaire, trois si le nom l'exige (14 px à 1280).
	var largeur := _r(7.6) - 2.0 * _ri(.3)
	var lignes := clampi(roundi(police.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, largeur, corps).y / ligne), 2, 3)
	l.max_lines_visible = lignes
	b.custom_minimum_size = Vector2(_r(7.6), _r(.7 + 3.6 + .45 + .55) + ligne * lignes + 4.0)
	return b

## « Tous les clubs » : la liste entière du jeu, rangée par championnat.
static func _tous_les_clubs(app: Control, clubs: Array, e: Dictionary) -> OptionButton:
	var Entry: GDScript = load("res://ui/entry_screens.gd")
	var o := OptionButton.new()
	o.add_theme_icon_override("arrow", ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8)))
	o.fit_to_longest_item = false
	var popup := o.get_popup()
	popup.add_theme_font_override("font", Charte.TITRE_GRAS)
	popup.add_theme_font_size_override("font_size", _fs(1.1))
	popup.add_theme_font_override("font_separator", Charte.TITRE_EXTRA)
	popup.add_theme_font_size_override("font_separator_size", _fs(.95))
	var divisions: Array = []
	for c: Dictionary in clubs:
		if not str(c.get("division", "")) in divisions: divisions.append(str(c.get("division", "")))
	for d: String in divisions:
		var membres := clubs.filter(func(c: Dictionary): return str(c.get("division", "")) == d)
		membres.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return G.club_name(a) < G.club_name(b))
		var identite: Dictionary = Entry._competition_identity(app, d)
		o.add_separator(str(identite.get("name", d)).to_upper())
		for c: Dictionary in membres: o.add_item(G.club_name(c), int(c.id))
	o.select(-1)
	o.item_selected.connect(func(k: int): _changer(app, "club", o.get_item_id(k)))
	var boite := PanelContainer.new()
	boite.add_theme_stylebox_override("panel", _boite(Charte.PANNEAU_3, .6, Charte.FILET, 1))
	boite.custom_minimum_size = Vector2(_r(3.2), _r(3.6))
	var plus := _t("+%d" % maxi(0, clubs.size() - CLUBS_DIRECTS), 1.1, Charte.CREME, Charte.TITRE_EXTRA)
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boite.add_child(plus)
	return _case_club("Tous les clubs", false, boite, Callable(), "CreationHeartClub", o) as OptionButton

# ---------------------------------------------------------------- 2 · visage

## Écran « Visage » : « Ma photo » puis les 8 visages du genre et de l'âge saisis, en grandes cases ; « Au hasard ».
static func _page_visage(app: Control, scene: Control, e: Dictionary) -> void:
	var cadre := _panneau("CreationFaces", .93, 2.2, 1.8)
	_poser(scene, cadre, 2.5, 7, 62, 51)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", _ri(1.5))
	cadre.add_child(col)
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", _ri(.5))
	col.add_child(tete)
	var tranche := Visage.tranche(age(e))
	var quoi := _sur("%s · %d-%d ans" % [_accord(e, "Homme", "Femme"), tranche, tranche + 9])
	quoi.name = "CreationFacesWhat"
	tete.add_child(quoi)
	tete.add_child(C.fill(Control.new()))
	tete.add_child(_pil("Au hasard", false, null, func(): au_hasard(app), "CreationIdentityRandom", "p", _icone(TRACE_DE, Charte.CREME, _ri(1.15) * 2)))
	var grille := GrilleVisages.new()
	grille.name = "CreationFacesGrid"
	grille.ecart = _r(.7)
	C.fill(grille, true)
	col.add_child(grille)
	# Case « Ma photo » : disponible quels que soient le genre et l'âge ; une photo gardée se choisit de nouveau d'un clic.
	var photo := Visage.photo(str(e.photo)) if not str(e.photo).is_empty() else null
	var importer := _case(photo, photo != null and photo_active(e), func(): _cliquer_photo(app), "CreationFaceImport", "Ma photo")
	if photo == null:
		importer.add_theme_stylebox_override("normal", _boite(Charte.PANNEAU_3, .375))
		var centre := CenterContainer.new()
		centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		importer.add_child(centre)
		centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pile := VBoxContainer.new()
		pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.add_theme_constant_override("separation", _ri(.5))
		centre.add_child(pile)
		var icone := _icone_rect(_icone(TRACE_PHOTO, Charte.GRIS_VERT, _ri(3.2) * 2, 1.8), _r(3.2))
		icone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pile.add_child(icone)
		var l := _t("MA PHOTO", 1.0, Charte.GRIS_VERT, Charte.TITRE_GRAS, .05)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pile.add_child(l)
	else:
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", _boite(Color(Charte.PANNEAU, .8), 99, Color.TRANSPARENT, 1, .4, .3))
		badge.add_child(_icone_rect(_icone(TRACE_PHOTO, Charte.CREME, _ri(1.4) * 2, 1.8), _r(1.4)))
		importer.add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		badge.offset_left = _r(.5); badge.offset_top = -_r(2.7)
	grille.add_child(importer)
	for id: String in Visage.visages(str(e.genre), tranche):
		var visage_id := id
		grille.add_child(_case(portrait_banque(e, id), str(e.visage) == id and not photo_active(e), func(): _choisir_visage(app, visage_id), "CreationFace_" + id, id))

static func _choisir_visage(app: Control, id: String) -> void:
	var e := etat(app)
	e.visage = id
	e.photo_choisie = false
	app._render(false)

static func _cliquer_photo(app: Control) -> void:
	var e := etat(app)
	if not str(e.photo).is_empty() and not photo_active(e) and Visage.photo(str(e.photo)) != null:
		e.photo_choisie = true
		app._render(false)
		return
	_importer(app)

static func _importer(app: Control) -> void:
	load("res://ui/visage_manager_photo.gd").choisir(app, func(fichier: String):
		if fichier.is_empty() or not app.is_inside_tree(): return
		var e := etat(app)
		e.photo = fichier
		e.photo_choisie = true
		app._render(false))

## Case de la grille : visage recadré aux coins arrondis ; choisi : contour crème et coche crème en haut à droite.
static func _case(tex: Texture2D, choisi_: bool, action: Callable, id: String, libelle: String) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = libelle
	b.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	b.add_theme_stylebox_override("normal", _boite(FOND_VISAGE, .375))
	b.add_theme_stylebox_override("hover", _boite(Charte.PANNEAU_2, .375))
	b.add_theme_stylebox_override("pressed", _boite(Charte.PANNEAU_2, .375))
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, .375, Charte.OR, 3))
	b.set_meta("choisi", choisi_)
	if tex != null:
		var face := Visage.vue(tex, "Face")
		b.add_child(face)
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var survol := Panel.new()
	survol.name = "Survol"
	survol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	survol.visible = false
	survol.add_theme_stylebox_override("panel", _boite(Color.TRANSPARENT, .375, Color(Charte.CREME, .4), maxi(2, _ri(.15))))
	b.add_child(survol)
	survol.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.mouse_entered.connect(func(): survol.visible = not choisi_)
	b.mouse_exited.connect(func(): survol.visible = false)
	if choisi_:
		var cadre := Panel.new()
		cadre.name = "Choisi"
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_theme_stylebox_override("panel", _boite(Color.TRANSPARENT, .375, Charte.CREME, maxi(2, _ri(.28))))
		b.add_child(cadre)
		cadre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var coche := Panel.new()
		coche.name = "Coche"
		coche.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coche.add_theme_stylebox_override("panel", _boite(Charte.CREME, 99))
		b.add_child(coche)
		var cote := _r(1.9)
		coche.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		coche.offset_left = -cote - _r(.5); coche.offset_right = -_r(.5)
		coche.offset_top = _r(.5); coche.offset_bottom = _r(.5) + cote
		var icone := _icone_rect(_icone(TRACE_COCHE, Charte.ENCRE, roundi(cote) * 2, 2.8), cote * .8)
		coche.add_child(icone)
		icone.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		icone.offset_left = -cote * .4; icone.offset_right = cote * .4
		icone.offset_top = -cote * .4; icone.offset_bottom = cote * .4
	b.pressed.connect(action)
	return b

## Grille qui remplit sa place sans jamais déborder : `colonnes` × `lignes` cases au rapport `rapport` (largeur / hauteur),
## centrées.
class GrilleVisages extends Container:
	var colonnes := 3
	var lignes := 3
	var ecart := 12.0
	var rapport := 1.09
	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN: return
		var cases := get_children().filter(func(n: Node): return n is Control and (n as Control).visible)
		if cases.is_empty(): return
		var h := floorf((size.y - ecart * (lignes - 1)) / lignes)
		var l := floorf((size.x - ecart * (colonnes - 1)) / colonnes)
		h = minf(h, floorf(l / rapport))
		l = floorf(h * rapport)
		var largeur := l * colonnes + ecart * (colonnes - 1)
		var hauteur := h * lignes + ecart * (lignes - 1)
		var depart := Vector2((size.x - largeur) / 2.0, (size.y - hauteur) / 2.0)
		for i in cases.size():
			fit_child_in_rect(cases[i], Rect2(depart + Vector2(i % colonnes, i / colonnes) * Vector2(l + ecart, h + ecart), Vector2(l, h)))
	func _get_minimum_size() -> Vector2:
		return Vector2(60, 60)

# ---------------------------------------------------------------- 3 · parcours

static func _page_parcours(app: Control, scene: Control, e: Dictionary) -> void:
	# Les valeurs enregistrées par défaut sont présélectionnées dès l'ouverture du parcours, et lues dans la fiche.
	for cle in ["passe", "poste", "diplome", "rugby", "caractere"]: _marquer(e, cle)
	var cadre := _panneau("CreationSheetFields", .93, 2.6, 2.0)
	_poser(scene, cadre, 2.5, 7, 62, 51)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	# Passé : joueur puis technicien.
	var passe := _section(col, "CreationRowPast", "Passé")
	var passe_vu := choisi(e, "passe")
	for groupe in [[_accord(e, "Joueur", "Joueuse"), 0, 3], [_accord(e, "Technicien", "Technicienne"), 3, 6]]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", _ri(.5))
		passe.add_child(r)
		var l := _t(str(groupe[0]).to_upper(), .95, Charte.IVOIRE_3, Charte.TITRE_GRAS, .07)
		l.name = "CreationPastGroup%d" % int(groupe[1])
		l.custom_minimum_size.x = _r(8.4 if feminin(e) else 7.4)
		r.add_child(l)
		for k in range(groupe[1], groupe[2]):
			var p: Array = PASSES[k]
			var valeur: String = p[0]
			r.add_child(_pil(_accord(e, p[1], p[2]), passe_vu and str(e.passe) == valeur, p[3], func(): _changer(app, "passe", valeur), "CreationPast_" + valeur))
	_ressort(col)
	# Ancien poste (terrain) et diplôme (escalier).
	var duo_cadre := _section(col, "CreationRowPosition", "")
	var duo := HBoxContainer.new()
	duo.add_theme_constant_override("separation", _ri(2.2))
	duo_cadre.add_child(duo)
	var gauche := VBoxContainer.new()
	gauche.add_theme_constant_override("separation", _ri(.75))
	# Nom du poste choisi en tête du terrain (sur le terrain, il recouvrait les maillots voisins du 9).
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", _ri(.5))
	tete.add_child(_sur("Ancien poste"))
	tete.add_child(C.fill(Control.new()))
	if passe_joueur(str(e.passe)):
		var nom_l := _t(nom_poste(e, int(e.poste)).to_upper(), .95, Charte.CREME, Charte.TITRE_EXTRA, .06)
		nom_l.name = "CreationPositionName"
		tete.add_child(nom_l)
	gauche.add_child(tete)
	gauche.add_child(_terrain(app, e))
	duo.add_child(gauche)
	var droite := VBoxContainer.new()
	droite.add_theme_constant_override("separation", _ri(.75))
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	droite.add_child(_sur("Diplôme"))
	droite.add_child(_escalier(app, e))
	duo.add_child(droite)
	_ressort(col)
	# Ton rugby, caractère.
	for bloc in [["CreationRowRugby", "Ton rugby", "rugby", RUGBY, "CreationRugby_"], ["CreationRowCharacter", "Caractère", "caractere", CARACTERES, "CreationCharacter_"]]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", _ri(.5))
		_section(col, bloc[0], bloc[1]).add_child(r)
		var cle: String = bloc[2]
		var vu := choisi(e, cle)
		for d: Array in bloc[3]:
			var valeur: String = d[0]
			var texte: String = _accord(e, d[1], d[2]) if d.size() > 3 else d[1]
			r.add_child(_pil(texte, vu and str(e[cle]) == valeur, d[d.size() - 1], func(): _changer(app, cle, valeur), str(bloc[4]) + valeur))
		if cle == "rugby": _ressort(col)

## Terrain de l'ancien poste : les 15 maillots ; un clic choisit, tout le groupe du poste s'allume.
static func _terrain(app: Control, e: Dictionary) -> Control:
	var terrain := Panel.new()
	terrain.name = "CreationPositionField"
	terrain.custom_minimum_size = Vector2(_r(28), _r(21))
	terrain.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	terrain.add_theme_stylebox_override("panel", _boite(Charte.PELOUSE, .75))
	var joueur := passe_joueur(str(e.passe))
	if not joueur: terrain.modulate = Color(1, 1, 1, .38)
	var bandes := Bandes.new()
	bandes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	terrain.add_child(bandes)
	bandes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vu := choisi(e, "poste") and joueur
	var choisi_n := maillot(e) if vu else 0
	for numero: int in MAILLOTS:
		var info: Array = MAILLOTS[numero]
		var actif := numero == choisi_n
		var groupe := vu and int(info[2]) == int(e.poste)
		var d := _r(2.9 if actif else 2.5)
		var b := Button.new()
		b.name = "CreationJersey_%d" % numero
		b.text = str(numero)
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.accessibility_name = "%d · %s" % [numero, nom_poste(e, int(info[2]))]
		b.disabled = not joueur
		var taille := _fs(1.35 if actif else 1.15)
		b.add_theme_font_override("font", Charte.TITRE_EXTRA)
		b.add_theme_font_size_override("font_size", taille)
		var fond: Color = Charte.CREME if actif else (Charte.VERT_FRANC if groupe else Color(Charte.PANNEAU, .55))
		var bord: Color = Charte.CREME if actif else (Charte.VERT_CLAIR if groupe else Color(Charte.CREME, .55))
		for look in ["normal", "pressed", "disabled", "hover_pressed"]: b.add_theme_stylebox_override(look, _boite(fond, 99, bord, 2))
		b.add_theme_stylebox_override("hover", _boite(fond.lerp(Charte.CREME, .15) if not actif else fond, 99, Charte.CREME, 2))
		b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 99, Charte.OR, 2))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]: b.add_theme_color_override(k, Charte.ENCRE if actif else Charte.CREME)
		b.set_meta("choisi", actif)
		b.set_meta("groupe", groupe)
		var n := numero
		b.pressed.connect(func(): choisir_maillot(app, n))
		terrain.add_child(b)
		b.anchor_left = info[0] / 100.0; b.anchor_right = b.anchor_left
		b.anchor_top = info[1] / 100.0; b.anchor_bottom = b.anchor_top
		b.offset_left = -d / 2.0; b.offset_right = d / 2.0
		b.offset_top = -d / 2.0; b.offset_bottom = d / 2.0
		b.custom_minimum_size = Vector2(d, d)
	return terrain

## Bandes de pelouse et lignes (en-but, 22, médiane) du terrain de l'ancien poste.
class Bandes extends Control:
	func _draw() -> void:
		var l := size.x / 10.0
		for i in range(1, 10, 2): draw_rect(Rect2(i * l, 0, l, size.y), Charte.PELOUSE_2)
		var blanc := Color(Charte.CREME, .32)
		draw_rect(Rect2(size.x * .92 - 1, 0, 2, size.y), blanc)
		draw_rect(Rect2(size.x * .64, 0, 1, size.y), Color(blanc, blanc.a * .6))
		draw_rect(Rect2(size.x * .04, 0, 2, size.y), blanc)

## Escalier du diplôme : quatre marches de plus en plus hautes ; un clic choisit, les marches d'en dessous se teintent.
static func _escalier(app: Control, e: Dictionary) -> Control:
	var escalier := Escalier.new()
	escalier.name = "CreationDiplomaStairs"
	escalier.ecart = _r(.5)
	escalier.size_flags_vertical = Control.SIZE_EXPAND_FILL
	escalier.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vu := choisi(e, "diplome")
	var rang := -1
	for k in DIPLOMES.size():
		if vu and DIPLOMES[k][0] == str(e.diplome): rang = k
	var teinte: Color = DIPLOMES[rang][2] if rang >= 0 else Charte.GRIS_VERT
	for k in DIPLOMES.size():
		var d: Array = DIPLOMES[k]
		var valeur: String = d[0]
		var etat_ := "on" if k == rang else ("av" if k < rang else "")
		var fond: Color = teinte if etat_ == "on" else (Charte.PANNEAU_2.lerp(teinte, .3) if etat_ == "av" else Charte.PANNEAU_3)
		var b := Button.new()
		b.name = "CreationDiploma_" + valeur
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.accessibility_name = "Niveau %d · %s" % [k + 1, d[1]]
		b.set_meta("hauteur", MARCHES[k])
		b.set_meta("choisi", etat_ == "on")
		for look in ["normal", "pressed", "hover_pressed"]:
			var s := _boite(fond, .375)
			s.corner_radius_bottom_left = 0; s.corner_radius_bottom_right = 0
			b.add_theme_stylebox_override(look, s)
		var survol := _boite(fond.lerp(Charte.CREME, .08), .375)
		survol.corner_radius_bottom_left = 0; survol.corner_radius_bottom_right = 0
		b.add_theme_stylebox_override("hover", survol)
		b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, .375, Charte.OR, 2))
		b.pressed.connect(func(): _changer(app, "diplome", valeur))
		var marge := MarginContainer.new()
		marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for bord in ["left", "right"]: marge.add_theme_constant_override("margin_" + bord, _ri(.5))
		for bord in ["top", "bottom"]: marge.add_theme_constant_override("margin_" + bord, _ri(.5))
		b.add_child(marge)
		marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pile := VBoxContainer.new()
		pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.alignment = BoxContainer.ALIGNMENT_END
		pile.add_theme_constant_override("separation", _ri(.25))
		marge.add_child(pile)
		var encre: Color = Charte.ENCRE if etat_ == "on" else (Charte.CREME if etat_ == "av" else Charte.GRIS_VERT)
		var niv := _t("NIV. %d" % (k + 1), .8, Charte.ENCRE if etat_ == "on" else Charte.IVOIRE_3, Charte.TITRE_GRAS, .06)
		niv.name = "Niveau"
		pile.add_child(niv)
		var nom := _t(str(d[1]).to_upper(), 1.15, encre, Charte.TITRE_EXTRA, .03)
		nom.name = "Nom"
		pile.add_child(nom)
		escalier.add_child(b)
	return escalier

class Escalier extends Container:
	var ecart := 8.0
	func _notification(what: int) -> void:
		if what != NOTIFICATION_SORT_CHILDREN: return
		var marches := get_children().filter(func(n: Node): return n is Control)
		if marches.is_empty(): return
		var l := (size.x - ecart * (marches.size() - 1)) / marches.size()
		for i in marches.size():
			var h := maxf(size.y * float((marches[i] as Control).get_meta("hauteur", 1.0)), _bas(marches[i]))
			fit_child_in_rect(marches[i], Rect2(i * (l + ecart), size.y - h, l, h))
	func _bas(c: Control) -> float:
		return c.get_child(0).get_combined_minimum_size().y if c.get_child_count() > 0 else 0.0
	func _get_minimum_size() -> Vector2:
		var h := 0.0
		for c in get_children():
			if c is Control: h = maxf(h, _bas(c) / float((c as Control).get_meta("hauteur", 1.0)))
		return Vector2(0, h)

# ---------------------------------------------------------------- droite : cadre, nom, fiche

## Grand cadre du visage : le visage choisi, sinon une silhouette dans un cadre à coins (aucune photo avant le choix).
static func _cadre(scene: Control, e: Dictionary, p: String) -> void:
	var ombre := Panel.new()
	ombre.name = "CreationIdentityPortraitShadow"
	ombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ombre.add_theme_stylebox_override("panel", Charte.ombrer(_boite(Charte.PANNEAU, .75), Charte.RAYON_CARTE))
	_poser(scene, ombre, 66.5, 3.6, 26, 32.5)
	var tex := texture(e)
	var portrait := Panel.new()
	portrait.name = "CreationIdentityPortrait"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	portrait.add_theme_stylebox_override("panel", _boite(Charte.PANNEAU_3 if tex != null else Charte.PANNEAU, .75))
	_poser(scene, portrait, 66.5, 3.6, 26, 32.5)
	if tex != null:
		var face := Visage.vue(tex, "Face")
		portrait.add_child(face)
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	var halo := TextureRect.new()
	halo.name = "Halo"
	var degrade := Gradient.new()
	degrade.offsets = PackedFloat32Array([0.0, 1.0])
	degrade.colors = PackedColorArray([Color(Charte.CREME, .08), Color(Charte.CREME, 0.0)])
	var g := GradientTexture2D.new()
	g.gradient = degrade
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(.5, .35); g.fill_to = Vector2(.5, 1.05)
	halo.texture = g
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_SCALE
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.add_child(halo)
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var silhouette := Silhouette.new()
	silhouette.name = "CreationFaceSilhouette"
	silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.add_child(silhouette)
	silhouette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	silhouette.offset_left = _r(3); silhouette.offset_right = -_r(3); silhouette.offset_top = _r(5)
	var coins := Coins.new()
	coins.name = "CreationFaceCorners"
	coins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coins.u = U
	portrait.add_child(coins)
	coins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if p == "identite":
		var badge := PanelContainer.new()
		badge.name = "CreationFaceBadge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", _boite(Color(Charte.PANNEAU, .8), 99, Color.TRANSPARENT, 1, .9, .45))
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", _ri(.5))
		badge.add_child(r)
		r.add_child(_pastille_numero("2", Charte.PANNEAU_3, Charte.GRIS_VERT))
		r.add_child(_t("VISAGE", 1.0, Charte.GRIS_VERT, Charte.TITRE_EXTRA, .08))
		portrait.add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
		badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
		badge.offset_bottom = -_r(1.6); badge.offset_top = -_r(1.6)

static func _pastille_numero(texte: String, fond: Color, encre: Color) -> PanelContainer:
	var rond := PanelContainer.new()
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.add_theme_stylebox_override("panel", _boite(fond, 99))
	rond.custom_minimum_size = Vector2(_r(1.4), _r(1.4))
	rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := _t(texte, .85, encre, Charte.TITRE_EXTRA)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rond.add_child(l)
	return rond

## Silhouette de la maquette (tête et épaules, gris-vert 20 %), calée en bas.
class Silhouette extends Control:
	func _draw() -> void:
		var s := minf(size.x / 100.0, size.y / 120.0)
		var o := Vector2((size.x - 100.0 * s) / 2.0, size.y - 120.0 * s)
		var teinte := Color(Charte.GRIS_VERT, .2)
		draw_circle(o + Vector2(50, 46) * s, 21.0 * s, teinte, true, -1.0, true)
		var points := PackedVector2Array()
		var courbes := [[Vector2(8, 120), Vector2(10, 90), Vector2(26, 76), Vector2(50, 76)], [Vector2(50, 76), Vector2(74, 76), Vector2(90, 90), Vector2(92, 120)]]
		for c: Array in courbes:
			for i in 25:
				var t := i / 24.0
				var a: Vector2 = c[0].lerp(c[1], t); var b: Vector2 = c[1].lerp(c[2], t); var d: Vector2 = c[2].lerp(c[3], t)
				points.append(o + a.lerp(b, t).lerp(b.lerp(d, t), t) * s)
		draw_colored_polygon(points, teinte)

## Quatre coins de cadre (crème 45 %), arrondis.
class Coins extends Control:
	var u := 16.0
	func _draw() -> void:
		var marge := 1.1 * u
		var long := 2.2 * u
		var rayon := .5 * u
		var teinte := Color(Charte.CREME, .45)
		var ep := maxf(2.0, .19 * u)
		for coin in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var sx := 1.0 if coin.x == 0 else -1.0
			var sy := 1.0 if coin.y == 0 else -1.0
			var p := Vector2(marge if coin.x == 0 else size.x - marge, marge if coin.y == 0 else size.y - marge)
			var points := PackedVector2Array([p + Vector2(0, sy * long)])
			var centre := p + Vector2(sx * rayon, sy * rayon)
			for i in 9:
				var angle := PI / 2.0 * i / 8.0
				points.append(centre + Vector2(-sx * cos(angle), -sy * sin(angle)) * rayon)
			points.append(p + Vector2(sx * long, 0))
			draw_polyline(points, teinte, ep, true)

## Prénom, NOM en grand (Anton, réduit pour tenir), puis la ligne d'infos (drapeau, naissance ou nation, âge, club ou passé).
static func _nom(app: Control, scene: Control, e: Dictionary, p: String, etroit := false) -> void:
	var col := VBoxContainer.new()
	col.name = "CreationIdentityName"
	col.add_theme_constant_override("separation", -_ri(.6))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poser(scene, col, 66.5, 37.6, 26 if etroit else 51, 16)
	var prenom := _t(str(e.prenom).strip_edges(), 2.2, Charte.GRIS_VERT, Charte.TITRE_GRAS, .02)
	prenom.name = "CreationIdentityFirst"
	prenom.clip_text = true
	prenom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(prenom)
	var nom := _t(str(e.nom).strip_edges().to_upper(), 6.4, Charte.CREME, Charte.TITRE_FICHE, .01)
	nom.name = "CreationIdentityLast"
	nom.add_theme_constant_override("line_spacing", 0)
	if etroit: nom.set_meta("largeur", 25.5)
	col.add_child(nom)
	_ajuster_nom(nom)
	var ligne := HBoxContainer.new()
	ligne.name = "CreationIdentityLine"
	ligne.add_theme_constant_override("separation", _ri(1))
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(ligne)
	var nation := _nation(str(e.nation))
	ligne.add_child(_drapeau(nation[1], _r(1.2)))
	var parts: Array = []
	if p == "identite":
		parts.append("%s le %s %s %d" % [_accord(e, "Né", "Née"), "1er" if int(e.jour) == 1 else str(int(e.jour)), str(MOIS[int(e.mois) - 1]).to_lower(), int(e.annee)])
		parts.append("%d ans" % age(e))
	else:
		parts.append(str(nation[2]))
		parts.append("%d ans" % age(e))
		if p == "visage" and not etroit:
			var club := _club_choisi(app, e)
			if not club.is_empty(): parts.append(club)
		elif choisi(e, "passe") and not etroit:
			parts.append(_passe_texte(e, true))
	for k in parts.size():
		if k > 0:
			var point := Panel.new()
			point.mouse_filter = Control.MOUSE_FILTER_IGNORE
			point.add_theme_stylebox_override("panel", _boite(Charte.IVOIRE_3, 99))
			point.custom_minimum_size = Vector2(_r(.35), _r(.35))
			point.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ligne.add_child(point)
		var v: Variant = parts[k]
		if v is Dictionary:
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", _ri(.375))
			var ecu := G.crest(v, _ri(1.5))
			ecu.custom_minimum_size = Vector2(_r(1.5), _r(1.5))
			ecu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(ecu)
			r.add_child(_t(G.club_name(v).to_upper(), 1.35, Charte.GRIS_VERT, Charte.TITRE_GRAS, .04))
			ligne.add_child(r)
		else:
			ligne.add_child(_t(str(v).to_upper(), 1.35, Charte.GRIS_VERT, Charte.TITRE_GRAS, .04))

## NOM en Anton : 6,4 unités, réduit tant qu'il ne tient pas dans la largeur (51 unités, 26 sous le portrait).
static func _ajuster_nom(nom: Label) -> void:
	var taille := _fs(6.4)
	var police: Font = nom.get_theme_font("font")
	var largeur := police.get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var place := _r(float(nom.get_meta("largeur", 50.5)))
	if largeur > place and largeur > 0.0: taille = maxi(14, floori(taille * place / largeur))
	nom.add_theme_font_size_override("font_size", taille)

static func _club_choisi(app: Control, e: Dictionary) -> Dictionary:
	if int(e.club) < 0: return {}
	for c: Dictionary in _clubs(app):
		if int(c.id) == int(e.club): return c
	return {}

## « Ancien pro », « Ancienne talonneuse pro » (avec le poste), « Formatrice ». L'ouverture se dit « demi d’ouverture ».
static func _passe_texte(e: Dictionary, avec_poste: bool) -> String:
	for p: Array in PASSES:
		if p[0] != str(e.passe): continue
		var nom := _accord(e, p[1], p[2])
		if not passe_joueur(str(e.passe)): return nom
		var qui := "demi d’ouverture" if int(e.poste) == 6 else nom_poste(e, int(e.poste)).to_lower()
		var poste := (qui + " ") if avec_poste and choisi(e, "poste") else ""
		return _accord(e, "Ancien ", "Ancienne ") + poste + nom.to_lower()
	return ""

# ---------------------------------------------------------------- droite : atelier du visage

## Réglages proposés pour une clé sur ce visage : les valeurs de GROUPES que l'atelier sait dessiner (null compris).
static func _valeurs(options: Dictionary, cle: String, valeurs: Array) -> Array:
	var dispo: Variant = options.get(cle)
	var out := valeurs.filter(func(v: Array) -> bool: return v[0] != null and (v[0] in dispo if dispo is Array else dispo == true))
	if out.is_empty(): return []
	return valeurs.filter(func(v: Array) -> bool: return v[0] == null) + out

## Catégories à montrer pour le visage choisi ([] avec une photo, sans visage ou sans réglage).
static func categories(e: Dictionary) -> Array:
	var id := str(e.visage)
	if id.is_empty() or photo_active(e): return []
	var options := VisageAtelier.options(id)
	return CATEGORIES.filter(func(c: Array) -> bool:
		return (GROUPES[c[0]] as Array).any(func(g: Array) -> bool: return not _valeurs(options, g[0], g[2]).is_empty()))

## Atelier : une catégorie à la fois (pilules), des vignettes du visage choisi, un clic applique.
static func _atelier(app: Control, scene: Control, e: Dictionary) -> void:
	var id := str(e.visage)
	var cats := categories(e)
	var ouverte := str(app.management_ui.get(CATEGORIE, ""))
	if not cats.any(func(c: Array) -> bool: return c[0] == ouverte): ouverte = str(cats[0][0])
	var cadre := _panneau("CreationFaceTools", .93, 1.2, 1.2)
	_poser(scene, cadre, 94, 3.6, 23.5, 49)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", _ri(1))
	cadre.add_child(col)
	var onglets := HFlowContainer.new()
	onglets.name = "CreationFaceCategories"
	onglets.add_theme_constant_override("h_separation", _ri(.375))
	onglets.add_theme_constant_override("v_separation", _ri(.375))
	col.add_child(onglets)
	var zone := "tete"
	for c: Array in cats:
		var cle: String = c[0]
		if cle == ouverte: zone = str(c[2])
		onglets.add_child(_pil(c[1], cle == ouverte, null, func():
			app.management_ui[CATEGORIE] = cle
			app._render(false), "CreationFaceCategory_" + cle, "p"))
	var options := VisageAtelier.options(id)
	var actuels := reglages(e, id)
	var bascules: GridContainer = null
	for g: Array in GROUPES[ouverte]:
		var cle: String = g[0]
		var valeurs := _valeurs(options, cle, g[2])
		if valeurs.is_empty(): continue
		var bascule := str(g[1]) == "bascule"
		var grille := bascules
		if grille == null:
			var bloc := VBoxContainer.new()
			bloc.add_theme_constant_override("separation", _ri(.5))
			col.add_child(bloc)
			if not bascule and not str(g[1]).is_empty(): bloc.add_child(_sur(g[1]))
			grille = GridContainer.new()
			grille.columns = 3
			grille.add_theme_constant_override("h_separation", _ri(.5))
			grille.add_theme_constant_override("v_separation", _ri(.75))
			bloc.add_child(grille)
			if bascule: bascules = grille
		for v: Array in valeurs:
			var valeur: Variant = v[0]
			var choisi_: bool = actuels.get(cle) == valeur if valeur != null else not actuels.has(cle)
			var seul := {} if valeur == null else {cle: valeur}
			var suite: Variant = null if bascule and choisi_ else valeur
			var nom := "CreationFaceSetting_%s_%s" % [cle, "origine" if valeur == null else str(valeur)]
			var vignette := _vignette(VisageAtelier.texture(id, Visage.banque(id), seul), VisageAtelier.yeux(id), zone)
			grille.add_child(_tuile(vignette, str(v[1]), choisi_, func(): regler(app, cle, suite), nom))

## Partie du portrait montrée par une vignette (carré en pixels du portrait 512 × 512, calé sur les yeux).
static func _vignette(tex: Texture2D, yeux: Vector2, zone: String) -> Texture2D:
	if tex == null: return null
	var cote := 330.0
	var centre := yeux + Vector2(0, 20)
	match zone:
		"barbe": cote = 200.0; centre = yeux + Vector2(0, 82)
		"yeux": cote = 180.0; centre = yeux + Vector2(0, 4)
		"tenue": cote = 360.0; centre = Vector2(256, 332)
	var a := AtlasTexture.new()
	a.atlas = tex
	var k := tex.get_width() / 512.0
	a.region = Rect2((centre - Vector2(cote, cote) / 2.0).clamp(Vector2.ZERO, Vector2(512 - cote, 512 - cote)) * k, Vector2(cote, cote) * k)
	a.filter_clip = true
	return a

## Vignette carrée et son mot dessous.
static func _tuile(tex: Texture2D, libelle: String, choisi_: bool, action: Callable, id: String) -> VBoxContainer:
	var tuile := VBoxContainer.new()
	tuile.add_theme_constant_override("separation", _ri(.25))
	var cote := floorf(_r((23.5 - 2.4 - 1.1) / 3.0))
	var b := _case(tex, choisi_, action, id, libelle)
	b.custom_minimum_size = Vector2(cote, cote)
	tuile.add_child(b)
	var l := _t(libelle.to_upper(), .9, Charte.CREME if choisi_ else Charte.GRIS_VERT, Charte.TITRE_GRAS, .02)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = cote
	l.clip_text = true
	tuile.add_child(l)
	return tuile

## Fiche à droite : 8 lignes ; une valeur seulement une fois choisie (« · · · » sinon).
static func _fiche(app: Control, scene: Control, e: Dictionary) -> void:
	var cadre := _panneau("CreationIdentityCard", .9, 1.7, 1.2)
	_poser(scene, cadre, 94, 3.6, 23.5, 32.5)
	var col := VBoxContainer.new()
	col.name = "CreationIdentityChips"
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	var nation := _nation(str(e.nation))
	var club := _club_choisi(app, e)
	var lignes: Array = [["Nation", str(nation[2]), Charte.GRIS_VERT, _drapeau(nation[1], _r(1.0))],
		["Âge", "%d ans" % age(e), Charte.GRIS_VERT, null]]
	if not club.is_empty():
		var ecu := G.crest(club, _ri(1.3))
		ecu.custom_minimum_size = Vector2(_r(1.3), _r(1.3))
		lignes.append(["Club de cœur", G.club_name(club), Charte.GRIS_VERT, ecu])
	else: lignes.append(["Club de cœur", "Aucun" if bool(e.get("club_vu", false)) else "", Charte.GRIS_VERT, null])
	var passe_c: Color = Charte.GRIS_VERT
	for p: Array in PASSES:
		if p[0] == str(e.passe): passe_c = p[3]
	lignes.append(["Passé", _passe_texte(e, false) if choisi(e, "passe") else "", passe_c, null])
	var poste_vu := choisi(e, "poste") and passe_joueur(str(e.passe))
	lignes.append(["Ancien poste", "%s · %d" % [nom_poste(e, int(e.poste)), maillot(e)] if poste_vu else "", Charte.VERT_CLAIR, null])
	for bloc in [["Diplôme", "diplome", DIPLOMES], ["Ton rugby", "rugby", RUGBY], ["Caractère", "caractere", CARACTERES]]:
		var texte := ""
		var teinte: Color = Charte.GRIS_VERT
		if choisi(e, bloc[1]):
			for d: Array in bloc[2]:
				if d[0] == str(e[bloc[1]]):
					texte = _accord(e, d[1], d[2]) if d.size() > 3 else str(d[1])
					teinte = d[d.size() - 1]
		lignes.append([bloc[0], texte, teinte, null])
	var largeur_utile := _r(23.5 - 3.4)
	for k in lignes.size():
		var l: Array = lignes[k]
		var ligne := PanelContainer.new()
		ligne.name = "CreationCardRow%d" % k
		var s := StyleBoxFlat.new()
		s.draw_center = false
		if k < lignes.size() - 1:
			s.border_color = Charte.FILET
			s.border_width_bottom = 1
		ligne.add_theme_stylebox_override("panel", s)
		ligne.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(ligne)
		var titre := _t(str(l[0]).to_upper(), .95, Charte.IVOIRE_3, Charte.TITRE_GRAS, .07)
		var place := largeur_utile - titre.get_combined_minimum_size().x - _r(.6)
		var court := str(l[4]) if l.size() > 4 else ""
		var tag := _tag(str(l[1]), l[2], l[3], place, court)
		if not tag.tooltip_text.is_empty():
			# Trop long à côté du titre (nom de club) : la valeur passe sous le titre, sur toute la largeur.
			var icone_l: Control = l[3]
			if icone_l != null and icone_l.get_parent() != null: icone_l.get_parent().remove_child(icone_l)
			tag.free()
			tag = _tag(str(l[1]), l[2], l[3], largeur_utile, court, true)
			var pile := VBoxContainer.new()
			pile.name = "Pile"
			pile.add_theme_constant_override("separation", _ri(.25))
			pile.alignment = BoxContainer.ALIGNMENT_CENTER
			ligne.add_child(pile)
			pile.add_child(titre)
			pile.add_child(tag)
			continue
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", _ri(.5))
		ligne.add_child(r)
		r.add_child(titre)
		r.add_child(C.fill(Control.new()))
		r.add_child(tag)

## Étiquette de la fiche : teinte à 18 % sur le panneau, texte de la teinte (crème pour les neutres) ; vide : pointillés.
static func _tag(texte: String, teinte: Color, icone: Control, place: float, court := "", a_la_ligne := false) -> PanelContainer:
	var tag := PanelContainer.new()
	tag.name = "Valeur"
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.size_flags_horizontal = Control.SIZE_SHRINK_END
	var vide := texte.is_empty()
	tag.set_meta("vide", vide)
	tag.add_theme_stylebox_override("panel", _boite(Color.TRANSPARENT if vide else Charte.PANNEAU.lerp(teinte, .18), .375, POINTILLE if vide else Color.TRANSPARENT, 1, .8 if not vide else .55, 0))
	tag.custom_minimum_size.y = maxf(_r(1.9), _fs(.98) + 8.0)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", _ri(.375))
	tag.add_child(r)
	var marge := _r(1.6 if not vide else 1.1)
	if icone != null:
		icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(icone)
		marge += icone.custom_minimum_size.x + _r(.4)
	var neutre := teinte == Charte.GRIS_VERT
	var l := _t("· · ·" if vide else texte.to_upper(), .98, POINTILLE_TEXTE if vide else (Charte.CREME if neutre else teinte), Charte.TITRE_EXTRA, .04)
	l.name = "Texte"
	var police: Font = l.get_theme_font("font")
	# Trop long pour la ligne : forme courte s'il y en a une (poste), sinon coupé avec « … » (nom de club).
	var corps := l.get_theme_font_size("font_size")
	if not court.is_empty() and police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + marge > place: l.text = court.to_upper()
	if a_la_ligne and police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + marge > place:
		# Valeur sous son titre, encore trop longue (club à 1280) : sur deux lignes, jamais coupée.
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = place - marge
		l.add_theme_constant_override("line_spacing", -_ri(.15))
	elif police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + marge > place:
		var coupe := l.text
		while coupe.length() > 2 and police.get_string_size(coupe.strip_edges() + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + marge > place:
			coupe = coupe.left(coupe.length() - 1)
		l.text = coupe.strip_edges() + "…"
		tag.tooltip_text = texte
	r.add_child(l)
	return tag

## Nom en grand et bouton doré mis à jour à la frappe (sans redessiner la page).
static func _rafraichir(app: Control) -> void:
	var e := etat(app)
	var prenom := app.find_child("CreationIdentityFirst", true, false) as Label
	if prenom != null: prenom.text = str(e.prenom).strip_edges()
	var nom := app.find_child("CreationIdentityLast", true, false) as Label
	if nom != null:
		nom.text = str(e.nom).strip_edges().to_upper()
		_ajuster_nom(nom)
	var go := app.find_child("CreationIdentityNext", true, false) as Button
	if go != null: go.disabled = not page_ok(e, page(app))
	var mot := app.find_child("CreationIdentityMissing", true, false) as Label
	if mot != null: mot.text = manque(e, page(app))
	for lien: Array in [["CreationStepFace", "visage"], ["CreationStepPath", "parcours"], ["CreationStepPersona", "personnage"], ["CreationStepClub", "club"]]:
		var etape := app.find_child(lien[0], true, false) as Button
		if etape != null: etape.disabled = not accessible(e, lien[1])
