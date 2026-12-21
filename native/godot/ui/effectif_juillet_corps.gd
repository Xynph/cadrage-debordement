extends RefCounted
## Corps de l'arrêt « Effectif au 1er juillet » (maquette A', choix de Léo du 14/12/2026) : dans la fenêtre TRAITEMENT de
## « Continuer » (continue_progress.gd), à la place du fil. Le moteur (native/engine/effectif-juillet.cjs) donne la
## projection : total aujourd'hui → au 1er juillet, repères par poste (▲ Trou, ◆ Juste), joueurs qui partent, arrivent
## ou montent du centre. Ici, seulement la mise en page, en cercles de joueurs comme le Planificateur : le trou est un
## cercle rouge pointillé « + ». Repère = forme + couleur + mot ; note en lettre du staff (jamais de chiffre) ; aucune
## phrase, aucune bulle, aucun son.
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Notation = preload("res://ui/notation_staff.gd")
const PersonName = preload("res://ui/person_name.gd")

const FOND_BANDE := Color("1b3029")
const CONTOUR_BANDE := Color(0.949, 0.925, 0.863, 0.22)
const FOND_VISAGE := Color("2b3d3a")
const VERT := Color("b6d6b6")
## Largeur utile du corps dans la fenêtre à 1920×1080 (carte de 1400 moins ses marges).
const LARGEUR := 1340.0
const VISAGE := 64.0
const COLONNE := 104.0
const REPERES := {
	"trou": {"signe": "▲", "mot": "Trou", "mots": "trous", "couleur": Charte.PERTE},
	"juste": {"signe": "◆", "mot": "Juste", "mots": "justes", "couleur": Charte.OR},
	"couvert": {"signe": "●", "mot": "Couvert", "mots": "couverts", "couleur": VERT},
}
## « DIR. SPORTIF » : fin de contrat que le directeur sportif (prolongations déléguées) n'a pas encore tranchée ; la lecture ne dit rien de sa décision.
const MOT_DIRECTEUR := "DIR. SPORTIF"
## « À PROLONGER » : « Prolonger » choisi au récap de fin de saison, négocié au passage (rien n'est acquis).
const MOT_VOULU := "À PROLONGER"
const MOTIFS := {"fin": "FIN", "retraite": "RETRAITE", "vente": "VENDU", "libre": "PRÉ-CONTRAT", "pret": "FIN DE PRÊT"}


## Corps complet pour la projection `p` ; `model` : modèle du jeu (portraits, lettres de note).
static func construire(p: Dictionary, model: Dictionary) -> Control:
	var corps := VBoxContainer.new()
	corps.name = "EffectifJuilletCorps"
	corps.add_theme_constant_override("separation", 12)
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var index := _index(model)
	corps.add_child(_totaux(p))
	var bandes: Array = p.get("bandes", []) if p.get("bandes") is Array else []
	var rangee := HBoxContainer.new()
	rangee.name = "EffectifJuilletBandes"
	rangee.add_theme_constant_override("separation", 10)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(rangee)
	var montres := {}
	var faces := {}
	for poste: Variant in bandes:
		if poste is Dictionary: rangee.add_child(_bande(poste, p, index, model, bandes.size(), montres, faces))
	var montres_ids := {}
	for b: Variant in bandes: montres_ids[str((b as Dictionary).id)] = true
	var caches: Array = []
	for q: Variant in p.get("postes", []):
		if q is Dictionary and str(q.repere) != "couvert" and not montres_ids.has(str(q.id)): caches.append(q)
	var aussi := _aussi(p, index, montres, caches)
	if aussi != null: corps.add_child(aussi)
	# Ni bulle ni infobulle au survol (consigne de Léo) : rien de ce corps n'en porte.
	for c: Node in corps.find_children("*", "Control", true, false): (c as Control).tooltip_text = ""
	return corps


## Joueurs du modèle par identifiant : effectif, puis centre de formation.
static func _index(model: Dictionary) -> Dictionary:
	var index := {}
	var academie: Variant = model.get("decisions", {}).get("development", {}).get("academy", []) if model.get("decisions") is Dictionary else []
	for liste: Variant in [academie, model.get("squad", [])]:
		if not liste is Array: continue
		for v: Variant in liste:
			if v is Dictionary and not str(v.get("id", "")).is_empty(): index[str(v.id)] = v
	return index


