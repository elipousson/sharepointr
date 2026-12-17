# List and get versions of a SharePoint list item

`list_sp_list_item_versions()` lists the versions of a SharePoint list
item and when and by whom they were saved, along with the values of the
item's columns (fields) at the time of each version.
`get_sp_list_item_version()` returns a single version. Unlike files,
list item versions don't have separate content to download: the field
values are the content.

## Usage

``` r
list_sp_list_item_versions(
  id = NULL,
  ...,
  sp_list_item = NULL,
  n = NULL,
  modified_between = NULL,
  fields = TRUE,
  system_fields = FALSE,
  display_names = FALSE,
  item_cols = c("id", "none", "summary"),
  version_cols = c("properties", "all"),
  as_data_frame = TRUE
)

get_sp_list_item_version(
  version_id,
  id = NULL,
  ...,
  sp_list_item = NULL,
  fields = TRUE,
  system_fields = FALSE,
  display_names = FALSE,
  item_cols = c("id", "none", "summary"),
  version_cols = c("properties", "all"),
  as_data_frame = TRUE
)
```

## Arguments

- id:

  A SharePoint list item ID. Required unless `sp_list_item` is supplied.

- ...:

  Additional parameters passed to
  [`get_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
  to find the list (e.g. `list_name` and `site_url`) if `sp_list_item`
  is not supplied.

- sp_list_item:

  A `ms_list_item` object. If supplied, `id` and parameters passed to
  `...` are ignored.

- n:

  Maximum number of versions to return, starting with the newest
  (latest). Defaults to `NULL` (all versions). Applied after
  `modified_between`.

- modified_between:

  A length 2 vector of dates or date-times with the start and end of the
  period to return versions for (inclusive, as in
  [`dplyr::between()`](https://dplyr.tidyverse.org/reference/between.html)).
  Use `NA` for an open start or end. A `Date` end includes that whole
  day. Character values are parsed as UTC. If the lubridate package is
  installed, a
  [`lubridate::interval()`](https://lubridate.tidyverse.org/reference/interval.html)
  is also accepted.

- fields:

  Fields to return with each version. If `TRUE` (default), return all
  fields (excluding system fields unless `system_fields = TRUE`). If
  `FALSE`, only return version information. If a character vector,
  return only the fields with these internal names.

- system_fields:

  If `TRUE`, keep system fields (e.g. `Modified`, `Created`,
  `_UIVersionString`, and `Attachments`). Defaults to `FALSE`.

- display_names:

  If `TRUE`, use the column display names (from the list column
  definitions) as the names of the field columns instead of the internal
  names. This requires an additional API request. Defaults to `FALSE`.

- item_cols:

  Item columns to add to the returned data frame: `"id"` (default) adds
  `item_id`, `list_id`, and `site_id`, `"summary"` also adds
  `item_web_url`, and `"none"` adds no item columns.

- version_cols:

  Version columns to return: `"properties"` (default) returns
  `version_id`, `version`, `last_modified`, `last_modified_by`,
  `last_modified_by_email`, and `last_modified_by_id` and `"all"` also
  returns everything else the API provides.

- as_data_frame:

  If `TRUE` (default), return a data frame. If `FALSE`, return the
  response from the API as a list.

- version_id:

  Version ID, e.g. `"3.0"`, as returned by
  `list_sp_list_item_versions()`.

## Value

For `list_sp_list_item_versions()`, a data frame with one row for each
version (newest first) if `as_data_frame = TRUE` or a list with the
versions in `value` otherwise. For `get_sp_list_item_version()`, a one
row data frame or a list.

## Details

These functions use the `do_operation` method for a `ms_list_item`
object directly. The intent is to add comparable methods back to the
Microsoft365R package which may include changes to the functionality and
output of these functions.

Versions are only available if versioning is enabled for the list.
Versions are returned from newest to oldest and `n` is sent to the API
as `$top` to limit the size of the response for items with many
versions. If `modified_between` is used, all versions are requested and
`n` is applied afterward. SharePoint may combine edits made close
together into a single version.

## Field values

Fields are returned with the internal column names that the Graph API
uses (e.g. `"Title"` or `"field_3"`) unless `display_names = TRUE`.
Fields that were empty in a version are missing from the API response
and are `NA`. Columns with multiple values are returned as list columns.
Person and lookup columns are returned as a `LookupId` column with the
ID of the person or lookup item (e.g. `"OwnerLookupId"`).

By default, the system fields that duplicate the version information or
that are rarely useful (e.g. `Modified`, `Created`, `Attachments`) are
dropped. Use `system_fields = TRUE` to keep them. Field columns with the
same name as a version column are prefixed with `"field_"`.

## Version IDs

Version IDs (e.g. `"3.0"`) are only unique within a single item. Use
`item_cols = "id"` (the default) to keep the item, list, and site IDs
alongside the version ID if you combine the results for more than one
item. The Graph API has no alias for the current version. The newest
version is the first row of `list_sp_list_item_versions()`.

See the Microsoft Graph documentation for [listing
versions](https://learn.microsoft.com/en-us/graph/api/listitem-list-versions)
and the [listItemVersion
resource](https://learn.microsoft.com/en-us/graph/api/resources/listitemversion).

## Examples

``` r
if (FALSE) { # \dontrun{
# List the five most recent versions of an item
list_sp_list_item_versions(
  id = 1,
  list_name = "Projects",
  site_url = "<SharePoint site URL>",
  n = 5
)

# Only return the Title and Status fields, with display names
list_sp_list_item_versions(
  sp_list_item = sp_list_item,
  fields = c("Title", "Status"),
  display_names = TRUE
)
} # }
```
