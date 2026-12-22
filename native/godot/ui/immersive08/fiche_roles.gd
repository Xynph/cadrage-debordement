extends RefCounted
## Fiche joueur : rôles du poste → qualités clés (idée n° 1 de la revue FM27, option A choisie par Léo le 22/11/2026).
## Même table que le moteur (niveau-calcule.cjs, trois rôles par poste). « Lui donner ce rôle » : commande `set_player_role`,
## joueurs de notre effectif, rôles de son poste principal ; le Niveau montré est alors celui de ce rôle. Chaque rôle
## a quatre qualités clés (vert) et quatre utiles (bleu), prises dans les 36 attributs (attributesV2).
## Note du rôle = NIVEAU AU RÔLE (niveau-calcule.cjs, projection `niveauCalcule.roles` : poids du poste + qualités clés
## et utiles du rôle), montré en LETTRE E- à S+ comme le Niveau (décision de Léo du 24/11/2026 : jamais de chiffre) ;
## à côté, la familiarité au poste du rôle (barres 5 crans, familiarite_poste.gd). « Son rôle » = rôle du Niveau.
## Qualités inconnues (joueur non observé) : lettre estimée par le staff (une seule), ou « ? ». Terrain : couleur de la familiarité au poste.
## Carte Postes : liste des rôles triée par note (style Effectif), qualités du rôle choisi, terrain des 15 postes
## coloré par familiarité ; un clic sur un rôle surligne ses qualités dans la grille des attributs (bandes).
const C = preload("res://ui/immersive08/components.gd")
const Echelle = preload("res://ui/echelle_attributs.gd")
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
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const PastilleAction = preload("res://ui/immersive08/pastille_action.gd")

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
	var texte := Echelle.texte_plage(float(plage.min), float(plage.max)) if en_plage else PlayerAttributes.caption_qualite(valeur)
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

## Rôle qu'on peut lui donner : joueur de notre effectif, rôle de son poste principal, autre que le sien, hors match.
static func donnable(app: Control, player: Dictionary, id: String, son_role: String, notre: bool) -> bool:
	if not notre or son_role.is_empty() or id == son_role or not app._live().is_empty() or bool(player.get("calledUp", false)): return false
	var r := role(id)
	var sien := role(son_role)
	if r.is_empty() or sien.is_empty() or r[1] != sien[1]: return false
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == str(player.get("id", "")): return true
	return false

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
		var donner := donnable(app, player, str(r[0]), son_role, notre)
		D.text(card, COL_X, 86, "%s · %s" % [str(r[2]).to_upper(), POSTE[r[1]].to_upper()], 16, Charte.IVOIRE_2, 700, 330 if donner else 460).name = "PlayerRoleChoisi"
		if donner:
			var bouton := PastilleAction.creer(card, COL_X + COL_PAS + COL_LARGEUR, 62, "Lui donner ce rôle", "", "PlayerRoleDonner", Charte.IVOIRE, Callable(), false, true, true)
			bouton.tooltip_text = ""
			bouton.disabled = app.waiting
			bouton.pressed.connect(func(): app._command("set_player_role", {"playerId": str(player.get("id", "")), "roleId": str(r[0])}))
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

# Petite fenêtre « Terrain » (maquette B choisie par Léo, 08/12/2026) : à gauche les 15 maillots à leur place, colorés
# par familiarité ; un clic sur un maillot lance l'apprentissage (re-clic sur la cible = arrêt). À droite : légende et
# compteurs, poste en cours encadré avec « Arrêter », puis les postes « À portée » (Dépanne au moins).
## Couleurs de la maquette par niveau (0 Inadapté … 4 Naturel) : gris, orange, jaune, turquoise, vert.
const TEINTES := [Color("6f7f7c"), Color("ffa94d"), Color("f5c84c"), Color("3fd0c9"), Color("5fd38d")]
## Places des maillots sur le terrain (part de la largeur et de la hauteur), maillot 1 à 15.
const PLACES := [Vector2(.22, .15), Vector2(.5, .13), Vector2(.78, .15), Vector2(.38, .27), Vector2(.62, .27), Vector2(.17, .37),
	Vector2(.83, .37), Vector2(.5, .42), Vector2(.5, .54), Vector2(.3, .63), Vector2(.1, .84), Vector2(.42, .755), Vector2(.62, .8),
	Vector2(.9, .84), Vector2(.5, .93)]

