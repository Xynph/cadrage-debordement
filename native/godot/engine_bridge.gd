class_name NativeEngineBridge
extends Node
## Private JSON-lines worker. All blocking pipe operations run on _thread.
## Node already owns `ready`; model_changed is the authoritative engine-ready event.
signal model_changed(model: Dictionary)
## Réponse partielle sans modèle (« Continuer » : avance en tranches, native/engine/continuer.cjs).
signal progressed(progress: Dictionary)
signal command_failed(message: String)
## Réponse à une demande « discrète » (send_discret) : `model` est à jour ; `erreur` non vide si le moteur refuse.
signal discret_recu(erreur: String)
## Sortie d'erreur du moteur, indépendante de la réponse à une commande.
signal engine_diagnostic(message: String)
## Sauvegarde en arrière-plan du moteur (après la réponse) : state = "started", "done" ou "failed" (message = raison).
signal persist_changed(state: String, message: String)
## Liste des carrières enregistrées (commande « career_slots ») : {active, saved}.
signal career_slots_changed(slots: Dictionary)

const IMPORT_LIMIT_BYTES := 8 * 1024 * 1024
const WORLD_IMPORT_LIMIT_BYTES := 16 * 1024 * 1024
const REQUEST_LIMIT_BYTES := 17 * 1024 * 1024
const WORLD_REQUEST_LIMIT_BYTES := 34 * 1024 * 1024
const NATIONALE_IMPORT_LIMIT_BYTES := 20 * 1024 * 1024
const EXTENDED_IMPORT_LIMIT_BYTES := 24 * 1024 * 1024
const EXTENDED_REQUEST_LIMIT_BYTES := 50 * 1024 * 1024
const RESPONSE_BLOCK_BYTES := 64 * 1024
const LINE_FEED := 10
## Arrêt : le moteur écrit d'abord la dernière décision courante encore en attente (écriture différée, plusieurs
## secondes sur un PC lent ou un gros profil) avant de répondre à « shutdown » puis de sortir. Il n'est tué qu'après
## ce délai sans réponse, ou STOP_AFTER_REPLY_MS après sa réponse : un arrêt à 2 s perdait cette décision.
const STOP_GRACE_MS := 20000
const STOP_AFTER_REPLY_MS := 2000
## Mémoire du moteur : sans plafond, Node laisse son tas grossir jusqu'à la mémoire physique (le moteur Monde a
## atteint 4,7 Go puis a été tué sur un PC de 8 Go) alors qu'une carrière n'en retient que ~0,6 Go. Plafond de
## 2 Go et jeune génération de 32 Mo : pic mesuré 1,9 Go au lieu de 3,6 Go sur 12 semaines, durées inchangées.
const NODE_MEMORY_ARGS := ["--max-old-space-size=2048", "--max-semi-space-size=32"]
## Modèle confirmé par le moteur (dernière réponse appliquée). Les sections que le moteur n'a pas changées sont les
## mêmes objets d'une réponse à l'autre : l'interface les lit sans les modifier (copie avant toute retouche locale,
## voir optimistic_decisions.gd).
var model: Dictionary = {}
var last_response_ok := false
## « Mes carrières » : accusé de réouverture envoyé par le moteur, hors du modèle.
var last_response_reopened := false
## Dernière mesure du pont (commande, moteur_ms, analyse_ms, composition_ms, file_ms, octets, sections).
var last_timing: Dictionary = {}
## Sections changées par la dernière réponse appliquée : {clé: true} pour une section entière, {clé: {nom: true}}
## pour une sous-section de clubLife/meta/staff/decisions/live. Vide : rien n'a changé (lecture, refus sans effet).
## Réponse complète (premier modèle, révision perdue) : last_full_model vaut true.
var last_changes: Dictionary = {}
var last_full_model := false
var career_slots: Dictionary = {}
var career_reopened := false
var child_pid: int = -1
var _stdio: FileAccess
var _stderr: FileAccess
var _thread: Thread
var _stderr_thread: Thread
var _mutex := Mutex.new()
var _wake := Semaphore.new()
var _queue: Array[Dictionary] = []
var _next_id: int = 0
## Noms des dernières commandes envoyées (les 256 dernières) : les recettes vérifient ce qu'un clic a demandé.
var sent_commands: PackedStringArray = []
## Identifiants des demandes discrètes sans réponse.
var _discrets := {}
var _stopping: bool = false
var _stop_deadline_ms: int = 0
## Une panne n’est annoncée qu’une fois par moteur démarré.
var _panne_signalee: bool = false
# Révision du modèle annoncée au moteur : propriété du fil d’E/S. Le modèle lui-même (`model`) appartient au fil
# principal, qui applique les patchs dans l'ordre des réponses (call_deferred garde cet ordre).
var _base_revision: int = -1

