#' List and get versions of a SharePoint list item
#'
#' [list_sp_list_item_versions()] lists the versions of a SharePoint list item
#' and when and by whom they were saved, along with the values of the item's
#' columns (fields) at the time of each version. [get_sp_list_item_version()]
#' returns a single version. Unlike files, list item versions don't have
#' separate content to download: the field values are the content.
#'
#' These functions use the `do_operation` method for a `ms_list_item` object
#' directly. The intent is to add comparable methods back to the Microsoft365R
#' package which may include changes to the functionality and output of these
#' functions.
#'
#' Versions are only available if versioning is enabled for the list. Versions
#' are returned from newest to oldest and `n` is sent to the API as `$top` to
#' limit the size of the response for items with many versions. If
#' `modified_between` is used, all versions are requested and `n` is applied
#' afterward. SharePoint may combine edits made close together into a single
#' version.
#'
#' @section Field values:
#' Fields are returned with the internal column names that the Graph API uses
#' (e.g. `"Title"` or `"field_3"`) unless `display_names = TRUE`. Fields that
#' were empty in a version are missing from the API response and are `NA`.
#' Columns with multiple values are returned as list columns. Person and lookup
#' columns are returned as a `LookupId` column with the ID of the person or
#' lookup item (e.g. `"OwnerLookupId"`).
#'
#' By default, the system fields that duplicate the version information or
#' that are rarely useful (e.g. `Modified`, `Created`, `Attachments`) are
#' dropped. Use `system_fields = TRUE` to keep them. Field columns with the
#' same name as a version column are prefixed with `"field_"`.
#'
#' @section Version IDs:
#' Version IDs (e.g. `"3.0"`) are only unique within a single item. Use
#' `item_cols = "id"` (the default) to keep the item, list, and site IDs
#' alongside the version ID if you combine the results for more than one item.
#' The Graph API has no alias for the current version. The newest version is
#' the first row of [list_sp_list_item_versions()].
#'
#' See the Microsoft Graph documentation for
#' [listing versions](https://learn.microsoft.com/en-us/graph/api/listitem-list-versions)
#' and the
#' [listItemVersion resource](https://learn.microsoft.com/en-us/graph/api/resources/listitemversion).
#'
#' @param id A SharePoint list item ID. Required unless `sp_list_item` is
#'   supplied.
#' @param ... Additional parameters passed to [get_sp_list_item()] to find the
#'   list (e.g. `list_name` and `site_url`) if `sp_list_item` is not supplied.
#' @param sp_list_item A `ms_list_item` object. If supplied, `id` and
#'   parameters passed to `...` are ignored.
#' @inheritParams list_sp_item_versions
#' @param fields Fields to return with each version. If `TRUE` (default),
#'   return all fields (excluding system fields unless `system_fields = TRUE`).
#'   If `FALSE`, only return version information. If a character vector,
#'   return only the fields with these internal names.
#' @param system_fields If `TRUE`, keep system fields (e.g. `Modified`,
#'   `Created`, `_UIVersionString`, and `Attachments`). Defaults to `FALSE`.
#' @param display_names If `TRUE`, use the column display names (from the list
#'   column definitions) as the names of the field columns instead of the
#'   internal names. This requires an additional API request. Defaults to
#'   `FALSE`.
#' @param item_cols Item columns to add to the returned data frame: `"id"`
#'   (default) adds `item_id`, `list_id`, and `site_id`, `"summary"` also adds
#'   `item_web_url`, and `"none"` adds no item columns.
#' @param version_cols Version columns to return: `"properties"` (default)
#'   returns `version_id`, `version`, `last_modified`, `last_modified_by`,
#'   `last_modified_by_email`, and `last_modified_by_id` and `"all"` also
#'   returns everything else the API provides.
#' @keywords items
#' @returns For [list_sp_list_item_versions()], a data frame with one row for
#'   each version (newest first) if `as_data_frame = TRUE` or a list with the
#'   versions in `value` otherwise. For [get_sp_list_item_version()], a one row
#'   data frame or a list.
#' @examples
#' \dontrun{
#' # List the five most recent versions of an item
#' list_sp_list_item_versions(
#'   id = 1,
#'   list_name = "Projects",
#'   site_url = "<SharePoint site URL>",
#'   n = 5
#' )
#'
#' # Only return the Title and Status fields, with display names
#' list_sp_list_item_versions(
#'   sp_list_item = sp_list_item,
#'   fields = c("Title", "Status"),
#'   display_names = TRUE
#' )
#' }
#' @export
list_sp_list_item_versions <- function(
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
) {
  call <- current_env()
  item_cols <- arg_match(item_cols, error_call = call)
  version_cols <- arg_match(version_cols, error_call = call)
  check_number_whole(n, min = 1, allow_null = TRUE, call = call)
  check_fields_arg(fields, call = call)
  check_bool(system_fields, call = call)
  check_bool(display_names, call = call)
  check_bool(as_data_frame, call = call)
  modified_between <- as_modified_between(modified_between, call = call)

  sp_list_item <- resolve_sp_list_item(
    ...,
    id = id,
    sp_list_item = sp_list_item,
    call = call
  )

  # `n` is only passed to the API (to reduce the size of the response) when
  # versions aren't also filtered by date
  top <- if (is.null(modified_between)) n

  response <- sp_versions_request(
    sp_list_item,
    top = top,
    options = sp_list_item_versions_options(fields)
  )
  versions <- response[["value"]]

  if (!is.null(modified_between)) {
    versions <- vctrs::vec_slice(
      versions,
      is_within_bounds(version_modified_times(versions), modified_between)
    )
  }

  if (!is.null(n)) {
    versions <- utils::head(versions, n)
  }

  if (!as_data_frame) {
    response[["value"]] <- versions
    return(response)
  }

  sp_list_item_versions_as_data_frame(
    versions,
    sp_list_item = sp_list_item,
    fields = fields,
    system_fields = system_fields,
    display_names = display_names,
    item_cols = item_cols,
    version_cols = version_cols
  )
}

