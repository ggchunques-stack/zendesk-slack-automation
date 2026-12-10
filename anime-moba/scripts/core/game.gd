extends Node
## Autoload "Game": match setup chosen in the menu, plus developer flags.
##
## Developer flags go after a bare "--" on the command line:
##   godot --path . -- --quickstart          skip the menu
##   godot --path . --headless --fixed-fps 60 -- --botmatch
##                                           simulate a bot-vs-bot match and quit

const MAIN_SCENE := "res://scenes/main.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"

## Add a path here after creating a new HeroData resource.
const HERO_PATHS: Array[String] = [
	"res://data/heroes/kaede.tres",
	"res://data/heroes/mira.tres",
]

const DIFFICULTY_NAMES: Array[String] = ["Easy", "Normal", "Hard"]

var player_hero_path: String = HERO_PATHS[0]
var bot_hero_path: String = HERO_PATHS[1]
var bot_difficulty := 1
## When true both heroes are bots and the camera just follows the action.
var spectate := false

## Skip the menu (set by --quickstart and --botmatch).
var skip_menu := false
## Print the result and quit when the match ends (set by --botmatch).
var quit_on_match_end := false
## Game-time limit for --botmatch before it is reported as a stalemate.
var botmatch_time_limit := 1500.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--quickstart":
			skip_menu = true
		elif arg == "--botmatch":
			skip_menu = true
			spectate = true
			quit_on_match_end = true
		elif arg.begins_with("--difficulty="):
			bot_difficulty = clampi(arg.get_slice("=", 1).to_int(), 0, 2)
		elif arg.begins_with("--seed="):
			seed(arg.get_slice("=", 1).to_int())
		elif arg == "--swap":
			var tmp := player_hero_path
			player_hero_path = bot_hero_path
			bot_hero_path = tmp


func load_hero(path: String) -> HeroData:
	return load(path) as HeroData
