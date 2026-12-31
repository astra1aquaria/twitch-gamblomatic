extends Node

const DATA_DIRECTORY: String = "user://pools/"
const ROOT_FILE_PATH: String = ("%s/root.gmbl" % DATA_DIRECTORY)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_load_data()

func _load_data() -> void:
	var da := DirAccess.open("user://")
	if not da.dir_exists(DATA_DIRECTORY):
		da.make_dir_recursive(DATA_DIRECTORY)
	if not FileAccess.file_exists(ROOT_FILE_PATH):
		_create_empty_root()
	_load_root()

@onready var rootPool: DropTableResource = DropTableResource.new()

func _read_file_header(_fa: FileAccess, _ownerTable: DropTableResource):
	pass # no header atm, just in case!

func _parse_argument(s: String, delimiters: String = " \t\r\n\v") -> String:
	var inString: bool = false
	var escape: bool = false
	for i in s.length():
		if escape:
			escape = false
			continue
		var c: String = s[i]
		if c == '\\':
			escape = true
			continue
		if c == '"':
			inString = not inString
			continue
		if inString:
			continue
		if c in delimiters:
			return s.substr(0, i)
	return s

func _clean_argument(s: String) -> String:
	var escape := false
	var so := ""
	for c in s:
		if escape:
			if c == 'n':
				so += '\n'
			elif c == 'r':
				so += '\r'
			elif c == '0':
				so += String.chr(0)
			elif c == 't':
				so += '\t'
			elif c == 'v':
				so += '\v'
			else: so += c
			escape = false
			continue
		if c == '\\':
			escape = true
			continue
		if c == '"':
			continue
		so += c
	return so

func _clean_line(line: String) -> String:
	var uncommented := line.split('#')[0]
	var stripped := uncommented.strip_edges()
	return stripped

class PoolLine:
	var parent: PoolLine = null
	var loadedFrom: String = ""
	var depth: int = 0
	var id: String = "default"
	var weight: int = 0
	var name: String = "Empty Pool"
	var description: String = ""
	var icon: String = ""
	var rarity: String = "common"
	var animations: Array[String] = ["noanim"]
	var pity: Dictionary[String, int] = {}
	
	func _to_string() -> String:
		var baseString := ("%s(weight=%d" % [id, weight])
		if parent != null:
			baseString += ",parent=%s" % parent.id
		if name != "Empty Pool":
			baseString = "\"" + name + "\":" + baseString
		if not description.is_empty():
			baseString += ",description=\"" + description + "\""
		if not icon.is_empty():
			baseString += ",icon=\"" + icon + "\""
		if rarity != "common":
			baseString += ",rarity=%s" % rarity
		if animations != ["noanim"]:
			baseString += ",animations=" + str(animations)
		if not pity.is_empty():
			baseString += ",pity=" + str(pity)
		return baseString + ")"

func _convert_array(raw: String) -> Array[String]:
	var arr: Array[String] = []
	raw = raw.substr(1, raw.length() - 2)
	while not raw.is_empty():
		var arg := _parse_argument(raw)
		raw = raw.substr(arg.length()).strip_edges()
		arr.append(_clean_argument(arg))
	return arr

func _convert_pity_array(raw: String) -> Dictionary[String, int]:
	var pity: Dictionary[String, int] = {}
	raw = raw.substr(1, raw.length() - 2)
	while not raw.is_empty():
		var arg := _parse_argument(raw)
		raw = raw.substr(arg.length()).strip_edges()
		if ':' not in arg:
			printerr("Invalid pity field: ", raw)
			return {}
		var pitySplit := arg.split(':')
		if pitySplit.size() != 2:
			printerr("Invalid pity field: ", raw)
			return {}
		if not pitySplit[1].is_valid_int():
			printerr("Invalid pity field: ", raw)
			return {}
		pity[pitySplit[0]] = int(pitySplit[1])
	return pity


