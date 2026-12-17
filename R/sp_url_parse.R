#' Parse a SharePoint URL using `httr2::url_parse`
#'
#' @description
#' [sp_url_parse()] parses a URL into a named list of parts.
#'
#' @details Types of SharePoint URLs
#'
#' SharePoint site URL:
#'
#' https://\[tenant\].sharepoint.com/sites/\[site name\]
#'
#' SharePoint document editor URL:
#'
#' https://\[tenant\].sharepoint.com/:\[url
#' type\]:/\[permissions\]/sites/\[site
#' name\]/_layouts/15/Doc.aspx?sourcedoc=\{\[item id\]\}&file=\[file
#' name\]&\[additional query parameters\]
#'
#' SharePoint List URL:
#'
#' https://\[tenant\].sharepoint.com/sites/\[site name\]/Lists/\[list
#' name\]/AllItems.aspx?env=WebViewList
#'
#' https://\[tenant\].sharepoint.com/sites/\[site name\]/Lists/\[list
#' name\]
#'
#' https://\[tenant\].sharepoint.com/:l:/r/sites/\[site name\]/Lists/\[list
#' name\]
#'
#' SharePoint folder URL:
#'
#' https://\[tenant\].sharepoint.com/:\[url type\]:/\[permissions\]/sites/\[site
#' name\]/\[drive name (with possible "Shared" prefix)\]/\[folder path\]/\[folder
#' name\]/?\[additional query parameters\]
#'
#' Planner URL (parsed into `plan_id`, `task_id`, `group_id`, and `tenant_id`
#' with any parts that aren't in the URL set to `NULL`):
#'
#' https://planner.cloud.microsoft/ui/web/plan/\[plan id\]/view/board?tid=\[tenant
#' id\]
#'
#' https://planner.cloud.microsoft/ui/web/v1/plan/\[plan id\]?tid=\[tenant id\]
#' (share link)
#'
#' https://planner.cloud.microsoft/ui/web/v1/plan/\[plan
#' id\]/view/board/task/\[task id\]?tid=\[tenant id\] (task)
#'
#' https://planner.cloud.microsoft/\[organization domain name\]/... (guest
#' access)
#'
#' https://tasks.office.com/\[tenant\].onmicrosoft.com/en-US/Home/Planner/#/
#' plantaskboard?groupId=\[group id\]&planId=\[plan id\] (former)
#'
#' SharePoint Document Library (or Drive) URL:
#'
#' https://\[tenant\].sharepoint.com/sites/\[tenant\]/\[drive name (with
#' possible "Shared" prefix)\]/Forms/AllItems.aspx
#'
#' @keywords internal
#' @export
#' @importFrom httr2 url_parse
#' @importFrom stringr str_detect
sp_url_parse <- function(url) {
  # Exported functions don't have a `call` argument: errors are reported from
  # this function's frame. `call` is passed to helpers (also inside lambdas,
  # where `caller_env()` would be the lambda).
  call <- current_env()
  check_url(url, call = call)

  if (is_planner_url(url)) {
    return(sp_planner_url_parse(url, call = call))
  }

  if (is_sp_site_page_url(url)) {
    return(c(
      sp_url_parse_hostname(url),
      list(
        "site_url" = stringr::str_remove(url, "/SitePages/[:graph:]+$"),
        "page_name" = basename(url)
      )
    ))
  }

  if (is_sp_webview_list_url(url)) {
    return(sp_webview_list_url_parse(url, call = call))
  }

  if (is_sp_site_url(url)) {
    return(c(sp_url_parse_hostname(url), list("site_url" = url)))
  }

  if (is_sp_drive_url(url)) {
    return(sp_drive_url_parse(url, call = call))
  }

  parts <- httr2::url_parse(url)

  sp_url_parts <- sp_url_parse_hostname(parts[["hostname"]])

  # FIXME: Should this be list_replace_na?
  sp_url_parts <- list_replace_if(
    c(
      sp_url_parts,
      sp_url_parse_path(parts[["path"]]),
      sp_url_parse_query(parts[["query"]])
    ),
    is_empty
  )

  sp_url_parts[["site_url"]] <- sp_site_url_build(
    sp_url_parts,
    url = url,
    call = call
  )

  sp_url_parts
}

