# sharepointr tests

Most tests are offline: they use mocked Microsoft Graph and SharePoint REST
responses and run anywhere. Live tests call Microsoft Graph and SharePoint
and skip unless configured.

## Configuring live tests

Set these environment variables, for example in a `.Renviron` file in the
package root (it is gitignored; restart R after editing it):

```sh
# Required for every live test: a site you can edit
SHAREPOINTR_TEST_SITE_URL=https://contoso.sharepoint.com/sites/sharepointr-tests

# Run tests that create, change, or delete lists, libraries, files, and items
SHAREPOINTR_TEST_WRITE=true

# Needed when tests run outside an interactive session (Rscript, CI, agents)
SHAREPOINTR_TEST_LIVE=true

# Optional
SHAREPOINTR_TEST_TEAM=My Team            # Teams test (interactive only)
SHAREPOINTR_TEST_PLAN_ID=abc123          # Planner tests
SHAREPOINTR_TEST_SWEEP_HOURS=6           # see "Cleanup"; 0 turns it off
```

With only `SHAREPOINTR_TEST_SITE_URL` set, read-only live tests run and write
tests skip. `SHAREPOINTR_TEST_PLAN_ID` must be a plan in the Microsoft 365
group connected to the test site. The Teams test only runs in an interactive
session, since getting a team can start a new browser login.

Live tests skip unless the session is interactive, service-principal
credentials are set, or `SHAREPOINTR_TEST_LIVE=true`. They also skip if port
1410 is in use. A stale cached login can start a browser login that never
finishes and keeps that port, which makes every later login on the machine
fail with `address already in use`. Find the process with
`lsof -nP -iTCP:1410` and stop it.

Tests that need files upload them to the shared test folder: Word and Excel
files bundled with the officer and readxl packages, under names with an
emoji, spaces, and `%` to test URL encoding.

### Login

Live tests never start an interactive login (in a non-interactive session it
would hang). They skip unless one of these is available:

- A cached Microsoft365R login: run `Microsoft365R::get_sharepoint_site()`
  interactively once.
- Service principal credentials: `CLIMICROSOFT365_TENANT`,
  `CLIMICROSOFT365_AADAPPID`, and `CLIMICROSOFT365_AADAPPSECRET`. Tests of
  functions that use the SharePoint REST API (views, recycle bin, some column
  types) fail with these credentials. sharepointr gets a REST token by
  exchanging the refresh token of a delegated (user) login, and a client
  credentials login has none. SharePoint also rejects app-only tokens
  requested with a client secret: app-only REST access needs a certificate
  ([Microsoft docs](https://learn.microsoft.com/sharepoint/dev/solution-guidance/security-apponly-azuread)),
  which sharepointr doesn't support yet.

### Permissions

Write tests need Edit permission on the site and permission to create and
delete lists and libraries. Deleted test items are removed from the site's
first-stage recycle bin; the second-stage (site collection) recycle bin needs
a site collection admin.

## Which site to use

Use a site set aside for testing if you can. Test lists and libraries appear
in Site contents and the site activity feed while the tests run, and their
creation and deletion are visible to other people on the site.

## Shared fixtures

To keep activity on the site low, write tests share one folder in the
site's default document library and one list (built from
`testthat/fixtures/test-list.yaml`), each created on first use and deleted
when the run ends. Tests add their own files and items there. Tests that
change columns, views, or list settings create their own list.

When you run a single test interactively (after `devtools::load_all()`),
cleanup of the shared folder and list is deferred to the global
environment: run `withr::deferred_run()` when you're done.

## Cleanup

Every list, library, folder, and file a test creates has a name that starts
with `sharepointr-test-` and is permanently deleted when the test ends. If R
ends during a test, cleanup doesn't run. So the first write test in a run
also deletes `sharepointr-test-*` lists, libraries, top-level folders in the
default library, and recycle bin items older than
`SHAREPOINTR_TEST_SWEEP_HOURS` (default 6).
