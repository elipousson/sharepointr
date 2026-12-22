#' List or delete files from the AzureR configuration directory
#'
#' [AzureR_config_ls()] uses [rappdirs::user_data_dir()] and [fs::dir_ls()] to
#' list files from the AzureR configuration directory. [AzureR_config_delete()]
#' uses [fs::file_delete()] to remove the "graph_logins.json" configuration file
#' if needed. Use this function with caution but it may be an option to address
#' a "Unable to refresh token" error.
#'
#' The file is deleted permanently (it does not go to the trash or recycle
#' bin), so by default a backup copy is saved next to it first. The file only
#' lists the cached logins: the cached token files in the same directory are
#' not deleted. Use [AzureAuth::clean_token_directory()] to delete those.
#'
#' @name AzureR_config
#' @param path Path to configuration directory for AzureR package where the JSON
#'   file for graph_logins is stored. If `NULL`, the directory AzureR uses is
#'   found: the `R_AZURE_DATA_DIR` environment variable if it is set, or
#'   `rappdirs::user_data_dir("AzureR", appauthor = "", roaming = FALSE)`.
#' @inheritParams fs::dir_ls
#' @param filename Filename to delete from configuration directory. Defaults to
#'   "graph_logins.json". Set to `NULL` if path contains a file name.
#' @param backup If `TRUE` (default), copy the file to the same directory with
#'   a time stamp added to the file name (e.g.
#'   "graph_logins.json.20261222-101500.bak") before deleting it.
#' @returns For [AzureR_config_ls()], a character vector of file paths
#'   matching `glob` in the AzureR configuration directory. For
#'   [AzureR_config_delete()], invisibly returns the path to the deleted
#'   file. If a backup was made, its path is the "backup" attribute.
NULL

#' @rdname AzureR_config
#' @name AzureR_config_ls
#' @export
AzureR_config_ls <- function(path = NULL, glob = "*.json") {
  check_installed(c("rappdirs", "fs"))
  fs::dir_ls(path = AzureR_set_path(path), glob = glob)
}

#' @rdname AzureR_config
#' @name AzureR_config_delete
#' @export
AzureR_config_delete <- function(
  path = NULL,
  filename = "graph_logins.json",
  backup = TRUE
) {
  check_installed(c("rappdirs", "fs"))
  file <- str_c_fsep(AzureR_set_path(path), filename)

  if (!fs::file_exists(file)) {
    cli_abort("Can't find {.file {file}} to delete.")
  }

  backup_file <- NULL
  if (backup) {
    backup_file <- paste0(file, ".", format(Sys.time(), "%Y%m%d-%H%M%S"), ".bak")
    fs::file_copy(file, backup_file)
    cli_inform(c("v" = "Saved a backup copy to {.file {backup_file}}."))
  }

  fs::file_delete(file)

  structure(file, backup = backup_file) |>
    invisible()
}

#' @returns If `path` is supplied, returns it unmodified. Otherwise, the
#'   `R_AZURE_DATA_DIR` environment variable if it is set, or the
#'   platform-specific default AzureR data directory as a string.
#' @noRd
AzureR_set_path <- function(path = NULL) {
  # Same directory as `AzureAuth::AzureR_dir()`, where AzureAuth and AzureGraph
  # save tokens and "graph_logins.json"
  path %||%
    nonempty_string(Sys.getenv("R_AZURE_DATA_DIR")) %||%
    rappdirs::user_data_dir(appname = "AzureR", appauthor = "", roaming = FALSE)
}

nonempty_string <- function(x) if (nzchar(x)) x else NULL
