#' Request the versions for a drive item or list item, following next links
#'
#' @param sp_item A `ms_drive_item` or `ms_list_item` object.
#' @param top Passed to `$top`.
#' @param options Additional query parameters, e.g. `$expand`.
#' @returns The first response with `value` replaced by all versions.
#' @noRd
sp_versions_request <- function(sp_item, top = NULL, options = list()) {
  if (!is.null(top)) {
    options[["$top"]] <- top
  }

  response <- sp_item$do_operation("versions", options = options)
  versions <- response[["value"]]
  next_link <- response[["@odata.nextLink"]]

  # With `$top`, the API can still return a next link for the other versions
  while (is_string(next_link) && (is.null(top) || length(versions) < top)) {
    page <- AzureGraph::call_graph_url(sp_item[["token"]], next_link)
    versions <- c(versions, page[["value"]])
    next_link <- page[["@odata.nextLink"]]
  }

  response[["value"]] <- sort_versions_newest_first(versions)
  response[["@odata.nextLink"]] <- NULL
  response
}

#' Get the last modified time of driveItemVersion or listItemVersion records
#' @returns A POSIXct vector (`NA` if a record has no time).
#' @noRd
version_modified_times <- function(versions) {
  versions |>
    purrr::map_chr("lastModifiedDateTime", .default = NA_character_) |>
    parse_graph_datetime()
}

#' Is a time within the (inclusive) bounds from `as_modified_between()`?
#' @noRd
is_within_bounds <- function(x, bounds) {
  !is.na(x) &
    (is.na(bounds[[1]]) | x >= bounds[[1]]) &
    (is.na(bounds[[2]]) | x <= bounds[[2]])
}

#' Sort version records by last modified time, newest first
#'
#' Ties (and missing times) keep the order returned by the API.
#' @noRd
sort_versions_newest_first <- function(versions) {
  order <- versions |>
    version_modified_times() |>
    vctrs::vec_order(direction = "desc", na_value = "smallest")

  vctrs::vec_slice(versions, order)
}

#' Parse a Graph date-time string (ISO 8601 in UTC) to POSIXct
#' @noRd
parse_graph_datetime <- function(x) {
  as.POSIXct(x, format = "%Y-%m-%dT%H:%M:%OSZ", tz = "UTC")
}

# Seconds in a day less a millisecond: the end of a day for an inclusive bound
sp_end_of_day <- 86400 - 0.001

#' Convert `modified_between` to a length 2 POSIXct vector (or NULL)
#' @noRd
as_modified_between <- function(
  x,
  arg = caller_arg(x),
  call = caller_env()
) {
  force(arg)

  if (is.null(x)) {
    return(NULL)
  }

  if (inherits(x, "Interval") && is_installed("lubridate")) {
    x <- c(lubridate::int_start(x), lubridate::int_end(x))
  }

  if (length(x) != 2) {
    cli_abort(
      "{.arg {arg}} must be a length 2 vector of dates or date-times, not
      length {length(x)}.",
      call = call
    )
  }

  if (!is.list(x)) {
    x <- vctrs::vec_chop(x)
  }

  bounds <- c(
    as_datetime_bound(x[[1]], arg = arg, call = call),
    as_datetime_bound(x[[2]], end = TRUE, arg = arg, call = call)
  )

  if (!anyNA(bounds) && bounds[[1]] > bounds[[2]]) {
    cli_abort(
      "The start of {.arg {arg}} must not be after the end.",
      call = call
    )
  }

  bounds
}

#' Convert one value from `modified_between` to a POSIXct bound
#'
#' A `Date` (or a date string) used as an end includes the whole day.
#' @noRd
as_datetime_bound <- function(value, end = FALSE, arg, call = caller_env()) {
  if (is.na(value)) {
    return(as.POSIXct(NA_real_, tz = "UTC"))
  }

  if (inherits(value, "Date")) {
    return(as.POSIXct(value, tz = "UTC") + if (end) sp_end_of_day else 0)
  }

  if (inherits(value, "POSIXt")) {
    return(as.POSIXct(value))
  }

  if (!is.character(value)) {
    cli_abort(
      "{.arg {arg}} must contain dates or date-times, not {.cls {class(value)}}.",
      call = call
    )
  }

  parsed <- as.POSIXct(
    value,
    tz = "UTC",
    tryFormats = c(
      "%Y-%m-%dT%H:%M:%OSZ",
      "%Y-%m-%d %H:%M:%OS",
      "%Y-%m-%d %H:%M",
      "%Y-%m-%d"
    ),
    optional = TRUE
  )

  if (is.na(parsed)) {
    cli_abort(
      "{.arg {arg}} can't be parsed as a date or date-time: {.val {value}}.",
      call = call
    )
  }

  if (end && stringr::str_detect(value, "^\\d{4}-\\d{2}-\\d{2}$")) {
    parsed <- parsed + sp_end_of_day
  }

  parsed
}