#' @returns A string with the site URL built from `x[["base_url"]]` and
#'   `x[["site_name"]]`. Errors if `x` has no tenant or site name (e.g. a URL
#'   that isn't for a SharePoint site or a URL format that can't be parsed).
#' @noRd
sp_site_url_build <- function(x, url = NULL, call = caller_env()) {
  site_name <- x[["site_name"]]

  if (
    !is_string(x[["tenant"]]) ||
      !is_string(site_name) ||
      is.na(site_name) ||
      site_name == ""
  ) {
    cli_abort(
      c(
        "Can't find a SharePoint site in {.url {url}}.",
        "i" = "Use a site URL, a link from {.str Copy link} in SharePoint, or a
        list or document library URL."
      ),
      call = call
    )
  }

  paste0(x[["base_url"]], "/sites/", site_name)
}

#' @description
#' [sp_url_parse_hostname()] parses the hostname into a tenant and base_url.
#'
#' @rdname sp_url_parse
#' @name sp_url_parse_hostname
#' @export
#' @importFrom httr2 url_parse
sp_url_parse_hostname <- function(
  hostname,
  tenant = "[a-zA-Z0-9.-]+",
  scheme = "https"
) {
  if (is_url(hostname)) {
    hostname <- httr2::url_parse(hostname)[["hostname"]]
  }

  parts <- str_match_list(
    hostname,
    pattern = glue("({tenant})\\.sharepoint\\.com"),
    nm = c("base_url", "tenant")
  )

  parts[["base_url"]] <- paste0(scheme, "://", parts[["base_url"]])

  parts
}

#' @description
#' [sp_url_parse_path()] parses the path into a URL type, permissions, drive
#' name, file path, and file name. `path` must already be decoded (as returned
#' by [httr2::url_parse()]), e.g. `"/:f:/r/sites/site-name/Shared
#' Documents/Folder"`.
#'
#' @rdname sp_url_parse
#' @name sp_url_parse_path
#' @export
sp_url_parse_path <- function(
  path,
  url_type = "w|x|p|o|b|t|i|v|f|u|li",
  permissions = "r|s|t|u|g",
  drive_name_prefix = "Shared ",
  default_drive_name = "Documents"
) {
  if (is.null(path)) {
    return(path)
  }

  parts <- str_match_sp_url_path(
    path,
    url_type = url_type,
    permissions = permissions
  )

  # If path is part a document URL, the parsed drive_name, file_path, and file
  # are assumed to be invalid
  if (str_detect(path, "_layouts")) {
    parts[["drive_name"]] <- default_drive_name
    return(parts[c("url_type", "permissions", "site_name", "drive_name")])
  }

  parts[["drive_name"]] <- parts[["file_path"]] |>
    str_split_i(pattern = "/", i = 1)

  parts[["file_path"]] <- parts[["file_path"]] |>
    str_remove(stringr::fixed(paste0(parts[["drive_name"]], "/"))) |>
    str_remove_slash(after = TRUE)

  if (is_string(drive_name_prefix)) {
    parts[["drive_name"]] <- parts[["drive_name"]] |>
      str_remove(drive_name_prefix)
  }

  parts[["file"]] <- parts[["file"]] |>
    str_remove_slash()

  parts[["file_path"]] <- str_c_url(parts[["file_path"]], parts[["file"]])

  if (identical(parts[["url_type"]], "f")) {
    parts[["file"]] <- NULL
  }

  parts
}

#' @description
#' [sp_url_parse_query()] parses the item ID from a query.
#'
#' @rdname sp_url_parse
#' @name sp_url_parse_query
#' @export
sp_url_parse_query <- function(query) {
  if (is.null(query)) {
    return(query)
  }

  item_id <- NULL

  if (has_name(query, "sourcedoc")) {
    item_id <- str_remove_all(query[["sourcedoc"]], "\\{|\\}")
  }

  c(list(item_id = item_id), as.list(query))
}

#' Helper to get matches from the path of a SharePoint URL
#' @param path A decoded URL path.
#' @returns A named list of matched path components (`nm`), with unmatched
#'   groups as `NULL`.
#' @noRd
str_match_sp_url_path <- function(
  path,
  url_type = "w|x|p|o|b|t|i|v|f|u|li",
  permissions = "r|s|t|u|g",
  nm = c(
    "path",
    "url_type",
    "permissions",
    "site_name",
    "file_path",
    "file"
  )
) {
  str_match_list(
    path,
    # regex created with support from GPT-3.5 on 2023-09-21
    # https://chat.openai.com/share/a7885919-bbbe-489a-9fd7-37d71567a1f7
    pattern = glue(
      "/:([{url_type}]):/([{permissions}])(?:/sites)?/([a-zA-Z0-9-]+)",
      "(?:/(.+[/$])+)?(?:([^?]+))?"
    ),
    nm = nm
  )
}

