# Code Awake — agent guide

Code Awake is a macOS menu bar app that keeps the Mac awake (for downloads, builds, remote work), with Lock & Sleep, closed-lid support where macOS allows it, an auto turn-off timer, and launch at login. Public repository. It ships through GitHub Releases as a Developer ID signed, notarized DMG with a Sparkle feed.

## Project map

- `Code Awake/`, `Code Awake.xcodeproj` (scheme `Code Awake`), `Code Awake Tests/`.
- `landing/`: website (Cloudflare `codeawake`, `wrangler.toml`; domains `codeawake.uk` and `codeawake.artsvit.com`).
- `scripts/build_release_dmg.sh`: archive, sign, notarize, DMG, appcast. `scripts/publish_github_release.sh`: GitHub release with DMG and `appcast.xml`.
- Feed: `https://github.com/artemsvit/Code-Awake/releases/latest/download/appcast.xml`.

## Commands

| Task | Command |
| --- | --- |
| Debug build | `xcodebuild -project "Code Awake.xcodeproj" -scheme "Code Awake" -configuration Debug build` |
| Tests | `xcodebuild test -project "Code Awake.xcodeproj" -scheme "Code Awake" -destination 'platform=macOS'` |
| Release DMG | `./scripts/build_release_dmg.sh` (needs `CODE_AWAKE_*` env or a local `.env`) |
| Publish | `./scripts/publish_github_release.sh` |

## Rules

- The repository is public. Never commit signing values, team IDs, or `.env`. They live in the local shell or `.env`.
- Use only public Apple power-management APIs.
- Keep claims honest: closed-lid behavior is best-effort.
- README download links name the DMG version. Update them with each release.

## Verify before handoff

- `git diff --check`, tests, and a run: turn awake mode on and off and check `pmset -g assertions` shows the assertion while on.

## Git and release

- Branch `main`. `origin` pushes to Gitea and GitHub. Release with the `release` skill.

## Skills

- `release`: build, notarize, and publish a GitHub release with the Sparkle feed.
- `log-papercut`: record friction with docs, scripts, or skills in `.agents/papercuts.md`.

When the user gives a durable rule, add it to this file.
