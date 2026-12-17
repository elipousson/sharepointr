#' Set SharePoint list settings
#'
#' @description
#' [sp_list_settings()] creates an options object for the `settings` argument
#' of [update_sp_list()]. It checks the options without making any requests.
#' Settings are SP.List properties set with the SharePoint REST API, which
#' needs a delegated login with the Manage Lists permission.
#'
#' `item_read` and `item_write` set the list's item-level permissions (the
#' "Item-level permissions" section of the list's advanced settings, SP.List
#' properties `ReadSecurity` and `WriteSecurity`):
#'
#' - `item_read = "all"`: users can read all items. `"own"`: users can read
#'   only the items they created.
#' - `item_write = "all"`: users can create and edit all items. `"own"`: users
#'   can create items and edit only the items they created. `"none"`: users
#'   can't create or edit items, which makes the list read only.
#'
#' These settings narrow what a user's permission level allows, never widen
#' it, and don't apply to users who can manage the list (e.g. site owners).
#' They don't break permission inheritance and are undone by setting them
#' back to `"all"`. They can't be set for a document library.
#'
#' @param ... Must be empty.
#' @param item_read Optional. `"all"` or `"own"`. `NULL` (default) leaves the
#'   setting unchanged.
#' @param item_write Optional. `"all"`, `"own"`, or `"none"`. `NULL` (default)
#'   leaves the setting unchanged.
#' @returns A `sp_list_settings` object.
#' @seealso [list_sp_permissions()] to list who has access to a list.
#' @keywords lists
#' @examples
#' # Make a list read only for users who can't manage it
#' sp_list_settings(item_write = "none")
#'
#' # Users see and edit only their own items
#' sp_list_settings(item_read = "own", item_write = "own")
#'
#' \dontrun{
#' update_sp_list(
#'   "Projects",
#'   display_name = "DNU - Projects",
#'   settings = sp_list_settings(item_write = "none"),
#'   site_url = "<SharePoint site url>"
#' )
#' }
#' @export
sp_list_settings <- function(..., item_read = NULL, item_write = NULL) {
  check_dots_empty()

  if (!is.null(item_read)) {
    item_read <- arg_match(item_read, names(sp_item_read_security))
  }

  if (!is.null(item_write)) {
    item_write <- arg_match(item_write, names(sp_item_write_security))
  }

  structure(
    list(item_read = item_read, item_write = item_write),
    class = "sp_list_settings"
  )
}

#' @export
print.sp_list_settings <- function(x, ...) {
  settings <- purrr::compact(unclass(x))

  cli::cli_text("<sp_list_settings>")

  if (length(settings) == 0) {
    cli::cli_text("No changes")
  } else {
    cli::cli_bullets(
      set_names(paste0(names(settings), ": ", unlist(settings)), "*")
    )
  }

  invisible(x)
}

#' SP.List `ReadSecurity` and `WriteSecurity` values
#' <https://learn.microsoft.com/sharepoint/dev/schema/security-element>
#' @noRd
sp_item_read_security <- c(all = 1L, own = 2L)
sp_item_write_security <- c(all = 1L, own = 2L, none = 4L)

#' Check a `settings` argument
#' @noRd
check_sp_list_settings <- function(
  settings,
  allow_null = TRUE,
  arg = caller_arg(settings),
  call = caller_env()
) {
  if (allow_null && is.null(settings)) {
    return(invisible(NULL))
  }

  if (!inherits(settings, "sp_list_settings")) {
    cli_abort(
      "{.arg {arg}} must be created with {.fn sp_list_settings}, not
      {.obj_type_friendly {settings}}.",
      call = call
    )
  }

  invisible(NULL)
}

#' Convert a `sp_list_settings` object to SP.List properties
#' @returns A named list of SP.List properties (empty if nothing changes).
#' @noRd
sp_list_settings_as_rest <- function(settings) {
  purrr::compact(list(
    ReadSecurity = unname(sp_item_read_security[settings[["item_read"]]]),
    WriteSecurity = unname(sp_item_write_security[settings[["item_write"]]])
  ))
}

#' Apply a `sp_list_settings` object to a list
#'
#' Sets every changed SP.List property with one SharePoint REST MERGE request.
#' @returns `sp_list`, invisibly.
#' @noRd
apply_sp_list_settings <- function(sp_list, settings, call = caller_env()) {
  check_sp_list_settings(settings, allow_null = FALSE, call = call)

  body <- sp_list_settings_as_rest(settings)

  if (length(body) == 0) {
    return(invisible(sp_list))
  }

  check_sp_list_item_security(sp_list, call = call)

  cli_progress_step("Updating list settings")

  sp_list_rest_request(
    sp_list,
    method = "POST",
    body = body,
    merge = TRUE,
    call = call
  )

  invisible(sp_list)
}

#' Item-level permissions are only offered for lists, not libraries
#'
#' SharePoint stores `WriteSecurity` for a document library (live test,
#' 2026-12-17) but the library settings page doesn't offer it and it isn't
#' documented for libraries, so it is refused here.
#' @noRd
check_sp_list_item_security <- function(sp_list, call = caller_env()) {
  template <- sp_list[["properties"]][["list"]][["template"]]

  if (identical(template, "documentLibrary")) {
    cli_abort(
      c(
        "{.arg item_read} and {.arg item_write} can't be set for a document
        library.",
        "i" = "SharePoint only offers item-level permissions for lists."
      ),
      call = call
    )
  }

  invisible(NULL)
}