#' Flatten data frame columns of nested lists or data frames
#'
#' The design is based on [tidyr::unnest_wider()]: each element of a list
#' column becomes a column, in the position of the original column, and
#' `names_sep` and `names_repair` work the same way. Unlike `unnest_wider()`,
#' nested lists are flattened to any depth (e.g. `lastModifiedBy$user$email`),
#' unnamed lists (e.g. JSON arrays) are kept as list elements, columns in
#' `cols` that are not in `data` are skipped, and there is no support for
#' tidyselect, `ptype`, `transform`, `simplify`, or `strict`. Elements that are
#' `NULL` or missing a value become `NA`.
#'
#' @param data A data frame.
#' @param cols Names of list columns (of named lists) or data frame columns to
#'   flatten. Names that are not columns in `data` are skipped.
#' @param names_sep String used to join the column name and nested names, e.g.
#'   `"lastModifiedBy_user_email"`. If `NULL`, new columns are not prefixed with
#'   the column name (nested names are still joined with `"_"`).
#' @param names_repair Passed to `.name_repair` in [vctrs::vec_cbind()]. The
#'   default, `"check_unique"`, errors if a new column has the same name as an
#'   existing column.
#' @returns `data` with each column in `cols` replaced, in the same position,
#'   by one or more flattened columns.
#' @noRd
flatten_df_col <- function(
  data,
  cols,
  names_sep = "_",
  names_repair = "check_unique",
  call = caller_env()
) {
  check_data_frame(data, call = call)
  check_character(cols, call = call)
  check_string(names_sep, allow_null = TRUE, call = call)

  purrr::reduce(
    intersect(cols, names(data)),
    \(data, col) {
      flatten_one_df_col(data, col, names_sep, names_repair, call = call)
    },
    .init = data
  )
}

#' Flatten one column of `data` in place
#' @noRd
flatten_one_df_col <- function(
  data,
  col,
  names_sep,
  names_repair,
  call = caller_env()
) {
  values <- data[[col]]

  if (is.data.frame(values)) {
    values <- purrr::map(vctrs::vec_chop(values), as.list)
  }

  flat <- values |>
    purrr::map(\(x) {
      vctrs::new_data_frame(
        flatten_named_list(x, names_sep = names_sep %||% "_"),
        n = 1L
      )
    }) |>
    purrr::list_rbind()

  if (!is.null(names_sep)) {
    names(flat) <- paste(col, names(flat), sep = names_sep)
  }

  pos <- match(col, names(data))
  before <- names(data)[seq_len(pos - 1L)]
  after <- names(data)[seq_along(data) > pos]

  vctrs::vec_cbind(
    data[before],
    flat,
    data[after],
    .name_repair = names_repair,
    .error_call = call
  )
}

#' Flatten a nested named list to a single level list
#'
#' Unnamed lists (e.g. JSON arrays) are left as list elements. `NULL` and empty
#' values are dropped so they become missing values when rows are combined.
#' @noRd
flatten_named_list <- function(x, names_sep = "_") {
  if (is.null(x)) {
    return(list())
  }

  if (!is.list(x) || !is_named(x)) {
    return(x)
  }

  x |>
    purrr::compact() |>
    purrr::map(\(value) {
      if (is.list(value) && is_named(value)) {
        flatten_named_list(value, names_sep = names_sep)
      } else {
        # Wrap values so unnamed lists (e.g. arrays) stay one element
        list(value)
      }
    }) |>
    purrr::list_flatten(name_spec = paste0("{outer}", names_sep, "{inner}"))
}

# Renames applied to (snake case) version column names
sp_item_versions_renames <- list(
  id = "version_id",
  last_modified_date_time = "last_modified",
  last_modified_by_user_display_name = "last_modified_by",
  last_modified_by_user_email = "last_modified_by_email",
  last_modified_by_user_id = "last_modified_by_id"
)

#' Convert Graph version property names to snake case column names
#' @noRd
sp_version_col_names <- function(x) {
  x |>
    stringr::str_remove("^@microsoft\\.graph\\.") |>
    stringr::str_to_snake() |>
    purrr::map_chr(\(nm) sp_item_versions_renames[[nm]] %||% nm)
}

#' Convert a (flattened) named list to a one row data frame
#'
#' List values (e.g. the values of a multi-value column) are wrapped so they
#' are one list column cell instead of several rows.
#' @noRd
flat_list_as_row <- function(x) {
  x <- purrr::map(x, \(value) if (is.list(value)) list(value) else value)
  vctrs::new_data_frame(x, n = 1L)
}
