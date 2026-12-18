# dots (Debian 13)

Setup z NixOS (`nix-dots`) przeniesiony na Debiana 13: **xmonad** (X11) z
**picomem** (animacje, cienie, zaokrąglone rogi, blur), **quickshell** (pasek
u góry + launcher), **fish**, **wezterm**, **neovim** (AstroNvim). Bez Nixa,
wallusta, tapet, dashboardu i file managera. Nic nie zależy od jednostek
systemd: sesja startuje z `startx`, a wszystko inne odpala
`xmonad/autostart`. Paleta kolorów (czarny z szaro-czerwonymi akcentami) jest stała.

```
xmonad/xmonad.hs     -> ~/.config/xmonad   (WM, layouty, wszystkie skróty, stan dla paska)
xmonad/autostart     -> ~/.config/xmonad   (picom, quickshell, dunst, audio, Slack)
picom/picom.conf     -> ~/.config/picom    (animacje, cienie, rogi, blur)
dunst/               -> ~/.config/dunst    (powiadomienia + licznik Slacka)
lazygit/config.yml   -> ~/.config/lazygit  (bez niego `spacja gg` w nvimie od razu się zamyka)
tools/qs-tools/      indeks aplikacji launchera w Ruście (`cargo install`, krok 4)
quickshell/          -> ~/.config/quickshell (pasek + launcher)
bin/                 -> ~/.local/bin       (monitors, shot, screenrec, ocr-clip, touchpad-toggle, slack-autostart)
xinitrc              -> ~/.xinitrc         (kopiowany, tylko gdy go nie ma)
fish/      -> ~/.config/fish
wezterm/   -> ~/.config/wezterm
qutebrowser/config.py -> ~/.config/qutebrowser/config.py   (przeglądarka)
nvim/      -> ~/.config/nvim
wal/       -> ~/.cache/wal/colors-wal.vim   (paleta dla motywu nvim)
install.sh    linkuje powyższe, robi kopie zapasowe istniejących configów
```

Wszystko poniżej instaluje się z apt, z oficjalnych release'ów na GitHubie,
przez `cargo` / `go`, bez snapa i flatpaka. Komendy działają tak samo w fishu i
w bashu.

## 0. xmonad, picom, X11 i narzędzia do skrótów

```sh
sudo apt install xserver-xorg-core xserver-xorg-input-libinput xinit \
  x11-xserver-utils x11-xkb-utils x11-utils xinput dbus-bin \
  xmonad libghc-xmonad-contrib-dev picom hsetroot pavucontrol \
  i3lock xclip xdotool maim slop jq ffmpeg grabc \
  tesseract-ocr tesseract-ocr-pol brightnessctl \
  pipewire pipewire-pulse wireplumber pulseaudio-utils \
  papirus-icon-theme python3 dunst libnotify-bin \
  unicode-data fonts-noto-color-emoji playerctl flameshot lazygit btop
```

- `xmonad` + `libghc-xmonad-contrib-dev`: xmonad kompiluje `xmonad.hs`
  GHC-kiem (ciągnie go ta paczka). `install.sh` robi pierwszą kompilację,
  `super+alt+w` kompiluje i restartuje po zmianach (okna zostają).
- `picom` (12+, tyle ma Debian 13): animacje i przezroczystość. Bez niego
  wszystko działa, ale bez animacji, a odstępy między wyspami paska są czarne.
- `hsetroot`: kolor tła pulpitu (z `xsetroot` pod picomem tło jest czarne).
- `x11-utils` (`xprop`): pasek czyta przez niego stan xmonada.
- `unicode-data` + `fonts-noto-color-emoji`: emoji w launcherze (`super+.`).
- `flameshot`: screenshot z adnotacją (`super+ctrl+shift+s`); `super+shift+s` i `Print` robią zwykły.
- `lazygit`: `spacja gg` w nvimie (config w `lazygit/`).

## 0.1 quickshell (budowanie ze źródeł)

Debian nie ma quickshella w repo. Budowa tylko z X11 (bez Wayland/Hyprland,
PAM, polkit, greetd), więc zależności są małe:

```sh
sudo apt install git cmake ninja-build pkg-config g++ \
  qt6-base-dev qt6-base-private-dev qt6-declarative-dev \
  qt6-declarative-private-dev qt6-shadertools-dev spirv-tools \
  libcli11-dev libdrm-dev libxcb1-dev \
  qml6-module-qtquick qml6-module-qtqml-workerscript qml6-module-qtcore \
  qml6-module-qtquick-window qt6-svg-plugins

git clone https://github.com/quickshell-mirror/quickshell ~/src/quickshell
cd ~/src/quickshell
git checkout v0.3.0      # przetestowana wersja (ta sama co w nixpkgs)
cmake -GNinja -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DCMAKE_INSTALL_PREFIX=/usr/local \
  -DUSE_JEMALLOC=OFF -DCRASH_HANDLER=OFF -DWAYLAND=OFF -DHYPRLAND=OFF \
  -DSCREENCOPY=OFF -DI3=OFF -DSERVICE_PIPEWIRE=OFF -DSERVICE_PAM=OFF \
  -DSERVICE_POLKIT=OFF -DSERVICE_GREETD=OFF -DSERVICE_NOTIFICATIONS=OFF \
  -DBLUETOOTH=OFF -DNETWORK=OFF
cmake --build build
sudo cmake --install build
quickshell --version
```

