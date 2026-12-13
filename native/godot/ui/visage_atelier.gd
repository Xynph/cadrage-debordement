extends RefCounted
## Atelier du visage du manager (réglages choisis par Léo le 07/12/2026) : le jeu superpose sur le portrait de la banque
## des calques préparés visage par visage (`art/managers/atelier/<id>.atelier`, scripts/atelier-visages/construire.py).
## Aucune image par combinaison, aucune retouche de la forme du visage. Un réglage qui rend mal sur un visage n'a pas de
## calque : il n'est pas proposé pour ce visage.
##
## Réglages (`visage.reglages`, identite-manager.cjs) ; clé absente = comme sur la photo :
##   cheveux "courte"|"carre"|"tondu" · teinte "blonds"|"gris" · barbe "rase"|"moustache"|"bouc" · barbeGrise true ·
##   yeux "bleus"|"verts" · lunettes true · tenue "rouge"|"bordeaux"|"vert"|"noir" · casquette true · micro true
##
## Fichier : "RLVA", longueur de l'en-tête (u32), en-tête JSON, puis les WebP. `calques` : image RGBA posée à (x, y) ;
## `teintes` : masque et table qui recolorent ce qui est déjà posé (couleur sur une coupe, survêtement).
const DOSSIER := "res://art/managers/atelier/"
const COTE := 512
## Ordre des clés : celui du moteur (réglages écrits dans la carrière).
const CLES := ["cheveux", "teinte", "barbe", "barbeGrise", "yeux", "lunettes", "tenue", "casquette", "micro"]
const TENUES := ["rouge", "bordeaux", "vert", "noir"]
const CACHE_MAX := 96

static var _paquets: Dictionary = {}
static var _textures: Dictionary = {}
static var _ordre: Array[String] = []

## En-tête et octets des calques d'un visage ({} si le visage n'a pas d'atelier ou si le fichier est illisible).
static func paquet(id: String) -> Dictionary:
	if _paquets.has(id): return _paquets[id]
	var lu := {}
	var chemin := DOSSIER + id + ".atelier"
	if id.begins_with("manager-") and FileAccess.file_exists(chemin):
		var o := FileAccess.get_file_as_bytes(chemin)
		if o.size() > 8 and o.slice(0, 4).get_string_from_ascii() == "RLVA":
			var n := int(o.decode_u32(4))
			if n > 0 and 8 + n <= o.size():
				var entete: Variant = JSON.parse_string(o.slice(8, 8 + n).get_string_from_utf8())
				if entete is Dictionary and entete.get("calques") is Dictionary and entete.get("teintes") is Dictionary:
					lu = {"entete": entete, "octets": o.slice(8 + n)}
	_paquets[id] = lu
	return lu

## Milieu des yeux sur le portrait 512 × 512 (cadrage des vignettes).
static func yeux(id: String) -> Vector2:
	var v: Variant = paquet(id).get("entete", {}).get("yeux")
	return Vector2(float(v[0]), float(v[1])) if v is Array and v.size() == 2 else Vector2(256, 182)

## Valeurs proposées pour ce visage, par réglage (vide ou false : rien à proposer).
static func options(id: String) -> Dictionary:
	var r := {"cheveux": [], "teinte": [], "barbe": [], "barbeGrise": false, "yeux": [], "lunettes": false, "tenue": [], "casquette": false, "micro": false}
	var p := paquet(id)
	if p.is_empty(): return r
	var calques: Dictionary = p.entete.calques
	var teintes: Dictionary = p.entete.teintes
	if calques.has("coupe"): r.cheveux.append("carre" if id.begins_with("manager-f") else "courte")
	if calques.has("tondu"): r.cheveux.append("tondu")
	for t: String in ["blonds", "gris"]:
		if calques.has(t): r.teinte.append(t)
	for b: String in ["rase", "moustache", "bouc"]:
		if calques.has(b): r.barbe.append(b)
	r.barbeGrise = calques.has("barbe_grise")
	for y: String in ["bleus", "verts"]:
		if calques.has("yeux_" + y): r.yeux.append(y)
	r.lunettes = calques.has("lunettes")
	if teintes.has("tenue"):
		for c: String in TENUES:
			if (teintes.tenue.get("tables", {}) as Dictionary).has(c): r.tenue.append(c)
	r.casquette = calques.has("casquette")
	r.micro = calques.has("micro")
	return r

