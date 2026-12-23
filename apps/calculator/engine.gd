extends RefCounted
## The calculator's arithmetic: works out a list of tokens, with the usual
## order of operations, and formats numbers for the display.
##
## Tokens are strings: a number ("12.5"), an operator ("+", "−", "×", "÷",
## "^"), a bracket, a postfix ("%", "!", "²"), a function name followed by its
## opening bracket ("sin(", "√(" and so on) or a constant ("π", "e").

const FUNCTIONS := ["sin(", "cos(", "tan(", "asin(", "acos(", "atan(", "ln(", "log(", "√("]
const CONSTANTS := {"π": PI, "e": 2.718281828459045}
const BINARY := ["+", "−", "×", "÷", "^"]
const POSTFIX := ["%", "!", "²"]

## Whether angles are in degrees (true) or radians.
var degrees := true
var _tokens: Array = []
var _at := 0
var _error := ""


static func is_number(token: String) -> bool:
	return token != "" and (token[0].is_valid_int() or token[0] == "." or (token.length() > 1 and token[0] == "-" and (token[1].is_valid_int() or token[1] == ".")))


## Works out the tokens: {ok, value} or {ok: false, error}. An expression
## that stops short ("2 +", "3 × (") is worked out as far as it goes.
func evaluate(tokens: Array) -> Dictionary:
	_tokens = tokens.duplicate()
	# Drop what is still waiting for its other half.
	while not _tokens.is_empty() and (_tokens.back() in BINARY or _tokens.back() == "(" or _tokens.back() in FUNCTIONS or _tokens.back() == "-"):
		_tokens.pop_back()
	if _tokens.is_empty():
		return {"ok": false, "error": ""}
	_at = 0
	_error = ""
	var value := _sum()
	if _error == "" and _at < _tokens.size():
		_error = "Invalid input"
	if _error == "" and (is_nan(value) or is_inf(value)):
		_error = "Overflow" if is_inf(value) else "Invalid input"
	if _error != "":
		return {"ok": false, "error": _error}
	return {"ok": true, "value": value}


func _peek() -> String:
	return _tokens[_at] if _at < _tokens.size() else ""


func _sum() -> float:
	var first := _product()
	var left: float = first[0]
	while _error == "" and _peek() in ["+", "−"]:
		var op := _peek()
		_at += 1
		var term := _product()
		var right: float = term[0]
		# "200 + 10 %" adds ten percent of 200, as a desk calculator does.
		if term[1]:
			right = left * right
		left = left + right if op == "+" else left - right
	return left


## Returns [value, whether it was nothing but a percentage].
func _product() -> Array:
	var first := _signed()
	var left: float = first[0]
	var lone: bool = first[1]
	while _error == "":
		var next := _peek()
		var op := ""
		if next in ["×", "÷"]:
			op = next
			_at += 1
		elif next == "(" or next in FUNCTIONS or CONSTANTS.has(next) or (is_number(next) and not next.begins_with("-")):
			# Side by side means multiplied: "2π", "3(4+1)".
			op = "×"
		else:
			break
		lone = false
		var right: float = _signed()[0]
		if op == "×":
			left *= right
		elif right == 0.0:
			_error = "Can't divide by zero"
		else:
			left /= right
	return [left, lone]


func _signed() -> Array:
	if _peek() == "-" or _peek() == "−":
		_at += 1
		return [-_signed()[0], false]
	return _power()


func _power() -> Array:
	var base := _postfix()
	if _peek() == "^":
		_at += 1
		var exponent: float = _signed()[0]
		var result := pow(base[0], exponent)
		if is_nan(result):
			_error = "Invalid input"
		return [result, false]
	return base


func _postfix() -> Array:
	var value := _primary()
	var percent := false
	while _error == "" and _peek() in POSTFIX:
		match _peek():
			"%":
				value /= 100.0
				percent = true
			"²":
				value *= value
				percent = false
			"!":
				value = _factorial(value)
				percent = false
		_at += 1
	return [value, percent]


