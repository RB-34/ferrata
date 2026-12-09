# Ferrata – Garmin Connect IQ app pro via ferraty

Aktivita pro Garmin hodinky: záznam celého dne na ferratách – ferrata, přesun pěšky, další ferrata – s automatickým rozdělením na úseky.

![Záznam](store/ferrata_zaznam.png) ![Výběr ferraty](store/ferrata_vyber.png) ![Bezpečnost](store/ferrata_bezpecnost.png)

## Co umí
- databáze českých ferrat s obtížností (A–F, volitelně Hüsler K1–K6), nabídne nejbližší podle GPS
- výška, stoupání, vertikální rychlost, tep
- přehled úseků dne a souhrn (čas na ferratách vs. přesuny, nejtěžší obtížnost)
- bezpečnost: odpočet do západu slunce, upozornění na pokles tlaku, 112 a Horská služba
- typ aktivity Horolezectví / Lezení (podržet MENU) – určuje, jak se aktivita zobrazí ve Stravě
- layout se přizpůsobí velikosti a tvaru displeje

## Instalace
Ze [Connect IQ Store](https://apps.garmin.com/apps/be12f6ac-9db6-4922-88cc-54b1354dfb9d) přes Connect IQ appku v mobilu.

## Build
- Connect IQ SDK 9.x + VS Code rozšíření Monkey C
- vlastní developer key (`monkeyC.developerKeyPath` v nastavení VS Code)
- spuštění v simulátoru: Run (`.vscode/launch.json`)
- export pro store: `.vscode/export.sh` → `bin/ferrata.iq`

## Podpora
Pokud ti appka udělá radost: [buymeacoffee.com/rutovak](https://buymeacoffee.com/rutovak)

## Licence
Kód: MIT (viz LICENSE). Data ferrat (`resources/data/ferraty.json`) © OpenStreetMap contributors, licence [ODbL](https://www.openstreetmap.org/copyright).
