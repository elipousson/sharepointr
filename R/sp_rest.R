# SharePoint REST API helpers
#
# The Graph API can't change some list column settings that SharePoint stores
# as separate field types (single and multiple lines of text, single and
# multiple choice) and can't set column validation. These helpers use the
# SharePoint REST API for those changes.

#' SharePoint REST field type kinds
#' <https://learn.microsoft.com/en-us/dotnet/api/microsoft.sharepoint.client.fieldtype>
#' @noRd
sp_field_type_kind <- c(
  Text = 2L,
  Note = 3L,
  Choice = 6L,
  MultiChoice = 15L
)

# Cache of SharePoint-scoped access tokens keyed by host and login (see
# `sp_rest_token()`)
sp_rest_tokens <- new.env(parent = emptyenv())

#' Get a SharePoint-scoped access token for a `ms_list`
#'
#' Exchanges the refresh token from the Microsoft Graph login used by
#' `sp_list` for an access token scoped to the SharePoint host. This requires a
#' delegated (user) login. Service principal logins can't use this approach
#' and SharePoint app-only REST access requires certificate authentication.
#'
#' Access tokens are cached by host and by a hash of the refresh token, so a
#' token is only reused for the same login. A login without a refresh token
#' (e.g. app credentials) is an error even if another login has a cached
#' token for the host. A refresh token can change when the Graph token is
#' refreshed, which only means one more token request.
#' @noRd
sp_rest_token <- function(sp_list, host, call = caller_env()) {
  token <- sp_list[["token"]]
  refresh_token <- token[["credentials"]][["refresh_token"]]

  if (
    is.null(refresh_token) || !identical(as.integer(token[["version"]]), 2L)
  ) {
    cli_abort(
      c(
        "Can't get a SharePoint REST API token from the current Microsoft
        Graph login.",
        "i" = "This change requires a delegated (user) login with a refresh
        token, e.g. the default {.pkg Microsoft365R} login."
      ),
      call = call
    )
  }

  key <- paste0(host, "|", hash(refresh_token))
  cached <- sp_rest_tokens[[key]]

  if (!is.null(cached) && cached[["expires_at"]] > Sys.time() + 60) {
    return(cached[["access_token"]])
  }

  aad_host <- token[["aad_host"]] %||% "https://login.microsoftonline.com/"

  req <- httr2::request(aad_host) |>
    httr2::req_url_path_append(token[["tenant"]], "oauth2", "v2.0", "token") |>
    httr2::req_body_form(
      grant_type = "refresh_token",
      client_id = token[["client"]][["client_id"]],
      client_secret = token[["client"]][["client_secret"]],
      refresh_token = refresh_token,
      scope = paste0(host, "/.default offline_access")
    ) |>
    httr2::req_error(is_error = \(resp) FALSE)

  resp <- httr2::req_perform(req)
  body <- httr2::resp_body_json(resp)

  if (httr2::resp_status(resp) != 200) {
    cli_abort(
      c(
        "Can't get a SharePoint REST API token for {.url {host}}.",
        "x" = "{body[['error_description']] %||% body[['error']]}"
      ),
      call = call
    )
  }

  sp_rest_tokens[[key]] <- list(
    access_token = body[["access_token"]],
    expires_at = Sys.time() + as.numeric(body[["expires_in"]] %||% 3600)
  )

  body[["access_token"]]
}

#' Get the site web URL for a `ms_list`
#' @noRd
# Cache of site web URLs keyed by site ID (a site ID doesn't change, so this
# avoids a Graph request for every SharePoint REST API request)
sp_site_web_urls <- new.env(parent = emptyenv())

sp_list_web_url <- function(sp_list, call = caller_env()) {
  site_id <- sp_list_site_id(sp_list)
  cached <- sp_site_web_urls[[site_id]]

  if (!is.null(cached)) {
    return(cached)
  }

  site <- AzureGraph::call_graph_endpoint(
    sp_list[["token"]],
    paste0("sites/", site_id),
    options = list(`$select` = "webUrl")
  )

  sp_site_web_urls[[site_id]] <- site[["webUrl"]]
  site[["webUrl"]]
}

