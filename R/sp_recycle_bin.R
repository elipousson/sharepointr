# SharePoint recycle bin
#
# The Microsoft Graph API only supports the recycle bin for SharePoint Embedded
# containers so these functions use the SharePoint REST API
# (`/_api/web/RecycleBin`) with the token exchange in `sp_rest_token()`. This
# requires a delegated (user) login. Only the first-stage (site) recycle bin is
# supported.

#' List, restore, and permanently delete items in the SharePoint recycle bin
#'
#' @description
#' [list_sp_recycle_bin()] lists deleted files and folders from a document
#' library in the site recycle bin. [restore_sp_recycle_bin_items()] restores
#' deleted items to their original location. [delete_sp_recycle_bin_items()]
#' permanently deletes items from the recycle bin. They can't be recovered
#' afterwards (unless a site collection administrator can still find them in
#' the second-stage recycle bin).
#'
#' The Microsoft Graph API does not support the recycle bin for SharePoint
#' document libraries so these functions use the SharePoint REST API. This
#' requires a delegated (user) login, like the other functions that use the
#' REST API.
#'
#' @section Whose deleted items are listed:
#' [list_sp_recycle_bin()] only reads the first-stage (site) recycle bin. For
#' most users, this only includes items that *they* deleted. Items deleted by
#' other people can only be seen by a site collection administrator, who can
#' also read the second-stage recycle bin (not supported by these functions).
#'
#' Being a site owner (for example, a member of the "Owners" group for a
#' Microsoft 365 group-connected site) does **not** make you a site collection
#' administrator. To check, look for `IsSiteAdmin` in the response from
#' `<site URL>/_api/web/currentUser`. If you aren't a site collection
#' administrator, items deleted by others are not listed (without an error) and
#' requests for the second-stage recycle bin fail with HTTP 403. A SharePoint
#' administrator can add you as a site collection administrator in the
#' SharePoint admin center (Active sites > Membership > Site admins).
#'
#' @inheritParams sp_dir_info
#' @param site_url A SharePoint site URL. Used to get the drive if `drive` is
#'   `NULL`. Without `drive_name` or `drive_id`, the default document library
#'   for the site is used.
#' @param path Path to a folder in the drive. If `NULL` (default), items deleted
#'   from the entire drive are listed.
#' @param filter Optional. A string with an OData filter expression used to
#'   limit the items returned, combined with the drive and `path` using `and`.
#'   The filter uses SharePoint REST API field names, not Microsoft Graph
#'   property names: `LeafName` (item name), `DirName` (server-relative
#'   folder path), `DeletedByName`, `DeletedDate`, `Size`, and `ItemType`
#'   (1 for files and 5 for folders). Dates use the form
#'   `DeletedDate gt datetime'2026-12-01T00:00:00Z'`.
#' @param n Maximum number of items to return. Items are sorted with the most
#'   recently deleted first so `n = 10` returns the 10 most recently deleted
#'   items. SharePoint returns at most 5,000 items per request so larger values
#'   are capped (with a warning if the limit is reached). Defaults to `Inf`.
#' @param recurse If `TRUE` (default), include items deleted from folders within
#'   `path`.
#' @param items A data frame returned by [list_sp_recycle_bin()] (or a subset of
#'   its rows).
#' @param ids A character vector of recycle bin item IDs. Used instead of
#'   `items`.
#' @param confirm If `TRUE`, ask for confirmation before permanently deleting
#'   items. If `TRUE` and the session is not interactive, the function will
#'   error.
#' @returns [list_sp_recycle_bin()] returns a data frame with columns `id`,
#'   `name`, `dir` (the folder the item was deleted from, relative to the
#'   drive), `type` ("file", "folder", or "list item"), `size`, `deleted_by`,
#'   and `deleted_date`, sorted with the most recently deleted items first. The
#'   restore and delete functions invisibly return the IDs of the items.
#' @examples
#' drive_url <- "<link to SharePoint document library>"
#'
#' if (is_sp_url(drive_url)) {
#'   bin <- list_sp_recycle_bin(drive_name = drive_url)
#'
#'   # The 10 most recently deleted files
#'   list_sp_recycle_bin(
#'     drive_name = drive_url,
#'     filter = "ItemType eq 1",
#'     n = 10
#'   )
#'
#'   restore_sp_recycle_bin_items(bin[1, ])
#' }
#' @name sp_recycle_bin
#' @keywords items
NULL

