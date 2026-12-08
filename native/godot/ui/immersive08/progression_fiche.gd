extends RefCounted
## Onglet Développement de la fiche joueur (effectif du club) : « Progression par qualité » (idée FM27 n° 14, option A
## choisie par Léo le 23/11/2026). En haut, la courbe sur 12 mois des qualités cochées (une couleur par qualité) ;
## en dessous, la grille des 36 qualités à cocher, écart sur 12 mois en vert (+) ou rouge (−) à côté de chaque note.
## Un clic coche ou décoche tout de suite.
## Vue « Niveau » : « L'échelle » (choix 22 A de Léo, 07/12/2026) : les lettres E à S en bandes, les six niveaux
## (Amateur → Classe mondiale) en regard, le visage du joueur à sa lettre d'aujourd'hui, ses saisons passées en points et
## une flèche pointillée vers son potentiel ; à droite les 36 qualités avec petite courbe et sens ▲▲ ▲ = ▼ ▼▼.
## Les courbes viennent du relevé mensuel du moteur (native/engine/releve-qualites.cjs, champ « releve » du joueur) :
## un point par mois relevé, plus la valeur d'aujourd'hui. Aucun point inventé : un mois non relevé reste vide (ancienne
## sauvegarde : la courbe commence au chargement).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Notation = preload("res://ui/notation_staff.gd")
const K = preload("res://ui/player_knowledge_text.gd")
const PlayerAttributes = preload("res://ui/player_attributes.gd")
const Academy = preload("res://ui/immersive08/academy_canvas.gd")

const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
## Une couleur franche par qualité cochée (six au plus), jetons de la charte puis rose et citron.
const TEINTES := [Color("5b9bd5"), Color("e0a04a"), Color("a88bd6"), Color("4fb3a9"), Color("e07bb0"), Color("d4e35c")]
const FAMILLES := [Color("e0a04a"), Color("a88bd6"), Color("4fb3a9"), Color("5b9bd5")]
const MAX_COCHES := 6
## Ordre des 36 qualités dans le relevé (releve-qualites.cjs, CLES).
const CLES := ["passing", "receiving", "offload", "tackling", "jackal", "ruckClearout", "ballCarry", "evasion",
	"kickDistance", "kickAccuracy", "goalAccuracy", "ballHandling", "decisions", "anticipation", "vision", "positioning",
	"composure", "discipline", "teamwork", "leadership", "workRate", "acceleration", "topSpeed", "agility", "explosiveness",
	"strength", "endurance", "jumping", "scrumTechnique", "hooking", "lineoutThrow", "lineoutJump", "lineoutLift", "maul",
	"kickChase", "aerialAbility"]
const ALPHA := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
## 13 places sur la courbe : 12 mois relevés (le plus récent en 11) puis aujourd'hui (12).
const PLACES := 13

# --- Relevé ----------------------------------------------------------------------------------------------------------

static func _u2(s: String) -> int:
	return ALPHA.find(s[0]) * 64 + ALPHA.find(s[1])

static func _d1(c: String) -> int:
	return ALPHA.find(c) - 32

static func _entree(dix: Array, e: String) -> void:
	var commun := _d1(e[1])
	for i in 36: dix[i] += commun
	var vues := {}
	var k := 2
	while k + 2 <= e.length():
		var i := ALPHA.find(e[k])
		if i >= 0 and i < 36:
			if not vues.has(i):
				vues[i] = true
				dix[i] -= commun
			dix[i] += _d1(e[k + 1])
		k += 2

## Relevé lu (format de releve-qualites.cjs) : {mois: ["AAAA-MM"…], niveau: [int|null…], qualites: {clé: [float|null…]}},
## du plus ancien au plus récent ; {} si absent ou illisible.
static func releve(player: Dictionary) -> Dictionary:
	var rq := str(player.get("releve", ""))
	var sans := rq.begins_with("~")
	if sans: rq = rq.substr(1)
	var parts := rq.split(",")
	var tete: String = parts[0] if parts.size() > 0 else ""
	if tete.length() != 82 or tete[7] != ":": return {}
	var debut := tete.substr(0, 7)
	var an := debut.substr(0, 4).to_int()
	var m := debut.substr(5, 2).to_int()
	if an < 2000 or m < 1 or m > 12: return {}
	for c in tete.substr(8):
		if ALPHA.find(c) < 0: return {}
	var note := _u2(tete.substr(8, 2))
	var dix: Array = []
	for i in 36: dix.append(_u2(tete.substr(10 + 2 * i, 2)))
	var points: Array = [null if sans else {"note": note, "dix": dix.duplicate()}]
	for k in range(1, parts.size()):
		var e: String = parts[k]
		if e == "~":
			points.append(null)
			continue
		if e.length() < 2: return {}
		note += _d1(e[0])
		_entree(dix, e)
		points.append({"note": note, "dix": dix.duplicate()})
	var mois: Array = []
	var niveau: Array = []
	var qualites := {}
	for c: String in CLES: qualites[c] = []
	for k in points.size():
		var mm := m - 1 + k
		mois.append("%04d-%02d" % [an + floori(mm / 12.0), posmod(mm, 12) + 1])
		var p: Variant = points[k]
		niveau.append(null if p == null else p.note)
		for i in 36: (qualites[CLES[i]] as Array).append(null if p == null else float(p.dix[i]) / 10.0)
	return {"mois": mois, "niveau": niveau, "qualites": qualites}

static func _index_mois(texte: String) -> int:
	return texte.substr(0, 4).to_int() * 12 + texte.substr(5, 2).to_int() - 1

## Mois du jeu (AAAA-MM) ; à défaut, celui du dernier relevé.
static func mois_courant(app: Control, rel: Dictionary) -> String:
	var today := str(app.model.get("meta", {}).get("calendarToday", ""))
	if today.length() >= 7 and today[4] == "-": return today.substr(0, 7)
	var liste: Array = rel.get("mois", [])
	return str(liste[-1]) if not liste.is_empty() else ""

## Série sur les 13 places : relevés du mois courant − 11 au mois courant (null si non relevé), puis `aujourdhui`.
static func places(rel: Dictionary, serie: Array, courant: String, aujourdhui: float) -> Array:
	var sortie: Array = []
	sortie.resize(PLACES)
	sortie.fill(null)
	if not courant.is_empty():
		var fin := _index_mois(courant)
		var liste: Array = rel.get("mois", [])
		for k in liste.size():
			var place := 11 - (fin - _index_mois(str(liste[k])))
			if place >= 0 and place <= 11 and serie[k] != null: sortie[place] = float(serie[k])
	sortie[12] = aujourdhui
	return sortie