static func import_preflight(text: String, byte_count: int) -> String:
	if byte_count <= IMPORT_LIMIT_BYTES: return ""
	if byte_count > EXTENDED_IMPORT_LIMIT_BYTES: return "Fichier trop volumineux (24 Mio UTF-8 maximum)."
	var parser := JSON.new()
	if parser.parse(text) == OK and parser.data is Dictionary:
		# Export compressé (exportVersion 4) : l'édition n'est lisible qu'après décompression ; le moteur compare alors
		# le fichier au plafond de l'édition (24 Mio au plus, déjà vérifié ci-dessus).
		if parser.data.get("exportVersion") == 4 and parser.data.get("compression") == "gzip" and parser.data.get("data") is String:
			return ""
		var state: Variant = parser.data.get("state")
		if state is Dictionary:
			var mode: Variant = state.get("worldMode")
			var database: Variant = state.get("commonDatabase")
			if mode is Dictionary and database is Dictionary and database.size() == 2 and not state.has("franceMode") and not state.has("lnrMode"):
				var id := str(database.get("id", ""))
				var versions := {"rugby-world-2026-11-08-v1": 1, "rugby-world-2026-11-09-pacific-v2": 2, "rugby-world-2026-11-09-japan-v3": 3, "rugby-world-2026-11-09-nationale-v4": 4, "rugby-world-2026-11-09-champ-v5": 5}
				if versions.has(id) and mode.get("catalogue") == id and mode.get("version") == versions[id] and database.get("version") == versions[id]:
					var version := int(versions[id])
					var cap := EXTENDED_IMPORT_LIMIT_BYTES if version == 5 else (NATIONALE_IMPORT_LIMIT_BYTES if version == 4 else WORLD_IMPORT_LIMIT_BYTES)
					return "" if byte_count <= cap else "Fichier trop volumineux (%d Mio UTF-8 maximum pour cette édition)." % int(float(cap) / 1048576.0)
	return "Fichier trop volumineux (8 Mio UTF-8 maximum pour cette édition)."