#' Perform a SharePoint REST API request for a site web
#'
#' @param ms_obj Any Microsoft365R object with a delegated `token`.
#' @param web_url URL of the SharePoint web (site) the request is sent to.
#' @param path Path relative to `{web_url}/_api/`. Use `query` for query
#'   parameters: a query string in `path` is sent as is (not encoded).
#' @param query Optional named list of query parameters, e.g.
#'   `list("$filter" = "Title eq 'A'", "$top" = 10)`. Names are sent as is (so
#'   `$` isn't encoded) and values are percent-encoded. `NULL` values are
#'   dropped.
#' @param body Optional named list sent as JSON.
#' @param merge If `TRUE`, send a MERGE request (an update).
#' @returns The parsed response body (or `NULL` for an empty response).
#' @noRd
sp_web_rest_request <- function(
  ms_obj,
  web_url,
  path = NULL,
  query = NULL,
  method = "GET",
  body = NULL,
  merge = FALSE,
  call = caller_env()
) {
  url_parts <- httr2::url_parse(web_url)
  host <- paste0(url_parts[["scheme"]], "://", url_parts[["hostname"]])
  token <- sp_rest_token(ms_obj, host = host, call = call)

  url <- paste0(
    sub("/$", "", web_url),
    "/_api",
    if (!is.null(path)) {
      paste0("/", path)
    }
  )

  query_string <- sp_rest_query_string(query, call = call)

  if (!is.null(query_string)) {
    sep <- if (grepl("?", url, fixed = TRUE)) "&" else "?"
    url <- paste0(url, sep, query_string)
  }

  req <- httr2::request(url) |>
    httr2::req_auth_bearer_token(token) |>
    httr2::req_headers(Accept = "application/json;odata=nometadata") |>
    httr2::req_method(method) |>
    httr2::req_error(is_error = \(resp) FALSE)

  if (merge) {
    req <- httr2::req_headers(
      req,
      `X-HTTP-Method` = "MERGE",
      `IF-MATCH` = "*"
    )
  }

  # Action endpoints (e.g. `views(guid'...')/viewfields/addviewfield('X')`)
  # return HTTP 411 (Length Required) for a POST without a body
  if (is.null(body) && method == "POST") {
    body <- set_names(list(), character(0))
  }

  if (!is.null(body)) {
    req <- req |>
      httr2::req_body_json(body, auto_unbox = TRUE) |>
      httr2::req_headers(
        `Content-Type` = "application/json;odata=nometadata"
      )
  }

  resp <- httr2::req_perform(req)
  resp_body <- tryCatch(
    httr2::resp_body_json(resp),
    error = \(cnd) NULL
  )

  if (httr2::resp_status(resp) >= 400) {
    message <- resp_body[["odata.error"]][["message"]][["value"]] %||%
      httr2::resp_status_desc(resp)

    cli_abort(
      c(
        "SharePoint REST API request failed (HTTP {httr2::resp_status(resp)}).",
        "x" = "{message}"
      ),
      call = call
    )
  }

  resp_body
}

#' Perform a SharePoint REST API request for a list
#'
#' @param path Path relative to `{site}/_api/web/lists(guid'{id}')/`.
#' @inheritParams sp_web_rest_request
#' @noRd
sp_list_rest_request <- function(
  sp_list,
  path = NULL,
  query = NULL,
  method = "GET",
  body = NULL,
  merge = FALSE,
  call = caller_env()
) {
  check_ms_obj(sp_list, "ms_list", call = call)

  sp_web_rest_request(
    sp_list,
    web_url = sp_list_web_url(sp_list, call = call),
    path = paste0(
      "web/lists(guid'",
      sp_list[["properties"]][["id"]],
      "')",
      if (!is.null(path)) paste0("/", path)
    ),
    query = query,
    method = method,
    body = body,
    merge = merge,
    call = call
  )
}

#' Update a list field with the SharePoint REST API
#'
#' @param column_name Internal column name.
#' @param fields Named list of SP.Field properties, e.g.
#'   `list(FieldTypeKind = 3L)`.
#' @noRd
update_sp_list_field_rest <- function(
  sp_list,
  column_name,
  fields,
  call = caller_env()
) {
  sp_list_rest_request(
    sp_list,
    path = paste0(
      "fields/getbyinternalnameortitle('",
      sp_rest_string(column_name),
      "')"
    ),
    method = "POST",
    body = fields,
    merge = TRUE,
    call = call
  )

  invisible(sp_list)
}

#' Format a string for use in a SharePoint REST API URL path
#'
#' Single quotes in OData string literals are escaped by doubling and the
#' string is URL encoded (e.g. a space as `%20`). A `%` is always encoded, so
#' a name such as `"Q1%20Report"` is kept as typed.
#' @noRd
sp_rest_string <- function(x) {
  utils::URLencode(
    gsub("'", "''", x, fixed = TRUE),
    reserved = TRUE,
    repeated = TRUE
  )
}