## Écart sur 12 mois : aujourd'hui moins le plus ancien relevé de la fenêtre (0 sans relevé).
static func ecart(serie: Array) -> int:
	for v: Variant in serie.slice(0, 12):
		if v != null: return roundi(float(serie[12]) - float(v))
	return 0

static func etiquettes(courant: String) -> Array[String]:
	var sortie: Array[String] = []
	var fin := _index_mois(courant) if not courant.is_empty() else 0
	for k in PLACES: sortie.append(MOIS[posmod(fin - 11 + k, 12)])
	return sortie

static func valeurs(player: Dictionary) -> Dictionary:
	var v: Variant = player.get("attributesV2")
	return v if v is Dictionary and v.size() == 36 else {}

## [{cle, libelle, famille, valeur, ecart, serie (13 places)}] pour les 36 qualités.
static func qualites(app: Control, player: Dictionary) -> Array:
	var v := valeurs(player)
	var rel := releve(player)
	var courant := mois_courant(app, rel)
	var sortie: Array = []
	for f in PlayerAttributes.GROUPS.size():
		for pair: Array in PlayerAttributes.GROUPS[f][1]:
			var valeur: Variant = v.get(pair[0])
			if not (valeur is int or valeur is float): continue
			var brute: Array = rel.get("qualites", {}).get(pair[0], [])
			var s := places(rel, brute, courant, float(valeur))
			sortie.append({"cle": pair[0], "libelle": pair[1], "famille": f, "valeur": float(valeur), "ecart": ecart(s), "serie": s})
	return sortie

## Niveau MONTRÉ sur les 13 places : moyenne arrondie des 36 qualités affichées. Jamais la note du joueur ni celle du
## relevé (la courbe la rendait devinable). Rien en fourchettes (le staff n'est pas sûr) ni sans les 36 qualités.
static func niveau(app: Control, player: Dictionary) -> Array:
	var sortie: Array = []
	sortie.resize(PLACES)
	sortie.fill(null)
	var plages: Variant = player.get("attributesV2Range")
	if plages is Dictionary and not plages.is_empty(): return sortie
	var liste := qualites(app, player)
	if liste.size() != 36: return sortie
	for k in PLACES:
		var somme := 0
		var compte := 0
		for q: Dictionary in liste:
			if q.serie[k] == null: continue
			somme += roundi(float(q.serie[k]))
			compte += 1
		if compte == 36: sortie[k] = float(roundi(somme / 36.0))
	return sortie

# --- État ------------------------------------------------------------------------------------------------------------

static func etat(app: Control, player: Dictionary, liste: Array) -> Dictionary:
	var e: Variant = app.management_ui.get("progression")
	if e is Dictionary and str(e.get("joueur", "")) == str(player.get("id", "")): return e
	var tri := liste.duplicate()
	tri.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.ecart) > int(b.ecart) or (int(a.ecart) == int(b.ecart) and float(a.valeur) > float(b.valeur)))
	var coches: Array = []
	for q: Dictionary in tri.slice(0, 3): coches.append(q.cle)
	var neuf := {"joueur": str(player.get("id", "")), "coches": coches, "vue": "qualites"}
	app.management_ui["progression"] = neuf
	return neuf

static func _basculer(app: Control, e: Dictionary, cle: String) -> void:
	var coches: Array = e.coches
	if cle in coches: coches.erase(cle)
	elif coches.size() < MAX_COCHES: coches.append(cle)
	else:
		coches.pop_front()
		coches.append(cle)
	e.vue = "qualites"
	app._render()

static func _vue(app: Control, e: Dictionary, vue: String) -> void:
	e.vue = vue
	app._render()

static func teinte(e: Dictionary, cle: String) -> Color:
	var i: int = (e.coches as Array).find(cle)
	return TEINTES[i % TEINTES.size()] if i >= 0 else Charte.IVOIRE_3

# --- Courbe ----------------------------------------------------------------------------------------------------------

## Courbe multi-séries : [{valeurs: 13 places (float ou null), couleur, court}], axe Y bas/haut, 12 mois + aujourd'hui.
## Une place vide coupe la ligne ; un point isolé est dessiné en rond.
class Courbe extends Control:
	var series: Array = []
	var etiquettes: Array[String] = []
	var bas := 20.0
	var haut := 100.0
	var pas := 10.0
	## Qualités en fourchette : forme seule, ni graduation ni valeur en bout de courbe.
	var sans_chiffres := false

	func _y(v: float, top: float, bottom: float) -> float:
		return lerpf(bottom, top, inverse_lerp(bas, haut, v))

	func _draw() -> void:
		var font: Font = C.font(600)
		var px := maxi(12, C.px(18))
		var left := float(C.px(56))
		var right := size.x - C.px(150)
		var top := float(C.px(16))
		var bottom := size.y - C.px(40)
		var v := bas
		while v <= haut + .01:
			var y := _y(v, top, bottom)
			draw_line(Vector2(left, y), Vector2(right, y), Color(Charte.FILET, .9), 1.0)
			if not sans_chiffres: draw_string(font, Vector2(0, y + px * .35), str(roundi(v)), HORIZONTAL_ALIGNMENT_RIGHT, left - C.px(12), px, Charte.IVOIRE_3)
			v += pas
		for k in etiquettes.size():
			var x := lerpf(left, right, float(k) / 12.0)
			if k % 2 == 0:
				var mot := "auj." if k == 12 else etiquettes[k]
				var large := font.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				draw_string(font, Vector2(x - large / 2.0, size.y - C.px(8)), mot, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Charte.IVOIRE_2)
				draw_line(Vector2(x, bottom), Vector2(x, bottom + C.px(6)), Charte.IVOIRE_3, 1.0)
		var fin_y: Array[float] = []
		for s: Dictionary in series:
			var vals: Array = s.valeurs
			var couleur: Color = s.couleur
			var epais := maxf(2.0, C.px(4))
			var ligne := PackedVector2Array()
			var dernier := Vector2.ZERO
			for k in vals.size():
				if vals[k] == null:
					_trait(ligne, couleur, epais)
					ligne = PackedVector2Array()
					continue
				dernier = Vector2(lerpf(left, right, float(k) / 12.0), _y(float(vals[k]), top, bottom))
				ligne.append(dernier)
			_trait(ligne, couleur, epais)
			draw_circle(dernier, maxf(3.0, C.px(7)), couleur, true, -1, true)
			# Étiquette en bout de courbe, décalée si elle chevauche la précédente.
			var ey := dernier.y
			for autre: float in fin_y:
				if absf(autre - ey) < px * 1.15: ey = autre + px * 1.15
			fin_y.append(ey)
			var libelle := str(s.get("court", "")) if sans_chiffres else "%s %s" % [str(s.get("court", "")), str(roundi(float(vals[-1])))]
			draw_string(font, Vector2(right + C.px(16), ey + px * .35), libelle, HORIZONTAL_ALIGNMENT_LEFT, C.px(134), px, couleur)

	func _trait(points: PackedVector2Array, couleur: Color, epais: float) -> void:
		if points.size() >= 2: draw_polyline(points, couleur, epais, true)
		elif points.size() == 1: draw_circle(points[0], maxf(2.5, C.px(5)), couleur, true, -1, true)

