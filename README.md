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

## Performance

fvet 1.0.0 with its 181 `recommended` rules, on eight open-source projects:

| Project | Dart files | First run | Nothing changed | One file edited | Peak memory |
| --- | ---: | ---: | ---: | ---: | ---: |
| [immich](https://github.com/immich-app/immich/tree/25b561540/mobile) (mobile app) | 966 | 2.2 s | 41 ms | 123 ms | 3.2 GiB |
| [lichess](https://github.com/lichess-org/mobile/tree/11c717f2b) (mobile app) | 770 | 1.8 s | 35 ms | 281 ms | 2.3 GiB |
| [flame](https://github.com/flame-engine/flame/tree/ebe248a6d) (all packages) | 2,122 | 1.6 s | 48 ms | 301 ms | 2.7 GiB |
| [riverpod](https://github.com/rrousselGit/riverpod/tree/5ae81c3b2) (all packages) | 1,564 | 1.4 s | 37 ms | 223 ms | 1.7 GiB |
| [localsend](https://github.com/localsend/localsend/tree/c9c3e3fc0/app) | 261 | 0.89 s | 18 ms | 142 ms | 1.6 GiB |
| [wonderous](https://github.com/gskinnerTeam/flutter-wonderous-app/tree/30ccc36a2) | 194 | 0.81 s | 16 ms | 132 ms | 1.3 GiB |
| [go_router](https://github.com/flutter/packages/tree/d97b6c393/packages/go_router) | 124 | 0.87 s | 16 ms | 174 ms | 787 MiB |
| [flutter_bloc](https://pub.dev/packages/flutter_bloc/versions/9.1.1) | 24 | 0.44 s | 12 ms | 82 ms | 843 MiB |

`fvet run --all`, every command in one pass (rules, metrics, unused code and files, duplicated
code, dependencies and the other project-wide checks):

| Project | First run | Nothing changed | One file edited | Peak memory |
| --- | ---: | ---: | ---: | ---: |
| immich | 2.8 s | 270 ms | 407 ms | 3.8 GiB |
| lichess | 2.1 s | 158 ms | 740 ms | 3.5 GiB |
| flame | 2.3 s | 451 ms | 892 ms | 2.8 GiB |
| riverpod | 2.1 s | 285 ms | 553 ms | 2.1 GiB |
| localsend | 0.97 s | 58 ms | 300 ms | 1.5 GiB |
| wonderous | 0.86 s | 42 ms | 165 ms | 1.4 GiB |
| go_router | 0.91 s | 32 ms | 216 ms | 846 MiB |
| flutter_bloc | 0.45 s | 19 ms | 91 ms | 814 MiB |

Measured on an Apple M4 Max (16 cores, 48 GB) with the released macOS executable; each time is
the median of 5 runs. *First run* starts with an empty cache; *nothing changed* runs again on
fvet's cache; *one file edited* adds a statement to a function in one file under `lib` first.
Peak memory is that of the first run; after editing a file, `analyze` peaks at 200–900 MiB.
Your times depend on your machine and project.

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
