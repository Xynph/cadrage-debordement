extends RefCounted
## Attributs communs du staff et du manager (décision de Léo, 31/12/2026) : UNE grille fixe de 19 attributs, même ordre et même place
## pour tout le monde. Un rôle choisi met en surbrillance ses attributs, comme les rôles de la fiche joueur (fiche_roles.gd) : bande
## verte = clé, bande bleue = utile. Listes comparées au moteur (native/engine/attributs-staff.json) par tests/attributs-staff.cjs.
## Exemple : `Attributs.grille(carte, Rect2(340, 60, 1056, 360), Attributs.valeurs(membre), "forwards", Attributs.EFFETS)`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Roles = preload("res://ui/immersive08/fiche_roles.gd")

## [clé, nom, tête de colonne, groupe, importance par métier (ordre de METIERS) : 3 et 4 = clé, 2 = utile]
const LISTE := [
	["attaque", "Attaque", "ATT", "terrain", [3, 3, 1, 4, 1, 0, 0, 0, 0, 0, 2, 1, 2, 0, 0]],
	["defense", "Défense", "DÉF", "terrain", [3, 3, 2, 1, 4, 0, 0, 0, 0, 0, 2, 1, 2, 0, 0]],
	["conquete", "Conquête", "CONQ", "terrain", [3, 2, 4, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0]],
	["pied", "Jeu au pied", "PIED", "terrain", [1, 1, 0, 3, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0]],
	["technique", "Technique", "TECH", "terrain", [2, 2, 3, 3, 2, 0, 0, 1, 0, 0, 0, 1, 3, 0, 0]],
	["physique", "Physique", "PHYS", "terrain", [1, 1, 2, 1, 2, 4, 4, 3, 1, 2, 0, 0, 1, 0, 0]],
	["tactique", "Tactique", "TACT", "terrain", [4, 4, 2, 3, 3, 0, 0, 0, 0, 0, 4, 2, 1, 0, 0]],
	["jeunes", "Travail avec les jeunes", "JEUN", "terrain", [2, 2, 1, 1, 1, 1, 2, 1, 0, 0, 0, 2, 4, 0, 0]],
	["determination", "Détermination", "DÉT", "mental", [3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2]],
	["discipline", "Discipline", "DISC", "mental", [3, 3, 2, 1, 3, 3, 3, 3, 2, 2, 2, 1, 2, 3, 4]],
	["adaptation", "Adaptation", "ADAP", "mental", [2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 3, 1, 3, 3]],
	["motivation", "Motivation", "MOTI", "mental", [4, 3, 3, 2, 3, 2, 2, 2, 1, 1, 0, 0, 2, 1, 1]],
	["gestion", "Gestion des hommes", "GEST", "mental", [4, 4, 2, 2, 2, 3, 2, 3, 3, 3, 1, 1, 3, 4, 2]],
	["niveau", "Juger le niveau", "NIV", "jugement", [4, 3, 3, 3, 3, 0, 0, 0, 0, 0, 3, 4, 3, 0, 0]],
	["potentiel", "Juger le potentiel", "POT", "jugement", [3, 2, 1, 1, 1, 0, 0, 0, 0, 0, 1, 4, 4, 0, 0]],
	["jugeStaff", "Juger le staff", "STAFF", "jugement", [3, 2, 1, 1, 1, 2, 0, 1, 3, 1, 0, 2, 1, 2, 0]],
	["nego", "Négociation", "NÉGO", "jugement", [3, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 1, 4, 3]],
	["soins", "Soins", "SOIN", "specialite", [0, 0, 0, 0, 0, 2, 1, 4, 4, 4, 0, 0, 0, 0, 0]],
	["analyse", "Analyse", "ANAL", "specialite", [0, 2, 1, 1, 2, 3, 3, 2, 2, 1, 4, 2, 1, 1, 0]],
]
## [clé, nom], le manager d'abord.
const METIERS := [
	["manager", "Manager"],
	["assistant", "Entraîneur adjoint"],
	["forwards", "Avants"],
	["backs", "Arrières"],
	["defence", "Défense"],
	["fitnessLead", "Resp. physique"],
	["conditioning", "Préparateur"],
	["rehab", "Réathlétisation"],
	["doctor", "Médecin"],
	["physio", "Kinésithérapeute"],
	["analyst", "Analyste vidéo"],
	["scout", "Recruteur"],
	["formation", "Formation"],
	["teamManager", "Team manager"],
	["equipment", "Intendant"],
]
const GROUPES := {"terrain": "Terrain", "mental": "Mental", "jugement": "Jugement", "specialite": "Spécialités"}
## Trois colonnes, toujours les mêmes ; sous la dernière, la ligne qui explique l'attribut survolé.
const COLONNES := [["terrain"], ["mental", "specialite"], ["jugement"]]
const PAS := 38.0
const COURTS := {"jeunes": "Avec les jeunes", "gestion": "Gestion", "potentiel": "Juger l’avenir"}
const ECART := 32.0
## Ce que l'attribut change, chez un membre du staff (native/engine/attributs-staff.cjs).
const EFFETS := {
	"attaque": "Lancements et jeu de ligne : le groupe y progresse plus vite.",
	"defense": "Plaquage et mise en place : le groupe y progresse plus vite.",
	"conquete": "Mêlée et touche : tes avants y progressent plus vite.",
	"pied": "Jeu au pied : tes botteurs y progressent plus vite.",
	"technique": "Passes et mains : le groupe y progresse plus vite.",
	"physique": "Force et vitesse progressent mieux. En renfort : moins de blessures.",
	"tactique": "Lit plus juste le plan de l’adversaire.",
	"jeunes": "Des jeunes plus prometteurs arrivent au centre.",
	"determination": "Gagne plus de niveau avec une clause de formation.",
	"discipline": "Moins d’oublis dans les tâches que tu lui confies.",
	"adaptation": "Trouve plus tôt ses marques quand il arrive au club.",
	"motivation": "Meilleure causerie si tu lui laisses le match.",
	"gestion": "Prend mieux tes remarques ; le jeune qu’il suit apprend plus.",
	"niveau": "Juge plus juste tes joueurs et ceux qu’il observe.",
	"potentiel": "Se trompe moins sur l’avenir d’un joueur observé.",
	"jugeStaff": "Donne un avis plus sûr sur les candidats.",
	"nego": "Estime plus juste les prix et les salaires.",
	"soins": "Renfort : blessés remis plus vite. Médecin : reprises mieux dosées.",
	"analyse": "Dossier de l’adversaire plus sûr, fatigue vue plus tôt."}

