# helix-of-mine

Soft fork of [helix](https://github.com/helix-editor/helix), maintained as a linear `jj` patch stack on top of `master@upstream`.

- Fork: <https://github.com/MidAutumnMoon/helix-of-mine> (`origin`, tip at `master`)
- Fork design notes for rebasing live in `fork-docs/`.

## Build & Verify

- Run `cargo` inside `nix develop` (sets `HELIX_DISABLE_AUTO_GRAMMAR_BUILD=1` and toolchain); otherwise `helix-term/build.rs` fetches and compiles all tree-sitter grammars.
- Scope checks to affected crates: `cargo clippy -p <crate>` and `cargo test -p <crate>` (integration tests are in `helix-term`).
- `grammars.nix` builds all grammars in one derivation from `grammar-sources.json` and throws on missing or stale pins. If `languages.toml` grammar revs move, run `./contrib/update-grammar-sources.sh` and fold into `mplpzozv` (`jj absorb`).

## VCS

Use `jj` exclusively; never run `git commit` or `git rebase` (they strip `change-id` headers). Don't commit or push without permission.

- **Repo setup:** Repo `jj` config lives outside `.jj/`. Every patch above `master@upstream` must show `○` in `jj log`; if any shows `◆`, run `./contrib/jj-setup.sh`.
- **Invariants:** `trunk()` stays `master@upstream`. `master` tracks `master@origin`, never `master@upstream`.
- **Sync upstream:** `jj git fetch && jj rebase -b master -o 'trunk()' --skip-emptied`.
- **Editing existing patches:** Prefer editing at `@` on top of `master` and routing hunks down (`jj absorb` / `jj squash --into <patch>`) to avoid mid-stack checkout rebuild churn.