static func _label(texte: String, taille: int, couleur: Color, police: Font, nom: String = "", alignement := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = texte
	l.horizontal_alignment = alignement
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not nom.is_empty(): l.name = nom
	return l


## 36 → 31, puis les repères : « ▲ 1 trou », « ◆ 2 justes » (forme, couleur et mot).
static func _totaux(p: Dictionary) -> Control:
	var ligne := HBoxContainer.new()
	ligne.name = "EffectifJuilletTotaux"
	ligne.add_theme_constant_override("separation", 18)
	ligne.alignment = BoxContainer.ALIGNMENT_BEGIN
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var total: Dictionary = p.get("total", {}) if p.get("total") is Dictionary else {}
	ligne.add_child(_label(str(int(total.get("aujourdhui", 0))), 64, Charte.IVOIRE, Charte.TITRE_EXTRA, "EffectifJuilletAujourdhui"))
	ligne.add_child(_label("→", 44, Charte.IVOIRE_3, Charte.TITRE_EXTRA))
	# Un « + » derrière le total quand des fins de contrat restent à trancher par le directeur sportif : c'est un plancher.
	ligne.add_child(_label(str(int(total.get("juillet", 0))) + ("+" if int(p.get("ouverts", 0)) > 0 else ""), 64, Charte.IVOIRE, Charte.TITRE_EXTRA, "EffectifJuilletJuillet"))
	var espace := Control.new()
	espace.custom_minimum_size = Vector2(10, 0)
	espace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(espace)
	for cle: String in ["trou", "juste"]:
		var n := int(p.get(cle + "s", 0))
		if n > 0: ligne.add_child(_repere(cle, n))
	return ligne


## Pastille de repère : signe (forme), mot, nombre ; la couleur ne porte jamais seule le sens.
static func _repere(cle: String, n: int) -> Control:
	var r: Dictionary = REPERES[cle]
	var pastille := PanelContainer.new()
	pastille.name = "EffectifJuilletRepere_" + cle
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pastille.add_theme_stylebox_override("panel", Charte.style_pilule(Color(r.couleur, 0.16), Color(r.couleur, 0.55), 14, 4))
	var texte := str(r.signe) + "  " + str(n) + " " + (str(r.mot).to_lower() if n == 1 else str(r.mots))
	pastille.add_child(_label(texte, 22, r.couleur, Charte.TITRE_GRAS, "EffectifJuilletRepereTexte_" + cle))
	return pastille


static func _bande(poste: Dictionary, p: Dictionary, index: Dictionary, model: Dictionary, nombre: int, montres: Dictionary, faces: Dictionary) -> Control:
	var repere: Dictionary = REPERES[str(poste.repere)]
	var carte := PanelContainer.new()
	carte.name = "EffectifJuilletBande_" + str(poste.id)
	carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fond := Charte.style_panneau(FOND_BANDE, 14, 0)
	fond.border_color = CONTOUR_BANDE
	fond.set_border_width_all(1)
	fond.content_margin_left = 14
	fond.content_margin_right = 14
	fond.content_margin_top = 10
	fond.content_margin_bottom = 10
	carte.add_theme_stylebox_override("panel", fond)
	var pile := VBoxContainer.new()
	pile.add_theme_constant_override("separation", 8)
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(pile)
	# Titre : repère, numéros de maillot, poste, nombre de joueurs qui couvriront le poste.
	var titre := HBoxContainer.new()
	titre.add_theme_constant_override("separation", 8)
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_child(titre)
	titre.add_child(_label(str(repere.signe), 20, repere.couleur, Charte.TITRE_GRAS, "EffectifJuilletBandeSigne"))
	titre.add_child(_label(str(poste.nom).to_upper(), 20, Charte.IVOIRE, Charte.TITRE_EXTRA, "EffectifJuilletBandeNom"))
	var colonnes := HBoxContainer.new()
	colonnes.add_theme_constant_override("separation", 6)
	colonnes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_child(colonnes)
	# Colonnes montrées : les mouvements du poste d'abord (départs, arrivées et retours), puis les jeunes qui le couvrent et les
	# joueurs qui restent tant qu'il y a de la place. Un mouvement qui ne tient pas dans sa bande n'est PAS marqué montré : il est
	# nommé dans « Aussi », donc compté une fois (jamais de « +n » de joueurs cachés dans une bande).
	var cap := maxi(3, int((LARGEUR / float(maxi(1, nombre)) - 28.0 - 10.0 * float(nombre - 1) / float(maxi(1, nombre))) / (COLONNE + 6.0)))
	var items: Array = []
	for d: Variant in poste.get("partent", []): items.append({"id": str(d.id), "etat": "part", "motif": str(d.motif), "nom": str(d.nom), "ds": bool(d.get("ds", false)), "voulu": bool(d.get("voulu", false))})
	var sources := {}
	for a: Variant in p.get("arrivants", []):
		if a is Dictionary: sources[str(a.id)] = str(a.get("source", ""))
	for id: Variant in poste.get("arrivent", []): items.append({"id": str(id), "etat": "arrive", "source": str(sources.get(str(id), ""))})
	for id: Variant in poste.get("jeunes", []): items.append({"id": str(id), "etat": "jeune"})
	for id: Variant in poste.get("restent", []): items.append({"id": str(id), "etat": "reste"})
	# Un joueur polyvalent (plusieurs postes en trou ou justes) n'est montré qu'une fois, dans la première bande où il tombe :
	# chaque joueur une seule fois à l'écran, donc chaque mouvement une seule fois dans ce que le joueur lit.
	items = items.filter(func(it: Dictionary) -> bool: return not faces.has(str(it.id)))
	var manque := int(poste.get("manque", 0))
	var place := maxi(1, cap - manque)
	var gardes: Array = items.slice(0, place)
	gardes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return ["part", "reste", "arrive", "jeune"].find(str(a.etat)) < ["part", "reste", "arrive", "jeune"].find(str(b.etat)))
	var numeros: Array = poste.get("numeros", [])
	for it: Dictionary in gardes:
		var joueur: Dictionary = index.get(str(it.id), {})
		var inconnu: Dictionary = (p.get("joueurs", {}) as Dictionary).get(str(it.id), {}) if p.get("joueurs") is Dictionary else {}
		var nom := str(joueur.get("name", inconnu.get("nom", it.get("nom", ""))))
		colonnes.add_child(_colonne(joueur, nom, it, numeros, model, str(poste.id)))
		faces[str(it.id)] = true
		if str(it.etat) in ["part", "arrive"]: montres[str(it.id)] = true
	for k in manque: colonnes.add_child(_trou(str(poste.id), k))
	return carte


