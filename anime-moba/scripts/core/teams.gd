class_name Teams
## Team ids and helpers. Blue attacks left-to-right, Red right-to-left.

enum { BLUE, RED }

const NAMES := {
	BLUE: "Blue",
	RED: "Red",
}

const COLORS := {
	BLUE: Color(0.30, 0.62, 1.0),
	RED: Color(1.0, 0.36, 0.36),
}


static func enemy_of(team: int) -> int:
	return RED if team == BLUE else BLUE


## +1 for the team that pushes towards +x, -1 for the other one.
static func forward(team: int) -> float:
	return 1.0 if team == BLUE else -1.0


static func color(team: int) -> Color:
	return COLORS[team]


static func name_of(team: int) -> String:
	return NAMES[team]