func start(data_dir: String) -> void:
	if child_pid > 0 or _thread != null:
		command_failed.emit("Le moteur est déjà démarré.")
		return
	var root := OS.get_executable_path().get_base_dir()
	var node_path := root.path_join("runtime/node.exe")
	var worker_path := root.path_join("engine/worker.cjs")
	if OS.has_feature("macos") and not OS.has_feature("editor"):
		# Inside the .app: executable in Contents/MacOS, data in Resources.
		var contents := root.get_base_dir()
		node_path = contents.path_join("Helpers/node")
		worker_path = contents.path_join("Resources/engine/worker.cjs")
	if OS.has_feature("editor"):
		worker_path = ProjectSettings.globalize_path("res://../engine/worker.cjs")
		node_path = str(ProjectSettings.get_setting("native_engine/node_executable", node_path))
		worker_path = str(ProjectSettings.get_setting("native_engine/worker_path", worker_path))
		if OS.has_environment("CD_NODE_EXECUTABLE"):
			node_path = OS.get_environment("CD_NODE_EXECUTABLE")
	if not FileAccess.file_exists(node_path) or not FileAccess.file_exists(worker_path):
		command_failed.emit("Moteur embarqué introuvable : " + node_path + " · " + worker_path)
		return
	if not data_dir.is_absolute_path():
		command_failed.emit("Le dossier PrototypeGodot doit être absolu.")
		return
	# No command interpreter, network server, or browser process.
	# Harnais de test (suites de la vraie feuille de sélection) : poste libre pris sans candidature. Jamais dans le jeu livré,
	# qui n'a pas la fonction « editor » ; le moteur ne lit aucune variable d'environnement pour ce réglage.
	var harnais := PackedStringArray()
	if OS.has_feature("editor") and OS.get_environment("CD_HARNAIS_POSTE_DIRECT") == "1":
		harnais.append("--harnais-poste-direct")
	var process := OS.execute_with_pipe(node_path, PackedStringArray(NODE_MEMORY_ARGS + [worker_path, "--events", "--data-dir", data_dir]) + harnais, true)
	if process.is_empty():
		command_failed.emit("Impossible de démarrer le moteur local.")
		return
	_stdio = process.stdio
	_stderr = process.stderr
	child_pid = int(process.pid)
	_stopping = false
	_panne_signalee = false
	_stop_deadline_ms = 0
	_discrets.clear()
	_wake = Semaphore.new()
	_base_revision = -1
	_thread = Thread.new()
	var error := _thread.start(_io_loop)
	if error != OK:
		OS.kill(child_pid)
		_release()
		command_failed.emit("Impossible de démarrer le pont asynchrone.")
		return
	_stderr_thread = Thread.new()
	if _stderr_thread.start(_stderr_loop) != OK:
		OS.kill(child_pid)
		_release()
		command_failed.emit("Impossible de lire les erreurs du moteur local.")
		return
	set_process(true)
	send("snapshot")

func send(command: String, payload: Dictionary = {}) -> void:
	if _stopping or child_pid <= 0:
		command_failed.emit("Le moteur est fermé.")
		return
	_next_id += 1
	sent_commands.append(command)
	if sent_commands.size() > 256: sent_commands = sent_commands.slice(sent_commands.size() - 256)
	var request := {"id": _next_id, "command": command, "payload": payload.duplicate(true)}
	# The reader applies the edition-specific 8/16/20/24 MiB save limits. Only imports
	# can use the larger bounded envelope for escaped world save text.
	if command == "import":
		var text := str(payload.get("text", ""))
		var refusal := import_preflight(text,text.to_utf8_buffer().size())
		if not refusal.is_empty():
			command_failed.emit(refusal)
			return
	var envelope_limit := EXTENDED_REQUEST_LIMIT_BYTES if command == "import" else REQUEST_LIMIT_BYTES
	if JSON.stringify(request).to_utf8_buffer().size() > envelope_limit:
		command_failed.emit("Message trop volumineux après encodage JSON.")
		return
	_mutex.lock()
	_queue.append(request)
	_mutex.unlock()
	_wake.post()

## Demande qui n'occupe pas le jeu (bouton « Express » du direct) : le moteur traite les demandes dans l'ordre, sa
## réponse met `model` à jour et n'émet que `discret_recu` (ni `model_changed` ni `command_failed`).
func send_discret(command: String, payload: Dictionary) -> bool:
	if _stopping or child_pid <= 0: return false
	var avant := _next_id
	send(command, payload)
	if _next_id == avant: return false
	_discrets[_next_id] = true
	return true

## Demandes discrètes encore sans réponse.
func discrets_en_route() -> int:
	return _discrets.size() if child_pid > 0 and not _stopping else 0

func stop() -> void:
	if child_pid <= 0 or _stopping:
		return
	send("shutdown")
	_stopping = true
	_stop_deadline_ms = Time.get_ticks_msec() + STOP_GRACE_MS

