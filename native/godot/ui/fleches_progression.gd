extends RefCounted
## Langage de tendance de tout le jeu (choix A de Léo du 07/12/2026 : maquettes fleches-developpement, fleches-survol et
## fleches-centre) : une pastille à chevrons ▲▲ ▲ = ▼ ▼▼.
## Donnée : relevé MENSUEL des qualités (native/engine/releve-qualites.cjs, champ « releve » du joueur), aujourd'hui
## contre le plus ancien relevé des 12 derniers mois, toujours sur les chiffres ARRONDIS que montre la fiche.
##  - Qualité : +2 ou plus ▲▲, +1 ▲, 0 =, −1 ▼, −2 ou moins ▼▼.
##  - Niveau : moyenne arrondie des 36 qualités montrées (jamais la note cachée) : 0 =, 1 à 4 points un chevron, 5 et
##    plus deux. Ce sont les crans du moteur sur 4 semaines (moyenne ≥ 0,05 puis ≥ 0,35 point) × 13 pour 12 mois.
## Sans relevé, qualité en fourchette ou joueur mal connu : aucune pastille (rien d'inventé, rien de plus que ce que
## disent les chiffres). Tendance de saison d'un jeune : en crans de LETTRE (cran_lettres).
## Survol d'une pastille : petite carte (valeur, pastille, les 12 mois en cases colorées), sans clic (bulle_survol.gd).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Bulle = preload("res://ui/bulle_survol.gd")
const Notation = preload("res://ui/notation_staff.gd")

## Encre et opacité du fond de chaque cran (jetons des maquettes choisies).
const ENCRES := {2: Color("2fe88d"), 1: Color("b4e65a"), 0: Color("7cc0f0"), -1: Color("ffa53c"), -2: Color("ff5d57")}
const FONDS := {2: 0.17, 1: 0.15, 0: 0.14, -1: 0.16, -2: 0.17}
const CRANS := [2, 1, 0, -1, -2]
const SIGNES := {2: "▲▲", 1: "▲", 0: "=", -1: "▼", -2: "▼▼"}
## Pastille courante, en unités du gabarit (32 × 22 px de la maquette à 1920).
const TAILLE := Vector2(44, 28)

static var _cache: Dictionary = {}

## Chargé à l'usage : progression_fiche.gd précharge le Centre, qui précharge ce fichier.
static func _p() -> Script:
	return load("res://ui/immersive08/progression_fiche.gd")

## Cran d'un écart (points entiers) : −2 à +2.
static func cran(ecart: float) -> int:
	return clampi(roundi(ecart), -2, 2)

## Cran d'un écart de Niveau (points de la moyenne des 36 qualités).
static func cran_niveau(ecart: int) -> int:
	return signi(ecart) * (2 if absi(ecart) >= 5 else 1) if ecart != 0 else 0

## Cran entre deux valeurs, comparées arrondies : les mois s'additionnent alors exactement au total.
static func _entre(avant: Variant, apres: Variant, niveau: bool) -> int:
	var ecart := roundi(float(apres)) - roundi(float(avant))
	return cran_niveau(ecart) if niveau else cran(ecart)

## Cran d'une série de 13 places (12 mois + aujourd'hui) : null sans aucun relevé avant aujourd'hui.
static func lire(serie: Array, niveau: bool = false) -> Variant:
	if serie.size() < 13 or serie[12] == null: return null
	for v: Variant in serie.slice(0, 12):
		if v != null: return _entre(v, serie[12], niveau)
	return null

## Série du Niveau montré : moyenne arrondie des 36 qualités (arrondies) à chaque place ; [] sans les 36.
static func serie_niveau(qualites: Array) -> Array:
	if qualites.size() != 36: return []
	var sortie: Array = []
	for k in 13:
		var somme := 0
		var compte := 0
		for q: Dictionary in qualites:
			if q.serie[k] == null: continue
			somme += roundi(float(q.serie[k]))
			compte += 1
		sortie.append(float(roundi(somme / 36.0)) if compte == 36 else null)
	return sortie

## Tendance de saison d'un jeune (record de decisions.development) en crans de lettre MONTRÉS, depuis juillet : un cran
## de lettre ▲, deux ou plus ▲▲ ; null si inconnue. Même calcul que la colonne de progression de la Formation.
static func cran_lettres(model: Dictionary, jeune: Dictionary) -> Variant:
	var developpement: Variant = jeune.get("development")
	if not developpement is Dictionary: return null
	var avant := Notation.rang_lettre(Notation.lettre_passee(model, jeune, developpement.get("seasonStart"), true))
	var apres := Notation.rang_lettre(Notation.lettre_champ(jeune, "rating", true, model))
	if avant < 0.0 or apres < 0.0: return null
	return cran(apres - avant)

