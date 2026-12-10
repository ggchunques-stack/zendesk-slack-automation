class_name Lane
## Layout of the single lane. All x positions are given for Blue and mirrored
## for Red, so the map stays symmetric when you tweak a number.

const LENGTH := 3200.0
const CENTER_Y := 360.0
const HALF_WIDTH := 190.0

const FOUNTAIN_X := 110.0
const FOUNTAIN_RADIUS := 170.0
const NEXUS_X := 300.0
const MINION_SPAWN_X := 420.0
const TOWER_X := 1050.0
## Towers sit on the upper edge of the lane so minion waves walk past them
## instead of bumping into them.
const TOWER_Y_OFFSET := -130.0


static func mirror_x(x: float, team: int) -> float:
	return x if team == Teams.BLUE else LENGTH - x


static func fountain(team: int) -> Vector2:
	return Vector2(mirror_x(FOUNTAIN_X, team), CENTER_Y)


static func nexus(team: int) -> Vector2:
	return Vector2(mirror_x(NEXUS_X, team), CENTER_Y)


static func minion_spawn(team: int) -> Vector2:
	return Vector2(mirror_x(MINION_SPAWN_X, team), CENTER_Y)


static func tower(team: int) -> Vector2:
	return Vector2(mirror_x(TOWER_X, team), CENTER_Y + TOWER_Y_OFFSET)


## How far a position is along the lane from the given team's point of view.
static func progress(pos: Vector2, team: int) -> float:
	return pos.x if team == Teams.BLUE else LENGTH - pos.x


static func clamp_point(p: Vector2, margin: float) -> Vector2:
	return Vector2(
		clampf(p.x, margin, LENGTH - margin),
		clampf(p.y, CENTER_Y - HALF_WIDTH + margin, CENTER_Y + HALF_WIDTH - margin)
	)
