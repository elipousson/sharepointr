# Live Microsoft Graph tests must never fall through to AzureAuth's
# interactive login flow: AzureAuth::select_auth_type() picks
# "authorization_code" whenever no password/username/certificate is supplied,
# regardless of `interactive()` -- so in a headless environment (CI, or any
# sandboxed agent without access to the real $HOME token cache) a live call
# with no usable credentials doesn't error, it hangs waiting for a browser
# redirect that will never come. Gate every live test on a credential check
# first so those environments skip cleanly and fast instead.

#' Does a Microsoft Graph login cache already exist on disk?
#'
#' A cheap, side-effect-free check for the presence of AzureR's
#' "graph_logins.json" registry. It doesn't guarantee any entry is still
#' valid/unexpired (a stale entry can still trigger an interactive refresh),
#' but its absence guarantees no cached login exists at all.
#' @noRd
has_cached_ms_graph_login <- function() {
  path <- tryCatch(AzureR_set_path(), error = function(cnd) NA_character_)

  if (is.na(path) || !fs::dir_exists(path)) {
    return(FALSE)
  }

  length(
    suppressWarnings(fs::dir_ls(
      path,
      glob = "*graph_logins.json",
      fail = FALSE
    ))
  ) >
    0
}

#' Are non-interactive service-principal credentials configured?
#'
#' Checks for the tenant, app (client) ID, and client secret needed for a
#' non-interactive `"client_credentials"` login. `CLIMICROSOFT365_TENANT` and
#' `CLIMICROSOFT365_AADAPPID` match the env vars `Microsoft365R::
#' get_sharepoint_site()` already reads by default;
#' `CLIMICROSOFT365_AADAPPSECRET` is specific to sharepointr's test suite.
#' @noRd
has_ms_graph_service_principal <- function() {
  nzchar(Sys.getenv("CLIMICROSOFT365_TENANT")) &&
    nzchar(Sys.getenv("CLIMICROSOFT365_AADAPPID")) &&
    nzchar(Sys.getenv("CLIMICROSOFT365_AADAPPSECRET"))
}

#' Get a `ms_site`/`ms_team` object using a service-principal login if
#' configured, falling back to the (potentially cached) default login
#' otherwise.
#' @noRd
ms_graph_test_login_args <- function() {
  if (!has_ms_graph_service_principal()) {
    return(list())
  }

  list(
    tenant = Sys.getenv("CLIMICROSOFT365_TENANT"),
    app = Sys.getenv("CLIMICROSOFT365_AADAPPID"),
    password = Sys.getenv("CLIMICROSOFT365_AADAPPSECRET"),
    auth_type = "client_credentials"
  )
}

#' Is something already listening on the local login port?
#'
#' AzureAuth listens on port 1410 for the browser redirect of an interactive
#' login. If an earlier login is still waiting there, a new login fails with
#' `createTcpServer: address already in use`.
#' @noRd
ms_login_port_in_use <- function(port = 1410L) {
  con <- tryCatch(
    suppressWarnings(socketConnection(
      "127.0.0.1",
      port = port,
      open = "r+",
      timeout = 1
    )),
    error = function(cnd) NULL
  )

  if (is.null(con)) {
    return(FALSE)
  }

  close(con)
  TRUE
}

#' Skip live tests that could start a login nobody can finish
#'
#' A cached login can be stale (the refresh token expired, so the cached token
#' is deleted on the first refresh) and the next login then opens an
#' interactive flow that waits forever for a browser redirect and keeps the
#' local port. Live tests only run in an interactive session, with
#' service-principal credentials, or if `SHAREPOINTR_TEST_LIVE` is "true".
#' @noRd
skip_if_live_login_unsafe <- function() {
  skip_if_not(
    interactive() ||
      has_ms_graph_service_principal() ||
      identical(tolower(Sys.getenv("SHAREPOINTR_TEST_LIVE")), "true"),
    paste(
      "Live tests need an interactive session, service-principal",
      "credentials, or SHAREPOINTR_TEST_LIVE=true"
    )
  )

  skip_if(
    !has_ms_graph_service_principal() && ms_login_port_in_use(),
    paste(
      "Port 1410 (the local Microsoft login redirect) is in use; find the",
      "process with `lsof -nP -iTCP:1410` and stop it"
    )
  )
}