func _primary() -> float:
	var token := _peek()
	if token == "":
		_error = "Invalid input"
		return 0.0
	_at += 1
	if is_number(token):
		return token.to_float()
	if CONSTANTS.has(token):
		return CONSTANTS[token]
	if token == "(" or token in FUNCTIONS:
		var inner := _sum()
		# A bracket left open closes at the end.
		if _peek() == ")":
			_at += 1
		elif _peek() != "":
			_error = "Invalid input"
		return inner if token == "(" else _apply(token, inner)
	_error = "Invalid input"
	return 0.0


func _apply(function: String, x: float) -> float:
	var angle := deg_to_rad(x) if degrees else x
	match function:
		"sin(":
			return _tidy(sin(angle))
		"cos(":
			return _tidy(cos(angle))
		"tan(":
			if absf(cos(angle)) < 1e-12:
				_error = "Invalid input"
				return 0.0
			return _tidy(tan(angle))
		"asin(", "acos(":
			if absf(x) > 1.0:
				_error = "Invalid input"
				return 0.0
			var a := asin(x) if function == "asin(" else acos(x)
			return _tidy(rad_to_deg(a) if degrees else a)
		"atan(":
			return _tidy(rad_to_deg(atan(x)) if degrees else atan(x))
		"ln(", "log(":
			if x <= 0.0:
				_error = "Invalid input"
				return 0.0
			return log(x) if function == "ln(" else log(x) / log(10.0)
		"√(":
			if x < 0.0:
				_error = "Invalid input"
				return 0.0
			return sqrt(x)
	return x


## sin(180°) and the like come out a hair off zero; this puts them back.
func _tidy(x: float) -> float:
	return 0.0 if absf(x) < 1e-12 else x


func _factorial(x: float) -> float:
	if x < 0.0 or x != floorf(x):
		_error = "Invalid input"
		return 0.0
	if x > 170.0:
		_error = "Overflow"
		return 0.0
	var out := 1.0
	for i in range(2, int(x) + 1):
		out *= i
	return out


## A number as the display shows it: up to 12 significant digits, digits
## grouped in threes, very large and very small ones in scientific notation.
static func format(value: float, group: bool = true) -> String:
	if value == 0.0:
		return "0"
	var size := absf(value)
	if size >= 1e15 or size < 1e-9:
		var exponent := int(floorf(log(size) / log(10.0)))
		var mantissa := value / pow(10.0, exponent)
		if absf(mantissa) >= 9.9999999995:
			mantissa /= 10.0
			exponent += 1
		return "%se%d" % [_trim(String.num(mantissa, 9)), exponent]
	var whole_digits := maxi(1, int(floorf(log(size) / log(10.0))) + 1)
	var text := _trim(String.num(value, clampi(12 - whole_digits, 0, 12)))
	if text == "-0":
		text = "0"
	return group_digits(text) if group else text


static func _trim(text: String) -> String:
	if "." in text:
		text = text.rstrip("0").rstrip(".")
	return text


## Puts a comma between each three digits of the whole part.
static func group_digits(text: String) -> String:
	var negative := text.begins_with("-")
	var body := text.substr(1) if negative else text
	var whole := body.get_slice(".", 0)
	var rest := body.substr(whole.length())
	var out := ""
	for i in whole.length():
		if i > 0 and (whole.length() - i) % 3 == 0:
			out += ","
		out += whole[i]
	return ("-" if negative else "") + out + rest


## The tokens as a line of text, for the display and the history.
static func describe(tokens: Array) -> String:
	var out := ""
	for i in tokens.size():
		var token: String = tokens[i]
		var text := token
		if is_number(token):
			text = group_digits(token)
			if text.begins_with("-"):
				text = "−" + text.substr(1)
		elif token == "-":
			text = "−"
		if token in BINARY and token != "^":
			out += " %s " % text
		else:
			out += text
	return out
