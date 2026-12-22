# Mock exported functions and their internal dot-prefixed versions (used by
# other package functions to pass on `call`), e.g.
# `local_mocked_bindings(!!!mock_sp_fn(get_sp_site = function(...) NULL))`
mock_sp_fn <- function(...) {
  fns <- rlang::list2(...)
  c(fns, rlang::set_names(fns, paste0(".", names(fns))))
}

# A fake `ms_list` object for tests. `properties` mimics the Graph API list
# resource (use `NULL` for none) and `...` sets other fields, e.g. a
# `do_operation` method.
new_fake_ms_list <- function(
  id = "list-1",
  display_name = "Projects",
  properties = list(id = id, displayName = display_name),
  ...
) {
  sp_list <- structure(new.env(), class = c("ms_list", "ms_object"))
  sp_list$properties <- properties
  fields <- rlang::list2(...)

  for (nm in names(fields)) {
    assign(nm, fields[[nm]], envir = sp_list)
  }

  sp_list
}

#' Create a Microsoft Graph login in a temporary AzureR directory
#'
#' Sets `R_AZURE_DATA_DIR` to a temporary directory and creates a
#' `"client_credentials"` login for `tenant` with a token endpoint that is
#' mocked, so nothing is sent to Microsoft. The cache then holds
#' "graph_logins.json" and one token file, as after a real login.
#' @returns The `ms_graph` login object.
#' @noRd
local_fake_graph_login <- function(
  tenant = "contoso.onmicrosoft.com",
  env = parent.frame()
) {
  withr::local_envvar(
    R_AZURE_DATA_DIR = withr::local_tempdir(.local_envir = env),
    .local_envir = env
  )

  testthat::local_mocked_bindings(
    POST = function(...) structure(list(status_code = 200L), class = "response"),
    .package = "httr",
    .env = env
  )
  testthat::local_mocked_bindings(
    process_aad_response = function(res) {
      list(
        token_type = "Bearer",
        access_token = "a.b.c",
        refresh_token = "refresh",
        expires_in = "3600",
        expires_on = as.character(as.integer(Sys.time()) + 3600),
        scope = "https://graph.microsoft.com/.default",
        resource = "https://graph.microsoft.com/"
      )
    },
    .package = "AzureAuth",
    .env = env
  )

  suppressMessages(AzureGraph::create_graph_login(
    tenant,
    app = "00000000-0000-0000-0000-000000000001",
    password = "secret",
    auth_type = "client_credentials"
  ))
}

#' Expire a fake login and make Microsoft refuse to refresh it
#'
#' Sets the cached access token's expiry in the past and makes the token
#' endpoint answer like an expired refresh token (AADSTS70043). The token's
#' `refresh()` method then deletes the cached token file and stops with
#' "Unable to refresh token", as AzureAuth does.
#' @noRd
expire_fake_graph_login <- function(login, env = parent.frame()) {
  login$token$credentials$expires_on <- as.character(as.integer(Sys.time()) - 3600)

  testthat::local_mocked_bindings(
    process_aad_response = function(res) {
      stop("AADSTS70043: The refresh token has expired", call. = FALSE)
    },
    .package = "AzureAuth",
    .env = env
  )

  invisible(login)
}