skip_if_no_ms_graph_credentials <- function() {
  skip_if_live_login_unsafe()

  skip_if_not(
    has_cached_ms_graph_login() || has_ms_graph_service_principal(),
    message = paste(
      "No cached Microsoft Graph login and no CLIMICROSOFT365_TENANT /",
      "CLIMICROSOFT365_AADAPPID / CLIMICROSOFT365_AADAPPSECRET",
      "service-principal credentials are configured; skipping to avoid",
      "an interactive login prompt."
    )
  )
}

#' Permanently delete a test fixture from SharePoint
#'
#' Deletes the item and any items under it that were deleted earlier in the
#' test (e.g. by a move or overwrite), so nothing is left in the recycle bin.
#' Errors are ignored so cleanup never fails a test.
sp_test_delete <- function(path, drive) {
  try(
    delete_sp_item(
      path = path,
      drive = drive,
      confirm = FALSE,
      permanent = TRUE
    ),
    silent = TRUE
  )

  try(
    {
      parent <- dirname(path)
      parent <- if (parent == ".") NULL else parent
      bin <- rbind(
        list_sp_recycle_bin(
          parent,
          filter = sprintf("LeafName eq '%s'", gsub("'", "''", basename(path))),
          recurse = FALSE,
          drive = drive
        ),
        list_sp_recycle_bin(path, drive = drive)
      )
      if (nrow(bin) > 0) {
        delete_sp_recycle_bin_items(bin, confirm = FALSE, drive = drive)
      }
    },
    silent = TRUE
  )

  invisible(NULL)
}

skip_if_no_ms_site <- function(url) {
  url_parts <- sp_url_parse(url)
  site_url <- url_parts[["site_url"]]

  if (!is_sp_site_url(site_url)) {
    return(skip("`url` must be a valid SharePoint site URL"))
  }

  skip_if_no_ms_graph_credentials()

  sp_site <- rlang::try_fetch(
    suppressMessages(
      rlang::exec(get_sp_site, site_url, !!!ms_graph_test_login_args())
    ),
    error = function(cnd) {
      NULL
    }
  )

  skip_if_not(
    inherits(sp_site, "ms_site"),
    message = glue::glue(
      "User must have access to the SharePoint site at {site_url}"
    )
  )
}

skip_if_no_ms_team <- function(team_name = NULL, team_id = NULL, ...) {
  skip_if_no_ms_graph_credentials()

  ms_team <- rlang::try_fetch(
    suppressMessages(rlang::exec(
      get_ms_team,
      team_name = team_name,
      team_id = team_id,
      ...,
      !!!ms_graph_test_login_args()
    )),
    error = function(cnd) {
      NULL
    }
  )

  skip_if_not(
    inherits(ms_team, "ms_team"),
    message = glue::glue(
      "User must have access to the Microsoft Team {team_name %||% team_id}"
    )
  )
}

#' Build a unique marker string used to find list items created by a test
#' @noRd
sp_test_marker <- function(label) {
  paste0(
    "sharepointr-test-",
    label,
    "-",
    as.integer(Sys.time()),
    "-",
    sample.int(1e6, 1)
  )
}

# ---- Test configuration ----
#
# Live tests are configured with environment variables (e.g. in a gitignored
# `.Renviron`; see tests/README.md):
#
# - SHAREPOINTR_TEST_SITE_URL: the site for every live test. Required.
# - SHAREPOINTR_TEST_WRITE: "true" to run tests that create, change, or delete
#   lists, libraries, files, or items on the site.
# - SHAREPOINTR_TEST_TEAM, SHAREPOINTR_TEST_PLAN_ID: optional, for Teams and
#   Planner tests.
# - SHAREPOINTR_TEST_SWEEP_HOURS: age (in hours, default 6) after which
#   leftover test lists, folders, and recycle bin items are deleted when the
#   first write test runs. "0" turns the sweep off.

# State shared by the tests in one run
sp_test_state <- new.env(parent = emptyenv())

