# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

_(no unreleased changes yet)_

## [3.0.6] - 2026-12-19

### Security

- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:6b645a37f49b…` to `sha256:19f8c410eb39…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:a58e0deb74f7…` to `sha256:ecbbbb045309…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.4` was rebuilt upstream**; the pin moved from `sha256:96cdc543cdb9…` to `sha256:044e69b7758f…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [3.0.5] - 2026-12-18

### Security

- **`traefik:3.8` was rebuilt upstream**; the pin moved from `sha256:941d9c397e4e…` to `sha256:1701c98c915d…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.4` was rebuilt upstream**; the pin moved from `sha256:44580008a8e3…` to `sha256:96cdc543cdb9…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [3.0.4] - 2026-12-17

### Security

- **`traefik:3.8` was rebuilt upstream**; the pin moved from `sha256:dfa0119fead6…` to `sha256:941d9c397e4e…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:07abc3f43c93…` to `sha256:a58e0deb74f7…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [3.0.3] - 2026-12-11

### Changed

- **`nextcloud:35.0.3` moved to `nextcloud:35.0.4`.** The freshness check reported the lag; the deploy job booted the stack on the new image before this landed.

## [3.0.2] - 2026-12-11

### Security

- **`traefik:3.8` was rebuilt upstream**; the pin moved from `sha256:e7db1d52872c…` to `sha256:dfa0119fead6…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [3.0.1] - 2026-12-09

### Security

- **`traefik:3.8` was rebuilt upstream**; the pin moved from `sha256:00c9734983e7…` to `sha256:e7db1d52872c…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

### Fixed

- **ShellCheck 0.12.0 no longer fails this template's CI.** The test scripts had `grep -q` at the end of a pipe under `pipefail`. `grep -q` quits at the first match, the producer can then die of SIGPIPE, and the pipeline's exit code becomes a race: a check could fail or pass by timing. They now read the whole stream (`grep PATTERN >/dev/null`), which keeps the same meaning without the race (ShellCheck SC2337). The lint job runs ShellCheck 0.12.0 pinned by digest instead of `:stable`, so a new ShellCheck arrives as a refresh on a branch and not as a red main.

## [3.0.0] - 2026-12-02

### Before upgrading

- **Three services and their volumes are gone: a PostgreSQL, a Redis and a RabbitMQ that ONLYOFFICE Docs never used.** That is the one disruption of this major, and `update.sh` will not cross it on its own: run `./update.sh --allow-major` after reading this. It runs `docker compose up -d --remove-orphans`, which stops and removes the three containers (with a plain `git pull`, add `--remove-orphans` yourself). Their three volumes stay on disk, unused, until you remove them. Nothing in them is ONLYOFFICE's (see below), so there is nothing to back up for this change and nothing to copy out:

  ```bash
  docker volume ls -q | grep -E '_(onlyoffice-document-postgres|redis-onlyoffice-document-data|rabbitmq-onlyoffice-document-data)$'
  docker volume rm $(docker volume ls -q | grep -E '_(onlyoffice-document-postgres|redis-onlyoffice-document-data|rabbitmq-onlyoffice-document-data)$')
  ```

  The first command lists what the second removes: three names, each starting with your compose project name. Nextcloud's own PostgreSQL and Redis, its data, and every ONLYOFFICE volume (data, log, cache, public files, fonts) are untouched, and so are `.env`, the hostnames and the JWT secret. `RABBITMQ_USER`, `RABBITMQ_PASSWORD`, `ONLYOFFICE_DOCUMENT_DB_*` and the `*_IMAGE_VERSION` and resource variables of the three services are no longer read; delete them from `.env` when you like, nothing complains if you do not. Recreating the document server container ends whatever editing sessions it keeps in memory, as it always did here: the services that went never held one.
- **Going back** is a checkout of v2.3.0 and `docker compose up -d`; the three services start empty again, as they always were.
- **If you run a commercial ONLYOFFICE edition** (`onlyoffice/documentserver-de` or `-ee`) through `ONLYOFFICE_DOCUMENT_IMAGE_TAG`, those can use a database, a broker and a cache, and this stack no longer provides any. Start from ONLYOFFICE's own `docker-compose.developer.yml` or `docker-compose.enterprise.yml` for that.

### Removed

- **The ONLYOFFICE PostgreSQL, Redis and RabbitMQ**, with their image pins, volumes, resource and stop-grace variables, secrets in `.env.example`, and the `DB_*`, `REDIS_SERVER_*` and `AMQP_*` settings that fed them to the document server. This reverses what v2.3.0 said it would keep; the RabbitMQ 4.3 to 4.4 move and its CI job in v2.3.0 went with the broker, and that release's notes keep the evidence.

### Added

- **`tests/e2e-document-server-standalone.sh`, run in CI after the connector check.** It checks that the image is the Community edition (`PRODUCT_EDITION` empty), that no `DB_*`, `REDIS_SERVER_*` or `AMQP_*` variable reaches the running container (names only, never values), and that a recreate keeps a marker on the named cache volume and drops one outside any volume. Each check was made to fail on purpose before it was trusted: the old variable names back in an override (it names `AMQP_TYPE DB_HOST AMQP_URI`), and a commercial `PRODUCT_EDITION` (`-de`); the marker outside a volume is the plant for the third, and the first check also proves itself on a container started with the names planted. The connector check, a signed request and a conversion through the document server, then runs again on the recreated container. A further step runs this release's own upgrade notes: it starts the three services from v2.3.0's compose file, as a host still on v2.3.0 has them, requires `up -d --remove-orphans` to remove all three, and requires the first command above to name their three volumes and the second to remove them.