#' @rdname sp_recycle_bin
#' @export
list_sp_recycle_bin <- function(
  path = NULL,
  ...,
  filter = NULL,
  n = Inf,
  recurse = TRUE,
  drive_name = NULL,
  drive_id = NULL,
  drive = NULL,
  site_url = NULL
) {
  call <- current_env()
  check_string(path, allow_null = TRUE, call = call)
  check_string(filter, allow_null = TRUE, call = call)
  check_number_whole(n, min = 1, allow_infinite = TRUE, call = call)
  check_bool(recurse, call = call)

  drive <- drive %||%
    .get_sp_drive(
      drive_name = drive_name,
      drive_id = drive_id,
      ...,
      site_url = site_url,
      call = call
    )

  check_ms_obj(drive, "ms_drive", call = call)

  library_dir <- sp_drive_server_path(drive)
  path <- sub("^/+|/+$", "", path %||% "")
  dir <- sub("/+$", "", paste0(library_dir, "/", path))

  scope <- if (recurse) {
    sprintf(
      "(DirName eq '%1$s' or startswith(DirName,'%1$s/'))",
      sp_odata_string(dir)
    )
  } else {
    sprintf("DirName eq '%s'", sp_odata_string(dir))
  }

  if (!is.null(filter)) {
    scope <- paste0(scope, " and (", filter, ")")
  }

  # SharePoint limits the number of items returned for a request
  limit <- 5000L
  top <- min(n, limit)

  body <- sp_web_rest_request(
    drive,
    web_url = sp_drive_site_url(drive),
    path = "web/RecycleBin",
    query = list(
      `$top` = top,
      `$orderby` = "DeletedDate desc",
      `$filter` = scope
    ),
    call = call
  )

  if (n > limit && length(body[["value"]]) >= limit) {
    cli_warn(
      "Only the {limit} most recently deleted items were returned.",
      call = call
    )
  }

  out <- sp_recycle_bin_as_data_frame(body[["value"]], library_dir)
  attr(out, "sp_drive") <- drive
  out
}

#' @rdname sp_recycle_bin
#' @export
restore_sp_recycle_bin_items <- function(
  items = NULL,
  ...,
  ids = NULL,
  drive_name = NULL,
  drive_id = NULL,
  drive = NULL,
  site_url = NULL
) {
  call <- current_env()
  ids <- sp_recycle_bin_ids(items, ids, call = call)

  drive <- drive %||%
    attr(items, "sp_drive", exact = TRUE) %||%
    .get_sp_drive(
      drive_name = drive_name,
      drive_id = drive_id,
      ...,
      site_url = site_url,
      call = call
    )

  check_ms_obj(drive, "ms_drive", call = call)

  sp_recycle_bin_action(drive, ids, "RestoreByIds", call = call)

  invisible(ids)
}

#' @rdname sp_recycle_bin
#' @export
delete_sp_recycle_bin_items <- function(
  items = NULL,
  confirm = TRUE,
  ...,
  ids = NULL,
  drive_name = NULL,
  drive_id = NULL,
  drive = NULL,
  site_url = NULL
) {
  call <- current_env()
  check_bool(confirm, call = call)
  ids <- sp_recycle_bin_ids(items, ids, call = call)

  if (!is_interactive() && confirm) {
    cli_abort(
      "{.arg confirm} must be {.code FALSE} if the session is not interactive.",
      call = call
    )
  }

  drive <- drive %||%
    attr(items, "sp_drive", exact = TRUE) %||%
    .get_sp_drive(
      drive_name = drive_name,
      drive_id = drive_id,
      ...,
      site_url = site_url,
      call = call
    )

  check_ms_obj(drive, "ms_drive", call = call)

  if (confirm) {
    check_yes(
      cli::format_inline(
        "Do you want to permanently delete {length(ids)} item{?s} from the
        recycle bin? This can't be undone."
      ),
      call = call
    )
  }

  sp_recycle_bin_action(drive, ids, "DeleteByIds", call = call)

  invisible(ids)
}

#' Get recycle bin IDs from `items` or `ids`
#' @noRd
sp_recycle_bin_ids <- function(items, ids, call = caller_env()) {
  if (!is.null(items) && !is.null(ids)) {
    cli_abort("Supply {.arg items} or {.arg ids}, not both.", call = call)
  }

  if (!is.null(items)) {
    if (!is.data.frame(items) || !has_name(items, "id")) {
      cli_abort(
        "{.arg items} must be a data frame with an {.field id} column.",
        call = call
      )
    }
    ids <- items[["id"]]
  }

  check_character(ids, allow_null = TRUE, call = call)

  if (length(ids) == 0) {
    cli_abort(
      "Must supply {.arg items} or {.arg ids} with at least one item.",
      call = call
    )
  }

  unique(ids)
}

#' Run a `RestoreByIds` or `DeleteByIds` action on the web recycle bin
#' @noRd
sp_recycle_bin_action <- function(drive, ids, action, call = caller_env()) {
  site_url <- sp_drive_site_url(drive)

  for (chunk in split(ids, ceiling(seq_along(ids) / 100))) {
    sp_web_rest_request(
      drive,
      web_url = site_url,
      path = paste0("web/RecycleBin/", action),
      method = "POST",
      body = list(ids = as.list(chunk)),
      call = call
    )
  }

  invisible(ids)
}

