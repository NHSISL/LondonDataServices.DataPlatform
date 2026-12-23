# LondonDataServices.DataPlatform

This repository is the entry point for data engineers working across the
platform's independently versioned dbt repositories. It brings the projects
together as Git submodules and provides a shared development environment.

## Repository relationships

```mermaid
flowchart TB
    Platform["DataPlatform<br/>checkout and shared .venv"]
    Tooling["DataPlatformTooling<br/>Python dependencies and developer tools"]
    Share["OLIDS_Share<br/>shared dbt macros and resources"]
    EMIS["Transform.EMIS_OLIDS"]
    TPP["Transform.TPP_OLIDS"]
    Enrichment["Transform.OLIDS_Enrichment"]
    Marts["DataMarts"]

    Platform -->|submodule| Tooling
    Platform -->|submodule| Share
    Platform -->|submodule| EMIS
    Platform -->|submodule| TPP
    Platform -->|submodule| Enrichment
    Platform -->|submodule| Marts
    Tooling -.->|shared Python environment and tools| Share
    Tooling -.->|shared Python environment and tools| EMIS
    Tooling -.->|shared Python environment and tools| TPP
    Tooling -.->|shared Python environment and tools| Enrichment
    Tooling -.->|shared Python environment and tools| Marts
    Share -->|tagged dbt package| EMIS
    Share -->|tagged dbt package| TPP
    Share -->|tagged dbt package| Enrichment
    Share -->|tagged dbt package| Marts
    EMIS -->|tagged dbt package| Enrichment
    TPP -->|tagged dbt package| Enrichment
    Enrichment --> Marts
```

Arrows describe checkout or package dependencies, not necessarily data flows.
Tooling is a Python package, not a dbt package; Share supplies dbt resources
and is not the platform tooling package.

## Developer setup

On Windows, install Git and the Python version specified in
[Tooling's `PYTHON_VERSION`](LondonDataServices.DataPlatformTooling/PYTHON_VERSION),
available through the `py` launcher. Clone the platform and initialise all its
submodules, then run setup from the platform root:

```powershell
git clone --recurse-submodules https://github.com/NHSISL/LondonDataServices.DataPlatform.git
cd LondonDataServices.DataPlatform
. .\setup.ps1
```

For an existing clone, the root setup initialises submodules and updates them to
the latest commit on each configured branch (or the remote default branch when
none is configured). It refuses to update them when the platform or any
submodule has uncommitted changes.
Setup creates or reuses the root `.venv`, installs Tooling and its development
extras in editable mode, and installs the shared hooks. See the [Tooling README](LondonDataServices.DataPlatformTooling/README.md)
for prerequisites, Infisical installation and setup behavior.

Open `platform.code-workspace` in VS Code to use the root interpreter by
default. Activate it in a PowerShell session with:

```powershell
. .\.venv\Scripts\Activate.ps1
```

Each project setup script uses the same environment; run it from its submodule
after root setup. EMIS, Enrichment and DataMarts also initialise local DuckDB
fixtures and run dbt commands; their setup may replace fixture tables, so use
only disposable local data. Run `dbt deps` in the relevant dbt project when
package installation is needed.

Root setup accepts `-VenvDir` for an alternative environment. Pass the same
path to a project setup script; relative paths are resolved from the platform
root. Select that interpreter manually in VS Code, whose default remains the
root `.venv`. To activate through a project script, dot-source it with
`-Activate`.

The local Python, dbt and adapter version definitions live in Tooling. The
individual project `requirements.txt` files and current CI workflows still
maintain separate dependencies; those CI definitions have not yet been
migrated to the shared version source.

## Shared dbt packages

EMIS and TPP reference tagged Share releases over HTTPS. Enrichment references
tagged Share and EMIS releases. DataMarts currently uses the sibling Share
checkout because its required `date_from_parts` macro is not in the locally
available Share releases. Release that macro and verify compatibility before
switching DataMarts to a tagged Git dependency.

The Git URLs in the consumer manifests do not embed PATs. Anonymous
installation requires each remote repository and tag to be publicly readable;
visibility and remote access have not been verified. In addition, the EMIS
release currently consumed by Enrichment itself declares a Share URL requiring
a PAT. A new compatible EMIS release without that transitive dependency is
needed before the entire Enrichment dependency graph can be PAT-free. Private
repositories require a separately configured authorization mechanism.

To develop Share and a consumer together, explicitly replace that consumer's
Share Git entry in its local `packages.yml` with a `local` entry pointing to
the sibling Share project, then run `dbt deps`. For the projects in this
checkout, that entry is:

```yaml
- local: ../../LondonDataServices.OLIDS_Share/OLIDS_Share
```

This is a temporary working-tree
override, not the normal release dependency: preserve any existing edits,
restore the tagged declaration and regenerate the lockfile before committing.
Transitive dependencies can also require compatible changes or releases.

When publishing a Share release, manually update each consumer to a compatible
tag, regenerate its dbt package lock as applicable, and test that consumer
before merging. Tags and lockfiles should be treated as immutable; avoid
floating references. The projects currently use different releases and are
not automatically upgraded together.

## CI/CD direction

The intended design is for each dbt project repository to own its GitHub Actions
or Azure DevOps pipelines. A job would check out the platform, Tooling and only
the project submodules it needs, then reuse versioned pipeline templates from
Tooling. Projects may have multiple dataset-specific refresh schedules. CI
jobs would use isolated environments built from the same shared dependency
definitions rather than sharing a physical developer venv.

This is a future architecture, not the current implementation: the existing
root setup initialises all submodules, and existing GitHub workflows manage
their own dependencies. Selective checkout, reusable templates, cross-repository
access and pipeline version pinning remain to be designed and implemented.

The existing workflows require the GitHub App client ID in the Actions variable
`OL_DE_CI_APP_CLIENT_ID` and its private key in the Actions secret
`OL_DE_CI_APP_PRIVATE_KEY`.
The app must be installed with access to the platform and its submodules; the
submodule bump workflow also needs permission to write contents and pull requests.