### Why

- **ONLYOFFICE Docs 10.0 Community runs on its own.** The 10.0.0 image's start script sets the availability of a database, a broker and a cache from whether `PRODUCT_EDITION` is non-empty, and the Community image sets none. ONLYOFFICE's README lists `DB_*`, `REDIS_SERVER_*` and `AMQP_*` under "Enterprise and Developer Edition Parameters", and its Community compose file has a single service. The variable names did not change; the Community image does not read them. Measured on this stack at v2.3.0: the document server's database had no table and no session, the Redis no key, and the broker no connection and no queue after the connector's conversion had gone through, while the healthcheck was true throughout. Measured on the image alone, with no database, broker or cache anywhere: the healthcheck is true, the processes are nginx, supervisord and `docservice`, there is no database file, and the log says "memory runtime detected - embedded converter runs inside DocService". Nothing is embedded in the container either; there is no PostgreSQL or RabbitMQ in it. A healthcheck cannot tell "connected" from "not asking", and the connector check converts a file either way, so nothing in CI looked at what the three services held until the RabbitMQ move did.

### Fixed

- **The command-line check no longer fails on a Redis that is only starting.** CI watches every process's command line for the Redis password. Redis overwrites its own arguments a moment after it starts, and that moment is one process under three names (the image's entrypoint script, `setpriv`, then `redis-server`, each an `exec` of the one before, the same pid with the same arguments). The check excused only the last name, so a read that landed on the first two failed the run, now and then. It now recognises the process by the program its arguments ask for, still only when it is under two seconds old; an older one, or any process that is not starting `redis-server`, fails as before. Found by reading the failing run, not by raising a timeout.

### Changed

- **Traefik 3.7 moved to 3.8.** Traefik 3.7 left support on 2026-11-23; 3.8.0 is the supported line. The pin moved from `3.7` to `3.8@sha256:00c9734983e7…` (the multi-arch index digest, checked against Docker Hub). Nothing in this template's Traefik configuration is on the 3.8 migration list: the changes are to the Kubernetes Gateway API and Ingress-NGINX providers, wildcard ACME hosts, BasicAuth passwords over 1024 bytes and path-sanitising edge cases. Deployment Verification runs the stack on it.

## [2.3.0] - 2026-12-02

### Changed

- **RabbitMQ 4.3 moved to 4.4.** 4.4.0 shipped on 2026-10-20 and its first patch release, 4.4.1, on 2026-11-16. This template moves a data service to a new minor line on the first patch release, not on the .0, and 4.3 is supported only until 2027-01-31 (4.4 until 2027-07-31). The breaking changes in upstream's 4.4.0 notes concern OAuth 2 discovery, one management endpoint and message headers written by RabbitMQ 3.13 and earlier; this stack configures no OAuth 2 and calls no management endpoint. The image also moves its Erlang/OTP from 27 to 29 and its base from Ubuntu 24.04 to 26.04, read from the two images (4.3.8 and 4.4.1). Pinned as `4.4-management@sha256:d7494945…`, an index that carries linux/amd64, checked against the registry. `git pull` and `docker compose up -d` is the whole upgrade.

  **What the test found that the compose file does not say.** Two things, both measured.

  **ONLYOFFICE Docs 10.0 does not use this broker.** The Community image's start script sets RabbitMQ, Redis and database availability to false unless a commercial `PRODUCT_EDITION` is set, and the Community image sets none; the document server logs "memory runtime detected - embedded converter runs inside DocService". In the running stack, after the connector check's conversion had gone through, the broker had 0 connections and 0 queues (CI, and the same locally), and the document server's database had no session and no table (locally). So the broker, and the PostgreSQL beside it, sit idle under Docs 10.0. They stay in this release; taking services out is a decision for a release of its own.

  **A recreated broker is a new node.** RabbitMQ keeps its data under the node name, which is the container's hostname, and a container without a fixed one gets a new hostname every time it is created. The broker here has none, so every recreate, an image refresh included, starts a new node beside the old data directory and never reads it (measured: two containers on one volume, two node directories). So no old data was ever carried across an upgrade, and this is true of every earlier release too. The old directories stay in the volume, about a quarter of a megabyte each (measured on 4.4.1). I did not pin a hostname in this release. It would make the broker keep its state across upgrades, and RabbitMQ then asks for something in return: a minor upgrade leaves the new release's feature flags disabled (4.4 leaves `rabbitmq_4.4.0`), and a later minor can require them enabled, as 4.3 requires 4.2's. That is a decision for a release of its own.

  **Going back.** The previous release starts a fresh 4.3 node (measured: 4.3.8 started on a volume 4.4.1 had written, under a new hostname). If you set a fixed hostname yourself in an override, going back is not possible on that directory: 4.4 writes a new message-store file format that upstream says 4.3 cannot read, and 4.3.8 on a directory 4.4.1 had written, under the same node name, did not report running in 3 minutes. Remove the broker's volume or restore it.

### Added