#' Convert recycle bin items from the REST API to a data frame
#' @noRd
sp_recycle_bin_as_data_frame <- function(value, library_dir) {
  type_labels <- c(`1` = "file", `3` = "list item", `5` = "folder")

  chr <- function(field) {
    vapply(value, \(x) as.character(x[[field]] %||% NA_character_), "")
  }

  type <- unname(type_labels[as.character(vapply(
    value,
    \(x) as.integer(x[["ItemType"]] %||% NA_integer_),
    1L
  ))])

  dir <- chr("DirName")
  # Express the directory relative to the drive
  in_library <- startsWith(dir, library_dir)
  dir[in_library] <- substring(dir[in_library], nchar(library_dir) + 2L)

  data.frame(
    id = chr("Id"),
    name = chr("LeafName"),
    dir = dir,
    type = type %|% "other",
    size = as.numeric(chr("Size")),
    deleted_by = chr("DeletedByName"),
    deleted_date = as.POSIXct(
      chr("DeletedDate"),
      format = "%Y-%m-%dT%H:%M:%SZ",
      tz = "UTC"
    ),
    stringsAsFactors = FALSE
  )
}

#' Get the server-relative path of a document library
#'
#' This matches the `DirName` of recycle bin items, e.g.
#' `sites/site-name/Shared Documents`.
#' @noRd
sp_drive_server_path <- function(drive) {
  sp_server_path(drive[["properties"]][["webUrl"]])
}

#' Convert a SharePoint URL to a decoded path without a leading slash
#' @noRd
sp_server_path <- function(url) {
  path <- httr2::url_parse(url)[["path"]]
  utils::URLdecode(sub("^/+|/+$", "", path))
}

# Cache of site URLs and server-relative library paths keyed by drive ID
sp_drive_infos <- new.env(parent = emptyenv())

#' Get the URL of the SharePoint site (web) that a drive belongs to
#' @noRd
sp_drive_site_url <- function(drive, call = caller_env()) {
  sp_drive_id_site_url(
    drive[["token"]],
    drive[["properties"]][["id"]],
    call = call
  )
}

sp_drive_id_site_url <- function(token, drive_id, call = caller_env()) {
  sp_drive_id_info(token, drive_id, call = call)[["site_url"]]
}

#' Get the site URL and server-relative library path for a drive ID
#' @noRd
sp_drive_id_info <- function(token, drive_id, call = caller_env()) {
  cached <- sp_drive_infos[[drive_id]]

  if (!is.null(cached)) {
    return(cached)
  }

  root <- AzureGraph::call_graph_endpoint(
    token,
    paste0("drives/", drive_id, "/root"),
    options = list(`$select` = "sharepointIds,webUrl")
  )

  site_url <- root[["sharepointIds"]][["siteUrl"]]

  if (is.null(site_url)) {
    cli_abort(
      "Can't find the SharePoint site URL for the drive.",
      call = call
    )
  }

  info <- list(
    site_url = site_url,
    server_path = sp_server_path(root[["webUrl"]])
  )
  sp_drive_infos[[drive_id]] <- info
  info
}

#' Get the server-relative path of a drive item
#'
#' Built from the item parent path and name rather than the item `webUrl`,
#' which is a `Doc.aspx` URL for some file types.
#' @noRd
sp_item_server_path <- function(item, call = caller_env()) {
  props <- item[["properties"]]
  info <- sp_drive_id_info(
    item[["token"]],
    props[["parentReference"]][["driveId"]],
    call = call
  )

  parent <- sub(
    "^.*root:/?",
    "",
    props[["parentReference"]][["path"]] %||% ""
  )

  paste(
    c(info[["server_path"]], utils::URLdecode(parent), props[["name"]])[
      c(TRUE, nzchar(parent), TRUE)
    ],
    collapse = "/"
  )
}

#' Find the recycle bin entry for an item that was just deleted
#'
#' @param server_path Server-relative path of the deleted item, e.g.
#'   `sites/site-name/Shared Documents/folder/file.txt`.
#' @noRd
sp_find_recycle_bin_id <- function(
  ms_obj,
  site_url,
  server_path,
  call = caller_env()
) {
  dir <- dirname(server_path)
  leaf <- basename(server_path)

  filter <- sprintf(
    "DirName eq '%s' and LeafName eq '%s'",
    sp_odata_string(dir),
    sp_odata_string(leaf)
  )

  body <- sp_web_rest_request(
    ms_obj,
    web_url = site_url,
    path = "web/RecycleBin",
    query = list(
      `$select` = "Id",
      `$top` = 1,
      `$orderby` = "DeletedDate desc",
      `$filter` = filter
    ),
    call = call
  )

  if (length(body[["value"]]) == 0) {
    return(NULL)
  }

  body[["value"]][[1]][["Id"]]
}

#' Escape a string used inside an OData string literal
#' @noRd
sp_odata_string <- function(x) {
  gsub("'", "''", x, fixed = TRUE)
}
