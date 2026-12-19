# SKAUTSKÁ MAPA

Mapa tábořišť, kluboven a základen, plánovač výprav, ceny a automatický dvoustránkový výpravový list (PDF) s checklistem.
React + TypeScript + Tauri 2 (Windows EXE) a PWA pro mobily.

## Spuštění ve vývoji
    npm install
    npm run dev            # prohlížeč (http://localhost:5173)
    npm run desktop:dev    # okno Tauri (vyžaduje Rust)

## Instalátor pro Windows (EXE)
Spolehlivě se sestavuje na Windows. Nejjednodušší cesta: nahrajte projekt na GitHub a spusťte
workflow **Actions → Windows instalátor (EXE) → Run workflow**. Výstup: `SkautskaMapa-setup-x64.exe` (artefakt).
Lokálně na Windows: nainstalujte Node 22 + Rust + Visual Studio Build Tools, pak `npm run desktop:build`.
Instalátor (NSIS) vytvoří zástupce na ploše i v nabídce Start a lze ho standardně odinstalovat.
Bez podpisového certifikátu zobrazí Windows varování SmartScreen.

## Co je hotové
Mapa (OSM, 3 podklady, filtry, okolí polohy, nádraží a zastávky z OSM), 12 kategorií s vlastními formuláři,
administrátor může přidat druh zařízení i vlastní parametry, detail s ceníkem, fotkami a hodnocením,
plánovač a kalkulace nákladů, checklist přizpůsobený druhu a vybavení zařízení, připravenost výpravy,
PDF na max. 2 strany A4 s QR kódy, role a schvalování (lokálně), offline režim, záloha/obnova dat,
fronta změn (outbox) připravená na synchronizaci.

## Co zbývá (poslední etapa)
Centrální server (PostgreSQL + API, viz `ARCHITEKTURA.md` a `schema.sql`): přihlášení, schvalování mezi uživateli,
synchronizace (`src/lib/sync.ts` je klient hotový), předpočítané skutečné trasy k nádraží a zastávkám,
podepsané automatické aktualizace (`tauri-plugin-updater` vyžaduje vlastní podpisový klíč).

## Data
Všechna ukázková zařízení jsou vymyšlená a označená DEMO. Smazat je lze v části Správa aplikace.

## Testy
    npx tsx tests-rules.mts
