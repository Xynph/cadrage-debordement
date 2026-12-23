extends Control
## Calendrier d'un mois, composant réutilisable (Compétitions › Calendrier, puis entraînement) : grille de jours et pastilles
## de match, de séance ou de rendez-vous. Il ne lit aucune donnée du jeu : l'appelant fournit tout à `configurer`, place le
## composant AVANT de le configurer (la taille décide du nombre de pastilles par cellule) et écoute `jour_clique`.
## Pastille : {"genre": "match"|"seance"|"rdv", "titre", "detail", "couleur": Color, "texture": Texture2D, "ecusson": Control}.
signal jour_clique(date: String)

const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const JOURS := ["LUN", "MAR", "MER", "JEU", "VEN", "SAM", "DIM"]
const ENTETE := 30.0
const ECART := 6.0

var mois := ""
var jours := {}
var aujourdhui := ""
var selection := ""
## Mini calendrier : numéros seuls, la case prend la couleur de sa première pastille.
var compact := false

## `donnees` : {"mois": "AAAA-MM", "jours": {"AAAA-MM-JJ": [pastilles]}, "aujourdhui", "selection", "compact"}.
func configurer(donnees: Dictionary) -> void:
	mois = str(donnees.get("mois", ""))
	jours = donnees.get("jours", {})
	aujourdhui = str(donnees.get("aujourdhui", ""))
	selection = str(donnees.get("selection", ""))
	compact = bool(donnees.get("compact", false))
	_dessiner()

static func longueur(annee: int, numero: int) -> int:
	if numero == 2: return 29 if annee % 4 == 0 and (annee % 100 != 0 or annee % 400 == 0) else 28
	return 30 if numero in [4, 6, 9, 11] else 31

## Rang du jour dans la semaine, lundi = 0.
static func rang_semaine(date: String) -> int:
	var jour := int(Time.get_datetime_dict_from_datetime_string(date + "T00:00:00", true).get("weekday", 1))
	return (jour + 6) % 7

func _dessiner() -> void:
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	if mois.length() != 7: return
	var nombre := longueur(mois.substr(0, 4).to_int(), mois.substr(5, 2).to_int())
	var debut := rang_semaine(mois + "-01")
	var semaines := ceili((debut + nombre) / 7.0)
	var ecart := C.px(ECART if not compact else 4.0)
	var largeur := (size.x - 6 * ecart) / 7.0
	var entete := C.px(ENTETE)
	var hauteur := (size.y - entete - (semaines - 1) * ecart) / float(semaines)
	for i in 7:
		var titre := _texte(JOURS[i].left(1) if compact else JOURS[i], 16, Charte.IVOIRE_3, 700)
		titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(titre)
		titre.position = Vector2(i * (largeur + ecart), 0)
		titre.size = Vector2(largeur, entete)
	for numero in range(1, nombre + 1):
		var date := "%s-%02d" % [mois, numero]
		var place := debut + numero - 1
		var cellule := _case(date, numero, Vector2(largeur, hauteur))
		add_child(cellule)
		cellule.position = Vector2((place % 7) * (largeur + ecart), entete + floori(place / 7.0) * (hauteur + ecart))
		cellule.size = Vector2(largeur, hauteur)