#' Build an encoded query string for a SharePoint REST API request
#'
#' Values are encoded with [httr2::url_query_build()]. That also encodes the
#' `$` in OData system query option names (e.g. `%24filter`), so the `$` is
#' restored to match the SharePoint documentation. Logical values are written
#' as `true` or `false` (OData literals).
#'
#' @param query A named list of length 1 values. `NULL` values are dropped.
#' @returns A query string without the leading `?`, or `NULL` if `query` has
#'   no values.
#' @noRd
sp_rest_query_string <- function(query, call = caller_env()) {
  query <- purrr::compact(query)

  if (length(query) == 0) {
    return(NULL)
  }

  if (!is_named2(query)) {
    cli_abort("{.arg query} must be a named list.", call = call)
  }

  is_invalid <- purrr::map_lgl(query, \(x) length(x) != 1 || is.na(x))

  if (any(is_invalid)) {
    cli_abort(
      "Query parameter{?s} {.field {names(query)[is_invalid]}} must be a
      single, non-missing value.",
      call = call
    )
  }

  query <- purrr::map_if(query, is.logical, \(x) tolower(as.character(x)))

  # A literal "&" in a value is encoded, so "&%24" only starts a name
  gsub("(^|&)%24", "\\1$", httr2::url_query_build(query))
}

#' Convert a columnValidation to SharePoint REST field properties
#' @noRd
sp_validation_as_rest_fields <- function(validation) {
  language <- validation[["defaultLanguage"]]
  descriptions <- validation[["descriptions"]]
  message <- NULL

  if (length(descriptions) > 0) {
    tags <- purrr::map_chr(descriptions, "languageTag")
    match <- which(tolower(tags) == tolower(language %||% ""))
    message <- descriptions[[match[1] %|% 1L]][["displayName"]]
  }

  purrr::compact(
    list(
      ValidationFormula = validation[["formula"]],
      ValidationMessage = message
    )
  )
}

#' Set column validation with the SharePoint REST API
#' @noRd
update_sp_list_column_validation <- function(
  sp_list,
  column_name,
  validation,
  call = caller_env()
) {
  update_sp_list_field_rest(
    sp_list,
    column_name = column_name,
    fields = sp_validation_as_rest_fields(validation),
    call = call
  )
}

# Sites where a failed SharePoint REST API request for column types has
# already been reported in this session
sp_rest_column_type_warned <- new.env(parent = emptyenv())

#' Fill in column types the Graph API doesn't return
#'
#' The Graph API returns hyperlink, picture, thumbnail, and term columns
#' without a column type key, unless the request has the undocumented
#' `Prefer: apiversion=2.1` header. This fills in the missing column type keys
#' (e.g. `hyperlinkOrPicture`) in two steps:
#'
#' 1. One Graph request for the list columns with the header. This works with
#'    delegated and app logins (tested in December 2026). If it fails, it's
#'    skipped without a warning.
#' 2. If any column still has no type and `rest_types = TRUE`, one SharePoint
#'    REST API request for the list fields. This requires a delegated login
#'    and warns (once for each site) if it fails. Columns typed this way get
#'    `sp_type_source = "rest"`, since the REST API doesn't return every
#'    property (see `sp_rest_unreadable_props`). Columns with a SharePoint
#'    type that has no Graph column type (e.g. the calendar columns of an
#'    Events list) get `sp_field_type` with the SharePoint type (e.g.
#'    `"AllDayEvent"`).
#'
#' `sp_type_source` and `sp_field_type` aren't column definition properties,
#' so they're dropped by `clean_live_column()`. The requests are only made if
#' a column in `names` (or any column, if `names` is `NULL`) has no type.
#'
#' @param meta Column metadata from `.get_sp_list_metadata(as_data_frame =
#'   FALSE)`.
#' @param rest_types If `FALSE`, skip the SharePoint REST API request.
#' @param names Optional names of the columns that need a type.
#' @noRd
fill_sp_list_column_types <- function(
  meta,
  sp_list,
  rest_types = TRUE,
  names = NULL,
  call = caller_env()
) {
  needs_type <- function(meta) {
    col_names <- purrr::map_chr(meta, \(col) col[["name"]] %||% NA_character_)
    untyped <- purrr::map_lgl(meta, \(col) is.null(column_type_key(col)))
    untyped & (is.null(names) | col_names %in% names)
  }

  if (!any(needs_type(meta)) || !inherits(sp_list, "ms_list")) {
    return(meta)
  }

  graph_cols <- sp_list_prefer_columns(sp_list)
  meta <- purrr::map(
    meta,
    \(col) {
      if (!is.null(column_type_key(col))) {
        return(col)
      }

      graph_col <- graph_cols[[col[["name"]]]]
      type <- column_type_key(graph_col)

      if (is.null(type)) {
        return(col)
      }

      col[[type]] <- graph_col[[type]]
      col
    }
  )

  needed <- needs_type(meta)

  if (!rest_types || !any(needed)) {
    return(meta)
  }

  col_names <- purrr::map_chr(meta, \(col) col[["name"]] %||% NA_character_)
  fields <- try_sp_list_rest_fields(sp_list, col_names[needed], call = call)

  if (is.null(fields)) {
    return(meta)
  }

  purrr::map(
    meta,
    \(col) {
      field <- fields[[col[["name"]]]]

      if (!is.null(column_type_key(col)) || is.null(field)) {
        return(col)
      }

      facet <- sp_rest_field_type_facet(field)

      if (is.null(facet)) {
        col[["sp_field_type"]] <- field[["TypeAsString"]]
        return(col)
      }

      c(col, facet, list(sp_type_source = "rest"))
    }
  )
}

