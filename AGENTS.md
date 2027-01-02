# Instructions for Agents

This repository defines helm charts for deploying Rotational services to Kubernetes, published to <https://helm.rotational.dev>. Merging to `main` releases charts, so treat every change as something that will ship.

## Repository layout

```
charts/<name>/          one directory per chart
  Chart.yaml            chart version, appVersion, dependencies
  Chart.lock            locked dependency versions (committed, if there are dependencies)
  charts/               built dependency archives (*.tgz, ignored by git)
  values.yaml           defaults, documented with comments
  ci/all-values.yaml    values that ct uses to lint and install the chart
  tests/                helm-unittest suites, excluded from the package
  templates/            _helpers.tpl, _environment.tpl, workload, service, ingress, NOTES.txt
  README.md             usage and upgrade notes
.github/workflows/      tests.yaml (pull requests), release.yaml (push to main)
.github/pull_request_template.md
.github/ci/             install test fixtures; options and exceptions for the manifest checks
.github/dependabot.yml  weekly updates for the actions, which are pinned to commit SHAs
cr.yaml                 chart-releaser configuration (charts are signed)
artifacthub-repo.yml    Artifact Hub metadata
scripts/create.sh       creates a chart from a scaffold
scripts/check-dependencies.sh  rejects unpinned dependencies (CI runs it and its test)
scripts/install-tools.sh       downloads the pinned check tools into bin/
scripts/check-templates.sh     runs the helm-unittest suites
scripts/check-manifests.sh     renders charts with optional settings and checks the output
.kube-linter.yaml       kube-linter configuration
starters/<scaffold>/    scaffolds for new charts
README.md               usage, chart index and developer guide
cspell.json             spelling configuration and accepted words
```

Not every chart has every file.

### Chart dependencies

Charts depend on the published copies of each other. Give every dependency an exact `version`, such as `1.0.0`, and `repository: https://helm.rotational.dev`. Do not use a version range or a `file://` path; CI rejects both.

| Chart | Used by |
|---|---|
| `telemetry` (library) | `beacon`, `endeavor`, `honu`, `quarterdeck` |
| `quarterdeck` | `endeavor` |
| `genoa` | `endeavor` |
| `regioninfo` | `geoping` |

The scaffolds in `starters/` also depend on `telemetry` and `regioninfo`.

## Conventions

- Configure applications through environment variables, usually defined in `templates/_environment.tpl` with the application's prefix (e.g. `HONU_`, `QD_`). Confirm names, defaults and required settings against the application's source **at the release tag you are deploying**.
- Do not hard code secrets. Let sensitive settings come from an existing secret, following the `{value: "", secretKeyRef: null}` pattern in `charts/quarterdeck/values.yaml`.
- Ingresses are Traefik `IngressRoute` objects, not Kubernetes `Ingress` objects. Charts from the scaffold can use a Gateway API `HTTPRoute` instead.
- Use `pod.annotations`, `pod.labels`, `pod.securityContext` and `containers.securityContext` in values.
- Fail at render time, with `required` or `fail`, when a missing or inconsistent value would stop the application from starting.
- Document each new value with a comment in `values.yaml`.
- `ct lint` checks YAML style: end `Chart.yaml` and values files with a newline, and put two spaces before a trailing comment.
- Match the style of the chart you are editing. The developer guide in `README.md` prefers `global` and `app` value blocks and a ConfigMap for non-secret environment variables in new charts; many existing charts predate this.

### Versioning

`appVersion` is the application release without the `v` prefix, and is the default image tag. Check that the image tag exists before using it.

Every change to a chart needs a new `version` in its `Chart.yaml`; CI rejects the pull request otherwise. This includes changes to the values files in its `ci/` directory: the release workflow also treats the chart as changed, and fails if it tries to publish an existing version. The chart version does not need to match `appVersion`.

The chart version describes changes to the chart, not to the application. A change is **breaking** when a `values.yaml` file written for the previous chart version no longer works, for example because a field was renamed or a new required value has no reasonable default. A breaking change in the application is not by itself a breaking change in the chart.

Adding or removing a field in `values.yaml`, or updating a chart dependency, is not breaking if the previous file still works.

| Change | Increment |
|---|---|
| Bug fix | patch |
| Any other change that is not breaking: new templates, added or removed values, dependency updates | minor |
| Breaking change | major |

While a chart is below 1.0.0, a breaking change increments the minor version instead.

A released version is never republished.

## Adding a chart

1. Run `scripts/create.sh [scaffold] <name>` to create `charts/<name>` from `starters/<scaffold>`, which is `deployment` if omitted. CI lints a chart generated from each scaffold.
2. Fill in `description`, `appVersion` and `sources` in `Chart.yaml`.
3. Write `values.yaml`, the templates, `README.md` and `templates/NOTES.txt`.
4. Add `ci/all-values.yaml` with enough values to install the chart in an empty cluster. It must not contain real credentials.
5. Add template tests in `tests/`, and an option in `.github/ci/options/<name>/` for each optional setting that the common options do not cover.
6. Add the chart to the list in the root `README.md`.
7. Run the checks below.