## Un joueur : visage rond (anneau selon l'état), nom de famille, lettre du staff, mot d'état.
static func _colonne(joueur: Dictionary, nom: String, it: Dictionary, numeros: Array, model: Dictionary, poste_id: String) -> Control:
	var etat := str(it.etat)
	var col := VBoxContainer.new()
	col.name = "EffectifJuilletJoueur_%s_%s" % [poste_id, str(it.id).validate_node_name()]
	col.custom_minimum_size = Vector2(COLONNE, 0)
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var anneau: Color = {"part": Charte.PERTE, "reste": Color(Charte.IVOIRE, 0.0), "arrive": VERT, "jeune": VERT}[etat]
	var rond := CenterContainer.new()
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rond)
	rond.add_child(_visage(joueur, nom, anneau, etat == "part"))
	var surnom := PersonName.surname(nom) if not nom.is_empty() else "—"
	# Nom entier : le corps rétrécit (jamais sous 14) avant de couper.
	var corps_nom := 17
	while corps_nom > 14 and Charte.TEXTE.get_string_size(surnom, HORIZONTAL_ALIGNMENT_LEFT, -1, corps_nom).x > COLONNE - 4.0: corps_nom -= 1
	var nom_label := _label(surnom, corps_nom, Charte.IVOIRE, Charte.TEXTE, "EffectifJuilletNom", HORIZONTAL_ALIGNMENT_CENTER)
	nom_label.custom_minimum_size = Vector2(COLONNE, 24)
	nom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col.add_child(nom_label)
	# Lettre du staff au poste (jamais de chiffre) ; sans fiche dans le modèle, pas de lettre.
	var puce := Control.new()
	puce.custom_minimum_size = Vector2(COLONNE, 36)
	puce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(puce)
	if not joueur.is_empty():
		# Une seule note par joueur, la même que sur sa fiche (Niveau), jamais une note par poste.
		puce.add_child(_pastille(Notation.lettre_niveau(model, joueur, true), "EffectifJuilletNote", COLONNE / 2.0 - 18.0))
	var mot := ""
	var couleur := Charte.IVOIRE_3
	match etat:
		"part":
			mot = MOT_VOULU if bool(it.get("voulu", false)) else MOT_DIRECTEUR if bool(it.get("ds", false)) else str(MOTIFS.get(str(it.get("motif", "")), "PART"))
			couleur = Charte.PERTE
		"arrive":
			mot = "RETOUR" if str(it.get("source", "")) == "pret" else "ARRIVE"
			couleur = VERT
		"jeune":
			mot = "JEUNE"
			couleur = VERT
	col.add_child(_label(mot, 15, couleur, Charte.TITRE_GRAS, "EffectifJuilletMot", HORIZONTAL_ALIGNMENT_CENTER))
	return col


