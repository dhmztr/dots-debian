# niri na Debianie 13 (ta maszyna): od zera

Prawdziwy niri na dwóch monitorach zamiast sesji X, na tej konkretnej
maszynie: VM `debian13-xfce4` bez systemd, z launcherem logowania, który
uruchamia `bash -c startsession`. Ten sam sposób zadziała na innej maszynie
tylko wtedy, gdy logowanie wygląda tak samo (sprawdzenie w punkcie 0).

Wszystkie komendy są dla fisha.

## Jak to działa i dlaczego tak

Po kolei, co wyszło przy diagnozie:

1. **Nie ma menedżera logowania, który da się skonfigurować.** Zewnętrzny
   launcher (spoza kontenera) uruchamia `bash -c startsession`, a
   `/usr/bin/startsession` startuje `startxfce4`, czyli X z
   `/etc/xdg/xfce4/xinitrc`. W ekranie logowania nie dodasz sesji niri.
2. **`bash -c startsession` szuka skryptu w PATH**, a launcher ma
   `/usr/local/bin` przed `/usr/bin`. Dlatego `/usr/local/bin/startsession`
   (dowiązanie do `bin/startsession-niri`) przykrywa oryginał bez jego
   zmieniania. Bez pliku-flagi od razu oddaje sterowanie oryginałowi.
3. **GPU (DRM master) trzyma konsola `fbterm`** na VT sesji (VT 2) i oddaje je
   tylko przy przełączeniu VT. Xorg działa, bo jako root przełącza się na
   wolny VT. niri uruchomiony przez logind na VT 2 dostawał `Permission
   denied` przy każdej zmianie obrazu (czarny ekran), a X po nim
   `drmSetMaster: Device or resource busy`.
4. Dlatego **`bin/niri-vt` (root) robi to samo co Xorg**: `openvt -s`
   przełącza na wolny VT (fbterm oddaje GPU), uruchamia `seatd` (daje niri
   GPU i klawiaturę; logind uznałby sesję na innym VT za nieaktywną) i niri
   jako Ty. Do roota dochodzi przez `sudo` bez hasła, ale tylko dla tego
   jednego skryptu.
5. **Bez systemd** programy sesji (quickshell, Slack, pipewire) startuje
   `niri/autostart`, a nie usługi systemd jak na NixOS.
6. **quickshell musi mieć Wayland.** Pasek xmonada go nie potrzebował, więc
   wcześniej był budowany bez niego; pasek niri kończył się błędem
   `module "Quickshell.Wayland" is not installed`.
7. **wezterm musi być nightly.** Stabilny `20240203` pod Waylandem startuje,
   ale nie otwiera okna.
8. **Wyjście z niri zawsze uruchamia zwykły X**, więc z niri, w którym nic
   nie działa, wychodzisz `Super+Shift+E` (Enter), a nie w pętli logowania.

## 0. Sprawdzenie, czy ten sposób pasuje

```fish
ps -ef --forest | grep -B2 -A3 startsession
sudo cat /proc/(pgrep -f 'bash -c startsession')/environ | tr '\0' '\n' | grep ^PATH=
```

Musi być `bash -c startsession` → `/usr/bin/startsession` → `xinit`, a w PATH
`/usr/local/bin` przed `/usr/bin`. Inaczej punkt 7 nie zadziała.

## 1. niri

Jeśli `niri --version` już działa (tu: `/usr/local/bin/niri`), pomiń. Inaczej
ze źródeł (Rust z rustup, README, krok 4):

```fish
sudo apt install gcc clang libudev-dev libgbm-dev libxkbcommon-dev libegl1-mesa-dev \
  libwayland-dev libinput-dev libdbus-1-dev libsystemd-dev libseat-dev \
  libpipewire-0.3-dev libpango1.0-dev libdisplay-info-dev
git clone https://github.com/YaLTeR/niri ~/src/niri
cd ~/src/niri
cargo build --release
sudo install -m755 target/release/niri /usr/local/bin/niri
```

## 2. quickshell z Waylandem

Debian ma za stary `wayland-protocols` (brak `ext-background-effect-v1`),
więc nowszy idzie do `/usr/local` (same pliki XML, systemowy pakiet zostaje):

```fish
sudo apt install meson
git clone https://gitlab.freedesktop.org/wayland/wayland-protocols.git ~/src/wayland-protocols
cd ~/src/wayland-protocols
meson setup build --prefix=/usr/local -Dtests=false
sudo meson install -C build
pkg-config --modversion wayland-protocols
```

Potem quickshell (zależności z README, krok 0.1, plus Wayland i PipeWire):

```fish
sudo apt install git cmake ninja-build pkg-config g++ \
  qt6-base-dev qt6-base-private-dev qt6-declarative-dev \
  qt6-declarative-private-dev qt6-shadertools-dev spirv-tools \
  libcli11-dev libdrm-dev libxcb1-dev \
  qml6-module-qtquick qml6-module-qtqml-workerscript qml6-module-qtcore \
  qml6-module-qtquick-window qt6-svg-plugins \
  libwayland-dev wayland-protocols qt6-wayland-dev qt6-wayland-private-dev \
  libpipewire-0.3-dev
git clone https://github.com/quickshell-mirror/quickshell ~/src/quickshell
cd ~/src/quickshell
git checkout v0.3.0
rm -rf build
cmake -GNinja -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX=/usr/local -DUSE_JEMALLOC=OFF -DCRASH_HANDLER=OFF -DHYPRLAND=OFF -DSCREENCOPY=OFF -DI3=OFF -DSERVICE_PAM=OFF -DSERVICE_POLKIT=OFF -DSERVICE_GREETD=OFF
cmake --build build
sudo cmake --install build
```