func _io_loop() -> void:
	var pending := PackedByteArray()
	while true:
		_wake.wait()
		_mutex.lock()
		if _queue.is_empty():
			_mutex.unlock()
			return
		var request: Dictionary = _queue.pop_front()
		_mutex.unlock()
		var sent_us := Time.get_ticks_usec()
		# Annonce la révision détenue : le moteur ne renvoie alors que les parties modifiées.
		var envelope := request.duplicate()
		envelope["base"] = _base_revision
		_stdio.store_buffer((JSON.stringify(envelope) + "\n").to_utf8_buffer())
		if _stdio.get_error() != OK:
			call_deferred("_transport_error", "Écriture impossible vers le moteur local.")
			return
		# Keep bytes across reads and decode only a complete JSON line.
		var end := pending.find(LINE_FEED)
		while end < 0:
			var block := _stdio.get_buffer(RESPONSE_BLOCK_BYTES)
			# Godot can flag a short pipe read as an error even when it returned bytes.
			if block.is_empty():
				call_deferred("_transport_error", "Réponse du moteur local illisible ou processus arrêté.")
				return
			var start := pending.size()
			pending.append_array(block)
			end = pending.find(LINE_FEED, start)
		var remainder := pending.slice(end + 1)
		pending.resize(end)
		var line := pending.get_string_from_utf8()
		pending = remainder
		var received_us := Time.get_ticks_usec()
		var parser := JSON.new()
		var parse_error := parser.parse(line) if not line.is_empty() else ERR_PARSE_ERROR
		if line.is_empty() or parse_error != OK:
			call_deferred("_transport_error", "Réponse du moteur local illisible ou processus arrêté.")
			return
		var response: Variant = parser.data
		if not response is Dictionary:
			call_deferred("_transport_error", "Réponse du moteur local illisible ou processus arrêté.")
			return
		if response.get("id") != request.id and response.get("id") != null:
			call_deferred("_transport_error", "Réponse du moteur : identifiant inattendu.")
			return
		if response.get("id") == null:
			# Uncorrelated responses cannot complete a queued request safely.
			# Terminate our child rather than leaving a live worker with no reader.
			call_deferred("_transport_error", str(response.get("error", "Réponse sans identifiant : moteur fermé.")))
			return
		if response.get("patch") is Dictionary:
			# Lot 23 : plus de reconstruction ni de copie profonde du modèle complet (~13 Mo, 250-850 ms par réponse)
			# ici. Le fil principal ne remplace que les sections changées (`apply_patch` dans `_accept`), sans copie.
			if not well_formed_patch(response["patch"]):
				call_deferred("_transport_error", "Réponse différentielle du moteur illisible.")
				return
			_base_revision = int(response["patch"].get("rev", -1))
		# Mesure du pont : moteur + transfert, puis analyse JSON (fil d’E/S).
		response["_pont"] = {"command": str(request.command), "moteur_ms": (received_us - sent_us) / 1000.0, "analyse_ms": (Time.get_ticks_usec() - received_us) / 1000.0, "octets": line.length(), "recu_us": Time.get_ticks_usec()}
		parser = null
		call_deferred("_accept", response)
		if request.command == "shutdown":
			return

## Forme d'un patch (native/engine/model-delta.cjs) : {rev, full, keys, set, sub:{clé:{keys, set}}}.
static func well_formed_patch(patch: Dictionary) -> bool:
	if not (patch.get("keys") is Array and patch.get("set") is Dictionary and patch.get("sub") is Dictionary): return false
	var nested: Dictionary = patch["sub"]
	for part: Variant in nested.values():
		if not (part is Dictionary and part.get("keys") is Array and part.get("set") is Dictionary): return false
	return true

