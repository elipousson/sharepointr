# TODO

Combined from three untracked files (`TODO.md`,
`TODO-permissions-and-column-types.md`, and
`TODO-baltimoreCIP-upstream-proposals.md`) on 2026-12-16. Each item was
checked against the code at c9a9bf0. Notes from that check are marked
**Checked:**. Untracked on purpose.

## Contents

| Part | Topic | Kind |
|----|----|----|
| A | List item `coerce`, `unmatched_fields`, and `validate` follow-up | Live tests, design decisions, tests, docs |
| B | List permissions and list write settings | Feature |
| C | Hyperlink, picture, thumbnail, and term columns in list definitions | Bug (data loss) |
| D | Bugs | Bug |
| E | Features suggested by baltimoreCIP-Project-List workarounds | Features |
| F | Portable live tests | Tests, test infrastructure |

## Priority (set 2026-12-16)

Status at the end of 2026-12-16: items 1, 2, 3, and 5 are done and on
`main` (plus C4 column creation and values, and the multi-value lookup
ID fix). Part A is next. Small leftovers: D4, D5, C0b. Added 2026-12-22:
D6 (hung interactive login in live tests; see also F).

From a code review of C, D, and `dev/issues.md` on 2026-12-16:

1.  **C0**: stop
    [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
    from planning a delete for live columns whose type it can’t read.
    With `sync_sp_list(delete = TRUE)` this deletes the column and its
    values, and list columns have no recycle bin. Small, self-contained
    fix; do it first.
2.  **D1**: add an encoded `query` argument to the REST helpers. Every
    current call site encodes by hand, so nothing is broken today, but
    the C1 REST lookup needs it.
3.  **C1–C3**: fill in column types from the REST API, then fix the YAML
    merge rule that depends on the old behavior.
4.  **Part A**, in order: live test, then the test gaps, then the design
    decisions and docs.
5.  **D2**
    ([`get_sp_plan()`](https://elipousson.github.io/sharepointr/reference/sp_plan.md)
    URL branch): small, low impact; fix when nearby.
6.  **B and E**: later.
7.  **F** (added 2026-12-17): F1–F2 first (config and helpers), then F5
    (synthetic URLs, offline only), then F3–F4. The on-hold test cleanup
    in A moved to F6.

------------------------------------------------------------------------

## A. List item `coerce`, `unmatched_fields`, and `validate`

Left over from the session that added `coerce`, `unmatched_fields`, and
`validate` to the list item functions (commits 3d07663 and e35c64d).

### Waiting on a live test

**Checked:** `dev/test-validate-rules.R` exists, but
`dev/test-validate-rules-results.md` doesn’t, so the test hasn’t been
run (or its results weren’t saved). `check_sp_list_values()`
(`R/sp_list_item.R:2344`) still makes only the required rule a warning;
every other rule is an error with `validate = "error"`.

Run `dev/test-validate-rules.R` on a test site (it creates and deletes a
scratch list) and read `dev/test-validate-rules-results.md`. **Done
2026-12-17 on DOP-ALL; committed in 13af57a.** Graph stored every rule
break as typed (6 chars in a `maxLength = 5` column, 11 and -1 outside
0–10, 2.5 in a no-decimals column, `C` and `a` for choices `A`/`B`,
missing required values). The only rejection: a single line of text
value over 255 UTF-16 units (“Invalid request”), whatever `maxLength`
is. Multiple lines of text took 5000 characters.

For each rule where SharePoint accepts the value, change it to a warning
like the required rule (`check_sp_list_values()` and
`report_sp_list_value_hits()` in `R/sp_list_item.R`), and update the
`validate` help text and NEWS. Rules to decide: `maxLength`, number
range, and choices.

Note what SharePoint stores for each case (truncated, changed, kept as
typed) and whether `2.5` in a no-decimals number column is rounded or
rejected.

### Unverified

Choice case-matching (`a` was stored as `a`, not matched to `A`): the
`Interval` values were fixed upstream before uploading, so it is not
known whether SharePoint accepts `snapshot` for the choice `Snapshot`.
The test script includes a lowercase case (`a` for choice `A`).

Missing required values (absent, `NA`, `""`, update to `NA` all stored
with no value) are only confirmed as accepted for the
`AgencyPerformanceMeasures` upload (`MeasureDescription` and
`MeasureType`). The test script covers absent, `NA`, empty string, and
update to `NA`.

(Done 2026-12-17, `dev/test-coerce-validate-e2e.R`: coerce basic on
create and update, validate warn/error, all as expected.) `coerce` and
`validate` have not been run end to end with writes against a real list.
Only read-only checks (column definitions, building the list from a list
item object) were run live.

(UTF-16 units: 128 emoji in a 255 column was rejected; now counted that
way by `sp_text_length()`.) How SharePoint counts text length (the check
uses [`nchar()`](https://rdrr.io/r/base/nchar.html); it may count UTF-16
units).

### Deferred design decisions

Choice case-matching (e.g. `snapshot` to `Snapshot`): left out of
`coerce` because it depends on the choice list. If wanted, add it to
`validate` as a “did you mean” hint. A package option was considered but
not chosen (hidden state that changes what is written).

Lookup resolution: converting emails or display names to lookup IDs
needs API calls. Idea: a later `coerce = "lookup"` level that builds on
`"basic"`. Only the integer conversion of `*LookupId` values is built.
**Checked:** the original note pointed to `sp_user_id_as_lookup_id()`
and `fmt_person_lookup_id_values()` and a bug in `dev/issues.md`. Those
functions were removed in a217b6c, so that bug no longer applies. Build
on the current functions instead:
[`update_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md),
[`update_sp_list_person_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md),
[`fmt_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md),
and the internal `match_lookup_ids()` (`R/sp_list.R`,
`R/sp_user_info.R`).

Failed conversions: values `coerce` can’t convert only warn, even with
`validate = "error"`. Decide if they should become violations.

The FIXME in `match_sp_list_field_names()` (`R/sp_list_item.R:1040`):
should `unmatched_fields = "error"` also require every list field to be
present in `data` (the opposite direction)? Unresolved.

A person column supplied as `PreparedBy` instead of
`PreparedByLookupId`: Graph dropped the value without an error. Fixed in
13af57a: with `coerce` other than `"asis"` the field is renamed to
`{name}LookupId` with a message.

Mixed names for the unmatched-names argument were weighed (`unmatched`,
`unmatched_cols`, `unmatched_fields`); `unmatched_fields` with `"keep"`
was chosen. Revisit only if it reads badly in practice.

### Tests

(Done in 13af57a for the plural and single functions, data frames and
records, batch and not;
[`update_sp_item_properties()`](https://elipousson.github.io/sharepointr/reference/sp_item_properties.md)
only passes `validate` through.) Close gaps in the plural functions: no
test that `validate = "error"` stops
[`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
/
[`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
before anything is sent; nothing for `create_sp_list_item(.validate)`,
`update_sp_item_properties(validate)`, or validation of list-of-records
input. **Checked:** still true. The only test through the exported
functions (`tests/testthat/test-sp_list_item.R:1724`) checks that valid
data passes and that a bad `validate` value errors.

**Moved to F6.** Thin out and focus the tests (added in the two
commits). The coercion and checker tests (`coerce_sp_list_values()`,
`check_sp_list_values()`, `sp_list_col_specs()`,
`sp_unmatched_fields_arg()`) overlap with each other and test internals;
consider keeping a few behavior tests through the exported functions and
dropping the rest. Two snapshot tests cover the validation messages.

### Docs and cleanup

`vignettes/sp-lists.Rmd` is knitted output: re-knit from
`sp-lists.Rmd.orig`. **Checked:** the sf example already has
`coerce = "geometry"` in both files (edited in 3d07663), but the knitted
file was edited by hand, so the re-knit is still needed to confirm the
example runs. The vignette still doesn’t mention `unmatched_fields` or
`validate`, and mentions `coerce` only in the sf example.

(Folded in 2026-12-17.) `sfc_cols_as_wkt()` (`R/sp_list_item.R:2111`) is
now only called by `coerce_sp_list_values()` and could be folded into it
(a test calls it directly, `tests/testthat/test-sp_list_item.R:117`).

[`update_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
can’t share column definitions across a loop of calls (documented in the
“Single item functions” section). Revisit if a shared-metadata option is
wanted.

**Moved to F6.** Decide whether to track `dev/` (including
`dev/test-validate-rules.R`); it is untracked.

------------------------------------------------------------------------

## B. List permissions and list write settings

Came up while cleaning up lists migrated from DOP-ALL to DOP-Shared
(project folder: `~/Projects/00_dop/dop-shared`, 2026-12-16). Needed for
`dnu-lists.R` in that project, which renames six DOP-ALL lists with a
“DNU -” prefix and then makes them read only.

**Checked:** not started.
[`update_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
(`R/sp_list.R:872`) still only takes `display_name` and `description`,
and nothing in `R/` uses `roleassignments`, `breakroleinheritance`, or
`WriteSecurity`.

### Status (2026-12-17)

Done:
[`list_sp_permissions()`](https://elipousson.github.io/sharepointr/reference/list_sp_permissions.md)
(Graph read path, 5824b9c) and
`update_sp_list(settings = sp_list_settings(item_read =, item_write =))`
(REST `ReadSecurity` / `WriteSecurity`).
`sp_list_settings(item_write = "none")` covers the `dnu-lists.R`
read-only need.

Decided: list properties go in a separate `settings` argument
([`sp_list_settings()`](https://elipousson.github.io/sharepointr/reference/sp_list_settings.md)),
and access grants in a `permissions` argument (`sp_permissions()`,
shared by lists, items, and later drive items). No `sp_read_only()`
preset. Details and live findings: `dev/permissions-design.md`.

Role assignment reads and writes with REST need an app registration with
delegated `Sites.FullControl.All`; the default Microsoft365R app only
has `Sites.Manage.All` (403 even for site owners).

Later: consider moving
[`create_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)’s
`hidden` and `content_types` arguments (Graph `listInfo`) into
[`sp_list_settings()`](https://elipousson.github.io/sharepointr/reference/sp_list_settings.md)
(with a deprecation), so every list setting has one home. They’d be set
with Graph on create rather than REST, and
[`update_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
could then change `hidden` too (Graph PATCH works for `list.hidden` and
`list.contentTypesEnabled`, see the graph-column-limits notes).
`template` can’t be changed after creation, so it probably stays an
argument. Also decide whether
[`sp_list_settings()`](https://elipousson.github.io/sharepointr/reference/sp_list_settings.md)
maps to the YAML `list:` block for
[`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
/
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md).

Later: `create_sp_list(settings =)`.

**Break and reset permission inheritance (needed for `dnu-lists.R`,
added 2026-12-17).** Confirmed: “DOP - ALL Members” has Edit, which
includes Manage Lists, so `sp_list_settings(item_write = "none")`
doesn’t stop members from editing the six DOP-ALL lists. It only blocks
Contribute users. The soft read only isn’t enough here; the strict one
is needed (see “3. Read only” in `dev/permissions-design.md`). Scope:

- Break inheritance on a list:
  `POST lists(guid'...')/breakroleinheritance(copyRoleAssignments=true,clearSubscopes=true)`.
  Copy the assignments so owners and other principals keep access until
  they’re downgraded.
- Reset inheritance: `POST .../resetroleinheritance`. This is the undo,
  and it puts back the site’s permissions exactly. It only undoes
  cleanly if the list inherited before; refuse it (or warn) when the
  list already had unique permissions.
- Downgrade after breaking: for each principal not in `except` (default:
  the site’s owners group), remove Edit/Contribute/Design bindings with
  `removeroleassignment(principalid=, roledefid=)` and add Read with
  `addroleassignment(...)` if nothing is left. Look up role definition
  ids by `RoleTypeKind` (Read 2, Contribute 3, Edit 6, Design 4, Full
  Control 5), not by name.
- Interface: fits the decided `permissions` argument
  (`update_sp_list(permissions = sp_permissions(inherit = FALSE, ...))`)
  plus `sp_grant()`. Decide whether breaking inheritance and downgrading
  are one `sp_permissions()` call (e.g. `inherit = FALSE, copy = TRUE`
  with grants that set everyone else to Read) or a step-by-step API.
  Preview the planned changes (like
  [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md))
  and return the role assignments before and after.
- **Prerequisite:** reading role assignments and every write here need
  an app registration with delegated `Sites.FullControl.All` (admin
  consent) passed to `get_sp_site(app = ...)`; the default Microsoft365R
  app gets 403 even for site owners (see the design doc’s live
  findings). Find out whether BCIT will consent to that scope before
  building, and document it as a requirement.
- Live test: break, downgrade, check with
  [`list_sp_permissions()`](https://elipousson.github.io/sharepointr/reference/list_sp_permissions.md),
  and reset on a scratch list (F6). Check what Graph reports as “write”
  versus Edit/Contribute once role assignments can be read with REST
  (the open **verify** item).
- If the app scope isn’t available, the fallback for `dnu-lists.R` is
  doing this by hand in each list’s permission settings.

### Use case

Make a list read only after its contents have been migrated, without
deleting it. Today
[`update_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
can only change `displayName` and `description` (Graph). The project
script reads `WriteSecurity` with the internal `sp_list_rest_request()`
and calls a placeholder `update_sp_list(write_security = "none")` that
doesn’t exist.

The name `write_security` was rejected: it mirrors the REST property
name but says little about what it does, and a one-off argument doesn’t
leave room for the rest of the permission options. Design the permission
tooling first, then decide whether list write settings belong in it or
in
[`update_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md).

### What the APIs offer

Check each item against current docs before building; some of this is
from memory.

**List settings (SharePoint REST `SP.List` properties, MERGE on
`_api/web/lists(guid'...')`)**

- `WriteSecurity`: item-level “Create and Edit access”. 1 = all items, 2
  = only items the user created, 4 = none. With 4, only users with
  Manage Lists permission (e.g. site owners) can create or edit items.
  Lightweight and reversible, but doesn’t stop owners or flows running
  as an owner.
- `ReadSecurity`: item-level “Read access”. 1 = all items, 2 = only
  items the user created.
- Related settings that could share the same interface:
  `EnableModeration` (content approval), `EnableVersioning`,
  `MajorVersionLimit`, `EnableMinorVersions`, `DraftVersionVisibility`,
  `ForceCheckout`, `Hidden`, `NoCrawl` (exclude from search),
  `EnableAttachments`.
- Observed on the six DOP-ALL lists: `WriteSecurity = 1`,
  `ReadSecurity = 1`, `HasUniqueRoleAssignments = FALSE`.

**Role assignments (SharePoint REST)**

- `HasUniqueRoleAssignments` on a web, list, or item.
- `breakroleinheritance(copyRoleAssignments=true|false, clearSubscopes=true|false)`
  and `resetroleinheritance` on a list or item.
- `roleassignments` (with `$expand=Member,RoleDefinitionBindings`),
  `roleassignments/addroleassignment(principalid=, roledefid=)`, and
  `roleassignments/removeroleassignment(principalid=, roledefid=)`.
- Role definitions: `_api/web/roledefinitions` and
  `roledefinitions/getbyname('Read')`. Built-in levels include Full
  Control, Design, Edit, Contribute, Read, Restricted View, and Limited
  Access. Look up ids by name, since sites can have custom levels.
- Principals: `_api/web/sitegroups`, `associatedownergroup`,
  `associatedmembergroup`, `associatedvisitorgroup`, `siteusers`, and
  `ensureuser` (to get a principal id for a user or Entra group by login
  name or email).
- Item-level permissions: the same endpoints on `items(<id>)`.

A “strict” read only is: break inheritance (copying assignments), then
replace every Edit/Contribute/Design binding with Read, keeping owners
at Full Control. That should be reversible with `resetroleinheritance`.

**Microsoft Graph**

- Check whether v1.0 or beta supports role assignments on lists or list
  items. As far as I know it doesn’t, which is why this would be REST
  like the view functions.
- `sites/{id}/permissions` is for app access (Sites.Selected), not user
  permissions.
- Drive item permissions (`drives/{id}/items/{id}/permissions`,
  `invite`, `createLink`) cover files and folders in libraries. Check
  what Microsoft365R already offers for drive items so the list and
  drive interfaces are consistent.

**Other ways to lock content**

- Retention labels that mark items as records (Purview). Probably out of
  scope.
- Site lock state (`ReadOnly`, `NoAccess`): tenant admin only. Out of
  scope.

### Design questions

Scope: site, list, item, and drive item permissions in one family of
functions, or start with lists and leave room for the rest?

Names. Possible patterns to compare, e.g. `list_sp_list_permissions()` /
`update_sp_list_permissions()`; `get_sp_role_assignments()` /
`add_sp_role_assignment()` / `remove_sp_role_assignment()`;
`break_sp_permission_inheritance()` /
`reset_sp_permission_inheritance()`. Keep them consistent with the view
functions (`list_`, `get_`, `create_`, `update_`, `delete_`).

A higher-level helper for the common case (e.g. “make this list read
only for everyone except owners”) built on the lower-level functions,
with a preview of the changes like
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md).

List settings: add named arguments to
[`update_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
for a few settings (names based on what they do, not the REST property
names), a `settings` list of REST properties, or a separate function?
Should list settings also be part of the YAML list definition (and so
[`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
/
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md))?

Principals: accept emails, login names, SharePoint group names, and ids?
Use `ensureuser` to resolve users and Entra groups.

Return values: a data frame of role assignments (principal, type, role)
before and after, so scripts can save a record of the change.

Reversibility: document how to undo each change (reset inheritance, set
`WriteSecurity` back to 1).

Permissions needed: changing role assignments needs Manage Permissions
on the list; note this in the docs like the recycle bin functions.

Tests: the REST calls can be mocked like the view functions; plan a live
test on a scratch list (see F6).

Fix the REST query encoding bug (D1) first; permission requests use
`$expand` and `$filter`.

------------------------------------------------------------------------

## C. Hyperlink, picture, thumbnail, and term columns in list definitions

### Problem

The Graph API doesn’t return a column type facet for hyperlink, picture,
thumbnail, and term columns.
[`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
warns and drops any column without a type key, so these columns are left
out of the definition. There’s no option to include them. In the
DOP-Shared lists, 31 columns were skipped, e.g. `URL`, `SiteLogo`,
`Images`, `MeetingWebsite`, and the `LegacyItemUrl` columns (full list
in `~/Projects/00_dop/dop-shared/schema/list-fields/README.md`). They
can’t be renamed or deleted with
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
until they’re in a definition.

**Checked:** still a gap. The warning is in `R/sp_list_yaml.R:889`;
`sp_list_live_columns()` (`R/sp_list_yaml.R:972`) reads only Graph
metadata, and the
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
help (`R/sp_list_sync.R:41`) documents the limitation. The column spec
already knows the `hyperlinkOrPicture`, `thumbnail`, and `term` keys
(`R/sp_column_spec.R:64`, `:104`, `:137`), so YAML files can hold them;
only reading them from a live list is missing.

### What the REST API returns

`_api/web/lists(guid'...')/fields?$select=InternalName,TypeAsString,FieldTypeKind,DisplayFormat`
on “Communications - SharePoint Sites” (DOP-Shared):

| InternalName | TypeAsString | FieldTypeKind | DisplayFormat |
|----|----|----|----|
| URL, Siteoverview, Itemindex, SiteSettings | URL | 11 | 0 |
| SiteLogo | Thumbnail | 34 | NULL |

### Review findings (2026-12-16)

The gap is worse than a missing feature: it can delete data.

- **Where the deletion happens.**
  [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  builds `delete_names <- setdiff(names(live), c(declared, hidden))`
  (`R/sp_list_sync.R:243`). A live column with no type key that isn’t in
  the definition gets `action = "delete"` with `current = NULL`. With
  `delete = TRUE`, `apply_column_changes()` calls
  [`delete_sp_list_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_column.md)
  on it. The test at `tests/testthat/test-sp_list_sync.R:62` asserts
  this behavior (“Only the hyperlink column … is a delete”).
- **When a column is missing from the definition.**
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  drops untyped columns (`columns[!no_type]`, `R/sp_list_yaml.R:928`),
  so they’re missing from any new file and from any file written with
  `merge = FALSE`. The round trip
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  then `sync_sp_list(delete = TRUE)` deletes them.
- **Columns added by hand are safe today.** A declared column with a
  type key matches by name. The type check produces an `"unverified"`
  row with no method, which `plan_change_status()` marks `"skipped"`.
  `merge_sp_list_definition()` keeps hand-added columns of these types
  when the file is rewritten.
- **The safeguards are weak.** `delete = FALSE` and `dry_run = TRUE` are
  the defaults. But the dry-run line shows a delete with no type and no
  note, and delete rows are never `data_loss = TRUE`, so
  `allow_data_loss` doesn’t guard column deletes.
- **The merge rule depends on the old behavior.**
  `merge_sp_list_definition()` (`R/sp_list_yaml.R:1254`) keeps every old
  column whose type is in `sp_column_types_create_unsupported`, whether
  or not it’s still on the live list. That vector means “Graph can’t
  *create* these” and includes `geolocation`, which Graph *does* return.
  So a deleted hyperlink or geolocation column stays in the YAML
  forever. Later syncs plan an `"add"`, which is then blocked.

### Fixes

**C0 (done 2026-12-16, 0372325).** In
[`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md),
plan undeclared live columns without a type key as `action = "blocked"`,
not `"delete"`, with a note such as “The column type can’t be read with
the Graph API; add the column to the definition or delete it with
[`delete_sp_list_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_column.md)”.
Update the test at `test-sp_list_sync.R:62` and the `"blocked"` bullet
in the
[`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
help. Add a NEWS entry.

**C0b (done 2026-12-17: column deletes also need
`allow_data_loss = TRUE`).** Mark column delete rows `data_loss = TRUE`
and add a note, so the dry run says a column delete removes its values
and can’t be undone.

### Proposed approach

(Done 2026-12-16: C1–C3, 6814b9f and 81b9ce3.) When live columns have no
type key, make one REST `fields` request for the list and fill in the
type:

- `URL`: `hyperlinkOrPicture`, with `isPicture: true` if `DisplayFormat`
  is 1 (picture) and omitted (default `false`) if 0.
- `Thumbnail`: `thumbnail`.
- `TaxonomyFieldType` / `TaxonomyFieldTypeMulti`: `term`, with
  `allowMultipleValues: true` for the Multi type. Check what else is
  needed (`termSet`, `parentTerm`, `showFullyQualifiedName`).

Do this in `sp_list_live_columns()` (or wherever compare and sync read
live columns), not only in
[`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md).
Otherwise
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
would treat the columns as missing and try to add them.

Keep skipping (with a clearer warning that names the SharePoint type)
columns that have no Graph equivalent, e.g. the calendar columns in an
Events list (`fAllDayEvent`, `fRecurrence`, `Facilities`, `FreeBusy`,
`Overbook`) and the computed `*Disp` columns in Access Requests.

An argument to turn the REST lookup off (it needs a delegated login,
like the view functions), or fall back to the current warning when the
REST request fails?

Creating and updating: check that Graph can create `hyperlinkOrPicture`
and `thumbnail` columns from a definition (done with the `Prefer`
header, see C4; term columns can be created but not bound to a term
set).

Tests with mocked REST responses (done), and a live check on the
DOP-Shared lists listed above (one list checked 2026-12-16:
“Communications - SharePoint Sites”; the Events and Access Requests
lists aren’t checked). F6 replaces this with a check on the test fixture
list.

**C4. Use `Prefer: apiversion=2.1`.** (Column creation, item values, and
image uploads done: 0eb6899, 2ae3a87. Open: term values and term sets.)
Live-tested 2026-12-16 on DOP-ALL (`dev/test-prefer-header.R`, results
in `dev/test-prefer-header-results.md`). With the header, Graph: creates
hyperlinkOrPicture, thumbnail, geolocation, and term columns (v1.0 and
beta; all fail without it); returns the hyperlinkOrPicture, thumbnail,
and term type facets on `GET lists/{id}/columns`, also for columns
created with REST; and creates and updates items with hyperlink values.
`isPicture: true` is ignored on create (the column is a hyperlink).
Next:

Test the header with app credentials (2026-12-16,
`dev/test-prefer-header-app.R`, baltimoreCIP app token): reading columns
with the header returns the hyperlink, thumbnail, and term types, and
creating an item with a hyperlink value works. Creating a column is 403
(the app can’t manage columns). The C1 REST lookup fails with a warning,
as designed.

Read column types with a Graph `GET lists/{id}/columns` request with the
header in `fill_sp_list_column_types()`, with REST as a fallback
(81b9ce3). Live-checked on DOP-Shared “Communications - SharePoint
Sites”: all five columns typed by Graph, no REST request.

Key the REST token cache by login (81b9ce3).

Send the header when creating columns (0eb6899, 2026-12-16). Picture
columns: created as a hyperlink, then REST `DisplayFormat = 1` (warns
with app credentials). Live findings (`dev/test-prefer-header-c4.R`,
`dev/test-c4-e2e.R`): a new list’s `columns` accept hyperlink,
thumbnail, and geolocation (even without the header) but never term, so
[`create_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
adds term columns afterwards; a term column POST needs `displayName` (an
empty `term` object is fine), so `as_column_body()` adds it.

Send the header for item writes with hyperlink or geolocation values
(only those requests). With the header, a single lookup/person ID must
be a string (an integer fails); multiple IDs as `Collection(Edm.Int32)`
still work, `Collection(Edm.String)` fails. Geolocation values are only
accepted as WKT (`"POINT (lon lat)"`); objects with `coordinates`,
`latitude`/`longitude`, or `Address` all fail (contrary to the blog
post). A plain URL string for a hyperlink fails; `{Url}` alone works.
Reading items with the header returns hyperlinks as `"url, desc"`
strings, so reads don’t use it.

Does the header change anything else that Graph returns for columns? Yes
(2026-12-16): every column gains `type`, `isDeletable`, `isReorderable`,
`isSealed`, `propagateChanges`, and `@odata.etag`; some gain
`validation` (empty descriptions); built-in columns have
`type: "unknownFutureValue"`. Keep it limited to the type lookup.

Allow changing `hyperlinkOrPicture.isPicture` on an existing column in
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
with REST `DisplayFormat` (live-checked 2026-12-16).

Thumbnail and picture item values:
[`upload_sp_list_image()`](https://elipousson.github.io/sharepointr/reference/upload_sp_list_image.md)
(live-checked 2026-12-16, `dev/test-c4-image-e2e.R`). Thumbnail values
don’t need the header; `{Url}` is rejected for a thumbnail. Uploaded
images aren’t deleted with the list.

Term item values (hidden note column, `displayName` `{name}_0`, value
`TermGuid` or `;`-separated GUIDs per the blog post) and binding a term
column to a term set. Blocked on access: Graph `termStore` and
SharePoint REST `_api/v2.1/termStore` both return 403 for this account
(2026-12-16, `dev/test-c4-term-thumbnail.R`). Needs an account with term
store access or `TermStore.Read.All` consent to get term set and term
ids. Untested ideas: Graph `term.termSet` on create, or REST MERGE of
`SspId` + `TermSetId` on an `SP.Taxonomy.TaxonomyField`.

**Bug (pre-existing, not C4), fixed 2026-12-16 on `main`
(`dev/test-multi-lookup-read.R`), along with `select_type = "editable"`
returning `NA` for single lookup/person IDs:** for a multi-person (and
multi-lookup) column, Graph returns no `{name}LookupId` field when
reading items, only [name](https://github.com/christopherkenny/name) (a
list of `LookupId`, `LookupValue`, `Email`).
[`list_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
adds an `OwnersLookupId` column of `NULL`s, so ids read back are lost
and a round trip would clear the column if `NULL`s were written.
Confirmed live 2026-12-16.

Depends on D1 if the request uses `$filter` (D1 done).

**C3.** (Done 2026-12-16, 81b9ce3.) After the REST lookup lands, change
`merge_sp_list_definition()` to keep an old column only if it is still
on the live list. Stop using `sp_column_types_create_unsupported` as a
proxy for “type not returned”; add a separate vector if one is still
needed. Keep C0’s `"blocked"` fallback for types the REST lookup can’t
map (calendar and `*Disp` columns).

------------------------------------------------------------------------

## D. Bugs

**D1. REST query strings aren’t encoded.** (Fixed 2026-12-16, da8a31a.)
`sp_web_rest_request()` (`R/sp_rest.R:119`) pastes `path` straight into
the URL, and `sp_list_rest_request()` (`R/sp_rest.R:195`) passes its
`path` through. A path like `fields?$filter=Hidden eq false` fails in
curl with “Malformed input to a URL function” because of the spaces.
Encode query values (or take `query` as a named list and use
[`httr2::req_url_query()`](https://httr2.r-lib.org/reference/req_url.html)).
**Checked:** still present. **Review (2026-12-16):** no current call
site is affected. The views paths (`views?$expand=ViewFields`) have no
spaces, and both recycle bin requests
[`URLencode()`](https://rdrr.io/r/utils/URLencode.html) their `$filter`
by hand (`R/sp_recycle_bin.R:144`, `:443`). It bites ad hoc callers (the
dop-shared script) and will bite C1. Add `query = list(...)` to
`sp_web_rest_request()` and `sp_list_rest_request()`, move the recycle
bin calls onto it, and add a mocked test with a space in a `$filter`.
Verify that SharePoint accepts the `$` in the parameter names however
httr2 encodes them.

**D2.
[`get_sp_plan()`](https://elipousson.github.io/sharepointr/reference/sp_plan.md)
URL branch is broken** (Fixed in b93ab6f, merged to `main` 2026-12-16:
plan and task ids are parsed from Planner URLs.) (`R/sp_plan.R:37`). If
`plan_title` is a URL it becomes `site_url`, but `plan_title` is never
cleared, so `get_plan()` looks up the URL as a title. Clearing it
doesn’t help either: then neither title nor id is set and
`check_exclusive_strings()` errors. The branch isn’t documented; remove
it, or parse the plan id from a Planner URL and add a test.

**D3. Get a plan without a site.** A Planner URL has the plan id and
tenant (`tid`) but no site, so
[`get_sp_plan()`](https://elipousson.github.io/sharepointr/reference/sp_plan.md)
still needs `site` or `site_url` for a token. Microsoft365R logs in with
`AzureGraph::get_graph_login(tenant, app = ...)` (falling back to
`create_graph_login()`), so sharepointr could reuse that login with the
tenant from the URL and the Microsoft365R app id
(`CLIMICROSOFT365_AADAPPID` or its default), then
`GET planner/plans/{id}` (the plan `container`/`owner` is the group id;
`GET groups/{id}/planner/plans` lists a group’s plans) and build an
`ms_plan`. Check how `get_graph_login()` picks among several cached
logins (it may prompt) and accept a `token` argument.

**D4 (fixed 2026-12-17 in `.get_sp_drive()` for every drive function).
`list_sp_recycle_bin(site_url = ...)` without `drive_name` errors**
(“exactly one of drive_name or drive_id”) instead of using the default
library like other drive functions. Found in the live check 2026-12-16.

**D5 (fixed 2026-12-17: 0 errors, 0 warnings; the only note was
`TODO.md`, now in `.Rbuildignore`). Pre-existing `R CMD check`
warnings** (same on `main` before the merge of this session’s fixes):
`lubridate` used with `::` but not declared (and `lubridate`, `tibble`
in tests); undocumented `sp_list` in `sp_list_definition.Rd` and
`site_url` in `sp_recycle_bin.Rd`; no visible binding for `dots` and
`.multi_fields`.

**D6 (fixed 2026-12-22, see below). A live test run can hang on an
interactive login and block every later login on the machine.** Found
2026-12-22 from dop-performance. - **What happened:** an R process
running
`devtools::test(filter = "^(sp_item|read_sharepoint|sp_item_versions|sp_plan|sp_plan_bucket|sp_plan_tasks|ms_team)$", reporter = "summary")`
was left running for about 5.5 days after its parent exited (started
about 2026-12-17). It was listening on `127.0.0.1:1410`, the local
redirect listener AzureAuth starts for the `"authorization_code"` flow
(`AzureAuth:::listen_for_authcode()` uses the port from the redirect
URL; Microsoft365R’s default is `http://localhost:1410`). Every later
interactive login on the machine, in any project, then failed with
`createTcpServer: address already in use`. Killing the process fixed
it. - **Cause (not confirmed):** `skip_if_no_ms_graph_credentials()`
passes as soon as `graph_logins.json` exists, and `helper-live.R`
already notes that a stale entry can still start an interactive login.
The cached token was issued 2026-12-14, so it was within the 7-day
refresh-token limit of the City’s conditional access policy when the run
started (AADSTS70043 is the error after that limit). Other
possibilities: the Teams or Planner tests asked for a login (scopes,
app, or tenant) that didn’t match the cached one, or a refresh was
refused for another sign-in-frequency reason. To find out, run the same
filter in a fresh session with `options(warn = 1)` and watch which test
opens the browser. - **Fixed 2026-12-22:** `check_ms_graph_login()`
(`R/sp_login.R`) runs before
[`Microsoft365R::get_sharepoint_site()`](https://rdrr.io/pkg/Microsoft365R/man/client.html)
and `get_team()` (so in `.get_sp_site()` and `get_ms_team()`). In a
non-interactive session with no `token`, `auth_type`, `password`, or
certificate and no cached login for the tenant it aborts instead of
starting the browser flow; a cached login (including a refresh) still
works. `abort_ms_graph_login_error()` adds the “refresh token” and
“address already in use” hints. Live tests skip unless interactive, a
service principal is set, or `SHAREPOINTR_TEST_LIVE=true`, and skip if
port 1410 is in use. **Mechanism confirmed offline (fake login in a temp
`R_AZURE_DATA_DIR`, `test-sp_login.R`):** a refresh with an expired
refresh token deletes the cached token file but leaves
`graph_logins.json` pointing at it, so the next `get_graph_login()`
errors and Microsoft365R falls through to `create_graph_login()`, the
browser flow. `check_ms_graph_login()` catches that case
(non-interactive, no usable login). Still not covered: the Planner
functions go through `.get_sp_site()` only. Fixed 2026-12-22:
`AzureR_set_path()` used the config directory, but AzureR uses the data
directory (or `R_AZURE_DATA_DIR`); they differ on Linux. It now matches
[`AzureAuth::AzureR_dir()`](https://rdrr.io/pkg/AzureAuth/man/AzureR_dir.html).
[`AzureR_config_delete()`](https://elipousson.github.io/sharepointr/reference/AzureR_config.md)
now saves a backup copy first. `validate()` only compares `expires_on`
to the clock, so it can’t test a refresh; `refresh()` deletes the cached
token if it fails. - **Avoid it (original notes):** - In the live-test
helpers, check that the cached login can refresh without a browser
before running a live test (e.g. load it with
[`AzureGraph::get_graph_login()`](https://rdrr.io/pkg/AzureGraph/man/graph_login.html)
and test the token with its `validate()` / `refresh()` methods inside
[`try()`](https://rdrr.io/r/base/try.html)), and skip if it can’t. Check
that these methods can’t start the interactive flow. - Skip live tests
when `!interactive()` unless a service principal is configured or an
opt-in variable (e.g. `SHAREPOINTR_TEST_LIVE`) is set. - Skip live tests
(with a message naming the port) if port 1410 is already in use. - In
package code, consider aborting when `!rlang::is_interactive()` and no
`token` or service-principal credentials are given, instead of letting
Microsoft365R start a browser login that can never finish. - **Better
error message:** in `.get_sp_site()` (`R/sp_site.R:140`), next to the
existing “refresh token” branch, catch
`createTcpServer: address already in use` and explain it: another
process (often an earlier login still waiting for a browser redirect) is
using the local login port, 1410 by default. Say how to find it
(`lsof -nP -iTCP:1410` on macOS/Linux, `netstat -ano | findstr :1410` on
Windows), to stop it, and then retry. Check whether other entry points
that log in (`get_ms_team()`, the Planner functions, drive functions
that call Microsoft365R directly) go through `.get_sp_site()`. If not,
move both messages into a shared login error handler. Add mocked tests
for both messages.

`dev/issues.md` (an older list of 10 findings, 2026-11-04) was rechecked
on 2026-12-16. Eight are fixed in the current code: `ignore_na`, the NA
description,
[`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
`call`, the
[`delete_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
prompt, column-name matching,
[`get_sp_page()`](https://elipousson.github.io/sharepointr/reference/list_sp_pages.md),
[`sp_url_parse_path()`](https://elipousson.github.io/sharepointr/reference/sp_url_parse.md),
and the
[`upload_sp_item()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
overwrite check. One is for the removed `sp_user_id_as_lookup_id()`.
Only the
[`get_sp_plan()`](https://elipousson.github.io/sharepointr/reference/sp_plan.md)
finding is still open (D2). The file can be deleted.

------------------------------------------------------------------------

## E. Features suggested by baltimoreCIP-Project-List workarounds

Found by reviewing how the baltimoreCIP-Project-List pipeline
(`~/Projects/01_code/baltimoreCIP-Project-List`) uses sharepointr on
2026-12-16. Each item lists the evidence in the project, its local
workaround, a proposed interface, and what to check before building it.

The project has a TODO to replace its workarounds once any of these
land. When one is done, note it under “Status” in the item.

Compared against sharepointr at c9a9bf0 (2026-12-07); the project had
2f34ee6 installed.

**Checked:** none of E1–E9 is implemented. Not in `NAMESPACE`:
`diff_sp_list_items()`, `sync_sp_list_items()`,
`sp_list_internal_colnames`, `sp_list_last_modified()`, `sp_ref()`,
`add_sp_group_members()`, or `copy_sp_list_column_values()`. No
`if_exists`, `if_missing`, or `backup` arguments exist,
[`get_sp_site()`](https://elipousson.github.io/sharepointr/reference/sp_site.md)
doesn’t read a token option, and
[`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
has no `update` argument.

### Summary

| \# | Proposal | Size | Evidence in the project |
|----|----|----|----|
| 1 | Diff and sync list items by key | Large | 4 hand-written item diffs |
| 2 | Compare values by column type | Medium | Rounding, time zone, and boolean fixes in each diff |
| 3 | Export the internal column names | Small | [`getFromNamespace()`](https://rdrr.io/r/utils/getFromNamespace.html) in 3 code files |
| 4 | Check whether a list has changed | Small | 6 `tar_change()` targets |
| 5 | Objects that survive serialization, and app-credential auth | Medium | 31 `get_sp_site(..., token = env_get_azure_token())` calls |
| 6 | Add and remove group members | Small | `do_operation("members/$ref")` |
| 7 | Get a list or create it | Small | `create_sp_list_if_missing()` |
| 8 | Safer column deletes and copies | Medium | Backups and checks in dev scripts |
| 9 | Fill in ids without rewriting a YAML file | Small | Line-based YAML edits |

The project also has workarounds that current sharepointr no longer
needs. They are listed at the end so the project can remove them; they
need no package change.

### E1. Diff and sync list items by key

[`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
and
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
compare and sync a list’s definition. There is no equivalent for items,
so the project has written its own item diff four times:

- `hash_list_items()` and `diff_list_items()` (`R/list-items.R:175`,
  `:206`): for a list with no unique identifier (Capital Program), each
  row’s values are hashed into a hidden `RowHash` column, which serves
  as the key. A changed row is a delete plus a create; duplicate rows
  are matched one-to-one. Used in the
  `sync_current_adapt_6yr_program_items` target
  (`_tar_plans/_tar_update_lists.R:48`), which creates before deleting
  so a failed create leaves the existing items.
- The `update_app_wd_fields` target
  (`_tar_plans/_tar_update_lists.R:334`): keyed on `ProjectID`, it
  converts both data frames to lists of records and compares each field
  with [`identical()`](https://rdrr.io/r/base/identical.html), then
  sends only the changed fields, one item at a time, through
  `purrr::safely(update_sp_list_item)` (no batching).
- `compare_app_user_items()` and `sync_app_user_items()`
  (`R/app-users.R:84`, `:175`): keyed on email. Returns `action`
  (create/update/remove) and `changed_fields`, and refuses to delete
  more than `max_remove` items.
- `plan_feedback_upload()` and `apply_feedback_upload()`
  (`R/review-feedback-upload.R:543`, `:671`): a plan with `action` and
  `changed_fields`, applied in a second step; never deletes.

`fmt_list_item_updates()` (`R/list-items.R:113`) is a fifth, unused
version.

(Paths in this part are in the baltimoreCIP project, not this package.)

**Proposal**: a plan-then-apply pair, like
[`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
and
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md):

``` r

plan <- diff_sp_list_items(
  data,
  sp_list = sp_list,          # or existing = a data frame already read
  key = "ProjectID",          # or key = NULL to use a row hash column
  fields = NULL,              # columns to compare; default: names(data)
  delete = FALSE              # include existing items missing from data
)
# one row per item: id, key, action ("create", "update", "delete",
# "unchanged"), changed_fields, and the values to write

sync_sp_list_items(
  plan,
  sp_list = sp_list,
  dry_run = TRUE,
  max_delete = 15,
  na_fields = "replace"
)
```

`sync_sp_list_items()` would create before it deletes, use the batch
functions, and return the plan with what was written.

**Check before building**:

Whether a hash key belongs in the package. It needs a hidden text column
on the list; the project’s `hash_list_items()` hashes the columns in
name order with
[`rlang::hash()`](https://rlang.r-lib.org/reference/hash.html).

The batch functions abort after reporting the failed requests
(`check_sp_batch_responses()`, `R/sp_batch.R:175`). The project’s
per-item `safely()` loop keeps going instead. Decide whether
`sync_sp_list_items()` should collect failures and return them with the
plan.

### E2. Compare values by column type

Every diff in E1 normalizes values before comparing them:

- Currency and number columns are rounded to 2 digits on both sides
  (`round_across_numeric()`, and inline in `update_app_wd_fields`).
- `LastFunctionallyUpdated` is converted with
  `lubridate::with_tz(x, "UTC")` before it’s compared.
- Boolean columns come back as `TRUE`/`NA` from SharePoint but are
  `TRUE`/`FALSE` locally. A comment in `update_app_wd_fields`
  (`_tar_plans/_tar_update_lists.R:391`) says “this should be handled by
  sharepointr using col_formatting”.
- `feedback_compare_value()` (`R/review-feedback-upload.R:650`) formats
  dates as `YYYY-MM-DD` and numbers without trailing zeros, and treats
  blanks as `NA`.

The list column metadata has what’s needed: `number.decimalPlaces`,
`dateTime.format` (`dateOnly`), and the boolean type.

**Proposal**: an internal `sp_list_compare_values(x, col_metadata)` used
by `diff_sp_list_items()`, and possibly exported. It would round to the
column’s decimal places, compare date-only columns as dates and
date-time columns in UTC, treat `NA` as `FALSE` for boolean columns, and
treat `""` as `NA` for text columns.

**Check before building**:

What
[`list_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
returns for a boolean column that was never set (`NA` or `FALSE`).
**Checked:** the code doesn’t convert `NA` to `FALSE` on read; the ptype
is [`logical()`](https://rdrr.io/r/base/logical.html)
(`R/sp_list_item.R:2971`), so an unset value is probably `NA`. Confirm
live.

Whether `col_formatting = "date"` already gives date-only columns as
`Date`. **Checked:** yes, `dateOnly` columns are converted with
[`as.Date()`](https://rdrr.io/r/base/as.Date.html)
(`R/sp_list_item.R:535`).

### E3. Export the internal column names

`sp_list_internal_colnames` is read with
[`getFromNamespace()`](https://rdrr.io/r/utils/getFromNamespace.html) in
`R/list-items.R:270` (`drop_sp_internal_cols()`),
`_tar_plans/_tar_create_lists.R:220`, and
`_tar_plans/_tar_update_lists.R:425`, and the project’s
`schema/list-fields/README.md:197` tells people to do the same.

`list_sp_list_items(select_type = "external")` already leaves these
columns out when reading. The project doesn’t use it: it drops the
columns from items it has already read, sometimes read with `select`,
which overrides `select_type`.

**Proposal**: export it (and `sp_library_internal_colnames`), or add a
helper such as `drop_sp_internal_cols(data, keep = "id")` for items
already read. At least, mention `select_type = "external"` in the help
for `select`, since the project didn’t use it. **Checked:** the `select`
help (`R/sp_list_item.R:19`) still doesn’t mention `select_type`.

### E4. Check whether a list has changed

Six `tarchetypes::tar_change()` targets (`_tar_plans/_tar_setup.R:213`,
`:257`, `:286`, `:324`, `:358`, and `_tar_plans/_tar_app_users.R:52`)
use this to decide whether to read a list again:

``` r

list_sp_list_items(
  list_name = ..., site = ...,
  order_by = "Modified", select = c("ID", "Modified"), n = 1
)
```

The FIXME above `list_updated_items()` (`R/list-items.R:86`) asks for a
helper. Deleting an item doesn’t change any other item’s `Modified`, so
these targets probably miss deletions. The `download_item` targets do
the same for files with
`get_sp_item(...)$properties$lastModifiedDateTime`
(`_tar_plans/_tar_setup.R:427`).

**Proposal**: `sp_list_last_modified(sp_list)`, returning the latest
item `Modified`, the item count, and the list’s own
`lastModifiedDateTime`. Taken together, these catch edits, additions,
and deletions.

**Check before building**:

Whether the Graph list resource’s `lastModifiedDateTime` changes when an
item is deleted, when an item is edited, and when a column changes. If
it changes on every item delete, it might be enough on its own.

How quickly a large list (5,000+ items) returns its item count.

### E5. Objects that survive serialization, and app-credential auth

The `ms_site`, `ms_list`, and `ms_drive` objects are R6 objects holding
a token, so they can’t be used after being stored by targets, and the
token expires after an hour. The project calls
`get_sp_site(config_site_url, token = env_get_azure_token())` again in
31 places in `R/` and `_tar_plans/`, even though there is a
`cip_sp_site` target. `create_sp_list_if_missing()`
(`R/list-definitions.R:80`) returns a data frame of ids because “the
list object itself … doesn’t keep its connection when stored”.
`env_get_azure_token()` (`R/utils-azure.R:4`) wraps
[`AzureAuth::get_azure_token()`](https://rdrr.io/pkg/AzureAuth/man/get_azure_token.html)
with the `AZ_TENANT`, `AZ_APP`, and `AZ_PWD` environment variables.

**Proposal**, in two parts that could be built separately:

A serializable reference: `sp_ref(site_url, list_id = , drive_id = )`
(or the data frame
[`list_sp_lists()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
returns) that every `sp_list =`, `drive =`, and `site =` argument
accepts and turns into a live object when it’s used.

A token from options or environment variables: if
[`get_sp_site()`](https://elipousson.github.io/sharepointr/reference/sp_site.md)
gets no `token`, use `getOption("sharepointr.token")` (a token or a
function that returns one) or app credentials from environment
variables, before falling back to signing in through the browser.

**Check before building**: how
[`cache_sp_site()`](https://elipousson.github.io/sharepointr/reference/sp_site.md)
and the AzureR config functions already cover this, and whether
AzureAuth refreshes a client credentials token on its own when it’s held
by a live object.

### E6. Add and remove group members

`add_app_user_group_members()` (`R/app-users.R:380`) adds users to the
Microsoft 365 group behind the site. sharepointr has
[`get_sp_group()`](https://elipousson.github.io/sharepointr/reference/get_sp_group.md)
and
[`list_sp_group_members()`](https://elipousson.github.io/sharepointr/reference/get_sp_group.md)
but no way to add members, so the project creates an
[`AzureGraph::ms_graph`](https://rdrr.io/pkg/AzureGraph/man/ms_graph.html)
object, looks up each user with `get_user(email = )`, and posts to
`members/$ref` with the group’s `do_operation()`. A failure for one user
is recorded and doesn’t stop the rest. It needs the
`GroupMember.ReadWrite.All` and `User.Read.All` application permissions.

**Proposal**:

`add_sp_group_members(emails, sp_group = )` and
`remove_sp_group_members()`, returning one row per user with a status,
and documenting the permissions.

### E7. Get a list or create it

`create_sp_list_if_missing()` (`R/list-definitions.R:83`) checks the
site’s lists for a `name` or `displayName` matching the definition’s
`displayName`, or the display name with dashes removed (the internal
name Graph gives a new list, e.g. `ReviewFeedback` for
`Review-Feedback`). It creates the list only if there’s no match.

**Proposal**:

`create_sp_list(definition, if_exists = c("error", "get"))`, or
`get_sp_list(..., if_missing = c("error", "null"))`, matching the way
[`get_sp_list()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
already matches by display name.

### E8. Safer column deletes and copies

List columns have no recycle bin. The project has:

- `dev/delete-list-columns.R`: exports every item’s value for the column
  to `files/output/` before calling
  [`delete_sp_list_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_column.md),
  with a dry run by default.
- A column copy script (recorded in
  `docs/history/2026-11-04-lists-column-cleanup-scripts.md`, around
  line 800) that copies an old column’s values into a new column only
  where the new one is blank, saves a CSV backup first, and reads the
  list again to check the copy.
- The same backup-then-update pattern in
  `dev/2026-12-11_project-name-cleanup.R`.

These scripts sign in through the browser because “the app credentials
behind `cip_sp_site` can’t change columns”. The error from an app-only
token is a bare 403.

**Proposal**:

`delete_sp_list_column(..., backup = path)` writes the column’s values
(with `id`) to a CSV before deleting.

`copy_sp_list_column_values(from, to, sp_list, overwrite = FALSE)`
copies only into blank cells by default and returns the items it
changed.

When a column create, update, or delete returns 403, say which
permission (`Sites.Manage.All` or `Sites.FullControl.All`) is likely
missing.

### E9. Fill in ids without rewriting a YAML file

[`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
keeps the comment header and `custom` but drops every other comment. The
column copy script in E8 adds new column ids by editing lines
(`add_column_ids()`) to keep the comments.
`dev/reconcile-list-fields-live.R` moved file values that differ from
the live list into `custom: proposed_display_name` and
`proposed_description`. That convention is now used throughout the
project’s `schema/list-fields/*.yaml`.

**Proposal**:

A `write_sp_list_yaml(..., update = "read_only")` mode (or a separate
function) that only adds the read-only list properties and column ids
from the live list and leaves everything else in the file as it is.

**Check before building**: whether yaml12 can keep comments when it
edits a file in place.

### Project workarounds sharepointr already makes unnecessary

No package change is needed for these; the project can remove them.

**Status (2026-12-16)**: removed in the project: the `@odata.etag`
drops, the `ProgramVersion` guard, the blank-field fixes, and the file
modified dates. Still in place: the internal list names (in a target the
pipeline no longer runs) and the one-item-at-a-time updates.

- **`@odata.etag`**: `.ms365_list_items()` drops it, but
  `drop_sp_internal_cols()` (`R/list-items.R:264`) and
  `update_app_wd_fields` (`_tar_plans/_tar_update_lists.R:423`) still
  remove it.
- **Missing columns for blank fields**: `.ms365_list_items()` adds every
  list column (or every column named in `select`) with its type, even
  when no item has a value, and returns a typed 0-row data frame when
  nothing matches. So these are probably unneeded:
  - the `rlang::has_name(existing_version_items, "ProgramVersion")`
    guard (`_tar_plans/_tar_update_lists.R:82`)
  - the “Graph omits blank fields, so a column is missing if no item has
    a value” fixes in `dev/upload-parking-workbook.R:279`,
    `dev/upload-planner-workbook.R:804`, and
    `dev/backfill-location-names.R:158`
- **Internal list names**: the `get_all_cip_lists` target
  (`_tar_plans/_tar_update_lists.R:31`) builds each list’s internal name
  by removing dashes from its display name.
  [`get_sp_list()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  already falls back to matching the display name.
- **File modified dates**: `list_feedback_wbs()` in
  `dev/upload-review-feedback-workbook.R:283` calls
  `folder$list_items()` and then `drive$get_item()` for each file to get
  `lastModifiedDateTime`. `sp_dir_info(select = "lastModifiedDateTime")`
  gets them in one call.
- **One item at a time**: `update_app_wd_fields` sends updates one at a
  time through `purrr::safely(update_sp_list_item)`.
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  with batching reports every failed item (`R/sp_batch.R:175`), though
  it then aborts (see E1).

Not sharepointr’s to fix: the Microsoft365R `ms_list$list_items()` bug
(an empty first page of a filtered query on a large list) is already
handled in `.sp_extract_list_values()`. The project’s TODO.md tracks
filing it with Microsoft365R (possibly Azure/Microsoft365R#38).

------------------------------------------------------------------------

## F. Portable live tests

Added 2026-12-17. Goal: anyone with a SharePoint site can run the live
tests by setting an environment variable. The tests leave nothing
behind, create as little as possible (lists and libraries show up in
Site contents and the site activity feed), and don’t name the Baltimore
City tenant. Absorbs the test-related items from A, B, C, and D (marked
**From A/B/C/D**).

### Where things stand (2026-12-17)

- About 20 live tests in 17 files hard-code three sites (`DOP-ALL`,
  `DOP-CIP`, `DOP-CPR`), the `DOP-ALL` team, and a real Planner
  `plan_id`.
- Some read content they didn’t create: the INSPIRE `.docx` and `.xlsx`
  (`test-read_sharepoint.R`, `test-sp_item.R`), the DOP Employees list
  (`test-sp_list.R`, `test-read_sharepoint.R`), `TestList_20260805`
  (`test-sp_list_item.R:880`), and `Shared Documents/General`
  (`test-sp_dir.R`, `test-write_sharepoint.R`,
  `test-sp_item_properties.R`).
- Write tests already clean up with
  [`withr::defer()`](https://withr.r-lib.org/reference/defer.html),
  `sp_test_delete()`, and `sp_test_marker()` (`tests/testthat/setup.R`),
  but each creates its own list: two in `test-sp_list.R`, two in
  `test-sp_list_view.R`, two in `test-sp_list_sync.R`, plus a library in
  `test-sp_drive.R`.
- `SHAREPOINTR_TEST_VERSIONS_URL` (`test-sp_item_versions.R:495`) and
  the `CLIMICROSOFT365_*` service-principal variables are the only
  configuration.
- About 25 offline tests use real tenant URLs, mostly
  `test-sp_url_parse.R`; `_snaps/sp_url_parse.md`, the README, and three
  vignettes (and their `.orig` files) do too.
- The first-stage recycle bin of the current test site holds many
  leftover test items (`dev/test-recycle-bin.R`, 2026-12-07).

### F1. Configuration

testthat has no per-user config file; its guidance is environment
variables plus `skip_if()`, set in a gitignored `.Renviron` locally and
as secrets in CI.

(Done 2026-12-17, F1–F2 status below.) `SHAREPOINTR_TEST_SITE_URL`
(required for every live test).

`SHAREPOINTR_TEST_WRITE=true` (opt-in for tests that create, change, or
delete anything). With only the site URL set, read-only live tests run
and write tests skip, so nobody writes to a shared site by accident.

(Variables and `skip_if_no_test_setting()` added; the Teams and Planner
tests don’t use them yet, see F4.) Optional, for resources tests can’t
easily create: `SHAREPOINTR_TEST_TEAM` (team name or id) and
`SHAREPOINTR_TEST_PLAN_ID` (Planner needs a group-connected site). Tests
that need them skip when unset.

(Done 2026-12-17.) Drop `SHAREPOINTR_TEST_VERSIONS_URL`: upload a file
and overwrite it twice to make versions (F4).

(`tests/README.md`; `.Renviron` is gitignored.) Document the variables,
the permissions needed (Edit on the site; Manage Lists for list and
library tests), and “a dedicated test site is best” in `tests/README.md`
or `.github/CONTRIBUTING.md`. Include an `.Renviron` example.

### F2. Helpers

(Mocks moved to `helper-fakes.R`.) Move the live helpers from `setup.R`
to `helper-live.R`. `setup.R` isn’t run by `load_all()`, so
`skip_if_no_ms_site()`, `sp_test_delete()`, and `sp_test_marker()`
aren’t available when running a test interactively. Keep only the option
settings (`teardown_env()`) in `setup.R`.

(Named `skip_if_no_test_site()`, which returns the URL, and
`test_sp_site()`, which returns the `ms_site`.) `local_test_site()`:
reads `SHAREPOINTR_TEST_SITE_URL`, skips if it’s unset or the site can’t
be reached, and caches the `ms_site` for the run (today
`skip_if_no_ms_site()` calls
[`get_sp_site()`](https://elipousson.github.io/sharepointr/reference/sp_site.md)
in every test). `skip_if_no_test_write()` for the write opt-in.

(Done 2026-12-17.) `local_test_folder()` and `local_test_list()` (F3)
that create the shared fixtures once per run and register cleanup with
`withr::defer(..., envir = teardown_env())`.

(`sp_test_sweep()`, run by the first `skip_if_no_test_write()`.) Startup
sweep: [`withr::defer()`](https://withr.r-lib.org/reference/defer.html)
doesn’t run if the session dies or a token expires, so at the start of a
write run delete `sharepointr-test-*` lists, libraries, and folders (and
their recycle bin entries) older than a few hours.

(`sp_test_delete_list()` deletes the list, then removes it from the
first-stage bin by `Title` or `LeafName`; checked live 2026-12-17. A
deleted list does go to the bin.) Decide what “permanently delete” can
mean and say so in the docs. `DeleteObject` on the first-stage bin
works; the second-stage bin returned 403 without site collection admin;
deleting a library left its items out of the bin listing. Check whether
[`delete_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
sends a list to the bin and, if so, purge it the way `sp_test_delete()`
does for drive items.

### F1–F2 status (2026-12-17)

- Tests that only need a site now use the new helpers: `sp_pages`,
  `sp_user_info`, `sp_group`, `list_sp_drives` (`sp_dir`), and the list
  and library write tests in `sp_list`, `sp_list_view`, `sp_list_sync`,
  and `sp_drive`. Their list cleanup uses `sp_test_delete_list()`.
  Passed live against DOP-CIP with `SHAREPOINTR_TEST_WRITE=true`,
  leaving nothing in the recycle bin.
- The
  [`delete_sp_drive()`](https://elipousson.github.io/sharepointr/reference/update_sp_drive.md)
  default library test is write-gated (a broken check would delete the
  library) and no longer assumes the library is named “Documents”.
- Running against DOP-CIP instead of DOP-ALL found a bug:
  [`list_sp_pages()`](https://elipousson.github.io/sharepointr/reference/list_sp_pages.md)
  failed when pages’ `lastModifiedBy` differed in shape. Fixed, with a
  mocked test.
- Sweep run on DOP-CIP 2026-12-17: removed 715 of 935
  `sharepointr-test-*` recycle bin items; the other 220 were under 6
  hours old. No leftover lists or folders.
- Committed in 5f1a65d (F1–F2), 1f8e7ac (F5, offline tests), fb7c8f2 (F3
  fixtures), 0f2742d (F3 merges, F4), and 96488de (F6).
- Duplicative `dev/` scripts moved to the Trash (2026-12-17):
  `test-update-drive.R`, `test-create-drive.R` (and its results), and
  `test-list-views.R` (covered by the live drive and view tests);
  `test-choice.R`, `test-new-feats.R`, and `test-date.R` (covered by
  mocked tests, or setup for the old `TestList`).
- Not converted yet (F4): tests that read existing content, Planner,
  Teams, and `SHAREPOINTR_TEST_VERSIONS_URL`.
- `devtools::test()` sets `NOT_CRAN`;
  [`testthat::test_file()`](https://testthat.r-lib.org/reference/test_file.html)
  doesn’t, so live tests skip with “On CRAN” unless `NOT_CRAN=true` is
  set.

### F3. Fewer fixtures

testthat’s default advice is self-contained tests and accepting
repetition. Here, site visibility and API cost justify shared fixtures,
with these limits: each test still creates its own items (named with
`sp_test_marker()`) inside the shared folder or list, no test depends on
another’s leftovers, and the suite passes with
`devtools::test(shuffle = TRUE)`.

(Done 2026-12-17 for `sp_dir`, `sp_item_copy`, `sp_item_properties`,
`write_sharepoint`; `sp_item`, `read_sharepoint` (docx), and
`sp_item_versions` wait for F4 fixture files.) One sandbox folder per
run in the default library (`sharepointr-test-<marker>/`). Every drive
item test (`sp_dir`, `sp_item`, `sp_item_copy`, `sp_item_properties`,
`sp_item_versions`, `read_sharepoint`, `write_sharepoint`) works inside
it; cleanup is one recursive delete plus the bin purge.

(Done 2026-12-17 for the `sp_list_item` live tests (re-enabled; they
were skipped as “list needs to be recreated”), the two `sp_list` read
tests, and the `read_sharepoint` list read. `sp_list_image` and list
item versions don’t have live tests yet.) One shared list per run for
tests that only add and remove items or read the schema (`sp_list_item`,
`sp_list_image`, list item versions, view reads, `read_sharepoint` list
reads). Column add/update/delete tests can use it too if they remove
what they add.

(Done 2026-12-17: one list per file instead of one per test. `sp_list`
also absorbed the `example-list.yaml` round trip; lists and libraries
per run went from 9 to 5.) One list for the tests that change list
settings or the schema: create, update, and delete (`test-sp_list.R`),
sync, and sync views. Run them in sequence on the same list in one
`test_that()` block or a `describe()` block in one file, rather than six
create/delete loops.

Keep the one library in the
[`create_sp_drive()`](https://elipousson.github.io/sharepointr/reference/create_sp_drive.md)
test; nothing else needs its own library.

(5 per run: the shared list, one each for `sp_list`, `sp_list_view`, and
`sp_list_sync`, and the
[`create_sp_drive()`](https://elipousson.github.io/sharepointr/reference/create_sp_drive.md)
library. No reads of pre-existing content.) Target: three lists or
libraries per run instead of about eight, and no reads of pre-existing
content.

**F3 status (2026-12-17):** a full live run against DOP-CIP takes about
2 minutes, passes, and leaves no lists, folders, or recycle bin items.
Still open: merging the schema-change tests (`sp_list`, `sp_list_view`,
`sp_list_sync`) onto one list, which would cut lists per run from about
8 to 3. The re-enabled date test found that SharePoint returns a
date-only value as midnight in the site’s time zone (e.g. `T04:00:00Z`
on an Eastern site); the test now accepts any zone.

**Use `inst/extdata/example-list.yaml` as the shared list.**
`create_sp_list(definition = path, list_name = sp_test_marker("items"))`
already works: `list_name` overrides the YAML `displayName`. What the
file covers and doesn’t:

- Covers: single and multi-line text, required, unique and indexed text
  (`ProjectID`), choice (radio buttons), date-only, currency, number
  with a minimum, boolean, calculated text, and `custom` keys.
- Missing: person, lookup (single and multi), multi-choice, date with
  time, hyperlink, picture, thumbnail, geolocation, term, column
  validation, views, and folders. The live tests use validation (`sync`)
  and views (`sync-views`, `definition-views`).
- `ProjectID` is required and unique, so every item a test creates needs
  a unique `ProjectID` (use `sp_test_marker()`). That’s useful for
  `validate` tests but adds a field to every create call.

Suggested approach:

(Done 2026-12-17 in `test-sp_list_yaml.R`, comparing with
[`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md):
no differences.) Leave `example-list.yaml` as the documentation example
(offline snapshot tests in `test-sp_list_yaml.R` and the `sp-lists`
vignette use it), and add a live round trip: create a list from it, read
it back with
[`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md),
and compare with
[`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md).
That checks the documented example actually works on SharePoint.

(Done 2026-12-17: 17 columns and 2 views, no folders since lists don’t
take them, no thumbnail column. Not yet used for the schema-change
list.) Add `tests/testthat/fixtures/test-list.yaml` for the shared list:
everything in the example plus the missing types, one validation rule,
two views, and a folder. Use it to start the schema-change list too,
then sync to a second fixture YAML.

(Self-lookup `Lookup` added by `local_test_list()`.) Lookup columns need
a site-specific `listId`, so they can’t be static in YAML. Either make
the lookup a self-lookup added after creation, or have
`local_test_list()` fill in `listId` from a second list. A self-lookup
avoids a fourth list.

(Both left out of the fixture.) Term columns can be created but not
bound to a term set (C4), and thumbnail columns returned 403 for this
account; leave them out of the fixture or skip those checks when
creation fails.

Would benefit from E7 (`create_sp_list(if_exists = "get")`) if the
fixture is ever reused across runs; not needed for per-run lists.

### F4. Replace reads of existing content

(Done 2026-12-17 with `local_test_file()`: officer’s
`doc_examples/example.docx` and readxl’s `extdata/datasets.xlsx`,
uploaded to a folder and file name with an emoji, spaces, and `%`.)
`read_sharepoint` and `sp_item`: upload `.docx`, `.xlsx`, and `.csv`
files from `tests/testthat/fixtures/` (create small ones with officer
and writexl, or commit tiny files) to the sandbox folder, then read them
back. Include a file name with an emoji and `%` to keep the encoding
coverage the INSPIRE files gave.

(Done 2026-12-17.) `sp_item_versions` live test: upload, overwrite
twice, check three versions.

(Done in fb7c8f2.) DOP Employees list reads (`test-sp_list.R:2`, `:45`,
`test-read_sharepoint.R`): use the shared list.

(Done in 5f1a65d.) `sp_pages`, `sp_group`, `sp_user_info`: read-only
against the configured site; no fixtures needed (every site has pages,
groups, and a user info list). Don’t assert on counts or names specific
to one site.

(Done 2026-12-17, read-only; no bucket or task is created yet.)
`sp_plan`, `sp_plan_bucket`, `sp_plan_tasks`: use
`SHAREPOINTR_TEST_PLAN_ID`; if write is enabled, create a bucket and
task and delete them. Creating a plan needs a group, so don’t.

(Done 2026-12-17. Runs only interactively: with `Rscript` it hung
waiting for a new browser login. It had been skipped unconditionally
before.) `ms_team`: use `SHAREPOINTR_TEST_TEAM`; read-only.

### F5. Synthetic URLs

(Done 2026-12-17 for offline tests: `bmore` and `example.sharepoint.com`
hosts are now `contoso`; plain `example.com` links stay.) Use one
fictional tenant everywhere: `contoso.sharepoint.com` (Microsoft’s
documented example). Today tests mix `contoso`,
`example.sharepoint.com`, and `example.com`.

(Done for offline tests: also the Planner `tid` tenant id, a task id,
and a second plan id in `test-sp_url_parse.R` and `test-sp_plan.R`.)
Replace real tokens too: sharing-link `e=` values, `d=w<guid>` document
ids, and the Planner `plan_id` (`test-sp_url_parse.R:131`,
`test-sp_plan_bucket.R:8`).

Keep the hard parts of the URLs that the parser tests exist for: emoji
in the path, `%2525`, `C%23`, `:f:/r/`, `:l:/r/`, `?e=`, `.us`.

Re-accept the `sp_url_parse` snapshot.

(Done 2026-12-17: no test file names the tenant.) Live tests still use
tenant URLs and ids (`test_dir_url` in `sp_dir`, `sp_item_copy`
(including the folder URL at line 182), `sp_item_properties`,
`write_sharepoint`; `sp_item`, `read_sharepoint`, `sp_list` (DOP
Employees), `sp_list_item` (`TestList_20260805`), `ms_team`, and the
live Planner tests). They go with F4.

Separate decision: the README and vignettes (`read-write`, `sp_url`,
`sp-lists` and their `.orig` files) also use tenant URLs. The vignettes
are knitted from live calls, so changing them means either knitting
against the configured test site or editing output by hand.

Git history keeps the old URLs; rewriting it isn’t worth it.

### F6. Folded in from other parts

(Done 2026-12-17: 6 tests merged or removed, test file 87 lines shorter,
one snapshot dropped; every behavior is still checked, mostly through
the exported functions.) **From A:** thin out and focus the coercion and
checker tests (`coerce_sp_list_values()`, `check_sp_list_values()`,
`sp_list_col_specs()`, `sp_unmatched_fields_arg()`). Keep a few behavior
tests through the exported functions. Do this after F3 so the live item
tests on the shared list can carry some of it.

(Done 2026-12-17.) Live tests ported from `dev/` onto the shared list
and folder: every column type written and read back, batched and not,
including `sf` geometry (`test-c4-e2e.R`, `test-multi-lookup-read.R`);
`coerce` and `validate` against SharePoint
(`test-coerce-validate-e2e.R`); person matching by email
(`test-person.R`); a picture column image upload (`test-c4-image-e2e.R`,
using R’s bundled logo); and recycle bin list, restore, and permanent
delete (`test-recycle-bin-fns.R`). Not ported: thumbnail values and the
[`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
hyperlink to picture change (would need a thumbnail or hyperlink column
on a schema-change list).

Found by these tests and fixed:
[`download_sp_list()`](https://elipousson.github.io/sharepointr/reference/download_sp_list.md)
failed for any list with multiple choice, multiple person or lookup,
hyperlink, or location values (readr can’t write list columns). Now
flattened and combined with `"; "`. Images uploaded for a list are
stored in Site Assets and outlive the list, so `sp_test_delete_list()`
deletes them.

(Partly done 2026-12-23: deleted 27 ported or answered probes and their
`.rds` results; kept the `.md` results write-ups,
`permissions-design.md`, `test-permissions-item-security.R`, and the
benchmark. Still to review: `test-workbook.R`, `changes.md`,
`findings.md`, `R-PowerFx.qmd`, `dev-project-workflow-setup.R`,
`multi-select.R`, `create-sp-list-items-test.R`, `utils-planner.R`, and
whether to track `dev/` at all.) **From A:** decide whether to track
`dev/`. Many `dev/test-*.R` scripts are one-off live checks against the
Baltimore tenant (C4, recycle bin, validate rules, coerce e2e). Move the
ones worth keeping into live tests on the F3 fixtures; leave the rest
untracked or delete them. `dev/issues.md` can be deleted (see D).

(Not started: the permissions functions don’t exist yet.) **From B:**
the permissions live test runs on the schema-change list (or its own
list if breaking inheritance makes cleanup unreliable).

(Done 2026-12-17 in `test-sp_list_yaml.R`: hyperlink, picture, location,
and lookup columns survive
[`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
and the file compares with no differences.) **From C:** the live check
on the DOP-Shared lists is tenant-specific; replace it with a live check
that the F3 fixture list (with hyperlink, picture, and term columns)
round-trips through
[`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md).

### F7. Later

Record responses for the read-only live tests (httptest2 or vcr) so they
run in CI without credentials. Needs the recordings scrubbed of tenant
names, ids, and tokens, so do it after F5.

A CI job (manual or scheduled) that runs the live tests with the
service-principal variables and a dedicated site.
