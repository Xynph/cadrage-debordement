extends Control
const Amicaux = preload("res://ui/amicaux.gd")
const S = preload("res://ui/contextual/skin.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const Charte = preload("res://ui/charte.gd")
const Meteo = preload("res://ui/contextual/meteo_texte.gd")
const Pilotage = preload("res://ui/contextual/match_consignes.gd")
const Nom = preload("res://ui/person_name.gd")
const Icones = preload("res://ui/immersive08/components.gd")
const MiniFiche = preload("res://ui/immersive08/mini_fiche.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Caractere = preload("res://ui/caractere.gd")
const FocusLater = preload("res://ui/focus_later.gd")
const Cercle = preload("res://ui/contextual/locker_cercle.gd")
const VisageManager = preload("res://ui/visage_manager.gd")
const Constantes = preload("res://ui/contextual/live_view_constantes.gd")
const Echelle = preload("res://ui/echelle_ecran.gd")
const MOMENTS := [["pre", "Avant-match"], ["half", "Mi-temps"], ["post", "Après-match"]]
const DESTINATAIRES := [["group", "Groupe", "Parler à tout le groupe"], ["forwards", "Avants", "Parler aux avants"], ["backs", "Arrières", "Parler aux arrières"], ["players", "Joueurs", "Viser des joueurs"]]
## Six tons de causerie (match-pilotage.js, TONS_LABELS) : libellé de repli quand le moteur n'en donne pas.
const TONS := {"calm": "Calme", "demanding": "Exigeant", "warm": "Encourageant", "furious": "Furieux", "protective": "Rassurant", "assertive": "Affirmé"}
## Pictogramme de chaque ton (tracés 24 × 24, trait de 1,8 comme les icônes de la coque) : vague, cible, cœur, flamme,
## bouclier, drapeau planté.
const ICONES_TONS := {
	"calm": "M3 9C6 6.5 9 11.5 12 9S18 6.5 21 9M3 15C6 12.5 9 17.5 12 15S18 12.5 21 15",
	"demanding": "M12 3A9 9 0 1 0 12 21A9 9 0 1 0 12 3M12 7.5A4.5 4.5 0 1 0 12 16.5A4.5 4.5 0 1 0 12 7.5M12 11.2V12.8",
	"warm": "M12 20C-4 10 4.5 0 12 7C19.5 0 28 10 12 20",
	"furious": "M12 2.5C13 6.5 18 8.5 18 14.5A6 6 0 0 1 6 14.5C6 11.5 7.5 9.5 9 8.5C9 10.5 10 11.8 11.2 12C11 8 10.5 5.5 12 2.5",
	"protective": "M12 2.5L20 5.5V11C20 16 16.5 19.5 12 21.5C7.5 19.5 4 16 4 11V5.5ZM8.5 12L11 14.5L15.5 9.5",
	"assertive": "M6 21.5V3M6 4H18L15.5 8L18 12H6",
}
## Couleur franche de chaque ton (retour de Léo du 21/11 : « plus en couleurs ») ; jamais seule : le mot reste écrit.
const COULEURS_TONS := {"calm": Charte.MORAL, "warm": Charte.GAIN, "protective": Charte.REPOS,
	"demanding": Charte.CONFIANCE, "assertive": Charte.INTENSIF, "furious": Charte.PERTE}
const STARTER_POSITIONS = ["Pilier gauche", "Talonneur", "Pilier droit", "Deuxième ligne", "Deuxième ligne", "Troisième ligne aile", "Troisième ligne aile", "Troisième ligne centre", "Demi de mêlée", "Demi d’ouverture", "Ailier", "Centre", "Centre", "Ailier", "Arrière"]
## Poste abrégé sur les tuiles (le poste complet reste en infobulle et en métadonnée « position »).
const POSTES_COURTS := {"Pilier gauche": "Pilier G.", "Pilier droit": "Pilier D.", "Deuxième ligne": "2e ligne",
	"Troisième ligne aile": "3e ligne aile", "Troisième ligne centre": "3e ligne centre", "Troisième ligne": "3e ligne",
	"Demi de mêlée": "Demi de mêlée", "Demi d’ouverture": "Ouvreur", "Demi d'ouverture": "Ouvreur", "Poste non renseigné": "À renseigner"}
## Masque des portraits : carré à coins arrondis ou rond, y compris sur une planche (atlas).
const MASQUE_PORTRAIT := "shader_type canvas_item;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float rayon = 0.18;
void fragment() {
	vec2 p = (UV - region.xy) / region.zw - 0.5;
	vec2 q = abs(p) - (0.5 - rayon);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rayon;
	float aa = max(fwidth(d), 0.001);
	COLOR.a *= 1.0 - smoothstep(-aa, aa, d);
}"
static var _masque: Shader
static var _icones: Dictionary = {}
var director: Node
var app: Control
var model: Dictionary = {}
var scene: Dictionary = {}
var selected_choice := ""
var audience := "group"
var selected_ids: Array = []
var options_grid: GridContainer
var ui: Control
var _fingerprint := ""
## Échelle : 1 en 1280 × 720, 1,5 en 1920 × 1080, 2 en 2560 × 1440 (taille logique de la fenêtre).
var _k := 1.0
var _vp := Vector2.ZERO
## Petite fenêtre d'un joueur (portrait, numéro, tuiles d'état) et page de sa fiche complète, posées sur la salle.
var _fenetre: Control
var _page_fiche: Control
var _fenetre_id := ""
## Échelle de la maquette (1 en 1920 × 1080) et joueur montré dans la mini-fiche de gauche.
var _s := 1.0
var _vu_id := ""
var _mini: VBoxContainer

func _ready() -> void:
	name = "ContextualLocker"
	app = director.app
	S.room(self, "locker", app.model.get("club", {}), _image_du_moment())
	get_viewport().size_changed.connect(_on_viewport_resized)

## Vestiaire de la banque d'images selon le moment de la causerie : avant-match, mi-temps, puis victoire ou défaite.
## La vue est reconstruite à chaque moment (director.gd), le choix se fait donc à son ouverture.
func _image_du_moment() -> String:
	var causerie: Dictionary = director._talk()
	var phase := str(causerie.get("phase", "pre"))
	var criteres := {"phase": phase, "resultat": "neutre"}
	if phase == "post":
		var live: Dictionary = director._live()
		var teams: Array = live.get("teams", []) if live.get("teams") is Array else []
		var camp := -1
		for index in teams.size():
			if teams[index] is Dictionary and str(teams[index].get("id", "")) == str(app.model.get("club", {}).get("id", "")): camp = index
		criteres.resultat = BanqueImages.resultat(live.get("score"), camp)
		if criteres.resultat in ["", "nul"]: criteres = {"phase": "pre"}
	return BanqueImages.choisir("vestiaire", criteres)

func _on_viewport_resized() -> void:
	if get_viewport_rect().size != _vp and not scene.is_empty():
		_fingerprint = ""
		_composer()

func update_frame(value: Dictionary, data: Dictionary) -> void:
	model = value
	scene = data
	var fingerprint := JSON.stringify([data, value.get("squad", []), value.get("club", {}), value.get("live", {}).get("meteo") if value.get("live") is Dictionary else null, value.get("league", []), value.get("clubLife", {}).get("relationships", {}), value.get("live", {}).get("direct", {}).get("notes") if value.get("live") is Dictionary and value.live.get("direct") is Dictionary else null])
	if fingerprint == _fingerprint: return
	_fingerprint = fingerprint
	_composer()

func px(value: float) -> int:
	return int(round(value * _k))

## Mesure de la maquette (1920 × 1080) ramenée à la fenêtre.
func u(value: float) -> int:
	return int(round(value * _s))

## Taille de texte de la maquette : jamais sous 11 px.
func f(value: float) -> int:
	return maxi(11, u(value))

## Reconstruction de l'écran (pas le dessin de Godot : un redessin ne doit pas refaire les boutons sous la souris).
func _composer() -> void:
	var fiche_id := str(_page_fiche.get_meta("player_id")) if is_instance_valid(_page_fiche) else ""
	if is_instance_valid(ui): remove_child(ui); ui.queue_free()
	_vp = get_viewport_rect().size
	# Jusqu'à 2560 × 1440 la mise en page suit la fenêtre ; au-delà (4K) elle grandit comme la coque (ui/echelle_ecran.gd).
	_k = clampf(minf(_vp.y / 720.0, _vp.x / 1280.0), 1.0, 2.0 * maxf(1.0, Echelle.facteur(_vp)))
	_s = clampf(minf(_vp.y / 1080.0, _vp.x / 1920.0), .6, 1.4 * maxf(1.0, Echelle.facteur(_vp)))
	ui = Control.new()
	S.full(ui)
	add_child(ui)
	var voile := ColorRect.new()
	voile.color = Color(Charte.NUIT, .55)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.full(voile)
	ui.add_child(voile)
	var column := S.frame(ui, maxi(12, u(20)))
	column.add_theme_constant_override("separation", u(12))
	var phase := str(scene.get("phase", "pre"))
	var live: Dictionary = model.get("live", {}) if model.get("live") is Dictionary else {}
	_entete(column, live, phase)
	var body := S.G.h(maxi(10, u(18)))
	S.G.fill(body, true)
	column.add_child(body)
	var gauche := S.G.v(u(12))
	gauche.name = "TalkContextColumn"
	gauche.custom_minimum_size.x = maxi(228, u(376))
	body.add_child(gauche)
	var milieu := S.G.v(u(10))
	S.G.fill(milieu, true)
	body.add_child(milieu)
	var droite := S.G.v(u(10))
	droite.name = "TalkColumn"
	droite.custom_minimum_size.x = maxi(266, u(356))
	body.add_child(droite)
	if phase != "post": _enjeu(gauche, live)
	if phase in ["pre", "half"] and not live.is_empty(): _meteo(gauche, live, phase)
	_mini = S.G.v(0)
	gauche.add_child(_mini)
	_mini_fiche()
	var par := {}
	for participant: Dictionary in scene.get("participants", []): par[int(participant.get("number", 0))] = participant
	_cercle(milieu, par)
	_talk(milieu)
	_banc(droite, par)
	# La consultation du joueur survit au redimensionnement et aux mises à jour du modèle.
	if not fiche_id.is_empty(): open_full_sheet(fiche_id)
	elif not _fenetre_id.is_empty(): open_player_window(_fenetre_id)
	director._refresh_controls()

func _entete(column: VBoxContainer, live: Dictionary, phase: String) -> void:
	var head := S.G.h(u(16))
	head.name = "TalkHeader"
	column.add_child(head)
	var ecusson := S.G.crest(model.get("club", {}), maxi(36, u(48)))
	ecusson.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(ecusson)
	var words := S.G.v(0)
	S.G.fill(words)
	head.add_child(words)
	var title: String = {"pre":"Avant le match", "half":"Mi-temps", "post":"Après le match"}.get(phase, "Le vestiaire")
	words.add_child(_text(title.to_upper(), f(36), S.TEXT, Charte.TITRE_EXTRA))
	var context: Dictionary = scene.get("context", {})
	var subtitle := S.G.club_name(model.get("club", {}))
	var teams: Array = live.get("teams", [])
	if teams.size() == 2: subtitle = "%s — %s" % [S.G.club_name(teams[0]), S.G.club_name(teams[1])]
	var scores: Array = context.get("score", [])
	if phase != "pre" and scores.size() == 2: subtitle += " · %s — %s" % [score_text(scores[0]), score_text(scores[1])]
	var lieu := str({"home": "Domicile", "away": "Extérieur", "neutral": "Terrain neutre"}.get(str(context.get("venue", "")), ""))
	if not lieu.is_empty(): subtitle += " · " + lieu
	var journee := _journee(live)
	if not journee.is_empty(): subtitle += " · " + journee
	var sous := _text(subtitle, f(19), S.MUTED, Charte.TITRE)
	sous.name = "TalkSubtitle"
	words.add_child(sous)
	# Les trois moments : repères, pas des commandes.
	for moment: Array in MOMENTS:
		var actif: bool = moment[0] == phase
		var pilule := PanelContainer.new()
		pilule.name = "TalkMoment_" + str(moment[0])
		pilule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pilule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pilule.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.DORE if actif else Color(Charte.CREME, .06), Color.TRANSPARENT, u(12), u(5)))
		pilule.add_child(_text(str(moment[1]).to_upper(), f(14), Charte.ENCRE if actif else Charte.IVOIRE_3, Charte.TITRE_GRAS))
		head.add_child(pilule)