## Applique un patch au modèle `previous` (mêmes clés, même ordre qu'une réponse complète) et note les sections
## changées dans `changes`. Seules les sections changées sont neuves ; les autres sont reprises telles quelles (sans
## copie). Renvoie {} si le patch exige une section absente de `previous` (révision perdue).
## Exemple : `var next := NativeEngineBridge.apply_patch(model, patch, changes)`.
static func apply_patch(previous: Dictionary, patch: Dictionary, changes: Dictionary) -> Dictionary:
	if not well_formed_patch(patch): return {}
	var keys: Array = patch["keys"]
	var changed: Dictionary = patch["set"]
	var nested: Dictionary = patch["sub"]
	var full := bool(patch.get("full", true))
	var next: Dictionary = {}
	for key: Variant in keys:
		if nested.has(key):
			var part: Dictionary = nested[key]
			var part_set: Dictionary = part["set"]
			var part_keys: Array = part["keys"]
			var earlier: Variant = null if full else previous.get(key)
			var before: Dictionary = earlier if earlier is Dictionary else {}
			var inner: Dictionary = {}
			var touched: Dictionary = {}
			for name: Variant in part_keys:
				if part_set.has(name):
					inner[name] = part_set[name]
					touched[name] = true
				elif before.has(name): inner[name] = before[name]
				else: return {}
			# Sous-section retirée : la section a changé aussi.
			if not (earlier is Dictionary): changes[key] = true
			elif not touched.is_empty() or before.size() != inner.size(): changes[key] = touched
			next[key] = inner
		elif changed.has(key):
			next[key] = changed[key]
			changes[key] = true
		elif not full and previous.has(key): next[key] = previous[key]
		else: return {}
	if not full:
		for key: Variant in previous:
			if not next.has(key): changes[key] = true
	return next

## Joueur libre : les écrans montrent le salaire auquel l'agent ouvrira (`salaireOuverture`), pas le devis du marché.
static func annoncer_ouvertures(valeur: Dictionary) -> void:
	var marche: Variant = valeur.get("market")
	if not marche is Array: return
	for piste: Variant in marche:
		if piste is Dictionary and piste.has("salaireOuverture"): piste["salary"] = piste["salaireOuverture"]

## Réponse discrète : seul `model` change ; `last_response_ok`, `last_changes` et `last_timing` restent ceux de la
## dernière demande du jeu.
func _accept_discret(response: Dictionary) -> void:
	if response.get("patch") is Dictionary:
		var next := apply_patch(model, response["patch"], {})
		var patch_keys: Variant = response["patch"].get("keys")
		if next.is_empty() and not (patch_keys is Array and patch_keys.is_empty()):
			_transport_error("Réponse différentielle du moteur illisible.")
			return
		if not next.is_empty(): model = next
	elif response.get("model") is Dictionary: model = response.model
	annoncer_ouvertures(model)
	discret_recu.emit("" if response.get("ok", false) else str(response.get("error", "Commande refusée.")))

func _accept(response: Dictionary) -> void:
	if _discrets.erase(int(response.get("id", -1))):
		_accept_discret(response)
		return
	last_timing = response.get("_pont", {})
	# Réponse à « shutdown » : la décision en attente est écrite, le moteur sort aussitôt.
	if _stopping and str(last_timing.get("command", "")) == "shutdown" and _stop_deadline_ms > 0:
		_stop_deadline_ms = mini(_stop_deadline_ms, Time.get_ticks_msec() + STOP_AFTER_REPLY_MS)
	last_timing["file_ms"] = (Time.get_ticks_usec() - int(last_timing.get("recu_us", Time.get_ticks_usec()))) / 1000.0
	last_response_ok = bool(response.get("ok", false))
	career_reopened = bool(response.get("reopened", false))
	last_response_reopened = last_response_ok and response.get("reopened", false) == true
	if response.get("patch") is Dictionary:
		var composed_us := Time.get_ticks_usec()
		var changes: Dictionary = {}
		var patch: Dictionary = response["patch"]
		var next := apply_patch(model, patch, changes)
		var patch_keys: Variant = patch.get("keys")
		if next.is_empty() and not (patch_keys is Array and patch_keys.is_empty()):
			_transport_error("Réponse différentielle du moteur illisible.")
			return
		response.erase("patch")
		response["model"] = next
		last_full_model = bool(patch.get("full", true))
		last_changes = changes
		last_timing["composition_ms"] = (Time.get_ticks_usec() - composed_us) / 1000.0
		last_timing["sections"] = changes.keys()
	elif response.get("model") is Dictionary:
		last_full_model = true
		last_changes = {}
	# Liste des carrières à jour avant le modèle : l'écran redessiné par le modèle ne montre jamais une carrière déjà supprimée.
	if response.get("careerSlots") is Dictionary: career_slots = response.careerSlots
	if response.get("model") is Dictionary:
		model = response.model
		annoncer_ouvertures(model)
		model_changed.emit(model)
	elif last_response_ok and response.get("progress") is Dictionary:
		progressed.emit(response.progress)
	if not response.get("ok", false):
		command_failed.emit(str(response.get("error", "Commande refusée.")))
	elif response.get("careerSlots") is Dictionary: career_slots_changed.emit(career_slots)