## Pastille de la lettre du staff (même couleurs que la note partout dans le jeu), dessinée aux unités de la fenêtre :
## Notation.pastille_note suit la densité de la coque, qui ne voit pas l'échelle de cette fenêtre (texte sous 11 px).
static func _pastille(lettre: Dictionary, nom: String, x: float) -> Control:
	var i := int(lettre.get("haut", lettre.get("bas", -1)))
	var rond := Panel.new()
	rond.name = nom
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Notation.couleur(i)
	style.set_corner_radius_all(18)
	rond.add_theme_stylebox_override("panel", style)
	rond.position = Vector2(x, 0)
	rond.size = Vector2(36, 36)
	rond.set_meta("lettre", Notation.texte_note(lettre))
	var texte := _label(Notation.texte_note(lettre), 20, Notation.couleur_texte(i), Charte.TITRE_FICHE, "", HORIZONTAL_ALIGNMENT_CENTER)
	texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rond.add_child(texte)
	return rond


## Visage rond : portrait du jeu (ou initiales sans fiche), anneau de statut, estompé pour un départ.
static func _visage(joueur: Dictionary, nom: String, anneau: Color, parti: bool, diametre: float = VISAGE) -> Control:
	var cadre := Control.new()
	cadre.custom_minimum_size = Vector2(diametre, diametre)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = FOND_VISAGE
	style.set_corner_radius_all(int(diametre))
	fond.add_theme_stylebox_override("panel", style)
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(fond)
	if not joueur.is_empty():
		var image: TextureRect = G.portrait_lazy(int(joueur.get("portraitIndex", 0)), int(diametre * 2.0), joueur)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.set_meta("sans_bulle", true)   ## le chargement progressif (portrait_loader) remplit parfois après coup : sans bulle quand même
		image.tooltip_text = ""
		image.custom_minimum_size = Vector2.ZERO
		fond.add_child(image)
		image.position = Vector2(-diametre * 0.04, 0)
		image.size = Vector2(diametre * 1.08, diametre * 1.12)
		# Un départ : portrait estompé, anneau rouge entier.
		if parti: image.modulate = Color(0.7, 0.8, 0.76, 0.55)
	else:
		var initiale := _label(PersonName.surname(nom).left(1).to_upper() if not nom.is_empty() else "?", int(diametre * 0.45), Charte.IVOIRE_2, Charte.TITRE_EXTRA, "", HORIZONTAL_ALIGNMENT_CENTER)
		initiale.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		initiale.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fond.add_child(initiale)
	# Anneau de statut posé par-dessus le portrait (sinon l'image le recouvre).
	if anneau.a > 0.0:
		var bague := Panel.new()
		var contour := StyleBoxFlat.new()
		contour.bg_color = Color.TRANSPARENT
		contour.border_color = anneau
		contour.set_border_width_all(3)
		contour.set_corner_radius_all(int(diametre))
		bague.add_theme_stylebox_override("panel", contour)
		bague.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bague.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_child(bague)
	if parti and joueur.is_empty(): cadre.modulate = Color(0.7, 0.8, 0.76, 0.5)
	return cadre