#' Skip unless the test site is configured and reachable
#'
#' Checks `SHAREPOINTR_TEST_SITE_URL` and the login once per run.
#' @returns The site URL, invisibly.
#' @noRd
skip_if_no_test_site <- function() {
  skip_on_cran()

  site_url <- Sys.getenv("SHAREPOINTR_TEST_SITE_URL")
  skip_if(!nzchar(site_url), "SHAREPOINTR_TEST_SITE_URL is not set")
  skip_if_live_login_unsafe()

  if (is.null(sp_test_state[["site"]])) {
    sp_test_state[["site"]] <- local_ms_site_or_false(site_url)
  }

  skip_if_not(
    inherits(sp_test_state[["site"]], "ms_site"),
    message = glue::glue(
      "Can't get the SharePoint site at SHAREPOINTR_TEST_SITE_URL ({site_url})"
    )
  )

  invisible(site_url)
}

#' Get the test site as a `ms_site` object (skips like `skip_if_no_test_site()`)
#' @noRd
test_sp_site <- function() {
  skip_if_no_test_site()
  sp_test_state[["site"]]
}

#' Skip unless tests may write to the test site
#'
#' Also skips if the test site isn't available. The first time it passes in a
#' run, it deletes leftovers from earlier runs (`sp_test_sweep()`).
#' @returns The site URL, invisibly.
#' @noRd
skip_if_no_test_write <- function() {
  site_url <- skip_if_no_test_site()

  skip_if_not(
    identical(tolower(Sys.getenv("SHAREPOINTR_TEST_WRITE")), "true"),
    "SHAREPOINTR_TEST_WRITE is not \"true\""
  )

  if (is.null(sp_test_state[["swept"]])) {
    sp_test_state[["swept"]] <- TRUE
    sp_test_sweep(sp_test_state[["site"]])
  }

  invisible(site_url)
}

#' Skip unless an optional test setting is configured
#' @returns The value of the environment variable, invisibly.
#' @noRd
skip_if_no_test_setting <- function(name) {
  value <- Sys.getenv(name)
  skip_if(!nzchar(value), paste(name, "is not set"))
  invisible(value)
}

#' Get a site or `FALSE` (without an interactive login)
#' @noRd
local_ms_site_or_false <- function(site_url) {
  if (!(has_cached_ms_graph_login() || has_ms_graph_service_principal())) {
    return(FALSE)
  }

  rlang::try_fetch(
    suppressMessages(
      rlang::exec(get_sp_site, site_url, !!!ms_graph_test_login_args())
    ),
    error = function(cnd) FALSE
  )
}

# ---- Cleanup ----

#' Permanently delete a test list or library
#'
#' Deletes images uploaded for the list, deletes the list, and then removes it
#' from the site recycle bin. Errors
#' never fail a test, but a failure to empty the recycle bin is a warning.
#' Removing it from the recycle bin needs a delegated (user) login (see
#' `sp_rest_token()`).
#' @noRd
sp_test_delete_list <- function(sp_list) {
  name <- sp_list[["properties"]][["displayName"]]
  # The list's URL name doesn't change if a test renames the list, so match
  # the recycle bin item by `LeafName` as well as by `Title`
  leaf <- basename(utils::URLdecode(sp_list[["properties"]][["webUrl"]]))

  # Images uploaded with upload_sp_list_image() are stored in the Site Assets
  # library and aren't deleted with the list
  try(
    sp_test_delete(
      paste0("Lists/", sp_list[["properties"]][["id"]]),
      sp_site_assets_drive(sp_list)
    ),
    silent = TRUE
  )

  try(
    suppressMessages(delete_sp_list(sp_list = sp_list, confirm = FALSE)),
    silent = TRUE
  )

  tryCatch(
    sp_test_purge_recycle_bin(
      sp_list,
      web_url = sp_list_web_url(sp_list),
      filter = sprintf(
        "Title eq '%s' or LeafName eq '%s'",
        sp_odata_string(name),
        sp_odata_string(leaf)
      )
    ),
    error = function(cnd) {
      warning(
        "Can't remove test list \"", name, "\" from the recycle bin: ",
        conditionMessage(cnd),
        call. = FALSE
      )
    }
  )

  invisible(NULL)
}

#' Get the URL of the site a list belongs to
#' @noRd
sp_list_web_url <- function(sp_list) {
  url <- sp_list[["properties"]][["webUrl"]]
  sub("/(Lists/)?[^/]+/?$", "", utils::URLdecode(url))
}