#' @rdname list_sp_list_item_versions
#' @param version_id Version ID, e.g. `"3.0"`, as returned by
#'   [list_sp_list_item_versions()].
#' @export
get_sp_list_item_version <- function(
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
) {
  call <- current_env()
  check_string(version_id, call = call)
  item_cols <- arg_match(item_cols, error_call = call)
  version_cols <- arg_match(version_cols, error_call = call)
  check_fields_arg(fields, call = call)
  check_bool(system_fields, call = call)
  check_bool(display_names, call = call)
  check_bool(as_data_frame, call = call)

  sp_list_item <- resolve_sp_list_item(
    ...,
    id = id,
    sp_list_item = sp_list_item,
    call = call
  )

  version <- sp_list_item$do_operation(paste0("versions/", version_id))

  if (!as_data_frame) {
    return(version)
  }

  sp_list_item_versions_as_data_frame(
    list(version),
    sp_list_item = sp_list_item,
    fields = fields,
    system_fields = system_fields,
    display_names = display_names,
    item_cols = item_cols,
    version_cols = version_cols
  )
}

#' Get a `ms_list_item` from `sp_list_item` or `id` and `...`
#'
#' `id` and `sp_list_item` follow `...` so an `sp_list` argument in `...` can't
#' partially match `sp_list_item`.
#' @noRd
resolve_sp_list_item <- function(
  ...,
  id = NULL,
  sp_list_item = NULL,
  call = caller_env()
) {
  if (is.null(sp_list_item)) {
    if (is.null(id)) {
      cli_abort(
        "Must supply {.arg id} or {.arg sp_list_item}.",
        call = call
      )
    }

    sp_list_item <- get_sp_list_item(id, ...)
  }

  check_ms_obj(sp_list_item, "ms_list_item", call = call)
  sp_list_item
}

#' Check the `fields` argument: `TRUE`, `FALSE`, or column names
#' @noRd
check_fields_arg <- function(
  fields,
  arg = caller_arg(fields),
  call = caller_env()
) {
  if (is_bool(fields)) {
    return(invisible(NULL))
  }

  check_character(fields, arg = arg, call = call)

  if (length(fields) == 0 || anyNA(fields) || !all(nzchar(fields))) {
    cli_abort(
      "{.arg {arg}} must be `TRUE`, `FALSE`, or a character vector of field
      names without missing or empty values.",
      call = call
    )
  }

  invisible(NULL)
}

#' Get query parameters to limit the fields returned with versions
#' @noRd
sp_list_item_versions_options <- function(fields = TRUE) {
  if (!is.character(fields)) {
    return(list())
  }

  list(
    `$expand` = paste0("fields($select=", paste(fields, collapse = ","), ")")
  )
}

# Version columns that are always returned
sp_list_item_versions_ptype <- vctrs::data_frame(
  version_id = character(),
  version = double(),
  last_modified = character(),
  last_modified_by = character(),
  last_modified_by_email = character(),
  last_modified_by_id = character()
)

# System fields returned with each version (in addition to `_Compliance*` and
# `App*LookupId` fields) that duplicate version information or are rarely useful
sp_list_item_system_fields <- c(
  "@odata.etag",
  "id",
  "Modified",
  "Created",
  "AuthorLookupId",
  "EditorLookupId",
  "_UIVersionString",
  "Attachments",
  "Edit",
  "ItemChildCount",
  "FolderChildCount"
)

