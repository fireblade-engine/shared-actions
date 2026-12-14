# shared-actions

The blueprint every fireblade-engine dependency repo (`swift-<library>`) is built to: reusable workflows, the bundle helpers, the manifest writer, the Renovate preset and the skeleton files. Repos reference it at a release tag. `platforms.json` sets the build platforms of every repo; Renovate keeps the tooling current, every merge to `main` releases a new version, and Renovate moves the repos to it.

How to create, update and release a dependency repo: [docs/dependency-repos.md](docs/dependency-repos.md).