## Teinte des chevrons empilés d'un effet de séance (seance_effets.gd, classe Fleche).
static func teinte(n: int) -> Color:
	return Charte.GAIN if n > 0 else Charte.PERTE if n < 0 else Color.TRANSPARENT

## {qualites: {clé: {cran, serie, libelle}}, niveau: {cran, serie}} du joueur ; {} sans relevé ou en fourchette. Une
## qualité (ou le niveau) sans relevé passé est absente.
static func donnees(app: Control, player: Dictionary) -> Dictionary:
	var plages: Variant = player.get("attributesV2Range")
	if str(player.get("releve", "")).is_empty() or (plages is Dictionary and not plages.is_empty()) or _p().valeurs(player).is_empty(): return {}
	var cle := "%s|%s|%d|%s" % [player.get("id", ""), player.get("releve", ""), hash(player.get("attributesV2")), app.model.get("meta", {}).get("calendarToday", "")]
	if _cache.has(cle): return _cache[cle]
	if _cache.size() > 400: _cache.clear()
	var qualites := {}
	var liste: Array = _p().qualites(app, player)
	for q: Dictionary in liste:
		var n: Variant = lire(q.serie)
		if n != null: qualites[q.cle] = {"cran": n, "serie": q.serie, "libelle": q.libelle}
	var sortie := {"qualites": qualites}
	var serie := serie_niveau(liste)
	var niveau: Variant = lire(serie, true)
	if niveau != null: sortie["niveau"] = {"cran": niveau, "serie": serie}
	_cache[cle] = sortie
	return sortie

## Pastille posée en unités du gabarit (`zone`) dans `parent`.
static func pastille(parent: Control, zone: Rect2, n: int, nom: String = "") -> Pastille:
	var p := Pastille.new()
	if not nom.is_empty(): p.name = nom
	p.cran = n
	parent.add_child(p)
	D.place(p, zone)
	return p

## Pastille et sa petite carte au survol. `titre` : nom de la qualité ou « Niveau ».
static func poser(app: Control, parent: Control, zone: Rect2, n: int, serie: Array, titre: String, id: String) -> Pastille:
	var p := pastille(parent, zone, n, "Fleche_" + id)
	_survol(app, parent, Rect2(p.position, p.size), serie, titre, n, id)
	return p

## Légende « ▲▲ ▲ = ▼ ▼▼ 12 MOIS » à partir de `x`, centrée sur `milieu` (unités) ; renvoie sa largeur.
static func legende(parent: Control, x: float, milieu: float) -> float:
	var groupe := Control.new()
	groupe.name = "LegendeTendances"
	groupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(groupe)
	for i in CRANS.size():
		pastille(groupe, Rect2(i * (TAILLE.x + 8), 0, TAILLE.x, TAILLE.y), CRANS[i], "LegendeTendance%d" % i)
	var fin := CRANS.size() * (TAILLE.x + 8)
	D.text(groupe, fin + 4, 20, "12 MOIS", 17, Charte.IVOIRE_2, 700, 90)
	D.place(groupe, Rect2(x, milieu - TAILLE.y / 2.0, fin + 94, TAILLE.y))
	return fin + 94

## Bilan « ▲▲ 3  ▲ 12  = 15  ▼ 5  ▼▼ 1 » des crans donnés ; renvoie sa largeur.
static func bilan(parent: Control, x: float, milieu: float, crans: Array) -> float:
	var groupe := Control.new()
	groupe.name = "BilanTendances"
	groupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(groupe)
	var u := 0.0
	for n: int in CRANS:
		pastille(groupe, Rect2(u, 0, TAILLE.x, TAILLE.y), n, "BilanPastille%d" % (n + 2))
		var compte := D.text(groupe, u + TAILLE.x + 5, 22, str(crans.count(n)), 20, Charte.IVOIRE, 700, 34)
		compte.name = "BilanCompte%d" % (n + 2)
		u += TAILLE.x + 44
	D.place(groupe, Rect2(x, milieu - TAILLE.y / 2.0, u, TAILLE.y))
	return u

