# LoopFollow CI Scripts

These bash scripts perform the status checks, certificate management,
secret/identifier provisioning and the build/release steps of the LoopFollow
GitHub Actions workflows. Lightweight checks run on the `ubuntu` runner, while
Fastlane-based steps run on a single macOS runner inside one job each. Using
scripts keeps the YAML thin and makes the logic locally testable.

## Runner image

The macOS jobs declare their runner as
`runs-on: ${{ vars.XCODE_IMAGE_NAME || 'xcode-27' }}`. This reads the
`XCODE_IMAGE_NAME` configuration variable configured under
`Settings → Secrets and variables → Actions → Variables` (repository,
organisation or environment level) and falls back to the default `xcode-27`
when the variable is unset. This lets you change the Xcode image used by the
workflows without editing the YAML.

The default is currently `xcode-27`; set the variable to e.g.
`xcode-27-xlarge` if you need the larger runner. The lightweight
`ubuntu`-based jobs are not affected and keep `ubuntu-latest`.

## Scripts

| Script | Purpose |
|--------|---------|
| `setup.sh` | Select Xcode, patch the Fastlane Match table printer, run `bundle install` and sync the runner clock. |
| `certificates.sh` | Create/update the Distribution certificate, check it, and optionally nuke + recreate it when required. |
| `build.sh` | Build and archive a signed IPA (`fastlane build_LoopFollow`). |
| `release.sh` | Upload the built archive to TestFlight (`fastlane release`). |
| `validate_secrets.sh` | Validate the App Store Connect/Match secrets, their formats, and that the Match repo can be decrypted. |
| `identifiers.sh` | Create/update the App Store Connect bundle identifiers (`fastlane identifiers`). |
| `check_access.sh` | Validate the `GH_PAT` token and its scopes; writes an output variable. Runs on the ubuntu runner. |
| `check_match_secrets.sh` | Validate/create a private `<owner>/Match-Secrets` repository (`gh` + `jq`). Runs on the ubuntu runner. |
| `check_date.sh` | Write `is_second_instance` when it is the second occurrence of the weekday in the month. |
| `cancel_run.sh` | Cancel the current scheduled run when there is nothing to build. |
| `lib.sh` | Shared helpers (`lf_die`, `lf_require_env`, `lf_patch_match_tables`) and the exit-code definitions. Not meant to be run directly. |

All scripts assume they are executed from the repository checkout root, with
Fastlane and its dependencies already available on the runner.

## Running a script locally

`lib.sh` is sourced relative to each script location, so the scripts can be run
directly. Required values are passed via environment variables.

```sh
TEAMID=XXXXXXXXXX \
GH_PAT=ghp_... \
MATCH_PASSWORD=... \
FASTLANE_KEY_ID=... \
FASTLANE_ISSUER_ID=... \
FASTLANE_KEY=... \
ENABLE_NUKE_CERTS=false \
./Scripts/ci/certificates.sh
```

Missing required environment variables cause an immediate exit with code `30`.

Example for `validate_secrets.sh`:

```sh
TEAMID=XXXXXXXXXX \
MATCH_PASSWORD=... \
FASTLANE_KEY_ID=... \
FASTLANE_ISSUER_ID=... \
FASTLANE_KEY=... \
./Scripts/ci/validate_secrets.sh
```

## Required environment variables

The fastlane-based scripts (`certificates.sh`, `build.sh`, `release.sh`,
`validate_secrets.sh`, `identifiers.sh`) require the following variables:

- `TEAMID`
- `GH_PAT`
- `MATCH_PASSWORD`
- `FASTLANE_KEY_ID`
- `FASTLANE_ISSUER_ID`
- `FASTLANE_KEY`

`certificates.sh` additionally reads:

- `ENABLE_NUKE_CERTS` — set to `true` to allow automatic nuking/recreation.
- `FORCE_NUKE_CERTS` — set to `true` to always nuke, regardless of certificate status.

`validate_secrets.sh` runs `bundle install` and a clock sync itself, and is used
by the `validate_secrets.yml` workflow on its `xcode-27` job.

`GITHUB_OUTPUT` (pointing to the GitHub Actions output file) is used by
`certificates.sh` to publish `new_certificate_needed`. It honours GitHub Actions
conventions and falls back gracefully when running outside CI.

## Workflows

`build_LoopFollow.yml`:
- `check_status` (ubuntu): `check_access.sh` → upstream sync action → `check_date.sh` → `cancel_run.sh` (conditional)
- `build` (xcode-27): `setup.sh` → `certificates.sh` → `build.sh` → `release.sh`

`create_certs.yml` (xcode-27, validation inlined): `check_access.sh` → `check_match_secrets.sh` → `validate_secrets.sh` → `setup.sh` → `certificates.sh`

