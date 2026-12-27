extends SceneTree
## Confere o som sem abrir o jogo: toda tomada das tabelas existe e carrega, nenhuma sobra na pasta, e as trocas de
## clima deixam só uma faixa tocando. Uso: godot --headless --path client -s ../tools/audio/conferir_sons.gd
var bad := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FALHA: ", what)

func _run() -> void:
	var sfx: Node = root.get_node("Sfx")
	var used := {}
	for n in sfx.SOUNDS:
		for k in int(sfx.SOUNDS[n][3]):
			var f := "%s_%d.ogg" % [n, k + 1]
			used[f] = true
			_check(ResourceLoader.exists(sfx.SFX_DIR + f) and load(sfx.SFX_DIR + f) is AudioStream, "tomada " + f)
	for f in DirAccess.get_files_at(sfx.SFX_DIR):
		if f.ends_with(".ogg"):
			_check(used.has(f), "arquivo sem uso " + f)
	for z in sfx.ZONES:
		_check(ResourceLoader.exists("%s%s.ogg" % [sfx.AMBIENT_DIR, sfx.ZONES[z]["amb"][0]]), "ambiente de " + z)
		for t in sfx.ZONES[z].get("tracks", []) + sfx.MOODS[sfx.ZONES[z]["base"]]["tracks"]:
			_check(ResourceLoader.exists("%s%s.ogg" % [sfx.MUSIC_DIR, t]), "faixa " + t)
	sfx.set_zone("estrada_velha")
	await create_timer(0.3).timeout
	_check(sfx.current_mood() == "explore", "clima da estrada")
	var first: String = sfx._music["name"]
	sfx.combat_ping()
	await create_timer(0.3).timeout
	_check(sfx.current_mood() == "combat", "clima de combate")
	sfx._combat_until = 0
	await create_timer(5.0).timeout
	_check(sfx.current_mood() == "explore" and sfx._music["name"] == first, "volta à mesma faixa depois da luta")
	var on := 0
	for p in sfx._music["pool"]:
		on += int(p.playing)
	_check(on == 1, "uma faixa só tocando (%d)" % on)
	# fim da faixa: entra a próxima, sem silêncio
	sfx._music["now"].seek(sfx._music["now"].stream.get_length() - 3.0)
	await create_timer(0.5).timeout
	_check(sfx._music["name"] != first and sfx._music["now"].playing, "próxima faixa da lista")
	for n in sfx.SOUNDS:
		sfx.play(n)
	print("[sons] ", "OK" if bad == 0 else "%d falhas" % bad, ": ", used.size(), " tomadas")
	quit(1 if bad else 0)