## « J9 » seulement quand le calendrier du jeu nomme la journée de cette affiche de championnat.
func _journee(live: Dictionary) -> String:
	var calendrier: Variant = model.get("calendar", [])
	var teams: Array = live.get("teams", [])
	if not calendrier is Array or teams.size() != 2 or Amicaux.hors_championnat(model.get("next")): return ""
	for rencontre: Variant in calendrier:
		if not rencontre is Dictionary or str(rencontre.get("phase", "")) != "league" or bool(rencontre.get("played", false)): continue
		var nom := str(rencontre.get("label", ""))
		if not nom.begins_with("Journée "): continue
		var recevant: Variant = rencontre.get("home")
		var visiteur: Variant = rencontre.get("away")
		if recevant is Dictionary and visiteur is Dictionary and str(recevant.get("id", "?")) == str(teams[0].get("id", "")) and str(visiteur.get("id", "?")) == str(teams[1].get("id", "")):
			return "J" + nom.trim_prefix("Journée ")
	return ""

# --- Colonne de gauche : l'enjeu, la météo, la mini-fiche. ---

func _bloc(parent: Control, titre: String, nom: String) -> VBoxContainer:
	var shell := PanelContainer.new()
	shell.name = nom
	shell.add_theme_stylebox_override("panel", Charte.style_panneau(Color(Charte.NOIR_PANNEAU, .92), u(18), maxi(10, u(14))))
	parent.add_child(shell)
	var column := S.G.v(u(7))
	shell.add_child(column)
	if not titre.is_empty():
		var tete := _text(titre.to_upper(), f(22), S.TEXT, Charte.TITRE_EXTRA)
		tete.name = nom + "Title"
		column.add_child(tete)
	return column

## Ligne « INTITULÉ … valeur ».
func _rang_info(parent: Control, titre: String, valeur: Control) -> void:
	var row := S.G.h(u(8))
	row.custom_minimum_size.y = u(24)
	parent.add_child(row)
	var l := _text(titre.to_upper(), f(13), Charte.IVOIRE_3, Charte.TITRE_GRAS)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	S.G.fill(l)
	row.add_child(l)
	valeur.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	valeur.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(valeur)

func _enjeu(parent: Control, live: Dictionary) -> void:
	var teams: Array = live.get("teams", [])
	if teams.size() != 2: return
	var context: Dictionary = scene.get("context", {})
	var camp := int(context.get("userSide", live.get("userSide", -1)))
	if camp < 0 or camp > 1: return
	var nous := _ligne_classement(teams[camp])
	var eux := _ligne_classement(teams[1 - camp])
	var classes: bool = not Amicaux.hors_championnat(model.get("next")) and int(nous.get("played", 0)) > 0 and int(eux.get("played", 0)) > 0 and int(nous.get("rank", 0)) > 0 and int(eux.get("rank", 0)) > 0
	var formes: Array = []
	for item: Array in [["Notre forme", nous], ["Leur forme", eux]]:
		var forme: Variant = (item[1] as Dictionary).get("form", [])
		if forme is Array and not forme.is_empty(): formes.append([item[0], forme.slice(maxi(0, forme.size() - 5))])
	if not classes and formes.is_empty(): return
	var bloc := _bloc(parent, "Enjeu", "TalkStake")
	if classes:
		var a := int(nous.rank)
		var b := int(eux.rank)
		var rangs := S.G.h(u(6))
		rangs.name = "TalkStakeRanks"
		rangs.add_child(_text("1er" if a == 1 else "%de" % a, f(18), Charte.GAIN if a < b else Charte.INTENSIF, Charte.TITRE_GRAS))
		rangs.add_child(_text("vs", f(15), Charte.IVOIRE_3, Charte.TITRE_GRAS))
		rangs.add_child(_text("1er" if b == 1 else "%de" % b, f(18), Charte.GAIN if b < a else Charte.INTENSIF, Charte.TITRE_GRAS))
		_rang_info(bloc, "Classement", rangs)
	for item: Array in formes:
		var cases := S.G.h(maxi(2, u(3)))
		for resultat: Variant in item[1]:
			var code := str(resultat)
			var case := PanelContainer.new()
			case.custom_minimum_size = Vector2(maxi(17, u(26)), maxi(17, u(24)))
			case.add_theme_stylebox_override("panel", Charte.style_pilule(Constantes.FORME_TEINTES.get(code, Charte.IVOIRE_2), Color.TRANSPARENT, 0, 0))
			var lettre := _text(code, f(14), Charte.ENCRE, Charte.TITRE_GRAS)
			lettre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			case.add_child(lettre)
			cases.add_child(case)
		_rang_info(bloc, str(item[0]), cases)

func _ligne_classement(equipe: Variant) -> Dictionary:
	var classement: Variant = model.get("league", [])
	if not classement is Array or not equipe is Dictionary: return {}
	for ligne: Variant in classement:
		if ligne is Dictionary and str(ligne.get("id", "")) == str(equipe.get("id", "?")): return ligne
	return {}

## Caractère connu du joueur (celui de « Discuter » et du Vestiaire), "" sinon.
func _caractere(id: Variant) -> String:
	var life: Variant = model.get("clubLife", {})
	var relations: Variant = life.get("relationships", {}) if life is Dictionary else {}
	var members: Variant = relations.get("players", []) if relations is Dictionary else []
	if members is Array:
		for member: Variant in members:
			if member is Dictionary and str(member.get("id", "")) == str(id):
				var perso: Variant = member.get("personality")
				return Caractere.texte(str(perso.get("trait", ""))) if perso is Dictionary else ""
	return ""

func _participant(id: Variant) -> Dictionary:
	for row: Dictionary in scene.get("participants", []):
		if str(row.get("id", "")) == str(id): return row
	return {}

## Joueur montré à gauche : le dernier visé, sinon le dernier touché, sinon le premier de ceux à qui l'on parle.
func _joueur_montre() -> Dictionary:
	if audience == "players" and not selected_ids.is_empty(): return _participant(selected_ids.back())
	var vu := _participant(_vu_id)
	if not vu.is_empty(): return vu
	var premier: Dictionary = {}
	for row: Dictionary in scene.get("participants", []):
		if audience in ["group", "players"] or row.get("group") == audience:
			if premier.is_empty() or int(row.get("number", 99)) < int(premier.get("number", 99)): premier = row
	return premier

