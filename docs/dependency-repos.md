# Dependency repos

Every third-party C/C++ library the Fireblade engine uses comes from its own public repo in the fireblade-engine org, built to this blueprint. Consumers declare it with `.package(url:exact:)`, and SwiftPM downloads a prebuilt archive for the host's platform family only; no consumer compiles the library's source.

A dependency repo holds only what is specific to its library. Everything else lives here in `shared-actions` and is referenced at a release tag:
- the reusable check and release workflows;
- the `dependency-build` action with the bundle helpers and the manifest writer;
- the Renovate preset.

## Naming

`swift-<library>`, the library name in lowercase, like the official Swift package repos (`swift-stbimage`). Product and module names are the ones consumers already import (`STBImage`).

## What a dependency repo contains

| Path | Purpose |
| :--- | :--- |
| `.github/workflows/dependency.yml` | Skeleton, copied from `templates/dependency.yml` |
| `.github/workflows/rerun.yml` | Skeleton, copied from `templates/rerun.yml`: reruns check and release jobs that never got a runner (up to eight times) |
| `renovate.json` | Skeleton, copied from `templates/renovate.json` |
| `.gitignore` | `build/`, `dist/`, `.build/`, `.swiftpm/`, `Package.resolved` |
| `.github/dependency.json` | Apple platforms whose simulators are tested (in the release) and devices linked (in the check and the release): `{ "applePlatforms": ["ios", "tvos", "visionos"] }` |
| `upstream.json` | The upstream pin, in exactly one place. Untagged upstream: `{ "repository": "<url>", "branch": "<branch>", "revision": "<40-char sha>" }`. Tagged upstream: `{ "repository": "https://github.com/<owner>/<repo>", "tag": "<tag>" }`, plus `"versioning"` when the tags are not semantic versions, for example `"versioning": "regex:^VER-(?<major>[0-9]+)-(?<minor>[0-9]+)-(?<patch>[0-9]+)$"` (keys in this order; write character classes like `[0-9]`, not `\\d`, so the value needs no escaping). An upstream that publishes its source only as a release file also names the file and its checksum, see [Source from a release file](#source-from-a-release-file). A package of several upstreams uses `{ "upstreams": [ <entry>, ... ] }`, each entry in one of the two forms above; how the updates are grouped and timed goes into that repo's `renovate.json` |
| `Scripts/upstream-version.sh` | Prints only the upstream `MAJOR.MINOR[.PATCH]` of the pin on stdout, without a `v` prefix. It runs first in the release run, on a bare Ubuntu checkout before any compile script, so it reads `upstream.json` and fetches what it needs itself (for example one source file at the pinned revision with `curl`) |
| `Scripts/compile-apple.sh`, `compile-linux.sh`, `compile-windows.ps1` | One per covered family. The families a repo covers are the compile scripts it has |
| `Package.swift` | Products, wrapper targets and `platforms: platforms.isEmpty ? nil : platforms` (SwiftPM rejects an empty list). The binaries block and the platforms block between their markers stay empty on `main`; the manifest writer fills them (the platforms from `platforms.json`, see [Build platforms](#build-platforms)) |
| `Sources/`, `Tests/` | Swift wrapper and tests; tests carry their own fixtures |
| `LICENSES/` | License and notice text of every library packaged; copied into every archive |
| `LICENSE` | MIT license for the repo's own code (the wrapper and scripts); optional, copied into every archive when present |
| `README.md` | What the package provides; links to this page; carries the [arm64 note for consumers](#building-with-xcodebuild-arm64-only) when it has Apple binaries |

### The compile script contract

A compile script writes, for each binary target it produces, `build/<Target>_<Family>/include/` (headers plus a `module.modulemap`) and `build/<Target>_<Family>/<triple>/<one static library>`. The target name is the module name plus the family suffix, for example `CSTBImage_Apple` holding module `CSTBImage`. A target may also have `build/<Target>_<Family>/runtime/` with files the library loads at run time (see [Runtime files](#runtime-files)). `build/` holds only these target folders; clone upstream and keep CMake scratch elsewhere (for example `.upstream/`, also git-ignored). Triple folder names:

| Family | Triple folders |
| :--- | :--- |
| Apple | `arm64-apple-macosx`, `arm64-apple-ios`, `arm64-apple-ios-simulator`, `arm64-apple-tvos`, `arm64-apple-tvos-simulator`, `arm64-apple-xros`, `arm64-apple-xros-simulator` (visionOS is `xros`) |
| Linux | `x86_64-unknown-linux-gnu` |
| Windows | `x86_64-unknown-windows-msvc` |

Rules every compile script follows:
- **Floors:** build at the platform floors of [`platforms.json`](#build-platforms). Apple compile scripts take their triples, clang targets, SDKs and floors from `"$FRB_SHARED_ACTIONS/scripts/platforms.sh" apple-triples` (one line per triple: `<folder> <clang target> <sdk> <floor>`; arm64 only, device and `-simulator` triples) and never write a version themselves; the build action sets `FRB_SHARED_ACTIONS`. Linux x86_64 builds on the Ubuntu runner (glibc of its image), Windows x86_64 targets Windows 10.
- **Windows C runtime:** use the DLL C runtime (`-fms-runtime-lib=dll`, i.e. `/MD`).
- **Windows settings of upstream:** take the defines that upstream's own build sets for Windows. Perfetto, for example, needs `NOMINMAX`, because `windows.h` otherwise defines `min` and `max` as macros. The system libraries that upstream links (`ws2_32` for Perfetto) go into the `linkerSettings` of `Package.swift`.
- **C++:** use the platform's Swift C++ standard library (libc++ on Apple, libstdc++ on Linux, the MSVC STL on Windows). When only C headers are visible to Swift, `Package.swift` links it by name (`c++` on Apple, `stdc++` on Linux). If the Windows build fails with STL1000, compile with `-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH`: the STL of the runner then rejects the Clang of the Swift toolchain.
- **Obtaining upstream:** the script fetches the upstream source (or official binaries) at the pin itself. It never calls `api.github.com` without a login: GitHub allows 60 such calls per hour and address, the runners share addresses, and the check then fails with a 403 by chance. `git fetch` and `releases/download/<tag>/<file>` have no such limit. Fetch recursively when upstream has submodules (cimgui, cimguizmo).
- **Nothing derived is committed:** headers, configuration headers and generated code come from upstream at the pin, produced by the compile script. An upstream update merges and releases on its own, so a committed copy goes stale. Generated Swift that must be committed (for example an API generated from upstream headers) needs a check that fails when it differs from a fresh generation.
- **Linux:** compile with `-fPIC`; archives end up in dynamic products and plugins.
- **Tests:** an old `*Tester` executable becomes a test in `Tests/`; `dependency-build` runs `swift test`, and on Apple the simulator tests and device links of `.github/dependency.json`. The check (`test-scope: host`) skips the simulators; the release tests them once, on the draft archives.

The shared audit helper rejects Apple objects whose minimum OS is above the floor (executables too, see [Tool repos](#tool-repos)), Windows libraries built with `/MT`, and libc++ on Linux or Windows. The Linux and Windows floors come from the runners (Ubuntu 24.04, Windows 10 targets), not from a check.

### Source from a release file

Some projects publish what a dependency repo needs only as a file of their release, not in their git tree (Perfetto's C library). Then `upstream.json` pins the file with its SHA-256, in this order:

```json
{
  "repository": "https://github.com/<owner>/<repo>",
  "file": "<file>.zip",
  "tag": "<tag>",
  "sha256": "<64 hex digits>"
}
```

- `Scripts/fetch-upstream.sh` downloads the file and stops when its checksum differs. Take the first checksum from the release page or `gh api repos/<owner>/<repo>/releases/tags/<tag>`.
- `renovate.json` gets a custom manager with the datasource `github-release-attachments`, which updates tag and checksum together. The preset's own rule for tags does not match, because `file` stands between `repository` and `tag`.

`swift-perfetto` is the worked example ([pull request 1](https://github.com/fireblade-engine/swift-perfetto/pull/1)).

## Tool repos

A repo may ship an executable instead of a library (a build tool the engine downloads). It follows the blueprint with these differences:

- **Executable artifact:** a compile script writes `build/<Name>_<Family>/<triple>/<Name>[.exe]` and no `include/`. The assemble helper then writes an executable bundle: key `<Name>`, `"type": "executable"`, variant `bin/<triple>/<Name>[.exe]`; the zip is still `<Name>_<Family>.artifactbundle.zip`. The audit checks Apple `minos` against the floor, no dynamic `libswift*` on Linux (build with `--static-swift-stdlib`), and a PE x86_64 image on Windows. Windows executables load the Swift runtime DLLs from the toolchain.
- **Files of the program:** files that go with the program, such as a page it is used with, go into `build/<Name>_<Family>/runtime/`, flat. The archive carries them as `runtime/`, which is `../../runtime/` from the program's own folder. Windows doesn't look for DLLs there.
- **Stub manifest:** `Package.swift` holds only the BINARIES markers and no products, targets or tests (`tests/fixture-tool/` is the example), so the manifest writer and the release commit work as for libraries. `.github/dependency.json` is `[]`.
- **Smoke test instead of unit tests:** `swift test` runs only when the repo has a `Tests/` folder. Wherever tests run, `dependency-build` also runs every executable artifact with `--help` on its host; the release publishes only if every host passes. The verify job always runs `swift package resolve`, and `swift build` and `swift test` only with `Tests/`.
- **Versioning without upstream:** no `upstream.json`; the draft notes name only the source commit. `Scripts/upstream-version.sh` prints the `MAJOR.MINOR` kept in a `VERSION` file. With an upstream (`upstream.json`), the tool repo behaves like a library repo.
- **Immutable releases:** turn on the repo setting "Immutable releases", so a published tag and its assets never change; consumers pin the version and the release commit SHA and take the checksum from that commit's `Package.swift`.
- **Lint:** a tool repo may add a `lint` workflow of its own. Make it a required check next to `check / All checks passed`.

A library repo may ship a tool as well, for example the program that reads the library's files. It then stays a library repo. Its compile script also writes the tool's folder, and its `Package.swift` takes the library's archives by name, `binaries.filter { $0.name.hasPrefix("<Target>_") }`, for `targets:` and for the wrapper's `dependencies`. So SwiftPM never downloads the tool, and the tool's URL and checksum are still in the release commit for whoever fetches it.

## Runtime files

Some libraries need files at run time that are not linked: the Vulkan SDK's loader, driver and validation layers with their JSON manifests. A compile script puts them, flat, into `build/<Target>_<Family>/runtime/`; the archive carries them as `runtime/`, and SwiftPM ignores them.

To reach them, the wrapper target uses a build-tool plugin of its own repo that copies every file of its binary dependencies' `runtime/` folders into the plugin work directory. SwiftPM then treats them as the wrapper's resources: they land in its `Bundle.module`, and app bundlers copy them like any other resource bundle. Resources are flattened, so manifests refer to libraries by file name (`"library_path": "./libExample.dylib"`), and the compile script rewrites upstream's relative paths. `swift-vulkan` (`Plugins/`) is the worked example.

## Creating a dependency repo

1. Create a public repo `fireblade-engine/swift-<library>` with an initial commit on `main` that holds only the README. Clone it and do everything else on a branch: each push to `main` that changes more than Markdown files and `docs/` publishes a release.
2. Copy `templates/dependency.yml` to `.github/workflows/dependency.yml`, `templates/rerun.yml` to `.github/workflows/rerun.yml` and `templates/renovate.json` to `renovate.json`. Replace the `@main` references in the workflows and the `#0.0.0` in `renovate.json` with the latest shared-actions tag. Change nothing else, except for a [source from a release file](#source-from-a-release-file).
3. Add `.github/dependency.json` (copy `templates/dependency.json`; empty list if the library is not built for iOS, tvOS and visionOS; the compile script then takes only the `macosx` triple).
4. Add the branch ruleset for `main`, copied from an existing repo. It requires the status check `check / All checks passed`, so Renovate merges an upstream update only after the check passes, and it forbids deleting or force-pushing `main`:
   ```sh
   id=$(gh api repos/fireblade-engine/swift-box3d/rulesets --jq '.[] | select(.name == "main") | .id')
   gh api "repos/fireblade-engine/swift-box3d/rulesets/$id" --jq '{name, target, enforcement, conditions, rules, bypass_actors}' \
     | gh api repos/fireblade-engine/swift-<library>/rulesets --input -
   ```
5. Compare the settings with an existing repo. A new repo of the org has the right ones by default, so this must print nothing:
   ```bash
   settings() { gh api "repos/fireblade-engine/$1" --jq 'with_entries(select((.value | type == "boolean") or (.key | test("merge_commit|squash|default_|allowed_actions"))))' | jq -S .; }
   for part in "" /actions/permissions /actions/permissions/workflow /immutable-releases; do
     diff <(settings "swift-box3d$part") <(settings "swift-<library>$part")
   done
   diff <(gh label list --repo fireblade-engine/swift-box3d) <(gh label list --repo fireblade-engine/swift-<library>)
   ```
6. Add the library-specific files from the table above, the generic scripts of an existing repo (`swift-box3d/Scripts`; with CMake `swift-sdl3/Scripts`), `csrc/include/` with the module map, and a C layer in `csrc/` if Swift cannot import upstream's headers. `Package.swift` starts with:
   ```swift
   // BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
   let binaries: [Target] = []
   // END BINARIES

   // BEGIN PLATFORMS (written by the shared-actions manifest writer from its platforms.json; empty on main)
   let platforms: [SupportedPlatform] = []
   // END PLATFORMS
   ```
   It passes `platforms: platforms.isEmpty ? nil : platforms, // SwiftPM rejects an empty list`, its targets are `binaries + [...]`, and the wrapper target depends on `binaries.map { .target(name: $0.name) }`.
7. Open a pull request whose text starts with the warning that **merging it publishes the first release**. When `check / All checks passed` passes, the maintainer decides on the merge; the push to `main` then releases the first version.

Renovate (the Mend app) is installed for every org repo.

## Building on another dependency repo

Some libraries compile against another library's headers and call into it (MSDFGen uses FreeType, ImGuizmo uses ImGui). Then:

- `Package.swift` depends on the partner repo with `.package(url:exact:)`, and the wrapper target depends on the partner's product. That pin is the only place the partner version is recorded.
- The compile scripts read the partner version from that line and use the headers from the partner's release archive of the same family at that version (download `<PartnerTarget>_<Family>.artifactbundle.zip` from the partner's release; its `include/` holds the headers).
- Renovate proposes partner updates like upstream updates and merges them once the checks pass. A consumer such as the engine pins both repos; a partner release reaches it after the dependent repo has released with the new partner version.

## Building and testing locally

`main` cannot be built as a package, because its binaries block is empty. To build and test the wrapper on your machine:

```sh
S=<path to a shared-actions checkout at the tag in .github/workflows/dependency.yml>
FRB_SHARED_ACTIONS="$S" bash Scripts/compile-apple.sh   # or compile-linux.sh; pwsh Scripts/compile-windows.ps1 on Windows
bash "$S/scripts/audit-bundle.sh" && bash "$S/scripts/assemble-bundle.sh"
bash "$S/scripts/write-binaries.sh" path # fills both blocks: local archive paths and the platforms
swift test
git checkout Package.swift               # never commit a filled block; commit your own changes to the file before you start
```

To try a library in the engine before its first release, leave the blocks filled (skip the last line) and point the engine's manifest to the checkout with `.package(path: "../swift-<library>")`. The commands need `jq`, CMake and, on Windows, `llvm-lib`. A released library needs none of them, because its archives are finished.

## Changing the upstream pin

Renovate proposes it. Each Renovate run (about hourly) checks the upstream and opens a pull request that changes `upstream.json`:
- for an untagged upstream, the new commit of the branch;
- for a tagged one, the new tag.

If `check / All checks passed` passes, Renovate merges it, and the merge releases a new version. A failing check leaves the pull request open with the failure visible.

To run Renovate now, tick the last checkbox ("Check this box to trigger a request for Renovate to run again") in the repo's "Dependency Dashboard" issue. A script can do the same by replacing `- [ ] <!-- manual job -->` with `- [x] <!-- manual job -->` in the issue body via `gh issue edit <n> --body-file <file>`.

A person may also edit `upstream.json` in a pull request; it is checked and released the same way.

## How a release is made

Every push to `main` (except Markdown and `docs/` changes) runs `dependency-release`, one run per repo at a time:

1. **Plan:** if the pushed source equals the source of the highest release (the tree of the release commit's parent), stop. Otherwise the version is computed: upstream `MAJOR.MINOR`, `PATCH = upstream patch × 100 + revision`. For example, stb_image v2.30 gives 2.30.0, then 2.30.1; Assimp 6.0.2 gives 6.0.200. The 100th release of one upstream version fails and a person decides.
2. **Build:** every family on its runner (macOS, Ubuntu 24.04, Windows); compile, assemble and audit, no tests.
3. **Draft:** a draft GitHub release with one `<Target>_<Family>.artifactbundle.zip` per family and its `.sha256`. The notes start with the upstream pin and the source commit, followed by the generated notes: the pull requests merged since the previous release, grouped by the repo's `.github/release.yml` if it has one.
4. **Test:** each runner downloads the archives from the draft, verifies the checksums, and runs the repo's tests against them: desktop, Apple simulators, and Apple device links.
5. **Publish:** a release commit on top of the tested commit fills the binaries block with the final asset URLs and checksums. The draft is published with its tag on that commit. The commit lives only under the tag; `main` never changes.
6. **Verify:** each runner clones the tag without credentials and runs `swift build` and `swift test`.

**When something fails:**
- **Before publishing:** the draft is deleted, an issue is opened, and nothing is released.
- **After publishing:** an issue is opened, and the fix is a new release. Published assets are never replaced.

## Adding a platform family

Add the family's compile script (and Apple platforms to `.github/dependency.json` if they apply), then open a pull request. The next release carries the new archive, and the manifest writer adds its `#if os(...)` branch. Consumers only raise the version. The families today are Apple, Linux and Windows; Android needs a new branch in `scripts/write-binaries.sh`.

## Build platforms

`platforms.json` at the root of shared-actions is the only place that sets what the dependency repos build for:
- `swift`: the Swift toolchain the Linux (installed with swiftly by `scripts/install-swift.sh`, used by the build action and the release verify job) and Windows (compnerd/gha-setup-swift) jobs install;
- `runners`: the runner image of each platform family;
- `appleFloors`: the minimum macOS, iOS, tvOS and visionOS versions. The compile scripts build for them, the audit rejects objects above them, and the manifest writer puts them into `Package.swift`.

`scripts/platforms.sh` answers questions about it (`swift`, `runner <family>`, `floor <triple>`, `apple-triples`, `manifest`). Renovate updates the toolchain on its own; it proposes runner images in their own pull request for a person to merge (a newer Ubuntu raises the glibc the Linux archives need); floors change by hand in a pull request.

### Building with xcodebuild (arm64 only)

Every Apple archive is arm64 only (Apple silicon Macs, arm64 simulators and devices; `scripts/platforms.sh`), with no x86_64 slice. A consumer building with `xcodebuild` or Xcode must build arm64 only: set `ARCHS=arm64`, or `EXCLUDED_ARCHS=x86_64` for the simulator and macOS, or pick an arm64 destination. Otherwise dependency scanning fails with `Unable to resolve module dependency: '<C module>'`. `swift build` on Apple silicon is unaffected. A dependency repo with Apple binaries puts this note in its README, as in swift-vulkan:

> [!NOTE]
> The Apple binaries are arm64 only (Apple silicon Macs, arm64 simulators, and devices); there is no x86_64 slice. With `xcodebuild` or Xcode, build arm64 only: set `ARCHS=arm64`, or `EXCLUDED_ARCHS=x86_64` for the simulator and macOS, or pick an arm64 destination. Otherwise dependency scanning fails with `Unable to resolve module dependency: '<C module>'`. `swift build` on Apple silicon is unaffected.

## Updating the blueprint

Nobody cuts blueprint releases by hand:
1. **Tooling updates:** Renovate keeps shared-actions' own tooling current (GitHub actions, runner images, the Swift toolchain) in one grouped pull request and merges it once the self-test passes (`.github/renovate.json`).
2. **Release:** once a day the release workflow checks whether `main` changed since the last release (Markdown and `docs/` excepted). If so, it tags the next patch version with `scripts/release-blueprint.sh` (a commit in which every shared-actions reference names the new tag; `main` keeps `@main`) and publishes a GitHub release with generated notes. A minor or major version, or a patch right away, is released by running the workflow by hand. The workflow pushes the tag over SSH with the repo secret `RELEASE_DEPLOY_KEY`, the private half of the write deploy key "release": the release commit changes files in `.github/workflows/`, which the built-in token may not push. The key belongs to the repo, not to a person, and does not expire. Releasing at most daily keeps the cascade below within the org's runner concurrency.
3. **Dependency repos:** Renovate opens one grouped pull request in every dependency repo that moves both skeleton references to the new tag. It merges itself once the check passes (the check runs on the Renovate branch push; its pull request does not build again) and so releases a new revision of each repo; the engine's Renovate picks those up. The blueprint update waits one day (`minimumReleaseAge`) so a canary repo gets it first: it sets `"packageRules": [{ "matchPackageNames": ["fireblade-engine/shared-actions"], "minimumReleaseAge": "0 days" }]` in its own `renovate.json`, releases with the new blueprint, and shows a bad one before the other repos receive it.