class Pelouse extends Control:
	const C = preload("res://ui/immersive08/components.gd")
	func _draw() -> void:
		var fond := StyleBoxFlat.new()
		fond.bg_color = Color("2f6b4c")
		fond.set_corner_radius_all(maxi(3, C.px(20)))
		draw_style_box(fond, Rect2(Vector2.ZERO, size))
		for i in [1, 3, 5, 7]:
			draw_rect(Rect2(0, size.y * i / 9.0, size.x, size.y / 9.0), Color("2b6347"))
		var trait_t := Color(1, 1, 1, .35)
		var epais := maxf(1.0, float(C.px(3)))
		draw_line(Vector2(0, size.y * .5), Vector2(size.x, size.y * .5), trait_t, epais)
		for part in [.215, .785]:
			draw_dashed_line(Vector2(0, size.y * part), Vector2(size.x, size.y * part), trait_t, epais, float(C.px(12)))

## Estimation du staff, en mots seulement (jamais de chiffre ni de durée) : [mot, couleur], vide quand le poste est
## acquis. Elle suit les règles réelles (plus le niveau est bas, plus c'est long ; jeunes plus vite, 31 ans et plus
## moins vite ; blessé : aucun entraînement). Lecture seule : ni état ni rejeu.
static func vitesse(player: Dictionary, numero: int) -> Array:
	var niveau := Familiarite.niveau(player, numero)
	if niveau < 0 or niveau >= Familiarite.NATUREL: return []
	var blessure: Variant = player.get("injury", 0)
	if (blessure is int or blessure is float) and float(blessure) > 0.0: return ["En pause · blessé", Charte.PERTE]
	var rang := Familiarite.CONFIRME - niveau
	var age: Variant = player.get("age")
	if age is int or age is float:
		if float(age) <= 23.0: rang -= 1
		elif float(age) >= 31.0: rang += 1
	if rang <= 0: return ["▲▲ rapide", TEINTES[4]]
	if rang == 1: return ["▲ moyen", TEINTES[2]]
	if rang == 2: return ["▲ lent", TEINTES[1]]
	return ["▲ très lent", Charte.IVOIRE_2]

static func _boite(couleur: Color, bord: Color, epaisseur: int, rayon: int) -> StyleBoxFlat:
	var style := Charte.sans_ombre(C.box(couleur, bord, rayon, 0))
	style.set_border_width_all(maxi(1, C.px(epaisseur)) if bord.a > 0 else 0)
	return style

static func _cadre(parent: Control, zone: Rect2, style: StyleBoxFlat, nom := "") -> Panel:
	var p := Panel.new()
	if not nom.is_empty(): p.name = nom
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	D.place(p, zone)
	return p

static func _bloc(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, largeur: float,
		nom := "", alignement: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, base, texte, taille, couleur, 700, largeur, alignement)
	if not nom.is_empty(): l.name = nom
	return l

