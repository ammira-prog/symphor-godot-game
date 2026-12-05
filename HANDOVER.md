# Project Symphor: handover guide

A portrait (720 x 1280) endless dodger for phones, made in **Godot 4.7**.
The player flies up and down to dodge obstacles coming from the right,
collects gems and scores points. This guide is for whoever is adding the artwork.

## 1. Open the project

1. Install Godot 4.7 (the standard version, not .NET).
2. In the Godot project list click **Import**, choose `project.godot` in this folder, then **Import & Edit**.
3. Press **F5** (Play). Arrow keys move the player. On a phone you touch and drag.

The first time, Godot spends a few seconds importing the images and sounds.

## 2. Replace the placeholder shapes with your artwork

Put the images in the **`art/`** folder using exactly these file names.
Press Play and the game uses them. **Any file you leave out keeps its placeholder shape**,
so you can swap things one at a time.

| File in `art/` | What it is | Suggested size | Notes |
|---|---|---|---|
| `player.png` | The player character | 512 x 512 | Transparent background. Drawn about 130 px tall on screen. |
| `obstacle_ground.png` | Obstacles standing on the floor | 180 x 720 | Stretched to each obstacle's height. Put the "top" of the obstacle at the top of the picture. |
| `obstacle_ceiling.png` | Obstacles hanging from the ceiling | 180 x 720 | Optional. If missing, the ground picture is flipped upside down. |
| `obstacle_triangle.png` | The triangle obstacle (point up, from the floor) | 280 x 620 | Optional. If missing, the plain triangle stays. |
| `gem.png` | The collectible gem | 256 x 256 | Transparent background. Drawn about 56 px on screen. |
| `background.png` | Full-screen background | 1080 x 1920 | Portrait. It is scaled to cover the screen. |

Working examples of every file are in **`art/examples/`**. Copy one up into `art/` and replace it with your own.
Those example copies are not used by the game.

Tips:
- Use **PNG with a transparent background** (`.webp` and `.jpg` also work, but have no transparency in `.jpg`).
- Obstacle pictures are **stretched** because the heights change. Make them tolerant of stretching (pillars, vines, walls), or set `OBSTACLE_TILE` to `true` in `art.gd` to repeat the picture instead.
- Obstacles are 90 px wide on screen (the triangle is 140 px). Wider pictures are squeezed to that width.

### Sizes and hitboxes

`art.gd` holds the on-screen picture sizes and the player's hitbox (`PLAYER_HITBOX_RADIUS`).
The hitbox is separate from the picture, so the art can be a little bigger than the part that counts as a hit.
Obstacle hitboxes match the obstacle's drawn rectangle.

## 3. Sounds

The sounds live in **`audio/`**. To change one, replace the file with the same name
(`.wav`, `.ogg` or `.mp3` all work; if you add an `.ogg` of a name that already has a `.wav`, delete the `.wav`).

`music` (loops), `point`, `hit`, `click`, `gem`, `close` (close call), `logo` (intro).

## 4. Where things are

| File | What it does |
|---|---|
| `main.gd` | Game flow, speed, obstacle order, gems, close calls, saving, sounds. The difficulty settings are the constants at the top. |
| `obstacle.gd` | One obstacle (rectangle, triangle, falling, rising). |
| `player.gd` | The player and the touch / keyboard controls. |
| `gem.gd` | One collectible gem. |
| `powerup.gd` | The power-up pickup (shield, magnet, slow-mo). Optional art: `powerup_shield.png`, `powerup_magnet.png`, `powerup_slow.png` (about 256 x 256, transparent). |
| `ui.gd` | Start screen, pause, game over and the logo intro. |
| `art.gd` | Artwork sizes and hitbox settings. |
| `logo/` | The publisher logo used by the intro. Please leave as is. |

## 5. Testing notes

- Best score, best distance, gem total and the sound setting are saved on the device.
  To reset them while testing: in Godot choose **Project, Open User Data Folder** and delete `symphor_save.cfg`.
- The game pauses automatically when the window loses focus.

## 6. Before publishing

- **Image rights:** use only artwork you have the right to use commercially.
  If you generate images with an AI tool, check that tool's terms for commercial use, and avoid
  anything that copies existing characters, logos or brands. Keep a note of which tool made what.
- **Not done yet:** Android export setup, the app icon, the Google Play listing, ads and in-app purchases.
- Pull the latest version before you start, and send or push your changes back when you finish.
