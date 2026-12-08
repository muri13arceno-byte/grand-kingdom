class_name TestCase
extends RefCounted
## Base dos testes. Cada método que começa com "test_" vira um caso.
## Opcional: before_each() e after_each().

var tree: SceneTree
var failures: PackedStringArray = []


func check(condition: bool, message: String = "condição falsa") -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		failures.append("%s esperado <%s>, veio <%s>" % [message, str(expected), str(actual)])