Ostrzeżenia o `qmlshapesplugin` nic nie znaczą. Ten quickshell działa też pod
X, więc pasek xmonada zostaje.

## 3. wezterm nightly

Repo apt wezterm jak w README (krok 3), ale pakiet nightly:

```fish
sudo apt update
sudo apt install wezterm-nightly
wezterm --version     # data z 2025 albo nowsza, nie 20240203
```

## 4. Pakiety sesji

```fish
sudo apt install seatd kbd papirus-icon-theme
```

Opcjonalnie: nagrywanie ekranu i OCR pod Waylandem, szybszy indeks
launchera:

```fish
sudo apt install wl-clipboard grim slurp wf-recorder jq wayland-utils
cargo install --path ~/dots-debian/tools/qs-tools
```

## 5. Configi z repo

```fish
cd ~/dots-debian
git switch main
git pull
./install.sh
```

`install.sh` linkuje `niri/` jako `~/.config/niri` (stary katalog trafia do
`~/.config/niri.bak-<data>`) i skrypty z `bin/` do `~/.local/bin`. W nim:

- `niri/config.kdl`: skróty i reguły okien z nix-dots, floorp, monitory
  `HDMI-A-2` (lewy) i `HDMI-A-1` (prawy).
- `niri/autostart`: pipewire, quickshell, Slack w trayu.
- `niri/quickshell/`: pasek (zegar, kalendarz, workspace'y, Slack, tray),
  launcher (`Mod+R`), powiadomienia.

## 6. `niri-vt` i reguła sudo

Kopia należąca do roota, nie dowiązanie do `$HOME`, bo uruchamia ją sudo.
Po każdej zmianie `bin/niri-vt` w repo zainstaluj ją ponownie.

```fish
sudo install -m755 ~/dots-debian/bin/niri-vt /usr/local/sbin/niri-vt
echo "$USER ALL=(root) NOPASSWD: /usr/local/sbin/niri-vt, /usr/local/sbin/niri-vt *" | sudo tee /etc/sudoers.d/niri-vt
sudo chmod 440 /etc/sudoers.d/niri-vt
sudo visudo -c
```

Gdy `visudo -c` zgłosi błąd: od razu `sudo rm /etc/sudoers.d/niri-vt`.

## 7. Przykrycie `startsession`

```fish
sudo ln -sf ~/dots-debian/bin/startsession-niri /usr/local/bin/startsession
```

Bez pliku `~/.config/startsession-niri` nic się nie zmienia: startuje zwykły X.

## 8. Najpierw próba, potem na stałe

Próba: niri na 60 s, potem sam się zamyka i startuje X. Jednorazowa (plik
znika przed startem niri):

```fish
echo 60 > ~/.config/startsession-niri
```

Wyloguj się z xmonada (`Super+Shift+E`) i zaloguj. Gdy działa, na stałe:

```fish
echo > ~/.config/startsession-niri
```

Powrót do X na stałe: `rm ~/.config/startsession-niri`. Z niri do X
w każdej chwili: `Super+Shift+E`, Enter.

## 9. Sprawdzenie

- `niri msg outputs`: nazwy monitorów (`HDMI-A-1`, `HDMI-A-2`), nie `winit`
  (winit = niri w oknie X).
- Pasek po lewej, `Mod+R` launcher, `Mod+Enter` wezterm, `Mod+Q` floorp.
- Monitory zamienione: zamień `position x=` w `niri/config.kdl` (niri
  przeładuje config sam). Pasek po zmianach w repo: `Mod+Alt+W`.

## Gdy coś nie działa

| Objaw | Gdzie patrzeć |
| --- | --- |
| czarny ekran, X nie wstaje po niri | `~/.cache/startsession-niri.log` (sesja logind, `/dev/dri`, komunikaty niri i programów, które uruchomił) |
| niri nie dostaje GPU/klawiatury | `sudo cat /run/niri-vt-seatd.log` |
| brak paska | `~/.cache/niri-quickshell.log` |
| programy nie startują | `~/.cache/niri-autostart.log` (środowisko, `wayland-info: ok` = Wayland działa) |
| wezterm się nie otwiera | `wezterm --version` (ma być nightly), `tail (command ls -t /run/user/(id -u)/wezterm/wezterm-gui-log-*.txt \| head -1)` |

Kto trzyma GPU (z działającego X):

```fish
sudo mount -t debugfs none /sys/kernel/debug 2>/dev/null
sudo sh -c 'cat /sys/kernel/debug/dri/*/clients'
```

Kolumna `master`: `y` ma ten, kto aktualnie rysuje obraz.

Szybki test configu bez wylogowania: `niri-x11` uruchamia niri w oknie X
(Mod to tam Alt), a w nim `quickshell -p ~/.config/niri/quickshell` albo
`env -u DISPLAY WAYLAND_DISPLAY=wayland-1 wezterm start --always-new-process`
z terminala X.

## Odinstalowanie

```fish
rm ~/.config/startsession-niri
sudo rm /usr/local/bin/startsession /usr/local/sbin/niri-vt /etc/sudoers.d/niri-vt
```