static func rang_metier(metier: String) -> int:
	for i in METIERS.size():
		if METIERS[i][0] == metier: return i
	return -1

static func nom_metier(metier: String) -> String:
	var i := rang_metier(metier)
	return str(METIERS[i][1]) if i >= 0 else ""

## 2 = clé du métier, 1 = utile, 0 = rien.
static func poids(attribut: Array, metier: String) -> int:
	var i := rang_metier(metier)
	if i < 0: return 0
	var n := int(attribut[4][i])
	return 2 if n >= 3 else 1 if n == 2 else 0

## Valeurs publiées d'un membre : [[bas, haut] × 19], bas = haut quand elles sont exactes ; vide si la carrière n'a pas la règle.
static func valeurs(membre: Dictionary) -> Array:
	var bas := str(membre.get("attributs", ""))
	if bas.length() != LISTE.size(): return []
	var haut := str(membre.get("attributsHaut", bas))
	var sortie: Array = []
	for i in LISTE.size(): sortie.append([bas.unicode_at(i) - 64, haut.unicode_at(i) - 64])
	return sortie

static func texte(v: Array) -> String:
	return str(int(v[0])) if v[0] == v[1] else "%d-%d" % [int(v[0]), int(v[1])]

static func couleur(v: Array) -> Color:
	return Charte.couleur_attribut((float(v[0]) + float(v[1])) * 2.5)

## Hauteur de la grille pour un pas donné (colonne la plus haute : Mental puis Spécialités).
static func hauteur(pas := PAS) -> float:
	return pas * 9.0

## La grille. `autre` : valeurs d'une deuxième personne (comparaison), en petit à droite, à la même place partout. `marques` : ce que
## les choix ont déplacé (+3, −2). `options` : pas (hauteur d'une ligne), aide (zone d'explication), eteints (attributs sans effet),
## muet (lecture seule : l'effet dans une bulle, aucune ligne à cliquer).
static func grille(parent: Control, zone: Rect2, v: Array, metier: String, effets: Dictionary, autre: Array = [], marques: Dictionary = {}, options: Dictionary = {}) -> Control:
	var pas := float(options.get("pas", PAS))
	var tete := pas - 4.0
	var hote := Control.new()
	hote.name = "AttributsGrille"
	hote.set_meta("metier", metier)
	hote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(hote)
	D.place(hote, zone)
	var large := (zone.size.x - ECART * 2.0) / 3.0
	var haut := 4.0 * pas + tete + 6.0
	var aide: Array = _aide(hote, Rect2(2.0 * (large + ECART), haut, large, zone.size.y - haut)) if options.get("aide", true) else []
	for c in COLONNES.size():
		var x := c * (large + ECART)
		var y := 0.0
		for g: String in COLONNES[c]:
			D.text(hote, x, y + tete - 13.0, str(GROUPES[g]).to_upper(), 20, Charte.IVOIRE, 700, large)
			D.line(hote, Vector2(x, y + tete - 4.0), Vector2(x + large, y + tete - 4.0), Color(Charte.FILET, .9))
			y += tete
			for i in LISTE.size():
				if LISTE[i][3] != g: continue
				_ligne(hote, Rect2(x, y, large, pas), i, v[i], metier, effets, autre[i] if not autre.is_empty() else [], marques, aide, LISTE[i][0] in options.get("eteints", []), options.get("muet", false))
				y += pas
			y += pas - tete
	return hote