# Formats:
# id weight name? desc? icon? rarity? [anim1 anim2?]? [pityclass:weight pityclass:weight?]?
# ? represents optional, but must be provided in order!!!
# pityclass:weight looks like mainpity:10 and must be provided like that, matching a pity ID in the header!
# or the path format:
# path weight
# can NOT have children in this file!!!
# default 1 "Template Drop" "Edit user://pools/root.gmbl to change this!" "res://icon.svg" common [noanim]

func _parse_array(oline: String) -> String:
	var line := oline
	if line[0] != "[":
		return ""
	var i := 1
	line = line.substr(1)
	while not line.is_empty():
		if line[0] == ']':
			return oline.substr(0, i+1)
		var arg := _parse_argument(line, " \n\r\t\v]")
		var plen := line.length()
		line = line.substr(arg.length()).strip_edges()
		i += plen - line.length()
	printerr("Unterminated array: %s" % oline)
	return ""

func _parse_extras(pool: PoolLine, oline: String) -> PoolLine:
	var stage: int = 0
	var line := oline
	while not line.is_empty():
		if stage == 4:
			var rawArray: String = _parse_array(line)
			line = line.substr(rawArray.length()).strip_edges()
			pool.animations = _convert_array(rawArray)
			stage += 1
			continue
		if stage == 5:
			var rawArray: String = _parse_array(line)
			line = line.substr(rawArray.length()).strip_edges()
			pool.pity = _convert_pity_array(rawArray)
			stage += 1
			continue
		if stage > 5:
			printerr("Too many arguments: %s" % oline)
			return null
		var value = _parse_argument(line)
		line = line.substr(value.length()).strip_edges()
		value = _clean_argument(value)
		var fields := ["name", "description", "icon", "rarity"]
		pool.set(fields[stage], value)
		print("Sustingus!", fields[stage])
		stage += 1
	return pool

func _parse_line(oline: String, stack: Array[PoolLine], filename: String) -> PoolLine:
	# Remove empty lines and comments
	var line := _clean_line(oline)
	if line.length() == 0:
		return null
	# Count depth
	var depth: int = 0
	for c in line:
		if c == '-':
			depth += 1
	line = line.substr(depth).strip_edges()
	# Parse line
	var identifier := _parse_argument(line)
	line = line.substr(identifier.length()).strip_edges()
	identifier = _clean_argument(identifier)
	var result := PoolLine.new()
	if depth-1 >= stack.size():
		printerr("Expected no more than %d -, got %d -'s: %s" % [stack.size(), depth, oline])
		return null
	if depth > 0:
		result.parent = stack[depth-1]
	result.loadedFrom = filename
	result.id = identifier
	result.depth = depth
	var weightStr := _parse_argument(line)
	line = line.substr(weightStr.length()).strip_edges()
	weightStr = _clean_argument(weightStr)
	if not weightStr.is_valid_int():
		printerr("%s is not a valid weight: %s" % [weightStr, oline])
		return null
	result.weight = int(weightStr)
	result = _parse_extras(result, line)
	return result

func _read_pool(fa: FileAccess, ownerTable: DropTableResource) -> void:
	var stack: Array[PoolLine] = []
	var allPoolLines: Array[PoolLine] = []
	while not fa.eof_reached():
		var poolLine := _parse_line(fa.get_line(), stack, fa.get_path())
		if poolLine == null:
			continue
		allPoolLines.append(poolLine)
		if poolLine.depth == stack.size():
			stack.append(poolLine)
		elif poolLine.depth < stack.size() - 1:
			stack = stack.slice(0, poolLine.depth)
			stack.append(poolLine)
	print(allPoolLines)

func _load_root() -> void:
	var fa := FileAccess.open(ROOT_FILE_PATH, FileAccess.READ)
	_read_file_header(fa, rootPool)
	while not fa.eof_reached():
		_read_pool(fa, rootPool)

const EMPTY_ROOT_TEXT := """templatePool 1
-nullItem 1
--default 1 "Template Drop" "Edit user://pools/root.gmbl to change this!" "res://icon.svg" common [noanim]
"""

func _create_empty_root() -> void:
	var fa := FileAccess.open(ROOT_FILE_PATH, FileAccess.WRITE)
	fa.store_string(EMPTY_ROOT_TEXT)
	fa.close()