#' Helper for parsing a SharePoint List webview URL
#' @returns A named list with hostname, `site_name`, `list_name`, and
#'   `site_url` elements parsed from `url`.
#' @noRd
#' @importFrom stringr str_extract
sp_webview_list_url_parse <- function(url, call = caller_env()) {
  # httr2::url_parse() decodes the path
  parts <- httr2::url_parse(url)

  sp_url_parts <- sp_url_parse_hostname(parts[["hostname"]])

  sp_url_parts[["site_name"]] <- stringr::str_extract(
    parts[["path"]],
    "(?<=/sites/)([:alnum:]|-)+(?=/)"
  )

  sp_url_parts[["list_name"]] <- stringr::str_extract(
    parts[["path"]],
    "(?<=/Lists/)[^/]+"
  )

  sp_url_parts[["site_url"]] <- sp_site_url_build(
    sp_url_parts,
    url = url,
    call = call
  )

  sp_url_parts
}

# stringr::str_extract(url, pattern = "([^/]+)/([^/])/Forms/AllItems.aspx")
#' @returns A named list with hostname, `site_name`, `drive_name`,
#'   `file_path`, `drive_url`, and `site_url` elements parsed from `url`.
#' @noRd
sp_drive_url_parse <- function(
  url,
  drive_name_prefix = "Shared ",
  default_drive_name = "Documents",
  call = caller_env()
) {
  # httr2::url_parse() decodes the path
  parts <- httr2::url_parse(url)

  parts <- c(
    sp_url_parse_hostname(parts[["hostname"]], scheme = parts[["scheme"]]),
    set_names(
      as.list(
        stringr::str_extract_all(parts[["path"]], "[^/]+")[[1]][c(2, 3)]
      ),
      c("site_name", "drive_name")
    )
  )

  if (is_string(drive_name_prefix)) {
    parts[["drive_name"]] <- parts[["drive_name"]] |>
      str_remove(drive_name_prefix)
  }

  c(
    parts,
    list(
      "file_path" = "/",
      "drive_url" = url,
      "site_url" = sp_site_url_build(parts, url = url, call = call)
    )
  )
}

#' Is a URL a Planner URL?
#' @noRd
is_planner_url <- function(x) {
  is_url(x) &
    grepl(
      "^https?://(planner\\.cloud\\.microsoft|tasks\\.office\\.com)(/|$)",
      x,
      ignore.case = TRUE
    )
}

#' Parse a Planner URL
#'
#' Gets the plan id (and task, group, and tenant ids, if included) from a
#' current Planner URL (`/plan/{plan id}` and `/task/{task id}` path segments
#' and a `tid` query parameter, with an optional organization domain name
#' before the path for guest access) or a former tasks.office.com URL
#' (`planId`, `taskId`, and `groupId` parameters after the `#`).
#' @returns A list with `plan_id`, `task_id`, `group_id`, and `tenant_id`.
#'   Parts that aren't in the URL are `NULL`.
#' @noRd
sp_planner_url_parse <- function(url, call = caller_env()) {
  check_string(url, call = call)

  id <- "([A-Za-z0-9_-]+)"
  match_part <- function(pattern) {
    value <- regmatches(url, regexec(pattern, url, perl = TRUE))[[1]]
    if (length(value) == 2) value[[2]]
  }

  parts <- list(
    plan_id = match_part(paste0("/plan/", id)) %||%
      match_part(paste0("[?&]planId=", id)),
    task_id = match_part(paste0("/task/", id)) %||%
      match_part(paste0("[?&]taskId=", id)),
    group_id = match_part("[?&]groupId=([0-9A-Fa-f-]+)"),
    tenant_id = match_part("[?&]tid=([0-9A-Fa-f-]+)")
  )

  if (is.null(parts[["plan_id"]])) {
    cli_abort(
      "Can't find a plan id in the Planner URL {.url {url}}.",
      call = call
    )
  }

  parts
}
