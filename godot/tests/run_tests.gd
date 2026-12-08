extends SceneTree
## Runner headless. Uso:
##   Godot_console.exe --headless --path godot -s res://tests/run_tests.gd
## Sai com 0 se tudo passou, 1 se algo falhou.

const TEST_DIR: String = "res://tests/unit"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Espera um frame para os autoloads estarem na árvore.
	await process_frame
	var passed: int = 0
	var failed: int = 0
	for file: String in _test_files():
		var script: GDScript = load(file) as GDScript
		if script == null or not script.can_instantiate():
			printerr("FALHOU  %s (script não carregou)" % file)
			failed += 1
			continue
		for method: Dictionary in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var test: TestCase = script.new() as TestCase
			if test == null:
				printerr("FALHOU  %s (não estende TestCase)" % file)
				failed += 1
				break
			test.tree = self
			if test.has_method("before_each"):
				await test.call("before_each")
			await test.call(name)
			if test.has_method("after_each"):
				await test.call("after_each")
			var label: String = "%s::%s" % [file.get_file().get_basename(), name]
			if test.failures.is_empty():
				print("ok      ", label)
				passed += 1
			else:
				failed += 1
				printerr("FALHOU  ", label)
				for msg: String in test.failures:
					printerr("        - ", msg)
	print("\n%d passaram, %d falharam" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)


func _test_files() -> PackedStringArray:
	var out: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(TEST_DIR)
	if dir == null:
		printerr("Pasta de testes não encontrada: ", TEST_DIR)
		return out
	for f: String in dir.get_files():
		# No export os .gd viram .gd.remap; aqui só rodamos no editor/headless.
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(TEST_DIR.path_join(f))
	out.sort()
	return out