# --- Pièces ----------------------------------------------------------------------------------------------------------

static func _pilule(parent: Control, zone: Rect2, texte: String, choisi: bool, id: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Charte.texte_moyen() if choisi else C.BODY)
	b.add_theme_font_size_override("font_size", maxi(12, C.px(19)))
	for etat_police in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(etat_police, Charte.PANNEAU if choisi else Charte.IVOIRE_2)
	var fond := C.box(Charte.IVOIRE if choisi else Color.TRANSPARENT, Color.TRANSPARENT if choisi else Color(Charte.CREME, .25), Charte.RAYON_PILULE, 10)
	if not choisi: fond.set_border_width_all(1)
	var survol := C.box(Charte.IVOIRE if choisi else Charte.PANNEAU_2, Color(Charte.CREME, .25), Charte.RAYON_PILULE, 10)
	for s in ["normal", "pressed", "focus"]: b.add_theme_stylebox_override(s, Charte.sans_ombre(fond))
	for s in ["hover", "hover_pressed"]: b.add_theme_stylebox_override(s, Charte.sans_ombre(survol))
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

static func _ligne_bouton(parent: Control, zone: Rect2, id: String, marque: bool, action: Callable, tip: String) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = tip
	var fond := Charte.sans_ombre(C.box(Charte.SELECTION if marque else Color.TRANSPARENT, Color.TRANSPARENT, 6, 0))
	var survol := Charte.sans_ombre(C.box(Charte.PANNEAU_2 if not marque else Color("24473a"), Color(Charte.CREME, .3), 6, 0))
	survol.set_border_width_all(1)
	for s in ["normal", "pressed", "focus"]: b.add_theme_stylebox_override(s, fond)
	for s in ["hover", "hover_pressed"]: b.add_theme_stylebox_override(s, survol)
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

## « +2 » vert, « −1 » rouge ; rien si l'écart est nul.
static func ecart_texte(ecart_: int) -> String:
	return "+%d" % ecart_ if ecart_ > 0 else "−%d" % absi(ecart_) if ecart_ < 0 else ""

static func _ecart(parent: Control, x: float, y: float, ecart_: int, taille: int, largeur: float, id: String) -> void:
	if ecart_ == 0: return
	var l := D.text(parent, x, y, ecart_texte(ecart_), taille, Charte.GAIN if ecart_ > 0 else Charte.PERTE, 800, largeur, HORIZONTAL_ALIGNMENT_RIGHT)
	l.name = id

## `lettre` ({bas, haut}, notation_staff) : Niveau ou Potentiel en pastille ronde de la lettre du staff, comme l'Effectif.
static func _tuile(parent: Control, zone: Rect2, titre: String, chiffre: String, couleur: Color, sous: String, sous_couleur: Color, id: String, action: Callable, lettre: Dictionary = {}) -> void:
	var b := _ligne_bouton(parent, zone, id, false, action, titre)
	b.add_theme_stylebox_override("normal", Charte.sans_ombre(C.box(Color(couleur, .12), Color.TRANSPARENT, Charte.RAYON_CARTE, 0)))
	D.text(parent, zone.position.x + 16, zone.position.y + 26, titre, 15, Charte.IVOIRE_2, 700, zone.size.x - 32)
	if not lettre.is_empty():
		Notation.pastille_note(parent, zone.position.x + 16, zone.position.y + zone.size.y - 22, lettre, 34, id + "Lettre")
	else:
		var n := D.text(parent, zone.position.x + 16, zone.position.y + zone.size.y - 14, chiffre, 38, couleur, 800, 110)
		n.add_theme_font_override("font", Charte.TITRE_FICHE)
	if not sous.is_empty(): D.text(parent, zone.position.x + zone.size.x - 16, zone.position.y + zone.size.y - 18, sous, 21, sous_couleur, 800, 120, HORIZONTAL_ALIGNMENT_RIGHT)

static func _specialisation(card: Control, app: Control, player: Dictionary, zone: Rect2) -> void:
	var record := Academy.professional_progress(app, str(player.get("id", "")))
	var development: Dictionary = record.get("development", {}) if record.get("development") is Dictionary else {}
	var choix := {}
	for option: Variant in development.get("options", []):
		if option is Dictionary: choix[option.get("id")] = option.get("label")
	if choix.is_empty(): return
	var control := Academy._option("ProgressionFocus", "Spécialisation", choix, development.get("focus"), func(value):
		app._command("set_development_focus", {"playerId": record.get("id", player.get("id")), "focus": value}))
	control.disabled = not development.get("available", false)
	card.add_child(control)
	D.place(control, zone)

## Entraînement individuel du moteur (entrainement-cible.cjs) : {poste: {nom, qualites}, role: {nom, cles, utiles},
## designations: [{nom, qualites}]} ; {} sans données.
static func _individuel_donnees(app: Control, player: Dictionary) -> Dictionary:
	var record := Academy.professional_progress(app, str(player.get("id", "")))
	var development: Variant = record.get("development", {})
	var i: Variant = development.get("individuel", {}) if development is Dictionary else {}
	return i if i is Dictionary and i.get("poste") is Dictionary else {}

