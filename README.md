<div align="center">

<img src="assets/logo.png" alt="Fiw AntiCheat" width="180">

# Fiw AntiCheat

**Mod verification &amp; enforcement for Minecraft servers — Fabric, Forge &amp; NeoForge**

[![Modrinth](https://img.shields.io/modrinth/dt/fiw-anticheat?logo=modrinth&label=Modrinth&color=00AF5C)](https://modrinth.com/mod/fiw-anticheat)
[![CurseForge](https://img.shields.io/badge/CurseForge-download-F16436?logo=curseforge)](https://www.curseforge.com/minecraft/mc-mods/fiw-anticheat)
![Minecraft](https://img.shields.io/badge/Minecraft-1.20.1%20%7C%201.21.1%20%7C%201.21.8%20%7C%201.21.11%20%7C%2026.1.2%20%7C%2026.3-62B47A)
![Loaders](https://img.shields.io/badge/Loaders-Fabric%20%C2%B7%20Forge%20%C2%B7%20NeoForge-4C7BF3)
![Java](https://img.shields.io/badge/Java-17%20%7C%2021%20%7C%2025-E07B53)
![License](https://img.shields.io/badge/License-Attribution%20%C2%B7%20Non--Commercial-555555)

</div>

A professional **mod verification, anti-cheat support, and admin enforcement**
tool for Minecraft servers. It is split into one shared engine and one small
adapter per loader/version.

## Supported Targets

| Minecraft | Loader | Module | Java |
|---|---|---|---|
| 1.20.1 | Fabric | `fabric-1.20.1` | 17 |
| 1.20.1 | MinecraftForge | `forge-1.20.1` | 17 |
| 1.21.1 | Fabric | `fabric-1.21.1` | 21 |
| 1.21.1 | NeoForge | `neoforge-1.21.1` | 21 |
| 1.21.8 | Fabric | `fabric-1.21.8` | 21 |
| 1.21.8 | NeoForge | `neoforge-1.21.8` | 21 |
| 1.21.11 | Fabric | `fabric-1.21.11` | 21 |
| 1.21.11 | NeoForge | `neoforge-1.21.11` | 21 |
| 26.1.2 | Fabric | `fabric-26.1.2` | 25 |
| 26.1.2 | NeoForge | `neoforge-26.1.2` | 25 |
| 26.3 | Fabric | `fabric-26.3` | 25 |
| 26.3 | NeoForge | `neoforge-26.3` | 25 |

NeoForge does not publish a real Minecraft 1.20.1 artifact on the current
NeoForge Maven. The Forge-family 1.20.1 target is therefore built against
MinecraftForge 47.x.

Update the server and companion clients together. 2.2.1 does not change the protocol, so 2.2.0 companions still work with a 2.2.1 server on the same Minecraft version; compatibility with older releases is not guaranteed.

## What It Does

On player join, the server sends a nonce challenge. A client with the companion
mod reports its loaded mods, versions, jar fingerprints, and stable code markers.
It also reports active and inactive resource packs for staff auditing.
The server evaluates that list, then either unfreezes the player or disconnects
them. A player without the companion, including a vanilla client, stays frozen
and is kicked with `timeout_message` after `timeout_seconds` on every loader.

Main features:

- `blacklist` mode, the default: players may run anything except blocked mods.
- `whitelist` mode: only the captured official modpack set is allowed.
- Bundled signature database for known unfair mods, matched by mod id and stable
  package markers. Shipped companions do not collect mixin configs or entrypoints yet.
- Per-player profile history showing current mods and changes over time. Profile
  output separates real/player-installed mods from noisy loader/API entries.
- Resource pack auditing for active and inactive packs, including added,
  enabled, disabled, removed, and fingerprint-updated history.
- Optional resource pack bans by exact pack id/name or SHA-256 fingerprint.
- Floodgate/Geyser Bedrock player exemption by reflection when Floodgate exists.
- Tiered per-player exemptions (`bypass`, `silent`, `monitor`, `quiet_kick`,
  pinned `preset`, `force_block`), with optional expiry and admin-defined
  escalation rules that auto-apply a tier after repeated detections.

This is a modpack enforcer, not a cheat-proof anti-cheat. A modified companion
client can lie; this mod makes honest clients enforceable and makes simple jar or
id renames much less useful.

## Documentation

- [Full documentation (English)](DOCS_EN.md): protocol, complete config
  reference, modes, signatures, commands, profiles, building and troubleshooting.
- [Documentacion completa (espanol)](DOCS_ES.md): mismo contenido que la version
  en ingles (protocolo, config, modos, firmas, comandos, perfiles, compilado).
- [Guia de uso en espanol](docs/README.md): guia practica de instalacion y uso.

## Configuration

The server writes `config/fiw-mods-api/config.json` on first run.
Existing config files are not reset on upgrade; missing fields use defaults in
memory and appear in newly generated configs or future saves.

```jsonc
{
  "mode": "blacklist",
  "timeout_seconds": 10,
  "kick_message": "You are using a mod not allowed on this server.",
  "timeout_message": "Mod verification timed out. Please rejoin.",
  "detection": {
    "preset": "balanced",
    "monitor_only": false,
    "alert_staff": true,
    "block": { "...": "used only when preset == custom" },
    "allow_overrides": [],
    "banned_mods": []
  },
  "resource_packs": {
    "log": true,
    "kick_on_banned": false,
    "banned_packs": [],
    "banned_fingerprints": []
  },
  "exemptions": {
    "floodgate_auto": true,
    "bypass_players": [],
    "player_overrides": {},
    "escalation_rules": []
  },
  "profiling": { "enabled": true, "max_history": 200, "retention_days": 0 },
  "whitelist": { "require_all": true, "official_mods": [] }
}
```

Presets:

| Preset | Blocks |
|---|---|
| `strict` | all bundled categories |
| `balanced` | cheat clients, x-ray, fullbright, freecam, autoclicker, schematic printer |
| `lenient` | cheat clients, x-ray, autoclicker |
| `custom` | exactly `detection.block` |

`allow_overrides`, `banned_mods`, and `bypass_players` apply on top of presets.
Set `monitor_only` to log detections without kicking during rollout.

### Per-player exemptions

`bypass_players` is still the quick, permanent full-bypass list. For anything
more granular, grant a **tier** via `/fiwmods exempt add` (see Commands below)
— tiers are stored in `exemptions.player_overrides` and can carry an optional
expiry:

| Tier | Scanned? | Kicked? | Staff alert? |
|---|---|---|---|
| `bypass` | No | Never | Never |
| `silent` | Yes | Never | Never (console log only) |
| `monitor` | Yes | Never | Yes |
| `quiet_kick` | Yes | Normal | Never |
| `preset` | Yes, against the pinned preset | Normal | Normal |
| `force_block` | No — kicked at join before any scan | Always | Never |

`exemptions.escalation_rules` lets admins auto-apply a tier after repeated
detections, e.g.:

```jsonc
"escalation_rules": [
  { "enabled": true, "detection_count": 5, "window_hours": 4,
    "action_tier": "force_block", "duration_hours": 4 }
]
```

An escalation rule never overrides a tier an admin already granted. Use separate config fields for pinned presets: `"tier": "preset", "preset": "strict"`. The equivalent permanent command is `/fiwmods exempt add Steve preset 0 strict`. `/fiwmods exempt list` hides expired grants immediately and labels expiry times as UTC.

Resource pack auditing is log-only by default. `banned_packs` matches exact pack
ids or display names, `banned_fingerprints` matches exact SHA-256 content hashes,
and `kick_on_banned` must be set to `true` before pack matches disconnect
players.

## Commands

`/fiwmods` requires permission level 4.

| Command | Description |
|---|---|
| `/fiwmods reload` | Re-read `config/fiw-mods-api/config.json` and signatures from the installed jar; no external signatures file is read |
| `/fiwmods snapshot server` | Capture the server's loaded mods as whitelist |
| `/fiwmods snapshot player <name>` | Capture an online player's reported mods as whitelist |
| `/fiwmods recheck player <name>` / `recheck all` | Re-run the mod check on online players without freezing them (e.g. after changing the ban list) |
| `/fiwmods profile <name>` | Show grouped mods, resource packs, and recent profile history |
| `/fiwmods exempt add <player> <tier> [hours] [preset]` | Grant an exemption tier, optionally with an expiry (hours) and a preset name (only for the `preset` tier) |
| `/fiwmods exempt remove <player>` | Remove any exemption for a player |
| `/fiwmods exempt list` | List all active exemptions |

## Building And Testing

Run Gradle on JDK 25 (the 26.1.2 and 26.3 targets compile for Java 25). The Java 17
and 21 toolchains for the older targets are provisioned automatically.

```bash
./gradlew --configure-on-demand :core:test \
  :fabric-1.20.1:build \
  :forge-1.20.1:build \
  :fabric-1.21.1:build \
  :neoforge-1.21.1:build \
  :fabric-1.21.8:build \
  :neoforge-1.21.8:build \
  :fabric-1.21.11:build \
  :neoforge-1.21.11:build \
  :fabric-26.1.2:build \
  :neoforge-26.1.2:build \
  :fabric-26.3:build \
  :neoforge-26.3:build
```

Dev server examples:

```bash
./gradlew --configure-on-demand :neoforge-1.21.1:runServer
./gradlew --configure-on-demand :fabric-1.21.1:runServer
./gradlew --configure-on-demand :forge-1.20.1:runServer
./gradlew --configure-on-demand :fabric-1.20.1:runServer
./gradlew --configure-on-demand :fabric-1.21.8:runServer
./gradlew --configure-on-demand :neoforge-1.21.8:runServer
./gradlew --configure-on-demand :fabric-1.21.11:runServer
./gradlew --configure-on-demand :neoforge-1.21.11:runServer
./gradlew --configure-on-demand :fabric-26.1.2:runServer
./gradlew --configure-on-demand :neoforge-26.1.2:runServer
./gradlew --configure-on-demand :fabric-26.3:runServer
./gradlew --configure-on-demand :neoforge-26.3:runServer
```

Production jars are written under each module's `build/libs/` directory.

## Project Layout

```text
core/             Pure Java engine: config, signatures, evaluation, profiles
fabric-1.20.1/    Fabric 1.20.1 adapter, legacy channel networking
fabric-1.21.1/    Fabric 1.21.1 adapter, CustomPayload networking
forge-1.20.1/     MinecraftForge 1.20.1 adapter
neoforge-1.21.1/  NeoForge 1.21.1 adapter
fabric-1.21.8/    Fabric 1.21.8 adapter, CustomPayload networking
neoforge-1.21.8/  NeoForge 1.21.8 adapter
fabric-1.21.11/   Fabric 1.21.11 adapter, CustomPayload networking
neoforge-1.21.11/ NeoForge 1.21.11 adapter
fabric-26.1.2/    Fabric 26.1.2 adapter, CustomPayload networking
neoforge-26.1.2/  NeoForge 26.1.2 adapter
fabric-26.3/      Fabric 26.3 adapter, CustomPayload networking
neoforge-26.3/    NeoForge 26.3 adapter
```

The bundled signature list lives inside the jar. Developers edit `core/src/main/resources/signatures.json` and rebuild; admins use `detection.banned_mods`, `allow_overrides` and presets in `config/fiw-mods-api/config.json`. An admin file at `config/fiw-mods-api/signatures.json` is not loaded. Current companions supply ids and packages, with exact/dot-boundary package matching; mixin/entrypoint lists are empty. See both language guides for collection limits.

## What data is collected

The server receives mod ids/versions/SHA-256 hashes/package markers and active **and inactive** resource pack ids/names/hashes/status. Profiles in `config/fiw-mods-api/profiles/<uuid>.json` persist UUID/name, visits, mod ids/versions, packs and change/detection history. Mod hashes and package markers are not saved in profiles; whitelist snapshots save mod hashes in `config.json`. Logs can contain detections and changes. Profiling and pack auditing are configurable; detection timestamps can still be saved for escalation. `profiling.retention_days` deletes profiles of players not seen for that many days (0, the default, keeps them forever). Both full guides explain storage and controls. Config and profiles are written to a temporary file first and then swapped in; storage that can't swap atomically falls back to a normal replace.

## License

[Fiw AntiCheat License (Attribution, Non-Commercial)](LICENSE). You are free to
use, modify, fork, and redistribute it — including modified builds — as long as
you give clear, visible credit to the original creator (**Fi3w0**) with a link
back and keep existing notices intact. You **may not sell it** or any fork
without written permission (running it on a server, even a monetized one, is
fine). Fi3w0 retains authorship of the original work.

Contact: Discord `fi3w0`.
