# Laser Tag AR

Two to four phones, one room, no internet. Each phone shows a live camera view
with a crosshair and a gun in your hand. Point the crosshair at another
player's head or body and tap **FIRE**: the phone runs on-device body-pose
detection, decides hit or miss, and the host phone applies the damage so every
screen shows the same match.

## What is in the game now

- **Host / Join on the same wifi.** One phone runs a tiny WebSocket server
  inside the app. Up to three more find it by a UDP beacon and join with the
  4-digit room code shown on the host screen. No internet server, no accounts.
- **Pose detection is the hit test.** `google_mlkit_pose_detection` runs on the
  camera frames and builds a head box and a torso box. The crosshair inside
  either box at the moment of firing is a hit.
- **Low-confidence fallback.** If the landmarks are too weak to trust, the shot
  is judged against a generous fixed torso box instead of being called a miss.
- **Colour marker fallback** for dark rooms, behind a toggle in the tune sheet.
  It shows a pulsing magenta band on screen and finds it in YUV by its chroma,
  which survives low light where pose landmarks do not.
- **Free for all, up to four phones**, best of three rounds, three minutes a
  round. The host applies every hit and broadcasts the match, so no two phones
  can disagree.
- **Four weapons** with real trade-offs: pistol (18 damage, 12 rounds), SMG
  (9, 30 rounds, fast), rifle (24, 20 rounds), sniper (85, 5 rounds, slow). Head
  hits do 1.5x, so a sniper head shot ends a round. The host re-reads the weapon
  table when it applies a shot, so a phone cannot claim more damage than its gun.
- **Grenades**: two carried, 55 damage in the blast, validated by the host.
- **Loot on the floor**: ammo, health and grenade pickups that each phone places
  in its own view and its own player collects by aiming at them. Health goes
  through the host because health is shared; ammo and grenades are local.
- **The gun is real 3D**: each weapon is a small mesh of boxes with per-face
  shading, drawn with a perspective camera, kicking with recoil and swaying with
  the phone, and turning on a turntable in the picker. No models to download,
  nothing to license.
- **HUD**: match clock, big health number with an edge bar, ammo counter that
  turns red at zero, grenade count, AIM and FIRE thumb rings where FIRE becomes
  a reload ring, damage numbers that float off the body, a kill feed pill, red
  edges while taking fire, a red screen when tagged out, and a victory list with
  YOU marked.
- **The detection numbers are on the screen** while you play: pose confidence,
  head and torso boxes, what the aim test matched and whether the crosshair was
  inside it, marker state, the current target and the ping. The same numbers the
  shot itself uses, so nothing on the screen can drift from what the game
  decided. The tune button adds live sliders for every threshold.
- **You pick who your shots land on.** With three or four phones the camera
  cannot tell bodies apart, so a column of coloured chips on the right edge
  names every living opponent: tap one and your shots carry that player's id to
  the host. Two players need no picking and the chips stay hidden.
- **Your name, typed once** on the home screen and kept on the phone. The host
  adds a number when two phones arrive with the same name, because the target
  chips and the kill feed have to be able to tell players apart.
- **Egyptian Arabic** for everything a player reads, plus an in-app help screen
  covering host, join, the manual address, aiming, weapons, tuning and safety.

## What is deliberately not in v1

- No shared world coordinates: each phone judges its own shots, and loot is
  local to the phone that placed it.
- The camera cannot tell which body it is looking at, so with three or four
  players the shooter names the target with the chips instead of the game
  guessing. A picked player who is tagged out or leaves hands the shots to the
  first living opponent, and the readout says the target is no longer picked.
- No iOS project (Android only for now).
- No score history or accounts; a match lives in the two phones' memory.
- Tuned slider values are not saved: copy the numbers you like into
  `lib/game/detection_settings.dart`.

## Get the APK without installing Flutter

Every push to `main` builds the app on GitHub's machines and attaches the APK to
the `latest-apk` release:

https://github.com/mahmedbbvb/LaserTag_instinct/releases/latest