## Bloc « Entraînement individuel » (24/11/2026) : qualités travaillées au poste, au rôle de jeu (clés puis utiles) et
## aux rôles désignés, en puces à chevron, sans chiffre.
static func _individuel(parent: Control, i: Dictionary, zone: Rect2) -> void:
	var bloc := Control.new()
	bloc.name = "ProgressionIndividuel"
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bloc)
	D.place(bloc, zone)
	D.text(bloc, 0, 22, "ENTRAÎNEMENT INDIVIDUEL", 17, Charte.IVOIRE_3, 700, zone.size.x)
	var y := 36.0
	var lignes: Array = []
	var poste: Dictionary = i.get("poste", {})
	lignes.append(["POSTE · " + str(poste.get("nom", "")).to_upper(), poste.get("qualites", []), Charte.GAIN, "Poste"])
	var role: Variant = i.get("role")
	if role is Dictionary:
		lignes.append(["RÔLE · " + str(role.get("nom", "")).to_upper(), role.get("cles", []), Charte.GAIN, "RoleCle"])
		lignes.append(["", role.get("utiles", []), Color(Charte.GAIN, .55), "RoleUtile"])
	for d: Variant in i.get("designations", []):
		if d is Dictionary: lignes.append([str(d.get("nom", "")).to_upper(), d.get("qualites", []), Charte.GAIN, "Designe"])
	for ligne: Array in lignes:
		if y > zone.size.y - 34: break
		if not str(ligne[0]).is_empty():
			D.text(bloc, 0, y + 20, str(ligne[0]), 16, Charte.IVOIRE_2, 700, zone.size.x).name = "ProgressionIndividuelTitre" + str(ligne[3])
			y += 28
		var x := 0.0
		for cle: Variant in ligne[1]:
			var w := _largeur_puce(str(cle))
			if x + w > zone.size.x and x > 0:
				x = 0
				y += 40
			if y > zone.size.y - 34: break
			_puce(bloc, x, y, str(cle), ligne[2], "ProgressionIndividuel%s_%s" % [ligne[3], cle])
			x += w + 8
		y += 44

static func _largeur_puce(cle: String) -> float:
	return C.font(700).get_string_size(_libelle(cle), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(18))).x / C.density + 50

static func _libelle(cle: String) -> String:
	for groupe: Array in PlayerAttributes.GROUPS:
		for pair: Array in groupe[1]:
			if str(pair[0]) == cle: return str(pair[1])
	return cle

## Puce : chevron (tendance, sans chiffre) + nom de la qualité.
static func _puce(parent: Control, x: float, y: float, cle: String, couleur: Color, id: String) -> void:
	var largeur := _largeur_puce(cle)
	var pilule := D.rect(parent, Rect2(x, y, largeur, 34), Color(couleur, .18), Charte.RAYON_PILULE)
	pilule.name = id
	pilule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chevron = load("res://ui/fleches_progression.gd").Fleche.new()
	chevron.cran = 1
	chevron.modulate = Color(1, 1, 1, couleur.a)
	pilule.add_child(chevron)
	D.place(chevron, Rect2(11, 4, 18, 27))
	D.text(pilule, 36, 24, _libelle(cle), 18, Charte.IVOIRE if couleur.a > .9 else Charte.IVOIRE_2, 700, largeur - 40).mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _court(libelle: String) -> String:
	return libelle if libelle.length() <= 11 else libelle.substr(0, 10).strip_edges() + "."

static func _cadre_y(courbe: Courbe, vals: Array) -> void:
	var nombres: Array = vals.filter(func(x): return x != null)
	if nombres.is_empty(): return
	var lo: float = nombres.min()
	var hi: float = nombres.max()
	courbe.pas = 5.0 if hi - lo <= 25 else 10.0
	courbe.bas = maxf(0.0, floorf((lo - 3) / courbe.pas) * courbe.pas)
	courbe.haut = minf(100.0, ceilf((hi + 3) / courbe.pas) * courbe.pas)

# --- Vue « Niveau » : l'échelle ------------------------------------------------------------------------------------

## Couleur de chaque nom de niveau, d'Amateur à Classe mondiale (maquette choisie).
const COULEURS_PALIER := [Color("ff7b7b"), Color("ffae5e"), Color("e7d35a"), Color("6fe08f"), Color("7db4ff"), Color("c4a0ff")]
const RANGS := 18      ## une marche par lettre, E- à S+
const ECHELLE_HAUT := 84.0
const ECHELLE_BAS := 778.0   ## sous la dernière marche : la place du visage, puis les saisons
const COLONNE_AUJ := 650.0
const PAS_SAISON := 118.0

## Sens sur 12 mois dans le langage du jeu : ▲▲ ▲ = ▼ ▼▼.
static func signe(ecart_: float) -> String:
	if ecart_ >= 2.0: return "▲▲"
	if ecart_ >= 1.0: return "▲"
	if ecart_ <= -2.0: return "▼▼"
	return "▼" if ecart_ <= -1.0 else "="

static func couleur_sens(ecart_: float) -> Color:
	return Charte.GAIN if ecart_ >= 1.0 else Charte.PERTE if ecart_ <= -1.0 else Charte.IVOIRE_3

## Marches de chaque niveau (7 bornes) face aux lettres : les lettres sont relatives à notre effectif (`ref`), les noms
## sont absolus. Le joueur est toujours en face de son niveau (`marche` : sa lettre, `famille` : son niveau, -1 si
## inconnu). Un niveau qui ne tient dans aucune lettre (sous E-, au-dessus de S+) reçoit sa propre marche sans lettre :
## la première borne peut être sous 0 et la dernière au-dessus de 18. Les six noms ont une marche au moins.
static func bornes_paliers(ref: float, marche: int, famille: int) -> Array[int]:
	var b: Array[int] = [0]
	for seuil: float in Notation.SEUILS:
		b.append(clampi(roundi(Notation.REFERENCE + (seuil - ref) / Notation.PAS), 0, RANGS))
	var ancre := 2
	if marche >= 0 and famille >= 0:
		ancre = famille
		if famille > 0: b[famille] = mini(b[famille], marche)
		if famille < 5: b[famille + 1] = maxi(b[famille + 1], marche + 1)
	for k in range(mini(ancre, 4), 0, -1): b[k] = mini(b[k], b[k + 1] - 1)
	for k in range(maxi(ancre + 1, 2), 6): b[k] = maxi(b[k], b[k - 1] + 1)
	b[0] = mini(0, b[1] - 1)
	b.append(maxi(RANGS, b[5] + 1))
	return b

## Saisons passées montrées (les trois dernières), de la plus ancienne à la plus récente : {saison, marche, texte}.
static func saisons_passees(app: Control, player: Dictionary) -> Array:
	var record := Academy.professional_progress(app, str(player.get("id", "")))
	var development: Dictionary = record.get("development", {}) if record.get("development") is Dictionary else {}
	var history: Array = development.get("history", []) if development.get("history") is Array else []
	var sortie: Array = []
	for an: Variant in history.slice(maxi(0, history.size() - 3)):
		if not an is Dictionary: continue
		# Fin de saison en lettre du staff (échelle du Niveau) : jamais le chiffre du moteur.
		var fin := Notation.lettre_passee(app.model, player, an.get("end"))
		if int(fin.bas) < 0: continue
		sortie.append({"saison": an.get("season"), "marche": int(fin.bas),
			"texte": "%s → %s" % [Notation.texte_passe(app.model, player, an.get("start")), Notation.texte_note(fin)]})
	return sortie

