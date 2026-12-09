# Ferrata – via ferrata activity for Garmin watches

A Connect IQ watch app for via ferratas. It records a whole day – ferrata, hike, another ferrata – and splits it into sections (laps) automatically.

![Recording](store/ferrata_zaznam.png) ![Ferrata picker](store/ferrata_vyber.png) ![Safety](store/ferrata_bezpecnost.png)

## Features
- Czech via ferrata database with grades (A–F, or Hüsler K1–K6), suggests the nearest one via GPS
- Altitude, ascent, vertical speed, heart rate
- Day overview and summary (time on ferratas vs. transfers, hardest grade)
- Safety page: sunset countdown, pressure drop alert, emergency numbers
- Activity type Mountaineering or Rock climbing (hold MENU) – controls how the activity shows up on Strava
- Layout scales to any screen size and shape
- English and Czech UI

## Install
From the [Connect IQ Store](https://apps.garmin.com/apps/be12f6ac-9db6-4922-88cc-54b1354dfb9d) via the Connect IQ mobile app.

## Build
- Connect IQ SDK 9.x and the Monkey C extension for VS Code
- Your own developer key (`monkeyC.developerKeyPath` in VS Code settings)
- Run in the simulator: Run (`.vscode/launch.json`)
- Export for the store: `.vscode/export.sh` → `bin/ferrata.iq`

## Project layout
- `source/` – app code (model, view, menus, grades, ferrata database)
- `resources/strings/` – English strings (default), `resources-ces/strings/` – Czech translation
- `resources/data/ferratas.json` – ferrata database
- `store/` – store listing text and screenshots

## Support
If you like the app: [buymeacoffee.com/rutovak](https://buymeacoffee.com/rutovak)

## License
Code: MIT (see LICENSE). Ferrata data (`resources/data/ferratas.json`) © OpenStreetMap contributors, [ODbL](https://www.openstreetmap.org/copyright).