func _mini_fiche() -> void:
	if not is_instance_valid(_mini): return
	for child in _mini.get_children():
		_mini.remove_child(child)
		child.queue_free()
	var participant := _joueur_montre()
	var id: Variant = participant.get("id")
	var player := S.person(model, id)
	if player.is_empty(): return
	var vise: bool = audience == "players" and id in selected_ids and not scene.get("decision") is Dictionary
	var bloc := _bloc(_mini, "Joueur visé" if vise else "Mini-fiche", "TalkMini")
	bloc.get_parent().set_meta("player_id", str(id))
	var haut := S.G.h(u(12))
	bloc.add_child(haut)
	var portrait := _portrait(player, maxi(40, u(56)), true)
	portrait.name = "TalkMiniPortrait"
	haut.add_child(portrait)
	var mots := S.G.v(0)
	mots.alignment = BoxContainer.ALIGNMENT_CENTER
	S.G.fill(mots)
	haut.add_child(mots)
	var nom := _lien_nom(id, Nom.surname(str(player.get("name", ""))).to_upper(), f(22), HORIZONTAL_ALIGNMENT_LEFT)
	nom.name = "TalkMiniName"
	nom.custom_minimum_size.y = maxi(24, u(28))
	mots.add_child(nom)
	var poste := _text("%s · n° %d" % [_position_label(participant, player), int(participant.get("number", 0))], f(14), S.MUTED)
	poste.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mots.add_child(poste)
	var cond: Variant = player.get("condition")
	if cond is int or cond is float: _rang_info(bloc, "Condition", _text("%d" % roundi(float(cond)), f(17), Charte.couleur_attribut(float(cond)), Charte.TITRE_GRAS))
	var moral: Variant = _player_morale(player)
	if moral != null: _rang_info(bloc, "Moral", _text("%d" % roundi(float(moral)), f(17), Charte.MORAL, Charte.TITRE_GRAS))
	var caractere := _caractere(id)
	if not caractere.is_empty():
		var valeur := _text(caractere.to_upper(), f(14), S.TEXT, Charte.TITRE_GRAS)
		valeur.name = "TalkMiniTrait"
		_rang_info(bloc, "Caractère", valeur)
	if _note_de(id) != null: _rang_info(bloc, "Note", _pastille_note(id))
	var decision: Dictionary = scene.get("decision", {}) if scene.get("decision") is Dictionary else {}
	var reaction := reaction_of(decision, id)
	if not str(reaction.get("label", "")).is_empty():
		_rang_info(bloc, "Réaction", _text("%s %s" % [symbole_reaction(reaction), str(reaction.label).to_upper()], f(15), couleur_reaction(reaction), Charte.TITRE_GRAS))
	var lien := _lien_nom(id, "Fiche complète  →", f(15), HORIZONTAL_ALIGNMENT_LEFT, false)
	lien.name = "TalkMiniSheet"
	lien.custom_minimum_size.y = maxi(26, u(30))
	bloc.add_child(lien)

## Lien vers la fiche complète : le texte seul, souligné, sur une cible d'au moins 24 px.
func _lien_nom(id: Variant, texte: String, taille: int, alignement: HorizontalAlignment, souligne: bool = true) -> Button:
	var lien := S.button("", func(): _ouvrir_depuis_nom(id))
	# 24 px au moins ; au-delà de 1440p (4K) la cible suit la hauteur du texte, qui grandit avec l'écran.
	lien.custom_minimum_size = Vector2(0, maxi(24, roundi(taille * 1.15)))
	for etat in ["normal", "disabled", "pressed"]: lien.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	lien.add_theme_stylebox_override("hover", _fond_ligne(Color(Charte.CREME, .10)))
	lien.add_theme_stylebox_override("focus", _fond_ligne(Color.TRANSPARENT, Charte.CREME))
	lien.tooltip_text = "Fiche complète"
	var label := _text(texte, taille, S.TEXT, Charte.TITRE_GRAS)
	label.horizontal_alignment = alignement
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	S.full(label)
	lien.add_child(label)
	_fit(label, taille, 11)
	if souligne:
		label.draw.connect(func():
			var large := minf(label.size.x, Charte.TITRE_GRAS.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x)
			var x := (label.size.x - large) / 2.0 if alignement == HORIZONTAL_ALIGNMENT_CENTER else 0.0
			var y := minf(label.size.y - 1.0, label.size.y / 2.0 + label.get_theme_font_size("font_size") * .62)
			label.draw_line(Vector2(x, y), Vector2(x + large, y), Color(Charte.CREME, .28), 1.0))
	return lien

func _ouvrir_depuis_nom(id: Variant) -> void:
	if app.waiting: return
	_vu_id = str(id)
	_mini_fiche()
	open_full_sheet(id)

# --- Le cercle des quinze et le manager. ---

func _cercle(parent: Control, par: Dictionary) -> void:
	var zone := Cercle.new()
	zone.name = "TalkList"
	zone.echelle = _s
	S.G.fill(zone, true)
	zone.custom_minimum_size.y = u(360)
	parent.add_child(zone)
	for n in range(1, 16):
		if not par.has(n): continue
		var node := _joueur_cercle(par[n])
		zone.add_child(node)
		zone.joueurs[n] = node
	var centre := _centre()
	zone.add_child(centre)
	zone.centre = centre
	centre.minimum_size_changed.connect(func(): if is_instance_valid(zone): zone.placer_centre())

func _centre() -> Control:
	var decision: Variant = scene.get("decision")
	var centre := S.G.v(u(8))
	centre.name = "TalkCentre"
	var teinte := tone_color(str(decision.get("tone", ""))) if decision is Dictionary else Charte.DORE
	var d := maxi(56, u(96))
	var disque := Cercle.Anneau.new()
	disque.name = "TalkManager"
	disque.couleur = teinte
	disque.part = 1.0
	disque.epais = maxf(2.0, 3.0 * _s)
	disque.custom_minimum_size = Vector2(d, d)
	disque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	disque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(disque)
	# Le visage choisi à la création ; carrières d'avant : l'icône.
	var texture := VisageManager.texture(model)
	var marge := float(maxi(4, u(6)))
	var visage: Control
	if texture != null:
		visage = VisageManager.disque(texture, d - 2.0 * marge, Color.TRANSPARENT, 0.0, "TalkManagerFace")
	else:
		marge = d * .24
		visage = _icon_rect(Icones.icon_texture("people", Charte.IVOIRE), int(d - 2.0 * marge))
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.custom_minimum_size = Vector2.ZERO
	disque.add_child(visage)
	visage.position = Vector2(marge, marge)
	visage.size = Vector2(d - 2.0 * marge, d - 2.0 * marge)
	# Hors de l'arbre, « resized » ne part pas : le médaillon est ajusté ici, sinon le visage reste invisible.
	if texture != null: visage.call("_fit")
	if decision is Dictionary:
		_message(centre, decision)
		return centre
	var chips := S.G.h(u(6))
	chips.name = "TalkAudiences"
	chips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centre.add_child(chips)
	# Pas de mode d'emploi à l'écran (règle de Léo) : les pilules se comprennent seules, le détail est en infobulle.
	for item: Array in DESTINATAIRES:
		var button := S.button(str(item[1]), func(): _set_audience(item[0]))
		button.name = "TalkAudience_" + str(item[0])
		button.tooltip_text = item[2]
		button.custom_minimum_size.y = maxi(26, u(34))
		button.add_theme_font_size_override("font_size", f(15))
		button.add_theme_font_override("font", Charte.TITRE_GRAS)
		var actif: bool = audience == item[0]
		for state in ["normal", "hover", "pressed"]:
			var fond: Color = Charte.CREME if actif else (Charte.PANNEAU_3 if state != "normal" else Color(Charte.NOIR_PANNEAU, .85))
			button.add_theme_stylebox_override(state, Charte.style_pilule(fond, Color.TRANSPARENT if actif else Charte.FILET, u(13), 2))
		if actif:
			for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				button.add_theme_color_override(key, Charte.ENCRE)
		chips.add_child(button)
	# En mode Joueurs, seul l'état compte : combien de joueurs sont visés.
	if audience == "players":
		var aucun := selected_ids.is_empty()
		var prompt := "Aucun joueur visé" if aucun else "%d joueur%s visé%s" % [selected_ids.size(), "s" if selected_ids.size() > 1 else "", "s" if selected_ids.size() > 1 else ""]
		var prompt_label := _text(prompt, f(15), S.MUTED if aucun else Charte.VERT_CLAIR, Charte.TITRE_GRAS)
		prompt_label.name = "TalkPrompt"
		prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		centre.add_child(prompt_label)
	return centre

## Après la parole, sous le manager : le ton, à qui, et la phrase prononcée.
func _message(centre: VBoxContainer, decision: Dictionary) -> void:
	var cible := ""
	for item: Array in DESTINATAIRES:
		if item[0] == str(decision.get("audience", "")): cible = str(item[1])
	var titre := ("Le staff a parlé · " if str(decision.get("par", "manager")) == "staff" else "") + tone_label(decision)
	if not cible.is_empty(): titre += " · " + cible
	var title := _text(titre, f(18), tone_color(str(decision.get("tone", ""))), Charte.TITRE_GRAS)
	title.name = "TalkDecisionTone"
	title.uppercase = true
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	centre.add_child(title)
	var phrase := _wrap_text("« %s »" % str(decision.get("text", "")), f(15), S.TEXT)
	phrase.name = "TalkDecisionText"
	phrase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phrase.custom_minimum_size.x = maxi(250, u(380))
	phrase.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centre.add_child(phrase)
	var pourquoi := raison_reaction(scene.get("raison"), tone_label(decision))
	if pourquoi.is_empty(): return
	var raison := _wrap_text(pourquoi, f(16), Charte.OR)
	raison.name = "TalkDecisionReason"
	raison.add_theme_font_override("font", Charte.TITRE_GRAS)
	raison.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	raison.custom_minimum_size.x = phrase.custom_minimum_size.x
	raison.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centre.add_child(raison)

## Pourquoi le vestiaire s'est braqué (moteur, match-talks.cjs `raison`), dit en une phrase ; "" sans raison.
const RAISONS_MOMENT := {
	"pre:favorite:protective": "Ils se savent favoris : ils n’avaient pas besoin d’être rassurés.", "pre:favorite:furious": "Ils sont favoris et on leur crie dessus : ils ne comprennent pas.",
	"pre:favorite:warm": "Ils sont favoris : ils attendaient une exigence, pas des encouragements.", "pre:underdog:furious": "Face à plus fort qu’eux, ils avaient besoin de soutien.",
	"half:winning:furious": "Ils mènent et on leur crie dessus : ils ne comprennent pas.", "half:winning:protective": "Ils mènent : ils n’avaient pas besoin d’être rassurés.",
	"half:losing:warm": "Ils sont menés : ils attendaient plus de poigne.", "half:drawing:furious": "À égalité, les cris ont crispé plus qu’ils n’ont réveillé.",
	"post:win:furious": "Crier après une victoire : ils ne comprennent pas.", "post:win:demanding": "Après une victoire, ils attendaient d’abord un bravo.",
	"post:loss:warm": "Après une défaite, les compliments sonnent faux.", "post:draw:furious": "Après un nul, les cris tombent à plat."}