func _stderr_loop() -> void:
	while true:
		var line := _stderr.get_line()
		if not line.is_empty():
			call_deferred("_report_stderr", line)
		if _stderr.get_error() != OK:
			return

## Événements du moteur sur la sortie d'erreur (une ligne « CD_EVENT {json} »), hors des réponses : ils ne sont jamais
## pris pour une erreur et ne changent ni les réponses ni leur ordre.
const EVENT_PREFIX := "CD_EVENT "

func _report_stderr(message: String) -> void:
	if message.begins_with(EVENT_PREFIX):
		handle_engine_event(message.substr(EVENT_PREFIX.length()))
		return
	engine_diagnostic.emit("Moteur local : " + message)

## Interprète un événement du moteur ; renvoie vrai s'il a été reconnu (ligne illisible ou inconnue : ignorée).
func handle_engine_event(json_text: String) -> bool:
	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Dictionary): return false
	var event := str(parsed.get("event", ""))
	if event == "pack_import_error":
		print("Import de pack : ", str(parsed.get("detail", "")).c_escape())
		return true
	if event != "persist": return false
	var state := str(parsed.get("state", ""))
	if not state in ["started", "done", "failed"]: return false
	persist_changed.emit(state, str(parsed.get("message", "")))
	return true

func _transport_error(message: String) -> void:
	# Le fil d’E/S rapporte aussi la fin du processus que l’on vient d’arrêter : même panne, pas de seconde alerte.
	var deja := _panne_signalee
	_panne_signalee = true
	_stopping = true
	_mutex.lock()
	_queue.clear()
	_mutex.unlock()
	if child_pid > 0:
		if OS.is_process_running(child_pid):
			if OS.kill(child_pid) == OK: _release()
		else:
			_release()
	if not deja: command_failed.emit(message)

func _process(_delta: float) -> void:
	if child_pid <= 0: return
	# Poll once. Successful OS.kill also reaps the child on Unix; release it
	# immediately rather than querying that PID again on the following frame.
	var running := OS.is_process_running(child_pid)
	if _stopping and _stop_deadline_ms > 0 and Time.get_ticks_msec() >= _stop_deadline_ms and running:
		if OS.kill(child_pid) == OK: _release()
		return
	if not running:
		# Libéré AVANT le signal : l'interface voit un moteur arrêté (child_pid <= 0) et propose de le relancer.
		var unexpected := not _stopping
		_release()
		if unexpected and not _panne_signalee:
			_panne_signalee = true
			command_failed.emit("Le processus moteur s’est arrêté.")

func _release() -> void:
	# Called only once the child is dead, so pipe reads cannot remain blocked.
	if _thread != null:
		_wake.post()
		if _thread.is_started():
			_thread.wait_to_finish()
		_thread = null
	if _stderr_thread != null:
		if _stderr_thread.is_started():
			_stderr_thread.wait_to_finish()
		_stderr_thread = null
	if _stdio != null:
		_stdio.close()
	if _stderr != null:
		_stderr.close()
	_stdio = null
	_stderr = null
	child_pid = -1
	_mutex.lock()
	_queue.clear()
	_mutex.unlock()
	set_process(false)

func _exit_tree() -> void:
	# Normal stop() completes asynchronously. Forced application close still
	# terminates the child; the next launch checks/reclaims a dead-PID lock.
	if child_pid > 0 and OS.is_process_running(child_pid):
		OS.kill(child_pid)
	_release()