## Maillot du terrain : bouton (lance ou arrête l'apprentissage), grisé et inerte au poste principal et en 1re ligne
## sans qualification. Survol et focus : liseré crème.
static func _maillot(pelouse: Control, app: Control, player: Dictionary, n: int, centre: Vector2, action: Callable) -> void:
	var sien: bool = n in Roster.primary_numbers(player)
	var libre: bool = n in postes_a_apprendre(player)
	var cible := n == cible_apprentissage(player)
	var niveau := Familiarite.niveau(player, n)
	var b := Button.new()
	b.name = ("ApprendrePoste_%d" if libre else "ApprendrePosteSien_%d" if sien else "ApprendrePosteBloque_%d") % n
	b.focus_mode = Control.FOCUS_ALL if libre else Control.FOCUS_NONE
	b.disabled = not libre
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if libre else Control.CURSOR_ARROW
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	pelouse.add_child(b)
	D.place(b, Rect2(centre.x - 70, centre.y - 49, 140, 98))
	var mot := "★ Son poste" if sien else "Non qualifié" if not libre else Familiarite.mot(niveau)
	var estimation := vitesse(player, n) if libre else []
	b.tooltip_text = "%d · %s · %s%s" % [n, Liste.nom_poste(n), mot, "" if estimation.is_empty() else " · " + str(estimation[0])]
	b.accessibility_name = b.tooltip_text + (" · en cours, re-clic pour arrêter" if cible else "")
	if cible: _cadre(b, Rect2(29, -7, 82, 82), _boite(Color.TRANSPARENT, Charte.CREME, 5, 20), "ApprendrePosteCible")
	var teinte: Color = Charte.CREME if sien else TEINTES[clampi(niveau, 0, 4)]
	var maillot := _cadre(b, Rect2(35, -1, 70, 70), _boite(teinte, Color.TRANSPARENT, 0, 16), "ApprendreMaillot_%d" % n)
	maillot.set_meta("teinte", teinte)
	var numero := _bloc(b, 70, 46, str(n), 34, Charte.ENCRE, 70, "", HORIZONTAL_ALIGNMENT_CENTER)
	numero.add_theme_font_override("font", Charte.TITRE_EXTRA)
	var legende := _bloc(b, 70, 94, mot.to_upper(), 17, Color.WHITE, 170, "ApprendreMot_%d" % n, HORIZONTAL_ALIGNMENT_CENTER)
	legende.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8))
	if not libre: return
	var halo := _cadre(b, Rect2(31, -5, 78, 78), _boite(Color.TRANSPARENT, Color(Charte.CREME, .85), 3, 18), "ApprendreSurvol")
	halo.visible = false
	b.mouse_entered.connect(func(): halo.visible = true)
	b.mouse_exited.connect(func(): halo.visible = b.has_focus())
	b.focus_entered.connect(func(): halo.visible = true)
	b.focus_exited.connect(func(): halo.visible = false)
	b.pressed.connect(action)

