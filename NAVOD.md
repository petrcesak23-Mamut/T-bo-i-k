# Návod: nahrání na GitHub a instalace

1. Založte účet na https://github.com (Sign up).
2. Vpravo nahoře „+" → New repository. Název `skautska-mapa`, zvolte **Public**, klikněte Create repository.
3. Na stránce nového repozitáře klikněte na odkaz **uploading an existing file**.
4. Rozbalte ZIP. Otevřete rozbalenou složku, označte VŠECHNO uvnitř (Ctrl+A, včetně složky `.github`) a přetáhněte do okna prohlížeče. Počkejte na dokončení nahrávání a dole klikněte **Commit changes**.
5. Settings → Pages → v části Source vyberte **GitHub Actions**.
6. Záložka **Actions**: běží dva úkoly. „Webová verze" trvá asi 3 minuty, „Windows instalátor (EXE)" asi 10–20 minut. Zelená fajfka = hotovo. Pokud se po uložení Pages neprovedl, otevřete úkol a klikněte Re-run all jobs.
7. Webová verze: adresa `https://VASE-JMENO.github.io/skautska-mapa/`. V Chrome nebo Edge klikněte na ikonu instalace v adresním řádku (nebo menu ⋮ → Instalovat aplikaci) – vznikne samostatné okno s ikonou.
8. Windows instalátor: na hlavní stránce repozitáře vpravo **Releases** → „SKAUTSKÁ MAPA – nejnovější instalátor" → stáhněte `SkautskaMapa-instalator.exe`. Při varování SmartScreen klikněte „Další informace" → „Přesto spustit".

Pozn.: data se ukládají v každém počítači zvlášť, dokud nebude hotový server (Můj účet → Exportovat zálohu).
