# List, restore, and permanently delete items in the SharePoint recycle bin

`list_sp_recycle_bin()` lists deleted files and folders from a document
library in the site recycle bin. `restore_sp_recycle_bin_items()`
restores deleted items to their original location.
`delete_sp_recycle_bin_items()` permanently deletes items from the
recycle bin. They can't be recovered afterwards (unless a site
collection administrator can still find them in the second-stage recycle
bin).

The Microsoft Graph API does not support the recycle bin for SharePoint
document libraries so these functions use the SharePoint REST API. This
requires a delegated (user) login, like the other functions that use the
REST API.

## Usage

``` r
list_sp_recycle_bin(
  path = NULL,
  ...,
  filter = NULL,
  n = Inf,
  recurse = TRUE,
  drive_name = NULL,
  drive_id = NULL,
  drive = NULL,
  site_url = NULL
)

restore_sp_recycle_bin_items(
  items = NULL,
  ...,
  ids = NULL,
  drive_name = NULL,
  drive_id = NULL,
  drive = NULL,
  site_url = NULL
)

delete_sp_recycle_bin_items(
  items = NULL,
  confirm = TRUE,
  ...,
  ids = NULL,
  drive_name = NULL,
  drive_id = NULL,
  drive = NULL,
  site_url = NULL
)
```

## Arguments

- path:

  Path to a folder in the drive. If `NULL` (default), items deleted from
  the entire drive are listed.

- ...:

  Additional parameters passed to
  [`get_sp_site()`](https://elipousson.github.io/sharepointr/reference/sp_site.md)
  or
  [`Microsoft365R::get_sharepoint_site()`](https://rdrr.io/pkg/Microsoft365R/man/client.html).

- filter:

  Optional. A string with an OData filter expression used to limit the
  items returned, combined with the drive and `path` using `and`. The
  filter uses SharePoint REST API field names, not Microsoft Graph
  property names: `LeafName` (item name), `DirName` (server-relative
  folder path), `DeletedByName`, `DeletedDate`, `Size`, and `ItemType`
  (1 for files and 5 for folders). Dates use the form
  `DeletedDate gt datetime'2026-12-01T00:00:00Z'`.

- n:

  Maximum number of items to return. Items are sorted with the most
  recently deleted first so `n = 10` returns the 10 most recently
  deleted items. SharePoint returns at most 5,000 items per request so
  larger values are capped (with a warning if the limit is reached).
  Defaults to `Inf`.

- recurse:

  If `TRUE` (default), include items deleted from folders within `path`.

- drive_name, drive_id:

  SharePoint Drive name or ID passed to `get_drive` method for
  SharePoint site object.

- drive:

  A `ms_drive` object. If `drive` is supplied, `drive_name` and
  `drive_id` are ignored.

- items:

  A data frame returned by `list_sp_recycle_bin()` (or a subset of its
  rows).

- ids:

  A character vector of recycle bin item IDs. Used instead of `items`.

- confirm:

  If `TRUE`, ask for confirmation before permanently deleting items. If
  `TRUE` and the session is not interactive, the function will error.

## Value

`list_sp_recycle_bin()` returns a data frame with columns `id`, `name`,
`dir` (the folder the item was deleted from, relative to the drive),
`type` ("file", "folder", or "list item"), `size`, `deleted_by`, and
`deleted_date`, sorted with the most recently deleted items first. The
restore and delete functions invisibly return the IDs of the items.

## Examples

``` r
drive_url <- "<link to SharePoint document library>"

if (is_sp_url(drive_url)) {
  bin <- list_sp_recycle_bin(drive_name = drive_url)

  # The 10 most recently deleted files
  list_sp_recycle_bin(
    drive_name = drive_url,
    filter = "ItemType eq 1",
    n = 10
  )

  restore_sp_recycle_bin_items(bin[1, ])
}
```
