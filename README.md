# fvet

fvet is a fast analyzer for Dart and Flutter code. One executable, no Dart
package to add:

- **552 lint rules** in 18 categories (Dart, Flutter, Bloc, Riverpod, Provider, GetX,
  pubspec and more), 166 of them with automatic fixes;
- **22 code metrics** (cyclomatic complexity, lines of code, maintainability, ...) with
  levels and technical debt;
- **project-wide checks**: unused code, files and localizations, duplicated code,
  dependencies, unnecessarily public code and mutable fields, parameters, exports;
- **`fvet fix`** and **`fvet format`** (the Dart formatter's tall style);
- custom pattern rules, baselines for adopting it on an existing project, and reports for
  the console, HTML, JSON, SARIF, JUnit, Code Climate, GitLab, Checkstyle, Sonar and GitHub.

Documentation: **https://kem-labs.github.io/fvet/**

## Install

fvet runs on macOS and Linux, on x86-64 and ARM64. Windows is not supported yet.

**Homebrew**:

```sh
brew install kem-labs/tap/fvet
```

**Install script**: downloads the latest release for your system, checks its SHA-256
against the release's `checksums.txt`, and puts `fvet` in `~/.local/bin` (`--dir` to choose
another folder, `--version` for another version):

```sh
curl -fsSL https://raw.githubusercontent.com/kem-labs/fvet/main/install.sh | sh
```

**Download** an archive from the [releases](https://github.com/kem-labs/fvet/releases):

| System | Archive |
| --- | --- |
| macOS, Apple silicon | `fvet_<version>_darwin_arm64.tar.gz` |
| macOS, Intel | `fvet_<version>_darwin_amd64.tar.gz` |
| Linux, x86-64 | `fvet_<version>_linux_amd64.tar.gz` |
| Linux, ARM64 | `fvet_<version>_linux_arm64.tar.gz` |

Check it against `checksums.txt` (`shasum -a 256 -c checksums.txt --ignore-missing`), unpack
it, and put `fvet` in a folder on your `PATH`. The macOS executables are signed and
notarized.

Check it works with `fvet --version`.

## Quick start

fvet needs the project's Dart or Flutter SDK and its packages (`dart pub get` or
`flutter pub get` first). It finds the SDK of the `dart` on your `PATH`, or use
`--sdk-path`.

```sh
fvet analyze lib test            # report rule violations
fvet fix lib                     # apply the fixes
fvet calculate-metrics lib       # code metrics
fvet run --all lib               # every command over one analysis
fvet format lib                  # format the code
fvet rules                       # list the rules and metrics
```

Turn on rules and metrics in `analysis_options.yaml`, in the `fvet:` section:

```yaml
fvet:
  extends:
    - recommended
  rules:
    - avoid-dynamic
    - prefer-trailing-comma:
        severity: warning
  metrics:
    cyclomatic-complexity: 20
```

`fvet init baseline` records today's issues so that only new ones are reported while a team
adopts fvet. See the [documentation](https://kem-labs.github.io/fvet/) for every rule, command,
option and report.

## GitHub Action

```yaml
- uses: actions/checkout@v6
- uses: subosito/flutter-action@v2      # or dart-lang/setup-dart@v1
  with: {channel: stable}
- run: flutter pub get
- uses: kem-labs/fvet@v1
  with:
    command: run
    args: --all
    upload-sarif: 'true'                # code scanning alerts
```

`kem-labs/fvet@v1` installs the newest 1.x release (`@v1.2.3` pins that version), shows the
issues as annotations on the pull request, keeps fvet's cache between runs, and can upload a
SARIF report to code scanning. Its inputs, and templates for GitLab, Bitbucket, Azure
Pipelines and Jenkins, are in the [documentation](https://kem-labs.github.io/fvet/).

## Feedback and help

- Report a bug or ask for a feature in [GitHub Issues](https://github.com/kem-labs/fvet/issues)
  (include `fvet --version` and your OS).
- Or email **karimabdelazizmansour@gmail.com**.

## Licence

fvet is closed-source software by Karem Ebrahim Mansour, free to use for personal and
commercial purposes under its [licence](LICENSE). It comes with no warranty. Without written
permission you may not redistribute it, reverse engineer it, or benchmark it or test it to
compare it with other software; using it on your own code, in your tests and CI included, is
what it is for. Ask for permissions at karimabdelazizmansour@gmail.com.

fvet includes open-source components under their own licences, listed in [NOTICES](NOTICES)
and printed by `fvet licenses`.
