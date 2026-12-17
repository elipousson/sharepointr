# Set SharePoint list settings

`sp_list_settings()` creates an options object for the `settings`
argument of
[`update_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md).
It checks the options without making any requests. Settings are SP.List
properties set with the SharePoint REST API, which needs a delegated
login with the Manage Lists permission.

`item_read` and `item_write` set the list's item-level permissions (the
"Item-level permissions" section of the list's advanced settings,
SP.List properties `ReadSecurity` and `WriteSecurity`):

- `item_read = "all"`: users can read all items. `"own"`: users can read
  only the items they created.

- `item_write = "all"`: users can create and edit all items. `"own"`:
  users can create items and edit only the items they created. `"none"`:
  users can't create or edit items, which makes the list read only.

These settings narrow what a user's permission level allows, never widen
it, and don't apply to users who can manage the list (e.g. site owners).
They don't break permission inheritance and are undone by setting them
back to `"all"`. They can't be set for a document library.

## Usage

``` r
sp_list_settings(..., item_read = NULL, item_write = NULL)
```

## Arguments

- ...:

  Must be empty.

- item_read:

  Optional. `"all"` or `"own"`. `NULL` (default) leaves the setting
  unchanged.

- item_write:

  Optional. `"all"`, `"own"`, or `"none"`. `NULL` (default) leaves the
  setting unchanged.

## Value

A `sp_list_settings` object.

## See also

[`list_sp_permissions()`](https://elipousson.github.io/sharepointr/reference/list_sp_permissions.md)
to list who has access to a list.

## Examples

``` r
# Make a list read only for users who can't manage it
sp_list_settings(item_write = "none")
#> <sp_list_settings>
#> • item_write: none

# Users see and edit only their own items
sp_list_settings(item_read = "own", item_write = "own")
#> <sp_list_settings>
#> • item_read: own
#> • item_write: own

if (FALSE) { # \dontrun{
update_sp_list(
  "Projects",
  display_name = "DNU - Projects",
  settings = sp_list_settings(item_write = "none"),
  site_url = "<SharePoint site url>"
)
} # }
```