static func _ligne(hote: Control, zone: Rect2, i: int, v: Array, metier: String, effets: Dictionary, autre: Array, marques: Dictionary, aide: Array, eteint: bool, muet: bool) -> void:
	var a: Array = LISTE[i]
	var pas := zone.size.y
	var n := poids(a, metier)
	if n > 0:
		var teinte: Color = Roles.CLE if n == 2 else Roles.UTILE
		D.rect(hote, Rect2(zone.position.x - 10, zone.position.y + 2, zone.size.x + 20, pas - 4), Color(teinte, .2), 6).name = ("AttributCle_" if n == 2 else "AttributUtile_") + str(a[0])
		D.rect(hote, Rect2(zone.position.x - 10, zone.position.y + 2, 5, pas - 4), teinte, 2)
	var base := zone.position.y + pas / 2.0 + 8.0
	var ton: Color = Charte.IVOIRE_3 if eteint else couleur(v)
	var droite := zone.end.x
	if not autre.is_empty():
		var second := D.text(hote, droite, base, texte(autre), 20, couleur(autre), 700, 58.0 if autre[0] != autre[1] else 34.0, HORIZONTAL_ALIGNMENT_RIGHT)
		second.name = "AttributAutre_" + str(a[0])
		droite -= 62.0 if autre[0] != autre[1] else 38.0
	var place := 62.0 if v[0] != v[1] else 38.0
	var delta := int(marques.get(a[0], 0))
	var place_nom := droite - zone.position.x - place - (44.0 if delta != 0 else 0.0)
	var nom := D.text(hote, zone.position.x, base, a[1], 21, Charte.IVOIRE_3 if eteint else Charte.IVOIRE, 500, place_nom, HORIZONTAL_ALIGNMENT_LEFT, not C.dense())
	nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Colonne trop étroite : forme courte, le nom entier reste dans la bulle et à la lecture d'écran.
	if COURTS.has(a[0]) and nom.get_theme_font("font").get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x > C.px(place_nom): nom.text = str(COURTS[a[0]])
	if delta != 0:
		D.text(hote, droite - place + 6.0, base, ("+%d" if delta > 0 else "−%d") % absi(delta), 18, Charte.GAIN if delta > 0 else Charte.OR, 700, 44, HORIZONTAL_ALIGNMENT_RIGHT).name = "AttributDelta_" + str(a[0])
	D.text(hote, droite, base, texte(v), 25 if v[0] == v[1] else 21, ton, 700, place, HORIZONTAL_ALIGNMENT_RIGHT).name = "Attribut_" + str(a[0])
	if muet:
		var bulle := Control.new()
		bulle.name = "AttributLigne_" + str(a[0])
		bulle.tooltip_text = "%s · %s" % [a[1], str(effets.get(a[0], ""))]
		bulle.accessibility_name = "%s, %s sur 20. %s" % [a[1], texte(v), str(effets.get(a[0], ""))]
		hote.add_child(bulle)
		D.place(bulle, zone)
		return
	# Toute la ligne se survole et se prend au clavier : l'effet s'écrit dans la zone fixe.
	var b := Button.new()
	b.name = "AttributLigne_" + str(a[0])
	b.focus_mode = Control.FOCUS_ALL
	for s in ["normal", "pressed"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var contour := Charte.sans_ombre(C.box(Color.TRANSPARENT, Color(Charte.CREME, .45), 6, 1))
	for s in ["hover", "focus", "hover_pressed"]: b.add_theme_stylebox_override(s, contour)
	b.accessibility_name = "%s, %s sur 20. %s" % [a[1], texte(v), str(effets.get(a[0], ""))]
	hote.add_child(b)
	D.place(b, Rect2(zone.position.x - 10, zone.position.y + 2, zone.size.x + 20, pas - 4))
	var montrer := func() -> void: _expliquer(aide, a, effets)
	b.mouse_entered.connect(montrer)
	b.focus_entered.connect(montrer)
	b.pressed.connect(montrer)

## Zone fixe : nom de l'attribut et ce qu'il change.
static func _aide(hote: Control, zone: Rect2) -> Array:
	var fond := D.rect(hote, zone, Color(Charte.PANNEAU_3, .6), 8)
	fond.name = "AttributsAide"
	var titre := D.text(hote, zone.position.x + 14, zone.position.y + 28, "", 20, Charte.CREME, 700, zone.size.x - 28)
	titre.name = "AttributsAideTitre"
	var corps := C.label("Survole un attribut pour lire ce qu’il change.", 19, Charte.IVOIRE_2, false, 500)
	corps.name = "AttributsAideTexte"
	corps.add_theme_font_override("font", Charte.TEXTE)
	corps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	corps.clip_text = true
	# 1280 × 720 : police étroite et lignes serrées, trois lignes entières dans la zone.
	if C.dense(): corps.add_theme_font_override("font", Charte.TITRE)
	corps.add_theme_constant_override("line_spacing", 0)
	hote.add_child(corps)
	D.place(corps, Rect2(zone.position.x + 14, zone.position.y + 40, zone.size.x - 28, zone.size.y - 44))
	return [titre, corps]

static func _expliquer(aide: Array, a: Array, effets: Dictionary) -> void:
	if aide.is_empty() or not is_instance_valid(aide[0]): return
	aide[0].text = str(a[1]).to_upper()
	aide[1].text = str(effets.get(a[0], ""))

## Liste des métiers, même geste et même allure que les rôles de la fiche joueur : ligne verte, liseré, flèche ; pastille sur le sien.
## `colonnes` : la même liste en plusieurs colonnes, sous une grille.
static func metiers(card: Control, zone_totale: Rect2, choisi: String, sien: String, choisir: Callable, avec_manager := false, colonnes := 1) -> void:
	var liste: Array = METIERS.filter(func(m: Array) -> bool: return avec_manager or m[0] != "manager")
	var rangs := ceili(float(liste.size()) / colonnes)
	var pas := zone_totale.size.y / rangs
	var large := (zone_totale.size.x - 16.0 * (colonnes - 1)) / colonnes
	for k in liste.size():
		var zone := Rect2(zone_totale.position.x + (k / rangs) * (large + 16.0), zone_totale.position.y, large, zone_totale.size.y)
		var id := str(liste[k][0])
		var actif := id == choisi
		var y := zone.position.y + (k % rangs) * pas
		var b := Roles._bouton(card, Rect2(zone.position.x, y, zone.size.x, pas - 1), "StaffRole_" + id, actif, func(): choisir.call(id))
		b.tooltip_text = "Voir les attributs utiles : " + str(liste[k][1])
		b.accessibility_name = str(liste[k][1]) + (", son métier" if id == sien else "") + (", choisi" if actif else "")
		if actif:
			D.rect(card, Rect2(zone.position.x, y, 8, pas - 1), Roles.CLE, 3).name = "StaffRoleSelection"
			D.text(card, zone.position.x + 13, y + pas / 2.0 + 6.5, "▶", 16, Charte.CREME, 800, 24).mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(card, zone.position.x + 42, y + pas / 2.0 + 6.5, liste[k][1], 20, Charte.CREME if actif else Charte.IVOIRE_2, 800 if actif else 500, zone.size.x - 48 - (62 if id == sien else 0)).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if id == sien:
			var pastille := D.rect(card, Rect2(zone.end.x - (72 if C.dense() else 60), y + 1, 66 if C.dense() else 54, pas - 3), Charte.CREME, 10)
			pastille.name = "StaffRoleSien"
			D.text(card, zone.end.x - (39 if C.dense() else 33), y + pas / 2.0 + 6.5, "TOI" if avec_manager else "SIEN", 13, Charte.ENCRE, 800, 66 if C.dense() else 54, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE

## Légende des deux surbrillances, posée à droite sur `droite`.
static func legende(card: Control, droite: float, base: float) -> void:
	var x := droite
	for l: Array in [["Utile", Roles.UTILE], ["Clé", Roles.CLE]]:
		var w := R.largeur(l[0], 17, 700)
		D.text(card, x - w, base, l[0], 17, l[1], 700, w + 6)
		D.rect(card, Rect2(x - w - 18, base - 12, 12, 12), l[1], 6)
		x -= w + 40.0