static func _saison_courte(saison: Variant) -> String:
	var long := G.season_label(saison)
	return long.substr(2, 2) + "-" + long.right(2) if long.length() == 9 else long

## Traits de l'échelle : parcours des saisons et flèche pointillée vers le potentiel (unités du gabarit).
class Parcours extends Control:
	var points: Array[Vector2] = []
	var fleche_de := Vector2.ZERO
	var fleche_a := Vector2.ZERO

	func _draw() -> void:
		var d := C.density
		if points.size() >= 2:
			var ligne := PackedVector2Array()
			for p in points: ligne.append(p * d)
			draw_polyline(ligne, Charte.IVOIRE, maxf(2.0, 4.0 * d), true)
		if fleche_a == fleche_de: return
		var bleu := COULEURS_PALIER[4]
		var epais := maxf(2.0, 4.0 * d)
		var y := fleche_de.y
		while y > fleche_a.y + 10.0:
			draw_line(Vector2(fleche_de.x, y) * d, Vector2(fleche_de.x, maxf(fleche_a.y, y - 10.0)) * d, bleu, epais, true)
			y -= 19.0
		draw_polyline(PackedVector2Array([(fleche_a + Vector2(-11, 14)) * d, fleche_a * d, (fleche_a + Vector2(11, 14)) * d]), bleu, epais, true)

## Pilule de texte centrée sur `centre_x`, largeur au texte ; `icone` facultative.
static func _etiquette(parent: Control, x: float, y: float, texte: String, couleur: Color, id: String, hauteur: float = 34.0, centree: bool = false, icone: String = "") -> float:
	var largeur := C.font(700).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(20))).x / C.density + 30 + (28 if not icone.is_empty() else 0)
	if centree: x -= largeur / 2.0
	var fond := D.rect(parent, Rect2(x, y, largeur, hauteur), Charte.PANNEAU.lerp(couleur, .2), Charte.RAYON_PILULE)
	fond.name = id
	if not icone.is_empty():
		var symbole := C.icon(icone, 20, couleur)
		symbole.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.add_child(symbole)
		D.place(symbole, Rect2(14, (hauteur - 20) / 2.0, 20, 20))
	D.text(fond, 15 + (28 if not icone.is_empty() else 0), hauteur / 2.0 + 7, texte, 20, couleur.lerp(Charte.IVOIRE, .15), 700, largeur - 24)
	return largeur

static func _echelle(carte: Control, app: Control, player: Dictionary) -> void:
	var note := Notation.resume(app.model, player, true)
	var marche := int(note.niveau)
	var potentiel := int(note.potentiel)
	var famille := int(note.palier.bas)
	var bornes := bornes_paliers(Notation.reference_effectif(app.model), marche, famille)
	var base: int = bornes[0]
	var m := (ECHELLE_BAS - ECHELLE_HAUT) / float(bornes[6] - base)
	var y_borne := func(i: int) -> float: return ECHELLE_BAS - (i - base) * m
	var centre := func(i: int) -> float: return ECHELLE_BAS - (i - base + 0.5) * m
	var echelle := Control.new()
	echelle.name = "ProgressionEchelle"
	echelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(echelle)
	D.place(echelle, Rect2(0, 0, 854, 914))
	# Bandes des lettres.
	for k in 6:
		var teinte_lettre := Notation.couleur(3 * k + 1)
		var haut: float = y_borne.call(3 * (k + 1))
		D.rect(echelle, Rect2(214, haut + 1, 616, 3 * m - 2), Color(teinte_lettre, .15), 4)
		D.rect(echelle, Rect2(214, haut + 1, 6, 3 * m - 2), teinte_lettre, 3)
		Notation.pastille(echelle, 236, haut + 1.5 * m, 3 * k + 1, 36, "ProgressionEchelleLettre%d" % k)
	# Marches hors des lettres (niveau sous E- ou au-dessus de S+).
	for i in range(base, bornes[6]):
		if i < 0 or i >= RANGS: D.rect(echelle, Rect2(214, y_borne.call(i + 1) + 1, 616, m - 2), Color(Charte.IVOIRE, .05), 4)
	# Les six niveaux, en regard.
	for f in 6:
		var haut: float = y_borne.call(bornes[f + 1])
		var h := (bornes[f + 1] - bornes[f]) * m
		var courant := f == famille
		var couleur: Color = COULEURS_PALIER[f]
		D.rect(echelle, Rect2(202, haut + 3, 4, h - 6), couleur, 2).name = "ProgressionPalierBarre%d" % f
		var nom := D.text(echelle, 192, haut + h / 2.0 + (9 if courant else 7), str(Notation.PALIERS[f]).to_upper(), 24 if courant else 19, couleur, 800 if courant else 700, 184, HORIZONTAL_ALIGNMENT_RIGHT)
		nom.name = "ProgressionPalier%d" % f
		nom.set_meta("courant", courant)
		nom.set_meta("marches", Vector2i(bornes[f], bornes[f + 1]))
	if marche < 0:
		D.text(echelle, 522, (ECHELLE_HAUT + ECHELLE_BAS) / 2.0, "?", 64, Charte.IVOIRE_3, 800, 80, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var passees := saisons_passees(app, player)
	var parcours := Parcours.new()
	parcours.name = "ProgressionParcours"
	parcours.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in passees.size():
		parcours.points.append(Vector2(COLONNE_AUJ - PAS_SAISON * (passees.size() - i), centre.call(passees[i].marche)))
	var auj := Vector2(COLONNE_AUJ, centre.call(marche))
	parcours.points.append(auj)
	var loin := potentiel >= 0 and (potentiel - marche) * m >= 76.0
	if loin:
		parcours.fleche_de = auj + Vector2(0, -42)
		parcours.fleche_a = Vector2(auj.x, centre.call(potentiel) + 36)
		if parcours.fleche_a.y > parcours.fleche_de.y - 8: parcours.fleche_a = parcours.fleche_de
	echelle.add_child(parcours)
	D.place(parcours, Rect2(0, 0, 854, 914))
	for i in passees.size():
		var p: Vector2 = parcours.points[i]
		var an: Dictionary = passees[i]
		var point := D.rect(echelle, Rect2(p.x - 11, p.y - 11, 22, 22), Charte.PANNEAU, 11, Charte.IVOIRE)
		(point.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(4)))
		point.name = "ProgressionSaison%d" % i
		point.set_meta("lettre", Notation.texte_lettre(an.marche))
		point.tooltip_text = "%s · %s" % [G.season_label(an.saison), an.texte]
		point.mouse_filter = Control.MOUSE_FILTER_PASS
		# La lettre passe sous le point quand le trait repart vers le haut.
		var dessous: bool = parcours.points[i + 1].y < p.y and p.y + 44 < ECHELLE_BAS
		D.text(echelle, p.x, p.y + (40 if dessous else -20), Notation.texte_lettre(an.marche), 22, Notation.couleur(3 * int(an.marche / 3) + 1), 800, 60, HORIZONTAL_ALIGNMENT_CENTER)
		_colonne_saison(echelle, p.x, an.saison, an.texte, Charte.IVOIRE_3, "ProgressionSaisonBilan%d" % i)
	# Saison en cours : lettre de la reprise → lettre d'aujourd'hui.
	var record := Academy.professional_progress(app, str(player.get("id", "")))
	var development: Dictionary = record.get("development", {}) if record.get("development") is Dictionary else {}
	var reprise := Notation.lettre_passee(app.model, player, development.get("seasonStart"))
	_colonne_saison(echelle, auj.x, app.model.get("meta", {}).get("season"), "%s → %s" % [Notation.texte_note(reprise), Notation.texte_lettre(marche)] if int(reprise.bas) >= 0 else "", Charte.IVOIRE, "ProgressionSaisonCourante")
	# Le joueur, posé sur sa marche.
	D.rect(echelle, Rect2(auj.x - 42, auj.y - 42, 84, 84), Charte.PANNEAU, 42).name = "ProgressionEchelleSocle"
	var visage: Control = load("res://ui/immersive08/centre_visuel.gd").portrait(echelle, Rect2(auj.x - 38, auj.y - 38, 76, 76), player, Notation.couleur(marche), true)
	visage.name = "ProgressionEchelleAuj"
	visage.set_meta("lettre", Notation.texte_lettre(marche))
	# Anneau de la couleur de sa lettre, par-dessus la photo.
	var anneau := D.rect(echelle, Rect2(auj.x - 38, auj.y - 38, 76, 76), Color.TRANSPARENT, 38, Notation.couleur(marche))
	(anneau.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(5)))
	_etiquette(echelle, auj.x + 48, auj.y - 17, "AUJ. · " + Notation.texte_lettre(marche), Charte.GAIN, "ProgressionEchelleAujTexte")
	if potentiel < 0: return
	var lettre_p := Notation.texte_lettre(potentiel)
	if loin:
		var y: float = centre.call(potentiel)
		var disque := Notation.pastille_noeud(echelle, auj.x - 31, y, potentiel, 62, "ProgressionEchellePotentiel")
		disque.set_meta("lettre", lettre_p)
		# « Potentiel » à gauche du disque, à droite si un point de saison occupe la place.
		var gauche := true
		for i in passees.size():
			if parcours.points[i].x > auj.x - 225 and absf(parcours.points[i].y - y) < 44: gauche = false
		_etiquette(echelle, auj.x - 210 if gauche else auj.x + 40, y - 17, "POTENTIEL", COULEURS_PALIER[4], "ProgressionEchellePotentielTexte", 34, false, "star")
	else:
		# Proche de son plafond : une pilule au-dessus du visage (dessous tout en haut de l'échelle).
		var y := auj.y - 84 if auj.y - 84 >= ECHELLE_HAUT - 8 else auj.y + 50
		_etiquette(echelle, auj.x, y, "POTENTIEL " + lettre_p, COULEURS_PALIER[4], "ProgressionEchellePotentiel", 34, true, "star")
		(echelle.get_node("ProgressionEchellePotentiel") as Control).set_meta("lettre", lettre_p)