static func fenetre_apprendre(page: Control, app: Control, player: Dictionary, declencheur: Control = null) -> void:
	if page == null: return
	var cible := cible_apprentissage(player)
	# Petite fenêtre (1280 × 720) : terrain réduit à 440 px.
	var terrain_l := 880.0 if C.dense() else 750.0
	var hauteur := 1077.0 if C.dense() else 944.0
	var x := 32.0 + terrain_l + 32.0
	var droite := 620.0
	var largeur := x + droite + 32.0
	var fond := Fenetre.ouvrir(page, FENETRE_APPRENDRE, "APPRENDRE UN POSTE", "", largeur, hauteur, func(): if is_instance_valid(declencheur): declencheur.grab_focus())
	var titre := fond.find_child(FENETRE_APPRENDRE + "Titre", false, false) as Label
	titre.position.x = C.px(x)
	titre.size.x = C.px(droite - 70)
	var choisir_poste := func(numero: int):
		app._command("set_position_learning", {"playerId": str(player.get("id", "")), "numero": null if numero == cible_apprentissage(player) else numero})
		Fenetre.fermer(page, FENETRE_APPRENDRE)

	var pelouse := Pelouse.new()
	pelouse.name = "ApprendreTerrain"
	fond.add_child(pelouse)
	D.place(pelouse, Rect2(32, 32, terrain_l, hauteur - 64))
	var compte := [0, 0, 0, 0, 0]
	# 1re ligne sans qualification : comptée à part, comme le libellé de son maillot.
	var non_qualifies := 0
	var libres := postes_a_apprendre(player)
	var siens := Roster.primary_numbers(player)
	for n in range(1, 16):
		var niveau := Familiarite.niveau(player, n)
		if not (n in libres or n in siens): non_qualifies += 1
		elif niveau >= 0: compte[niveau] += 1
		_maillot(pelouse, app, player, n, Vector2(PLACES[n - 1].x * terrain_l, PLACES[n - 1].y * (hauteur - 64)), choisir_poste.bind(n))

	var y := 86.0
	for niveau in range(4, -1, -1):
		_cadre(fond, Rect2(x, y + 3, 20, 20), _boite(TEINTES[niveau], Color.TRANSPARENT, 0, 5))
		_bloc(fond, x + 32, y + 21, "%s · %d" % [Familiarite.mot(niveau).to_upper(), compte[niveau]], 20, TEINTES[niveau], 300, "ApprendreLegende_%d" % niveau)
		y += 32.0
	if non_qualifies > 0:
		_cadre(fond, Rect2(x, y + 3, 20, 20), _boite(TEINTES[0], Color.TRANSPARENT, 0, 5))
		_bloc(fond, x + 32, y + 21, "NON QUALIFIÉ · %d" % non_qualifies, 20, TEINTES[0], 300, "ApprendreLegendeNonQualifie")
		y += 32.0
	y += 14.0

	if cible > 0:
		_encadre_en_cours(fond, page, app, player, cible, Rect2(x, y, droite, 196))
		y += 218.0

	var a_portee: Array[int] = []
	for n: int in postes_a_apprendre(player):
		if Familiarite.niveau(player, n) >= Familiarite.DEPANNE: a_portee.append(n)
	if a_portee.is_empty(): return
	_bloc(fond, x, y + 18, "À PORTÉE", 18, Charte.IVOIRE_2, 300, "ApprendreAPortee")
	y += 28.0
	var pas := clampf((hauteur - 20.0 - y) / a_portee.size(), 32.0, 52.0)
	for n: int in a_portee:
		var choisi := n == cible
		var niveau := Familiarite.niveau(player, n)
		D.line(fond, Vector2(x, y), Vector2(x + droite, y), Color(Charte.CREME, .1))
		var ligne := _bouton(fond, Rect2(x, y + 1, droite, pas - 2), "ApprendreRang_%d" % n, choisi, choisir_poste.bind(n))
		ligne.accessibility_name = "%d · %s%s" % [n, Liste.nom_poste(n), " · en cours, re-clic pour arrêter" if choisi else ""]
		var base := (pas - 2.0) / 2.0 + 8.0
		_bloc(ligne, 10, base, str(n), 22, Charte.CREME if choisi else TEINTES[niveau], 40).add_theme_font_override("font", Charte.TITRE_EXTRA)
		_bloc(ligne, 62, base, Liste.nom_poste(n).to_upper(), 21, Charte.CREME, 330)
		Familiarite.poser_note(ligne, 408, base + 1, Notation.lettre_poste(app.model, player, n, true), 21, 44, "ApprendreNote_%d" % n)
		Familiarite.poser_barres(ligne, droite - 56, base + 2, niveau, 24, "ApprendreFamiliarite_%d" % n, TEINTES[niveau])
		for enfant in ligne.get_children():
			if enfant is Control: (enfant as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		y += pas

## Poste en cours : numéro, nom, note, familiarité, estimation du staff, deux rôles qu'il ouvre (clic = ce rôle sur la
## fiche) et « Arrêter ».
static func _encadre_en_cours(fond: Control, page: Control, app: Control, player: Dictionary, n: int, zone: Rect2) -> void:
	var cadre := _cadre(fond, zone, _boite(Color(TEINTES[4], .12), TEINTES[4], 2, 16), "ApprendreEnCours")
	var niveau := clampi(Familiarite.niveau(player, n), 0, 4)
	var numero := _bloc(cadre, 20, 66, str(n), 58, Charte.CREME, 70)
	numero.add_theme_font_override("font", Charte.TITRE_EXTRA)
	_bloc(cadre, 98, 44, Liste.nom_poste(n).to_upper(), 28, Charte.CREME, zone.size.x - 180, "ApprendreEnCoursPoste")
	_bloc(cadre, 98, 74, "En cours", 18, Charte.IVOIRE_2, 200)
	Familiarite.poser_note(cadre, zone.size.x - 64, 52, Notation.lettre_poste(app.model, player, n, true), 24, 44, "ApprendreEnCoursNote")
	var l := Familiarite.poser_barres(cadre, 20, 122, niveau, 26, "ApprendreEnCoursBarres", TEINTES[niveau])
	var mot := Familiarite.mot(niveau).to_upper()
	_bloc(cadre, 30 + l, 120, mot, 20, TEINTES[niveau], R.largeur(mot, 20, 700) + 6.0)
	var estimation := vitesse(player, n)
	if not estimation.is_empty():
		var debut := 30.0 + l + R.largeur(mot, 20, 700) + 28.0
		_bloc(cadre, debut, 120, str(estimation[0]).to_upper(), 20, estimation[1], zone.size.x - debut - 12, "ApprendreVitesse")
	var arret := Button.new()
	arret.name = "ApprendrePosteArret"
	arret.text = "✕ Arrêter"
	arret.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	arret.add_theme_font_override("font", C.font(700))
	arret.add_theme_font_size_override("font_size", maxi(12, C.px(20)))
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: arret.add_theme_color_override(s, Charte.PERTE if s != "font_hover_color" else Charte.CREME)
	for s in ["normal", "pressed", "focus"]: arret.add_theme_stylebox_override(s, _boite(Color.TRANSPARENT, Charte.PERTE, 2, Charte.RAYON_PILULE))
	arret.add_theme_stylebox_override("hover", _boite(Color(Charte.PERTE, .55), Charte.PERTE, 2, Charte.RAYON_PILULE))
	arret.accessibility_name = "Arrêter d'apprendre le poste " + Liste.nom_poste(n)
	arret.pressed.connect(func():
		app._command("set_position_learning", {"playerId": str(player.get("id", "")), "numero": null})
		Fenetre.fermer(page, FENETRE_APPRENDRE))
	cadre.add_child(arret)
	var large := R.largeur("✕ Arrêter", 20, 700) + 36.0
	D.place(arret, Rect2(zone.size.x - large - 16, 138, large, 46))
	var values := Commune.valeurs(player, "squad")
	var roles := roles_famille(FAMILLE[n - 1]).duplicate()
	var meilleur := meilleur_role(values, n, player)
	roles.sort_custom(func(a: Array, b: Array): return a[0] == meilleur and b[0] != meilleur)
	var xr := 18.0
	for r: Array in roles.slice(0, 2):
		var w := R.largeur(str(r[2]), 19, 700) + 32.0
		if xr + w > zone.size.x - large - 28.0: break
		var id := str(r[0])
		var puce := Button.new()
		puce.name = "ApprendreRole_" + id
		puce.text = str(r[2])
		puce.tooltip_text = "%s · %s" % [r[2], POSTE[r[1]]]
		puce.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		puce.add_theme_font_override("font", C.font(700))
		puce.add_theme_font_size_override("font_size", maxi(12, C.px(19)))
		for s in ["normal", "pressed", "focus"]: puce.add_theme_stylebox_override(s, _boite(Color.TRANSPARENT, Color(Charte.CREME, .3), 2, Charte.RAYON_PILULE))
		puce.add_theme_stylebox_override("hover", _boite(Color(Charte.CREME, .18), Charte.CREME, 2, Charte.RAYON_PILULE))
		puce.pressed.connect(func():
			Fenetre.fermer(page, FENETRE_APPRENDRE)
			choisir(app, player, id, n))
		cadre.add_child(puce)
		D.place(puce, Rect2(xr, 140, w, 42))
		xr += w + 10.0
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
