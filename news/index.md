# Changelog

## sharepointr (development version)

### Added

- [`update_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
  gains a `settings` argument for list settings created with the new
  [`sp_list_settings()`](https://elipousson.github.io/sharepointr/reference/sp_list_settings.md).
  [`sp_list_settings()`](https://elipousson.github.io/sharepointr/reference/sp_list_settings.md)
  checks the options without making requests and supports the list’s
  item-level permissions: `item_read` (`"all"` or `"own"` items) and
  `item_write` (`"all"`, `"own"`, or `"none"`).
  `sp_list_settings(item_write = "none")` makes a list read only for
  users who can’t manage it, without breaking permission inheritance.
  Settings are applied with the SharePoint REST API (a delegated login
  is required).
  [`update_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
  no longer calls the Graph API when only `settings` is supplied.
  (2026-12-17)
- Add
  [`list_sp_permissions()`](https://elipousson.github.io/sharepointr/reference/list_sp_permissions.md)
  to list who has access to a SharePoint list or list item (SharePoint
  groups, users, Microsoft Entra groups, applications, and sharing
  links) with the Microsoft Graph API. Each row has the SharePoint
  principal id, the role (`read`, `write`, or `owner`), and whether the
  permission is inherited. Graph returns permissions for users who can’t
  list role assignments with the SharePoint REST API. (2026-12-17)
- [`upload_sp_list_image()`](https://elipousson.github.io/sharepointr/reference/upload_sp_list_image.md)
  uploads an image to the folder SharePoint uses for list images
  (`SiteAssets/Lists/{list id}`) and returns the value to write to an
  image (thumbnail) or picture column with
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  or
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md).
  (2026-12-16)
- [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  can change a hyperlink column to a picture column (or back) with the
  SharePoint REST API. (2026-12-16)
- [`create_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md),
  [`create_sp_list_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_column.md),
  and
  [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  can create hyperlink, picture, thumbnail, geolocation, and term
  columns, and the list item functions can write hyperlink and
  geolocation values. The Graph API only allows these with an
  undocumented `Prefer: apiversion=2.1` request header, so it is sent
  for these requests (and only these requests, since it changes how
  other values are read). Picture columns are created as hyperlink
  columns and then changed with the SharePoint REST API (which needs a
  delegated login), and term columns are added after a new list is
  created. Hyperlink values are lists with `Url` and `Description`;
  geolocation values are lists with `latitude` and `longitude` or
  well-known text points (e.g. from an `sf` point column with
  `coerce = "geometry"`). Values read with
  [`list_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
  can be written back. (2026-12-16)
- [`get_sp_list_definition()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md),
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md),
  [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md),
  and
  [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  now get the column type of hyperlink, picture, thumbnail, and term
  columns, which the Graph API only returns for a request with the
  undocumented `Prefer: apiversion=2.1` header. If the list has a column
  without a type, the columns are read again with the header, which
  works with delegated and app logins. If that doesn’t return a type,
  the SharePoint REST API is used as a fallback (delegated logins only;
  skip it with the new `rest_types = FALSE` argument). These columns are
  now included in list definitions and compared like other columns, but
  changes to their column type properties are blocked (except
  `hyperlinkOrPicture.isPicture`, see above). If no type can be read,
  there’s a warning (once for each site for the REST API) and the
  columns are left out of definitions and never deleted.
  `write_sp_list_yaml(merge = TRUE)` now keeps a column from the
  existing file only if it may still be in the list, so columns deleted
  from the list are dropped from the file. (2026-12-16)
- Add
  [`list_sp_recycle_bin()`](https://elipousson.github.io/sharepointr/reference/sp_recycle_bin.md),
  [`restore_sp_recycle_bin_items()`](https://elipousson.github.io/sharepointr/reference/sp_recycle_bin.md),
  and
  [`delete_sp_recycle_bin_items()`](https://elipousson.github.io/sharepointr/reference/sp_recycle_bin.md)
  to list, restore, and permanently delete items in the site
  (first-stage) recycle bin of a document library, and a `permanent`
  argument to
  [`delete_sp_item()`](https://elipousson.github.io/sharepointr/reference/delete_sp_item.md)
  to skip the recycle bin. The Microsoft Graph API only supports the
  recycle bin for SharePoint Embedded so these use the SharePoint REST
  API (a delegated login is required).
  [`list_sp_drive_items()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md)
  is a new alias for
  [`sp_dir_info()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md).
  (2026-12-07)
- Add
  [`list_sp_list_item_versions()`](https://elipousson.github.io/sharepointr/reference/list_sp_list_item_versions.md)
  and
  [`get_sp_list_item_version()`](https://elipousson.github.io/sharepointr/reference/list_sp_list_item_versions.md)
  to list or get the versions of a SharePoint list item as a data frame,
  with the field values from each version. Arguments mirror
  [`list_sp_item_versions()`](https://elipousson.github.io/sharepointr/reference/list_sp_item_versions.md)
  (`n`, `modified_between`, `item_cols`, `version_cols`,
  `as_data_frame`) and add `fields` (all, none, or selected internal
  column names, which are sent to the API with `$select`),
  `system_fields` (system fields such as `Modified` are dropped by
  default), and `display_names` (use column display names for the field
  columns). Multi-value fields are list columns and person and lookup
  fields are `LookupId` columns. Helpers shared with the item version
  functions (paging, date filtering, sorting, and flattening nested
  lists) moved to `R/utils-versions.R`. (2026-12-03)
- [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  and
  [`update_sp_item_properties()`](https://elipousson.github.io/sharepointr/reference/sp_item_properties.md)
  gain a `validate` argument (and
  [`create_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_item.md)
  gains `.validate`) to check values against the list column definitions
  after they are coerced. With `validate = "warn"` or `"error"`, text
  longer than the column `maxLength`, numbers outside the column minimum
  and maximum, values that aren’t a choice, and missing values in
  required columns (without a default value) are reported together with
  the item and column. Missing required values are always a warning
  since SharePoint creates items without them. The default is
  `validate = "none"`. (2026-11-19)
- [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  and
  [`update_sp_item_properties()`](https://elipousson.github.io/sharepointr/reference/sp_item_properties.md)
  gain an `unmatched_fields` argument that replaces `check_fields` and
  `strict`: `"drop"` (the default) drops names that don’t match a list
  field with a message, `"error"` is an error for any unmatched name
  (`strict = TRUE`), and `"keep"` sends names without checking them
  (`check_fields = FALSE`). `check_fields` and `strict` are soft
  deprecated. (2026-11-18)
- [`update_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  is now an error if both `sp_list` and `sp_list_item` are supplied, and
  gets the list column definitions for a `sp_list_item` object so
  `unmatched_fields` and `coerce` also work for list item objects.
  (2026-11-18)
- [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`create_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_item.md)
  (`.coerce`), and
  [`update_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  gain a `coerce` argument. With the default `coerce = "basic"`, values
  are converted to match the list column type before items are sent:
  numbers, logical values, and factors to text for text and choice
  columns (a number sent to a text column caused a “General exception
  while processing (HTTP 500 generalException)” error), text to numbers
  for number and currency columns, and whole numbers or text to integers
  for lookup and person `LookupId` fields. Values that can’t be
  converted are left unchanged with a warning. Use `coerce = "asis"` to
  send values unchanged or `coerce = "geometry"` to also convert `sf`
  geometry columns to WKT. Data with a geometry column is now an error
  unless `coerce = "geometry"`. (2026-11-18)
- Exported functions no longer have a `call` argument and now report
  errors from their own call (e.g. `Error in`list_sp_list_items()`:`)
  instead of from the caller’s environment. This fixes a confusing “`fn`
  must be supplied” error from rlang (r-lib/rlang `call_match()`) when
  an argument check fails in a function called directly from a knitr
  chunk or with [`eval()`](https://rdrr.io/r/base/eval.html).
  [`create_column_definition()`](https://elipousson.github.io/sharepointr/reference/create_column_definition.md)
  keeps its `call` argument. (2026-11-17)
- [`get_sp_list()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  (and functions that use it such as
  [`list_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
  and
  [`delete_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md))
  now falls back to matching `list_name` against the list display name
  if there is no match for the internal name, and reports the match.
  This helps for lists created with names such as `"my-list"` since
  SharePoint removes some characters (e.g. hyphens) from the internal
  name. Multiple lists with the same display name are an error.
  [`create_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
  now reports the internal list name if it differs from `list_name`.
  (2026-11-17)
- [`get_sp_site()`](https://elipousson.github.io/sharepointr/reference/sp_site.md)
  now suggests re-authenticating or running
  [`AzureAuth::clean_token_directory()`](https://rdrr.io/pkg/AzureAuth/man/get_azure_token.html)
  when Microsoft365R fails with an “Unable to refresh token” error.
  (2026-11-17)
- Add
  [`sp_workbook_sheets()`](https://elipousson.github.io/sharepointr/reference/sp_workbook.md),
  [`sp_workbook_range_read()`](https://elipousson.github.io/sharepointr/reference/sp_workbook.md),
  and
  [`sp_workbook_range_write()`](https://elipousson.github.io/sharepointr/reference/sp_workbook.md)
  (experimental) to list worksheets and read or write cell ranges in a
  SharePoint or OneDrive Excel workbook with the Excel REST API, without
  downloading and uploading the file.
  [`sp_workbook_session_create()`](https://elipousson.github.io/sharepointr/reference/sp_workbook_session_create.md)
  and
  [`sp_workbook_session_close()`](https://elipousson.github.io/sharepointr/reference/sp_workbook_session_create.md)
  manage workbook sessions, and
  [`local_sp_workbook_session()`](https://elipousson.github.io/sharepointr/reference/local_sp_workbook_session.md)
  sets a session for a workbook (using the
  `sharepointr.workbook_session` option) so it doesn’t need to be passed
  as `session_id`. (2026-10-30)
- [`list_sp_item_versions()`](https://elipousson.github.io/sharepointr/reference/list_sp_item_versions.md)
  is rewritten to return a tidy data frame (`version_id`, `version`,
  `last_modified` as POSIXct, `last_modified_by`,
  `last_modified_by_email`, `last_modified_by_id`, `size`) with
  `item_id` and `drive_id` columns. It now follows paged responses,
  sorts versions newest first, and gains `n` (the newest versions, sent
  to the API as `$top`) and `modified_between` arguments (filtering is
  applied after requesting versions since the Graph API does not support
  it), plus `item_cols` and `version_cols` arguments to control the
  columns returned. The short-lived download URL is only returned with
  `version_cols = "all"`. Add
  [`get_sp_item_version()`](https://elipousson.github.io/sharepointr/reference/list_sp_item_versions.md)
  and
  [`download_sp_item_version()`](https://elipousson.github.io/sharepointr/reference/list_sp_item_versions.md)
  to get a single version or save a previous version of a file.
  (2026-11-04)
- [`download_sp_list()`](https://elipousson.github.io/sharepointr/reference/download_sp_list.md)
  now flattens `createdBy` and `lastModifiedBy` columns with a new
  internal `flatten_df_col()` helper (based on
  [`tidyr::unnest_wider()`](https://tidyr.tidyverse.org/reference/unnest_wider.html))
  that replaces `fmt_sp_list_col()`, handles nested columns, and keeps
  the flattened columns in the position of the original column.
  (2026-11-04)
- [`sp_dir_ls()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md)
  gains `recurse` and `.batch` arguments (like
  [`fs::dir_ls()`](https://fs.r-lib.org/reference/dir_ls.html)),
  `full_names` defaults to `recurse`, and `type` now works with
  `info = "name"`. `sp_dir_info(recurse = TRUE, full_names = FALSE)` now
  warns since names are relative to each directory. When more than one
  `path` is supplied, `sort` is applied to the combined result, and
  strings are sorted in the C locale whatever the user’s locale.
  (2026-10-26)
- Add a `.batch` argument to
  [`sp_dir_info()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md).
  By default (`.batch = TRUE`), `sp_dir_info(recurse = TRUE)` now
  requests up to 20 directories at a time with Microsoft Graph `$batch`
  requests, which was about 11 times faster than a request per directory
  when listing a folder with 6,595 items (10 seconds instead of 110).
  Throttled requests are retried after the delay requested by the API.
  If [carrier](https://github.com/r-lib/carrier) and
  [mirai](https://mirai.r-lib.org) are installed and
  [`mirai::daemons()`](https://mirai.r-lib.org/reference/daemons.html)
  are set, the `$batch` requests for each level are also sent in
  parallel (about 1.4 to 1.8 times faster with 4 daemons in testing).
  Use `.batch = FALSE` or `options(sharepointr.batch = FALSE)` to send a
  request per directory. (2026-10-21)
- `sp_dir_info(recurse = TRUE)` now lists directories level by level and
  shows a single progress bar (directories listed and queued) instead of
  a bar that reset for each directory. `regexp` and `type` are now
  applied after all directories are listed (as in
  [`fs::dir_info()`](https://fs.r-lib.org/reference/dir_ls.html)), so
  non-matching directories are still searched and `type = "file"` works
  with `recurse = TRUE`. A new `sort` argument sorts results by name,
  size, created time, or modified time (e.g. `"name-asc"`, the default
  for recursive results). Also fixes subdirectory paths when
  `full_names = FALSE`. (2026-10-21)
- [`sp_dir_info()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md)
  and
  [`sp_dir_ls()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md)
  now request the children of a folder directly from the Graph API
  instead of using the Microsoft365R `list_items` method. Add a `select`
  argument to
  [`sp_dir_info()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md)
  to request additional driveItem properties (e.g. `"webUrl"`) without
  `info = "all"`, and the properties needed by `sort` (such as created
  or modified time) are now requested automatically. Item names in the
  drive root no longer have a leading slash when `full_names = TRUE`,
  and path segments with reserved characters such as `#` are now
  encoded. (2026-10-21)
- Add
  [`update_sp_item_properties()`](https://elipousson.github.io/sharepointr/reference/sp_item_properties.md)
  (experimental) to rename a file or folder or update the values of
  document library columns for an item. Field values are updated with
  [`update_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  so the same field name checks and formatting are used. (2026-10-14)
- Add a `fields` argument to
  [`get_sp_item_properties()`](https://elipousson.github.io/sharepointr/reference/sp_item_properties.md)
  and
  [`update_sp_item_properties()`](https://elipousson.github.io/sharepointr/reference/sp_item_properties.md).
  If `fields = TRUE`, the document library column values for the item
  are added as a `fields` element (a named list) or, if
  `as_data_frame = TRUE`, a `fields` list column with a 1 row data
  frame. (2026-10-14)
- Add
  [`sp_item_copy()`](https://elipousson.github.io/sharepointr/reference/sp_item_copy.md),
  [`sp_item_move()`](https://elipousson.github.io/sharepointr/reference/sp_item_copy.md),
  [`sp_dir_copy()`](https://elipousson.github.io/sharepointr/reference/sp_item_copy.md),
  and
  [`sp_dir_move()`](https://elipousson.github.io/sharepointr/reference/sp_item_copy.md)
  (experimental) to copy and move SharePoint files and folders. The
  interface is based on
  [`fs::file_copy()`](https://fs.r-lib.org/reference/copy.html),
  [`fs::file_move()`](https://fs.r-lib.org/reference/file_move.html),
  and [`fs::dir_copy()`](https://fs.r-lib.org/reference/copy.html): if
  `new_path` is an existing folder, items are placed inside it.
  `new_path` can also be a SharePoint folder or library URL, and items
  can be copied (but not moved) to another drive or site. Set
  `overwrite = TRUE` to replace an existing item. By default, the copy
  functions wait for each copy to finish (`wait = TRUE`) so that a
  failed copy is reported. (2026-10-14)
- [`download_sp_item()`](https://elipousson.github.io/sharepointr/reference/download_sp_item.md)
  (with multiple items) and
  [`upload_sp_items()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
  now download or upload items in parallel if
  [carrier](https://github.com/r-lib/carrier) and
  [mirai](https://mirai.r-lib.org) are installed and
  [`mirai::daemons()`](https://mirai.r-lib.org/reference/daemons.html)
  are set. Folders are always uploaded one at a time. For batch
  downloads, the drive is now looked up once instead of for each item
  (unless items are SharePoint URLs).
  [`upload_sp_items()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
  now checks that every `file` or `src` exists before uploading any
  files. (2026-10-13)
- Add a `.batch` argument to
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  and
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md).
  By default, items are now sent with Microsoft Graph `$batch` requests
  (up to 20 items per request), which was 7 to 9 times faster than a
  request per item in testing (and 10 to 15 times faster with
  [`mirai::daemons()`](https://mirai.r-lib.org/reference/daemons.html)
  set). Throttled requests are retried after the delay requested by the
  API. If any items fail, the other items are still sent and the error
  lists the failed items. Use `.batch = FALSE` or
  `options(sharepointr.batch = FALSE)` to send a request per item. Items
  created in a `$batch` request may not get IDs in the same order as the
  input data (use `.batch = FALSE` if the order of IDs matters).
  (2026-10-10)
- Add
  [`upload_sp_items()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
  function (2024-06-24).
- Add vignette for reading and writing items from SharePoint
  ([\#9](https://github.com/elipousson/sharepointr/issues/9);
  2024-07-25).
- Add
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  function and refactor
  [`update_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  to use
  [`rlang::list2()`](https://rlang.r-lib.org/reference/list2.html) and
  [`rlang::inject()`](https://rlang.r-lib.org/reference/inject.html)
  which adds support for data frame inputs. (2024-08-10)
- Add `display_nm` argument to
  [`list_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
  allowing use of list display names as labels or replacements for field
  names in results. (2024-08-10)
- Add
  [`download_sp_list()`](https://elipousson.github.io/sharepointr/reference/download_sp_list.md)
  (2024-10-10).
- Add
  [`create_column_definition()`](https://elipousson.github.io/sharepointr/reference/create_column_definition.md)
  and related functions for creating lists equivalent to
  columnDefinition objects. (2025-05-02)
- Add
  [`update_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
  for limited updates to Microsoft List metadata. (2025-07-24)
- Add [purrr](https://purrr.tidyverse.org/) to imports to incorporate
  new
  [`purrr::in_parallel()`](https://purrr.tidyverse.org/reference/in_parallel.html)
  function. Requires users have
  [carrier](https://github.com/r-lib/carrier) and
  [mirai](https://mirai.r-lib.org) installed and set workers using
  [`mirai::daemons()`](https://mirai.r-lib.org/reference/daemons.html).
  (2025-07-25)
- Add support for reading list items with
  [`read_sharepoint()`](https://elipousson.github.io/sharepointr/reference/read_sharepoint.md).
  (2025-08-26)
- Add
  [`delete_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  and
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md).
  (2025-08-26)
- Add
  [`copy_column_definition_list()`](https://elipousson.github.io/sharepointr/reference/copy_column_definition_list.md)
  (2026-03-13)
- Add
  [`update_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md).
  (2026-05-28)
- Add the `order_by` and `order_dir` arguments to
  [`list_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md).
  (2026-06-05)
- Add support for `ms_drive_item` inputs for `dest` argument of
  [`upload_sp_item()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
  and
  [`upload_sp_items()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md).
  (2026-06-12)
- Add
  [`pull_sp_list_cols()`](https://elipousson.github.io/sharepointr/reference/pull_sp_list_cols.md)
  (internal) to get a named index of list columns from
  [`get_sp_list_metadata()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  output matching a column type (e.g. “lookup” or “choice”), a column
  property (e.g. “required” or “hidden”), or a `keep` value (“all”,
  “editable”, or “external”). Supports both data frame and list
  metadata;
  [`get_sp_list_metadata()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  now uses it to filter columns. (2026-09-24)
- Add support for updating list fields with multi-choice (checkbox)
  values —
  [`update_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)/[`create_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_item.md)
  now append [@odata](https://github.com/odata).type Collection hints so
  the Graph API accepts multi-value fields.
- Allow
  [`delete_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)/[`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  to accept a data frame for `item_id` (uses its id column).
- Allow
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  to accept an unnamed list of named lists (one record per item, each
  with an `.id` element) as well as a data frame. Fields missing from a
  record are left unchanged. (2026-10-01)
- Allow
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  to accept an unnamed list of named lists (one record per item) for
  `item_id`. Add a `.id` argument to
  [`delete_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  and
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  to set the id column or element name. (2026-10-01)
- Allow
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  to accept a list of named lists (one record per item) as well as a
  data frame.
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md),
  [`update_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md),
  and
  [`fmt_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md)
  now accept the same list inputs (a single record, where supported, or
  a named or unnamed list of records) with the same error message.
  (2026-10-10)
- Add a `strict` argument to
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  (matching
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md))
  to error if any column or record field name doesn’t match a list
  field. (2026-10-10)
- Add
  [`update_sp_list_person_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md)
  for updating person or group columns (matched by email address using
  the site “User Information List”) and
  [`fmt_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md)
  for formatting lookup or person columns as “{column_name}LookupId”
  values. These replace `sp_user_id_as_lookup_id()` and
  `fmt_person_lookup_id_values()`. (2026-10-01)
- Add
  [`create_sp_list_person_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md)
  (experimental) for creating person or group columns. (2026-10-01)
- Export
  [`create_sp_list_lookup_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md),
  [`update_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md),
  [`update_sp_list_person_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md),
  [`fmt_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md),
  and
  [`list_sp_site_user_info()`](https://elipousson.github.io/sharepointr/reference/list_sp_site_user_info.md)
  as experimental functions (no longer internal).
  [`create_sp_list_lookup_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md)
  and the update functions now use a consistent argument order (`data`
  first for update functions and `sp_list` first for create functions),
  `lookup_list` can be a `ms_list` object, list name, or list URL (and
  must be in the same site as `sp_list`), and the `sp_lookup_list`
  argument is removed.
  [`update_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md)
  and
  [`fmt_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md)
  accept a data frame or list of records, support a different join
  column name for the lookup list (`lookup_join_column`) and
  case-insensitive matching (`ignore_case`), and list any values that
  can’t be matched. (2026-10-01)
- Add `user_type` and `filter` arguments to
  [`list_sp_site_user_info()`](https://elipousson.github.io/sharepointr/reference/list_sp_site_user_info.md).
  Use `user_type = "visible"` to exclude hidden users. (2026-10-01)
- Add a YAML format for SharePoint list definitions that uses Microsoft
  Graph list and columnDefinition property names (`displayName`,
  `description`, `list` for listInfo settings like `template`, and
  `columns`), with `custom` metadata (at the list or column level)
  passed through without validation. Read-only list properties
  (e.g. `id`, `webUrl`, `createdDateTime`, and `parentReference`) and
  column ids can be included as a reference to an existing list; they
  are never sent to SharePoint.
  [`get_sp_list_definition()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  and
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  include the stable read-only properties and column ids by default
  (`read_only = "stable"`). Add
  [`read_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md),
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md),
  [`get_sp_list_definition()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md),
  [`as_sp_list_definition()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md),
  and
  [`sp_list_definition_table()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition_table.md)
  (also used by an
  [`as.data.frame()`](https://rdrr.io/r/base/as.data.frame.html) method)
  as experimental functions.
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  keeps the comment header, column order, and `custom` metadata from an
  existing file (`custom` metadata in a definition passed to
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  takes precedence). A definition with no columns (e.g. a list with only
  the default Title column) is written as `columns: []`. An optional
  document start marker (`---`) can end the comment header, and
  `write_sp_list_yaml(doc_start = )` controls whether one is written (by
  default, only if the existing file has one).
  [`read_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  errors on a file with more than one YAML document. Requires
  [yaml12](https://posit-dev.github.io/r-yaml12/) (added to Suggests).
  (2026-10-09)
- Add
  [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  and
  [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  (experimental) to compare column definitions with an existing list and
  apply the changes. Only changed properties are sent. Changes the Graph
  API can’t make (switching between single and multiple lines of text or
  single and multiple choice, and column validation) use the SharePoint
  REST API. Changes that may cause data loss are skipped unless
  `allow_data_loss = TRUE`, and changes that can’t be made
  (e.g. changing the column type) are reported as blocked. (2026-10-09)
- Add
  [`list_sp_list_views()`](https://elipousson.github.io/sharepointr/reference/list_sp_list_views.md),
  [`get_sp_list_view()`](https://elipousson.github.io/sharepointr/reference/list_sp_list_views.md),
  [`create_sp_list_view()`](https://elipousson.github.io/sharepointr/reference/list_sp_list_views.md),
  [`update_sp_list_view()`](https://elipousson.github.io/sharepointr/reference/list_sp_list_views.md),
  and
  [`delete_sp_list_view()`](https://elipousson.github.io/sharepointr/reference/list_sp_list_views.md)
  (experimental) for SharePoint list views. The Graph API doesn’t
  support views, so these functions use the SharePoint REST API (with a
  delegated login) and the SP.View property names (e.g. `ViewFields`,
  `ViewQuery`, `RowLimit`).
  [`update_sp_list_view()`](https://elipousson.github.io/sharepointr/reference/list_sp_list_views.md)
  only changes properties that differ from the existing view, and the
  default view can’t be deleted. Add
  [jsonlite](https://jeroen.r-universe.dev/jsonlite) to Imports for view
  formatting (`custom_formatter`). (2026-10-09)
- List definitions support an optional `views` key with SP.View
  properties. `create_sp_list(definition = )` creates the views (a view
  titled “All Items” updates the default view), and
  [`get_sp_list_definition()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  and
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  include views if `include_views = TRUE` (default `FALSE`). View
  formatting is written as a YAML mapping. (2026-10-09)
- Add
  [`as_column_definition()`](https://elipousson.github.io/sharepointr/reference/as_column_definition.md)
  to validate a column definition using Graph property names and
  [`column_validation()`](https://elipousson.github.io/sharepointr/reference/column_validation.md)
  to create a column validation definition. (2026-10-09)
- [`create_column_definition()`](https://elipousson.github.io/sharepointr/reference/create_column_definition.md)
  and the `create_*_column()` helpers now accept Graph property names
  passed to `...` (e.g. `allowMultipleLines = TRUE`) and validate all
  properties. Unknown properties are now an error instead of being added
  to the definition. (2026-10-09)
- Add a `definition` argument to
  [`create_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
  to create a list (name, description, template and other listInfo
  settings, and columns) from a definition or YAML file. A `Title`
  column updates the default title column, calculated columns are added
  after the list is created, and column validation is applied with the
  SharePoint REST API. `list_name` is now optional when `definition` is
  supplied.
  [`create_sp_list_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_column.md)
  also accepts definitions from
  [`read_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md).
  (2026-10-09)
- [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  and
  [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  compare and update list views if a definition has a `views` element
  (or skip them with `views = FALSE`). Views are matched by `Id` or
  `Title`, the default view is set after other changes, and the current
  default view can’t be deleted unless another view becomes the default.
  The results have an `object` column (`"list"`, `"column"`, or
  `"view"`) and an `id` column (replacing `column_id`). (2026-10-09)
- [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  and
  [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  use a definition `id` and `parentReference.siteId` to get the list if
  `sp_list` isn’t supplied, and error if the list `id` doesn’t match the
  definition. They also compare and update the list `displayName`,
  `description`, `hidden`, and `contentTypesEnabled` settings. Formulas
  are compared after normalizing the changes SharePoint makes when
  saving a formula. (2026-10-09)
- [`create_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
  and
  [`create_sp_list_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_column.md)
  error if a new list column’s name is longer than 32 characters
  (counting each space or special character as 7, e.g. `_x0020_`), since
  SharePoint cuts it without an error (document libraries allow longer
  names), and warn if a display name is longer than 255 characters (the
  limit on the column settings page; the Graph API accepts longer ones).
  [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  reports adding a column with a long name as `"blocked"`, so
  [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  skips it. (2026-10-09)
- Add
  [`create_sp_drive()`](https://elipousson.github.io/sharepointr/reference/create_sp_drive.md)
  (experimental) to create a document library and return its drive as a
  `ms_drive` object. It wraps
  `create_sp_list(template = "documentLibrary")` and accepts the same
  list definitions, plus a `folders` argument. It doesn’t create
  SharePoint Embedded containers (Graph `fileStorageContainer`), which
  need an app that owns a registered container type. (2026-10-13)
- Add
  [`update_sp_drive()`](https://elipousson.github.io/sharepointr/reference/update_sp_drive.md)
  and
  [`delete_sp_drive()`](https://elipousson.github.io/sharepointr/reference/update_sp_drive.md)
  (experimental) to change the display name or description of a document
  library or delete it. Renaming a library changes the drive name but
  not the library URL.
  [`delete_sp_drive()`](https://elipousson.github.io/sharepointr/reference/update_sp_drive.md)
  asks for confirmation by default and won’t delete the site’s default
  document library.
- List definitions for a document library support an optional `folders`
  key: a sequence of folder paths relative to the library root (parent
  folders are created as needed).
  [`create_sp_list()`](https://elipousson.github.io/sharepointr/reference/create_sp_list.md)
  and
  [`create_sp_drive()`](https://elipousson.github.io/sharepointr/reference/create_sp_drive.md)
  create the folders,
  [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  and
  [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  add missing folders (never deleting any; skip them with
  `folders = FALSE`), and
  [`get_sp_list_definition()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  and
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  include folders if `include_folders = TRUE` (default `FALSE`).
  (2026-10-13)
- List definitions work better for document libraries: the built-in
  library columns (e.g. `FileLeafRef` and `_ExtendedDescription`) are
  left out of
  [`get_sp_list_definition()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  and only compared by
  [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  if a definition includes them, a `Title` column updates the default
  title column of a new library, a view titled “All Documents” updates
  the default view of a new library, and library fields
  (e.g. `LinkFilename`) can be shown in a view without a warning.
  (2026-10-13)

### Fixes

- [`download_sp_list()`](https://elipousson.github.io/sharepointr/reference/download_sp_list.md)
  no longer fails for a list with multiple choice, multiple person or
  lookup, hyperlink, picture, or location values. Hyperlink and location
  values become one column per part (e.g. `Link_Url`), and multiple
  values are combined into one string separated by `"; "` (using the
  display value for person and lookup columns).
  [`list_sp_pages()`](https://elipousson.github.io/sharepointr/reference/list_sp_pages.md)
  no longer fails when pages return `lastModifiedBy` in different forms.
  (2026-12-17)

- [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  and the other list item functions now write a value supplied for a
  lookup or person column by its name (e.g. `Owner`) to the
  `"{name}LookupId"` field (e.g. `OwnerLookupId`), with a message. The
  Graph API ignored the value without an error, so the item was created
  or updated without it. Values are only renamed if `coerce` isn’t
  `"asis"` and the data doesn’t also have the `"{name}LookupId"` field.
  (2026-12-17)

- [`get_sp_drive()`](https://elipousson.github.io/sharepointr/reference/sp_drive.md)
  and the functions that use it
  (e.g. [`list_sp_recycle_bin()`](https://elipousson.github.io/sharepointr/reference/sp_recycle_bin.md),
  [`sp_dir_info()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md),
  and
  [`upload_sp_item()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md))
  now use the default document library of the site if `drive_name`,
  `drive_id`, and `drive_url` are all `NULL`. Before, a site URL alone
  was an error (“Exactly one of `drive_name` or `drive_id` must be
  supplied”). (2026-12-17)

- [`list_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
  now returns the IDs of multiple value lookup and person columns in
  `"{name}LookupId"`. The Graph API only returns them in the `"{name}"`
  field, so `"{name}LookupId"` was always empty and the IDs couldn’t be
  written back. With `select_type = "editable"` or `"external"`, single
  value lookup and person columns now return IDs (they returned `NA`,
  with the display value in an extra `"{name}"` column). (2026-12-16)

- [`get_sp_plan()`](https://elipousson.github.io/sharepointr/reference/sp_plan.md)
  now gets the plan ID from a Planner URL supplied as `plan_title` or
  `plan_id`, including current `planner.cloud.microsoft` URLs (board,
  share, and guest access links) and former `tasks.office.com` URLs.
  Before, a URL was used as the site URL and then looked up as the plan
  title, which never matched. `site` or `site_url` is still required.
  [`get_sp_task()`](https://elipousson.github.io/sharepointr/reference/sp_tasks.md)
  accepts a Planner task URL as `task_id` (which also gives the plan
  ID), and
  [`sp_url_parse()`](https://elipousson.github.io/sharepointr/reference/sp_url_parse.md)
  parses Planner URLs into `plan_id`, `task_id`, `group_id`, and
  `tenant_id`. (2026-12-16)

- SharePoint REST API tokens (used for views, the recycle bin, and some
  column changes) are now cached for each login instead of each
  SharePoint host. Before, after a SharePoint REST API request with a
  delegated login, a request with a different login (e.g. app
  credentials or another user) to the same host could reuse the first
  login’s token for up to an hour. (2026-12-16)

- [`list_sp_recycle_bin()`](https://elipousson.github.io/sharepointr/reference/sp_recycle_bin.md),
  `delete_sp_item(permanent = TRUE)`, and the list view functions now
  build SharePoint REST API query strings with a new internal helper
  that encodes every value. Before, a file, folder, or view name that
  contained text like `%20` was sent unencoded and didn’t match. The
  internal `sp_web_rest_request()` and `sp_list_rest_request()` gain a
  `query` argument, so a query such as `$filter=Hidden eq false` no
  longer fails with “Malformed input to a URL function”. (2026-12-16)

- [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  no longer plans to delete a hyperlink, picture, thumbnail, or term
  column that isn’t in the definitions. The Graph API doesn’t return the
  type of these columns, so
  [`write_sp_list_yaml()`](https://elipousson.github.io/sharepointr/reference/sp_list_definition.md)
  leaves them out of a definition, and `sync_sp_list(delete = TRUE)`
  deleted them (and their values) when it synced that definition.
  They’re now returned with `action = "blocked"` and a note. Add the
  column to the definitions to compare it, or delete it with
  [`delete_sp_list_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_column.md).
  (2026-12-16)

- Fix `sp_dir_info(info = "all", recurse = TRUE)` failing with “Can’t
  combine `..1$folder` \<data.frame\> and `..3$folder` ” when the
  listing included an empty folder. (2026-11-10)

- Fix
  [`write_sharepoint()`](https://elipousson.github.io/sharepointr/reference/write_sharepoint.md)
  saving [officer](https://ardata-fr.github.io/officeverse/) `rxlsx`
  objects with
  [`readr::write_rds()`](https://readr.tidyverse.org/reference/read_rds.html)
  and only matching a lowercase “.xlsx” extension for data frames
  (e.g. `"data.XLSX"` was written as a CSV file). (2026-10-10)

- Fix
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  copying the calling environment (and any objects in it) to every
  parallel worker when
  [`mirai::daemons()`](https://mirai.r-lib.org/reference/daemons.html)
  are set. (2026-10-13)

- Fix
  [`download_sp_item()`](https://elipousson.github.io/sharepointr/reference/download_sp_item.md)
  erroring for a list of items with no `dest` (each item is now
  downloaded using the item name). (2026-10-13)

- Fix
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  and
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  requiring [carrier](https://github.com/r-lib/carrier) and
  [mirai](https://mirai.r-lib.org) (and erroring or prompting to install
  them) even when items aren’t sent in parallel. Items are now only sent
  in parallel with
  [`purrr::in_parallel()`](https://purrr.tidyverse.org/reference/in_parallel.html)
  if both packages are installed and
  [`mirai::daemons()`](https://mirai.r-lib.org/reference/daemons.html)
  are set; otherwise, items are sent sequentially.
  [carrier](https://github.com/r-lib/carrier) and
  [mirai](https://mirai.r-lib.org) are now listed in Suggests and
  [purrr](https://purrr.tidyverse.org/) 1.2.0 or later is now required.
  (2026-10-13)

- Fix
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md),
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  and
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  failing for items with a temporary “Database is read only” error from
  SharePoint when sending many items with `$batch` requests. These
  requests, and requests with a 504 status, are now retried along with
  throttled requests (status 429 or 503). Requests without a
  `Retry-After` header are retried after an increasing delay (2, 4, 8, …
  seconds, up to 60 seconds) and up to 5 times (instead of 3). The error
  for failed items now includes the HTTP status and Graph error code.
  (2026-10-13)

- Fix `Date` values written to list date columns (e.g. with
  [`create_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_item.md)
  or
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md))
  being stored as the previous day on SharePoint sites with a time zone
  west of UTC. `Date` values were sent as midnight UTC
  (e.g. `"2026-10-13T00:00:00Z"`) and are now sent as a date with no
  time or offset (e.g. `"2026-10-13"`), which SharePoint stores using
  the site’s time zone. `POSIXct` values are still sent as UTC
  date-times. (2026-10-13)

- Fix
  [`sp_url_parse()`](https://elipousson.github.io/sharepointr/reference/sp_url_parse.md)
  decoding URL paths twice with [httr2](https://httr2.r-lib.org) 1.1.0
  or later, which changed file, folder, list, or library names that
  include a `%` character (e.g. `"100%.xlsx"`).
  [`sp_url_parse_path()`](https://elipousson.github.io/sharepointr/reference/sp_url_parse.md)
  now expects a decoded path (as returned by
  [`httr2::url_parse()`](https://httr2.r-lib.org/reference/url_parse.html)).
  Requires [httr2](https://httr2.r-lib.org) 1.1.0 or later. (2026-10-10)

- Fix
  [`sp_url_parse()`](https://elipousson.github.io/sharepointr/reference/sp_url_parse.md)
  (and functions that accept a SharePoint URL) for list URLs with no
  view page
  (e.g. `"https://contoso.sharepoint.com/sites/site-name/Lists/list-name"`).
  (2026-10-10)

- [`sp_url_parse()`](https://elipousson.github.io/sharepointr/reference/sp_url_parse.md)
  now errors if a site name can’t be found in a URL, instead of
  returning a site URL with no site name that caused a “not found” error
  from the Graph API. (2026-10-10)

- Fix
  [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  and
  [`sync_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  reporting a `locale` change for a column that was just created from
  the same definition (SharePoint returns locales like `"en-US"` for
  `"en-us"`). Locales are now compared ignoring case. (2026-10-10)

- Fix item id handling for
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`delete_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md),
  and
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md):
  item ids from a data frame, list of records, or vector are now checked
  (as whole numbers or non-empty strings) before any items are changed,
  so a missing or invalid id no longer stops a batch partway through.
  Item ids are sent as strings.
  [`delete_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  errors for more than one item id or for unused arguments, and
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  errors if both `item_id` and `filter` are supplied. (2026-10-10)

- Fix
  [`update_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  sending an empty update when only the `.id` field is left after
  dropping `NA` values (with `.id` other than `"id"`) and erroring when
  no fields are supplied. (2026-10-10)

- Fix
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  returning modified `data` (and both
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  and
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  returning empty `data` visibly): the input is now always returned
  invisibly and unmodified.
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  also checks `data` before any API calls or creating a list.
  (2026-10-10)

- Fix
  [`update_sp_list_column()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_column.md)
  sending the whole column definition: only properties that differ from
  the existing column are sent. (2026-10-09)

- Fix
  [`create_number_column()`](https://elipousson.github.io/sharepointr/reference/create_column_definition.md)
  rejecting decimal `max` and `min` values. (2026-10-09)

- Fix
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  and
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  handling of named lists: a single named list record (with an `.id`
  element) or a named list of records is now supported. Previously,
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  only sent the first field from a named list, and
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  used every element of a named list as an item id. Other named lists
  now error. (2026-10-06)

- Fix
  [`list_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
  returning no items for a filtered query on a list with more than 5,000
  items when the first page of results is empty. The Graph API evaluates
  these queries in batches, and an empty first page caused all later
  items to be dropped. (2026-10-05)

- Fix updates to multi-value lookup and person or group columns:
  `"{name}LookupId"` values are now sent as a `Collection(Edm.Int32)`
  (lookup ID values are often returned as strings). (2026-10-01)

- Fix
  [`delete_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md)
  erroring with a data frame `item_id` (the id value is now pulled from
  the data frame before checking arguments and getting the list item).
  (2026-10-01)

- Fix
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  validating fields again for every item: fields are now validated once
  per call, so `check_fields = FALSE` is respected, and list column
  metadata is requested once per call (and shared for field validation
  and identifying multi-value fields) instead of for each item.
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  also shares a single list column metadata request for field validation
  and identifying multi-value fields. (2026-10-01)

- Fix multi-select (multi-value) fields when creating or updating list
  items from a data frame with list-columns:
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)/[`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  now unwrap list-column values, use list column definitions to send
  single or empty selections for multi-value columns as a Collection,
  and convert `sfc` columns to WKT for updates as well as creates.
  `na_fields = "drop"` now also drops empty values (e.g. `character(0)`)
  so existing values are left in place. (2026-10-01)

- Fix bug where
  [`get_sp_list_item()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
  only returned item ID, not the
  [`Microsoft365R::ms_list_item`](https://rdrr.io/pkg/Microsoft365R/man/ms_list_item.html)
  object (2024-08-10)

- Fix bug where
  [`read_sharepoint()`](https://elipousson.github.io/sharepointr/reference/read_sharepoint.md)
  used
  [`readr::read_lines()`](https://readr.tidyverse.org/reference/read_lines.html)
  for PowerPoint files. (2024-10-10)

- Fix
  [`upload_sp_item()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
  overwrite check validating against the source filename instead of the
  actual destination filename when dest renames the file.

- Fix
  [`sp_dir_info()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md)
  erroring (instead of warning) when `recurse = TRUE` and
  `type = "file"` are both supplied.

- Fix
  [`sp_url_parse_path()`](https://elipousson.github.io/sharepointr/reference/sp_url_parse.md)
  erroring on drive names containing regex metacharacters
  (e.g. parentheses) by matching the drive name as a fixed string
  instead of interpolating it unescaped into a regex.

- Fix
  [`list_sp_tasks()`](https://elipousson.github.io/sharepointr/reference/sp_tasks.md)/[`get_sp_task()`](https://elipousson.github.io/sharepointr/reference/sp_tasks.md)
  erroring when combining Planner tasks whose properties
  (e.g. `dueDateTime`, `appliedCategories`) are missing for some tasks
  but present for others, by no longer forcing a placeholder type for
  missing properties and by keeping dictionary-typed properties
  (`assignments`, `appliedCategories`) as consistent list columns. Also
  fixes a related crash in
  [`list_sp_group_members()`](https://elipousson.github.io/sharepointr/reference/get_sp_group.md)
  for group members entirely missing an expected property.

### Changes

- With `validate = "error"`,
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  and the other list item functions now only error for a single line of
  text value over 255 characters, which SharePoint rejects. Text longer
  than the column `maxLength`, numbers outside the column range, values
  that aren’t a choice, and missing required values are now always a
  warning: live tests showed that SharePoint stores them (the column
  rules are only enforced by SharePoint forms). Text length is now
  counted in UTF-16 code units like SharePoint, so most emoji count as 2
  characters. (2026-12-17)
- `sync_sp_list(delete = TRUE)` now only deletes a column if
  `allow_data_loss = TRUE` too, since deleting a column deletes its
  values and list columns can’t be restored.
  [`compare_sp_list()`](https://elipousson.github.io/sharepointr/reference/compare_sp_list.md)
  marks column deletes with `data_loss = TRUE` and a note. Deleting
  views only needs `delete = TRUE`. (2026-12-17)
- [`get_sp_item()`](https://elipousson.github.io/sharepointr/reference/get_sp_item.md),
  [`get_sp_item_properties()`](https://elipousson.github.io/sharepointr/reference/sp_item_properties.md),
  [`sp_dir_info()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md)
  (and
  [`sp_dir_ls()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md)),
  and
  [`upload_sp_item()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
  (and
  [`write_sharepoint()`](https://elipousson.github.io/sharepointr/reference/write_sharepoint.md))
  now use the Microsoft Graph shares API to get a file or folder from a
  SharePoint URL (a “Copy link” link, document URL, item URL, or
  document library URL). This supports items in any document library,
  links to items that have been moved, and URLs that can’t be parsed
  (e.g. the `webUrl` for a file or a document library URL for a folder
  with an `id` query parameter). If the shares API request fails, the
  site, drive, and path are parsed from the URL as before.
  [`sp_dir_info()`](https://elipousson.github.io/sharepointr/reference/sp_dir_info.md)
  and
  [`upload_sp_item()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
  now error if a URL is for a file instead of a folder, and
  [`upload_sp_item()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
  no longer errors if `dest` is `NULL` and `overwrite = FALSE`.
  [`upload_sp_items()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md)
  now supports a vector of destination URLs (including folders in
  different drives), finds the drive for a URL `dest` if `drive` isn’t
  supplied, and gains `overwrite`, `drive_name`, `drive_id`, and `drive`
  arguments. Like
  [`upload_sp_item()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md),
  it now errors if a file already exists unless `overwrite = TRUE`.
  (2026-10-10)
- [`write_sharepoint()`](https://elipousson.github.io/sharepointr/reference/write_sharepoint.md)
  now errors if `file` is a shapefile (which writes more than one file,
  so only the “.shp” file was uploaded), and `dest` defaults to `NULL`
  (the top level of the drive) to match
  [`upload_sp_item()`](https://elipousson.github.io/sharepointr/reference/upload_sp_item.md).
  (2026-10-10)
- Remove the `sync_fields` argument of
  [`get_sp_list_metadata()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  and
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md).
  [`get_sp_list_metadata()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  always requests the column definitions from the API so syncing the
  local list object did not change the result. (2026-10-20)
- [`get_sp_list_metadata()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  has a new `"visible"` option for `keep` (the new default), which
  returns the columns the Graph API returns by default (without hidden
  columns). `keep = "all"` now includes hidden columns. Use the new
  `select` argument to limit the column properties returned.
  (2026-10-20)
- Soft deprecate the `metadata` argument of
  [`get_sp_list()`](https://elipousson.github.io/sharepointr/reference/sp_list.md).
  Use
  [`get_sp_list_metadata()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  instead, which returns the same columns as `metadata = TRUE`.
  (2026-10-20)
- [`list_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/sp_list_item.md)
  no longer includes the `"@odata.etag"` column, which the Graph API
  returns with the fields of each item, unless `all_metadata = TRUE`.
  (2026-10-10)
- Revise
  [`read_sharepoint()`](https://elipousson.github.io/sharepointr/reference/read_sharepoint.md)
  to support zipped shapefiles. (2024-07-25)
- Improve printing of custom `.f` argument in
  [`read_sharepoint()`](https://elipousson.github.io/sharepointr/reference/read_sharepoint.md).
  (2024-10-10)
- Alert users if input `data` is empty for
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md),
  [`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  and error if input `item_id` is length 0 for
  [`delete_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/delete_sp_list_item.md).
  (2026-01-06)
- Improve handling of `sf` data inputs for
  [`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
  (2026-05-27).
- Add [httr](https://httr.r-lib.org/) and
  [AzureGraph](https://github.com/Azure/AzureGraph) to Imports to
  re-implement an internal version of the `list_items` method for
  [`Microsoft365R::ms_list`](https://rdrr.io/pkg/Microsoft365R/man/ms_list.html)
  objects. (2026-06-05)
- Add [dplyr](https://dplyr.tidyverse.org) and
  [tidyselect](https://tidyselect.r-lib.org) to Suggests in support of
  the
  [`update_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md)
  function. (2026-09-04)
- Remove [dplyr](https://dplyr.tidyverse.org) and
  [tidyselect](https://tidyselect.r-lib.org) from Suggests by using
  [vctrs](https://vctrs.r-lib.org/) to match items in
  [`update_sp_list_lookup_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_lookup_column.md).
  (2026-10-01)
- The `create_*_column()` helpers no longer send default values for
  properties that aren’t supplied, so SharePoint uses its own defaults.
  This changes the defaults for `hidden` (was `FALSE`), `text_type` (was
  `"plain"`), `allow_text` (was `TRUE`; SharePoint defaults to `FALSE`),
  `display_as` for choice (was `"dropDownMenu"`) and date columns (was
  `"default"`), `decimal_places` (was `"automatic"`), `format` for date
  columns (was `"dateOnly"`;
  [`create_column_definition_list()`](https://elipousson.github.io/sharepointr/reference/create_column_definition_list.md)
  still uses `"dateOnly"` for a `"date"` type), `locale` (was
  `"en-us"`), and `allow_multiple_values` for term columns (was `TRUE`).
  (2026-10-09)
- Deprecate arguments to align with Graph property names: `displayname`
  (use `display_name`), `decimals` (use `decimal_places`), and
  `allow_multiple` (use `allow_multiple_values` for lookup and term
  columns or `allow_multiple_selection` for person or group columns).
  (2026-10-09)
- [`create_calculated_column()`](https://elipousson.github.io/sharepointr/reference/create_column_definition.md)
  errors if `format` is supplied when `output_type` isn’t `"dateTime"`
  (previously ignored) and returns the formula as a string. (2026-10-09)
- Document that the Graph API can’t create hyperlink, picture,
  thumbnail, geolocation, or term columns on a list. (2026-10-09)

## sharepointr 0.1.0

- Initial version.
