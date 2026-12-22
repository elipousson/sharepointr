test_that("check_ms_graph_login() does nothing in an interactive session", {
  local_interactive(TRUE)
  local_mocked_bindings(
    list_graph_logins = function() list(),
    .package = "AzureGraph"
  )

  expect_no_error(check_ms_graph_login())
})

test_that("check_ms_graph_login() allows explicit credentials", {
  local_interactive(FALSE)
  local_mocked_bindings(
    list_graph_logins = function() list(),
    .package = "AzureGraph"
  )

  expect_no_error(check_ms_graph_login(token = "token"))
  expect_no_error(check_ms_graph_login(auth_type = "device_code"))
  expect_no_error(check_ms_graph_login(password = "secret"))
})

test_that("check_ms_graph_login() allows a cached login without a browser", {
  local_interactive(FALSE)
  local_mocked_bindings(
    list_graph_logins = function() list(`contoso.onmicrosoft.com` = list()),
    .package = "AzureGraph"
  )

  expect_no_error(check_ms_graph_login(tenant = "contoso"))
  expect_no_error(check_ms_graph_login(tenant = "Contoso.onmicrosoft.com"))
})

test_that("check_ms_graph_login() aborts without a login or a session", {
  local_interactive(FALSE)
  withr::local_envvar(CLIMICROSOFT365_TENANT = NA)
  local_mocked_bindings(
    list_graph_logins = function() list(`contoso.onmicrosoft.com` = list()),
    .package = "AzureGraph"
  )

  expect_error(
    check_ms_graph_login(tenant = "fabrikam"),
    class = "sharepointr_error_no_login"
  )
  # The default tenant is "common"
  expect_error(check_ms_graph_login(), class = "sharepointr_error_no_login")
})

test_that("get_sp_site() doesn't start a browser login non-interactively", {
  local_interactive(FALSE)
  local_mocked_bindings(
    list_graph_logins = function() list(),
    .package = "AzureGraph"
  )
  local_mocked_bindings(
    get_sharepoint_site = function(...) stop("should not be called"),
    .package = "Microsoft365R"
  )

  expect_error(
    get_sp_site(site_url = "https://contoso.sharepoint.com/sites/x"),
    class = "sharepointr_error_no_login"
  )
})

test_that("get_ms_team() doesn't start a browser login non-interactively", {
  local_interactive(FALSE)
  local_mocked_bindings(
    list_graph_logins = function() list(),
    .package = "AzureGraph"
  )
  local_mocked_bindings(
    get_team = function(...) stop("should not be called"),
    .package = "Microsoft365R"
  )

  expect_error(
    get_ms_team(team_name = "x"),
    class = "sharepointr_error_no_login"
  )
})

test_that("login errors explain a port that is already in use", {
  local_interactive(TRUE)
  local_mocked_bindings(
    get_team = function(...) stop("createTcpServer: address already in use"),
    .package = "Microsoft365R"
  )

  expect_error(get_ms_team(team_name = "x"), "lsof -nP -iTCP:1410")
  expect_error(get_ms_team(team_name = "x"), "findstr :1410")
})

test_that("get_sp_site() explains a port that is already in use", {
  local_interactive(TRUE)
  local_mocked_bindings(
    get_sharepoint_site = function(...) {
      stop("createTcpServer: address already in use")
    },
    .package = "Microsoft365R"
  )

  expect_error(
    get_sp_site(site_url = "https://contoso.sharepoint.com/sites/x"),
    "address already in use"
  )
  expect_error(
    get_sp_site(site_url = "https://contoso.sharepoint.com/sites/x"),
    "earlier login",
    fixed = TRUE
  )
})

test_that("other login errors keep their message", {
  local_interactive(TRUE)
  local_mocked_bindings(
    get_team = function(...) stop("Team 'x' not found"),
    .package = "Microsoft365R"
  )

  expect_error(get_ms_team(team_name = "x"), "Team 'x' not found")
})