#' Get the columns of a list with the `Prefer: apiversion=2.1` header
#'
#' With this undocumented header, the Graph API returns the column type for
#' hyperlink, picture, thumbnail, and term columns.
#' @returns A list of columns named by internal name, or `NULL` if the request
#'   fails.
#' @noRd
sp_list_prefer_columns <- function(sp_list) {
  resp <- tryCatch(
    sp_list$do_operation(
      "columns",
      httr::add_headers(Prefer = "apiversion=2.1")
    ),
    error = function(cnd) NULL
  )

  cols <- resp[["value"]]

  if (!is.list(cols) || length(cols) == 0) {
    return(NULL)
  }

  set_names(
    cols,
    purrr::map_chr(cols, \(col) col[["name"]] %||% NA_character_)
  )
}

#' Get the fields of a list with the SharePoint REST API
#' @returns A list of fields named by internal name, or `NULL` (with a
#'   warning the first time for each site) if the request fails.
#' @noRd
try_sp_list_rest_fields <- function(sp_list, col_names, call = caller_env()) {
  key <- sp_list_site_id(sp_list) %||%
    sp_list[["properties"]][["id"]] %||%
    "unknown"

  try_fetch(
    {
      resp <- sp_list_rest_request(
        sp_list,
        "fields",
        query = list(`$select` = "InternalName,TypeAsString,DisplayFormat"),
        call = call
      )
      fields <- resp[["value"]] %||% list()
      set_names(
        fields,
        purrr::map_chr(fields, \(f) f[["InternalName"]] %||% NA_character_)
      )
    },
    error = function(cnd) {
      if (!isTRUE(sp_rest_column_type_warned[[key]])) {
        sp_rest_column_type_warned[[key]] <- TRUE
        cli_warn(
          c(
            "Can't get the column type of {length(col_names)} column{?s}
            with the SharePoint REST API: {.field {col_names}}.",
            "i" = "The Graph API didn't return these column types. Columns
            without a type are left out of list definitions and never deleted
            by {.fn sync_sp_list}.",
            "i" = "Use {.code rest_types = FALSE} to skip the SharePoint REST
            API. This warning is shown once per site in each R session."
          ),
          parent = cnd,
          call = call
        )
      }

      NULL
    }
  )
}

#' Convert a SharePoint REST API field to a column type key
#'
#' `DisplayFormat` 1 is a picture for a `URL` field. Only `allowMultipleValues`
#' can be read for a term column: `showFullyQualifiedName` is unknown.
#' @param field A field with `TypeAsString` and `DisplayFormat`.
#' @returns A named list with one column type key, or `NULL` if the field type
#'   has no Graph column type.
#' @noRd
sp_rest_field_type_facet <- function(field) {
  empty <- set_names(list(), character(0))

  switch(
    field[["TypeAsString"]] %||% "",
    URL = list(
      hyperlinkOrPicture = list(
        isPicture = identical(
          as.integer(field[["DisplayFormat"]] %||% 0L),
          1L
        )
      )
    ),
    Thumbnail = list(thumbnail = empty),
    TaxonomyFieldType = list(term = list(allowMultipleValues = FALSE)),
    TaxonomyFieldTypeMulti = list(term = list(allowMultipleValues = TRUE)),
    NULL
  )
}

#' Column type properties the SharePoint REST API can't read
#'
#' For a column typed with the SharePoint REST API, a definition value for
#' these properties can't be compared with the list and is kept from an
#' existing YAML file.
#' @noRd
sp_rest_unreadable_props <- list(
  term = "showFullyQualifiedName"
)