func _texte(valeur: String, taille: float, couleur: Color, poids: int) -> Label:
	var label := Label.new()
	label.text = valeur
	label.add_theme_font_override("font", C.font(poids))
	label.add_theme_font_size_override("font_size", C.font_px(taille))
	label.add_theme_color_override("font_color", couleur)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _case(date: String, numero: int, taille: Vector2) -> Button:
	var pastilles: Array = jours.get(date, [])
	var cellule := Button.new()
	cellule.name = "Jour_" + date
	cellule.clip_contents = true
	cellule.set_meta("date", date)
	cellule.set_meta("immersive_style_applied", true)
	cellule.set_meta("pastilles", pastilles.size())
	cellule.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var mots := PackedStringArray([date.substr(8, 2) + "/" + date.substr(5, 2)])
	for p: Dictionary in pastilles: mots.append(("%s %s" % [p.get("titre", ""), p.get("detail", "")]).strip_edges())
	cellule.accessibility_name = " · ".join(mots)
	var fond := Charte.PANNEAU_2
	if compact and not pastilles.is_empty(): fond = Charte.PANNEAU_2.lerp(pastilles[0].get("couleur", Charte.IVOIRE), .28)
	var bord := Color.TRANSPARENT
	if date == aujourdhui: bord = Charte.IVOIRE
	if date == selection: bord = Charte.OR
	for look in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = fond.lightened(.08) if look == "hover" else fond
		if look == "focus": style.draw_center = false
		style.set_corner_radius_all(Charte.RAYON_PETIT)
		style.border_color = Charte.IVOIRE if look == "focus" else bord
		if look == "focus" or bord != Color.TRANSPARENT: style.set_border_width_all(maxi(2, C.px(3)))
		cellule.add_theme_stylebox_override(look, style)
	cellule.pressed.connect(func(): jour_clique.emit(date))
	var passe := not aujourdhui.is_empty() and date < aujourdhui
	var chiffre := _texte(str(numero), 18 if compact else 20, Charte.IVOIRE_3 if passe else Charte.IVOIRE, 700)
	cellule.add_child(chiffre)
	if compact:
		chiffre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chiffre.position = Vector2.ZERO
		chiffre.size = taille
		return cellule
	var marge := C.px(8)
	chiffre.position = Vector2(marge, C.px(2))
	var haut := maxf(C.px(24), C.font_px(20) + 4)
	chiffre.size = Vector2(taille.x - 2 * marge, haut)
	var y := haut + C.px(4)
	var posees := 0
	for p: Dictionary in pastilles:
		var h := float(_hauteur(p))
		var reste := pastilles.size() - posees
		var suite := float(C.font_px(14) + 4) if reste > 1 else 0.0
		if y + h + suite > taille.y and posees > 0:
			var plus := _texte("+%d" % reste, 14, Charte.IVOIRE_2, 700)
			plus.name = "Reste"
			cellule.add_child(plus)
			plus.position = Vector2(taille.x - C.px(44), C.px(2))
			plus.size = Vector2(C.px(40), haut)
			plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			break
		var bloc := _pastille(p, Vector2(taille.x - 2 * C.px(5), h))
		cellule.add_child(bloc)
		bloc.position = Vector2(C.px(5), y)
		y += h + C.px(3)
		posees += 1
	return cellule

func _hauteur(p: Dictionary) -> int:
	if str(p.get("genre", "")) == "match": return C.font_px(17) + C.font_px(14) + C.px(12)
	return C.font_px(15) + C.px(7)

func _pastille(p: Dictionary, taille: Vector2) -> Control:
	var couleur: Color = p.get("couleur", Charte.IVOIRE_2)
	var match_ := str(p.get("genre", "")) == "match"
	var bloc := Panel.new()
	bloc.name = "Pastille_" + str(p.get("genre", "rdv"))
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = Color(couleur, .24 if match_ else .12)
	style.set_corner_radius_all(Charte.RAYON_PETIT)
	style.border_color = couleur
	style.border_width_left = maxi(2, C.px(4))
	bloc.add_theme_stylebox_override("panel", style)
	bloc.size = taille
	var x := float(C.px(9))
	var image: Control = p.get("ecusson") if p.get("ecusson") is Control else null
	if image == null and p.get("texture") is Texture2D:
		var icone := TextureRect.new()
		icone.texture = p.texture
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.modulate = couleur
		image = icone
	if image != null:
		var cote := minf(C.px(30 if match_ else 18), taille.y - 2)
		# Case étroite : le nom passe avant l'image (séance : dès que son nom ne tiendrait plus à côté, 12 px réels en 1280 × 720).
		var nom_l := C.font(700).get_string_size(str(p.get("titre", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(15)).x
		if taille.x > C.px(120) if match_ else x + cote + C.px(6) + nom_l + C.px(3) <= taille.x:
			image.mouse_filter = Control.MOUSE_FILTER_IGNORE
			image.custom_minimum_size = Vector2.ZERO
			bloc.add_child(image)
			image.position = Vector2(x, (taille.y - cote) / 2.0)
			image.size = Vector2(cote, cote)
			x += cote + C.px(6)
		else: image.free()
	var titre := _texte(str(p.get("titre", "")), 17 if match_ else 15, Charte.IVOIRE, 700)
	bloc.add_child(titre)
	titre.position = Vector2(x, C.px(2) if match_ else 0.0)
	titre.size = Vector2(taille.x - x - C.px(3), taille.y / 2.0 if match_ else taille.y)
	if match_:
		var detail := _texte(str(p.get("detail", "")), 14, couleur.lightened(.25), 700)
		bloc.add_child(detail)
		detail.position = Vector2(x, taille.y / 2.0 - C.px(1))
		detail.size = Vector2(taille.x - x - C.px(3), taille.y / 2.0)
	return bloc
