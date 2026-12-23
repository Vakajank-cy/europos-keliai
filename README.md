# Roads of Europe

**An ETS2-style transport simulator on a real map of Europe.** Drive trucks, buses and a courier car between 81 cities, fly cargo planes, take ferries across the sea and grow your own transport company.

Made with [Godot 4](https://godotengine.org). In Lithuanian, English and Russian.

![Driving in Vilnius](docs/driving.png)

## Download

Get the latest version from **[Releases](../../releases/latest)**:

| Computer | File |
|---|---|
| Windows 10 / 11 | `RoadsOfEurope-Windows.zip` → `RoadsOfEurope.exe` |
| Linux | `RoadsOfEurope-Linux.zip` |
| Mac | `RoadsOfEurope-Mac.zip` |
| Android | `RoadsOfEurope-Android.apk` |
| iPhone / iPad | `RoadsOfEurope-iPhone.ipa` (install with AltStore or Sideloadly) |
| Browser | play at **https://vakajank-cy.github.io/europos-keliai/** (or `RoadsOfEurope-Web.zip`) |

No installation: unzip and run. Windows may say "Windows protected your PC" — choose **More info → Run anyway** (the game is not code-signed). On Mac, right-click the app → **Open** the first time.

The game starts in the language of your computer. Change it any time in the pause menu (**Esc → Language**).

## What's in it

- **A real map of Europe** at 1:35 scale: roads, 81 cities, terrain, seas and lakes, about 700 fuel stations
- **Trucks with real physics** (6 wheels, suspension), cab view, engine sound, lights, wipers, mirrors
- **Jobs between cities** with a route on the map, cargo damage, parking at the dock for +20 %
- **Buses** (passenger trips) and a **courier car** (express parcels with a deadline)
- **Cargo planes** at airports and **ferries** at seaports
- **Your company**: garages, hired drivers who earn money every day, a bank with loans, levels and skills, 12 achievements
- Day and night, seasons, rain, snow and fog, traffic lights, speed cameras, traffic, fatigue, car washes
- Radio with 4 stations, gamepad and wheel support

### New in v9.1

- **Updates by itself** — the game checks for a new version once a day; *Esc → Check for updates* checks right away. On Windows it downloads the new version, swaps it in and restarts.

### New in v9

- **Lithuanian, English and Russian** (switch in the pause menu)
- **Cruise control** — `K` to hold your speed, `PgUp` / `PgDn` to change it, the brake turns it off
- **Photo mode** — `F12` saves a picture without the HUD to *Pictures / Roads of Europe*
- **Logbook** — `G` shows your totals, records and latest trips
- **Job of the day ★** — one well-paid cargo job every day (+60 %)
- Fix: v8 would not start in Godot 4.4

![Logbook](docs/logbook.png)

## Controls

| Key | Action |
|---|---|
| W / S | Throttle / brake (reverse when stopped) |
| A / D | Steer |
| Space | Handbrake |
| E | City / fuel station menu (jobs, fuel, repairs, dealer) |
| K, PgUp / PgDn | Cruise control |
| C | Camera (behind / cab / top) |
| M / N | Map of Europe / minimap zoom |
| L | Lights |
| Z / X / B | Indicators / hazards |
| J | Company, bank, skills |
| G | Logbook |
| U | Radio |
| F12 | Photo |
| R / T | Flip the truck / roadside assistance |
| F3 / F11 | Graphics quality / full screen |
| Esc | Pause |

Planes: `Shift` / `Ctrl` thrust, `S` pull up, `W` nose down, `A` / `D` turn.

If the game is slow, press **F3** for lower graphics.

## Build from source

1. Install [Godot 4.4](https://godotengine.org/download).
2. Open `project.godot`.
3. Press ▶ (F5) to play, or **Project → Export** to make an `.exe`.

The GitHub workflow in `.github/workflows/release.yml` builds Windows, Linux, Mac, Android, iPhone and browser versions. On touch screens the game shows buttons for steering, gas, brake and the menus (`scripts/touch_controls.gd`).

## License

[MIT](LICENSE) © 2026 Vakaris Jonas Jankauskas (Vakajank-cy)
