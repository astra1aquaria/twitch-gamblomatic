class_name DropTerminus
extends DropResource

enum Rarity {
	COMMON,
	FLASH
}

# has an internal "name" already from DropResource
@export var formattedName: String = "Unnamed"
@export var image: Texture2D = null
@export var description: String = ""
@export var rarity: Rarity = Rarity.COMMON
@export var animations: Array[String] = []