## Place à trouver : cercle rouge pointillé « + », mot « Trou » et repère ▲ (forme, couleur et mot).
static func _trou(poste_id: String, k: int) -> Control:
	var col := VBoxContainer.new()
	col.name = "EffectifJuilletTrou_%s_%d" % [poste_id, k]
	col.custom_minimum_size = Vector2(COLONNE, 0)
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rond := CenterContainer.new()
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rond)
	var cercle := Control.new()
	cercle.custom_minimum_size = Vector2(VISAGE, VISAGE)
	cercle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cercle.draw.connect(func() -> void:
		var centre := cercle.size / 2.0
		var rayon := cercle.size.x / 2.0 - 2.0
		cercle.draw_circle(centre, rayon, Color(Charte.PANNEAU, 0.6))
		for q in 14: cercle.draw_arc(centre, rayon, TAU * q / 14.0, TAU * (q + 0.58) / 14.0, 6, Charte.PERTE, 3.0, true))
	rond.add_child(cercle)
	var plus := _label("+", 40, Charte.PERTE, Charte.TITRE_EXTRA, "", HORIZONTAL_ALIGNMENT_CENTER)
	plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cercle.add_child(plus)
	col.add_child(_label("Trou", 17, Charte.PERTE, Charte.TEXTE, "EffectifJuilletTrouNom", HORIZONTAL_ALIGNMENT_CENTER))
	var espace := Control.new()
	espace.custom_minimum_size = Vector2(COLONNE, 36)
	espace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(espace)
	col.add_child(_label("▲", 15, Charte.PERTE, Charte.TITRE_GRAS, "EffectifJuilletTrouSigne", HORIZONTAL_ALIGNMENT_CENTER))
	return col


## « Aussi » : les mouvements (départs, arrivées, retours) qui ne sont pas dans une bande, nommés un à un ; « +n autres » = exactement
## ceux qui ne tiennent pas (départs et arrivées confondus : chaque mouvement est compté une seule fois, dans une bande ou ici).
## Les jeunes du centre ne sont pas des mouvements du total : ils n'y figurent pas. Puis les postes à surveiller que les bandes
## n'ont pas la place de montrer, nommés avec leur repère.
const MAX_NOMS := 4

static func _aussi(p: Dictionary, index: Dictionary, montres: Dictionary, postes_caches: Array) -> Control:
	var reste: Array = []
	for d: Variant in p.get("partants", []):
		if d is Dictionary and not montres.has(str(d.id)): reste.append({"id": str(d.id), "nom": str(d.nom), "mot": (MOT_VOULU if bool(d.get("voulu", false)) else MOT_DIRECTEUR if bool(d.get("ds", false)) else str(MOTIFS.get(str(d.motif), "PART"))).capitalize(), "couleur": Charte.PERTE, "parti": true})
	for a: Variant in p.get("arrivants", []):
		if a is Dictionary and not montres.has(str(a.id)): reste.append({"id": str(a.id), "nom": str(a.nom), "mot": "Retour" if str(a.source) == "pret" else "Arrive", "couleur": VERT, "parti": false})
	if reste.is_empty() and postes_caches.is_empty(): return null
	var ligne := HBoxContainer.new()
	ligne.name = "EffectifJuilletAussi"
	ligne.add_theme_constant_override("separation", 10)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(_label("AUSSI", 15, Charte.IVOIRE_3, Charte.TITRE_GRAS))
	for rang in mini(MAX_NOMS, reste.size()):
		var it: Dictionary = reste[rang]
		var h := HBoxContainer.new()
		h.name = "EffectifJuilletAussiMouvement_%d" % rang
		h.add_theme_constant_override("separation", 6)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var joueur: Dictionary = index.get(str(it.id), {})
		h.add_child(_visage(joueur, str(it.nom), Color(it.couleur, 0.0), bool(it.parti), 30.0))
		h.add_child(_label(PersonName.surname(str(it.nom)), 17, Charte.IVOIRE_2, Charte.TEXTE))
		var pilule := PanelContainer.new()
		pilule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pilule.add_theme_stylebox_override("panel", Charte.style_pilule(Color(it.couleur, 0.16), Color.TRANSPARENT, 8, 1))
		pilule.add_child(_label(str(it.mot), 15, it.couleur, Charte.TITRE_GRAS))
		h.add_child(pilule)
		ligne.add_child(h)
	if reste.size() > MAX_NOMS: ligne.add_child(_label("+%d autres" % (reste.size() - MAX_NOMS), 17, Charte.IVOIRE_2, Charte.TEXTE, "EffectifJuilletAussiPlus"))
	for q: Dictionary in postes_caches:
		var r: Dictionary = REPERES[str(q.repere)]
		ligne.add_child(_label("%s %s" % [r.signe, str(q.nom)], 17, r.couleur, Charte.TEXTE, "EffectifJuilletPosteCache_" + str(q.id)))
	return ligne