## Removing a chart

1. Check the dependency table above. Remove or replace the dependency in every chart that uses this one.
2. Delete `charts/<name>`.
3. Remove the chart from the list in the root `README.md` and from the dependency table.
4. Delete `.github/ci/options/<name>`, and the chart's lines in `.github/ci/known-failures.txt` and `.github/ci/kube-linter-exemptions.txt`.

Versions that were already released stay in the chart repository.

## Updating a chart

1. Compare the application's configuration between the current `appVersion` and the new release: added, renamed, removed and newly required settings, plus changes to ports, probes, storage paths and data formats.
2. Update the templates, `values.yaml`, `ci/all-values.yaml`, the chart's `README.md` and `templates/NOTES.txt`. Call out breaking changes and data migrations in the README and the pull request.
3. Bump `version`, and `appVersion` if the application changed. A change to `tests/` also needs a new version.
4. If you changed a chart that others depend on, its dependents keep the version they pin. Release the change in two steps:

   1. Merge the pull request for the shared chart, and wait for the release workflow to publish it.
   2. In a later pull request, set the new version in each dependent's `Chart.yaml`, refresh its lock file, and bump its `version`:

      ```sh
      helm repo update rotational
      helm dependency update charts/<dependent>
      ```

   A dependent cannot pin a version that is not published yet. Commit the new `Chart.lock`; a stale lock fails CI.
5. Run the checks below.

## Checking charts

