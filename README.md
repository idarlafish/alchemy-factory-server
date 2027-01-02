# alchemy-factory-server

Docker image for an [Alchemy Factory](https://store.steampowered.com/app/3669570/) dedicated server.

The server is Windows-only and marked experimental upstream, so it runs under
[Proton-GE](https://github.com/GloriousEggroll/proton-ge-custom). `linux/amd64` only.

## Quick start

```yaml
services:
  alchemy-factory:
    image: idarlafish/alchemy-factory-server:latest
    restart: unless-stopped
    environment:
      ADMIN_PASSWORD: change-me
      SERVER_PASSWORD: join-password
    volumes:
      - ./data:/data
```

`mkdir data` first. The container starts as root, chowns `/data` to `PUID`:`PGID`
(default `1000:1000`) and drops to that user, so host ownership is handled for you.
For Kubernetes see [examples/kubernetes.yaml](examples/kubernetes.yaml).

First start downloads ~650 MB of game files before the server boots; later starts are quick.

Share the **join code** with players:

```bash
docker compose exec alchemy-factory joincode
```

It is also on stdout: `docker compose logs | grep "join code"`.

Become admin in chat with `/admin <ADMIN_PASSWORD>`, then `/help`.

See [docs/troubleshooting.md](docs/troubleshooting.md) when something breaks.

## Server settings

Merged into the server's own `ServerConfig.ini` on every start, in place.

| Variable | | |
|---|---|---|
| `SERVER_PASSWORD` | | join password |
| `ADMIN_PASSWORD` | | enables `/admin` |
| `SERVER_NAME` | | |
| `SERVER_PUBLIC` | | list in the public server browser |
| `SERVER_RELAY` | `1` | route via Steam; no inbound ports needed. `0` needs 9877/udp and 9878/udp published |
| `SERVER_LAN` | | LAN only |
| `SERVER_PORT` | `9877` | game port (UDP) |
| `QUERY_PORT` | `9878` | Steam query port (UDP) |
| `MAX_PLAYERS` | | |
| `CFG_<key>` | | any key verbatim, overrides the above |

The [official guide](https://steamcommunity.com/sharedfiles/filedetails/?id=3797831446)
documents only `server_lan`, `server_relay` and `server_public`; the rest are
best-effort aliases. `CFG_<key>` works for keys added after this image shipped.

## Runtime

| Variable | Default | |
|---|---|---|
| `AUTO_RESTART` | `1` | daily restart — this is also how Steam patches are picked up |
| `AUTO_RESTART_AT` | `04:00` | container `TZ` |
| `SKIP_UPDATE` | `0` | `1` pins the installed build |
| `MAX_RESTARTS` | `5` | consecutive failures before giving up; `0` = unlimited |
| `HEALTHY_AFTER` | `300` | uptime in seconds that resets the failure counter |
| `RESTART_DELAY` | `10` | seconds between attempts |
| `PUID` · `PGID` | `1000` | uid/gid the server runs as; `/data` is chowned to match |
| `STDOUT_LOG` | `1` | stream `[ServerConfig]` log lines to stdout; `0` disables |
| `EXTRA_ARGS` · `TZ` | | |

Without the daily restart, a Steam patch leaves clients rejected on a version mismatch.

## Data

`/data/server` holds the install, saves and config; `/data/proton` and `/data/steam`
hold Proton and SteamCMD state.

Saves are at `/data/server/AlchemyFactory/Saved/SaveGames`. The install is about
750 MB before saves.

The game has no RCON, query protocol or REST API. **It does not save on shutdown** — a
restart loses progress since the last autosave, and backups are crash-consistent.

## Tags

| | |
|---|---|
| `latest`, `X.Y.Z` | releases, from a `v*` git tag |
| `dev` | latest `main`, moves often |
| `pr-<number>` | label a PR `build-image` and approve, to test before merge |
| `sha-<short>` | immutable, for pinning |

## License

Apache-2.0. Not affiliated with the developers of Alchemy Factory.
