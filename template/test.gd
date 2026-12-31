extends Control


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var setupSuccessful := await TwitchService.instance.setup()
	if setupSuccessful:
		print("Twitch Service setup and authenticated!")
		await get_self_info()
	else:
		printerr("Twitch Service setup failed. Check authentication")
@onready var grid_container: GridContainer = $GridContainer

func _add_user_pfp(username: String) -> void:
	var user := await TwitchService.instance.get_user(username)
	if not user:
		printerr("User %s not found" % username)
		return
	var profileTexture = await TwitchService.instance.load_profile_image(user)
	if not profileTexture:
		return
	var textureRect := TextureRect.new()
	textureRect.expand_mode = TextureRect.EXPAND_KEEP_SIZE
	textureRect.texture = profileTexture
	grid_container.add_child(textureRect)

func get_self_info():
	var user := await TwitchService.instance.get_current_user()
	if not user:
		printerr("Could not get user info")
		return
	print("Authenticated as: %s (ID: %s)" % [user.display_name, user.id])
	send_prefixed_message("Bot online!")

var users: Array[String] = []

var commands: Dictionary[String, Callable] = {
	"!me": _me_command
}

func send_prefixed_message(message: String) -> void:
	pass #TwitchService.chat("[GAMBLOMATIC]: %s" % message)

func _on_twitch_eventsub_event(type: StringName, data: Dictionary) -> void:
	if type != "channel.chat.message":
		return
	var text: String = data.message.text
	var username: String = data.chatter_user_name
	if text[0] == "!":
		var cmd := text.split(' ')[0]
		if cmd in commands:
			commands[cmd].call(text, username)
	if username not in users:
		users.append(username)
		_add_user_pfp(username)
func _me_command(commandText: String, username: String):
	var suffix := " ".join(commandText.split(' ').slice(1))
	send_prefixed_message("*%s %s.*" % [username, suffix])