const RAISONS_CARACTERE := {"calm": "Ces gars-là gardent déjà la tête froide : ils attendaient plus de feu.", "demanding": "Les plus sensibles ont pris l’exigence pour un reproche.",
	"warm": "Les plus durs à la tâche se méfient des compliments.", "furious": "Les plus sensibles n’ont retenu que les cris.",
	"protective": "Les plus ambitieux n’avaient pas envie d’être rassurés.", "assertive": "Tout le monde n’est pas à l’aise avec autant d’assurance."}
static func raison_reaction(valeur: Variant, ton: String) -> String:
	if not valeur is Dictionary: return ""
	match str(valeur.get("cle", "")):
		"usure":
			var fois := int(valeur.get("fois", 1))
			return "« %s », ils l’ont déjà entendu %s. Ça ne prend plus." % [ton, {2: "deux fois", 3: "trois fois"}.get(fois, "quatre fois")] if fois > 1 else "« %s », ils viennent déjà de l’entendre : ça porte moins." % ton
		"moment": return str(RAISONS_MOMENT.get("%s:%s" % [str(valeur.get("moment", "")), str(valeur.get("ton", ""))], "Ce n’était pas le moment pour ce ton-là."))
		"confiance": return "Ils te connaissent encore peu : ta parole n’a pas tout son poids."
		"caractere": return str(RAISONS_CARACTERE.get(str(valeur.get("ton", "")), ""))
	return ""

## État commun d'un joueur à l'écran (cercle et banc).
func _etat_joueur(participant: Dictionary) -> Dictionary:
	var id: Variant = participant.get("id")
	var player := S.person(model, id)
	var decision: Dictionary = scene.get("decision", {}) if scene.get("decision") is Dictionary else {}
	var dedans: bool = audience in ["group", "players"] or participant.get("group") == audience
	var vise: bool = audience == "players" and id in selected_ids
	if not decision.is_empty():
		dedans = id in decision.get("playerIds", [])
		vise = dedans and str(decision.get("audience", "")) == "players"
	var reaction := reaction_of(decision, id)
	if str(reaction.get("label", "")).is_empty(): reaction = {}
	return {"id": id, "player": player, "number": int(participant.get("number", 0)), "decision": decision, "dedans": dedans,
		"vise": vise, "reaction": reaction, "poste": _position_label(participant, player),
		"nom": str(player.get("name", "Identité indisponible"))}

## Bouton commun d'un joueur : mêmes métadonnées au cercle et sur le banc ; clic = viser (mode Joueurs) ou sa fenêtre.
func _bouton_joueur(e: Dictionary) -> Button:
	var id: Variant = e.id
	var bouton := S.button("", func(): _on_player_pressed(id))
	bouton.name = "Participant_%d" % e.number
	bouton.set_meta("participant_id", id)
	bouton.set_meta("player_name", str(e.player.get("name", "")))
	bouton.set_meta("position", e.poste)
	if not e.reaction.is_empty(): bouton.set_meta("teinte", couleur_reaction(e.reaction))
	if not e.dedans: bouton.modulate = Color(1, 1, 1, .4)
	return bouton

func _pastille_ronde(texte: String, fond: Color, encre: Color, d: float, nom: String) -> Label:
	var label := _text(texte, f(13), encre, Charte.TITRE_EXTRA)
	label.name = nom
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.set_corner_radius_all(int(d))
	style.set_border_width_all(1)
	style.border_color = Charte.NOIR_PANNEAU if fond != Charte.NOIR_PANNEAU else Charte.FILET
	label.add_theme_stylebox_override("normal", style)
	label.size = Vector2(d, d)
	return label

## Badge en haut à droite du visage : réaction après la parole, coche ou case en mode Joueurs.
func _badge_joueur(e: Dictionary, d: float) -> Control:
	if not e.reaction.is_empty():
		var symbole := symbole_reaction(e.reaction)
		var badge := _pastille_ronde(symbole, couleur_reaction(e.reaction), Charte.ENCRE, d, "ParticipantReaction")
		badge.set_meta("reaction", str(e.reaction.label))
		return badge
	if e.vise:
		var coche := _badge_vise(int(d))
		coche.size = Vector2(d, d)
		return coche
	if audience == "players" and e.decision.is_empty():
		var case := _pastille_ronde("", Color(Charte.NOIR_PANNEAU, .9), S.TEXT, d, "ParticipantTargetBox")
		(case.get_theme_stylebox("normal") as StyleBoxFlat).border_color = Charte.IVOIRE_2
		return case
	return null