## Pied d'une colonne : la saison, puis ses lettres de début et de fin.
static func _colonne_saison(parent: Control, x: float, saison: Variant, bilan: String, encre: Color, id: String) -> void:
	D.text(parent, x, ECHELLE_BAS + 46, _saison_courte(saison), 19, encre, 700, 112, HORIZONTAL_ALIGNMENT_CENTER).name = id
	if not bilan.is_empty(): D.text(parent, x, ECHELLE_BAS + 72, bilan, 18, Charte.IVOIRE_2, 700, 114, HORIZONTAL_ALIGNMENT_CENTER).name = id + "Lettres"

## Petite courbe 12 mois d'une qualité (sans chiffre) ; une place vide coupe le trait.
class MiniTrace extends Control:
	var serie: Array = []
	var couleur := Color.WHITE

	func _draw() -> void:
		var nombres: Array = serie.filter(func(x): return x != null)
		if nombres.size() < 2: return
		var lo: float = nombres.min()
		var hi: float = nombres.max()
		# Au moins 4 points d'amplitude : un petit mouvement ne doit pas paraître énorme.
		var jeu := maxf(0.0, 4.0 - (hi - lo)) / 2.0
		lo -= jeu
		hi += jeu
		var ligne := PackedVector2Array()
		for k in serie.size():
			if serie[k] == null: continue
			ligne.append(Vector2(lerpf(1.0, size.x - 1.0, float(k) / 12.0), lerpf(size.y - 2.0, 2.0, inverse_lerp(lo, hi, float(serie[k])))))
		draw_polyline(ligne, couleur, maxf(1.5, C.px(3)), true)

