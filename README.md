# kikoeru-docker

Builds a single-container [kikoeru](https://github.com/Number178/kikoeru-express) image with an
English / Korean / Chinese UI and publishes it to `ghcr.io/sanyav1/kikoeru`.

| Submodule | Fork | Upstream |
|---|---|---|
| `kikoeru-express` (backend) | sanyav1/kikoeru-express | Number178/kikoeru-express |
| `kikoeru-quasar` (frontend PWA) | sanyav1/kikoeru-quasar | Number178/kikoeru-quasar |

Each image tag pins both submodules to exact commits. The image is a drop-in replacement for
`number17/kikoeru` (same paths, volumes, port and config).

## Branches and tags

Same model in both forks:

| Branch | Content | Rule |
|---|---|---|
| `alpha` | mirror of upstream `alpha` (Number178) | fast-forward only, never commit here |
| `mod` | upstream + our modifications (English/Korean UI, …) | exists only in our forks; upstream releases are **merged** in |
| `feat/*` | optional topic branches | merged into `mod` |

Release tag: `<upstream image tag>-mod<N>`, e.g. `v0.6.21-20261115-mod1`, where N counts our
releases on the same upstream version (`-mod1`, `-mod2`, …). The same tag is put on the
`mod` commit of each fork and on the commit of this repo that pins them. Pushing it here builds
`ghcr.io/sanyav1/kikoeru:<tag>` (and `:latest`). Tagged commits are never rewritten (merges, not
rebases), so every tag keeps pointing at what was released.

## Versions

| Image tag | Upstream image | kikoeru-express upstream commit | kikoeru-quasar upstream commit |
|---|---|---|---|
| `v0.6.21-20261115-mod1` | `number17/kikoeru:v0.6.21-20261115` | `b0a8bd6` | `aacf7e4` |

Upstream publishes images by hand (its CI is disabled) and its git tags are not reliable, so
upstream commits are matched against the published image: the backend JS rebuilt from `b0a8bd6`
and the frontend chunks rebuilt from `aacf7e4` are byte-identical to
`number17/kikoeru:v0.6.21-20261115`.

## Build locally

```sh
git clone --recurse-submodules https://github.com/sanyav1/kikoeru-docker.git
docker build -t kikoeru .
```

Stages: Node 12 builds the Quasar PWA (`quasar build -m pwa`) → Node 22 compiles the backend
(`npm run build`, which copies the PWA into `dist/src/public`) → Node 22 runtime with `tini` and
`ffmpeg`, laid out like `number17/kikoeru` (drop-in replacement: same paths, volumes, port).

## Updating to a new upstream release

1. Find the upstream commits behind the new `number17/kikoeru` tag: the last commit before the
   image's build time in each repo, then confirm by building and comparing `dist/` with the image.
2. Merge them into `mod` (also refreshes the `alpha` mirrors and runs the i18n check):
   ```sh
   tools/mod.sh merge v0.6.22-20261201 <express-commit> <quasar-commit>
   ```
   Resolve any conflicts, translate strings the check reports as new hard-coded Chinese
   (`kikoeru-quasar/src/i18n/<locale>/<Component>.json`), commit on `mod`.
3. Build and test: `docker build -t kikoeru-test .`
4. Add a row to the Versions table, commit, then release (optionally with a notes file, which is
   not committed — the GitHub release page is where release notes live):
   ```sh
   tools/mod.sh release v0.6.22-20261201 1 [notes.md]
   ```
   This tags both forks and this repo as `v0.6.22-20261201-mod1`, pushes, and CI publishes the
   image. Further releases on the same upstream version use 2, 3, …
