# AGENTS.md

Guidelines and local verification commands for contributors and coding agents working in **GitRadar**.

## Environment Requirements

- **OS**: macOS 14.0+ (CI runs on `macos-15`)
- **Toolchain**: Swift 6.0+ (Xcode or Apple Command Line Tools)
- **Frameworks**: `AppKit`, `SwiftUI` (macOS-only; cannot compile on Linux)

## Local Verification Commands

### 1. CI Build Check

Matches `.github/workflows/ci.yml`:

```bash
swift build
```

### 2. `VERSION` Tag Validation Check

Matches the tag validation step in `.github/workflows/release.yml`. Set `GITHUB_REF_NAME` to the target release tag (for example, `v0.6.3`) and verify it matches `VERSION` verbatim after stripping the leading `v`:

```bash
GITHUB_REF_NAME="v$(tr -d '[:space:]' < VERSION)" bash -c '
  set -euo pipefail
  if [[ ! -f VERSION ]]; then
    echo "Error: VERSION file not found at repository root." >&2
    exit 1
  fi
  FILE_VERSION="$(tr -d "[:space:]" < VERSION)"
  if [[ -z "${FILE_VERSION}" ]]; then
    echo "Error: VERSION file is empty." >&2
    exit 1
  fi
  TAG_VERSION="${GITHUB_REF_NAME#v}"
  if [[ "${GITHUB_REF_NAME}" != v* || "${TAG_VERSION}" != "${FILE_VERSION}" ]]; then
    echo "Error: Tag '\''${GITHUB_REF_NAME}'\'' does not match VERSION '\''${FILE_VERSION}'\'' (expected '\''v${FILE_VERSION}'\'')." >&2
    exit 1
  fi
  echo "Validated tag '\''${GITHUB_REF_NAME}'\'' matches VERSION '\''${FILE_VERSION}'\''."
'
```

To test against a specific tag explicitly, replace `GITHUB_REF_NAME="v$(tr -d '[:space:]' < VERSION)"` with `GITHUB_REF_NAME="vX.Y.Z"`.

### 3. Release Packaging and Artifact Verification

Matches the packaging and verification steps in `.github/workflows/release.yml`. Uses ad-hoc signing (`CODESIGN_IDENTITY=-` by default) so no Apple Developer certificate is required:

```bash
bash scripts/build_app.sh
```

Verify that all three release artifacts exist, are non-empty, and match `dist/checksums.txt`:

```bash
RELEASE_VERSION="$(tr -d '[:space:]' < VERSION)"
for artifact in \
  "dist/GitRadar-v${RELEASE_VERSION}.dmg" \
  "dist/GitRadar-v${RELEASE_VERSION}.zip" \
  "dist/checksums.txt"; do
  test -s "${artifact}" || { echo "Missing or empty artifact: ${artifact}" >&2; exit 1; }
done
(cd dist && shasum -a 256 -c checksums.txt)
```

## Release Process

1. Update `VERSION` on `main` (for example, `0.6.4`) and merge the change.
2. Create and push a matching annotated or lightweight tag:
   ```bash
   git tag "v$(tr -d '[:space:]' < VERSION)"
   git push origin "v$(tr -d '[:space:]' < VERSION)"
   ```
3. `.github/workflows/release.yml` automatically validates `VERSION` against the pushed tag, runs `bash scripts/build_app.sh` on `macos-15`, verifies the outputs, and publishes `GitRadar-v<VERSION>.dmg`, `GitRadar-v<VERSION>.zip`, and `checksums.txt` to GitHub Releases.