static func _coupe(r: Dictionary) -> bool:
	return str(r.get("cheveux", "")) in ["courte", "carre"]

## Ce réglage est-il proposé pour ce visage ?
static func _propose(o: Dictionary, cle: String, valeur: Variant) -> bool:
	var dispo: Variant = o.get(cle)
	if dispo is Array: return valeur is String and valeur in dispo
	return dispo == true and valeur is bool and valeur

## Les deux réglages ne vont-ils pas ensemble ? (casquette ou crâne tondu avec une autre couleur de cheveux, barbe grise
## rasée ; couleur sur une coupe ou gris sur une moustache sans rendu correct pour ce visage.)
static func _incompatibles(id: String, r: Dictionary) -> Array:
	var teintes: Dictionary = paquet(id).get("entete", {}).get("teintes", {})
	var calques: Dictionary = paquet(id).get("entete", {}).get("calques", {})
	var out: Array = []
	if r.has("teinte"):
		if r.has("casquette"): out.append(["teinte", "casquette"])
		if str(r.get("cheveux", "")) == "tondu": out.append(["teinte", "cheveux"])
		if _coupe(r) and not teintes.has("t_" + str(r.teinte)): out.append(["teinte", "cheveux"])
	if r.has("barbeGrise") and r.has("barbe"):
		var barbe := str(r.barbe)
		if barbe == "rase" or not (teintes.has("t_grise_" + barbe) or calques.has("grise_" + barbe)): out.append(["barbeGrise", "barbe"])
	return out

## Réglages réellement applicables à ce visage, dans l'ordre du moteur ({} = la photo telle quelle).
static func normaliser(id: String, reglages: Dictionary) -> Dictionary:
	var o := options(id)
	var r := {}
	for cle: String in CLES:
		if not reglages.has(cle) or not _propose(o, cle, reglages[cle]): continue
		r[cle] = reglages[cle]
		for paire: Array in _incompatibles(id, r):
			if cle in paire: r.erase(cle)
	return r

## Un clic sur un réglage : `valeur` null = comme sur la photo. Le dernier choix gagne, ce qui ne va plus avec est retiré.
static func choisir(id: String, reglages: Dictionary, cle: String, valeur: Variant) -> Dictionary:
	var r := normaliser(id, reglages)
	if valeur == null:
		r.erase(cle)
		return normaliser(id, r)
	if not _propose(options(id), cle, valeur): return r
	r[cle] = valeur
	for paire: Array in _incompatibles(id, r):
		for autre: String in paire:
			if autre != cle: r.erase(autre)
	return normaliser(id, r)

# ---------------------------------------------------------------- composition

## Portrait composé 512 × 512 ; null si le visage n'a pas de portrait.
static func composer(id: String, base: Texture2D, reglages: Dictionary) -> Image:
	if base == null: return null
	var image := base.get_image()
	if image == null or image.is_empty(): return null
	if image.is_compressed() and image.decompress() != OK: return null
	image = image.duplicate() as Image
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	if image.get_size() != Vector2i(COTE, COTE): image.resize(COTE, COTE, Image.INTERPOLATE_LANCZOS)
	var r := normaliser(id, reglages)
	if r.is_empty(): return image
	var p := paquet(id)
	var coupe := _coupe(r)
	if coupe: _poser(image, p, "coupe")
	elif r.has("cheveux"): _poser(image, p, "tondu")
	if r.has("teinte"):
		if coupe: _teindre(image, p, "t_" + str(r.teinte))
		else: _poser(image, p, str(r.teinte))
	var barbe := str(r.get("barbe", ""))
	if not barbe.is_empty(): _poser(image, p, barbe)
	if r.has("barbeGrise"):
		if barbe.is_empty(): _poser(image, p, "barbe_grise")
		elif (p.entete.calques as Dictionary).has("grise_" + barbe): _poser(image, p, "grise_" + barbe)
		else: _teindre(image, p, "t_grise_" + barbe)
	if r.has("yeux"): _poser(image, p, "yeux_" + str(r.yeux))
	if r.has("tenue"):
		var nom := "tenue_coupe" if coupe and (p.entete.teintes as Dictionary).has("tenue_coupe") else "tenue"
		_teindre(image, p, nom, str(r.tenue))
	for cle: String in ["lunettes", "casquette", "micro"]:
		if r.has(cle): _poser(image, p, cle)
	return image