Open it on the phone, download `app-release.apk`, install it (allow "install
unknown apps" for your file manager), and do the same on the second phone. The
repo is public, so the link opens on any phone without signing in.

## Run it

```bash
flutter pub get
flutter run          # phone 1
flutter run          # phone 2 (second terminal / second device)
```

Both phones need Android 7 or newer (the APK's minimum is API 24) and to be on
the same wifi network. The first run
asks for camera permission; the pose model ships inside the app, so it works
with no internet after install.

If `flutter run` complains about the Android toolchain, `flutter doctor` says
what is missing (Android SDK, a JDK 17, USB debugging on the phone).

To get an installable file instead of running from the computer:

```bash
flutter build apk --release          # build/app/outputs/flutter-apk/app-release.apk
```

Copy that APK to both phones and install it (allow "install unknown apps" for
your file manager). Builds are signed with a fixed test key committed in
`android/app/debug.keystore`, so a new APK installs straight over the previous
one instead of asking you to uninstall first. That key is for testing only: the
Play Store needs his own release key.

## Play

0. Type your name on the home screen once; the phone remembers it.
1. Phone 1: **HOST A ROOM**. A 4-digit code appears.
2. Phone 2: **JOIN A ROOM**, pick the room from the list, type the code.
3. Phone 1 taps **START ROUND**.
4. Stand 2-4 metres apart. Hold the phone at chest height, screen tilted
   toward you, back camera pointing at the other player. Turn your body to aim;
   do not walk around.
5. Put the crosshair on the other player and tap **FIRE**. Green box and a hit
   sound means it counted.
6. With three or four players, tap the name on the right edge of the screen to
   say who you are shooting at before you fire. The readout's `TGT` line shows
   the choice, and says `auto` when nobody has been picked.

Keep the whole other player in the frame. If the boxes stop appearing, the
warning bar tells you: move to better light, step back, or switch on the colour
fallback in **TUNE**.

## If something does not work

- **Phone 2 sees no rooms.** Both phones must be on the same wifi and that wifi
  must allow devices to talk to each other (guest networks and some routers
  block it). Tap "Type the address instead" and enter the `ip:port` shown on the
  host screen.
- **The camera is black or the app asks for permission again.** Android
  Settings > Apps > Laser Tag > Permissions > Camera, allow, reopen.
- **No boxes on the preview.** The pose model needs light and a full body:
  step back until the head and hips are in frame. The warning bar says when
  tracking is lost.
- **Boxes drawn sideways.** TUNE > turn off "Pose coordinates are rotated".
- **Shots feel unfair (hits not registering).** Watch `conf` vs `gate` in the
  debug panel and lower the gate in TUNE; the fallback box already covers the
  weak-landmark case.
- **Dark room.** TUNE > turn on "Colour marker fallback"; both phones then show
  the magenta band and the shooter aims at it.

## Tuning

The readout in the top-left corner of the game screen is the tool for this. It
shows, live:

```
POSE  0.78  head y  torso y  21ms
AIM   torso  INSIDE  0.62
MARK  off (pose only)
TGT   Ali  picked  9ms
```

- `POSE` below the gate means the phone does not trust what it sees: lower the
  gate in TUNE, improve the light, or step back so more of the body is in frame.
- `AIM` is exactly what FIRE will decide, updated every frame; `INSIDE` means
  the crosshair is inside the box named next to it.
- `MARK` reads `off (pose only)` until the colour fallback is switched on in
  TUNE, then shows the blob's confidence.
- `TGT` is the player your shots will damage, and whether you picked them.
- If the boxes are drawn sideways on your phone, turn off *Pose coordinates are
  rotated* in TUNE.

When the numbers look right on both phones, copy them into
`lib/game/detection_settings.dart` so they become the defaults.

## How it fits together

```
lib/
  main.dart                  app entry, portrait lock, theme
  game/
    game_config.dart         ports, health, damage, timeouts
    detection_settings.dart  every threshold that decides a hit
    match_state.dart         the match: phase, players, health, hit log
    game_controller.dart     shared host/guest behaviour
    host_controller.dart     runs the server, owns the match
    client_controller.dart   mirrors the host, sends its shots
  net/
    protocol.dart            JSON messages on the wire
    lan_host.dart            HttpServer + WebSocket + UDP beacon
    lan_client.dart          the guest's WebSocket
    discovery.dart           finds rooms, lists the phone's own addresses
  detect/
    pose_frame.dart          landmarks and boxes, normalised 0..1
    target_boxes.dart        landmarks -> head box + torso box (pure)
    hit_test.dart            the single hit/miss rule (pure)
    marker_detector.dart     magenta blob detector for the fallback (pure)
    luma_chroma_frame.dart   YUV frame access, both Android layouts
  camera/
    pose_source.dart         camera stream -> ML Kit -> PoseFrame
  audio/sfx.dart             four sounds, one player each
  ui/                        home, host, join, game view, widgets
                             (hud_overlays.dart: the readout and the target
                             chips, both reading the live controller)
test/                        74 tests, no device needed
```

More detail, including the message format, is in `docs/ARCHITECTURE.md`.

## Tests

```bash
flutter analyze     # no issues
flutter test        # 74 tests: hit geometry, colour detector, protocol, match rules, real sockets
```

The tests cover box building, the hit rule, the colour detector on synthetic YUV
frames, the message round trip and the damage rules. `test/controllers_test.dart`
goes further: it starts a real host server and a real guest client over the
loopback interface, joins, starts a round, fires, and checks that both phones
end up with the same health, hit log and winner.

What they cannot cover is the camera, ML Kit on a real scene, and the wifi link
between two physical phones. That is what the on-screen readout is for.

To look at the game-screen overlays without a phone:

```bash
flutter test --update-goldens tool/hud_render_test.dart   # writes tool/hud_overlays.png
```

## What still needs a real phone

Everything below is built and compiled, and the logic behind it is covered by
tests, but it has never run on a device. Check it with him before the 17th:

1. **Camera + pose.** Point at a person in a lit room: boxes should appear on
   the head and torso, and `conf` in the debug panel should sit above the gate.
   If the boxes are drawn sideways, turn off *Pose coordinates are rotated*.
2. **Hit registration.** Fire at a body: the damage number appears, the target
   phone loses health and its edges go red. Fire at the wall: a miss.
3. **The wifi link.** Host on one phone, join on the other, same network. If the
   room is not found, use *type the address instead* with the `ip:port` shown on
   the host screen.
4. **Three or four players.** The room takes four. Above two players a shot is
   attributed to the first other player still alive, because a phone cannot yet
   tell which body it saw (see the note in `game_controller.dart`).
5. **Gun and HUD.** The gun sits bottom right, kicks when fired, and the FIRE
   ring turns into a reload ring at zero ammo.
6. **Background and back.** Put the app in the background mid-round and return:
   the camera should come back.
7. **Android permission refusal.** Say no to the camera once: the app explains
   how to allow it instead of crashing.

## Note for newer Flutter SDKs

The UI imports `package:flutter/material.dart`. Flutter 3.47+ suggests
`package:material_ui/material_ui.dart` instead; the import is kept on purpose so
the project also builds on older Flutter versions, and
`analysis_options.yaml` silences that one notice.

---

## بالعربي: كيف تشغّله

1. ثبّت Flutter على جهازك، ووصّل الموبايل، وشغّل `flutter run` على كل موبايل.
2. الموبايل الأول: **HOST A ROOM** ويظهر كود من 4 أرقام.
3. الموبايل الثاني: **JOIN A ROOM**، اختار الغرفة من القائمة واكتب الكود.
4. الموبايل الأول يدوس **START ROUND**.
5. قفوا على بعد 2-4 متر، امسك الموبايل في مستوى صدرك والكاميرا الخلفية ناحية
   الخصم. لف جسمك للتصويب، ممنوع المشي.
6. حط علامة التصويب على جسم الخصم ودوس **FIRE**.

لو المربعات مش ظاهرة: نور المكان أحسن، ابعد خطوة، أو شغّل وضع «اللون» من
**TUNE**.