CI uses Helm v4.3.3 and [chart-testing](https://github.com/helm/chart-testing) (`ct`). Run these from the repository root.

```sh
# Add the repository CI uses, once
helm repo add rotational https://helm.rotational.dev

# Build dependencies (charts with a Chart.lock)
helm dependency build charts/<name>

# Check that dependencies are pinned
scripts/check-dependencies.sh

# Lint and render
helm lint charts/<name> -f charts/<name>/ci/all-values.yaml
helm template --debug test charts/<name> -f charts/<name>/ci/all-values.yaml

# What CI lints: changed charts, version increments, YAML style and maintainers
git fetch origin main
ct list-changed --target-branch main
ct lint --target-branch main
```

Omit `-f` for a chart without `ci/all-values.yaml`. Library charts (`telemetry`) can be linted but not rendered.

`helm template` only renders the default paths. Also render with optional features turned on using `--set` (ingress, TLS, secret references), and read the output.

### Template and manifest checks

These run on every pull request, for every chart. Install the tools once, and again when their versions change, then run the checks:

```sh
scripts/install-tools.sh     # helm-unittest, kubeconform and kube-linter, into bin/
scripts/check-templates.sh   # or name charts: scripts/check-templates.sh charts/<name>
scripts/check-manifests.sh   # likewise
```

The checks build dependencies with the `rotational` repository added above. `check-manifests.sh` downloads schemas from GitHub. If you change a check script, run its `scripts/test-check-*.sh` too.

**Template tests** are [helm-unittest](https://github.com/helm-unittest/helm-unittest) suites in `charts/<name>/tests/*_test.yaml`. Test conditional logic: required values, `fail` messages and what each setting changes. See `charts/honu/tests` for an example. The first time a chart gets tests, add `/tests/` to its `.helmignore`. Keep the leading slash, which leaves `templates/tests/` in the package.

**Manifest checks** render each chart, and one generated from each scaffold, with its CI values and then with each option added. An option is a values file in `.github/ci/options/common/` (every chart) or `.github/ci/options/<chart>/` (one chart; `check-<scaffold>` for a generated one). Every render must succeed, pass `kubeconform` against the Kubernetes, Traefik, cert-manager and Gateway API schemas, and pass `kube-linter`.

Two files list the exceptions. The check also fails when an exception is no longer needed, so remove the line with your fix.

| File in `.github/ci/` | Each line | Lists |
|---|---|---|
| `known-failures.txt` | `<chart> <option>` | renders that fail because of a defect |
| `kube-linter-exemptions.txt` | `<chart> <check>` | checks that a chart does not pass yet |

Fix a new finding rather than adding an exception. An exemption covers the whole chart, so it also hides later instances of the same problem. A new chart from the `deployment` scaffold does not pass every `kube-linter` check: set its security contexts and resources in `values.yaml`.

Dependabot does not update the tool or schema versions. The tool versions and checksums are in `scripts/install-tools.sh`. The schema commits and Kubernetes version are in `scripts/check-manifests.sh`; when the `helm/kind-action` version changes, set the Kubernetes version to that of its `kind` cluster.

### Install test

CI also installs changed charts in a `kind` cluster. **`ct install` and `helm install` use your current kubectl context, which may be a shared or production cluster.** Use a throwaway cluster with its own kubeconfig:

```sh
export KUBECONFIG="$(mktemp -d)/kubeconfig"
kind create cluster --name charts-test --kubeconfig "$KUBECONFIG"
.github/ci/setup.sh
ct install --charts charts/<name> --namespace charts-ci
kind delete cluster --name charts-test --kubeconfig "$KUBECONFIG"
unset KUBECONFIG
```

`.github/ci/setup.sh` installs cert-manager and the Traefik resource types, then creates Postgres and the placeholder Secrets that the `ci/all-values.yaml` files refer to (`.github/ci/fixtures.yaml`). It refuses to run outside a `kind` cluster. If a chart's CI values need a new Secret, add it there with a placeholder value.

Run these in one shell so that `KUBECONFIG` stays set. A ready pod does not show that the application works: for behavior you changed, such as authentication or TLS, install with `helm install`, port forward and make requests.

### Spelling

[cspell](https://cspell.org) checks Markdown and text files, and the comments in YAML files and templates. Run it from the repository root:

```sh
cspell lint --no-progress
```

Do not pass file paths or `.`, which would also check files outside the configured list. To check only some files, name them, for example `cspell lint charts/<name>/README.md`.

Fix misspellings. Add a correct word or identifier that `cspell` does not know to `words` in `cspell.json`. CI does not run this check, so run it before opening a pull request.

## Documentation

- Use `cspell` to ensure spelling is correct; maintain the `cspell.json` file for correct spellings of words or variable names that `cspell` does not recognize.
- Lists in `cspell.json` should be ordered alphabetically.
- Use the `readable-prose` skill for creating documentation, if it is available.
- **Root `README.md`:** keep the "Available Charts" list current. Add a chart when you create it and remove it when you delete it. Put services under "Services" and charts used by other charts under "Subcharts (Tools)", each linking to the chart's `README.md`.
- **Chart `README.md`:** every chart has one. Say what the chart deploys, how to install it, which values are required and which secrets must exist. Describe breaking changes and how to upgrade.
- **`templates/NOTES.txt`:** Helm prints it after an install or upgrade. Tell the user how to reach the application, and warn about configuration that leaves it unusable. Update it when ingress, service, TLS or authentication settings change. Library charts do not need one.

## Releases

Merging to `main` runs `.github/workflows/release.yaml`. It packages and signs the charts that changed since the latest tag, creates a GitHub release for each and then adds them to `index.yaml` on the `gh-pages` branch. Its last step fails if any chart version on `main` is missing from the index.

If a run fails after creating some releases, those versions are not in the index, and rerunning stops on the releases that already exist. Ask before deleting anything. To recover, delete each release the failed run created, with its tag, and rerun the workflow:

```sh
gh release delete <name>-<version> --cleanup-tag
```

Do not set `skip_existing`: a rerun would index the digest of a rebuilt package, which does not match the file already released. Never delete a release that is in the index.

## Pull requests

- Work on a branch; never push to `main`.
- Fill in `.github/pull_request_template.md`, checking only what you did.
- Confirm the `Lint and Test Charts` check passes with `gh pr checks --watch`.
- We use Shortcut for project management; Shortcut stories are referred to as SC-XXXX
  where XXXX is the story number.
- If working on a Shortcut story make sure the branch is sc-XXXX/feature where XXXX is
  the story number and feature is a slugified short description of the feature.
- If working on a Shortcut story add "FIXES SC-XXXX" to the body of the git commit
  message.
- When working on a story, make sure it is added to the current sprint, assigned an
  owner if not already assigned, and moved to the "Working on it" state.
- Ensure all stories being worked on have an effort estimate of 1, 2, 3, 5, or 8 points.
- Start commit subjects and PR titles with a bracket prefix for the type of change:
  [FEAT] for features, [FIX] for bug fixes, or [CHORE], [DOCS], [STYLE],
  [REFACTOR], [PERF], or [TEST] where appropriate. This is not the `feat:` style of
  conventional commits.

### Git and attribution

- Don't stage or commit anything unless I explicitly ask you to. Saying "next step",
  or running a skill whose purpose is to commit, counts as asking.
- Never add attribution to commits, pull requests, or drafted text. That means no
  "Generated with ..." footers and no Co-Authored-By trailers.
- Never commit secrets such as `.env` files or local `*.db` databases.
- All git commits must be signed; prompt the user to unlock the gpg agent if needed.

## Improve these instructions

Suggest improvements only when a task reveals a concrete, reusable gap or conflict.
Explain the proposed change and ask before editing unless already requested. Otherwise
stay silent: do not announce "no improvements," invent suggestions, or repeat guidance
already captured here. Keep this general so that any local or remote agent can use it
as a reference, no matter the provider.