- **CI shows a RabbitMQ data directory written by 4.3 starting under 4.4.** `tests/e2e-rabbitmq-upgrade.sh`, a job of its own: the newest 4.3 (4.3.8) writes a durable queue with a small and a 16 KiB persistent message on a throwaway volume and stops cleanly; the pinned 4.4 image starts on the same volume under the same node name and has to return both messages byte for byte, in the same node directories (it read the old data, it did not start beside it); a third message and a restart show a store holding files of both formats starting again. Each check was made to fail once on purpose before it was trusted: a different node name, a starting image on the pinned line itself, and a starting image of the wrong line. The deploy job also asks the broker in the stack, which the upgrade drill replaced, which line it runs.

## [2.2.27] - 2026-11-27

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:bd0c7c94bca9…` to `sha256:2831d9a97da9…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:2e3eb11462c4…` to `sha256:6b645a37f49b…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:3950ad7c3148…` to `sha256:07abc3f43c93…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:2e3eb11462c4…` to `sha256:6b645a37f49b…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:3950ad7c3148…` to `sha256:07abc3f43c93…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.3` was rebuilt upstream**; the pin moved from `sha256:f22d1dd63844…` to `sha256:f44180601f18…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.26] - 2026-11-24

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:b7b1b31e6440…` to `sha256:649c6476d4c4…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.25] - 2026-11-21

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:fd4626e7c8ff…` to `sha256:bd0c7c94bca9…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.3` was rebuilt upstream**; the pin moved from `sha256:8a7a65b8bae8…` to `sha256:f22d1dd63844…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.24] - 2026-11-19

### Security

- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:63e83b5a3dc3…` to `sha256:3950ad7c3148…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:63e83b5a3dc3…` to `sha256:3950ad7c3148…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.23] - 2026-11-19

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:8e913a7748f8…` to `sha256:fd4626e7c8ff…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.22] - 2026-11-14

### Changed

- **`nextcloud:35.0.2` moved to `nextcloud:35.0.3`.** The freshness check reported the lag; the deploy job booted the stack on the new image before this landed.

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:c1ea95f3b3ea…` to `sha256:b7b1b31e6440…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.21] - 2026-11-14

### Fixed

- **Nextcloud's Redis health check was green with any password.** `redis-cli ping` exits 0 on an error reply, so against `requirepass` the check passed with no password (NOAUTH) and with a wrong one (WRONGPASS), measured on redis 7.4.11. It now takes the password from `REDISCLI_AUTH`, never from its arguments, and passes only on PONG. CI plants a wrong password and waits for Docker to mark Redis unhealthy, and watches every process's command line for the password through the whole run.

## [2.2.20] - 2026-11-13

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:6e51f8f18e05…` to `sha256:8e913a7748f8…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:f9a7b9ebf6f5…` to `sha256:63e83b5a3dc3…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:f9a7b9ebf6f5…` to `sha256:63e83b5a3dc3…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.19] - 2026-11-12

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:f4bb143d1135…` to `sha256:c1ea95f3b3ea…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

### Fixed

- **An index pushed again over the same build is no longer reported as drift.** The daily pin check compared each pin with the digest the tag's index has now and failed on any difference, so a publisher re-pushing the index over the very same images (a platform added, an attestation rewritten) turned it red for an image nobody rebuilt, and no pin would ever move to turn it green. It now also compares the linux/amd64 build under both digests, the one CI runs and proves: the same build passes with a notice naming both digests, a new build fails as drift exactly as before, and a build that cannot be read still fails.

## [2.2.18] - 2026-11-08

### Security

- **The restore scripts keep the database password off every command line.** After a restore, `align_nextcloud_account` gave the database account config.php's password with `psql -v p=<password>` inside the backups container: the value was in psql's arguments, and the host's `ps` shows those for every container. psql now reads it from its own environment with `\getenv` (psql 15 and later; the backups container runs the postgres image's psql). The database host reaches `docker exec` by name as well (`-e PGHOST`), not as `-e PGHOST=value`. Fleet conformance flagged the second, now that it checks any value expanded into `-e NAME=`; the first was found reading the same function.

## [2.2.17] - 2026-11-07

### Security

- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:933463a6c8eb…` to `sha256:f9a7b9ebf6f5…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:933463a6c8eb…` to `sha256:f9a7b9ebf6f5…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.16] - 2026-11-06

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:92627e6a99f7…` to `sha256:f4bb143d1135…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.15] - 2026-11-06

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:68ae5fe5b64c…` to `sha256:92627e6a99f7…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:57ef13427eb5…` to `sha256:d88929dc8386…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.14] - 2026-11-06

### Security

- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:b6b6e3dc0c09…` to `sha256:2e3eb11462c4…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:5db6dac2ef5d…` to `sha256:933463a6c8eb…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:b6b6e3dc0c09…` to `sha256:2e3eb11462c4…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:5db6dac2ef5d…` to `sha256:933463a6c8eb…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:6b015097ca6c…` to `sha256:57ef13427eb5…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.13] - 2026-11-05

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:e9338a01a433…` to `sha256:68ae5fe5b64c…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:1cc652597e8d…` to `sha256:6e51f8f18e05…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:e0b1a2af52c8…` to `sha256:6b015097ca6c…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

### Fixed

