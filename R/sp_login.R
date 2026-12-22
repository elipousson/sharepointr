#' Check that a login can't start a browser flow that never finishes
#'
#' Microsoft365R looks for a cached Microsoft Graph login with
#' [AzureGraph::get_graph_login()] and, if there isn't one, calls
#' [AzureGraph::create_graph_login()]. With no credentials that starts the
#' `"authorization_code"` flow: AzureAuth opens a local listener (port 1410
#' by default) and waits for a browser redirect with no timeout. In a session
#' that isn't interactive nothing can finish the redirect, so the process hangs
#' and holds the port (every later login on the machine then fails with
#' `createTcpServer: address already in use`).
#'
#' This aborts in that case only: the session isn't interactive, no `token`,
#' `auth_type`, `password` or `certificate` is supplied, and no cached login
#' exists for the tenant. A cached login still works (including a refresh) in
#' a non-interactive session.
#'
#' @param tenant Tenant name, ID, or `"common"`. Defaults to
#'   `CLIMICROSOFT365_TENANT`, as in Microsoft365R.
#' @inheritParams rlang::args_error_context
#' @noRd
check_ms_graph_login <- function(
  ...,
  tenant = NULL,
  token = NULL,
  auth_type = NULL,
  password = NULL,
  certificate = NULL,
  call = caller_env()
) {
  if (
    is_interactive() ||
      !is.null(token) ||
      !is.null(auth_type) ||
      !is.null(password) ||
      !is.null(certificate)
  ) {
    return(invisible(NULL))
  }

  tenant <- tenant %||% Sys.getenv("CLIMICROSOFT365_TENANT", "common")

  if (has_cached_graph_login(tenant)) {
    return(invisible(NULL))
  }

  cli_abort(
    c(
      "Can't log in to Microsoft Graph in a session that isn't interactive.",
      "x" = "No cached login was found for tenant {.val {tenant}}, and no
      {.arg token} or service-principal credentials were supplied.",
      "i" = "Log in once in an interactive session with
      {.fn Microsoft365R::get_sharepoint_site}, or supply {.arg token}, or
      {.arg auth_type}, {.arg password}, and {.arg app} for a non-interactive
      login.",
      "i" = "A cached login that has expired (for example after the 7-day
      refresh token limit) also needs a new interactive login."
    ),
    call = call,
    class = "sharepointr_error_no_login"
  )
}

#' Is there a cached Microsoft Graph login for a tenant?
#' @noRd
has_cached_graph_login <- function(tenant) {
  logins <- tryCatch(
    names(AzureGraph::list_graph_logins()),
    error = function(cnd) character()
  )

  if (length(logins) == 0) {
    return(FALSE)
  }

  # Mirror AzureAuth's tenant normalization: "common" and GUIDs stay as they
  # are and a bare name gets ".onmicrosoft.com".
  tenant <- tolower(tenant)
  if (
    !grepl(".", tenant, fixed = TRUE) &&
      !grepl("^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$", tenant) &&
      tenant != "common"
  ) {
    tenant <- paste0(tenant, ".onmicrosoft.com")
  }

  tenant %in% tolower(logins)
}

#' Turn Microsoft Graph login errors into errors with a next step
#'
#' Meant for the `error` handler of [withCallingHandlers()] around a call to
#' Microsoft365R. Adds a hint for an expired refresh token and for a login
#' port that another process is already using, then aborts with the
#' original message otherwise.
#' @param cnd The error condition.
#' @inheritParams rlang::args_error_context
#' @noRd
abort_ms_graph_login_error <- function(cnd, call = caller_env()) {
  msg <- conditionMessage(cnd)

  if (grepl("refresh token", msg, fixed = TRUE)) {
    cli_abort(
      c(
        "{msg}",
        "i" = "Re-authenticate interactively with
        {.fn Microsoft365R::get_sharepoint_site}, or clear cached tokens
        with {.run AzureAuth::clean_token_directory()}."
      ),
      call = call
    )
  }

  if (grepl("address already in use", msg, fixed = TRUE)) {
    cli_abort(
      c(
        "{msg}",
        "i" = "Another process is using the local port that Microsoft365R
        listens on for the browser login (1410 by default). It is often an
        earlier login that is still waiting for a browser redirect.",
        "i" = "Find it with {.code lsof -nP -iTCP:1410} (macOS or Linux) or
        {.code netstat -ano | findstr :1410} (Windows), stop that process, and
        try again."
      ),
      call = call
    )
  }

  cli_abort(msg, call = call)
}
