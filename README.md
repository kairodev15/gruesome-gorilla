# Gruesome Gorilla (Meta Quest OpenXR — Godot 4)

A **20-player "Be The Monster" VR game** built in **Godot 4.3+ (OpenXR)** from the uploaded `HowlHollow.apk` (`assets/index.html`).

> **Why a Godot 4 rebuild?** The uploaded `HowlHollow.apk` was a 27 KB Android WebView wrapper around a single-player HTML5/WebXR game (`assets/index.html`). WebView APKs cannot launch native Meta Quest WebXR sessions or 20-player UDP multiplayer lobbies. This project faithfully ports the forest clearing, campfires, cabins, watchtower, climbable trees, sunrise timer, and GorillaLocomotion arm-swing physics into **native Godot 4 OpenXR** with **20-player multiplayer**.

---

## Features Built

- **Title & Packaging**: **Gruesome Gorilla** (`com.gruesomegorilla.quest`, APK output `builds/GruesomeGorilla.apk`)
- **Survivors — Gorilla Tag Monkey Arms & Body**:
  - Legless stout ape torso with tan belly patch, expressive muzzle/ears/brow, 12 selectable fur colors, and floating player nametags
  - Long two-bone IK arms ending in chunky Gorilla Tag fist hands (dark rubbery inner palm pad, 3 curled fingers, opposable thumb) — matched identically in **first-person VR** and **third-person multiplayer**
  - GorillaLocomotion arm-swing push physics, tree/wall/roof climbing, velocity-history fling boost, controller haptics, snap/smooth turn, wrist flashlight, and proximity heartbeat audio + vignette when the Deer nears