- **The backup tests wait for a whole cycle.** They gave a backup cycle 60 s beyond the interval. Here a cycle also archives the application data and reads it back, which took 80 s on 2026-11-04, so two tests missed the backup they were waiting for. The wait is now the interval plus 180 s. CI only.
- **The connector check no longer fails the run on its first cold attempt.** Run the moment the settings are written, it failed 9 of 61 runs in October 2026, always as a 403 on Docs' download from Nextcloud, and passed on a rerun of the same commit. That flake made the fleet revert a good Traefik digest refresh on 2026-11-03. The first failure is now printed with Docs' and Nextcloud's logs and kept as a warning, and the check is asked once more a minute later. A second failure still fails the run. CI only; nothing a deployment runs has changed.

## [2.2.12] - 2026-11-01

### Security

- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:1beaa3084eee…` to `sha256:5db6dac2ef5d…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:1beaa3084eee…` to `sha256:5db6dac2ef5d…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.11] - 2026-10-31

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:1336e85aaed2…` to `sha256:e9338a01a433…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.10] - 2026-10-29

### Security

- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:6f514aae04ad…` to `sha256:e0b1a2af52c8…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.9] - 2026-10-28

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:b2a500da621a…` to `sha256:1cc652597e8d…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:bd28fff4b665…` to `sha256:b6b6e3dc0c09…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:9e2cf6287f25…` to `sha256:1beaa3084eee…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:bd28fff4b665…` to `sha256:b6b6e3dc0c09…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:9e2cf6287f25…` to `sha256:1beaa3084eee…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:0347adaf2fa4…` to `sha256:6f514aae04ad…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.8] - 2026-10-28

### Security

- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:89af7ee7a96f…` to `sha256:0347adaf2fa4…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.7] - 2026-10-27

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:c8a121e4bb13…` to `sha256:1336e85aaed2…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:84352fa7b36f…` to `sha256:b2a500da621a…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:44960b3100c4…` to `sha256:bd28fff4b665…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:44960b3100c4…` to `sha256:bd28fff4b665…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.6] - 2026-10-24

### Security

- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:301e07b7f661…` to `sha256:89af7ee7a96f…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.5] - 2026-10-23

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:0f6150202bc1…` to `sha256:c8a121e4bb13…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:54cb013d76cd…` to `sha256:84352fa7b36f…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:4fa24486b8bc…` to `sha256:44960b3100c4…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:ca0bd484cb98…` to `sha256:9e2cf6287f25…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:4fa24486b8bc…` to `sha256:44960b3100c4…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:ca0bd484cb98…` to `sha256:9e2cf6287f25…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:a588aa535370…` to `sha256:301e07b7f661…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.4] - 2026-10-18

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:b575d00b4e30…` to `sha256:54cb013d76cd…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:b8aabb4fd607…` to `sha256:a588aa535370…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.3] - 2026-10-16

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:1daf7eb7aa88…` to `sha256:0f6150202bc1…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:8d0592c8f13b…` to `sha256:b575d00b4e30…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.2` was rebuilt upstream**; the pin moved from `sha256:04beab7530a8…` to `sha256:b8aabb4fd607…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.2] - 2026-10-16

### Changed

- **`nextcloud:35.0.1` moved to `nextcloud:35.0.2`.** The freshness check reported the lag; the deploy job booted the stack on the new image before this landed.

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:575fa15b1350…` to `sha256:1daf7eb7aa88…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.1] - 2026-10-15

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:8dd6e3570dda…` to `sha256:8d0592c8f13b…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.2.0] - 2026-10-13

### Added

- **CI connects Nextcloud to ONLYOFFICE Docs and runs the connector's own check.** It installs the ONLYOFFICE app, sets the addresses and the JWT secret the way the README tells a person to, and runs `occ onlyoffice:documentserver --check`: a signed request to the document server's command endpoint, then a conversion in which Docs fetches a file from Nextcloud. Until now CI proved each service answered on its own, and the README's checklist left the conversation between them to whoever opened the first document.

### Changed

- **ONLYOFFICE Docs 9.4.0 moved to 10.0.0.** A major release whose changelog carries a long list of security fixes, among them co-editing session hijacking and server-side request forgery through WOPI, path traversal, and memory corruption in the document parsers. Nextcloud's ONLYOFFICE connector (10.2.1) passed its own check against 10.0.0 in CI: a signed command to the document server and a conversion in which the document server fetches from Nextcloud. Upstream also changed behaviour that this template's default path does not use: `/converter`, `/docbuilder` and `/command` no longer accept a token from the editor configuration, WOPI needs explicit `ipfilter` rules, and `runtime.json` now changes only the logging level. If anything other than the Nextcloud connector calls the document server directly, read the 10.0.0 changelog before upgrading.

## [2.1.8] - 2026-10-11

### Added

- **CI fails on an anonymous volume.** A `VOLUME` an image declares and no mount covers becomes an anonymous volume: never backed up, and replaced by an empty one on `down`/`up`. The deployment verification now inspects every container it starts and fails on one, unless `.github/anonymous-volumes` lists it with the reason. GLPI's data lived in exactly such a volume from 2026-08-31 to 2026-10-11.

### Fixed

- **Custom fonts get a named volume.** The ONLYOFFICE image declares `/usr/share/fonts/truetype/custom` as a volume of its own, so the `onlyoffice-document-fonts` mount on `/usr/share/fonts` never covered it: it was an anonymous volume, and fonts added there, where ONLYOFFICE's documentation says to put them, were gone after a `down`/`up`. It is now `onlyoffice-document-custom-fonts`. Fonts added before this release are still in the old anonymous volume; `docker volume ls -f dangling=true` lists it, and they can be copied across before running `documentserver-generate-allfonts.sh`. The new anonymous-volume check in CI found it on its first run.