#' Permanently delete matching items from a site's first-stage recycle bin
#'
#' @param ms_obj A `ms_site`, `ms_list`, or `ms_drive` object (for its token).
#' @param filter An OData `$filter` for the SharePoint REST `RecycleBin`
#'   endpoint.
#' @param before Only delete items deleted before this time.
#' @returns The deleted items' ids, invisibly.
#' @noRd
sp_test_purge_recycle_bin <- function(
  ms_obj,
  web_url,
  filter,
  before = Sys.time() + 3600
) {
  body <- sp_web_rest_request(
    ms_obj,
    web_url = web_url,
    path = "web/RecycleBin",
    query = list(`$filter` = filter, `$select` = "Id,DeletedDate")
  )

  items <- body[["value"]]
  deleted <- as.POSIXct(
    vapply(items, \(x) x[["DeletedDate"]] %||% NA_character_, ""),
    format = "%Y-%m-%dT%H:%M:%S",
    tz = "UTC"
  )
  ids <- vapply(items, \(x) x[["Id"]], "")[!is.na(deleted) & deleted < before]

  if (length(ids) > 0) {
    sp_web_rest_request(
      ms_obj,
      web_url = web_url,
      path = "web/RecycleBin/DeleteByIds",
      method = "POST",
      body = list(ids = as.list(ids))
    )
  }

  invisible(ids)
}

#' Get the time a `sp_test_marker()` name was made (`NA` for other names)
#' @noRd
sp_test_marker_time <- function(x) {
  epoch <- sub("^sharepointr-test-.*-([0-9]{9,})-[0-9]+$", "\\1", x)
  epoch[epoch == x] <- NA_character_
  as.POSIXct(as.numeric(epoch), origin = "1970-01-01", tz = "UTC")
}

#' Delete leftovers from earlier test runs
#'
#' `withr::defer()` doesn't run if the R session ends or a login fails during a
#' test, so lists, libraries, and folders named by `sp_test_marker()` can be
#' left on the site. This deletes those older than
#' `SHAREPOINTR_TEST_SWEEP_HOURS` (default 6): lists and libraries on the site,
#' folders at the top of the default library, and their recycle bin entries.
#' Only names that start with "sharepointr-test-" are deleted.
#' @noRd
sp_test_sweep <- function(site) {
  hours <- as.numeric(Sys.getenv("SHAREPOINTR_TEST_SWEEP_HOURS", "6"))

  if (is.na(hours) || hours <= 0) {
    return(invisible(NULL))
  }

  before <- Sys.time() - hours * 3600
  is_old <- function(x) {
    time <- sp_test_marker_time(x)
    !is.na(time) & time < before
  }

  try(
    {
      sp_lists <- list_sp_lists(site = site, as_data_frame = FALSE)
      names <- purrr::map_chr(
        sp_lists,
        \(x) x[["properties"]][["displayName"]] %||% NA_character_
      )
      purrr::walk(sp_lists[is_old(names)], sp_test_delete_list)
    },
    silent = TRUE
  )

  try(
    {
      drive <- suppressMessages(get_sp_drive(site = site))
      names <- suppressMessages(
        sp_dir_ls(drive = drive, type = "directory", full_names = FALSE)
      )
      purrr::walk(names[is_old(names)], \(x) sp_test_delete(x, drive))
    },
    silent = TRUE
  )

  try(
    sp_test_purge_recycle_bin(
      site,
      web_url = site[["properties"]][["webUrl"]],
      filter = paste(
        "startswith(Title,'sharepointr-test-')",
        "or startswith(LeafName,'sharepointr-test-')"
      ),
      before = before
    ),
    silent = TRUE
  )

  invisible(NULL)
}

# ---- Shared fixtures ----
#
# A sandbox folder and a list, each created once per test run on the test site
# and deleted when the run ends. Tests add their own files and items (named
# with `sp_test_marker()` or under their own subfolder) so they don't depend
# on each other. Tests that change columns, views, or list settings create
# their own list.

#' Environment for cleanup at the end of the test run
#'
#' When a test is run interactively (outside `devtools::test()`), cleanup is
#' deferred in the global environment: run `withr::deferred_run()` to delete
#' the shared folder and list.
#' @noRd
sp_test_teardown_env <- function() {
  tryCatch(teardown_env(), error = function(cnd) globalenv())
}