`add_identifiers.yml` (xcode-27, minimal): `setup.sh` → `identifiers.sh`

`validate_secrets.yml`:
- `validate-access-token` (ubuntu): `check_access.sh` → `check_match_secrets.sh`
- `validate-fastlane-secrets` (xcode-27): `validate_secrets.sh`

The `create_certs.yml` workflow no longer calls `validate_secrets.yml` as a
reusable workflow; the validation steps are inlined directly via the shared
scripts. `add_identifiers.yml` is intentionally minimal (it only provisions the
bundle identifiers and needs no certificate/secrets check). `validate_secrets.yml`
remains available as a standalone manually-triggered workflow.

## Job flow

Each **job** is drawn as a box that contains its **stages** (rectangular nodes);
diamonds are decision points.

### `build_LoopFollow.yml`

```mermaid
flowchart TD
    classDef ubuntu fill:#e8f0fe,stroke:#4285f4,color:#111;
    classDef mac fill:#fef7e0,stroke:#f9ab00,color:#111;

    subgraph CJ["check_status · ubuntu"]
        CA["Validate Access Token<br/>check_access.sh"] --> CSY["Sync upstream<br/>Fork-Sync action"]
        CSY --> CD["Date check<br/>check_date.sh"]
        CD --> CQ{"Monthly build due or<br/>new upstream commits?"}
        CQ -- "no (schedule)" --> CC["Cancel run<br/>cancel_run.sh"]
    end

    subgraph BJ["build · xcode-27"]
        B1["Setup Xcode / Match / deps<br/>setup.sh"] --> B2["Certificates<br/>certificates.sh"]
        B2 --> B3["Build & Archive<br/>build.sh"]
        B3 --> B4["Upload to TestFlight<br/>release.sh"]
    end

    CQ -- "yes" --> B1
    class CA,CSY,CD,CC ubuntu
    class B1,B2,B3,B4 mac
```

### `create_certs.yml` (validation inlined) and `add_identifiers.yml` (minimal) on `xcode-27`

```mermaid
flowchart LR
    subgraph CC["create_certs · xcode-27"]
        VA["Validate Access Token<br/>check_access.sh"] --> VM["Validate Match-Secrets<br/>check_match_secrets.sh"]
        VM --> VF["Validate Fastlane Secrets<br/>validate_secrets.sh"]
        VF --> SU["Setup<br/>setup.sh"]
        SU --> CER["Certificates<br/>certificates.sh"]
    end
    subgraph AI["add_identifiers · xcode-27"]
        SUA["Setup<br/>setup.sh"] --> IDN["Identifiers<br/>identifiers.sh"]
    end
```

### `validate_secrets.yml` (standalone)

```mermaid
flowchart LR
    subgraph AT["validate-access-token · ubuntu"]
        AA["Validate Access Token<br/>check_access.sh"] --> AM["Validate Match-Secrets<br/>check_match_secrets.sh"]
    end
    subgraph FS["validate-fastlane-secrets · xcode-27"]
        FV["Validate Fastlane Secrets<br/>validate_secrets.sh"]
    end
    AT --> FS
```

## Exit codes

Dedicated exit codes let workflows, logs and scripts distinguish failure modes.
On error, a script prints `::error::[exit N] <message>` and exits with the code.

| Code | Meaning |
|------|---------|
| 2 | Xcode selection failed |
| 3 | Fastlane Match table printer patch failed |
| 4 | `bundle install` failed |
| 5 | Runner clock sync failed |
| 10 | `fastlane certs` failed |
| 11 | `fastlane check_and_renew_certificates` failed |
| 12 | `fastlane nuke_certs` failed |
| 13 | Recreating the Distribution certificate failed |
| 14 | No valid certificate found and `ENABLE_NUKE_CERTS` is not `true` |
| 30 | A required environment variable is unset or empty |
| 40 | `fastlane build_LoopFollow` failed |
| 50 | `fastlane release` (TestFlight) failed |
| 60 | `TEAMID` is set but invalid (not 10 uppercase letters/numbers) |
| 61 | A Fastlane API-key secret (`FASTLANE_KEY_ID`, `FASTLANE_ISSUER_ID` or `FASTLANE_KEY`) is invalid |
| 62 | Unable to decrypt the Match-Secrets repository with `MATCH_PASSWORD` |
| 63 | App Store Connect requires an agreement/license to be accepted |
| 64 | `fastlane validate_secrets` could not complete the secrets check |
| 70 | `fastlane identifiers` failed |
| 80 | `GH_PAT` is unset or empty |
| 81 | Unable to connect to GitHub using `GH_PAT` |
| 82 | `GH_PAT` lacks the required `repo` scope |
| 83 | A private `Match-Secrets` repository could not be created/verified |
| 84 | Failed to cancel the current run |

Keep the codes in `lib.sh` and this table in sync when adding new failure modes.