### Security

- **`nextcloud:35.0.1` was rebuilt upstream**; the pin moved from `sha256:f4e0ee28ac9e…` to `sha256:8f2f0e93aca5…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.1.7] - 2026-10-09

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:b588cb566045…` to `sha256:575fa15b1350…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.1.6] - 2026-10-08

### Security

- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:65b16a8b326e…` to `sha256:ca0bd484cb98…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:65b16a8b326e…` to `sha256:ca0bd484cb98…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.1.5] - 2026-10-07

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:24841fe2de73…` to `sha256:b588cb566045…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.1` was rebuilt upstream**; the pin moved from `sha256:4ba2af4695e1…` to `sha256:f4e0ee28ac9e…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.1.4] - 2026-10-06

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:1d7dfbe6c30e…` to `sha256:8dd6e3570dda…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:c6eabf748fc7…` to `sha256:4fa24486b8bc…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:1a6ab3f5345e…` to `sha256:65b16a8b326e…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:c6eabf748fc7…` to `sha256:4fa24486b8bc…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:1a6ab3f5345e…` to `sha256:65b16a8b326e…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.1` was rebuilt upstream**; the pin moved from `sha256:b1ae671e9815…` to `sha256:4ba2af4695e1…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

### Fixed

- **`update.sh` no longer stops without a word when a release adds a variable and no compose file requires one.** The search for `${VAR:?}` came back empty, and under `pipefail` that empty result ended the script with status 1 right after it listed the new variables.
- **`update.sh` stops on a `.env` it cannot read, before the checkout.** It used to fall through: every new required variable read as "not set", or, with none, the tree moved to the new tag and `docker compose up` failed on the permission. Now it names the file, its owner and mode, and changes nothing.

## [2.1.3] - 2026-10-02

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:6ec83ef56205…` to `sha256:1d7dfbe6c30e…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.1.2] - 2026-10-01

### Security

- **`nextcloud:35.0.1` was rebuilt upstream**; the pin moved from `sha256:276547e033df…` to `sha256:b1ae671e9815…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.1.1] - 2026-09-30

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:ddc75301edf5…` to `sha256:6ec83ef56205…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.1.0] - 2026-09-26

### Added

- **Traefik's timeouts on the HTTPS entry point can be set from `.env`.**
  `TRAEFIK_READ_TIMEOUT`, `TRAEFIK_WRITE_TIMEOUT` and `TRAEFIK_IDLE_TIMEOUT`
  default to Traefik's own values (60s, 0s, 180s), so nothing changes unless
  you set them. Traefik reads its static configuration from one source, here
  the command in the compose file, and an override file can only replace that
  command whole; a variable is the way to tune it and keep taking updates.
  The same change was asked for in the [Keycloak template](https://github.com/heyvaldemar/keycloak-traefik-letsencrypt-docker-compose), and every template in the fleet gets it at once.

## [2.0.8] - 2026-09-25

### Changed

- **`nextcloud:35.0.0` moved to `nextcloud:35.0.1`.** The freshness check reported the lag; the deploy job booted the stack on the new image before this landed.

### Security

- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:a3b7f434b2dc…` to `sha256:1a6ab3f5345e…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:a3b7f434b2dc…` to `sha256:1a6ab3f5345e…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.0.7] - 2026-09-23

### Fixed

- **A restore onto a new server brought Nextcloud back unable to reach its own database.** The installer creates a dedicated database account (`oc_<admin>`) with a random password and writes it into `config.php`; `pg_dump` saves the data, not the server's accounts. On a rebuilt host the empty stack's installer creates that account again with a different password, the restore brings back the old `config.php`, and every request answers 500 with `password authentication failed for user "oc_admin"`. Restores on the same host never showed it, because there the account already had the right password; a weekly restore onto a machine that had never run the stack did. Both restore scripts now bring the database in line with `config.php` after they run, as the installer would: the account exists, takes the password `config.php` holds, and owns the database.

## [2.0.6] - 2026-09-23

### Fixed

- **The restore scripts had never been run by CI, and could not have been.**
  They carried the database name, user and backup directory as literals, found
  their containers with a name filter that misses them under any `-p` but the
  default. The data restore ran `docker exec -it`, which refuses to start
  without a terminal, and cleared the directory with `rm -rf dir/*`, which
  leaves every dotfile of the newer state in place. Both scripts now take every
  path, name and credential from the running backups container, accept the
  backup file name as an argument, stop the application while they work and
  start it again whatever happens, and CI runs them: a marker written after a
  backup must be gone once that backup is restored, for the database and for
  the application data.

## [2.0.5] - 2026-09-23

### Fixed

- **Background jobs stopped after a host reboot.** The `nextcloud-cron` sidecar had no restart policy, so after a reboot or a crash the web interface came back and the cron runner did not: file scans, cleanup and notifications stopped without an error anywhere. It now restarts like every other service.

### Changed

