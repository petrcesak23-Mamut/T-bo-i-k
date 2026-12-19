# SKAUTSKÁ MAPA – architektura (etapa 1)

## Rozhodnutí
- **Desktop:** Tauri 2 (Rust + WebView2), React + TypeScript. Výstup: NSIS instalátor `.exe` pro Windows 10/11 (ikona na ploše, Start menu, odinstalace, připnutí na lištu).
- **Mobil:** PWA ze stejného React kódu (doplněk, ne náhrada).
- **Centrální server:** PostgreSQL + PostGIS, API (Node/Fastify nebo Rust/Axum), úložiště fotek (S3 kompatibilní).
- **Klient:** lokální SQLite (Tauri) / IndexedDB (PWA), outbox fronta změn.
- **Mapa:** MapLibre GL / Leaflet + OpenStreetMap. Offline dlaždice jen pro oblasti, které si uživatel stáhne.
- **Trasy a vzdálenosti:** skutečná trasa přes routovací službu (OSRM/Valhalla, vlastní instance – veřejné OSRM nesmí být používáno hromadně). Předpočítat při schválení zařízení a uložit; při nedostupnosti = NEZJIŠTĚNO.

## Synchronizace (jádro projektu)
Příklad: vedoucí z Mělníka přidá tábořiště → po schválení ho najde vedoucí z Brna.

1. **Odeslání:** nové zařízení vznikne lokálně se stavem `pending` a jde do outboxu. Po připojení se odešle na server s idempotentním klíčem (UUID operace) – opakované odeslání nic nezdvojí.
2. **Moderace:** server uloží záznam jako `pending`. Veřejný feed ho neobsahuje. Admin (nebo regionální schvalovatel) schválí/zamítne.
3. **Publikace:** při schválení server přidělí záznamu nové `change_seq` (globální rostoucí čítač).
4. **Stažení:** každý klient si pamatuje kurzor `last_seq`. Dotaz `GET /sync/pull?since=<seq>` vrátí všechny schválené změny a smazání (tombstones) s vyšším `change_seq`. Brno tak dostane tábořiště při nejbližší synchronizaci (na pozadí při startu, každých N minut a po obnovení připojení).
5. **Fotky:** synchronizují se zvlášť (metadata hned, soubory na vyžádání / přes Wi-Fi), miniatury vždy.

### Konflikty
- **Data zařízení (sdílená):** žádné přímé editace. Každá úprava je *návrh revize* (`facility_revisions`) → schvalovatel/správce profilu ji potvrdí. Konflikty se řeší při schvalování (diff proti aktuální verzi), ne při syncu.
- **Soukromá data (výpravy, checklisty, poznámky, oblíbené):** patří jednomu uživateli, synchronizují se mezi jeho počítači. Řešení po polích, last-write-wins podle hybridních hodiny (HLC); odškrtnutí checklistu a přidání položek se slučují bez ztráty.
- **Smazání:** vždy tombstone, nikdy fyzicky hned.

### Důvěryhodnost
Každé zařízení: `last_verified_at`, `source`, `verification_status` (ověřeno provozovatelem / uživatelem / neověřeno / čeká na schválení). Ceny mají platnost a datum aktualizace; klient zobrazí „zastaralé“ po konfigurovatelné době. Veřejné kontakty jsou oddělené od interních poznámek správců (jiná tabulka + oprávnění).

### Indikace stavu v UI
U každého zařízení badge „aktuální online (synchronizováno před X)“ vs. „uloženo lokálně“. Globální indikátor: počet čekajících změn v outboxu.

## Zabezpečení
Argon2 hesla, krátké JWT + refresh tokeny (v Tauri uložené v systémovém úložišti přihlašovacích údajů), role kontrolované na serveru (ne v klientovi), rate limiting, denní zálohy PostgreSQL + test obnovy, audit log změn.

## Aktualizace aplikace
`tauri-plugin-updater` s podepsanými balíčky; lokální SQLite má číslované migrace spouštěné při startu, před nimi automatická záloha DB → aktualizace bez ztráty dat.

## Instalátor – důležité
- Windows `.exe` nelze spolehlivě sestavit ve Linuxu. Doporučení: **GitHub Actions** (runner `windows-latest`, `tauri build`, NSIS), artefakt = `SkautskaMapa_x64-setup.exe`.
- Bez code-signing certifikátu zobrazí Windows SmartScreen varování. Pro distribuci mimo vlastní okruh pořiďte certifikát.
- WebView2 instalátor stáhne/doinstaluje automaticky.

## Plán etap
1. Architektura + schéma (tento dokument, `schema.sql`) ✔
2. Návrh UI (zelená/béžová/oranžová)
3. Server + API + mapa + DEMO data
4. Kategorie a dynamické formuláře
5. Detail, filtry
6. Plánovač a ceny
7. PDF výpravový list (2×A4) + checklist s pravidly podle vybavení
8. Účty, role, administrace a moderace
9. Offline + sync (outbox, pull kurzor)
10. Tauri 2 shell, ikona
11. CI build NSIS EXE
12. Testy