- **The Monster — Menacing Ominous Deer (Playable VR Monster)**:
  - Towering skeletal Wendigo-style cryptid deer (~3.25m tall at antler tips)
  - Emaciated dark-furred hunched torso with **5 pairs of pale exposed bone ribs** and jagged spine mane
  - Bleached deer skull snout, sunken dark sockets, **piercing glowing crimson-amber pinpoint eyes**, **hinged jaw** that drops open when roaring, tattered swept-back ears
  - **Massive asymmetrical gnarled antler crown** with draped dark moss strands (plus subtle peripheral antler brow tips peeking into the VR Deer player's upper view!)
  - Long spindly digitigrade inverted-joint legs with split cloven hooves + gaunt IK forelimbs ending in obsidian talons
  - **Roar** (Trigger / `E`): layered procedural elk-bugle + guttural growl, expanding crimson shockwave ring, freezes nearby monkey survivors for 2s
  - **Lunge / Pounce** (Grip / Left Click): predatory forward burst
  - Nametag hides automatically during the hunt so the Deer stalks ominously through the forest fog
- **20-Player "Be The Monster" Multiplayer (`ENetMultiplayerPeer`)**:
  - Up to **20 real players per room**, isolated by **Room Code** (`HOWL1`, `HOWL2`, `DEER9`, or any custom code)
  - Fair Deer rotation (avoids picking the previous round's Deer twice in a row)
  - 5s round countdown + 5s Deer headstart so monkeys scatter into trees and watchtowers
  - Tagged monkeys become **Corrupted Antlered Minion Monkeys** (glowing amber eyes, dark fur, twig antlers) who help hunt the remaining survivors until Sunrise (3:00)!
  - Dedicated headless server mode hosts many isolated 20-player rooms at once
  - 20 Hz batched server pose snapshots tuned for Meta Quest Wi-Fi
- **In-World Diegetic Camp Board & Wrist Watch**:
  - Point with your right Quest controller (or desktop crosshair) at the spawn Camp Board to **Host 20P**, **Join**, switch **Room Code**, pick **Fur Color**, toggle **Snap/Smooth Turn**, **Start Round**, add/clear optional **Practice Bots** (`+3 BOTS`), or toggle **Solo Preview** between Monkey & Ominous Deer!
- **100% Procedural Audio & Meshes**: Zero external `.wav`, `.png`, or `.glb` assets needed — everything compiles and runs cleanly out of the box.

---

## 0. Get `GruesomeGorilla.apk` in the Cloud (No Local Installs — GitHub Actions)

Don't want to install Godot, JDK 17, or the Android SDK? This project includes `.github/workflows/build-quest-apk.yml` to build the signed alpha Quest `.apk` for free on GitHub:

1. Create a new **public** (or private) repository on https://github.com/new (e.g. `gruesome-gorilla`).
2. Upload all files from this folder (`project.godot`, `export_presets.cfg`, `scenes/`, `scripts/`, `tools/`, `README.md`, `.gitignore`, **and the hidden `.github/workflows/build-quest-apk.yml` file**).
   - *Tip:* In Windows File Explorer enable **View → Show → Hidden items** so you don't miss `.github`! (Or drag the folder contents after showing hidden items, or push with GitHub Desktop / `git`.)
3. On GitHub, open the **Actions** tab → click **Build Gruesome Gorilla Quest APK** → if it didn't start automatically, click **Run workflow**.
4. Wait ~4–6 minutes for the green checkmark.
5. Scroll down to **Artifacts** → download **`GruesomeGorilla-Quest-Alpha-APK`** → unzip to get **`GruesomeGorilla.apk`**.
6. Upload **`GruesomeGorilla.apk`** directly to **itch.io** (set platform to **Android** and mention **Meta Quest 2 / 3 / 3S sideload**).

---

## 1. Test Immediately on PC (No Headset Required)

1. Download **Godot 4.3 or 4.4 (Standard)** from https://godotengine.org/download/windows/
2. Open Godot -> **Import** -> select `project.godot` inside this folder.
3. Press **F5** to launch. With no headset connected, **Gruesome Gorilla** automatically runs in desktop test mode so you can explore right away:
   - Right across the campfire you'll see the **Ominous Deer preview**, plus your **Gorilla Tag monkey arms**.
   - **Controls**: `WASD` move · `Shift` sprint · `Space` jump / hold against walls to climb · `F` toggle flashlight · `P` swap Monkey / Ominous Deer solo preview · `E` Roar (Deer) · `Left Click` Lunge (Deer) or click Camp Board buttons · `Tab` edit Name / Server IP / Port / Room Code · `R` respawn · `Esc` release mouse.
   - To test multiplayer locally on one PC: open a second instance (`Project -> Tools -> Run Multiple Instances` or run via CLI), click **HOST 20P** in window 1, **JOIN** in window 2 (using `127.0.0.1:7777`), then click **START ROUND**!

---

## 2. Export a Playable Meta Quest `.apk`

1. In Godot's **Editor -> Editor Settings -> Export -> Android**, set your **Java SDK** (JDK 17), **Android SDK** path, and **Debug Keystore** (standard Godot Android export setup).
2. In Godot, click **AssetLib**, search for **Godot OpenXR Vendors Plugin**, download and install it.
3. Click **Project -> Install Android Build Templates**.
4. Open **Project -> Export -> Meta Quest** (preset is pre-configured for `arm64-v8a`, Gradle build, OpenXR, `INTERNET` permission, package `com.gruesomegorilla.quest`, output `builds/GruesomeGorilla.apk`).
   - Under **XR Features**, select the **Meta** vendor loader enabled by the OpenXR Vendors plugin.
5. Click **Export Project...** -> save `builds/GruesomeGorilla.apk`.
6. Sideload to your Quest 2 / 3 / 3S (Developer Mode ON) via **SideQuest** or:
   ```powershell
   adb install -r builds/GruesomeGorilla.apk
   ```
7. On your Quest, open **Apps -> Unknown Sources -> Gruesome Gorilla**.

### Quest Controls
| Action | Control |
|---|---|
| Move / Run | Push off the ground with both arms (Gorilla Tag style) |
| Jump / Branch | Push down hard with both hands and let go |
| Climb trees / cabins / towers | Press hands against a surface and pull down |
| Roar (Deer) / Click Camp Board | **Trigger** |
| Lunge (Deer) / Flashlight (Monkey) | **Grip** |
| Turn | **Right Thumbstick** (toggle Snap 30° / Smooth on Camp Board) |
| Stuck? Respawn | **A** or **X** button |

---

## 3. Host Real 20-Player Online Lobbies

Anyone with the **same APK** can play together in 20-player lobbies by entering the same **Server IP/Domain + Port + Room Code**:

### Option A — Dedicated Server on Your PC (Windows)
Run `tools\start_dedicated_server.bat` (defaults to **UDP port `7777`**).
- On the same Wi-Fi/LAN: players enter your PC's local IPv4 (e.g. `192.168.1.50`), port `7777`, and matching Room Code (`HOWL1`).
- Over the internet: **forward UDP port `7777`** on your router (or expose UDP `7777` via **playit.gg** / a VPS!).

### Option B — Dedicated Server on a Linux VPS (Best for 24/7 Public 20P Lobbies)
1. Upload this project folder (or exported PCK) to a Linux server with Godot 4.3+ installed.
2. Open **UDP port `7777`** in the VPS firewall (`ufw allow 7777/udp`).
3. Run:
   ```bash
   chmod +x tools/start_dedicated_server.sh
   ./tools/start_dedicated_server.sh 7777
   ```
4. To hard-code your public server IP as the default in the APK so Quest players never have to type it, update `server_ip` in `scripts/main.gd` and `scripts/net/network_manager.gd` before exporting!

---

## File Map

- `project.godot` — Godot 4.3+ OpenXR Mobile config (`Gruesome Gorilla`)
- `export_presets.cfg` — Meta Quest Android arm64 APK preset (`builds/GruesomeGorilla.apk`)
- `scenes/main.tscn` — Root scene
- `scripts/main.gd` — OpenXR init, desktop fallback, HUD, lobby & avatar management
- `scripts/core/game_constants.gd` — Arena layout, 20-player room limits, locomotion tuning, fur colors
- `scripts/core/mesh_utils.gd` — Procedural faceted mesh builder + two-bone IK solver
- `scripts/core/sound_bank.gd` — Procedural 16-bit WAV audio synthesizer (roar, thumps, heartbeat, wind, crickets, campfire)
- `scripts/world/forest_world.gd` — Howl Hollow forest clearing, cabins, watchtowers, tents, campfires, climbable trees, moon, stars, dawn lighting
- `scripts/world/camp_board.gd` — Interactive 3D diegetic lobby computer / 20-player roster board
- `scripts/world/wrist_watch.gd` — Left-wrist VR HUD watch
- `scripts/world/sign_panel.gd` — Welcome sign & floating headset banner panels
- `scripts/avatars/monkey_avatar.gd` — Gorilla Tag monkey survivor + corrupted antlered minion avatar
- `scripts/avatars/deer_monster_avatar.gd` — Menacing skeletal ominous deer monster avatar
- `scripts/player/first_person_arms.gd` — First-person Gorilla Tag arms / Deer forelimbs + peripheral antler brow
- `scripts/player/player_rig.gd` — OpenXR & Desktop rig, GorillaLocomotion physics, abilities, UI ray pointer
- `scripts/net/network_manager.gd` — Authoritative ENet 20-player multi-room server & client
- `scripts/ai/practice_bot.gd` — Optional AI monkey survivor campers for solo testing
- `tools/start_dedicated_server.bat` & `.sh` — Dedicated 20-player server launchers