- **The freshness check has its own workflow, Pin Freshness.** It ran inside Deployment Verification, whose badge is the one at the top of this README. Across the fleet, nine red runs in ten were a pin one version behind - which the fleet's triage moves within the day - and a reader cannot tell that from a stack that does not boot. The badge now says whether the stack boots. The job itself is unchanged.

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:a7faa436fbb8…` to `sha256:ddc75301edf5…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.0.4] - 2026-09-21

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:1c32e7c36820…` to `sha256:24841fe2de73…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.0.3] - 2026-09-20

### Security

- **`nextcloud:35.0.0` was rebuilt upstream**; the pin moved from `sha256:c341e809df59…` to `sha256:23c101539e29…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.0.2] - 2026-09-19

### Security

- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:71da9275c5f3…` to `sha256:c6eabf748fc7…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:f1c3376c26f2…` to `sha256:a3b7f434b2dc…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`redis:7.4` was rebuilt upstream**; the pin moved from `sha256:71da9275c5f3…` to `sha256:c6eabf748fc7…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`postgres:16` was rebuilt upstream**; the pin moved from `sha256:f1c3376c26f2…` to `sha256:a3b7f434b2dc…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.0` was rebuilt upstream**; the pin moved from `sha256:3e9f6eaa5dc8…` to `sha256:c341e809df59…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.0.1] - 2026-09-18

### Security

- **`traefik:3.7` was rebuilt upstream**; the pin moved from `sha256:f86a2cab1b5c…` to `sha256:1c32e7c36820…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:612ebf172397…` to `sha256:a7faa436fbb8…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:35.0.0` was rebuilt upstream**; the pin moved from `sha256:901b85afe28d…` to `sha256:3e9f6eaa5dc8…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [2.0.0] - 2026-09-17

### Changed

- **Nextcloud 35.** A major upstream release, and a one-way one.

  **First boot of the new image runs `occ upgrade` on the database, and there
  is no path back to 34 once it completes.** That is the whole of the
  disruption, and it is why this is a major here rather than a minor. The
  `backups` service in this stack takes the database and data volumes; confirm
  a recent one exists before pulling this on a live deployment, because that
  backup is the only way back.

  What was checked rather than assumed: Nextcloud's own system requirements for
  35 list PostgreSQL 14 through 18, so the `postgres:16` this template pins is
  inside the supported window and does not move. PHP lives inside the official
  image and is not this template's concern. 34 to 35 is one major step, which
  is the only kind of step Nextcloud supports. The upstream review could not
  read release notes for the range and said so rather than guessing; the deploy
  job booted the stack on `nextcloud:35.0.0` and answered over HTTPS before
  this landed.

  After the upgrade, Settings → Administration → Overview may ask for
  `occ db:add-missing-indices` or `occ maintenance:repair`. Run what it asks
  for.

  The ONLYOFFICE connector app's compatibility with Nextcloud 35 was not
  covered by any note the review could read, and the deploy job does not open
  a document. Check document editing once after the upgrade.

