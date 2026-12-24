extends Control
## Fenêtre Traitement d'un imprévu (maquette B choisie par Léo, 08/12/2026) : le temps qui défile s'arrête, la fenêtre
## montre la situation, la ligne des heures (ou des jours) et les choix avec les estimations du staff. Un clic sur une
## ligne choisit et valide (aucun bouton Confirmer), aucun chiffre d'effet exact. SCÈNE OBLIGATOIRE : la fenêtre avale
## souris et clavier, sans croix ni Échap, jusqu'à la décision ; le bouton « ACTION À FAIRE » la rouvre sinon
## (ui/action_obligatoire.gd, type « imprevu »).
## Données : model.clubLife.imprevus.attente (native/engine/imprevus-carriere.cjs) ; commande imprevu_decider {id, choix}.
## Les types de choix et leurs textes viennent du moteur : ici, seulement le dessin.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const Clubs = preload("res://ui/immersive08/dans_le_monde_actus.gd")

const NOM := "ImprevuFenetre"
const FOND := Color("0c1719")
const PAVE := Color("152224")
const ORANGE := Color("f2a53a")
const ROUGE := Color("e0584a")
const TEINTES := {"vert": Color("7fbf7a"), "bleu": Color("5b9bd5"), "rose": Color("e5739f"), "rouge": Color("e0584a"), "violet": Color("a88bd6"), "ambre": Color("f2a53a")}
const FAMILLES := {"car": ["IMPRÉVU · TRANSPORT", Color("f2a53a")], "gel": ["IMPRÉVU · GEL", Color("7cc4ee")], "polemique": ["IMPRÉVU · ARBITRAGE", Color("a88bd6")]}
const IMAGES := {"car": "voyage-bus-equipe", "gel": "stade-pelouse-sec-jour", "polemique": "mail-presse-polemique"}
const JOURS := ["DIM.", "LUN.", "MAR.", "MER.", "JEU.", "VEN.", "SAM."]
const MOIS := ["JANV.", "FÉVR.", "MARS", "AVR.", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
## Aucune photo de pelouse gelée dans la banque : le givre (ou la neige) est posé sur la photo de la pelouse.
const GIVRE := """shader_type canvas_item;
uniform float neige = 0.0;
float hasard(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), f.x), mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float gris = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 froid = mix(c.rgb, vec3(gris) * vec3(0.92, 1.0, 1.14), 0.7);
	float sol = smoothstep(0.66, 0.78, UV.y);
	float plaques = bruit(UV * vec2(9.0, 26.0)) * 0.65 + bruit(UV * vec2(30.0, 90.0)) * 0.35;
	float cristaux = smoothstep(0.55, 0.95, bruit(UV * vec2(260.0, 190.0)));
	float blanc = sol * clamp(0.18 + smoothstep(0.3, 0.8, plaques) * 0.45 + cristaux * 0.25 + neige * 0.4, 0.0, 0.94) + (1.0 - sol) * 0.1;
	COLOR = vec4(mix(froid, vec3(0.88, 0.93, 0.98), blanc), c.a);
}"""
const LIBRES := [KEY_TAB, KEY_BACKTAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]

var app: Control
var _signature := ""
## Échelle de la fenêtre, calculée sur sa propre taille (la coque ne la recalcule pas à chaque redimensionnement).
var _densite := 1.0

## Imprévu qui attend une réponse ({} sinon).
static func attente(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var bloc: Variant = vie.get("imprevus") if vie is Dictionary else null
	var a: Variant = bloc.get("attente") if bloc is Dictionary else null
	return a if a is Dictionary else {}

static func ouvert(app_: Node) -> Control:
	var noeud := app_.get_node_or_null(NOM) as Control
	return noeud if noeud != null and not noeud.is_queued_for_deletion() else null

## Ouvre la fenêtre si un imprévu attend ; rend vrai quand elle est à l'écran.
static func ouvrir(app_: Control) -> bool:
	if not is_instance_valid(app_) or attente(app_.model).is_empty(): return false
	var fenetre := ouvert(app_)
	if fenetre == null:
		fenetre = load("res://ui/imprevu_fenetre.gd").new()
		fenetre.name = NOM
		fenetre.app = app_
		app_.add_child(fenetre)
		fenetre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app_.move_child(fenetre, app_.get_child_count() - 1)
	return true

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	preload("res://ui/petite_fenetre.gd").rendre_muet(self)

func _ready() -> void:
	_rendre()

func _process(_delta: float) -> void:
	if not is_instance_valid(app): return
	var a := attente(app.model)
	if a.is_empty():
		app.remove_child(self)
		queue_free()
		return
	var signature := _empreinte(a)
	if signature != _signature: _rendre()

func _empreinte(a: Dictionary) -> String:
	return "%s|%s|%s" % [str(a.get("id", "")), app.waiting, get_viewport_rect().size]

func _input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed: return
	var code: int = touche.keycode if touche.keycode != 0 else touche.physical_keycode
	if not (code in LIBRES) or touche.ctrl_pressed or touche.alt_pressed: get_viewport().set_input_as_handled()

func _unhandled_key_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

# ---- Dessin -------------------------------------------------------------------------------------------------------

static func date_courte(iso: String) -> String:
	if iso.length() < 10: return ""
	var d := Time.get_datetime_dict_from_datetime_string(iso.left(10), true)
	return "%s %d %s" % [JOURS[int(d.get("weekday", 0))], int(d.day), MOIS[int(d.month) - 1]]

static func _jour_apres(iso: String, jours: int) -> String:
	var t := Time.get_unix_time_from_datetime_string(iso.left(10) + "T12:00:00")
	return Time.get_date_string_from_unix_time(int(t) + jours * 86400)

static func _minutes(heure: String) -> int:
	return int(heure.left(2)) * 60 + int(heure.right(2))

static func _milliers(n: int) -> String:
	var s := str(n)
	return s if s.length() <= 3 else s.left(s.length() - 3) + " " + s.right(3)

static func _fond(couleur: Color, rayon: int, marge_x: int = 0, marge_y: int = 0, contour: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = couleur
	style.border_color = contour
	style.set_border_width_all(1 if contour.a > 0 else 0)
	style.set_corner_radius_all(999 if rayon >= 900 else maxi(3, C.px(Charte.concentrique(rayon))))   ## coins concentriques, sans liseré sur les cartes
	style.anti_aliasing = true
	style.content_margin_left = C.px(marge_x)
	style.content_margin_right = C.px(marge_x)
	style.content_margin_top = C.px(marge_y)
	style.content_margin_bottom = C.px(marge_y)
	return style

static func _panneau(style: StyleBox) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func _texte(texte: String, taille: int, couleur: Color = Charte.IVOIRE, graisse: int = 800) -> Label:
	var l := C.label(texte, taille, couleur, true, graisse)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

## Pastille : texte coloré sur voile de sa teinte.
static func _pastille(texte: String, teinte: Color, nom: String = "", plein: bool = false) -> PanelContainer:
	var p := _panneau(_fond(teinte if plein else Color(teinte, 0.14), 999, 16, 4, Color(teinte, 0.55)))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := _texte(texte.to_upper(), 22, Charte.ENCRE if plein else teinte)
	if not nom.is_empty(): l.name = nom
	p.add_child(l)
	return p

func _rendre() -> void:
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	var a := attente(app.model)
	if a.is_empty(): return
	_signature = _empreinte(a)
	var avant := C.density
	var taille := get_viewport_rect().size
	C.configure(taille.y, taille.x)
	_densite = C.density
	var voile := ColorRect.new()
	voile.color = Color(0, 0, 0, .72)
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := _fond(FOND, 22, 30, 24, Color("3d524f"))
	style.set_border_width_all(maxi(1, C.px(2)))
	var carte := _panneau(style)
	carte.name = NOM + "Carte"
	carte.mouse_filter = Control.MOUSE_FILTER_STOP
	carte.custom_minimum_size = Vector2(minf(C.px(1860), get_viewport_rect().size.x - 24.0), 0)
	centre.add_child(carte)
	var colonne := C.v(20)
	carte.add_child(colonne)
	colonne.add_child(_entete(a))
	var haut := C.h(30)
	haut.add_child(_image(a))
	haut.add_child(_situation(a))
	colonne.add_child(haut)
	colonne.add_child(_ligne_du_temps(a))
	colonne.add_child(_tableau(a))
	C.density = avant

func _entete(a: Dictionary) -> Control:
	var rangee := C.h(20)
	rangee.add_child(_texte("TRAITEMENT", 50))
	var arrete := _panneau(_fond(ROUGE, 999, 18, 4))
	arrete.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dedans := C.h(6)
	for i in 2:
		var barre := ColorRect.new()
		barre.color = Charte.ENCRE
		barre.custom_minimum_size = Vector2(C.px(6), C.px(20))
		barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dedans.add_child(barre)
	var mot := _texte("TEMPS ARRÊTÉ", 22, Charte.ENCRE)
	mot.name = NOM + "Arret"
	dedans.add_child(mot)
	arrete.add_child(dedans)
	rangee.add_child(arrete)
	var famille: Array = FAMILLES.get(str(a.type), FAMILLES.car)
	rangee.add_child(_pastille(str(famille[0]), famille[1], NOM + "Famille"))
	var vide := Control.new()
	vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(vide)
	var quand := _texte("%s · %s" % [date_courte(str(a.date)), str(a.heure)], 50, Charte.OR)
	quand.name = NOM + "Date"
	rangee.add_child(quand)
	return rangee

func _image(a: Dictionary) -> Control:
	var cadre := Control.new()
	cadre.name = NOM + "Image"
	cadre.custom_minimum_size = Vector2(C.px(700), C.px(430))
	cadre.clip_contents = true
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var photo := TextureRect.new()
	photo.texture = BanqueImages.texture(str(IMAGES.get(str(a.type), "")))
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if str(a.type) == "gel":
		var shader := Shader.new()
		shader.code = GIVRE
		var matiere := ShaderMaterial.new()
		matiere.shader = shader
		matiere.set_shader_parameter("neige", 1.0 if str(a.cause) == "neige" else 0.0)
		photo.material = matiere
	cadre.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return cadre

func _situation(a: Dictionary) -> Control:
	var pave := _panneau(_fond(PAVE, 14, 32, 22))
	pave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var colonne := C.v(16)
	pave.add_child(colonne)
	var titre := _texte(str(a.titre).to_upper(), 76)
	titre.name = NOM + "Titre"
	colonne.add_child(titre)
	var pastilles := C.h(12)
	pastilles.add_child(_pastille(str(a.causeLibelle), ORANGE, NOM + "Cause"))
	if str(a.type) == "gel":
		var dur := str(a.get("expert", "")) == "dur"
		pastilles.add_child(_pastille("Expert : gel sévère" if dur else "Expert : gel léger", ROUGE if dur else TEINTES.vert, NOM + "Expert"))
		if a.has("spectateurs"): pastilles.add_child(_pastille("%s spectateurs attendus" % _milliers(int(a.spectateurs)), TEINTES.rose))
	if str(a.type) == "polemique" and a.get("arbitre") is Dictionary:
		pastilles.add_child(_pastille("Arbitre : %s %s" % [str(a.arbitre.civilite), str(a.arbitre.nom)], TEINTES.bleu, NOM + "Arbitre"))
	colonne.add_child(pastilles)
	var match_ := C.h(18)
	var club: Variant = Clubs.index_clubs(app.model).get(Clubs._cle_id(a.adversaireId), {})
	var blason: Control = GameSkin.crest(club if club is Dictionary and not club.is_empty() else {"id": a.adversaireId, "name": a.adversaire}, C.px(76))
	blason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	match_.add_child(blason)
	var noms := C.v(0)
	var adversaire := _texte(str(a.adversaire).to_upper(), 38)
	adversaire.name = NOM + "Adversaire"
	noms.add_child(adversaire)
	var lieu := "Domicile" if bool(a.domicile) else "Extérieur"
	var detail := "%s · coup d’envoi %s" % [lieu, str(a.coupDEnvoi)] if str(a.type) != "polemique" else "%s · %s" % [lieu, date_courte(str(a.match)).capitalize()]
	noms.add_child(_texte(detail, 26, Charte.IVOIRE_2, 600))
	match_.add_child(noms)
	colonne.add_child(match_)
	var chiffres := C.h(60)
	match str(a.type):
		"car":
			chiffres.add_child(_chiffre("ARRIVÉE ESTIMÉE", "%s – %s" % [a.arrivee[0], a.arrivee[1]], ORANGE, NOM + "Arrivee"))
			chiffres.add_child(_chiffre("PRÉSENCE AU STADE AVANT", str(a.presence), ROUGE))
		"gel":
			chiffres.add_child(_chiffre("MATCH", date_courte(str(a.match)), TEINTES.bleu))
			chiffres.add_child(_chiffre("RÉPONSE AVANT", date_courte(str(a.echeance)), ORANGE))
		"polemique":
			chiffres.add_child(_chiffre("SCORE FINAL", "%d – %d" % [int(a.pour), int(a.contre)], ROUGE, NOM + "Score"))
			chiffres.add_child(_chiffre("LE FAIT", "%de minute" % int(a.minute), ORANGE))
	colonne.add_child(chiffres)
	return pave

func _chiffre(libelle: String, valeur: String, teinte: Color, nom: String = "") -> Control:
	var colonne := C.v(0)
	colonne.add_child(_texte(libelle, 22, Charte.IVOIRE_2, 700))
	var v := _texte(valeur, 62, teinte)
	if not nom.is_empty(): v.name = nom
	colonne.add_child(v)
	return colonne

## Ligne des heures (car) ou des jours (gel, polémique) : repères [part, haut, bas, teinte], plage hachurée.
func _ligne_du_temps(a: Dictionary) -> Control:
	var reperes: Array = []
	var plage := Vector2(-1, -1)
	var fin := -1.0
	if str(a.type) == "car":
		var debut := _minutes(str(a.heure))
		var total := maxf(1.0, float(_minutes(str(a.limite)) - debut))
		var part := func(heure: String) -> float: return clampf((_minutes(heure) - debut) / total, 0.0, 1.0)
		reperes = [[0.0, str(a.heure), "MAINTENANT", Charte.IVOIRE], [part.call(str(a.presence)), str(a.presence), "PRÉSENCE", ROUGE],
			[part.call(str(a.coupDEnvoi)), str(a.coupDEnvoi), "COUP D’ENVOI", TEINTES.vert], [1.0, str(a.limite), "AU PLUS TARD", ROUGE]]
		plage = Vector2(part.call(str(a.arrivee[0])), part.call(str(a.arrivee[1])))
		fin = part.call(str(a.coupDEnvoi))
	elif str(a.type) == "gel":
		reperes = [[0.0, date_courte(str(a.date)), "ALERTE", Charte.IVOIRE], [0.34, date_courte(str(a.echeance)), "DERNIÈRE RÉPONSE", ORANGE],
			[0.68, date_courte(str(a.match)), "MATCH", TEINTES.vert], [1.0, date_courte(_jour_apres(str(a.match), 3)), "FACTURE", TEINTES.rose]]
	else:
		reperes = [[0.0, date_courte(str(a.match)), "MATCH", Charte.IVOIRE_2], [0.3, date_courte(str(a.date)), "MAINTENANT", Charte.IVOIRE],
			[0.62, date_courte(str(a.echeance)), "DERNIÈRE RÉPONSE", ORANGE], [1.0, "≈ 1 SEMAINE", "SUITES", ROUGE]]
	var pave := _panneau(_fond(PAVE, 14, 22, 12))
	pave.name = NOM + "Temps"
	var ligne := Control.new()
	ligne.custom_minimum_size = Vector2(0, C.px(128))
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pave.add_child(ligne)
	ligne.draw.connect(_dessiner_ligne.bind(ligne, reperes, plage, fin))
	ligne.resized.connect(ligne.queue_redraw)
	return pave

func _dessiner_ligne(ligne: Control, reperes: Array, plage: Vector2, fin: float) -> void:
	var avant := C.density
	C.density = _densite
	var police: Font = C.font(800)
	var corps := C.font_px(28)
	var petit := C.font_px(21)
	var l := ligne.size.x
	var y := ligne.size.y * 0.5
	var epais := maxf(4.0, C.px(12))
	var x := func(part: float) -> float: return part * l
	ligne.draw_rect(Rect2(0, y - epais / 2.0, l, epais), Color("2f3f40"))
	if fin >= 0.0: ligne.draw_rect(Rect2(x.call(fin), y - epais / 2.0, l - x.call(fin), epais), ROUGE)
	if plage.x >= 0.0:
		var zone := Rect2(x.call(plage.x), y - epais * 1.2, maxf(epais, x.call(plage.y) - x.call(plage.x)), epais * 2.4)
		ligne.draw_rect(zone, Color(ORANGE, 0.5))
		var pas := maxf(8.0, C.px(26))
		var h := zone.position.x
		while h < zone.end.x - pas * 0.5:
			ligne.draw_line(Vector2(h, zone.end.y), Vector2(minf(h + zone.size.y, zone.end.x), zone.position.y), ORANGE, pas * 0.4, true)
			h += pas
	var largeur_marque := maxf(3.0, C.px(9))
	# Textes : à gauche au premier repère, à droite au dernier, centrés entre les deux ; décalés s'ils se touchent.
	var droite_haut := -INF
	var droite_bas := -INF
	for i in reperes.size():
		var r: Array = reperes[i]
		var px := clampf(x.call(float(r[0])), largeur_marque / 2.0, l - largeur_marque / 2.0)
		ligne.draw_rect(Rect2(px - largeur_marque / 2.0, y - C.px(30), largeur_marque, C.px(60)), r[3])
		for rang: Array in [[str(r[1]), corps, corps, r[3], true], [str(r[2]), petit, ligne.size.y - C.px(4), Charte.IVOIRE_2, false]]:
			var w := police.get_string_size(rang[0], HORIZONTAL_ALIGNMENT_LEFT, -1, rang[1]).x
			var gauche := 0.0 if i == 0 else (l - w if i == reperes.size() - 1 else px - w / 2.0)
			gauche = clampf(maxf(gauche, (droite_haut if rang[4] else droite_bas) + C.px(18)), 0.0, l - w)
			if rang[4]: droite_haut = gauche + w
			else: droite_bas = gauche + w
			ligne.draw_string(police, Vector2(gauche, rang[2]), rang[0], HORIZONTAL_ALIGNMENT_LEFT, -1, rang[1], rang[3])
	C.density = avant

## Largeurs relatives des colonnes : choix, (arrivée ou coût), jauges, avis.
func _poids(a: Dictionary) -> Array:
	var poids: Array = [2.7]
	if str(a.type) != "polemique": poids.append(1.3)
	for colonne in a.colonnes: poids.append(1.15)
	poids.append(1.35)
	return poids

func _cellule(contenu: Control, poids: float) -> Control:
	var boite := Control.new()
	boite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	boite.size_flags_stretch_ratio = poids
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.clip_contents = true
	boite.add_child(contenu)
	contenu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return boite

func _centrer(contenu: Control) -> Control:
	var colonne := VBoxContainer.new()
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	colonne.add_theme_constant_override("separation", 0)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	colonne.add_child(contenu)
	return colonne

func _tableau(a: Dictionary) -> Control:
	var pave := _panneau(_fond(Color("101c1e"), 14, 0, 0, Color("2b3d3e")))
	pave.name = NOM + "Choix"
	var colonne := C.v(0)
	pave.add_child(colonne)
	var poids := _poids(a)
	var tetes: Array = [[{"car": "QUE FAIT LE CAR ?", "gel": "QUE FAIT LE CLUB ?", "polemique": "QUE DIS-TU ?"}.get(str(a.type), ""), Charte.IVOIRE_2]]
	if str(a.type) == "car": tetes.append(["ARRIVÉE ESTIMÉE", ORANGE])
	elif str(a.type) == "gel": tetes.append(["COÛT ESTIMÉ", ORANGE])
	for c in a.colonnes: tetes.append([str(c.titre).to_upper(), TEINTES.get(str(c.teinte), Charte.IVOIRE_2)])
	tetes.append(["AVIS DU STAFF", Charte.OR])
	var entete := _panneau(_fond(Color(0, 0, 0, 0), 6, 24, 0))
	entete.custom_minimum_size = Vector2(0, C.px(54))
	var rangee := C.h(18)
	entete.add_child(rangee)
	for i in tetes.size():
		var l := _texte(str(tetes[i][0]), 22, tetes[i][1])
		rangee.add_child(_cellule(l, poids[i]))
	colonne.add_child(entete)
	for choix in a.choix: colonne.add_child(_ligne_choix(a, choix, poids))
	return pave

func _ligne_choix(a: Dictionary, choix: Dictionary, poids: Array) -> Control:
	var bouton := Button.new()
	bouton.name = NOM + "Choix_" + str(choix.id)
	bouton.custom_minimum_size = Vector2(0, C.px(100))
	bouton.disabled = app.waiting
	bouton.focus_mode = Control.FOCUS_ALL
	var conseille := bool(choix.get("conseille", false))
	for etat: Array in [["normal", Color("24393a") if conseille else PAVE], ["hover", Color("2e4a4c")], ["pressed", Color("1d392e")], ["disabled", PAVE]]:
		var style := _fond(etat[1], 3)
		style.border_color = Charte.OR if conseille else Color("2b3d3e")
		style.border_width_top = 1
		style.border_width_left = maxi(3, C.px(7)) if conseille else 0
		if conseille:
			style.border_width_top = 0
		bouton.add_theme_stylebox_override(etat[0], style)
	var focus := _fond(Color(0, 0, 0, 0), 3, 0, 0, Charte.OR)
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.pressed.connect(_choisir.bind(str(a.id), str(choix.id)))
	var marge := MarginContainer.new()
	marge.add_theme_constant_override("margin_left", C.px(24))
	marge.add_theme_constant_override("margin_right", C.px(24))
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bouton.add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rangee := C.h(18)
	marge.add_child(rangee)
	var nom := C.v(0)
	nom.add_child(_texte(str(choix.libelle), 34))
	nom.add_child(C.label(str(choix.precision), 21, Charte.IVOIRE_2, false))
	var i := 0
	rangee.add_child(_cellule(_centrer(nom), poids[i]))
	if str(a.type) == "car":
		i += 1
		rangee.add_child(_cellule(_centrer(_texte("%s – %s" % [choix.arrivee[0], choix.arrivee[1]], 34, ORANGE)), poids[i]))
	elif str(a.type) == "gel":
		i += 1
		var cout := int(choix.get("cout", 0))
		rangee.add_child(_cellule(_centrer(_texte("≈ %d k€" % roundi(cout / 1000.0) if cout > 0 else "Aucun", 34, ORANGE)), poids[i]))
	var jauges: Array = choix.jauges
	for k in jauges.size():
		i += 1
		var teinte: Color = TEINTES.get(str(a.colonnes[k].teinte), Charte.IVOIRE)
		rangee.add_child(_cellule(_centrer(_jauge(int(jauges[k].n), str(jauges[k].mot), teinte)), poids[i]))
	i += 1
	var avis: Dictionary = choix.avis
	var ton := str(avis.ton)
	var bloc := C.v(2)
	bloc.add_child(_pastille(str(avis.mot), TEINTES.vert if ton == "favorable" else (ROUGE if ton == "defavorable" else ORANGE)))
	bloc.add_child(C.label(str(avis.role), 20, Charte.IVOIRE_2, false))
	rangee.add_child(_cellule(_centrer(bloc), poids[i]))
	return bouton

func _jauge(n: int, mot: String, teinte: Color) -> Control:
	var rangee := C.h(12)
	var barres := C.h(5)
	barres.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for k in 3:
		var barre := ColorRect.new()
		barre.color = teinte if k < n else Color("33474a")
		barre.custom_minimum_size = Vector2(C.px(13), C.px(16 + 9 * k))
		barre.size_flags_vertical = Control.SIZE_SHRINK_END
		barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		barres.add_child(barre)
	rangee.add_child(barres)
	rangee.add_child(_texte(mot.to_upper(), 24, teinte))
	return rangee

## Un clic choisit et valide ; les lignes se grisent jusqu'à la réponse du moteur.
func _choisir(id: String, choix: String) -> void:
	if not is_instance_valid(app) or app.waiting or str(attente(app.model).get("id", "")) != id: return
	app._command("imprevu_decider", {"id": id, "choix": choix})