## Texture du portrait composé (gardée en mémoire) ; `base` : portrait de la banque.
static func texture(id: String, base: Texture2D, reglages: Dictionary) -> Texture2D:
	var r := normaliser(id, reglages)
	if r.is_empty(): return base
	var cle := id + JSON.stringify(r, "", true)
	if _textures.has(cle): return _textures[cle]
	var image := composer(id, base, r)
	if image == null: return base
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	_textures[cle] = tex
	_ordre.append(cle)
	while _ordre.size() > CACHE_MAX: _textures.erase(_ordre.pop_front())
	return tex

static func _image(p: Dictionary, e: Dictionary) -> Image:
	var o: PackedByteArray = p.octets
	var debut := int(e.o)
	var img := Image.new()
	if debut < 0 or debut + int(e.n) > o.size() or img.load_webp_from_buffer(o.slice(debut, debut + int(e.n))) != OK: return null
	if img.get_size() != Vector2i(int(e.w), int(e.h)): return null
	if int(e.x) < 0 or int(e.y) < 0 or int(e.x) + int(e.w) > COTE or int(e.y) + int(e.h) > COTE: return null
	return img

static func _poser(image: Image, p: Dictionary, nom: String) -> void:
	var e: Variant = (p.entete.calques as Dictionary).get(nom)
	if not e is Dictionary: return
	var calque := _image(p, e)
	if calque == null: return
	calque.convert(Image.FORMAT_RGBA8)
	image.blend_rect(calque, Rect2i(Vector2i.ZERO, calque.get_size()), Vector2i(int(e.x), int(e.y)))

## Recolore la zone du masque : `couleur` donnée = table de la tenue (luminance → couleur) ; sinon teinte des cheveux ou
## des poils (luminance appariée, chrominance de la couleur voulue + la moitié de la variation d'origine).
static func _teindre(image: Image, p: Dictionary, nom: String, couleur: String = "") -> void:
	var e: Variant = (p.entete.teintes as Dictionary).get(nom)
	if not e is Dictionary: return
	var masque := _image(p, e)
	if masque == null: return
	masque.convert(Image.FORMAT_L8)
	var table := PackedByteArray()
	var lut := PackedByteArray()
	if couleur.is_empty():
		lut = Marshalls.base64_to_raw(str(e.get("lut", "")))
		if lut.size() != 256: return
	else:
		table = Marshalls.base64_to_raw(str((e.get("tables", {}) as Dictionary).get(couleur, "")))
		if table.size() != 1024: return
	var cbt := float(e.get("cbt", 0.0))
	var cbs := float(e.get("cbs", 0.0))
	var crt := float(e.get("crt", 0.0))
	var crs := float(e.get("crs", 0.0))
	var d := image.get_data()
	var m := masque.get_data()
	var x0 := int(e.x)
	var y0 := int(e.y)
	var largeur := int(e.w)
	for y in int(e.h):
		var i := ((y0 + y) * COTE + x0) * 4
		var j := y * largeur
		for x in largeur:
			var a := m[j]
			if a > 0:
				var rouge := float(d[i])
				var vert := float(d[i + 1])
				var bleu := float(d[i + 2])
				var lum := 0.299 * rouge + 0.587 * vert + 0.114 * bleu
				var l := clampi(roundi(lum), 0, 255)
				var nr: float
				var nv: float
				var nb: float
				if lut.is_empty():
					var k := l * 4
					var z := table[k + 3] / 255.0
					nr = table[k] * (1.0 - z) + rouge * z
					nv = table[k + 1] * (1.0 - z) + vert * z
					nb = table[k + 2] * (1.0 - z) + bleu * z
				else:
					var yn := float(lut[l])
					var cbn := cbt + ((bleu - lum) * 0.564 - cbs) * 0.5
					var crn := crt + ((rouge - lum) * 0.713 - crs) * 0.5
					nr = yn + crn / 0.713
					nb = yn + cbn / 0.564
					nv = (yn - 0.299 * nr - 0.114 * nb) / 0.587
					nr = clampf(nr, 0.0, 255.0)
					nv = clampf(nv, 0.0, 255.0)
					nb = clampf(nb, 0.0, 255.0)
				var f := a / 255.0
				d[i] = int(rouge + (nr - rouge) * f + 0.5)
				d[i + 1] = int(vert + (nv - vert) * f + 0.5)
				d[i + 2] = int(bleu + (nb - bleu) * f + 0.5)
			i += 4
			j += 1
	image.set_data(COTE, COTE, false, Image.FORMAT_RGBA8, d)