#' Get the shared sandbox folder (creating it on first use)
#'
#' @param label If set, create a subfolder for one test and return it.
#' @returns A list with `drive` (the default library of the test site), `path`
#'   (the folder path in the library), and `url` (a folder sharing-style URL,
#'   e.g. for `drive_name` or `dest` arguments that take a URL).
#' @noRd
local_test_folder <- function(label = NULL) {
  skip_if_no_test_write()

  if (is.null(sp_test_state[["folder"]])) {
    drive <- suppressMessages(get_sp_drive(site = sp_test_state[["site"]]))
    root <- sp_test_marker("folder")
    sp_dir_create(root, drive = drive)

    withr::defer(
      {
        sp_test_delete(root, drive)
        sp_test_state[["folder"]] <- NULL
      },
      envir = sp_test_teardown_env()
    )

    sp_test_state[["folder"]] <- list(drive = drive, path = root)
  }

  folder <- sp_test_state[["folder"]]

  if (!is.null(label)) {
    folder[["path"]] <- paste0(
      folder[["path"]],
      "/",
      label,
      "-",
      sample.int(1e6, 1)
    )
    sp_dir_create(folder[["path"]], drive = folder[["drive"]])
  }

  folder[["url"]] <- sp_test_folder_url(folder[["drive"]], folder[["path"]])
  folder
}

#' Build a "Copy link"-style URL (e.g. `/:f:/r/`) for an item in a drive
#'
#' @param type The link type: `"f"` for a folder, `"w"` for a Word document,
#'   `"x"` for an Excel workbook, or `"u"` for other files.
#' @noRd
sp_test_folder_url <- function(drive, path, type = "f") {
  url_parts <- httr2::url_parse(drive[["properties"]][["webUrl"]])
  server_path <- paste0(sp_drive_server_path(drive), "/", path)

  paste0(
    url_parts[["scheme"]],
    "://",
    url_parts[["hostname"]],
    "/:",
    type,
    ":/r/",
    utils::URLencode(server_path)
  )
}

#' Upload a file to the shared test folder for one test
#'
#' Uploads `file` (e.g. a file bundled with a suggested package) to a new
#' subfolder of the shared test folder and deletes the subfolder when the
#' calling test ends. The default subfolder and file names include an emoji,
#' a space, and a `%` to test URL encoding.
#' @param name File name to upload as. Defaults to the name of `file` with
#'   " 100%" added before the extension.
#' @param type Link type for the returned `url` (see `sp_test_folder_url()`).
#' @returns A list with `drive`, `path` (the file path in the drive), and
#'   `url`.
#' @noRd
local_test_file <- function(
  file,
  name = NULL,
  type = "u",
  env = parent.frame()
) {
  folder <- local_test_folder(label = "Files \U0001F3EB\U0001F6B8")
  withr::defer(sp_test_delete(folder[["path"]], folder[["drive"]]), envir = env)

  name <- name %||%
    paste0(
      tools::file_path_sans_ext(basename(file)),
      " 100%.",
      tools::file_ext(file)
    )
  local_file <- fs::path(withr::local_tempdir(.local_envir = env), name)
  fs::file_copy(file, local_file)

  path <- suppressMessages(upload_sp_item(
    file = local_file,
    dest = folder[["path"]],
    drive = folder[["drive"]]
  ))

  list(
    drive = folder[["drive"]],
    path = path,
    url = sp_test_folder_url(folder[["drive"]], path, type = type)
  )
}

#' Get the shared test list (creating it on first use)
#'
#' Creates a list from `fixtures/test-list.yaml` and adds `Lookup`, a lookup
#' column to the list's own `Title` column.
#' @returns A `ms_list` object.
#' @noRd
local_test_list <- function() {
  skip_if_no_test_write()

  if (is.null(sp_test_state[["list"]])) {
    sp_list <- suppressMessages(create_sp_list(
      definition = test_path("fixtures", "test-list.yaml"),
      list_name = sp_test_marker("list"),
      site = sp_test_state[["site"]]
    ))

    withr::defer(
      {
        sp_test_delete_list(sp_list)
        sp_test_state[["list"]] <- NULL
      },
      envir = sp_test_teardown_env()
    )

    suppressMessages(create_sp_list_column(
      sp_list = sp_list,
      column_definition = create_lookup_column(
        "Lookup",
        lookup_list_column = "Title",
        lookup_list = sp_list
      )
    ))

    sp_test_state[["list"]] <- sp_list
  }

  sp_test_state[["list"]]
}
