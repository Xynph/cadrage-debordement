extends RefCounted
## Lectures partagées des ventes de joueurs (moteur : native/engine/vente-joueurs.cjs, vue `sales` et `squad[].sale`).
## La fenêtre « Offres reçues » n'existe plus (décision de Léo via le directeur, 30/11) : les offres se traitent sur les écrans
## du flux des affaires (immersive08/transfert_vente.gd, transfert_affaires.gd), ouverts par `transfert_kit.ouvrir_liste`.
## Il ne reste ici que les fonctions statiques lues par le Recrutement, l'Effectif, la fiche joueur et le courrier.
## Tailles demandées au thème carnet (game_skin.reading_size : 18 → 13 px, 23 → 16 px) ; lisible() relève le reste à 13 px.
const G = preload("res://ui/carnet_skin.gd")
const TEXTE := 18
const LISIBLE := 13

## Libellé d'accès (écrans au gabarit libre) : « Offres reçues · n ».
static func caption(model: Dictionary) -> String:
	var n := (sales(model).get("offers", []) as Array).size()
	return "Offres reçues · %d" % n if n > 0 else "Offres reçues"

static func sales(model: Dictionary) -> Dictionary:
	var data: Variant = model.get("sales")
	return data if data is Dictionary else {}

## État de vente d'un joueur de l'effectif en une phrase ("" : rien à signaler).
static func status(player: Dictionary) -> String:
	var sale: Variant = player.get("sale")
	if not sale is Dictionary: return ""
	if sale.get("pending") is Dictionary: return str(sale.pending.get("label", "Vente en attente."))
	if sale.get("offerId") is String: return "Offre reçue : à traiter dans Offres reçues."
	if bool(sale.get("listed", false)): return "Proposé aux autres clubs · valeur estimée " + G.euros(sale.get("value", 0))
	return ""

## État court pour une colonne (« Départ prévu », « Offre reçue », « En vente ») ; "" sinon.
static func short(player: Dictionary) -> String:
	var sale: Variant = player.get("sale")
	if not sale is Dictionary: return ""
	if sale.get("pending") is Dictionary: return "Départ prévu"
	if sale.get("offerId") is String: return "Offre reçue"
	if bool(sale.get("listed", false)): return "En vente"
	return ""

## Proposer ou retirer un joueur (commande sale_list) ; la raison d'un blocage est écrite à côté du bouton.
static func toggle(owner_app: Control, player: Dictionary) -> bool:
	var sale: Dictionary = player.get("sale", {}) if player.get("sale") is Dictionary else {}
	return owner_app._command("sale_list", {"playerId":str(player.get("id", "")), "listed":not bool(sale.get("listed", false))})

## Textes et boutons à 13 px au moins (GDD vente-joueurs, 1280×720) : le style immersif des tuiles et des boîtes
## (legacy_style.gd) repose les tailles à l'image suivante avec un plancher de 12 px ; on relève donc aussi après lui.
static func lisible(node: Node) -> void:
	_relever(node)
	if node.is_inside_tree(): node.get_tree().process_frame.connect(func(): _relever(node), CONNECT_ONE_SHOT)
	else: node.tree_entered.connect(func(): lisible(node), CONNECT_ONE_SHOT)

static func _relever(node: Node) -> void:
	if not is_instance_valid(node): return
	var controls: Array[Node] = [node]
	controls.append_array(node.find_children("*", "Label", true, false))
	controls.append_array(node.find_children("*", "Button", true, false))
	for n in controls:
		if (n is Label or n is Button) and (n as Control).get_theme_font_size("font_size") < LISIBLE:
			(n as Control).add_theme_font_size_override("font_size", LISIBLE)
