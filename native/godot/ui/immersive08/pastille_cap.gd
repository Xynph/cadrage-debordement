extends RefCounted
## Pastille de cap (choix de Léo, 19/12/2026, variante A) : pilule pleine « ▲ B+ » (gain) ou « ▼ B+ » (perte) posée à gauche
## de la lettre de niveau, dans l'Effectif et l'en-tête de la fiche joueur. La lettre est `player.cap.vers` (jamais un nombre).
## Lecture seule du moteur (`player.cap`, native/engine/caps-joueurs.cjs : nos joueurs seulement). Ni bulle ni son au survol :
## tooltip vide, souris ignorée, le clic atteint la ligne. Jetons de la charte seulement.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")

## Hauteur de la pilule (unités) : 22 px à 1080, 15 px à 720 (≥ 18 px et ≥ 13 px demandés).
const HAUTEUR := 30.0
## Corps du texte (unités) : relevé au plancher des corps (12 px) dans les petites fenêtres.
const CORPS := 24
const MARGE := 24.0

## Cap lisible (sens ±1 et lettre) ou {}.
static func cap(player: Dictionary) -> Dictionary:
	var c: Variant = player.get("cap")
	if not c is Dictionary: return {}
	var sens := int(c.get("sens", 0))
	if sens != 1 and sens != -1: return {}
	if str(c.get("vers", "")).is_empty(): return {}
	return c

static func texte(player: Dictionary) -> String:
	var c := cap(player)
	if c.is_empty(): return ""
	return ("▲ " if int(c.sens) > 0 else "▼ ") + str(c.vers)

## Largeur de la pilule en unités (0 sans cap).
static func largeur(player: Dictionary) -> float:
	var t := texte(player)
	if t.is_empty(): return 0.0
	return C.font(800).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(CORPS)).x / maxf(C.density, 0.01) + MARGE

## Pose la pilule dont le bord gauche est `x` et le centre vertical `cy` (unités du parent). Renvoie sa largeur (0 : rien posé).
static func poser(parent: Control, player: Dictionary, x: float, cy: float, nom: String = "PastilleCap") -> float:
	var c := cap(player)
	if c.is_empty(): return 0.0
	var w := largeur(player)
	var ton := Charte.GAIN if int(c.sens) > 0 else Charte.PERTE
	var fond := D.rect(parent, Rect2(x, cy - HAUTEUR / 2.0, w, HAUTEUR), ton, Charte.RAYON_PILULE)
	fond.name = nom
	fond.set_meta("sens", int(c.sens))
	fond.set_meta("lettre", str(c.vers))
	var l := C.label(texte(player), CORPS, Charte.ENCRE, true, 800)
	l.name = nom + "Texte"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	l.add_theme_font_size_override("font_size", C.font_px(CORPS))
	fond.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for n: Control in [fond, l]:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.tooltip_text = ""
	return w
