extends Control
## Jauge « maintenant + estimation du staff » : la valeur actuelle en plein, et à droite une tendance en flèches (▲ en Charte.GAIN,
## ▼ en Charte.PERTE, « = » si rien ne bouge ; une, deux ou trois flèches selon l'ampleur), jamais l'effet exact : le staff estime,
## le résultat se découvre après coup (décision de Léo, 23/11/2026). La couleur ne porte jamais seule le sens : la flèche l'écrit.
## Composant partagé (Travail du club). Le paramètre `prevu` ne sert qu'à choisir la tendance, il n'est jamais écrit.
## Exemple : `parent.add_child(JaugeAvantApres.new("Moral", 77, 80))`.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")

var legende := ""
var actuel := 0.0
var prevu := 0.0
var maximum := 100.0
var couleur := Charte.VERT_CLAIR

func _init(p_legende: String = "", p_actuel: float = 0.0, p_prevu: float = 0.0, p_couleur: Color = Charte.VERT_CLAIR, p_maximum: float = 100.0) -> void:
	legende = p_legende
	actuel = p_actuel
	prevu = p_prevu
	couleur = p_couleur
	maximum = maxf(1.0, p_maximum)
	set_meta("semantic_role", "jauge_avant_apres")
	set_meta("style_charte", true)
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "%s : %d · %s" % [legende, roundi(actuel), mot_tendance()]
	accessibility_name = tooltip_text
	custom_minimum_size = Vector2(C.px(220), C.px(52))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Hauteur propre : dans une rangée plus haute (anneaux, grand chiffre), la jauge ne s'étire pas.
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

## Ampleur qualitative de l'écart estimé : 0 (stable), 1 (léger), 2 (net), 3 (fort).
func ampleur() -> int:
	var e := absi(roundi(prevu) - roundi(actuel))
	if e == 0: return 0
	if e <= 2: return 1
	if e <= 4: return 2
	return 3

## Flèches de la tendance estimée : « ▲ », « ▲▲ », « ▲▲▲ », « ▼ »… ou « = ».
func ecart_texte() -> String:
	var n := ampleur()
	if n == 0: return "="
	return ("▲" if roundi(prevu) > roundi(actuel) else "▼").repeat(n)

func mot_tendance() -> String:
	var hausse := roundi(prevu) > roundi(actuel)
	match ampleur():
		0: return "stable"
		1: return "hausse légère" if hausse else "baisse légère"
		2: return "hausse nette" if hausse else "baisse nette"
	return "forte hausse" if hausse else "forte baisse"

func _draw() -> void:
	var corps := maxi(C.plancher, C.px(20))
	var base := float(corps)
	draw_string(C.BOLD, Vector2(0, base), legende.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x * .45, corps, Charte.IVOIRE_2)
	var gros := maxi(13, C.px(23))
	var ecart := ecart_texte()
	var l_ecart := C.BOLD.get_string_size(ecart, HORIZONTAL_ALIGNMENT_LEFT, -1, gros).x
	var couleur_ecart := Charte.GAIN if roundi(prevu) > roundi(actuel) else Charte.PERTE if roundi(prevu) < roundi(actuel) else Charte.IVOIRE_2
	draw_string(C.BOLD, Vector2(size.x - l_ecart, base), ecart, HORIZONTAL_ALIGNMENT_LEFT, -1, gros, couleur_ecart)
	var chiffres := "%d" % roundi(actuel)
	var l_chiffres := C.EXTRA_BOLD.get_string_size(chiffres, HORIZONTAL_ALIGNMENT_LEFT, -1, gros).x
	draw_string(C.EXTRA_BOLD, Vector2(size.x - l_ecart - C.px(14) - l_chiffres, base), chiffres, HORIZONTAL_ALIGNMENT_LEFT, -1, gros, Charte.IVOIRE)
	# Rail et niveau actuel seulement : rien ne laisse lire l'effet exact.
	var h := maxf(4.0, float(C.px(11)))
	var y := size.y - h - 2.0
	var w := size.x
	_pilule(Rect2(0, y, w, h), Charte.PANNEAU_3)
	var a := clampf(actuel / maximum, 0.0, 1.0) * w
	if a > 0.0: _pilule(Rect2(0, y, maxf(a, h), h), couleur)

func _pilule(r: Rect2, c: Color) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(r.size.y * .5))
	s.anti_aliasing = true
	draw_style_box(s, r)
