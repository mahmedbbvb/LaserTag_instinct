# Architecture

## The short version

One phone is the host. It runs a WebSocket server inside the app, owns the
match state, and applies every shot. The other phone joins over the local wifi
and mirrors whatever the host sends. Detection runs on the phone that is
shooting, because that is the phone whose camera can see the target.

No internet service is involved at any point. Nothing leaves the wifi.

## The link

```
phone 1 (host)                                phone 2 (guest)
┌───────────────────────────┐                 ┌───────────────────────────┐
│ HttpServer :47800         │◀── WebSocket ───│ LanClient                 │
│   /ws  -> WebSocket       │   ws://ip:47800 │   (reconnects by hand)    │
│ RawDatagramSocket         │─── UDP beacon ─▶│ RoomScanner :47801        │
│   broadcast :47801        │   every second  │   lists rooms on the wifi │
│ MatchState (the truth)    │─── state ──────▶│ MatchState (a mirror)     │
└───────────────────────────┘                 └───────────────────────────┘
```

- **Room code.** The host makes a random 4-digit code per room. The guest sends
  it in `hello`; the host answers `error` with code `wrong-code` if it does not
  match, so a second phone on the same wifi cannot join the wrong game.
- **Discovery.** The host broadcasts `{app:"lasertag", v, name, port}` to
  `255.255.255.255:47801` once a second. The guest listens on that port. If a
  network blocks broadcast, the guest can type `ip:port` instead.
- **Port.** 47800, or the next free port up to 47809; the chosen port is on the
  host screen and in the beacon.
- **One guest at a time.** v1 is a two-phone game; a second connection gets
  `error: room-full`.

## Messages

JSON, one object per frame: `{"t": "<type>", ...}`.