## Pose la pastille du cran contre le chiffre `label` (déjà placé dans `parent`) et branche la carte au survol.
static func marquer(app: Control, label: Label, n: int, serie: Array, titre: String, id: String) -> void:
	if label == null or not is_instance_valid(label): return
	var police: Font = label.get_theme_font("font")
	var taille := label.get_theme_font_size("font_size")
	var largeur := police.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var gauche := label.position.x
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_RIGHT: gauche = label.position.x + label.size.x - largeur
		HORIZONTAL_ALIGNMENT_CENTER: gauche = label.position.x + (label.size.x - largeur) / 2.0
	var h := maxf(13.0, police.get_ascent(taille) * 0.86)
	_a_gauche(app, label.get_parent() as Control, gauche, label.position.y + police.get_ascent(taille) * 0.6, h, largeur, n, serie, titre, id)

## Même pastille contre une pastille de lettre (Niveau en lettre, notation façon FM) : à sa gauche.
static func marquer_pastille(app: Control, rond: Control, n: int, serie: Array, titre: String, id: String) -> void:
	if rond == null or not is_instance_valid(rond): return
	var h := maxf(13.0, rond.size.y * 0.66)
	_a_gauche(app, rond.get_parent() as Control, rond.position.x, rond.position.y + rond.size.y / 2.0, h, rond.size.x, n, serie, titre, id)

## En pixels : pastille finissant juste avant `gauche`, centrée sur `milieu`.
static func _a_gauche(app: Control, parent: Control, gauche: float, milieu: float, h: float, largeur_cible: float, n: int, serie: Array, titre: String, id: String) -> void:
	var p := Pastille.new()
	p.name = "Fleche_" + id
	p.cran = n
	parent.add_child(p)
	p.size = Vector2(h * 1.55, h)
	p.position = Vector2(gauche - h * 0.2 - p.size.x, milieu - h / 2.0).round()
	_survol(app, parent, Rect2(p.position, Vector2(gauche - p.position.x + largeur_cible, h)), serie, titre, n, id)

## Zone de survol posée sur la pastille (et son chiffre) : carte « 12 mois » (au moins 2 relevés).
static func _survol(app: Control, parent: Control, zone: Rect2, serie: Array, titre: String, n: int, id: String) -> void:
	var points := 0
	for v: Variant in serie: if v != null: points += 1
	if points < 2: return
	var cible := Control.new()
	cible.name = "FlecheSurvol_" + id
	cible.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(cible)
	cible.position = zone.position - Vector2(3, 3)
	cible.size = zone.size + Vector2(6, 6)
	Bulle.lier(cible, "progression:" + id, func(): return courbe(app, serie, titre, n))

## Crans mois par mois (12 cases, la dernière = aujourd'hui) : écart avec le relevé précédent ; null sans relevé.
static func mois_par_mois(serie: Array, niveau: bool = false) -> Array:
	var sortie: Array = []
	var avant: Variant = serie[0] if serie.size() > 0 else null
	for k in range(1, serie.size()):
		var v: Variant = serie[k]
		sortie.append(null if v == null or avant == null else _entre(avant, v, niveau))
		if v != null: avant = v
	return sortie