Nowsza wersja: `git fetch --tags; git checkout <tag>` i znowu `cmake --build build`
oraz `sudo cmake --install build`.

`qt6-svg-plugins` jest potrzebny do ikon SVG w launcherze, bez niego ikony
są puste.

## 1. Pakiety z apt

```sh
sudo apt update
sudo apt install fish git curl wget unzip build-essential pkg-config \
  ripgrep fd-find fzf bat eza zoxide fastfetch xclip direnv \
  duf just tealdeer gping tokei rustup golang-go nodejs npm \
  python3-venv clangd fontconfig
```

Do pracy (sekcja „Praca” niżej):

```sh
sudo apt install git-delta qalc xss-lock mold ccache \
  python3-icalendar python3-recurring-ical-events glab
sudo apt install clipnotify sccache    # opcjonalne, patrz niżej
```

- `git-delta`: `git diff` / `log -p` / lazygit z podświetlaniem.
- `qalc`: kalkulator pod `super+c`.
- `xss-lock`: blokada po 10 min bezczynności i przy zamknięciu klapy.
- `mold`, `ccache`, `sccache`: szybsze linkowanie i cache kompilacji
  (`sccache`, jeśli apt go nie ma: `cargo binstall sccache`).
- `python3-icalendar` + `python3-recurring-ical-events`: spotkania z Google
  Calendar na pasku; bez drugiego widać tylko spotkania jednorazowe.
- `glab`: MR-y z GitLaba na pasku.
- `clipnotify`: historia schowka reaguje od razu; bez niego sprawdza
  schowek co sekundę.

Przeglądarka:

```sh
sudo apt install qutebrowser python3-tldextract mpv keyutils xclip
pip install --user --break-system-packages adblock   # nie ma go w apt; potem :adblock-update
```

Bitwarden w qutebrowserze (`,b`): skrypt `qute-bitwarden`, który przychodzi
z qutebrowserem, i Bitwarden CLI (`bw`, nie ma go w apt):

```sh
npm install -g @bitwarden/cli      # albo binarka z bitwarden.com/download (CLI, Linux)
bw config server https://vault.bitwarden.eu   # tylko gdy konto jest w EU / self-hosted
bw login                           # raz; dalej wystarczy hasło główne w okienku
```

Na stronie z logowaniem: `,b` wyszukuje wpisy dla tej domeny, okienko
quickshella daje wybór (przy jednym od razu wpisuje), wpisuje login i hasło. `,u` sam login,
`,P` samo hasło, `,t` kod 2FA (TOTP). Hasło główne pada raz na godzinę
(sejf jest wtedy odblokowany w keyringu jądra, `keyctl`). Okienka
rysuje quickshell (`bin/qs-dmenu`, `quickshell/Dmenu.qml`): zamiennik
dmenu / rofi dla skryptów, `printf 'a\nb\n' | qs-dmenu -p Wybierz`.

Bitwarden poza przeglądarką (`bin/bw-copy`): `super+shift+b` pokazuje
wszystkie wpisy (`nazwa | login`, pisz, żeby filtrować) i kopiuje hasło
wybranego do schowka. Hasło nie trafia do historii schowka (`super+v`) i
znika po 45 s, chyba że w międzyczasie skopiujesz coś innego.
`super+ctrl+b` kopiuje login, `super+alt+b` kod 2FA. Sejf jest ten sam co
dla `,b`: hasło główne raz na godzinę.

Logowanie HTTP (Apache Basic auth, okienko "Authentication required", np.
intranet.example.com): dodaj w Bitwardenie wpis z loginem, hasłem i adresem
strony (`https://intranet.example.com`), a w okienku logowania wciśnij
`Ctrl+Shift+B`. `bin/qute-bitwarden-auth` bierze wpis dla tej domeny i
od razu loguje (przy kilku wpisach daje wybór).

**qutebrowser** (`super+q`): sterowany klawiszami jak vim, w palecie motywu (czarny z czerwonym)
i z Iosevką jak reszta, karty pionowo po lewej, pasek stanu tylko przy
pisaniu, ciemne strony, blokowanie reklam (`adblock` z pip). Config w
`qutebrowser/config.py`, opis skrótów na jego początku. Najważniejsze:
`o`/`O` otwórz (w tej / nowej karcie), `f` kliknij link literami, `H`/`L`
wstecz / dalej, `J`/`K` następna / poprzednia karta, `d` zamknij kartę, `u`
przywróć, `/` szukaj, `gi` pierwsze pole do wpisywania, `gI` wybór pola literami (jak `f`), `:` komendy, `xx` pokaż / schowaj karty, `,m` film ze
strony w mpv, `,d` ciemny tryb strony on/off, `,f` Iosevka na stronach on/off (`qutebrowser/fonts.css`, ikony zostają), `,b` Bitwarden. Wyszukiwarki: `o g zapytanie`
(Google), `gh`, `yt`, `w` (Wikipedia), `rs` (docs.rs), `deb`, `nix`, samo
`o zapytanie` to DuckDuckGo. Hasła trzyma przeglądarka zewnętrzna albo
menedżer haseł: qutebrowser nie ma własnego sejfu. `install.sh` ustawia go
jako domyślną przeglądarkę (linki z terminala, Slacka itd.).