## Panneau de droite de la vue Niveau : les 36 qualités, petite courbe et sens sur 12 mois.
static func _attributs_niveau(carte: Control, app: Control, player: Dictionary, liste: Array, plages: Dictionary, e: Dictionary) -> void:
	var titre := D.text(carte, 24, 50, "ATTRIBUTS", 26, Charte.IVOIRE, 700, 170)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	# Qualités suivies sur la courbe : une pastille chacune, un clic ouvre la courbe.
	var x := 210.0
	var restantes := 0
	for q: Dictionary in liste:
		if not q.cle in e.coches: continue
		var nom := str(q.libelle).to_upper()
		var largeur := C.font(700).get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(18))).x / C.density + 30
		if x + largeur > 850:
			restantes += 1
			continue
		var c := teinte(e, q.cle)
		var pilule := _ligne_bouton(carte, Rect2(x, 24, largeur, 34), "ProgressionSuivie_" + str(q.cle), false, func(): _vue(app, e, "qualites"), str(q.libelle) + " · voir la courbe")
		var fond := Charte.sans_ombre(C.box(Color(c, .18), Color.TRANSPARENT, Charte.RAYON_PILULE, 0))
		for s in ["normal", "pressed", "focus"]: pilule.add_theme_stylebox_override(s, fond)
		D.text(carte, x + 15, 48, nom, 18, c.lerp(Charte.IVOIRE, .25), 700, largeur - 22).mouse_filter = Control.MOUSE_FILTER_IGNORE
		x += largeur + 10
	if restantes > 0: D.text(carte, x, 48, "+%d" % restantes, 18, Charte.IVOIRE_2, 700, 50)
	_specialisation(carte, app, player, Rect2(914, 18, 440, 46))
	var colonne := 651.0
	for f in PlayerAttributes.GROUPS.size():
		var gx := 24.0 + (f / 2) * (colonne + 28)
		var gy := 78.0 + (f % 2) * 414.0
		D.rect(carte, Rect2(gx, gy + 6, 6, 24), FAMILLES[f], 3)
		D.text(carte, gx + 16, gy + 26, str(PlayerAttributes.GROUPS[f][0]).to_upper(), 19, Charte.IVOIRE, 700, colonne - 110)
		if plages.is_empty(): D.text(carte, gx + colonne, gy + 26, "12 MOIS", 15, Charte.IVOIRE_3, 700, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		var j := 0
		for q: Dictionary in liste:
			if int(q.famille) != f: continue
			var y := gy + 36 + j * 40.0
			var coche: bool = q.cle in e.coches
			var c := teinte(e, q.cle)
			var cle := str(q.cle)
			D.rect(carte, Rect2(gx - 6, y + 39, colonne + 12, 1), Color(Charte.FILET, .6))
			_ligne_bouton(carte, Rect2(gx - 6, y + 1, colonne + 12, 38), "ProgressionCoche_" + cle, coche, func(): _basculer(app, e, cle), "%s · %s" % [q.libelle, "retirer de la courbe" if coche else "voir sur la courbe"])
			if coche: D.rect(carte, Rect2(gx + 4, y + 12, 16, 16), c, 8)
			else: D.rect(carte, Rect2(gx + 4, y + 12, 16, 16), Color.TRANSPARENT, 8, Color(Charte.CREME, .45))
			D.text(carte, gx + 32, y + 27, q.libelle, 21, Charte.IVOIRE if coche else Charte.IVOIRE_2, 600 if coche else 500, 330, HORIZONTAL_ALIGNMENT_LEFT, true)
			# Qualités en fourchette : la fourchette seule, ni courbe ni sens (rien de plus que ce que le staff sait).
			var plage: Variant = plages.get(cle)
			if plage is Dictionary and plage.has("min") and plage.has("max"):
				_note_plage(carte, gx + colonne, y + 28, cle, plage)
			else:
				var trace := MiniTrace.new()
				trace.name = "ProgressionTrace_" + cle
				trace.serie = q.serie
				trace.couleur = couleur_sens(q.ecart)
				trace.mouse_filter = Control.MOUSE_FILTER_IGNORE
				carte.add_child(trace)
				D.place(trace, Rect2(gx + 390, y + 9, 140, 22))
				D.text(carte, gx + 566, y + 27, signe(q.ecart), 19, couleur_sens(q.ecart), 800, 56, HORIZONTAL_ALIGNMENT_CENTER).name = "ProgressionSens_" + cle
				D.text(carte, gx + colonne, y + 28, G.n(roundi(float(q.valeur))), 23, Charte.couleur_attribut(q.valeur), 700, 46, HORIZONTAL_ALIGNMENT_RIGHT).name = "ProgressionNote_" + cle
			j += 1

## « 45-49 » (qualités en fourchette), couleur du milieu.
static func _note_plage(parent: Control, droite: float, base: float, cle: String, plage: Dictionary) -> void:
	var texte_plage := "%d-%d" % [int(plage.min), int(plage.max)]
	var en_plage := D.text(parent, droite, base, texte_plage, 21, Charte.couleur_attribut((float(plage.min) + float(plage.max)) / 2.0), 700, 84, HORIZONTAL_ALIGNMENT_RIGHT)
	en_plage.name = "ProgressionNote_" + cle
	en_plage.set_meta("fourchette", true)

static func _construire_niveau(page: Control, app: Control, player: Dictionary, top: float, liste: Array, plages: Dictionary, e: Dictionary) -> void:
	# Petite fenêtre : la page s'arrête au bas des panneaux (la marge du bas de la fiche la faisait défiler).
	if C.dense(): page.custom_minimum_size.y = 1250 * C.density
	var gauche := D.panel(page, Rect2(0, top, 854, 1246 - top), "", "", "", "ProgressionCourbeCarte")
	var titre := D.text(gauche, 24, 50, "PROGRESSION", 26, Charte.IVOIRE, 700, 300)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	_pilule(gauche, Rect2(524, 18, 150, 40), "Qualités", false, "ProgressionVue_qualites", func(): _vue(app, e, "qualites"))
	_pilule(gauche, Rect2(682, 18, 150, 40), "Niveau", true, "ProgressionVue_niveau", func(): _vue(app, e, "niveau"))
	_echelle(gauche, app, player)
	# Repères du bas : sens sur 12 mois (d'après les qualités affichées), lettre d'aujourd'hui vers le potentiel, âge.
	var note := Notation.resume(app.model, player, true)
	var x := 24.0
	var niv := niveau(app, player)
	for v: Variant in niv.slice(0, 12):
		if v == null: continue
		if int(note.niveau) < 0: break
		# 0 =, 1 à 4 points un cran, 5 et plus deux.
		var points := roundi(float(niv[12]) - float(v))
		var d := float(signi(points) * (2 if absi(points) >= 5 else 1))
		x += _etiquette(gauche, x, 862, "%s %s · 12 MOIS" % [signe(d), "EN HAUSSE" if d >= 1.0 else "EN BAISSE" if d <= -1.0 else "STABLE"], Charte.IVOIRE_2 if d == 0.0 else couleur_sens(d), "ProgressionSensNiveau", 38) + 12
		# Forme du Niveau mois par mois (sans chiffre).
		if niv.slice(0, 12).any(func(z: Variant) -> bool: return z != null):
			var fond := D.rect(gauche, Rect2(x, 862, 170, 38), Charte.PANNEAU_2, Charte.RAYON_PILULE)
			var trace := MiniTrace.new()
			trace.name = "ProgressionCourbeNiveau"
			trace.serie = niv
			trace.couleur = Charte.IVOIRE_2 if d == 0.0 else couleur_sens(d)
			trace.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fond.add_child(trace)
			D.place(trace, Rect2(16, 7, 138, 24))
			x += 182
		break
	if int(note.niveau) >= 0 and int(note.potentiel) > int(note.niveau):
		x += _etiquette(gauche, x, 862, "%s → %s" % [Notation.texte_lettre(note.niveau), Notation.texte_lettre(note.potentiel)], COULEURS_PALIER[4], "ProgressionMarge", 38) + 12
	if K.number(player.get("age")):
		_etiquette(gauche, x, 862, "%s ANS" % G.n(player.age), Charte.GAIN, "ProgressionAge", 38)
	var droite := D.panel(page, Rect2(870, top, 1378, 1246 - top), "", "", "", "ProgressionGrille")
	_attributs_niveau(droite, app, player, liste, plages, e)

# --- Onglet ----------------------------------------------------------------------------------------------------------

## Vue « Qualités » : courbe 12 mois en haut, grille des 36 qualités à cocher en dessous ; vue « Niveau » : l'échelle.
static func construire(page: Control, app: Control, player: Dictionary, top: float) -> void:
	var liste := qualites(app, player)
	var plages: Dictionary = player.get("attributesV2Range") if player.get("attributesV2Range") is Dictionary else {}
	var e := etat(app, player, liste)
	if e.vue == "niveau":
		_construire_niveau(page, app, player, top, liste, plages, e)
		return
	var courant := mois_courant(app, releve(player))
	var haut := D.panel(page, Rect2(0, top, 2248, 480), "", "", "", "ProgressionCourbeCarte")
	var titre := D.text(haut, 24, 46, "PROGRESSION · 12 MOIS", 26, Charte.IVOIRE, 700, 520)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	_pilule(haut, Rect2(560, 16, 150, 40), "Qualités", true, "ProgressionVue_qualites", func(): _vue(app, e, "qualites"))
	_pilule(haut, Rect2(720, 16, 150, 40), "Niveau", false, "ProgressionVue_niveau", func(): _vue(app, e, "niveau"))
	var niv := niveau(app, player)
	var gain := ecart(niv)
	# Niveau : lettre du staff et sens de la courbe (▲/▼), jamais le chiffre du moteur.
	_tuile(haut, Rect2(1290, 10, 220, 74), "NIVEAU", G.rating_text(player, true), Charte.IVOIRE, "▲" if gain > 0 else "▼" if gain < 0 else "", Charte.GAIN if gain >= 0 else Charte.PERTE, "ProgressionTuileNiveau", func(): _vue(app, e, "niveau"), Notation.lettre_champ(player, "rating", K.owned(player, true)))
	_tuile(haut, Rect2(1522, 10, 220, 74), "POTENTIEL", G.potential_text(player), Charte.CONFIANCE, "", Charte.IVOIRE, "ProgressionTuilePotentiel", func(): _vue(app, e, "niveau"), Notation.lettre_champ(player, "potential", K.owned(player)))
	_specialisation(haut, app, player, Rect2(1760, 24, 466, 46))
	var courbe := Courbe.new()
	courbe.name = "ProgressionCourbe"
	courbe.etiquettes = etiquettes(courant)
	courbe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Qualités en fourchette (option de carrière) : la courbe part du milieu des fourchettes, jamais un chiffre écrit.
	if not plages.is_empty(): courbe.sans_chiffres = true
	var vals: Array = []
	for q: Dictionary in liste:
		if q.cle in e.coches:
			courbe.series.append({"valeurs": q.serie, "couleur": teinte(e, q.cle), "court": _court(str(q.libelle))})
			vals.append_array(q.serie)
	_cadre_y(courbe, vals)
	haut.add_child(courbe)
	var individuel := _individuel_donnees(app, player)
	D.place(courbe, Rect2(24, 96, 1590 if not individuel.is_empty() else 2200, 370))
	if not individuel.is_empty(): _individuel(haut, individuel, Rect2(1650, 96, 574, 372))
	# Grille des 36 qualités à cocher.
	var bas_y := top + 496
	var grille := D.panel(page, Rect2(0, bas_y, 2248, 1246 - bas_y), "", "", "", "ProgressionGrille")
	var colonne := (2248.0 - 48 - 3 * 28) / 4.0
	for f in PlayerAttributes.GROUPS.size():
		var x := 24 + f * (colonne + 28)
		D.rect(grille, Rect2(x, 18, 6, 26), FAMILLES[f], 3)
		D.text(grille, x + 16, 40, str(PlayerAttributes.GROUPS[f][0]).to_upper(), 18, Charte.IVOIRE, 700, colonne - 100)
		D.text(grille, x + colonne - 70, 40, "12 MOIS", 14, Charte.IVOIRE_3, 700, 80, HORIZONTAL_ALIGNMENT_RIGHT)
		var j := 0
		for q: Dictionary in liste:
			if int(q.famille) != f: continue
			var y := 50 + j * 38.0
			var coche: bool = q.cle in e.coches
			var c := teinte(e, q.cle)
			var cle := str(q.cle)
			_ligne_bouton(grille, Rect2(x - 6, y, colonne + 12, 36), "ProgressionCoche_" + cle, coche, func(): _basculer(app, e, cle), "%s · %s" % [q.libelle, "retirer de la courbe" if coche else "voir sur la courbe"])
			# Case : rond plein à la couleur de la courbe quand coché, anneau vide sinon.
			if coche: D.rect(grille, Rect2(x + 4, y + 8, 20, 20), c, 10)
			else: D.rect(grille, Rect2(x + 4, y + 8, 20, 20), Color.TRANSPARENT, 10, Color(Charte.CREME, .45))
			D.text(grille, x + 36, y + 25, q.libelle, 20, Charte.IVOIRE if coche else Charte.IVOIRE_2, 600 if coche else 500, colonne - 160, HORIZONTAL_ALIGNMENT_LEFT, true)
			# Staff pas encore sûr (qualités en fourchette) : « 45-49 » comme la fiche, sans écart sur 12 mois.
			var plage: Variant = plages.get(cle)
			if plage is Dictionary and plage.has("min") and plage.has("max"):
				_note_plage(grille, x + colonne, y + 26, cle, plage)
			else:
				_ecart(grille, x + colonne - 56, y + 25, int(q.ecart), 18, 70, "ProgressionEcart_" + cle)
				D.text(grille, x + colonne, y + 26, G.n(roundi(float(q.valeur))), 23, Charte.couleur_attribut(q.valeur), 700, 46, HORIZONTAL_ALIGNMENT_RIGHT).name = "ProgressionNote_" + cle
			j += 1
