extends SceneTree
## Checks the calculator's arithmetic.
##   godot --headless --path . --script tools/test_calculator.gd

const Engine_ := preload("res://apps/calculator/engine.gd")

var _fails := 0


func check(what: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _init() -> void:
	var e := Engine_.new()
	var cases := [
		[["2", "+", "3"], "5"], [["2", "+", "3", "×", "4"], "14"], [["(", "2", "+", "3", ")", "×", "4"], "20"],
		[["10", "÷", "4"], "2.5"], [["0.1", "+", "0.2"], "0.3"], [["1", "÷", "3"], "0.33333333333"],
		[["2", "^", "10"], "1,024"], [["2", "^", "3", "^", "2"], "512"], [["-", "3", "²"], "-9"], [["-3", "²"], "9"],
		[["200", "+", "10", "%"], "220"], [["200", "−", "10", "%"], "180"], [["200", "×", "10", "%"], "20"], [["50", "%"], "0.5"],
		[["5", "!"], "120"], [["√(", "16", ")"], "4"], [["√(", "2", ")", "²"], "2"],
		[["sin(", "30", ")"], "0.5"], [["cos(", "90", ")"], "0"], [["sin(", "180", ")"], "0"], [["atan(", "1", ")"], "45"],
		[["ln(", "e", ")"], "1"], [["log(", "1000", ")"], "3"], [["2", "π"], "6.28318530718"], [["3", "(", "4", "+", "1", ")"], "15"],
		[["2", "+"], "2"], [["3", "×", "(", "4", "+", "1"], "15"], [["3", "×", "("], "3"],
		[["1234567", "×", "1000"], "1,234,567,000"], [["1", "÷", "8"], "0.125"], [["9", "^", "20"], "1.215766546e19"],
		[["1", "÷", "1000000000000"], "1e-12"], [["7", "−", "10"], "-3"], [["-5", "+", "2"], "-3"],
	]
	for c in cases:
		var r := e.evaluate(c[0])
		var got: String = Engine_.format(r.value) if r.ok else "error: " + r.error
		check("%s = %s" % [Engine_.describe(c[0]), c[1]] + ("" if got == c[1] else "   (got %s)" % got), got == c[1])
	var errors := [
		[["1", "÷", "0"], "Can't divide by zero"], [["√(", "-4", ")"], "Invalid input"], [["ln(", "0", ")"], "Invalid input"],
		[["tan(", "90", ")"], "Invalid input"], [["171", "!"], "Overflow"], [["2.5", "!"], "Invalid input"],
		[["10", "^", "400"], "Overflow"], [["asin(", "2", ")"], "Invalid input"], [[")"], "Invalid input"],
	]
	for c in errors:
		var r := e.evaluate(c[0])
		check("%s says \"%s\"" % [Engine_.describe(c[0]), c[1]], not r.ok and r.error == c[1])
	e.degrees = false
	check("radians: sin(π ÷ 2) = 1", Engine_.format(e.evaluate(["sin(", "π", "÷", "2", ")"]).value) == "1")
	check("nothing to work out gives no error text", e.evaluate([]).error == "" and e.evaluate(["+"]).error == "")
	check("describe spaces the operators", Engine_.describe(["12000", "+", "sin(", "30", ")", "×", "-2"]) == "12,000 + sin(30) × −2")
	print("%d failed" % _fails)
	quit(1 if _fails > 0 else 0)