- Debian nazywa część programów inaczej: `bat` to `batcat`, `fd` to `fdfind`.
  Config fisha sam to obsługuje (`bat`, `cat` i `fd` działają normalnie).
- Jeśli apt nie znajdzie któregoś pakietu, pomiń go i doinstaluj przez
  `cargo` (krok 4). Fish ustawia alias tylko wtedy, gdy program istnieje,
  więc brakujące narzędzie nie powoduje błędów.

## 2. Czcionka: Iosevka Nerd Font

```sh
mkdir -p ~/.local/share/fonts/iosevka
cd /tmp
curl -LO https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Iosevka.zip
unzip -o Iosevka.zip -d ~/.local/share/fonts/iosevka
fc-cache -f
```

## 3. WezTerm

Debian nie ma wezterma w repo. Oficjalne repo apt projektu:

```sh
curl -fsSL https://apt.fury.io/wez/gpg.key | sudo gpg --yes --dearmor -o /usr/share/keyrings/wezterm-fury.gpg
echo 'deb [signed-by=/usr/share/keyrings/wezterm-fury.gpg] https://apt.fury.io/wez/ * *' | sudo tee /etc/apt/sources.list.d/wezterm.list
sudo chmod 644 /usr/share/keyrings/wezterm-fury.gpg
sudo apt update && sudo apt install wezterm
```

