# Anime MOBA: 1v1 lane slice

An offline, single-player MOBA prototype for mobile, built with Godot 4.
One hero per side, one lane, one tower and one nexus each, minion waves,
and a bot opponent. No network code and no accounts: everything runs on the
device.

![Gameplay with touch controls](docs/gameplay.png)

All art is placeholder shapes drawn in code, so the project has no asset
dependencies. The two heroes (Kaede and Mira) are original stand-ins.

## Run it

1. Install [Godot 4.3 or newer](https://godotengine.org/download) (standard build, not .NET).
2. Open Godot, choose **Import**, and select `project.godot` in this folder.
3. Press **F5**.

Checked on Godot 4.3 and 4.6.

### Controls

| Action | Touch | Desktop (for testing) |
| --- | --- | --- |
| Move | Left side of the screen, floating joystick | WASD |
| Basic attack | Hold **ATK**. The hero walks up to nearby targets on its own. | Hold Space |
| Ability, auto-aim | Tap **1**, **2** or **ULT** | |
| Ability, manual aim | Drag from the button, release to cast | Q / E / R cast at the mouse cursor |

Mouse clicks are treated as touches, so the on-screen controls also work
with a mouse.

### Rules of the slice

- Destroy the enemy tower, then the nexus. The nexus is shielded while its tower stands.
- Towers shoot minions first. They switch to you if no minions are in range, or if you hit the enemy hero under their tower.
- Killing or standing near dying enemies gives XP. Level 4 unlocks the ultimate, level 10 is the cap.
- Stand in your fountain to heal quickly. Dead heroes respawn there.
- Gold is tracked but there is no shop yet.

## Project layout

```
project.godot
scenes/
  menu.tscn               hero and difficulty picker
  main.tscn               the match (Arena, Map, World, Camera, HUD)
  units/*.tscn            hero, tower, nexus, melee and ranged minion (stats live here)
data/heroes/*.tres        one HeroData resource per hero, abilities included
scripts/
  core/game.gd            autoload: match setup, developer flags
  core/arena.gd           spawns everything, waves, XP and gold, win condition
  core/lane.gd            map layout constants
  core/teams.gd           team ids and colours
  units/unit.gd           base class: hp, attacks, status effects, movement
  units/hero.gd           levels, abilities, respawn
  units/minion.gd, tower.gd, nexus.gd
  combat/projectile.gd    homing basic attacks and straight-line skillshots
  combat/aoe_zone.gd      delayed area damage with a telegraph
  data/hero_data.gd, ability_data.gd
  ai/bot_brain.gd         the bot
  player/player_controller.gd
  ui/hud.gd, virtual_joystick.gd, ability_button.gd, menu.gd
```

### The one idea to keep

A `Hero` does not know who is driving it. A controller child node sets
`hero.move_input` every frame and calls `hero.try_attack()` and
`hero.cast()`. `PlayerController` does that from touch input and `BotBrain`
does it from game state. Going from 1v1 to 3v3 or 5v5 is mostly a matter of
spawning more heroes with a `BotBrain` each in `arena.gd`.

### How the bot thinks

`BotBrain` picks one state a few times per second and acts on it every frame.
Priority order:

1. **Retreat** when health is low, until healed at the fountain.
2. **Fight** the enemy hero when the health comparison looks good.
3. **Farm** enemy minions, preferring last hits.
4. **Push** the tower or nexus.
5. **Lane**: follow the allied wave, or wait at the own tower.

It never stands in enemy tower range without allied minions there. Difficulty
changes reaction time, aim error, retreat threshold, aggression and how often
abilities are used. The numbers are in `PROFILES` at the top of the script.

## Common changes

**Add a hero.** Duplicate `data/heroes/kaede.tres` in the editor, edit the
stats and the three abilities in the Inspector, then add the new path to
`HERO_PATHS` in `scripts/core/game.gd`. Abilities are data: each one is a
skillshot, a dash, or an area blast, with optional slow and stun.

**Add real art.** Open `scenes/units/hero.tscn`, add a `Sprite2D` or
`AnimatedSprite2D` child, and untick **Draw Placeholder** on the root node.
Health bars and name plates keep drawing. The same works for minions and
structures. `scripts/core/map.gd` draws the ground and can be replaced by a
`TileMapLayer` or a background image.

**Tune balance.** Unit stats are exported properties on the scenes in
`scenes/units/`. Hero and ability numbers are in the `.tres` files. Wave
timing is at the top of `scripts/core/arena.gd`.

## Developer flags

Flags go after a bare `--`:

```
# Skip the menu
godot --path . -- --quickstart

# Simulate a whole bot-vs-bot match as fast as the CPU allows, print the result, quit
godot --path . --headless --fixed-fps 60 -- --botmatch --seed=1 --difficulty=2

# Swap which hero is on which side
godot --path . --headless --fixed-fps 60 -- --botmatch --swap
```

`--botmatch` is a cheap regression and balance check: a match takes about ten
seconds to simulate and prints one line such as

```
BOTMATCH result=BLUE time=559 score=7-5 waves=26 Kaede(Blue)=lv10 Mira(Red)=lv10
```

## Put it on a phone

Android, from any OS:

1. In Godot: **Editor > Manage Export Templates > Download and Install**.
2. Install OpenJDK 17 and the Android SDK (Android Studio is the easy way), then set both paths under **Editor Settings > Export > Android**.
3. **Project > Export > Add > Android**.
4. Enable USB debugging on the phone, plug it in, and use the one-click deploy button in the top-right of the editor. Or export an APK and copy it over.

The official guide has the details:
<https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html>

iOS needs a Mac with Xcode. The project already forces landscape and uses
the Compatibility renderer, which runs on older phones.

## Known limits and next steps

- No shop or items. Gold accumulates with nothing to spend it on.
- No physics or pathfinding. Units steer in an open lane and slide around structures. A map with walls or a jungle needs `NavigationAgent2D`.
- Minions do not defend allied heroes, and fountains do not hurt intruders.
- No sound, no animations, no hit effects.
- The HUD ignores notches and rounded corners (`DisplayServer.get_display_safe_area()` is the hook for that).
- Good next milestones: a shop with five or six items, two more heroes, then a 3v3 map with a second lane.