#' Is a field name a system field?
#' @noRd
is_sp_list_item_system_field <- function(x) {
  x %in%
    sp_list_item_system_fields |
    stringr::str_detect(x, "^_Compliance|^App(Author|Editor)LookupId$")
}

#' Convert a list of listItemVersion records to a data frame
#' @noRd
sp_list_item_versions_as_data_frame <- function(
  versions,
  sp_list_item,
  fields = TRUE,
  system_fields = FALSE,
  display_names = FALSE,
  item_cols = "id",
  version_cols = "properties"
) {
  data <- versions |>
    purrr::map(\(x) {
      x[c("fields", "fields@odata.context", "@odata.context")] <- NULL
      vctrs::new_data_frame(flatten_named_list(x), n = 1L)
    }) |>
    purrr::list_rbind()

  names(data) <- sp_version_col_names(names(data))

  # Add any missing columns and put the columns that are always returned first
  data <- vctrs::vec_rbind(sp_list_item_versions_ptype, data) |>
    purrr::modify_at("last_modified", parse_graph_datetime)

  data[["version"]] <- suppressWarnings(as.numeric(data[["version_id"]]))

  if (version_cols == "properties") {
    data <- data[names(sp_list_item_versions_ptype)]
  }

  if (!isFALSE(fields)) {
    field_data <- sp_list_item_version_fields(
      versions,
      sp_list_item = sp_list_item,
      fields = fields,
      system_fields = system_fields,
      display_names = display_names
    )

    # Prefix field columns that have the same name as a version column
    is_dup <- names(field_data) %in% names(data)
    names(field_data)[is_dup] <- paste0("field_", names(field_data)[is_dup])

    data <- vctrs::vec_cbind(data, field_data)
  }

  item_data <- sp_list_item_info_columns(sp_list_item, item_cols)

  vctrs::vec_cbind(
    vctrs::data_frame(!!!item_data, .size = nrow(data)),
    data
  )
}

#' Get the fields of each version as a data frame with one row per version
#' @noRd
sp_list_item_version_fields <- function(
  versions,
  sp_list_item,
  fields = TRUE,
  system_fields = FALSE,
  display_names = FALSE
) {
  field_data <- versions |>
    purrr::map(\(x) {
      values <- x[["fields"]]
      values[["@odata.etag"]] <- NULL

      if (!system_fields) {
        values <- values[!is_sp_list_item_system_field(names(values))]
      }

      if (is.character(fields)) {
        values <- values[names(values) %in% fields]
      }

      flat_list_as_row(flatten_named_list(values))
    }) |>
    purrr::list_rbind()

  # `list_rbind()` returns a data frame with no rows if there are no versions
  if (length(versions) == 0) {
    return(vctrs::data_frame(.size = 0L))
  }

  if (display_names && ncol(field_data) > 0) {
    display_name_map <- pull_sp_list_display_names(
      sp_list = sp_list_item_list(sp_list_item)
    )
    names(field_data) <- sp_field_display_names(
      names(field_data),
      display_name_map
    )
  }

  field_data
}

#' Replace internal field names with display names
#'
#' Names that end in `LookupId` use the display name of the person or lookup
#' column with " LookupId" added. Names without a match are unchanged.
#' @param x Internal field names.
#' @param display_name_map Named vector of display names (named with the
#'   internal names).
#' @noRd
sp_field_display_names <- function(x, display_name_map) {
  display <- unname(display_name_map[x])

  base <- stringr::str_remove(x, "LookupId$")
  is_lookup <- is.na(display) & base != x
  lookup_display <- unname(display_name_map[base[is_lookup]])
  display[is_lookup] <- ifelse(
    is.na(lookup_display),
    NA_character_,
    paste(lookup_display, "LookupId")
  )

  display[is.na(display)] <- x[is.na(display)]
  display
}

#' Get item columns to add to a data frame of list item versions
#' @returns A named list of scalar values (possibly empty).
#' @noRd
sp_list_item_info_columns <- function(sp_list_item, item_cols = "id") {
  if (item_cols == "none") {
    return(list())
  }

  purrr::compact(list(
    item_id = as.character(sp_list_item[["properties"]][["id"]] %||% NA),
    list_id = sp_list_item[["list_id"]] %||% NA_character_,
    site_id = sp_list_item[["site_id"]] %||% NA_character_,
    item_web_url = if (item_cols == "summary") {
      sp_list_item[["properties"]][["webUrl"]] %||% NA_character_
    }
  ))
}
