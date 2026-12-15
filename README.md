# kikoeru-docker

Builds a single-container [kikoeru](https://github.com/Number178/kikoeru-express) image with an
English / Korean / Chinese UI and publishes it to `ghcr.io/sanyav1/kikoeru`.

| Submodule | Fork | Upstream |
|---|---|---|
| `kikoeru-express` (backend) | sanyav1/kikoeru-express | Number178/kikoeru-express |
| `kikoeru-quasar` (frontend PWA) | sanyav1/kikoeru-quasar | Number178/kikoeru-quasar |

Each image tag pins both submodules to exact commits. The image is a drop-in replacement for
`number17/kikoeru` (same paths, volumes, port and config).

## Versions

| Image tag | Based on upstream image | kikoeru-express | kikoeru-quasar |
|---|---|---|---|
| `v0.6.21-20261115-i18n.1` | `number17/kikoeru:v0.6.21-20261115` | `b0a8bd6` (upstream) | `i18n/v0.6.21` on top of `aacf7e4` |

How the upstream pins were identified: upstream publishes images by hand (its CI is disabled) and
its git tags are not reliable, so the commits were matched against the published image — the
backend JS rebuilt from `b0a8bd6` and the frontend chunks rebuilt from `aacf7e4` are byte-identical
to `number17/kikoeru:v0.6.21-20261115`.

## Build

```sh
git clone --recurse-submodules https://github.com/sanyav1/kikoeru-docker.git
docker build -t kikoeru .
```

Stages: Node 12 builds the Quasar PWA (`quasar build -m pwa`) → Node 22 compiles the backend
(`npm run build`, which copies the PWA into `dist/src/public`) → slim Node 22 runtime with
`tini` and `ffmpeg`.

## Release

```sh
git tag v0.6.21-20261115-i18n.1 && git push origin v0.6.21-20261115-i18n.1
```

GitHub Actions builds linux/amd64 and pushes `ghcr.io/sanyav1/kikoeru:<tag>` and `:latest`.

## Updating to a new upstream version

1. Find the upstream commits for the new `number17/kikoeru` tag (compare build output as above).
2. In each fork: `git fetch upstream`, then rebase the i18n branch onto the new commit as a new
   branch, e.g. `git rebase --onto <new> <old> i18n/v0.6.21` → `i18n/v0.6.22`.
   Resolve conflicts, then convert any new Chinese strings (`npm run i18n:check` in kikoeru-quasar
   lists hard-coded Chinese left in templates/scripts).
3. Point the submodules at the new commits, update the table above, tag, push.