## [1.7.4] - 2026-09-16

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:57bddb6fbc34…` to `sha256:612ebf172397…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.
- **`nextcloud:34.0.4` was rebuilt upstream**; the pin moved from `sha256:de4ad9389386…` to `sha256:fca405153f43…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.3] - 2026-09-12

### Changed

- **`nextcloud:34.0.3` moved to `nextcloud:34.0.4`.** The freshness check reported the lag; the deploy job booted the stack on the new image before this landed.

## [1.7.2] - 2026-09-10

### Fixed

- **The archive is read back before it is called a backup.** The library
  tarball was renamed into place on tar's exit code alone. That code has never
  been a statement about whether the file it produced opens, and the gap is not
  theoretical: an archive truncated after tar had already exited still carries
  exit status 0, and the old condition promoted it, logged `Data backup OK`, and
  pruned older archives around it. Measured on a bench in the image this sidecar
  actually runs — a good archive passes, a blocked destination is refused by
  either condition, and a truncated one is caught only by the read-back.

  One `tar -tzf` between the write and the rename now decides it. The database
  dump is untouched: it is written as `pg_dump | gzip` under `set -o pipefail`,
  where a failure at either end of the pipe already fails the pipeline and
  nothing is renamed.

  Found by a new rule in [fleet-ops](https://github.com/heyvaldemar/fleet-ops)
  that asserts this property across every repository, written after one loop
  turned out to be missing it. Eighteen were.

## [1.7.1] - 2026-09-10

### Security

- **`rabbitmq:4.3-management` was rebuilt upstream**; the pin moved from `sha256:ffd1b50c522a…` to `sha256:57bddb6fbc34…`. Same version, same tag, a rebuilt base image — the usual shape of a security fix in a base layer.

## [1.7.0] - 2026-09-07

### Added

- **`update.sh`: move between release tags on purpose.** It updates to the latest release (a combination this repository's CI has booted and smoke-tested), refuses to cross a major version unattended, refuses to run over local changes, and names any new required variable before anything has moved. `--dry-run` says what would happen.

h is exactly the kind of repush this job exists to catch. Both
  are current as of today, which is luck rather than a result.

### Changed

- **The job enumerates the pins out of the compose file instead of naming
  them.** A pin that exists is a pin that is watched, and a list cannot fall
  behind the file it describes. An image built from source is skipped rather
  than looked up under a name no registry serves.

## [1.6.0] - 2026-09-04

### Fixed

- **A backup interrupted halfway no longer looks like a good one.** The loop
  already renamed a failed dump to `.failed` so nothing would restore from it,
  but that rename only runs if the shell lives long enough to reach it. Stop
  the container mid-dump and it does not: the truncated file keeps the name a
  finished backup would have, and it is the newest one, which is exactly what
  the restore script and the end-to-end test pick. Every backup is now written
  to `<name>.partial` and renamed only after the dump succeeds, so the real
  name never exists unless the file behind it is complete. Verified by killing
  a dump in flight: before, the restore path selected a file that failed
  `gzip -t`; after, it finds nothing to select.

## [1.5.0] - 2026-09-04

### Added

- **A shutdown grace period for PostgreSQL and Redis.** Docker stops a container with
  SIGTERM and ten seconds, then SIGKILL. That default is not always enough:
  PostgreSQL has a checkpoint to write, MariaDB has InnoDB to flush, and Redis
  saves its dataset on the way out. Killed halfway, the next start does crash
  recovery, and a Redis holding another application's file locks leaves them
  behind for a person to clear by hand. Sixty seconds now, overridable per
  service with `<PREFIX>_STOP_GRACE_PERIOD` in `.env`. The backup sidecar is
  deliberately left alone: its failure mode is a truncated dump file, which a
  longer grace period does not fix.

## [1.4.1] - 2026-09-04

### Changed

- `rabbitmq:4.3-management` re-pinned to the digest upstream publishes today. Found by the daily freshness check.

## [1.4.0] - 2026-09-03

### Added

- **Per-image version overrides.** Every pin in the `x-images` block is
  now `${<PREFIX>_IMAGE_TAG:-repo:${<PREFIX>_IMAGE_VERSION:-tag@sha256:digest}}`.
  Set `<PREFIX>_IMAGE_VERSION` in `.env` to run a different version of one
  image while every other pin stays as tested (Compose pulls that tag
  without a digest), or `<PREFIX>_IMAGE_TAG` to replace the whole
  reference as before. A deployment that sets neither is unchanged. The
  freshness job, the Trivy matrix and the fleet digest automation resolve
  the nested default before reading a pin. Needs Docker Compose v2.5 or
  newer (2022): v2.0 to v2.4 leave the inner `${...}` unexpanded and
  `docker compose up` fails with an invalid reference instead of
  deploying something unexpected.

### Changed

- `nextcloud:34.0.3` re-pinned to the digest upstream now publishes for that tag (a rebuild, same version).
- `rabbitmq:4.3-management` re-pinned to the digest upstream now publishes for that tag.

## [1.3.0] - 2026-09-02

### Security

- **Container hardening.** Every service runs with
  `security_opt: no-new-privileges:true` (no privilege escalation via
  setuid binaries even if a process escapes its initial capability
  set). Infrastructure containers (the reverse proxy, databases,
  caches, backups) drop every Linux capability and add back only what
  their entrypoints need (bind :80/:443, chown a data directory, drop to
  the service user). Application containers keep the default capability
  set: upstream images assume it, and a wrong guess there is a boot loop
  in production, not a hardening win. CI boots the stack under these
  settings on every push.

## [1.2.0] - 2026-09-02

### Added

- **Resource limits on every service, as `.env`-overridable defaults.**
  Each service now carries memory and CPU limits plus reservations
  (`<SERVICE>_MEMORY_LIMIT`, `_CPU_LIMIT`, `_MEMORY_RESERVATION`,
  `_CPU_RESERVATION`, defaults listed in `.env.example`). Set any of
  them in `.env` and the override survives every `git pull`. The
  defaults are what CI boots the stack under, so they are known to be
  enough for a fresh install; raise a limit if a service is OOM-killed
  under your real load (`docker inspect` shows `OOMKilled=true`).

## [1.1.1] - 2026-09-02

### Fixed

- `tests/e2e-backup-restore.sh` hardened against what the first CI runs
  across the fleet surfaced: no `grep -q` on a `docker logs` pipe (with
  `pipefail`, grep exiting early failed the whole pipeline on long
  logs); the dump content check scans the whole dump instead of its
  first 80 lines; content and restore are judged on a backup taken
  after the marker exists; containers are resolved through
  `docker compose ps -q` so a `container_name` override cannot break
  the lookup; the fake-old prune file uses `touch -t`, which BusyBox
  accepts.

## [1.1.0] - 2026-09-02

### Fixed

- **A file changing while the data archive is written no longer marks
  the backup as failed.** GNU `tar` exits 1 when a live application
  touched a file mid-read; the archive is complete and usable. The loop
  now treats exit 1 as success (noting it in the log line) and only a
  real `tar` failure (exit 2) produces `FAILED`. CI's archive check now
  reads the file name from the `backup OK` log line instead of racing an
  archive that may still be being written.

### Added

- **`tests/e2e-backup-restore.sh`**: seven end-to-end scenarios against
  the live stack, run by CI on every push and by you locally: the
  required-variable guard fires, a backup is produced, it is a readable
  archive with real dump content (and a readable data `tar.gz` where the
  stack has one), a database outage is reported as `FAILED`, **restore
 replaces database state** (a marker row inserted after the
  baseline backup is gone after restoring it), and pruning removes only
  old files.

### Fixed

- **A failed database dump no longer produces a silent, corrupt backup.**
  The old loop piped the dump into `gzip` and only checked `gzip`'s exit
  status, so a dump that failed halfway (database down, wrong password,
  disk full) still left a small `.gz` that looked like a backup. The loop
  now runs with `pipefail`, logs `Database backup OK: <file> (<bytes>
  bytes)` or `Database backup FAILED` per cycle, keeps a failed dump as
  `<file>.failed` for diagnosis, and prunes only its own files. Retention
  set to `0` disables pruning instead of deleting everything.

### Added

- CI now waits for the first backup cycle and proves the produced
  archive is readable and contains a real dump header (plus a readable
  `tar.gz` for the data backup where the stack has one).

## [1.0.0] - 2026-08-31

First semver release. Brings this template to the fleet standard established
in [keycloak-traefik-letsencrypt-docker-compose](https://github.com/heyvaldemar/keycloak-traefik-letsencrypt-docker-compose)
v1.2.0.

### Changed (BREAKING for existing deployments)

- **Nextcloud 29 (EOL) → 34.0.3.** Nextcloud upgrades exactly one major
  version at a time: ❗ existing deployments must step through
  30 → 31 → 32 → 33 → 34 via `NEXTCLOUD_IMAGE_TAG` overrides. See the
  release notes for the full procedure.
- **ONLYOFFICE Docs 8.1 → 9.4.0**, Redis 7.2 → 7.4,
  **RabbitMQ 4.0 → 4.3, Traefik 3.2 → 3.7** (3.2's Docker client
  cannot talk to Docker Engine 29). PostgreSQL stays on 16, now
  digest-pinned.
- **All images pinned by `tag@sha256:digest`** in the compose `x-images`
  block; `.env` now carries only secrets and deliberate overrides.

### Fixed

- **The scheduled database backup never ran**: the backup loop dumped
  from a host named `postgres`, but the service in this stack is
  `postgres-nextcloud`, so every `pg_dump` failed on DNS resolution.
  The restore script pointed at the same nonexistent host. Both now
  target `postgres-nextcloud`, and backup-loop variables are `$$`-escaped
  so the container shell resolves them at runtime.
- Shellcheck findings in both restore scripts.

### Security

- **Credentials untracked from git.** The tracked `.env` carried
  generated-looking passwords for the database, Redis, the Nextcloud
  admin, ONLYOFFICE, and RabbitMQ. Rotate them all if reused.

### Added

- **Deployment Verification workflow**: shellcheck + actionlint; Trivy
  scans of all pinned images; weekly `check-pin-freshness` (digest drift
  + Nextcloud/ONLYOFFICE Docker Hub tag lag + Traefik release lag); and
  a deploy-and-test job that boots the full nine-service stack and
  requires Nextcloud's `status.php` to report `installed:true` and the
  ONLYOFFICE `/healthcheck` to return `true`, both through Traefik.

[Unreleased]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.27...HEAD
[2.2.27]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.26...v2.2.27
[2.2.26]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.25...v2.2.26
[2.2.25]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.24...v2.2.25
[2.2.24]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.23...v2.2.24
[2.2.23]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.22...v2.2.23
[2.2.22]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.21...v2.2.22
[2.2.21]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.20...v2.2.21
[2.2.20]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.19...v2.2.20
[2.2.19]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.18...v2.2.19
[2.2.18]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.17...v2.2.18
[2.2.17]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.16...v2.2.17
[2.2.16]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.15...v2.2.16
[2.2.15]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.14...v2.2.15
[2.2.14]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.13...v2.2.14
[2.2.13]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.12...v2.2.13
[2.2.12]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.11...v2.2.12
[2.2.11]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.10...v2.2.11
[2.2.10]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.9...v2.2.10
[2.2.9]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.8...v2.2.9
[2.2.8]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.7...v2.2.8
[2.2.7]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.6...v2.2.7
[2.2.6]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.5...v2.2.6
[2.2.5]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.4...v2.2.5
[2.2.4]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.3...v2.2.4
[2.2.3]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.2...v2.2.3
[2.2.2]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.1...v2.2.2
[2.2.1]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.2.0...v2.2.1
[2.2.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.1.8...v2.2.0
[2.1.8]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.1.7...v2.1.8
[2.1.7]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.1.6...v2.1.7
[2.1.6]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.1.5...v2.1.6
[2.1.5]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.1.4...v2.1.5
[2.1.4]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.1.3...v2.1.4
[2.1.3]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.1.2...v2.1.3
[2.1.2]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.1.1...v2.1.2
[2.1.1]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.1.0...v2.1.1
[2.1.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.0.8...v2.1.0
[2.0.4]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.0.3...v2.0.4
[2.0.3]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.0.2...v2.0.3
[2.0.2]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.0.1...v2.0.2
[2.0.1]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v2.0.0...v2.0.1
[2.0.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.7.4...v2.0.0
[1.7.4]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.7.3...v1.7.4
[1.7.3]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.7.2...v1.7.3
[1.7.1]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.7.0...v1.7.1
[1.7.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.6.1...v1.7.0
[1.6.1]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.6.0...v1.6.1
[1.6.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.5.0...v1.6.0
[1.5.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.4.1...v1.5.0
[1.4.1]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.4.0...v1.4.1
[1.4.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.3.0...v1.4.0
[1.3.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.1.1...v1.2.0
[1.1.1]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/heyvaldemar/nextcloud-onlyoffice-traefik-letsencrypt-docker-compose/releases/tag/v1.0.0