Alternatywa: `.deb` dla Debiana 12 z
[releases](https://github.com/wezterm/wezterm/releases) albo
[wezterm.org/install/linux](https://wezterm.org/install/linux.html).

## 4. Rust i narzędzia z cargo

```sh
rustup default stable
rustup component add rust-analyzer clippy   # LSP dla Rusta w nvim, `clippy` (alias fisha)

# cargo-binstall pobiera gotowe binarki zamiast kompilować (dużo szybciej)
cargo install cargo-binstall
cargo binstall -y atuin du-dust procs ouch zellij broot xh tree-sitter-cli yazi-fm yazi-cli
# dev: ciągły cargo check, szybsze testy, czyszczenie target/, benchmarki,
# fuzzy finder z podglądem, ruch sieciowy per proces
cargo binstall -y bacon cargo-nextest kondo hyperfine television bandwhich
sudo setcap cap_sys_ptrace,cap_dac_read_search,cap_net_raw,cap_net_admin+ep "$(command -v bandwhich)"

# indeks aplikacji dla launchera w Ruście (z tego repo; bez niego launcher
# używa wersji w Pythonie)
cargo install --path ~/dots/tools/qs-tools --bin qs-apps
```

`tree-sitter-cli` jest potrzebny nvimowi do kompilowania parserów składni.

## 5. Narzędzia z Go

```sh
go install github.com/charmbracelet/glow/v2@latest       # podgląd markdown (cat plik.md)
go install github.com/mr-karan/doggo/cmd/doggo@latest    # dig
```

## 6. Neovim (nowszy niż w Debianie)

AstroNvim v6 potrzebuje Neovima 0.11+, a Debian 13 ma 0.10. Oficjalny
release do `/opt/nvim` (fish ma `/opt/nvim/bin` w PATH):

```sh
cd /tmp
curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz
sudo rm -rf /opt/nvim && sudo mkdir -p /opt/nvim
sudo tar -C /opt/nvim --strip-components=1 -xzf nvim-linux-x86_64.tar.gz
```

Aktualizacja: te same komendy jeszcze raz.

## 7. Configi

```sh
git clone https://github.com/dhmztr/dots-debian ~/dots
~/dots/install.sh
chsh -s "$(command -v fish)"     # fish jako domyślna powłoka (po relogowaniu)
```

Start sesji: zaloguj się na tty i wpisz `startx`. `~/.xinitrc` uruchamia
xmonada (w `dbus-run-session`, gdy nie ma sesyjnego D-Bus, np. bez systemd).
Jeśli `~/.xinitrc` został z bspwm, zamień w nim `bspwm` na `xmonad`
(`install.sh` o tym przypomina). Wystarczy też samo `exec xmonad`: xmonad
sam dopisuje `~/.local/bin` do `PATH` i, gdy nie ma sesyjnego D-Bus,
uruchamia się ponownie w `dbus-run-session` (bez tego nie działały skróty
do zrzutów, nagrywania i flameshota).
Autostart bez display managera, na końcu `~/.config/fish/config.fish`:

```fish
if status is-login; and test -z "$DISPLAY"; and test (tty) = /dev/tty1
    exec startx
end
```

`install.sh` tworzy symlinki, więc `git pull` w `~/dots` od razu aktualizuje
configi. Istniejące katalogi przenosi do `*.bak-<data>`.

Pierwsze uruchomienie `nvim` pobiera pluginy (lazy.nvim), a Mason doinstalowuje
serwery LSP i formattery. Postęp widać w `:Lazy` i `:Mason`. Może to potrwać
kilka minut.

### Prawdziwy niri zamiast sesji X (`bin/startsession-niri`)

Na maszynie bez systemd, gdzie logowanie uruchamia `bash -c startsession`
(skrypt `/usr/bin/startsession` startuje `startxfce4`, czyli X z
`/etc/xdg/xfce4/xinitrc`), da się zamiast X uruchomić prawdziwy niri: każdy
monitor osobno, bez okna X11. `startsession-niri` położony jako
`/usr/local/bin/startsession` przykrywa `/usr/bin/startsession` (PATH
sprawdza `/usr/local/bin` wcześniej), bez zmieniania oryginału. Najpierw
sprawdź, czy launcher ma `/usr/local/bin` przed `/usr/bin`:

```fish
tr '\0' '\n' </proc/(pgrep -f 'bash -c startsession')/environ | grep ^PATH=
```

Konsola sesji (`fbterm`) trzyma GPU (DRM master) na swoim VT i oddaje je
tylko przy przełączeniu VT, dlatego niri, tak jak Xorg, startuje na własnym
VT: `bin/niri-vt` (root, przez sudo bez hasła tylko dla tego skryptu)
przełącza na wolny VT, uruchamia `seatd` (daje niri GPU i klawiaturę) i niri
jako Ty. Instalacja (raz):

```fish
sudo apt install seatd kbd
sudo install -m755 ~/dots-debian/bin/niri-vt /usr/local/sbin/niri-vt
echo "$USER ALL=(root) NOPASSWD: /usr/local/sbin/niri-vt, /usr/local/sbin/niri-vt *" | sudo tee /etc/sudoers.d/niri-vt
sudo chmod 440 /etc/sudoers.d/niri-vt; sudo visudo -c
sudo ln -sf ~/dots-debian/bin/startsession-niri /usr/local/bin/startsession
```

`niri-vt` to kopia należąca do roota (nie dowiązanie do `$HOME`), więc po
zmianach w repo trzeba ją zainstalować ponownie.

Bez pliku `~/.config/startsession-niri` nic się nie zmienia: od razu startuje
zwykła sesja X. Najpierw próba, po której niri sam się zamyka po 60 s i
sesja się kończy. Próba jest jednorazowa: plik znika przed startem niri, więc gdy
coś zawiśnie, restart daje zwykłą sesję X:

```sh
echo 60 > ~/.config/startsession-niri
```

Wyloguj się i zaloguj. Gdy działa, na stałe:

```sh
echo > ~/.config/startsession-niri
```

Powrót do X na stałe: `rm ~/.config/startsession-niri`. Wyjście z niri
(`Super+Shift+E`, koniec próby) kończy sesję, bez X po nim. X startuje tylko,
gdy niri w ogóle nie wystartował (błąd w ciągu 15 s, odmowa `sudo -n`), żeby
zepsuty niri nie odciął pulpitu. Logi autostartu niri:
`~/.cache/niri-autostart.log` (środowisko, `wayland-info`) i
`~/.cache/niri-quickshell.log`. W tym trybie nie działają dodatki ze `startsession` (blokada
`xss-lock`, wygaszacz `xset`). Log `seatd`: `/run/niri-vt-seatd.log`. Każde uruchomienie
zapisuje `~/.cache/startsession-niri.log`: sesję logind, uprawnienia do
`/dev/dri` i komunikaty niri. Czy niri jest prawdziwy: `niri msg outputs`
pokazuje nazwy monitorów (`DP-1`, `HDMI-A-1`), a nie `winit`.

### Konfig niri (`niri/`)

Port konfiguracji niri i paska z nix-dots. `install.sh` linkuje `niri/` jako
`~/.config/niri` (stary katalog trafia do `*.bak-<data>`):

- `niri/config.kdl`: jak w nix-dots, poza: dwa Delle P2723D obok siebie
  (`HDMI-A-1` po lewej, `HDMI-A-2` po prawej; gdy odwrotnie, zamień
  `position x=`), bez przypięcia renderowania do GPU laptopa, floorp zamiast
  librewolfa (`Mod+Q` i reguły okien), `Mod+Alt+W` restartuje pasek.
- `niri/autostart`: uruchamiany raz przez niri zamiast usług systemd z NixOS:
  pipewire (bez systemd), `awww-daemon`/`swww-daemon` jeśli są, quickshell,
  Slack w trayu (`slack-autostart`).
- `niri/quickshell/`: pasek, launcher (`Mod+R`, `Mod+Shift+Enter`) i
  powiadomienia, jako osobny config (`quickshell -p ~/.config/niri/quickshell`),
  więc nie miesza się z paskiem xmonada. Względem nix-dots: na pasku jest Slack
  (licznik powiadomień od Slacka od ostatniego fokusu, klik otwiera Slacka);
  nie ma dashboardu z górnej krawędzi, panelu głośności z prawej, ekranu
  blokady, menedżera plików, overview, OSD ani okna polkit; terminal to
  wezterm, zasilanie przez `loginctl`.
- `screenrec` i `ocr-clip` pod Waylandem używają `wf-recorder`/`grim`/`slurp`/
  `wl-copy` (pod X jak dotąd).

Opcjonalnie: `cargo install --path ~/dots-debian/tools/qs-tools` (szybszy
indeks launchera i CPU na pasku; bez tego launcher używa
`scripts/qs-apps.py`), `sudo apt install wl-clipboard grim slurp wf-recorder jq`
(nagrywanie, OCR). `niri-vt` po zmianie trzeba zainstalować ponownie
(`sudo install -m755 ~/dots-debian/bin/niri-vt /usr/local/sbin/niri-vt`), żeby
niri widział `~/.local/bin`. Kolory paska: `~/.cache/wallust/colors.json`
(wallust), bez niego domyślna paleta.

### niri z xinitrc (`bin/niri-x11`)

niri to kompozytor Waylanda. Uruchomiony z `xinitrc` (pod X, np. z
`/etc/xdg/xfce4/xinitrc`) otwiera się jako zwykłe okno X11: bez menedżera
okien zajmuje 1/4 ekranu i nie dostaje klawiatury. `niri-x11` czeka na to
okno, rozciąga je na cały ekran i daje mu fokus (potrzebny `xdotool`). W
`xinitrc` zamiast `exec niri`:

```sh
exec "$HOME/.local/bin/niri-x11"
```

W oknie niri klawiszem `Mod` jest **Alt**, nie Super (`Alt+T` terminal,
`Alt+Shift+E` i Enter wyjście; sesja X kończy się razem z niri). Super w
oknie: w `~/.config/niri/config.kdl` `input { mod-key-nested "Super"; }`
(niri 25.05+). Taki niri działa wolniej i nie przełącza tty.

Gdy klawiatura nie działa, a nie ma jak wyjść: próbne uruchomienie, po
którym niri sam się zamyka (tu po 60 s), więc nie trzeba restartu:

```sh
NIRI_X11_TIMEOUT=60 exec "$HOME/.local/bin/niri-x11"
```

Każde uruchomienie zapisuje `~/.cache/niri-x11.log`: urządzenia wejścia
(`xinput`), układ klawiatury, które okno ma fokus i komunikaty niri. Pełny niri tylko z gołego tty:
`niri-session` (z systemd) albo `niri --session`.

## Skróty (super = klawisz Windows)

Pełna lista: `super+s` otwiera okno ze wszystkimi skrótami pogrupowanymi
w sekcje, z wyszukiwarką (wpisz np. `zrzut`; Esc zamyka). Źródło:
`quickshell/Help.qml`, przy zmianie skrótów w `xmonad.hs` (`myKeys`)
popraw też tam.

| skrót | akcja |
| --- | --- |
| `super+Return` / `super+q` | wezterm / qutebrowser (albo firefox-esr) |
| `super+r` | launcher (aplikacje, otwarte okna, kalkulator `2*21`, emoji po `:`, pliki w `~`) |
| `super+n` | nowe okno wezterma w tym samym katalogu (skrót wezterma) |
| `super+shift+n` | Slack jako wysuwane okno (uruchamia go, gdy nie działa) |
| `super+o` / `super+c` | dzisiejsze notatki (nvim) / kalkulator (qalc), wysuwane |
| `super+v` | historia schowka |
| `super+d` | tryb skupienia: wstrzymaj / wznów powiadomienia |
| `super+shift+p` / `super+ctrl+p` | przejdź do projektu / wyślij okno do projektu |
| ``super+` `` lub `super+'` / `super+b` | scratchpad: terminal / btop (wysuwa się nad wszystko, ten sam skrót chowa) |
| `super+h/l`, `super+←/→/↑/↓` | fokus okna w tym kierunku |
| `super+k/j` | fokus na okno wyżej / niżej (tylko w pionie) |
| `super+shift+k/j`, `super+Tab` | poprzedni / następny / ostatni workspace |
| `super+1..9` / `super+shift+1..9` | workspace (ten sam numer drugi raz wraca) / przenieś okno |
| `super+shift+h/l/←/→/↑/↓` | zamień okno z sąsiadem |
| `super+shift+Return` | okno na miejsce mastera |
| `super+ctrl+…` / `super+shift+ctrl+…` | fokus monitora / okno na monitor |
| `super+scroll` / scroll na pasku | przełączanie workspace'ów |
| `super+u` | skocz do okna, które woła o uwagę |
| `super+shift+c` | zamknij okno |
| `super+t` / `super+f` | floating / fullscreen (chowa pasek) |
| `super+m` / `super+space` | następny layout: tall → wide → cols → full (nazwa wyskakuje na środku ekranu) |
| `super+shift+space` | layout z powrotem na tall |
| `super+g` | odstępy między oknami on/off |
| `super+[` `]` / `super+shift+[` `]` | szerokość mastera / wysokość okna w stosie |
| `super+=` / `super+-` | więcej / mniej okien w kolumnie mastera |
| `super+shift+s` / `Print` | screenshot obszaru (plik + schowek) |
| `super+ctrl+shift+s` | screenshot obszaru z adnotacją (flameshot) |
| `super+ctrl+s` | screenshot okna (plik + schowek) |
| `super+shift+r` / `super+ctrl+r` / `super+alt+r` | nagrywanie obszaru / monitora pod kursorem / obszaru z dźwiękiem; ten sam skrót drugi raz kończy (plik w `~/Videos/Recordings` + schowek). Na pasku czerwona kropka z czasem, klik kończy. Kodowanie na GPU AMD (VAAPI), bez niego x264. To samo z launchera: wpisz `nagr` / `rec` → Nagraj wycinek / cały ekran / wycinek z dźwiękiem / Zatrzymaj |
| `super+shift+t` | OCR obszaru do schowka |
| `super+p` | pipeta koloru (`grabc`) |
| `super+.` | emoji w launcherze (albo `:` i nazwa w launcherze) |
| `super+alt+t` | touchpad on/off |
| `super+alt+l` | blokada (`i3lock`) |
| `super+alt+w` | monitory, rekompilacja i restart xmonada, przeładowanie paska |
| `super+shift+e` | wyjście z xmonada |
| klawisze multimedialne | głośność, mikrofon, play/next/prev (`playerctl`), jasność |

Mysz: `super` + lewy przycisk przesuwa okno (robi je pływającym), `super` +
prawy zmienia rozmiar.
Fokus idzie za kursorem, a gdy fokus zmieni się bez myszy (nowe okno,
zmiana layoutu, `super+j/k`), kursor przeskakuje na środek okna z fokusem.
Dzięki temu `super+f`, `super+shift+c` itd. zawsze trafiają w okno pod
kursorem.

## Pasek

Na górze każdego ekranu, „wyspy” z zaokrąglonymi rogami:

- **lewo**: logo Debiana (klik: launcher), workspace'y z ikonami okien,
  które na nich są (aktywny na tym ekranie podświetlony i szerszy,
  widoczny na innym monitorze z obwódką, wołający o uwagę na czerwono;
  klik przełącza). Layoutu nie ma na stałe: po zmianie skrótem jego nazwa
  i ikona wyskakują na sekundę na środku ekranu.
- **środek**: aktywne okno, ikona + tytuł (na ekranie z fokusem).
- **prawo**: nagrywanie, najbliższe spotkanie, GitLab (MR-y i pipeline'y),
  tryb skupienia (dzwonek), Slack, głośność (scroll zmienia, klik wycisza,
  prawy klik: pavucontrol), bateria (tylko na laptopie), tray, zegar
  (klik: data).

Stan bierze z xmonada: `xmonad.hs` (`barLog`) zapisuje JSON we
właściwości `_XMONAD_LOG` okna root, `quickshell/Xmonad.qml` czyta ją przez
`xprop -spy`. Podgląd: `xprop -root _XMONAD_LOG`.

## Monitory

`bin/monitors` (odpalany z `xmonad/autostart` i przez `super+alt+w`)
ustawia zewnętrzne ekrany po lewej, panel laptopa (eDP) po prawej, każdy w
natywnej rozdzielczości z najwyższym odświeżaniem (eDP 2560x1600@240).

Workspace'y 1-9 są wspólne dla wszystkich monitorów (tak działa xmonad):
każdy monitor pokazuje jeden z nich, `super+N` wyciąga workspace N na
monitor z fokusem (jeśli był na drugim, monitory się nim zamieniają).

- Inna kolejność: zapisz nazwy od lewej do prawej w
  `~/.config/xmonad/monitor-order` (stary `~/.config/bspwm/monitor-order`
  też działa) i wciśnij `super+alt+w`:
  ```fish
  xrandr --query | grep ' connected'        # nazwy wyjść
  echo "eDP HDMI-A-0" > ~/.config/xmonad/monitor-order
  ```
  Sterownik amdgpu nazywa je `eDP`/`HDMI-A-0`, modesetting `eDP-1`/`HDMI-1`.
  Plik jest w `.gitignore`, bo zależy od komputera.
- Po podłączeniu monitora w trakcie sesji: `super+alt+w`. Okna zostają na
  swoich workspace'ach.
- Skalowanie: X11 nie ma skali per monitor jak Wayland. Dla jednej wspólnej
  skali dopisz `Xft.dpi: 120` (lub 144) do `~/.Xresources`.
- Laptop hybrydowy na sterowniku nvidia: jeśli `xrandr --query` nie widzi
  zewnętrznego ekranu (podpięty do NVIDII), skrypt sam próbuje
  `xrandr --setprovideroutputsource NVIDIA-G0 modesetting` (reverse PRIME).

## Slack, tray i powiadomienia

Slack ma na pasku **własny przycisk**, niezależny od traya: widać go zawsze,
gdy Slack jest zainstalowany (wyszarzony, gdy nie działa). Czerwony licznik
to liczba powiadomień ze Slacka od ostatniego przełączenia się na niego.
Klik albo `super+shift+n` otwiera Slacka (uruchamia go, gdy nie działa) i zeruje
licznik. Licznik zeruje się też sam, gdy okno Slacka dostaje fokus.

- Licznik liczy `dunst`: reguła `[slack]` w `dunstrc` odpala
  `dunst/slack-count` przy każdym powiadomieniu Slacka. W Slacku muszą być
  włączone powiadomienia na pulpicie.
- Slack startuje sam z sesją, schowany do traya (`bin/slack-autostart`, z
  `xmonad/autostart`). Czeka, aż tray paska będzie gotowy, bo Slack
  (Electron) szuka traya tylko przy starcie. Wcześniej to był powód, dla
  którego ikona się nie pokazywała. Nie chcesz autostartu: usuń ostatnią
  linię z `xmonad/autostart`.
- Tray (StatusNotifierItem, ten sam protokół co w KDE) jest po prawej.
  Aplikacje, które mają tylko stary tray XEmbed, się tam nie pokażą.
- `super+alt+w` przeładowuje quickshell bez zabijania procesu, więc ikony w
  trayu zostają.
- Nowe wiadomości wyskakują jako powiadomienia `dunst` w prawym górnym rogu,
  pod paskiem. Test: `notify-send test "działa"`, licznika Slacka:
  `notify-send -a Slack Ktoś "cześć"`.

Kwadraciki zamiast ikon (np. baterii) znaczą brak czcionki Iosevka Nerd
Font (krok 2).

## Praca

### GitLab na pasku

Ikona GitLaba pokazuje twoje otwarte MR-y: kropka to najgorszy pipeline
(czerwona: failed, żółta pulsująca: w toku, turkusowa: wszystko zielone),
liczba to MR-y, oko z liczbą to MR-y czekające na twoje review. Klik
rozwija listę (klik w MR otwiera go w przeglądarce), prawy klik odświeża
(samo odświeża się co 3 minuty).

```sh
glab auth login --hostname gitlab.firma.pl      # token z uprawnieniem read_api
mkdir -p ~/.config/dots && echo gitlab.firma.pl > ~/.config/dots/gitlab-host
gitlab-status                                   # test: JSON z MR-ami
```

### Spotkania z Google Calendar

Na pasku: najbliższe spotkanie z odliczaniem („za 12 min · Standup”), żółte
na 15 minut przed, czerwone na 5, fioletowe „teraz” w trakcie. Klik dołącza
(link do Meet, Zooma albo Teams z wydarzenia), prawy klik pokazuje spotkania
z najbliższych 24 godzin. Dwie minuty przed startem przychodzi powiadomienie.

Źródło to prywatny adres iCal kalendarza, bez OAuth i bez projektu w Google
Cloud: Google Calendar → Ustawienia → twój kalendarz → Integracja
kalendarza → „Tajny adres w formacie iCal”.

```sh
mkdir -p ~/.config/dots
echo 'https://calendar.google.com/calendar/ical/.../basic.ics' > ~/.config/dots/calendar-ics
next-meeting                                    # test: JSON ze spotkaniami
```

Kilka kalendarzy: po jednym adresie w linii. Jeśli w firmowym Google
Workspace tego pola nie ma, administrator wyłączył tajne adresy i ta wyspa
paska nie zadziała.

### Projekty (workspace + katalog)

`super+shift+p` otwiera prompt z projektami: wybranie przenosi na workspace
projektu (tworzy go, gdy go nie ma) i przy pustym uruchamia jego programy;
każdy terminal otwarty na tym workspace startuje w katalogu projektu.
Wpisanie nowej nazwy tworzy projekt od ręki (zapyta o katalog).
`super+ctrl+p` wysyła okno do projektu. Lista w
`~/.config/xmonad/projects` (przykład: `xmonad/projects.example`):

```
work  | ~/dev/src      | wezterm; qutebrowser https://gitlab.firma.pl/dashboard/merge_requests
2     | ~/dev/src      |
```

### Skupienie, schowek, notatki

- `super+d`: tryb skupienia, powiadomienia (też Slack) czekają w kolejce; na
  pasku przekreślony dzwonek z liczbą czekających, ponowne `super+d` je
  pokazuje.
- `super+v`: historia schowka (tekst, ostatnie 200, bez haseł z
  menedżerów haseł), Enter kopiuje, Shift+Del usuwa wpis.
- `super+o`: dzisiejsza notatka `~/notes/RRRR-MM-DD.md` w wysuwanym nvim;
  `super+c`: kalkulator; `super+shift+n`: Slack jako wysuwane okno.
- Program graficzny uruchomiony z terminala (podgląd obrazka, PDF) zajmuje
  miejsce terminala, dopóki działa (window swallowing).
- Blokada ekranu po 10 minutach bezczynności i przy zamknięciu klapy
  (`xss-lock`).

### Terminal i git

- Polecenie, które trwało ponad 30 s, kończy się powiadomieniem (✓ albo ✗
  z kodem), jeśli okno terminala nie ma wtedy fokusu. Próg:
  `set -U notify_after_ms 60000`.
- `wt 1234 fix login`: worktree `../<repo>-1234` z gałęzią
  `1234-fix-login` i od razu `cd`; `wt 1234` wraca do niego (albo
  bierze istniejącą gałąź `1234-*`), `wt` listuje, `wt rm 1234` usuwa.
  Kilka zadań naraz bez przełączania gałęzi i przebudowy.
- `ticket-hook`: commity w tym repo dostają prefiks z numeru na początku
  gałęzi (`1234: ...`). `wt` instaluje go sam. Istniejącego hooka nie
  rusza.
- Skróty gita i cargo (`gs`, `gd`, `cb`, `cca`, ...) to abbr: po spacji
  rozwijają się w pełne polecenie, które widać i można poprawić.
- `cca`: clippy, testy i build, wszystko z `--all-features`, stop na
  pierwszym błędzie.
- `git diff` / `log -p` / lazygit przez `delta` (`install.sh` dopisuje
  `git/delta.gitconfig` do `~/.gitconfig`; bez delty wszystko działa po
  staremu).
- W weztermie `ctrl+klik` na `src/main.rs:42:7` z błędu kompilatora albo
  testu otwiera plik w nvim w nowej karcie, w tej linii.
  `ctrl+shift+space`: quick select (hashe, ścieżki, URL-e na literę).

### Build i nvim

- Rust linkuje przez `mold` (`bin/cc-mold`, ustawiane w fishu, gdy mold
  jest), rustc idzie przez `sccache`, C/C++ z CMake przez `ccache`. Dla gn
  dopisz `cc_wrapper = "ccache"` do `args.gn`.
- rust-analyzer buduje do `target/rust-analyzer`, więc nie blokuje
  `cargo build` w terminalu.
- clangd z indeksem w tle i clang-tidy; potrzebuje `compile_commands.json`
  w katalogu projektu (`cmake -DCMAKE_EXPORT_COMPILE_COMMANDS=ON`,
  `gn gen --export-compile-commands`, `bear -- make`).
- `<Leader>T`: testy (neotest; test pod kursorem, cały plik, wyniki przy
  liniach), `<Leader>M`: taski (overseer: build/test z wynikiem i quickfixem),
  `<Leader>d`: debugger (nvim-dap + codelldb dla Rusta i C/C++).
- Z nix-dots: karty buforów u góry (bufferline), Haskell (HLS z ghcup albo
  `sudo apt install haskell-language-server`, formatowanie fourmolu z
  Masona), QML przez `qmlls` (`sudo apt install qt6-declarative-dev-tools`),
  `<Leader>uP`: profil startu (`:Lazy profile`).

## Kolory i tapeta

Motyw: czarne tło (`#0a0a0a`), szare i czerwone akcenty (`#c42a30`,
`#e0161e`), tapeta `wallpapers/no-one-is-safe.png`. Paleta jest w kilku
miejscach, które trzeba trzymać zgodne:

- `theme/colors.json`: źródło dla paska niri (install.sh kopiuje do
  `~/.cache/wallust/colors.json`, te same wartości są domyślne w
  `niri/quickshell/Theme/Colors.qml`)
- `wezterm/wezterm.lua`: `colors`
- `wal/colors-wal.vim`: motyw nvim (neopywal), install.sh kopiuje do `~/.cache/wal/`
- `quickshell/Colors.qml`, `xmonad/xmonad.hs`, `dunst/dunstrc`,
  `qutebrowser/config.py`, ramki okien w `niri/config.kdl`

Po zmianie uruchom ponownie `./install.sh`. Działający nvim przeładuje motyw
sam, WezTerm przeładowuje config sam po zapisie.

Tapeta: install.sh linkuje `wallpapers/` do `~/.local/share/wallpapers`.
Pod niri tapetę ustawia `awww`/`swww` albo `swaybg`
(`sudo apt install swaybg`). Pod xmonad statyczny PNG przez `hsetroot`.
Tapeta jest tylko na głównym monitorze (`HDMI-A-1`), drugi ma czarne tło.
Inny plik: zmienna `WALLPAPER`, inny monitor: `WALLPAPER_OUTPUT` (`"*"` =
wszystkie). Obie ustawia się w bloku `environment` w `niri/config.kdl`, z
pełną ścieżką (niri nie rozwija `~`).

## Różnice względem `main` (NixOS)

- fish: bez aliasów Nixa, `grubup` to `update-grub`, nowy alias `up`
  (`apt update` + `full-upgrade`). Wszystkie aliasy do dodatkowych narzędzi
  są warunkowe.
- nvim: LSP i formattery instaluje Mason (na NixOS były z Nixa), parsery
  treesitter kompilują się lokalnie. Bez packa Nix. Formatuje tylko conform
  (wcześniej każdy zapis formatował dwa razy). Pluginy jak na NixOS: packi
  json/yaml/toml/markdown/fish, obsidian.nvim (sam znajduje vaulty
  Obsidiana), render-markdown, flash (`s`), yazi (`<Leader>-`), oil
  (`<Leader>O`), diffview, trouble (`<Leader>x`), todo-comments, grug-far.
- ghostty -> wezterm, stała paleta zamiast generowanej przez wallust.
- niri -> xmonad (X11) + picom: animacje otwierania/zamykania okien i
  zmiany workspace'ów (zoom), płynne przesuwanie okien przy zmianie
  layoutu, cienie, zaokrąglone rogi, blur pod przezroczystym weztermem.
  Ustawienia w `picom/picom.conf`; po zmianie `pkill picom; picom -b`.
- quickshell: pasek i launcher. Bez dashboardu (więc też
  bez kalendarza Google, kafelków i OSD), file managera, powiadomień i lock
  screena (blokuje `i3lock`). Bez „kofeiny”: na X11 nie ma tu demona
  usypiania, więc nie ma czego blokować.
- schowek: `xclip` zamiast `wl-clipboard` (fish `copy`/`paste`/`clipsave`
  wybierają narzędzie same, zależnie od sesji).

## Bez systemd

Nic tu nie jest jednostką systemd. Gdy init to systemd, pipewire startuje
przez socket activation jak zwykle. Na sysvinit/runit `xmonad/autostart` sam odpala
`pipewire`, `wireplumber` i `pipewire-pulse`, a `~/.xinitrc` tworzy sesyjny
D-Bus (`dbus-run-session`, potrzebny dla traya).