## Carte au survol (maquette fleches-survol A) : nom, valeur d'aujourd'hui, pastille, 12 mois en cases colorées.
static func courbe(app: Control, serie: Array, titre: String, n: int) -> Control:
	var largeur := 440.0
	var hauteur := 222.0
	var bulle := Panel.new()
	bulle.add_theme_stylebox_override("panel", Charte.ombrer(Charte.style_panneau(Charte.PANNEAU_2, Charte.RAYON_CARTE, 0)))
	bulle.custom_minimum_size = Vector2(largeur, hauteur) * C.density
	bulle.size = bulle.custom_minimum_size
	D.text(bulle, 22, 34, titre.to_upper(), 18, Charte.IVOIRE, 700, 300)
	D.text(bulle, largeur - 22, 34, "12 MOIS", 16, Charte.IVOIRE_2, 700, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	# Niveau (lettre du staff) : jamais de chiffre.
	var x := 22.0
	if titre != "Niveau" and serie[-1] != null:
		var aujourdhui := roundi(float(serie[-1]))
		var chiffre := D.text(bulle, x, 100, str(aujourdhui), 58, Charte.couleur_attribut(aujourdhui), 800, 90)
		chiffre.add_theme_font_override("font", Charte.TITRE_EXTRA)
		chiffre.name = "FlecheCourbeValeur"
		x += 92.0
	pastille(bulle, Rect2(x, 60, 66, 40), n, "FlecheCourbeEcart")
	var cases := mois_par_mois(serie, titre == "Niveau")
	var pas := (largeur - 44.0 + 6.0) / 12.0
	for k in cases.size():
		var c: Pastille = pastille(bulle, Rect2(22 + k * pas, 122, pas - 6, 46), 0 if cases[k] == null else int(cases[k]), "FlecheCourbeMois%d" % k)
		c.plein = true
		c.vide = cases[k] == null
	var etiquettes: Array = _p().etiquettes(_p().mois_courant(app, {}))
	D.text(bulle, 22, 200, str(etiquettes[1]).to_upper(), 16, Charte.IVOIRE_2, 700, 90)
	D.text(bulle, 22 + pas * 6.5, 200, str(etiquettes[7]).to_upper(), 16, Charte.IVOIRE_2, 700, 90, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(bulle, largeur - 22, 200, "AUJ.", 16, Charte.IVOIRE, 700, 80, HORIZONTAL_ALIGNMENT_RIGHT)
	return bulle

## La pastille elle-même, dessinée (aucune police du jeu n'a de chevron). `plein` : case d'un mois (fond franc, signe
## sombre) ; `vide` : mois sans relevé.
class Pastille extends Control:
	const F = preload("res://ui/fleches_progression.gd")
	var cran := 0:
		set(v):
			cran = clampi(v, -2, 2)
			set_meta("cran", cran)
			queue_redraw()
	var plein := false
	var vide := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta("cran", 0)

	func _draw() -> void:
		if size.x < 2 or size.y < 2: return
		var encre: Color = F.ENCRES[cran]
		var fond := StyleBoxFlat.new()
		fond.bg_color = Color(Charte.IVOIRE, 0.08) if vide else encre if plein else Color(encre, F.FONDS[cran])
		fond.set_corner_radius_all(roundi(minf(size.x, size.y) * (0.25 if plein else 0.5)))
		fond.anti_aliasing = true
		draw_style_box(fond, Rect2(Vector2.ZERO, size))
		if vide: return
		if plein: encre = Color("10201d")
		var centre := size / 2.0
		# Côté d'un chevron : la moitié de la hauteur, réduit si deux ne tiennent pas dans la largeur.
		var t := minf(size.y * (0.3 if plein else 0.5), size.x * (0.6 if cran == 0 or absi(cran) == 1 else 0.38))
		if cran == 0:
			var ep := maxf(1.5, t * 0.2)
			for dy in [-t * 0.24, t * 0.24]:
				draw_rect(Rect2(centre.x - t * 0.5, centre.y + dy - ep / 2.0, t, ep), encre)
			return
		var nombre := absi(cran)
		var ecart := maxf(1.0, t * 0.1)
		var gauche := centre.x - (nombre * t + (nombre - 1) * ecart) / 2.0
		var haut := t * 0.82
		# Alignement optique : la masse d'un triangle est vers sa base ; on le remonte (▲) ou le descend (▼) d'un douzième de sa hauteur.
		var decalage := -haut / 12.0 if cran > 0 else haut / 12.0
		for i in nombre:
			var x := gauche + i * (t + ecart)
			var base := centre.y + decalage + (haut / 2.0 if cran > 0 else -haut / 2.0)
			var pointe := centre.y + decalage + (-haut / 2.0 if cran > 0 else haut / 2.0)
			draw_colored_polygon(PackedVector2Array([Vector2(x, base), Vector2(x + t / 2.0, pointe), Vector2(x + t, base)]), encre)

## Chevrons empilés d'une qualité travaillée par une séance (effet annoncé, pas une progression constatée).
class Fleche extends Control:
	const F = preload("res://ui/fleches_progression.gd")
	var cran := 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if cran == 0 or size.x < 1: return
		var couleur := F.teinte(cran)
		var w := size.x
		var h := size.y
		var monte := cran > 0
		var nombre := absi(cran)
		var pas := h / 3.0
		var epaisseur := maxf(2.5, w * 0.24)
		var haut_c := minf(w * 0.5, pas * 0.95)
		var marge := (h - pas * nombre) / 2.0
		for i in nombre:
			var centre := h - marge - pas * (i + 0.5) if monte else marge + pas * (i + 0.5)
			var a := centre + haut_c / 2.0 if monte else centre - haut_c / 2.0
			var b := centre - haut_c / 2.0 if monte else centre + haut_c / 2.0
			draw_polyline(PackedVector2Array([Vector2(epaisseur / 2.0, a), Vector2(w / 2.0, b), Vector2(w - epaisseur / 2.0, a)]), couleur, epaisseur, true)
