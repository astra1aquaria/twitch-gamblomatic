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

func _load_root() -> void:
	var fa := FileAccess.open(ROOT_FILE_PATH, FileAccess.READ)
	_read_file_header(fa, rootPool)
	#while not fa.eof_reached():
	#	pass

const EMPTY_ROOT_TEXT := """templatePool 1
-nullItem 1
--default 1 "res://icon.svg" "Template Drop" "Edit user://pools/root.gmbl to change this!" common [noanim]
"""

func _create_empty_root() -> void:
	var fa := FileAccess.open(ROOT_FILE_PATH, FileAccess.WRITE)
	fa.store_string(EMPTY_ROOT_TEXT)
	fa.close()
