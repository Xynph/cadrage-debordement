extends RefCounted
## Fiche joueur : rôles du poste → qualités clés (idée n° 1 de la revue FM27, option A choisie par Léo le 22/11/2026).
## Le moteur ne connaît pas de rôles : cette table rugby (trois rôles par poste) n'est lue que par l'écran. Chaque rôle
## a quatre qualités clés (vert) et quatre utiles (bleu), prises dans les 36 attributs (attributesV2).
## Note du rôle = NIVEAU AU RÔLE (niveau-calcule.cjs, projection `niveauCalcule.roles` : poids du poste + qualités clés
## et utiles du rôle), montré en LETTRE E- à S+ comme le Niveau (décision de Léo du 24/11/2026 : jamais de chiffre) ;
## à côté, la familiarité au poste du rôle (barres 5 crans, familiarite_poste.gd). « Son rôle » = rôle du Niveau.
## Qualités inconnues (joueur non observé) : lettre estimée par le staff (une seule), ou « ? ». Terrain : couleur de la familiarité au poste.
## Carte Postes : liste des rôles triée par note (style Effectif), qualités du rôle choisi, terrain des 15 postes
## coloré par familiarité ; un clic sur un rôle surligne ses qualités dans la grille des attributs (bandes).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const PlayerAttributes = preload("res://ui/player_attributes.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")
const Roster = preload("res://ui/immersive08/squad_canvas.gd")
const Liste = preload("res://ui/immersive08/liste_etoiles.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Notation = preload("res://ui/notation_staff.gd")
const K = preload("res://ui/player_knowledge_text.gd")

const CLE := Charte.CONDITION
const UTILE := Charte.MORAL
const LIGNES_MAX := 6

## Famille de chaque maillot (1 à 15).
const FAMILLE := ["pilier", "talonneur", "pilier", "deuxieme", "deuxieme", "aile", "aile", "huit", "demi", "ouvreur",
	"ailier", "centre", "centre", "ailier", "arriere"]
const POSTE := {"pilier": "Pilier", "talonneur": "Talonneur", "deuxieme": "2e ligne", "aile": "3e ligne aile",
	"huit": "N° 8", "demi": "Demi de mêlée", "ouvreur": "Ouvreur", "ailier": "Ailier", "centre": "Centre", "arriere": "Arrière"}
## [id, famille, nom, [4 qualités clés], [4 qualités utiles]]
const ROLES := [
	["pilier-conquerant", "pilier", "Conquérant", ["scrumTechnique", "strength", "maul", "endurance"], ["lineoutLift", "ruckClearout", "tackling", "discipline"]],
	["pilier-mobile", "pilier", "Mobile", ["ballCarry", "workRate", "tackling", "endurance"], ["offload", "ruckClearout", "receiving", "acceleration"]],
	["pilier-deblayeur", "pilier", "Déblayeur", ["ruckClearout", "strength", "tackling", "workRate"], ["jackal", "maul", "explosiveness", "discipline"]],
	["talon-lanceur", "talonneur", "Lanceur", ["lineoutThrow", "hooking", "scrumTechnique", "composure"], ["maul", "strength", "discipline", "decisions"]],
	["talon-gratteur", "talonneur", "Gratteur", ["jackal", "tackling", "ballCarry", "workRate"], ["acceleration", "offload", "anticipation", "ruckClearout"]],
	["talon-perforateur", "talonneur", "Perforateur", ["ballCarry", "strength", "explosiveness", "offload"], ["hooking", "lineoutThrow", "endurance", "evasion"]],
	["deux-sauteur", "deuxieme", "Sauteur", ["lineoutJump", "jumping", "aerialAbility", "decisions"], ["lineoutLift", "maul", "receiving", "anticipation"]],
	["deux-pousseur", "deuxieme", "Pousseur", ["scrumTechnique", "strength", "ruckClearout", "maul"], ["tackling", "endurance", "lineoutLift", "workRate"]],
	["deux-mobile", "deuxieme", "Mobile", ["workRate", "ballCarry", "tackling", "endurance"], ["offload", "passing", "acceleration", "lineoutJump"]],
	["aile-gratteur", "aile", "Gratteur", ["jackal", "tackling", "anticipation", "workRate"], ["positioning", "ruckClearout", "acceleration", "discipline"]],
	["aile-perforateur", "aile", "Perforateur", ["ballCarry", "explosiveness", "offload", "strength"], ["lineoutJump", "workRate", "evasion", "endurance"]],
	["aile-plaqueur", "aile", "Plaqueur", ["tackling", "workRate", "endurance", "positioning"], ["anticipation", "strength", "ruckClearout", "discipline"]],
	["huit-porteur", "huit", "Porteur", ["ballCarry", "strength", "offload", "explosiveness"], ["scrumTechnique", "ballHandling", "endurance", "evasion"]],
	["huit-liant", "huit", "Liant", ["ballHandling", "decisions", "passing", "vision"], ["teamwork", "lineoutJump", "receiving", "offload"]],
	["huit-meneur", "huit", "Meneur", ["leadership", "decisions", "tackling", "lineoutJump"], ["discipline", "composure", "workRate", "scrumTechnique"]],
	["demi-eclaireur", "demi", "Éclaireur", ["acceleration", "evasion", "anticipation", "ballCarry"], ["passing", "decisions", "agility", "receiving"]],
	["demi-animateur", "demi", "Animateur", ["passing", "decisions", "vision", "teamwork"], ["kickAccuracy", "leadership", "composure", "ballHandling"]],
	["demi-tacticien", "demi", "Tacticien", ["kickDistance", "kickAccuracy", "passing", "decisions"], ["kickChase", "composure", "vision", "positioning"]],
	["ouvreur-stratege", "ouvreur", "Stratège", ["kickDistance", "kickAccuracy", "decisions", "vision"], ["goalAccuracy", "composure", "positioning", "leadership"]],
	["ouvreur-attaquant", "ouvreur", "Attaquant", ["passing", "vision", "evasion", "ballHandling"], ["acceleration", "decisions", "offload", "agility"]],
	["ouvreur-buteur", "ouvreur", "Buteur", ["goalAccuracy", "kickAccuracy", "composure", "kickDistance"], ["decisions", "discipline", "positioning", "passing"]],
	["centre-perceur", "centre", "Perceur", ["ballCarry", "strength", "evasion", "explosiveness"], ["offload", "tackling", "acceleration", "receiving"]],
	["centre-distributeur", "centre", "Distributeur", ["passing", "vision", "ballHandling", "decisions"], ["kickDistance", "receiving", "offload", "tackling"]],
	["centre-verrou", "centre", "Verrou", ["tackling", "positioning", "anticipation", "jackal"], ["workRate", "strength", "decisions", "discipline"]],
	["ailier-finisseur", "ailier", "Finisseur", ["topSpeed", "acceleration", "evasion", "agility"], ["receiving", "ballCarry", "composure", "offload"]],
	["ailier-chasseur", "ailier", "Chasseur", ["kickChase", "aerialAbility", "tackling", "topSpeed"], ["workRate", "positioning", "jumping", "receiving"]],
	["ailier-perforateur", "ailier", "Perforateur", ["ballCarry", "strength", "explosiveness", "evasion"], ["topSpeed", "offload", "receiving", "tackling"]],
	["arriere-relanceur", "arriere", "Relanceur", ["evasion", "topSpeed", "receiving", "vision"], ["passing", "acceleration", "agility", "decisions"]],
	["arriere-rempart", "arriere", "Dernier rempart", ["aerialAbility", "positioning", "tackling", "receiving"], ["kickDistance", "composure", "anticipation", "jumping"]],
	["arriere-botteur", "arriere", "Botteur", ["kickDistance", "kickAccuracy", "aerialAbility", "positioning"], ["goalAccuracy", "decisions", "composure", "kickChase"]],
]

static func role(id: String) -> Array:
	for r: Array in ROLES:
		if r[0] == id: return r
	return []

static func roles_famille(famille: String) -> Array:
	return ROLES.filter(func(r: Array): return r[1] == famille)

static func libelle(cle: String) -> String:
	for groupe: Array in PlayerAttributes.GROUPS:
		for pair: Array in groupe[1]:
			if pair[0] == cle: return str(pair[1])
	return cle

## Note du rôle sur 100 (clé × 2, utile × 1) ; -1 si une qualité est inconnue.
static func note_role(values: Dictionary, r: Array) -> float:
	var total := 0.0
	var poids := 0.0
	for k in 2:
		for cle: String in r[3 + k]:
			var v: Variant = values.get(cle)
			if not (v is int or v is float): return -1.0
			total += (2.0 if k == 0 else 1.0) * float(v)
			poids += 2.0 if k == 0 else 1.0
	return total / poids if poids > 0.0 else -1.0

## Maillots du joueur : principaux puis autres postes maîtrisés.
static func numeros(player: Dictionary) -> Array[int]:
	var liste: Array[int] = Roster.primary_numbers(player)
	for n: int in Roster.secondary_numbers(player):
		if not n in liste: liste.append(n)
	return liste

## Rôles des postes du joueur, triés par LETTRE MONTRÉE (04/12/2026, jamais la valeur cachée), son rôle d'abord à lettre
## égale, puis l'ordre des postes : [{role, note, numero, rang}]. `model` : modèle de notation (vide = modèle courant).
static func roles_joueur(player: Dictionary, values: Dictionary, model: Dictionary = {}) -> Array:
	var vus := {}
	var liste: Array = []
	var rang := 0
	var notre := K.owned(player)
	var nc: Variant = player.get("niveauCalcule")
	var son_role := str(nc.get("role", "")) if nc is Dictionary else ""
	for n: int in numeros(player):
		for r: Array in roles_famille(FAMILLE[n - 1]):
			if vus.has(r[0]): continue
			vus[r[0]] = true
			var lettre := Notation.lettre_role(Notation.modele if model.is_empty() else model, player, str(r[0]), n, notre)
			liste.append({"role": r, "note": Notation.rang_lettre(lettre), "numero": n, "rang": rang, "sien": r[0] == son_role})
			rang += 1
	liste.sort_custom(func(a: Dictionary, b: Dictionary):
		if a.note != b.note: return a.note > b.note
		if a.sien != b.sien: return a.sien
		return a.rang < b.rang)
	return liste

## Valeur cachée qui classe les rôles : Niveau au rôle (projection `niveauCalcule`), sinon note des 8 qualités.
static func _note(player: Dictionary, values: Dictionary, r: Array) -> float:
	var nc: Variant = player.get("niveauCalcule")
	if nc is Dictionary and nc.get("roles") is Dictionary and K.number(nc.roles.get(r[0])): return float(nc.roles[r[0]])
	return note_role(values, r)

## Meilleur rôle d'un poste (premier du poste si les qualités sont inconnues).
static func meilleur_role(values: Dictionary, numero: int, player: Dictionary = {}) -> String:
	# Rôle du Niveau calculé par le moteur quand il est de ce poste (mêmes arrondis et égalités que le Niveau).
	var nc: Variant = player.get("niveauCalcule")
	if nc is Dictionary and numero >= 1 and numero <= 15:
		var r_nc := role(str(nc.get("role", "")))
		if not r_nc.is_empty() and r_nc[1] == FAMILLE[numero - 1]: return str(r_nc[0])
	var choix := ""
	var meilleur := -2.0
	for r: Array in roles_famille(FAMILLE[numero - 1]):
		var s := _note(player, values, r)
		if s > meilleur:
			meilleur = s
			choix = r[0]
	return choix

## Choix de la fiche : {joueur, role, numero}. Par défaut, le meilleur rôle du poste principal.
static func etat(app: Control, player: Dictionary, values: Dictionary) -> Dictionary:
	var id := str(player.get("id", ""))
	var e: Variant = app.management_ui.get("fiche_roles")
	if e is Dictionary and str(e.get("joueur", "")) == id and not role(str(e.get("role", ""))).is_empty(): return e
	var principaux := Roster.primary_numbers(player)
	if principaux.is_empty(): return {"joueur": id, "role": "", "numero": 0}
	return {"joueur": id, "role": meilleur_role(values, principaux[0], player), "numero": principaux[0]}

static func choisir(app: Control, player: Dictionary, role_id: String, numero: int) -> void:
	app.management_ui["fiche_roles"] = {"joueur": str(player.get("id", "")), "role": role_id, "numero": numero}
	app._render()

# --- Grille des attributs ----------------------------------------------------------------------------------------

## Géométrie de Commune.grille_attributs (valeurs par défaut) : rectangle de la ligne de `cle`.
static func _ligne(origine: Vector2, dimension: Vector2, cle: String) -> Rect2:
	var ecart := 28.0
	var colonne := (dimension.x - ecart * 3.0) / 4.0
	for i in PlayerAttributes.GROUPS.size():
		var entries: Array = PlayerAttributes.GROUPS[i][1]
		for j in entries.size():
			if entries[j][0] == cle:
				var y := origine.y + 20 + 10 + 33.0 * (j + 1) - 33.0 * .28
				return Rect2(origine.x + i * (colonne + ecart) - 10, y - 25, colonne + 20, 32)
	return Rect2()

## À poser avant la grille : bande verte (clé) ou bleue (utile) derrière chaque qualité du rôle, avec un liseré.
static func bandes(card: Control, origine: Vector2, dimension: Vector2, r: Array) -> void:
	if r.is_empty(): return
	for k in 2:
		var couleur: Color = CLE if k == 0 else UTILE
		for cle: String in r[3 + k]:
			var zone := _ligne(origine, dimension, cle)
			var bande := D.rect(card, zone, Color(couleur, .2), 6)
			bande.name = ("RoleCle_" if k == 0 else "RoleUtile_") + cle
			D.rect(card, Rect2(zone.position.x, zone.position.y, 5, zone.size.y), couleur, 2)

# --- Carte Postes et rôles ---------------------------------------------------------------------------------------

static func _bouton(parent: Control, zone: Rect2, id: String, choisi: bool, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.flat = false
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Ligne choisie : aplat vert franc (charte 5/7) ; les autres restent neutres, survol en panneau clair.
	var fond := Charte.sans_ombre(C.box(Charte.VERT_FRANC if choisi else Color.TRANSPARENT, Color.TRANSPARENT, 6, 0))
	var survol := Charte.sans_ombre(C.box(Charte.VERT_FRANC if choisi else Charte.PANNEAU_2, Color(Charte.CREME, .25), 6, 0))
	for s in ["normal", "pressed", "focus"]: b.add_theme_stylebox_override(s, fond)
	for s in ["hover", "hover_pressed"]: b.add_theme_stylebox_override(s, survol)
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

## `plage` : {min, max} quand la qualité est encore en fourchette (option de carrière) : « 58-66 », jamais la valeur.
static func _qualite(parent: Control, x: float, y: float, cle: String, valeur: Variant, couleur: Color, largeur: float, plage: Variant = null) -> void:
	D.rect(parent, Rect2(x, y - 13, 12, 12), couleur, 6)
	var en_plage: bool = plage is Dictionary and plage.has("min") and plage.has("max")
	var texte := "%d-%d" % [int(plage.min), int(plage.max)] if en_plage else PlayerAttributes.caption(valeur)
	var taille := 17 if en_plage else 20
	# Case du chiffre mesurée sur le texte réel (police plancher comprise, 1280 × 720) : une fourchette « 64-66 » n'est
	# jamais coupée ; le libellé prend le reste (points de suspension s'il le faut).
	var case_chiffre := maxf(46.0, R.largeur(texte, taille, 700) + 4.0)
	# Plancher de 12 px (1280 × 720) : nom en police étroite (celle des titres), sinon « Prise de déci… » ; texte courant
	# au-delà. Le seul nom encore trop long à 1280 prend sa forme courte (nom complet dans la bulle).
	var place := largeur - 24 - case_chiffre
	var nom := libelle(cle)
	if C.dense() and COURTS.has(cle) and R.largeur(nom, 18, 500) > place: nom = str(COURTS[cle])
	var etiquette := D.text(parent, x + 20, y, nom, 18, Charte.IVOIRE, 500, place, HORIZONTAL_ALIGNMENT_LEFT, not C.dense())
	etiquette.tooltip_text = libelle(cle)
	etiquette.mouse_filter = Control.MOUSE_FILTER_PASS
	var teinte: Variant = (float(plage.min) + float(plage.max)) / 2.0 if en_plage else valeur
	var chiffre := D.text(parent, x + largeur, y, texte, taille, Charte.couleur_attribut(teinte), 700, case_chiffre, HORIZONTAL_ALIGNMENT_RIGHT)
	chiffre.name = "PlayerRoleQuality_" + cle

## Colonnes des qualités du rôle (clé puis utile) : 266 de large pour que « Prise de décision », « Technique de mêlée »
## ou « Passe après contact » restent entiers au plancher de 12 px (1280 × 720, 04/12/2026) ; le mini-terrain, de même
## taille, glisse au bord droit de la carte (1248-1408).
const COL_X := 690.0
const COL_PAS := 280.0
const COL_LARGEUR := 266.0
## Formes courtes des noms de qualité trop longs pour leur colonne au plancher de 12 px.
const COURTS := PlayerAttributes.COURTS

## Haut de la carte (zone 0-1420 × 60-280) ; la courbe des notes reste dessous.
## `model` : modèle de notation des lettres (référence de l'effectif) ; vide = celui du club (app.model).
static func carte(card: Control, app: Control, player: Dictionary, values: Dictionary, model: Dictionary = {}) -> void:
	var m: Dictionary = model if not model.is_empty() else app.model
	var e := etat(app, player, values)
	D.text(card, 24, 86, "RÔLE", 16, Charte.IVOIRE_2, 700, 200)
	D.text(card, 230, 86, "POSTE", 16, Charte.IVOIRE_2, 700, 200)
	D.text(card, 544, 86, "NOTE", 16, Charte.IVOIRE_2, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	D.text(card, 556, 86, "FAMILIARITÉ", 16, Charte.IVOIRE_2, 700, 110)
	# Son rôle : meilleur rôle au poste principal (qualités connues seulement), marqué en permanence.
	var principaux := Roster.primary_numbers(player)
	var son_role := meilleur_role(values, principaux[0], player) if not principaux.is_empty() and not values.is_empty() else ""
	var notre := K.owned(player)
	var liste := roles_joueur(player, values, m).slice(0, LIGNES_MAX)
	var y := 92.0
	for item: Dictionary in liste:
		var r: Array = item.role
		var choisi: bool = r[0] == e.role
		var b := _bouton(card, Rect2(16, y, 640, 28), "PlayerRole_" + str(r[0]), choisi, func(): choisir(app, player, str(r[0]), int(item.numero)))
		b.tooltip_text = "%s · %s" % [r[2], POSTE[r[1]]]
		if choisi:
			D.rect(card, Rect2(16, y, 8, 28), CLE, 3).name = "PlayerRoleSelection"
			D.text(card, 30, y + 21, "▶", 16, Charte.CREME, 800, 20).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nom := D.text(card, 50, y + 21, r[2], 20, Charte.CREME if choisi else Charte.IVOIRE_2, 800 if choisi else 500, 175)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(card, 230, y + 21, "%s · %s" % [item.numero, POSTE[r[1]]], 18, Charte.CREME if choisi else Charte.IVOIRE_2, 500, 160).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if r[0] == son_role:
			# Plancher de 12 px (1280 × 720) : l'encre de « SON RÔLE » monte à 12 px au-dessus de la ligne de base ; la
			# pastille prend toute la hauteur de la rangée pour que l'accent du Ô reste sur le crème.
			var pastille := D.rect(card, Rect2(398, y, 92, 28) if C.dense() else Rect2(398, y + 4, 92, 20), Charte.CREME, 12 if C.dense() else 10)
			pastille.name = "PlayerRoleSien"
			var sien := D.text(card, 444, y + (25 if C.dense() else 19), "SON RÔLE", 13, Charte.ENCRE, 800, 92, HORIZONTAL_ALIGNMENT_CENTER)
			sien.name = "PlayerRoleSienTexte"
			sien.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Niveau au rôle en lettre (même échelle que le Niveau, jamais de chiffre) puis familiarité au poste du rôle.
		var lettre := Notation.lettre_role(m, player, str(r[0]), int(item.numero), notre)
		Familiarite.poser_note(card, 500, y + 22, lettre, 21, 44, "PlayerRoleNote_" + str(r[0])).tooltip_text = "%s · %s" % [r[2], Notation.texte_note(lettre)]
		var fin := 556.0 + Familiarite.poser(card, 556, y + 20, Familiarite.niveau(player, int(item.numero)), 17, "PlayerRoleFamiliarite_" + str(r[0]))
		# Ligne surlignée jusqu'au bout du mot de familiarité (« Naturel » au plancher de 12 px), avant la colonne des qualités.
		if fin + 10.0 > 656.0: D.place(b, Rect2(16, y, minf(fin + 10.0, COL_X - 6.0) - 16.0, 28))
		y += 29
	var r: Array = role(str(e.role))
	var plages: Dictionary = player.get("attributesV2Range") if player.get("attributesV2Range") is Dictionary else {}
	if not r.is_empty():
		D.text(card, COL_X, 86, "%s · %s" % [str(r[2]).to_upper(), POSTE[r[1]].to_upper()], 16, Charte.IVOIRE_2, 700, 460).name = "PlayerRoleChoisi"
		for k in 2:
			var ligne := 116.0
			for cle: String in r[3 + k]:
				_qualite(card, COL_X + k * COL_PAS, ligne, cle, values.get(cle), CLE if k == 0 else UTILE, COL_LARGEUR, plages.get(cle))
				ligne += 30
		D.rect(card, Rect2(COL_X, 254, 12, 12), CLE, 6)
		D.text(card, COL_X + 18, 266, "Clé", 16, CLE, 700, 60)
		D.rect(card, Rect2(COL_X + COL_PAS, 254, 12, 12), UTILE, 6)
		D.text(card, COL_X + COL_PAS + 18, 266, "Utile", 16, UTILE, 700, 80)
	_terrain(card, app, player, values, Rect2(1248, 64, 160, 214), m)

## Terrain des 15 postes coloré par familiarité au poste ; un maillot = son meilleur rôle.
static func _terrain(card: Control, app: Control, player: Dictionary, values: Dictionary, zone: Rect2, m: Dictionary) -> void:
	var terrain := Carte.MiniTerrain.new()
	terrain.name = "PlayerRolePitch"
	for n in range(1, 16):
		var niveau := Familiarite.niveau(player, n)
		terrain.couleurs.append(Familiarite.couleur(niveau) if niveau >= 0 else null)
	terrain.principaux = Roster.primary_numbers(player)
	card.add_child(terrain)
	D.place(terrain, zone)
	var places: Array = Carte.MiniTerrain.PLACES
	var rayon := minf(zone.size.x * .085, zone.size.y * .055) + 4
	for i in 15:
		var n := i + 1
		var centre := zone.position + Vector2(places[i].x * zone.size.x, places[i].y * zone.size.y)
		var b := _bouton(card, Rect2(centre - Vector2(rayon, rayon), Vector2(rayon, rayon) * 2), "PlayerRolePitchPost%d" % n, false,
			func(): choisir(app, player, meilleur_role(values, n, player), n))
		b.tooltip_text = "%d · %s · %s · %s" % [n, POSTE[FAMILLE[i]], Familiarite.mot(Familiarite.niveau(player, n)), Notation.texte_note(Notation.lettre_poste(m, player, n, K.owned(player)))]

# --- Apprendre un poste ----------------------------------------------------------------------------------------------

## « Apprendre un poste : <poste> » (choix de Léo du 23/11/2026) : une seule cible à la fois, enregistrée au moteur
## (commande `set_position_learning`, projection `positionLearning`). Les séances de la semaine font progresser la
## familiarité à ce poste, même s'il joue ailleurs le week-end ; sans cible, rien à l'entraînement (les matchs comptent
## toujours). Clic = petite fenêtre des postes, un clic sur un poste l'applique (pas de bouton Valider) ; re-clic sur la
## cible ou ✕ = arrêt. Joueurs de notre effectif seulement, posé à droite du titre de la carte (`fin` = bord droit).
const FENETRE_APPRENDRE := "ApprendrePosteFenetre"

static func cible_apprentissage(player: Dictionary) -> int:
	var c: Variant = player.get("positionLearning")
	return int(c) if (c is int or c is float) and int(c) >= 1 and int(c) <= 15 else 0

## Postes qu'il peut apprendre : ni son poste principal, ni la 1re ligne sans qualification.
static func postes_a_apprendre(player: Dictionary) -> Array[int]:
	var principaux := Roster.primary_numbers(player)
	var front: Variant = player.get("qualifiedFrontRowPositions")
	var sortie: Array[int] = []
	for n in range(1, 16):
		if n in principaux: continue
		if n <= 3 and not (front is Array and n in (front as Array)): continue
		sortie.append(n)
	return sortie

static func apprendre(card: Control, app: Control, player: Dictionary, fin: float) -> void:
	var cible := cible_apprentissage(player)
	var texte := "Apprendre un poste : %d · %s" % [cible, Liste.nom_poste(cible)] if cible > 0 else "Apprendre un poste"
	var largeur := R.largeur(texte, 18, 700) + 36.0
	var x := fin - largeur - (44.0 if cible > 0 else 0.0)
	var bouton := _bouton(card, Rect2(x, 15, largeur, 34), "PlayerLearnPosition", cible > 0, func(): pass)
	bouton.pressed.connect(func(): fenetre_apprendre(card.get_parent() as Control, app, player, bouton))
	bouton.accessibility_name = texte
	var t := D.text(bouton, 18, 24, texte, 18, Charte.CREME if cible > 0 else Charte.IVOIRE, 700, largeur - 20)
	t.name = "PlayerLearnPositionTexte"
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if cible <= 0:
		var cadre := Charte.sans_ombre(C.box(Color.TRANSPARENT, Color(Charte.CREME, .35), 6, 1))
		for s in ["normal", "pressed", "focus"]: bouton.add_theme_stylebox_override(s, cadre)
		return
	var arret := Button.new()
	arret.name = "PlayerLearnPositionStop"
	arret.text = "✕"
	arret.flat = true
	arret.tooltip_text = "Arrêter d'apprendre ce poste"
	arret.accessibility_name = "Arrêter d'apprendre le poste " + Liste.nom_poste(cible)
	arret.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	arret.add_theme_font_size_override("font_size", maxi(12, C.px(22)))
	arret.add_theme_color_override("font_color", Charte.IVOIRE_2)
	arret.pressed.connect(func(): app._command("set_position_learning", {"playerId": str(player.get("id", "")), "numero": null}))
	card.add_child(arret)
	D.place(arret, Rect2(fin - 38.0, 15, 38, 34))

## Petite fenêtre des postes : numéro et poste, note au poste en lettre, barres de familiarité ; la cible en vert.
static func fenetre_apprendre(page: Control, app: Control, player: Dictionary, declencheur: Control = null) -> void:
	if page == null: return
	var postes := postes_a_apprendre(player)
	var cible := cible_apprentissage(player)
	var ligne_h := 46.0
	var hauteur := 96.0 + ligne_h * postes.size() + 20.0
	var fond := Fenetre.ouvrir(page, FENETRE_APPRENDRE, "APPRENDRE UN POSTE", "", 720.0, hauteur, func(): if is_instance_valid(declencheur): declencheur.grab_focus())
	var y := 84.0
	for n: int in postes:
		var choisi := n == cible
		var numero := n
		var ligne := _bouton(fond, Rect2(20, y, 680, ligne_h - 4), "ApprendrePoste_%d" % n, choisi, func():
			app._command("set_position_learning", {"playerId": str(player.get("id", "")), "numero": null if numero == cible else numero})
			Fenetre.fermer(page, FENETRE_APPRENDRE))
		ligne.accessibility_name = "%d · %s%s" % [n, Liste.nom_poste(n), " · en cours, re-clic pour arrêter" if choisi else ""]
		var base := 30.0
		var num := D.text(ligne, 16, base, str(n), 22, Charte.CREME, 800, 40)
		num.add_theme_font_override("font", Charte.TITRE_EXTRA)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(ligne, 66, base, Liste.nom_poste(n), 20, Charte.CREME if choisi else Charte.IVOIRE, 700 if choisi else 600, 260).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var note := Familiarite.poser_note(ligne, 330, base + 1, Notation.lettre_poste(app.model, player, n, true), 22, 44, "ApprendreNote_%d" % n)
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Familiarite.poser(ligne, 392, base, Familiarite.niveau(player, n), 17, "ApprendreFamiliarite_%d" % n)
		for enfant in ligne.get_children():
			if enfant is Control: (enfant as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if choisi:
			var cours := D.text(ligne, 666, base, "✕", 20, Charte.CREME, 800, 30, HORIZONTAL_ALIGNMENT_RIGHT)
			cours.name = "ApprendrePosteArret"
			cours.mouse_filter = Control.MOUSE_FILTER_IGNORE
		y += ligne_h