func _jauge(valeur: float, couleur: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 100
	bar.value = clampf(valeur, 0.0, 100.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", Charte.style_pilule(Charte.PANNEAU_3, Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("fill", Charte.style_pilule(couleur, Color.TRANSPARENT, 0, 0))
	return bar

func _joueur_cercle(participant: Dictionary) -> Button:
	var e := _etat_joueur(participant)
	var node := _bouton_joueur(e)
	for etat in ["normal", "disabled"]: node.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	for etat in ["hover", "pressed"]: node.add_theme_stylebox_override(etat, _fond_ligne(Color(Charte.CREME, .08)))
	node.add_theme_stylebox_override("focus", _fond_ligne(Color.TRANSPARENT, Charte.CREME))
	var anneau := Cercle.Anneau.new()
	anneau.name = "ParticipantRing"
	anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anneau.epais = maxf(3.0, 4.0 * _s)
	var cond: Variant = e.player.get("condition")
	if not e.reaction.is_empty():
		anneau.couleur = couleur_reaction(e.reaction)
		anneau.part = 1.0
	elif cond is int or cond is float:
		anneau.couleur = Charte.couleur_attribut(float(cond))
		anneau.part = float(cond) / 100.0
	node.add_child(anneau)
	var portrait := _portrait(e.player, 8, true)
	portrait.custom_minimum_size = Vector2.ZERO
	node.add_child(portrait)
	var taille_pastille := float(maxi(17, u(26)))
	var numero := _pastille_ronde(str(e.number), Charte.NOIR_PANNEAU, S.TEXT, taille_pastille, "ParticipantNumber")
	node.add_child(numero)
	var badge := _badge_joueur(e, float(maxi(19, u(30))))
	if badge != null: node.add_child(badge)
	var note: Control = null
	if _note_de(e.id) != null:
		note = _pastille_note(e.id)
		note.name = "ParticipantNote"
		node.add_child(note)
	# Un patronyme long rapetisse d'abord ; au plus petit, la place du joueur s'élargit (locker_cercle.gd).
	var texte: String = Nom.surname(e.nom).to_upper() if not e.player.is_empty() else str(e.nom)
	var corps := f(15)
	var place := float(maxi(78, roundi(116.0 * _s)))
	while corps > 11 and Charte.TITRE_GRAS.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + 8.0 > place: corps -= 1
	node.set_meta("large", ceilf(Charte.TITRE_GRAS.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x) + 8.0)
	var lien := _lien_nom(e.id, texte, corps, HORIZONTAL_ALIGNMENT_CENTER)
	lien.name = "ParticipantNameLink"
	(lien.get_child(0) as Label).name = "ParticipantName"
	(lien.get_child(0) as Label).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	node.add_child(lien)
	var moral: Variant = _player_morale(e.player)
	var barre: ProgressBar = null
	if moral != null:
		barre = _jauge(float(moral), Charte.MORAL)
		barre.name = "ParticipantMorale"
		node.add_child(barre)
	var info: Control = null
	if not e.player.is_empty():
		info = CarteSurvol.lier_info(app, node, str(e.id), "squad", Callable(), true)
		if info != null: info.self_modulate = Color(1, 1, 1, .55)
		node.mouse_entered.connect(_mini_fiche_devant)
	node.set_meta("poser", func(d: float, w: float, nom_h: float):
		var x := roundf((w - d) / 2.0)
		anneau.position = Vector2(x, 0); anneau.size = Vector2(d, d)
		var bord := anneau.epais + 1.0
		portrait.position = Vector2(x + bord, bord); portrait.size = Vector2(d - 2.0 * bord, d - 2.0 * bord)
		numero.position = Vector2(x - 5.0, -5.0)
		if badge != null: badge.position = Vector2(x + d - badge.size.x + 7.0, -6.0)
		if note != null:
			note.size = note.get_combined_minimum_size()
			note.position = Vector2(minf(w - note.size.x, x + d - note.size.x * .6), d - note.size.y + 1.0)
		lien.position = Vector2(0, d + 1.0); lien.size = Vector2(w, nom_h - 1.0)
		if barre != null:
			var large := minf(w - 12.0, maxf(40.0, 64.0 * _s))
			barre.position = Vector2(roundf((w - large) / 2.0), d + nom_h - 6.0); barre.size = Vector2(large, maxf(4.0, 5.0 * _s))
		if info != null:
			node.set_meta("info_a", Vector2(maxf(0.0, x - 9.0), d - info.size.y - 1.0))
			info.position = node.get_meta("info_a"))
	return node

# --- Le banc. ---

func _banc(parent: Control, par: Dictionary) -> void:
	var bloc := _bloc(parent, "", "TalkBench")
	S.G.fill(bloc.get_parent(), true)
	S.G.fill(bloc, true)
	bloc.add_theme_constant_override("separation", 0)
	var numeros: Array = range(16, 24).filter(func(n: int) -> bool: return par.has(n))
	var tete := S.G.h(u(8))
	bloc.add_child(tete)
	var titre := _text("BANC", f(22), S.TEXT, Charte.TITRE_EXTRA)
	S.G.fill(titre)
	tete.add_child(titre)
	tete.add_child(_text(str(numeros.size()), f(15), Charte.IVOIRE_3, Charte.TITRE_GRAS))
	for n: int in numeros:
		bloc.add_child(_ligne_banc(par[n]))
	if not scene.get("decision") is Dictionary:
		var skip := S.button("SANS PRENDRE LA PAROLE", func(): _continue(true))
		skip.name = "TalkSkip"
		skip.custom_minimum_size.y = maxi(34, u(52))
		skip.add_theme_font_size_override("font_size", f(17))
		skip.add_theme_font_override("font", Charte.TITRE_GRAS)
		parent.add_child(skip)

func _ligne_banc(participant: Dictionary) -> Button:
	var e := _etat_joueur(participant)
	var ligne := _bouton_joueur(e)
	ligne.custom_minimum_size.y = maxi(46, u(58))
	S.G.fill(ligne, true)
	var fond := Charte.SELECTION if e.vise else Color.TRANSPARENT
	if not e.reaction.is_empty(): fond = Charte.PANNEAU.lerp(couleur_reaction(e.reaction), .16)
	for etat in ["normal", "disabled"]: ligne.add_theme_stylebox_override(etat, _fond_ligne(fond))
	for etat in ["hover", "pressed"]: ligne.add_theme_stylebox_override(etat, _fond_ligne(Charte.PANNEAU_3))
	ligne.add_theme_stylebox_override("focus", _fond_ligne(Color.TRANSPARENT, Charte.CREME))
	var row := S.G.h(maxi(4, u(7)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.full(row)
	ligne.add_child(row)
	var num := _text(str(e.number), f(16), S.TEXT, Charte.TITRE_GRAS)
	num.custom_minimum_size.x = maxi(16, u(24))
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(num)
	var d := maxi(30, u(40))
	var portrait := _portrait(e.player, d, true)
	row.add_child(portrait)
	var mots := S.G.v(0)
	mots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mots.alignment = BoxContainer.ALIGNMENT_CENTER
	S.G.fill(mots)
	row.add_child(mots)
	var lien := _lien_nom(e.id, Nom.surname(e.nom).to_upper() if not e.player.is_empty() else e.nom, f(16), HORIZONTAL_ALIGNMENT_LEFT)
	lien.name = "ParticipantNameLink"
	(lien.get_child(0) as Label).name = "ParticipantName"
	mots.add_child(lien)
	var detail := S.G.h(u(6))
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mots.add_child(detail)
	var poste := _text(str(POSTES_COURTS.get(e.poste, e.poste)), f(13), S.MUTED)
	poste.name = "ParticipantPosition"
	poste.set_meta("position", e.poste)
	detail.add_child(poste)
	var moral: Variant = _player_morale(e.player)
	if moral != null:
		var barre := _jauge(float(moral), Charte.MORAL)
		barre.name = "ParticipantMorale"
		barre.custom_minimum_size = Vector2(maxi(14, u(30)), maxi(4, u(5)))
		barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		detail.add_child(barre)
	# Avant la parole : la condition ; après : la réaction. En mode Joueurs, la case à cocher s'ajoute.
	var cellule := CenterContainer.new()
	cellule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cellule.custom_minimum_size.x = maxi(24, u(40))
	row.add_child(cellule)
	var badge := _badge_joueur(e, float(maxi(18, u(26))))
	if badge != null:
		badge.custom_minimum_size = badge.size
		cellule.add_child(badge)
	else:
		var cond: Variant = e.player.get("condition")
		if cond is int or cond is float:
			var c := _text("%d" % roundi(float(cond)), f(16), Charte.couleur_attribut(float(cond)), Charte.TITRE_GRAS)
			c.name = "ParticipantCondition"
			cellule.add_child(c)
	var note := CenterContainer.new()
	note.name = "ParticipantNote"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.custom_minimum_size.x = maxi(34, u(46))
	note.add_child(_pastille_note(e.id))
	row.add_child(note)
	var marge := Control.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.custom_minimum_size.x = 1
	row.add_child(marge)
	if not e.player.is_empty():
		var info := CarteSurvol.lier_info(app, ligne, str(e.id), "squad", Callable(), true)
		if info != null:
			info.self_modulate = Color(1, 1, 1, .55)
			var poser := func():
				if not is_instance_valid(info) or not is_instance_valid(ligne) or not is_instance_valid(portrait): return
				ligne.set_meta("info_a", Vector2(maxf(0.0, portrait.position.x - 8.0), (ligne.size.y + d) / 2.0 - info.size.y))
				info.position = ligne.get_meta("info_a")
			ligne.resized.connect(poser)
			row.sort_children.connect(poser)
		ligne.mouse_entered.connect(_mini_fiche_devant)
	return ligne

# --- La causerie : six tons (touches 1 à 6) ; après la parole, les compteurs et Continuer. ---

func _talk(parent: Control) -> void:
	var decision: Variant = scene.get("decision")
	if decision is Dictionary:
		options_grid = null
		_bilan_causerie(parent, decision)
		# Le bouton de sortie, grand et en or : c'est la seule action qui reste (le seul aplat doré de l'écran).
		var go_on := S.button("CONTINUER   →", _continue, true, true)
		go_on.name = "TalkContinue"
		go_on.custom_minimum_size.y = maxi(72, u(72))
		go_on.add_theme_font_size_override("font_size", maxi(24, u(30)))
		go_on.add_theme_font_override("font", Charte.TITRE_EXTRA)
		go_on.tooltip_text = "Reprendre le match (Entrée ou Espace)"
		for state in ["normal", "hover", "pressed"]:
			var style := Charte.style_pilule(Charte.OR_VIF if state == "hover" else Charte.DORE, Color.TRANSPARENT, 24, 8)
			go_on.add_theme_stylebox_override(state, style)
		parent.add_child(go_on)
		call_deferred("_focus_continue", go_on)
		return
	options_grid = GridContainer.new()
	options_grid.name = "TalkDeclarations"
	options_grid.columns = 6
	options_grid.add_theme_constant_override("h_separation", maxi(6, u(10)))
	parent.add_child(options_grid)
	var ready_to_speak: bool = not (audience == "players" and selected_ids.is_empty()) and scene.get("options", []).size() == 6
	var rang := 0
	for option: Dictionary in scene.get("options", []):
		rang += 1
		options_grid.add_child(_choice_card(option, ready_to_speak, rang))

## Touches 1 à 6 (rangée du haut, AZERTY compris, ou pavé) : le ton du même rang.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or is_instance_valid(_fenetre) or is_instance_valid(_page_fiche): return
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	var rang := code - KEY_1
	if code >= KEY_KP_1 and code <= KEY_KP_6: rang = code - KEY_KP_1
	if rang < 0 or rang > 5 or not is_instance_valid(options_grid) or rang >= options_grid.get_child_count(): return
	var card: Button = options_grid.get_child(rang)
	if card.disabled: return
	get_viewport().set_input_as_handled()
	card.pressed.emit()

## Focus clavier sur Continuer (Entrée/Espace), si le bouton est toujours affiché.
func _focus_continue(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree(): button.grab_focus()

## Espace qui pousse le reste de la ligne à droite (le spacer du carnet est vertical).
static func _hspace() -> Control:
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return space

## Texte à la taille demandée (sans le barème des anciens écrans), police au choix.
static func _text(value: Variant, size: int, color: Color = S.TEXT, font: Font = null) -> Label:
	var label := Label.new()
	label.text = str(value)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_override("font", font if font != null else Charte.TEXTE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## Le nom ne se coupe jamais : la taille descend jusqu'à `minimum` pour tenir dans la largeur donnée par la tuile ;
## au plus petit, le nom passe sur deux lignes plutôt que d'être tronqué.
static func _fit(label: Label, maximum: int, minimum: int) -> void:
	label.clip_text = true
	var refit := func() -> void:
		if not is_instance_valid(label) or label.size.x <= 0.0: return
		var font := label.get_theme_font("font")
		var size := maximum
		while size > minimum and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > label.size.x: size -= 1
		var too_long := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > label.size.x
		if label.get_theme_font_size("font_size") != size: label.add_theme_font_size_override("font_size", size)
		var mode := TextServer.AUTOWRAP_WORD_SMART if too_long else TextServer.AUTOWRAP_OFF
		if label.autowrap_mode != mode:
			label.autowrap_mode = mode
			label.clip_text = not too_long
	label.resized.connect(refit)

## Style d'une tuile : carte de rayon 12 avec l'ombre de la charte ; `liseré` : bord gauche coloré.
func _tile_style(fond: Color, contour: Color = Color.TRANSPARENT, lisere: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.set_corner_radius_all(px(Charte.RAYON_CARTE))
	style.anti_aliasing = true
	style.set_content_margin_all(0)
	if contour.a > 0:
		style.border_color = contour
		style.set_border_width_all(maxi(1, px(1.5)))
	if lisere.a > 0:
		style.border_color = lisere
		style.border_width_left = px(4)
	return Charte.ombrer(style, Charte.RAYON_CARTE)

## Pose les fonds d'une tuile cliquable : repos, survol, pression ; désactivée = même fond (la tuile reste lisible) ;
## focus clavier : fin contour crème.
func _skin_tile(button: Button, fond: Color, survol: Color, lisere: Color = Color.TRANSPARENT) -> void:
	button.add_theme_stylebox_override("normal", _tile_style(fond, Color.TRANSPARENT, lisere))
	button.add_theme_stylebox_override("hover", _tile_style(survol, Color.TRANSPARENT, lisere))
	button.add_theme_stylebox_override("pressed", _tile_style(Charte.PANNEAU_3, Color.TRANSPARENT, lisere))
	button.add_theme_stylebox_override("disabled", _tile_style(fond, Color.TRANSPARENT, lisere))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(px(Charte.RAYON_CARTE))
	focus.border_color = Charte.CREME
	focus.set_border_width_all(1)
	focus.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus", focus)

## Portrait masqué (coins arrondis ou rond) ; l'identité inconnue garde un emplacement vide de même taille.
func _portrait(player: Dictionary, size: int, rond: bool) -> TextureRect:
	var portrait: TextureRect
	if player.is_empty():
		portrait = TextureRect.new()
		portrait.custom_minimum_size = Vector2.ONE * size
		portrait.tooltip_text = "Identité indisponible · aucun portrait attribué"
	else: portrait = S.G.portrait(int(player.get("portraitIndex", 0)), size, player)
	portrait.name = "ParticipantPortrait"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _masque == null:
		_masque = Shader.new()
		_masque.code = MASQUE_PORTRAIT
	var material := ShaderMaterial.new()
	material.shader = _masque
	material.set_shader_parameter("rayon", 0.5 if rond else 0.16)
	var atlas := portrait.texture as AtlasTexture
	if atlas != null and atlas.atlas != null:
		var whole := atlas.atlas.get_size()
		material.set_shader_parameter("region", Vector4(atlas.region.position.x / whole.x, atlas.region.position.y / whole.y, atlas.region.size.x / whole.x, atlas.region.size.y / whole.y))
	portrait.material = material
	return portrait

## Pictogramme d'un ton (tracé de ICONES_TONS), en cache par couleur.
static func tone_icon(tone: String, color: Color) -> Texture2D:
	var key := tone + ":" + color.to_html()
	if _icones.has(key): return _icones[key]
	if not ICONES_TONS.has(tone): return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>' % [ICONES_TONS[tone], color.to_html(false)]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	var texture := ImageTexture.create_from_image(image)
	_icones[key] = texture
	return texture

func _icon_rect(texture: Texture2D, size: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect

## Pastille « visé » : coche crème sur aplat vert (la sélection se lit à la coche, pas à la couleur seule).
func _badge_vise(size: int) -> Control:
	var badge := PanelContainer.new()
	badge.name = "ParticipantTargeted"
	badge.tooltip_text = "Visé"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.custom_minimum_size = Vector2.ONE * size
	var style := Charte.style_pilule(Charte.VERT_FRANC, Color.TRANSPARENT, 0, 0)
	badge.add_theme_stylebox_override("panel", style)
	var check := _icon_rect(Icones.icon_texture("check", Charte.CREME), int(size * 0.7))
	check.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_child(check)
	return badge

func _mini_fiche_devant() -> void:
	var fiche: Control = MiniFiche.actuelle(app)
	if fiche != null: fiche.z_index = 200

## Carte d'un ton : touche, pictogramme, mot, la phrase complète dessous en plus petit.
## Un clic prononce la phrase aussitôt (aucune confirmation).
func _choice_card(option: Dictionary, enabled: bool, rang: int) -> Button:
	var card := _tone_button(option, enabled)
	card.custom_minimum_size = Vector2(0, u(170))
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, maxi(8, u(12)))
	S.full(margin)
	card.add_child(margin)
	var words := S.G.v(u(5))
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(words)
	var teinte := tone_color(str(option.get("tone", "")))
	var head := S.G.h(0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(head)
	var icon := _icon_rect(tone_icon(str(option.get("tone", "")), teinte), maxi(24, u(40)))
	icon.name = "TalkChoiceIcon"
	head.add_child(icon)
	head.add_child(_hspace())
	var touche := _text(str(rang), f(13), Charte.IVOIRE_3, Charte.TITRE_GRAS)
	touche.name = "TalkChoiceKey"
	touche.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(touche)
	var tone := _text(tone_label(option).to_upper(), f(21), teinte, Charte.TITRE_EXTRA)
	tone.name = "TalkChoiceTone"
	words.add_child(tone)
	var sentence := _text("« %s »" % str(option.get("text", "")), f(14), S.MUTED)
	sentence.name = "TalkChoiceText"
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(sentence)
	_reperes_ton(words, option)
	# La phrase entière, jamais coupée : toutes les cartes prennent la hauteur de la plus longue (grille régulière).
	card.set_meta("contenu", margin)
	margin.minimum_size_changed.connect(_egaliser_cartes)
	return card

## Tendance attendue du vestiaire et avis de Gabi (moteur, match-talks.cjs) : deux repères courts, sans chiffre.
const TENDANCES := {"porte": ["▲ Porte", Charte.V], "crispe": ["▼ Crispe", Charte.ATTRIBUT_40], "divise": ["▲▼ Divise", Charte.ATTRIBUT_55], "neutre": ["= Peu d’effet", Charte.IVOIRE_3]}

func _reperes_ton(words: Control, option: Dictionary) -> void:
	var repere: Array = TENDANCES.get(str(option.get("tendance", "")), [])
	if repere.is_empty(): return
	var rangee := HFlowContainer.new()
	rangee.name = "TalkChoiceMarks"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_theme_constant_override("h_separation", u(8))
	words.add_child(rangee)
	var tendance := _text(str(repere[0]).to_upper(), maxi(12, u(13)), repere[1], Charte.TITRE_GRAS)
	tendance.name = "TalkChoiceTrend"
	rangee.add_child(tendance)
	if bool(option.get("gabi", false)):
		var gabi := _text("AVIS DE GABI", maxi(12, u(13)), Charte.OR, Charte.TITRE_GRAS)
		gabi.name = "TalkChoiceGabi"
		rangee.add_child(gabi)

## Hauteur commune des six cartes de ton : celle du contenu le plus haut (au moins 170 px de la maquette).
func _egaliser_cartes() -> void:
	if not is_instance_valid(options_grid): return
	var hauteur := float(u(170))
	for card: Node in options_grid.get_children():
		var contenu: Variant = card.get_meta("contenu", null)
		if contenu is Control and is_instance_valid(contenu): hauteur = maxf(hauteur, (contenu as Control).get_combined_minimum_size().y)
	for card: Node in options_grid.get_children():
		if card is Control and not is_equal_approx((card as Control).custom_minimum_size.y, hauteur): (card as Control).custom_minimum_size.y = hauteur

## Bouton commun aux tuiles de ton : nom, métadonnées (id, ton, phrase), fond de carte.
func _tone_button(option: Dictionary, enabled: bool) -> Button:
	var card := S.button("", func(): _select_choice(option), enabled)
	card.name = "TalkChoice_" + str(option.get("tone", ""))
	card.set_meta("choice_id", option.get("id", ""))
	card.set_meta("tone", option.get("tone", ""))
	card.set_meta("text", str(option.get("text", "")))
	card.tooltip_text = "%s · « %s »" % [tone_label(option), str(option.get("text", ""))]
	S.G.fill(card)
	var chosen := selected_choice == str(option.get("id", ""))
	var teinte := tone_color(str(option.get("tone", "")))
	# Léger fond teinté à la couleur du ton ; plus soutenu au survol et une fois choisi (avec un contour).
	_skin_tile(card, Charte.PANNEAU_2.lerp(teinte, .30 if chosen else .12), Charte.PANNEAU_2.lerp(teinte, .22))
	if chosen: card.add_theme_stylebox_override("normal", _tile_style(Charte.PANNEAU_2.lerp(teinte, .30), teinte))
	if not enabled: card.modulate = Color(1, 1, 1, .5)
	return card

## Couleur franche d'un ton (gris-vert pour un ton inconnu).
static func tone_color(tone: String) -> Color:
	return COULEURS_TONS.get(tone, S.MUTED)

## Libellé français du ton (`toneLabel` du moteur, sinon la table des six tons).
static func tone_label(option: Dictionary) -> String:
	var label := str(option.get("toneLabel", "")).strip_edges()
	if not label.is_empty(): return label
	var tone := str(option.get("tone", ""))
	return str(TONS.get(tone, tone.capitalize()))

## Réaction d'un joueur à la causerie ({id, score, etat, label, delta}), ou {}.
static func reaction_of(decision: Dictionary, id: Variant) -> Dictionary:
	var rows: Variant = decision.get("reactions", [])
	if rows is Array:
		for row: Variant in rows:
			if row is Dictionary and str(row.get("id", "")) == str(id): return row
	return {}

## Couleur d'une réaction : vert si elle porte, rouge de l'alerte si elle braque, neutre sinon.
static func reaction_color(reaction: Dictionary) -> Color:
	var delta: Variant = reaction.get("delta", 0)
	var direction: int = signi(int(delta)) if delta is int or delta is float else 0
	return Pilotage.teinte(direction, S.MUTED)

## Après la parole : un compteur par réaction visible, le moral du groupe et les joueurs vexés.
func _bilan_causerie(parent: Control, decision: Dictionary) -> void:
	var barre := S.G.h(maxi(6, u(10)))
	barre.name = "TalkResult"
	parent.add_child(barre)
	var comptes := {}
	var exemples := {}
	var vexes: Array = []
	var rows: Array = decision.get("reactions") if decision.get("reactions") is Array else []
	for row: Variant in rows:
		if not row is Dictionary or str(row.get("label", "")).is_empty(): continue
		var label := str(row.label)
		comptes[label] = int(comptes.get(label, 0)) + 1
		exemples[label] = row
		if str(row.get("etat", "")) == "vexe": vexes.append(row.get("id"))
	# Six ou sept sortes de réactions : tuiles resserrées, le mot passe sous son symbole.
	var serre := comptes.size() > 5
	if not comptes.is_empty():
		var summary := S.G.h(maxi(4 if serre else 6, u(10)))
		summary.name = "TalkDecisionReactions"
		S.G.fill(summary)
		barre.add_child(summary)
		# Ordre fixe, du plus porté au plus braqué.
		var labels: Array = comptes.keys()
		var ordre: Array = REACTIONS.keys()
		labels.sort_custom(func(a: String, b: String) -> bool: return ordre.find(str(exemples[a].get("etat", ""))) < ordre.find(str(exemples[b].get("etat", ""))))
		for label: String in labels:
			var teinte := couleur_reaction(exemples[label])
			var tuile := PanelContainer.new()
			tuile.name = "TalkCount_" + str(exemples[label].get("etat", "")).validate_node_name()
			tuile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var style := Charte.style_panneau(Color(Charte.NOIR_PANNEAU, .92), u(16), maxi(7, u(12)))
			style.border_color = teinte
			style.border_width_top = maxi(3, u(4))
			if serre:
				style.content_margin_left = maxi(4, u(6))
				style.content_margin_right = maxi(4, u(6))
			tuile.add_theme_stylebox_override("panel", style)
			S.G.fill(tuile)
			var column := S.G.v(0)
			column.alignment = BoxContainer.ALIGNMENT_CENTER
			tuile.add_child(column)
			column.add_child(_text(str(int(comptes[label])), f(44), teinte, Charte.TITRE_EXTRA))
			var mot := _text("%s %s" % [symbole_reaction(exemples[label]), label.to_upper()], f(15), teinte, Charte.TITRE_GRAS)
			mot.name = "TalkCountLabel"
			mot.autowrap_mode = TextServer.AUTOWRAP_WORD
			column.add_child(mot)
			summary.add_child(tuile)
	var avec_moral: bool = str(decision.get("audience", "")) != "players"
	if not avec_moral and vexes.is_empty(): return
	var bloc := _bloc(barre, "", "TalkResultSide")
	bloc.get_parent().custom_minimum_size.x = maxi(150, u(220)) if serre else maxi(190, u(290))
	bloc.alignment = BoxContainer.ALIGNMENT_CENTER
	if avec_moral:
		var morale: int = int(decision.get("moraleDelta", 0)) if decision.get("moraleDelta") is int or decision.get("moraleDelta") is float else 0
		var morale_text := "Moral du groupe inchangé" if morale == 0 else "Moral du groupe %s%d" % ["+" if morale > 0 else "−", absi(morale)]
		var morale_label := _text(morale_text, f(16), Pilotage.teinte(signi(morale), S.MUTED), Charte.TITRE_GRAS)
		morale_label.name = "TalkDecisionMorale"
		morale_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bloc.add_child(morale_label)
	if not vexes.is_empty():
		var rangee := HFlowContainer.new()
		rangee.name = "TalkOffended"
		rangee.add_theme_constant_override("h_separation", 4)
		rangee.add_theme_constant_override("v_separation", 2)
		bloc.add_child(rangee)
		rangee.add_child(_text("VEXÉS", f(13), Charte.IVOIRE_3, Charte.TITRE_GRAS))
		var d := maxi(24, u(34))
		for id: Variant in vexes.slice(0, 4):
			var player := S.person(model, id)
			if player.is_empty(): continue
			var bouton := S.button("", func(): _on_player_pressed(id))
			bouton.custom_minimum_size = Vector2(d, d)
			bouton.tooltip_text = str(player.get("name", ""))
			for etat in ["normal", "disabled"]: bouton.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
			var portrait := _portrait(player, d, true)
			portrait.name = "TalkOffendedPortrait"
			S.full(portrait)
			bouton.add_child(portrait)
			rangee.add_child(bouton)
		if vexes.size() > 4: rangee.add_child(_text("+%d" % (vexes.size() - 4), f(14), S.MUTED, Charte.TITRE_GRAS))

func _position_label(participant: Dictionary, player: Dictionary) -> String:
	var number := int(participant.get("number", 0))
	if number >= 1 and number <= 15:
		# A starter's match role follows the jersey, even when his primary
		# individual position differs. Reuse the engine's slot label when given.
		for slot: Dictionary in model.get("selection", {}).get("slots", []):
			if int(slot.get("slot", -1)) != number - 1: continue
			var label := str(slot.get("label", "")).strip_edges()
			if not label.is_empty():
				return "Troisième ligne aile" if number in [6, 7] and label == "Troisième ligne" else _position_display(label)
		return STARTER_POSITIONS[number - 1]
	# Bench numbers are not position assignments. pos is the projected primary
	# position (rosterProfile.position.primary in common careers), not a guess
	# from a bench slot or a newly calculated attribute rating.
	var primary: Variant = player.get("pos")
	if not primary is String or primary.strip_edges().is_empty():
		var profile: Dictionary = player.get("rosterProfile", {}) if player.get("rosterProfile") is Dictionary else {}
		primary = profile.get("position", {}).get("primary", "")
	return _position_display(primary.strip_edges()) if primary is String and not primary.strip_edges().is_empty() else "Poste non renseigné"

func _position_display(value: String) -> String:
	return "Troisième ligne centre" if value in ["Numéro 8", "N° 8", "N°8"] else value

## Choisir une phrase la prononce : le destinataire est déjà fixé (groupe, ligne ou joueurs visés).
func _select_choice(option: Dictionary) -> void:
	if app.waiting or scene.get("decision") is Dictionary: return
	if audience == "players" and selected_ids.is_empty(): return
	selected_choice = str(option.get("id", ""))
	_composer()
	_pronounce()

func _set_audience(value: String) -> void:
	if app.waiting: return
	audience = value
	_composer()

func _toggle_player(id: Variant) -> void:
	if app.waiting or scene.get("decision") is Dictionary: return
	audience = "players"
	_vu_id = str(id)
	if id in selected_ids: selected_ids.erase(id)
	else: selected_ids.append(id)
	_composer()

## Score d'un camp sans décimales (le direct peut transmettre 21.0).
static func score_text(value: Variant) -> String:
	return str(roundi(float(value))) if value is int or value is float else str(value)

## Clic sur un joueur : dans l'onglet Joueurs (avant la parole), il est visé ou ne l'est plus ; ailleurs, sa petite fenêtre.
func _on_player_pressed(id: Variant) -> void:
	if app.waiting: return
	if audience == "players" and not scene.get("decision") is Dictionary:
		_toggle_player(id)
		return
	_vu_id = str(id)
	_mini_fiche()
	director._refresh_controls()
	open_player_window(id)

## Petite fenêtre visuelle d'un joueur (règle de Léo : permise si elle reste visuelle) : portrait, numéro, nom, poste,
## tuiles d'état (condition, fatigue, moral, réaction après la parole) et l'accès à la fiche complète.
func open_player_window(id: Variant) -> void:
	close_player_window()
	var participant: Dictionary = {}
	for row: Dictionary in scene.get("participants", []):
		if str(row.get("id", "")) == str(id): participant = row
	var player := S.person(model, id)
	if participant.is_empty() or player.is_empty() or not is_instance_valid(ui): return
	MiniFiche.cacher(app)
	_fenetre_id = str(id)
	var layer := Control.new()
	layer.name = "TalkPlayerWindowLayer"
	layer.z_index = 2 # au-dessus des ronds (i), dessinés à 1
	S.full(layer)
	ui.add_child(layer)
	_fenetre = layer
	# Petite fenêtre : Échap la ferme (mécanisme commun, ui/petite_fenetre.gd).
	PetiteFenetre.enregistrer(layer, close_player_window)
	var voile := ColorRect.new()
	voile.color = Color(Charte.NUIT, .55)
	S.full(voile)
	voile.gui_input.connect(_on_voile_input)
	layer.add_child(voile)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.full(center)
	layer.add_child(center)
	var shell := PanelContainer.new()
	shell.name = "TalkPlayerPopup"
	shell.set_meta("player_id", str(id))
	shell.add_theme_stylebox_override("panel", Charte.style_panneau(S.PANEL, px(Charte.RAYON_PANNEAU), px(20)))
	shell.custom_minimum_size.x = px(500)
	center.add_child(shell)
	var column := S.G.v(px(14))
	shell.add_child(column)
	var head := S.G.h(px(14))
	column.add_child(head)
	head.add_child(_portrait(player, px(104), false))
	var number := _text(str(int(participant.get("number", 0))), px(52), S.TEXT, Charte.TITRE_FICHE)
	number.name = "TalkPlayerPopupNumber"
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	number.custom_minimum_size.x = px(48)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(number)
	var words := S.G.v(px(2))
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	S.G.fill(words)
	head.add_child(words)
	var full_name := str(player.get("name", ""))
	var surname := Nom.surname(full_name)
	var name_label := _text(surname.to_upper(), px(28), S.TEXT, Charte.TITRE_GRAS)
	name_label.name = "TalkPlayerPopupName"
	_fit(name_label, px(28), px(16))
	words.add_child(name_label)
	var first := full_name.substr(0, full_name.length() - surname.length()).strip_edges()
	if not first.is_empty(): words.add_child(_text(first, px(14), S.MUTED))
	words.add_child(_text(_position_label(participant, player), px(14), S.MUTED))
	var close := S.button("✕", close_player_window)
	close.name = "TalkPlayerPopupClose"
	close.tooltip_text = "Fermer"
	close.custom_minimum_size = Vector2(px(38), px(38))
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_focus_lisible(close)
	head.add_child(close)
	var tiles := S.G.h(px(10))
	tiles.name = "TalkPlayerPopupTiles"
	column.add_child(tiles)
	var condition: Variant = player.get("condition")
	if condition is int or condition is float:
		_state_tile(tiles, "CONDITION", "%d %%" % roundi(float(condition)), Charte.couleur_attribut(float(condition)), float(condition))
	var fatigue: Variant = player.get("physicalLoad")
	if fatigue is Dictionary: fatigue = fatigue.get("fatigue")
	if fatigue is int or fatigue is float:
		_state_tile(tiles, "FATIGUE", "%d" % roundi(float(fatigue)), Charte.couleur_attribut(100.0 - float(fatigue)), float(fatigue))
	var morale: Variant = _player_morale(player)
	if morale != null: _state_tile(tiles, "MORAL", "%d" % roundi(float(morale)), Charte.couleur_attribut(float(morale)), float(morale))
	var decision: Dictionary = scene.get("decision", {}) if scene.get("decision") is Dictionary else {}
	var reaction := reaction_of(decision, id)
	if not str(reaction.get("label", "")).is_empty():
		_state_tile(tiles, "RÉACTION", str(reaction.label), reaction_color(reaction), -1.0)
	var actions := S.G.h(px(8))
	column.add_child(actions)
	actions.add_child(_hspace())
	var sheet := S.button("FICHE COMPLÈTE   →", func(): open_full_sheet(id))
	sheet.name = "TalkPlayerFullSheet"
	sheet.custom_minimum_size = Vector2(px(220), px(40))
	sheet.add_theme_font_override("font", Charte.TITRE_GRAS)
	sheet.add_theme_font_size_override("font_size", px(15))
	_focus_lisible(sheet)
	actions.add_child(sheet)
	FocusLater.grab(sheet)

## Bouton secondaire qui reçoit le focus à l'ouverture : texte crème et contour crème (lisible, jamais encre sur noir).
func _focus_lisible(button: Button) -> void:
	button.add_theme_color_override("font_focus_color", S.TEXT)
	var focus := Charte.style_pilule(Color.TRANSPARENT, Charte.CREME, 16, 6)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)

func _on_voile_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed: close_player_window()

## Une tuile d'état de la petite fenêtre : intitulé, valeur en couleur (jamais seule : le chiffre ou le mot est écrit),
## jauge quand la valeur est sur 100.
func _state_tile(parent: Control, title: String, value: String, color: Color, gauge: float) -> void:
	var tile := PanelContainer.new()
	tile.name = "TalkPlayerState_" + title.validate_node_name()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU_2.lerp(color, .10), px(Charte.RAYON_CARTE), px(12)))
	S.G.fill(tile)
	parent.add_child(tile)
	var column := S.G.v(px(4))
	tile.add_child(column)
	column.add_child(_text(title, px(13), S.MUTED, Charte.TITRE_GRAS))
	var short := value.length() <= 6
	var shown := _text(value, px(30) if short else px(22), color, Charte.TITRE_FICHE if short else Charte.TITRE_GRAS)
	shown.name = "TalkPlayerStateValue"
	column.add_child(shown)
	if gauge >= 0.0:
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 100
		bar.value = clampf(gauge, 0.0, 100.0)
		bar.custom_minimum_size = Vector2(0, maxi(4, px(5)))
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background", Charte.style_pilule(Charte.PANNEAU_3, Color.TRANSPARENT, 0, 0))
		bar.add_theme_stylebox_override("fill", Charte.style_pilule(color, Color.TRANSPARENT, 0, 0))
		column.add_child(bar)

## Moral d'un joueur : sa note de relation avec le staff (clubLife.relationships.players, comme sur la fiche).
func _player_morale(player: Dictionary) -> Variant:
	var life: Variant = model.get("clubLife", {})
	if not life is Dictionary: return null
	var relations: Variant = life.get("relationships", {})
	if not relations is Dictionary: return null
	var members: Variant = relations.get("players", [])
	if not members is Array: return null
	for member: Variant in members:
		if member is Dictionary and str(member.get("id", "")) == str(player.get("id", "")):
			var score: Variant = member.get("score")
			return score if score is int or score is float else null
	return null

func close_player_window() -> void:
	_fenetre_id = ""
	if is_instance_valid(_fenetre): _fenetre.queue_free()
	_fenetre = null

## Fiche complète du joueur, en page posée sur le vestiaire ; « Retour au vestiaire » la referme.
func open_full_sheet(id: Variant) -> void:
	close_player_window()
	close_full_sheet()
	var trouve: Dictionary = load("res://ui/immersive08/fiche_commune.gd").trouver(app, str(id), "squad")
	if trouve.is_empty() or not is_instance_valid(ui): return
	var page := Control.new()
	page.name = "TalkPlayerSheet"
	page.z_index = 2
	page.set_meta("player_id", str(id))
	S.full(page)
	ui.add_child(page)
	_page_fiche = page
	# Échap revient au vestiaire, comme le bouton Retour.
	PetiteFenetre.enregistrer(page, close_full_sheet)
	var fond := ColorRect.new()
	fond.color = Charte.FOND
	S.full(fond)
	page.add_child(fond)
	var column := S.frame(page, px(16))
	var top := S.G.h(px(8))
	column.add_child(top)
	var back := S.button("←   RETOUR AU VESTIAIRE", close_full_sheet)
	back.name = "TalkPlayerSheetBack"
	back.custom_minimum_size.y = px(40)
	back.add_theme_font_override("font", Charte.TITRE_GRAS)
	back.add_theme_font_size_override("font_size", px(15))
	_focus_lisible(back)
	top.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	S.G.fill(scroll, true)
	column.add_child(scroll)
	var fiche: Control = load("res://ui/immersive08/player_canvas.gd").build(app, trouve.joueur, "squad")
	fiche.name = "TalkPlayerSheetCanvas"
	scroll.add_child(fiche)
	# Comme dans le direct : les actions de gestion de la fiche attendent la fin du match.
	load("res://ui/contextual/live_view.gd").neutraliser(fiche)
	FocusLater.grab(back)

func close_full_sheet() -> void:
	if is_instance_valid(_page_fiche): _page_fiche.queue_free()
	_page_fiche = null

func _pronounce() -> void:
	if selected_choice.is_empty() or (audience == "players" and selected_ids.is_empty()): return
	director.command("match_talk_decide", {"key":scene.get("key"), "phase":scene.get("phase"), "choiceId":selected_choice, "audience":audience, "playerIds":selected_ids.duplicate() if audience == "players" else []})

func _continue(skip: bool = false) -> void:
	var payload := {"key":scene.get("key"), "phase":scene.get("phase")}
	if skip: payload.skip = true
	director.command("match_talk_continue", payload)

## La météo du match vue du vestiaire : ciel et terrain, camp qui a le vent dans le dos, stade ; conseil du staff en
## infobulle.
func _meteo(parent: Control, live: Dictionary, phase: String) -> void:
	var titre := Meteo.libelle(live)
	var equipes: Array = live.get("teams", [])
	var stade := ""
	if str(scene.get("context", {}).get("venue", "")) != "neutral" and not equipes.is_empty() and equipes[0] is Dictionary and equipes[0].get("stadium") is String:
		stade = str(equipes[0].stadium).strip_edges()
	if titre.is_empty() and stade.is_empty(): return
	var cadre := _bloc(parent, "Météo", "TalkWeatherPanel")
	cadre.name = "TalkWeather"
	# Pas de phrase à l'écran (charte) : le conseil du staff passe en infobulle du ciel, la phrase du vent en infobulle
	# de sa pastille courte « ▶ sigle du camp qui l'a dans le dos ».
	var periode := 2 if phase == "half" else 1
	var camp := Meteo.camp_vent(live, periode)
	if camp >= 0:
		var vent := PanelContainer.new()
		vent.name = "TalkWind"
		vent.mouse_filter = Control.MOUSE_FILTER_PASS
		vent.tooltip_text = Meteo.phrase_vent(live, phase)
		vent.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.PANNEAU_2.lerp(Charte.MORAL, .22), Color.TRANSPARENT, u(10), 2))
		var sigle := S.G.club_abbr(equipes[camp]) if camp < equipes.size() and equipes[camp] is Dictionary else ""
		var mot := _text("▶ " + sigle.to_upper(), f(15), Charte.MORAL.lerp(Charte.CREME, .35), Charte.TITRE_GRAS)
		mot.name = "TalkWindLabel"
		vent.add_child(mot)
		_rang_info(cadre, "Vent", vent)
	if not titre.is_empty():
		var conseil := Meteo.conseil(live)
		var ciel := _text(titre.to_upper(), f(16), Charte.MORAL.lerp(Charte.CREME, .35), Charte.TITRE_GRAS)
		ciel.name = "TalkWeatherTitle"
		if not conseil.is_empty():
			ciel.tooltip_text = conseil
			ciel.mouse_filter = Control.MOUSE_FILTER_PASS
		_rang_info(cadre, "Ciel", ciel)
	if not stade.is_empty():
		var lieu := _text(stade, f(15), Charte.INTENSIF, Charte.TITRE_GRAS)
		lieu.name = "TalkStadium"
		lieu.tooltip_text = stade
		lieu.mouse_filter = Control.MOUSE_FILTER_PASS
		lieu.clip_text = true
		lieu.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lieu.custom_minimum_size.x = minf(maxi(150, u(250)), Charte.TITRE_GRAS.get_string_size(stade, HORIZONTAL_ALIGNMENT_LEFT, -1, f(15)).x + 2.0)
		_rang_info(cadre, "Stade", lieu)

static func _wrap_text(value: Variant, size: int, color: Color) -> Label:
	var label := _text(value, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

# --- Réactions : une couleur et un symbole par état ; le mot reste écrit sous les compteurs et en mini-fiche. ---

## État de réaction (moteur, PILOTAGE_ETATS) : couleur franche et symbole.
const REACTIONS := {"galvanise": [Charte.REPOS, "▲▲"], "motive": [Charte.GAIN, "▲"], "serein": [Charte.MORAL, "●"],
	"indifferent": [Charte.GRIS_VERT, "–"], "relache": [Charte.CONFIANCE, "◆"], "tendu": [Charte.INTENSIF, "▼"], "vexe": [Charte.PERTE, "▼▼"]}

static func couleur_reaction(reaction: Dictionary) -> Color:
	var defaut: Array = [reaction_color(reaction), ""]
	return REACTIONS.get(str(reaction.get("etat", "")), defaut)[0]

static func symbole_reaction(reaction: Dictionary) -> String:
	var defaut: Array = [Color.TRANSPARENT, "●"]
	return REACTIONS.get(str(reaction.get("etat", "")), defaut)[1]

## En cours de match, un joueur resté sur le banc n'a pas de note du jour.
func _note_de(id: Variant) -> Variant:
	var live: Dictionary = model.get("live", {}) if model.get("live") is Dictionary else {}
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	var notes: Variant = direct.get("notes", {})
	if notes is Dictionary and notes.get(str(id)) is Dictionary and notes[str(id)].get("note") != null: return float(notes[str(id)].note)
	if scene.get("phase", "pre") != "pre": return null
	var forme: Variant = load("res://ui/notes_match.gd").joueur(model, str(id)).get("forme", [])
	if forme is Array and not forme.is_empty() and (forme[-1] is float or forme[-1] is int): return float(forme[-1])
	return null

func _pastille_note(id: Variant) -> Control:
	var note: Variant = _note_de(id)
	if note == null:
		var vide := _text("—", f(15), Charte.IVOIRE_3)
		vide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return vide
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.couleur_note(note), Color.TRANSPARENT, maxi(4, u(8)), 0))
	var l := _text(("%.1f" % float(note)).replace(".", ","), f(15), Charte.encre_note(note), Charte.TITRE_GRAS)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

func _fond_ligne(fond: Color, contour: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = fond
	st.draw_center = fond.a > 0
	st.set_corner_radius_all(Charte.RAYON_CARTE)
	if contour.a > 0:
		st.border_color = contour
		st.set_border_width_all(1)
	return st
