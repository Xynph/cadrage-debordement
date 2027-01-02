extends SceneTree
## Voir godot-arrivee-groupe.cjs. Une application réduite (modèle, catalogue, navigation notée) suffit aux fiches.
const C = preload("res://ui/immersive08/components.gd")
const Groupe = preload("res://ui/immersive08/reception_arrivee_groupe.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const TYPES := ["arrivee_effectif", "arrivee_vestiaire", "arrivee_contrats", "arrivee_sante", "arrivee_centre", "arrivee_saison", "arrivee_accueil", "arrivee_predecesseur"]
## Largeur utile d'un courrier en Réception, dans le gabarit 2560 × 1440.
const LARGEUR := 1350.0

class Navigation extends Node:
	var ouverts: Array = []
	func entity_available(cible: Dictionary) -> bool: return not str(cible.get("id", "")).is_empty()
	func open_entity(cible: Dictionary) -> bool:
		ouverts.append(cible)
		return true

class Appli extends Control:
	var model: Dictionary = {}
	var catalogue: Array = []
	var navigation_controller := Navigation.new()

var app := Appli.new()
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok and failures.size() < 40: failures.append(message)

func fiche(type: String, d: Dictionary) -> Control:
	var bloc := Control.new()
	app.add_child(bloc)
	bloc.size = Vector2(C.px(LARGEUR), C.px(Groupe.hauteur(type, d)))
	check(Groupe.dessiner(app, bloc, type, d, LARGEUR), type + " : fiche dessinée")
	return bloc

## Chaque texte tient dans sa boîte, chaque boîte dans la fiche (les papiers tournés : dans leur feuille).
func controler(bloc: Control, ou: String) -> void:
	var n := 0
	for l: Label in bloc.find_children("*", "Label", true, false):
		if l.text.is_empty(): continue
		n += 1
		var f := l.get_theme_font("font")
		var px := l.get_theme_font_size("font_size")
		check(px >= C.plancher, "%s : « %s » sous le plancher" % [ou, l.text])
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			check(f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= l.size.x + 1.5, "%s : « %s » coupé" % [ou, l.text])
		else:
			check(l.get_line_count() * l.get_line_height() <= l.size.y + 4.0, "%s : « %s » trop haut (%d lignes)" % [ou, l.text, l.get_line_count()])
		var cadre := l.get_parent() as Control
		check(l.position.x >= -2.0 and l.position.x + l.size.x <= cadre.size.x + 2.0 and l.position.y >= -2.0 and l.position.y + l.size.y <= cadre.size.y + C.px(8), "%s : « %s » sort de sa carte" % [ou, l.text])
	# Deux textes d'une même carte ne se touchent pas (encre estimée : hauteur des lignes, largeur écrite).
	var par := {}
	for l: Label in bloc.find_children("*", "Label", true, false):
		if not l.text.is_empty(): par.get_or_add(l.get_parent(), []).append([encre(l), l.text])
	for groupe: Array in par.values():
		for i in groupe.size():
			for j in i: check(not (groupe[i][0] as Rect2).intersects(groupe[j][0]), "%s : « %s » touche « %s »" % [ou, groupe[i][1], groupe[j][1]])
	check(n >= 6, ou + " : textes présents")
	for p: Control in bloc.get_children():
		check(p.position.x >= -1.0 and p.position.y >= -1.0 and p.position.x + p.size.x <= bloc.size.x + 2.0 and p.position.y + p.size.y <= bloc.size.y + 2.0, "%s : %s déborde" % [ou, p.name])

## La lettre : aucun double point, aucune date abrégée, et le joueur nommé comme sous sa photo.
func lettre(bloc: Control, ou: String) -> void:
	var abrege := RegEx.create_from_string("\\b(lun|mar|mer|jeu|ven|sam|dim|janv|févr|avr|juil|sept|oct|nov|déc)\\.|\\b\\d{1,2}/\\d{2}\\b")
	var texte := ""
	for l: Label in bloc.find_child("FeuilleLettre", true, false).find_children("*", "Label", true, false): texte += l.text.replace("\n", " ").replace("\u00a0", " ") + "\n"
	check(not texte.contains(".."), ou + " : double point dans la lettre\n" + texte)
	check(abrege.search(texte) == null, ou + " : date abrégée dans la lettre\n" + texte)
	# Lettre signée : la photo du stade à la place du croquis ; ancienne lettre : inchangée.
	var signee := not texte.contains("trois conseils")
	check((bloc.find_child("FeuilleStade", true, false) != null) == signee and (bloc.find_child("FeuilleCroquis", true, false) != null) != signee, ou + " : stade ou croquis")
	var photo := bloc.find_child("FeuillePhoto", true, false)
	if photo == null: return
	var nom := " ".join(photo.find_children("*", "Label", true, false).filter(func(l: Label): return l.text.length() > 2).map(func(l: Label): return l.text))
	check(texte.contains(nom), "%s : « %s » sous la photo, pas dans la lettre\n%s" % [ou, nom, texte])

## Autres situations : championnat pas commencé, infirmerie pleine, textes au plus long.
func variantes(mails: Array) -> Array:
	var par := {}
	for m: Dictionary in mails: par[m.type] = m.arrivee
	var ete: Dictionary = par.arrivee_saison.duplicate(true)
	ete.merge({"voisins": [], "passee": {"saison": "2025-26", "nom": "Deuxième division française", "rang": 11, "clubs": 14, "titre": false}}, true)
	var deux: Dictionary = par.arrivee_saison.duplicate(true)
	deux.passee = ete.passee
	var pleine: Dictionary = par.arrivee_sante.duplicate(true)
	for i in 3: pleine.blesses.append({"joueur": app.model.squad[i].id, "nom": app.model.squad[i].name, "poste": "", "age": 25, "semaines": 3 + i * 4})
	var calme: Dictionary = par.arrivee_sante.duplicate(true)
	calme.merge({"blesses": [], "anciens": [], "condition": 97}, true)
	var froide: Dictionary = par.arrivee_accueil.duplicate(true)
	froide.merge({"humeur": 22, "reputation": "Très controversé", "journal": "La Gazette de la Bresse et du Revermont"}, true)
	# Courrier reçu avant les lettres signées : mot et trois conseils.
	var avant := {"auteur": null, "mot": "Le tiroir du bureau ferme mal. J’y laisse trois conseils pour la suite.", "conseils": [
		{"genre": "joueur", "joueur": app.model.squad[0].id, "nom": app.model.squad[0].name, "texte": "Écoute %s : quand il parle, le vestiaire se tait." % Groupe._entier(app.model.squad[0])},
		{"genre": "match", "club": 90, "nom": "Vienne Rhône Rugby", "date": "2026-09-11", "texte": "Prépare Vienne Rhône Rugby avant les autres : les points à domicile comptent double dans les têtes."},
		{"genre": "ligne", "nom": "Trois du fond", "texte": "Ne laisse pas traîner les ailiers et l’arrière : c’est là qu’on souffre en fin de match."}]}
	var out := [["arrivee_saison", ete, "saison d'été"], ["arrivee_saison", deux, "saison et passé"], ["arrivee_sante", pleine, "infirmerie pleine"], ["arrivee_sante", calme, "personne de blessé"], ["arrivee_accueil", froide, "accueil froid"], ["arrivee_predecesseur", avant, "ancienne lettre"]]
	for m: Dictionary in mails:
		if m.arrivee.get("mot") == null: continue
		var long: Dictionary = m.arrivee.duplicate(true)
		long.mot = "Ici, tout le monde a un avis sur toi, et personne ne le garde pour lui. Alors parle clair, travaille dur et laisse le terrain répondre."
		out.append([m.type, long, str(m.type) + " au mot long"])
	return out

func encre(l: Label) -> Rect2:
	var f := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	var h := f.get_height(px)
	var large := l.size.x
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF: large = minf(large, f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	else: h = l.get_line_count() * l.get_line_height()
	var x: float = l.position.x + (l.size.x - large) * {HORIZONTAL_ALIGNMENT_CENTER: .5, HORIZONTAL_ALIGNMENT_RIGHT: 1.0}.get(l.horizontal_alignment, 0.0)
	var y: float = l.position.y + (l.size.y - h) * {VERTICAL_ALIGNMENT_CENTER: .5}.get(l.vertical_alignment, 0.0)
	# Jambages et accents : un cinquième de ligne en haut et en bas est vide.
	return Rect2(x, y, large, h).grow_individual(0, -h_ligne(l) * .2, 0, -h_ligne(l) * .2)

func h_ligne(l: Label) -> float: return l.get_theme_font("font").get_height(l.get_theme_font_size("font_size"))

func vider(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k: Variant in v: out[k] = null
		return out
	return null

func run() -> void:
	var donnees: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_ARRIVEE_EXEMPLES")))
	app.model = donnees.model
	root.add_child(app)
	app.add_child(app.navigation_controller)
	check(TYPES.all(func(t: String): return (donnees.mails as Array).any(func(m: Dictionary): return m.type == t)) and donnees.mails.size() == TYPES.size(), "Huit exemples, un par type")
	check(not Groupe.dessiner(app, app, "arrivee_inconnue", {}, LARGEUR), "Type inconnu refusé")
	for v: Vector2i in TAILLES:
		root.size = v
		C.configure(v.y, v.x)
		for mail: Dictionary in donnees.mails:
			var ou := "%s %d" % [mail.type, v.y]
			var bloc := fiche(mail.type, mail.arrivee)
			await process_frame
			controler(bloc, ou)
			if mail.type == "arrivee_predecesseur": lettre(bloc, ou)
			var liens := bloc.find_children("ArriveeOuvrir*", "Button", true, false)
			check(liens.size() > 0 or mail.type == "arrivee_accueil", ou + " : rien à ouvrir")
			if not liens.is_empty():
				app.navigation_controller.ouverts.clear()
				(liens[0] as Button).pressed.emit()
				check(app.navigation_controller.ouverts.size() == 1, ou + " : le clic ouvre une fiche")
			bloc.free()
			# Tout inconnu, puis une valeur inconnue à la fois : rien ne casse, la tuile disparaît.
			bloc = fiche(mail.type, vider(mail.arrivee))
			await process_frame
			bloc.free()
			if v.y != 720: continue
			for cle: String in mail.arrivee:
				var d: Dictionary = mail.arrivee.duplicate(true)
				d[cle] = null
				bloc = fiche(mail.type, d)
				await process_frame
				for l: Label in bloc.find_children("*", "Label", true, false): check(not l.text.contains("null") and not l.text.contains("Nil"), "%s sans %s : « %s »" % [ou, cle, l.text])
				bloc.free()
		for x: Array in variantes(donnees.mails):
			var autre := fiche(x[0], x[1])
			await process_frame
			controler(autre, "%s %d" % [x[2], v.y])
			if x[0] == "arrivee_predecesseur": lettre(autre, "%s %d" % [x[2], v.y])
			autre.free()
	# Joueur sans club jamais observé : « ? », jamais une lettre devinée.
	var contrats := fiche("arrivee_contrats", donnees.mails[2].arrivee)
	await process_frame
	var libres := contrats.find_child("ArriveeLibres", true, false)
	var lettres := libres.find_children("*", "", true, false).filter(func(n: Node): return n.has_meta("lettre")).map(func(n: Node): return str(n.get_meta("lettre")))
	check(lettres.size() >= 3 and lettres.all(func(t: String): return t == "?"), "Libres jamais observés : %s" % str(lettres))
	contrats.free()
	print("ARRIVEE_GROUPE ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