| type      | direction      | fields                                             |
|-----------|----------------|----------------------------------------------------|
| `hello`   | guest → host   | `v` protocol version, `code`, `name`               |
| `welcome` | host → guest   | `you` (the guest's player id), `state`             |
| `state`   | host → guest   | `state` (the whole match)                          |
| `fire`    | guest → host   | `seq`, `hit`, `conf`, `matched`                    |
| `shot`    | host → guest   | `by`, `on`, `hit`, `dmg`, `conf`, `matched`        |
| `rematch` | guest → host   | none                                               |
| `ping`    | both           | `ts` (milliseconds since epoch)                    |
| `pong`    | both           | `ts` echoed back                                   |
| `error`   | host → guest   | `code` (`wrong-code`, `version`, `room-full`), `message` |
| `bye`     | both           | none                                               |

`state` carries `phase` (`lobby` / `playing` / `roundOver`), `round`, `winner`,
`host`, `players` (name, `hp`, `shots`, `hits`) and the hit log.

Both sides are versioned: a `hello` with a different protocol version is
refused instead of half-working.

## The match model

`MatchState` is the whole match: free for all, up to four players, best of
three. It holds each player's health, shots, hits, deaths and rounds won, the
shot log, the kill feed, and the round clock. The host is the only writer; every
guest replaces its copy with the host's, so the phones cannot drift apart.

A round ends when one player's health reaches zero, or when the three-minute
clock runs out (highest health wins). Two round wins ends the match. After a
round the host moves everyone on eight seconds later, or immediately if someone
presses the button.

Damage always comes from the weapon table on the host: a `fire` message carries
the weapon id and what the shooter's camera saw, and the host looks up the
damage itself. A phone cannot claim more damage than its gun does.

## Weapons, loot and grenades

`lib/game/weapons.dart` is the whole balance: damage, magazine, fire interval,
reload time and sound per weapon, plus the grenade's blast damage and carry
count. Head hits multiply by 1.5.

Ammo and grenades are local to the phone that spends them; they are not part of
the shared match. Health is shared, so a health pickup is applied by the host
through a `heal` message.

Loot (`lib/game/pickup.dart`) is deliberately local: each phone places its own
pickups in its own camera frame on its own floor, and only that player collects
them. There is no shared world position anywhere in the game.

## Drawing the gun

`lib/ui/widgets/weapon_view.dart` is a small 3D renderer. Each weapon is a list
of boxes in gun space; the painter rotates them with the phone's roll and the
recoil, projects them through a perspective camera, sorts the faces back to
front and shades each face by its angle to a fixed light. It is a few hundred
triangles of pure Dart, so there is no model to download and nothing to license,
and it reads as an object rather than a sticker.

## Who decides a hit

The shooter's phone measures the shot, the host applies it. That split keeps
the two screens identical while still letting the camera that can actually see
the target do the measuring.

```
camera frame
   │
   ├─ pose path (default)
   │    ML Kit pose → landmarks → normalise to 0..1 in the upright frame
   │    → buildPoseFrame(): head box + torso box, or the fallback box
   │    → assessShot(): is the crosshair (0.5, 0.5) inside either box?
   │
   └─ colour path (fallback toggle)
        YUV frame → magenta blob → centre, confidence, distance from centre
        → assessShot(): found, confident enough, close enough to the crosshair
   │
   ▼
ShotAssessment {hit, matched, confidence, reason}
   │  guest: sent to the host in `fire`
   ▼
host: MatchState.registerShot(...) → damage, counters, log, round end
   │
   ▼
host broadcasts `state` + `shot` → both phones play the same result
```

`assessShot` is one function in `lib/detect/hit_test.dart`, used by both
phones, so "what the shooter saw" and "what the host applied" cannot drift
apart by more than the message on the wire.

## Who a shot lands on

A phone can tell that a body is in the crosshair, but not which of the other
players it belongs to: there are no shared coordinates, nothing is worn, and
the opponent's screen faces its owner rather than the shooter. So the target is
a choice, not a guess.

- Every living opponent gets a chip on the right edge of the game screen, in
  that player's colour and name. Tapping one sets `selectedTargetId` on that
  phone (`GameController.selectTarget`).
- `GameController.resolveTargetId()` returns the picked player while they are
  alive, otherwise the first living opponent, so a shot never lands on nobody.
  The `TGT` line of the on-screen readout says which it was: `picked` or `auto`.
- The id travels in `fire` and `blast`, and the host only applies damage to a
  player it knows is in the room and alive, so a stale pick cannot hurt anyone.
- Two players need no picking: there is only one possible target and the chips
  stay hidden.

## Coordinates

Everything the hit test touches is normalised 0..1 in the **upright** frame,
the way the player sees it: 0,0 top left, 1,1 bottom right. The crosshair is
always at 0.5, 0.5.

The camera hands over landscape frames, so `PoseSource` swaps the axes when the
sensor orientation is 90 or 270. ML Kit applies that rotation before detecting,
so its landmark coordinates come back in the rotated frame and are divided by
the swapped width and height. If a device ever behaves differently, the tune
sheet has *Pose coordinates are rotated* to flip it without a rebuild.

The preview is drawn in an `AspectRatio` box matching the upright frame, so the
normalised boxes map straight onto the pixels with no letterboxing maths.

## Why the colour fallback exists

Pose detection needs light and a visible body. In a dark room the landmarks
collapse, and a game that says "miss" while the crosshair is on a person is
worse than a generous one. The fallback shows a pulsing magenta band on each
phone's screen; magenta is the one common colour with both Cr and Cb far above
neutral in YUV, so a couple of integer comparisons per sampled pixel find it
even when the frame is dim. It is off by default.

## Files worth knowing

| file | why it matters |
|------|----------------|
| `lib/game/detection_settings.dart` | every threshold in one place |
| `lib/detect/hit_test.dart` | the only hit/miss rule |
| `lib/detect/target_boxes.dart` | landmarks to boxes, pure and tested |
| `lib/game/host_controller.dart` | the authority: applies shots, broadcasts |
| `lib/net/lan_host.dart` | the server that lives in the host phone |
| `lib/ui/game_view.dart` | camera, crosshair, gun, HUD, loot, grenades |
| `lib/game/weapons.dart` | damage, rate, magazine, reload, sounds |
| `lib/game/pickup.dart` | loot placement and collection rules |
| `lib/ui/widgets/weapon_view.dart` | the 3D gun renderer |

## Testing

`flutter test` covers the pure logic (box geometry, the hit rule including the
weak-landmark fallback, the colour detector on synthetic YUV frames in both
plane layouts, the message round trip, the damage/round rules) and the link
itself: `test/controllers_test.dart` runs a real `LanHost` and a real
`ClientController` over loopback, joins, starts a round, fires, and asserts both
sides agree on health, log and winner.

Not covered by tests, because it needs two real phones: the camera pipeline,
ML Kit on a real scene, the wifi link between physical devices, and how the
game feels to aim. That is what the debug panel on the game screen is for.
