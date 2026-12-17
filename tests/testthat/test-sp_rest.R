test_that("sp_list_web_url() caches the site web URL by site ID", {
  n_calls <- 0

  local_mocked_bindings(
    call_graph_endpoint = function(token, operation, ...) {
      n_calls <<- n_calls + 1
      list(webUrl = "https://example.sharepoint.com/sites/test")
    },
    .package = "AzureGraph"
  )

  site_id <- "test-sp-list-web-url-site"
  withr::defer(rm(list = site_id, envir = sp_site_web_urls))

  sp_list <- list(
    token = NULL,
    properties = list(parentReference = list(siteId = site_id))
  )

  expect_identical(
    sp_list_web_url(sp_list),
    "https://example.sharepoint.com/sites/test"
  )
  expect_identical(
    sp_list_web_url(sp_list),
    "https://example.sharepoint.com/sites/test"
  )
  expect_identical(n_calls, 1)
})

test_that("sp_rest_query_string() encodes values and keeps `$` in names", {
  expect_null(sp_rest_query_string(NULL))
  expect_null(sp_rest_query_string(list(`$top` = NULL)))

  expect_identical(
    sp_rest_query_string(list(
      `$filter` = "Hidden eq false and Title eq 'A, B'",
      `$top` = 5000,
      `$select` = NULL,
      flag = TRUE
    )),
    "$filter=Hidden%20eq%20false%20and%20Title%20eq%20%27A%2C%20B%27&$top=5000&flag=true"
  )

  # Text that looks encoded is encoded again so it's kept as typed
  expect_identical(
    sp_rest_query_string(list(`$filter` = "LeafName eq 'Q1%20Report'")),
    "$filter=LeafName%20eq%20%27Q1%2520Report%27"
  )

  # Only a `$` at the start of a name is restored
  expect_identical(
    sp_rest_query_string(list(`$filter` = "Title eq 'A&$B'")),
    "$filter=Title%20eq%20%27A%26%24B%27"
  )

  expect_error(sp_rest_query_string(list("a")), "named list")
  expect_error(sp_rest_query_string(list(a = c(1, 2))), "single")
  expect_error(sp_rest_query_string(list(a = NA)), "single")
})

test_that("sp_rest_string() encodes text that looks encoded", {
  expect_identical(sp_rest_string("Working View"), "Working%20View")
  expect_identical(sp_rest_string("O'Brien"), "O%27%27Brien")
  expect_identical(sp_rest_string("Q1%20Report"), "Q1%2520Report")
})

test_that("sp_web_rest_request() adds an encoded query to the URL", {
  requested <- NULL
  local_mocked_bindings(
    sp_rest_token = function(...) "token"
  )
  local_mocked_bindings(
    req_perform = function(req, ...) {
      requested <<- req$url
      httr2::response(
        status_code = 200,
        headers = list(`Content-Type` = "application/json"),
        body = charToRaw("{\"value\": []}")
      )
    },
    .package = "httr2"
  )

  web_url <- "https://example.sharepoint.com/sites/test/"
  out <- sp_web_rest_request(
    NULL,
    web_url = web_url,
    path = "web/lists(guid'abc')/fields",
    query = list(`$filter` = "Hidden eq false", `$select` = "InternalName")
  )

  expect_identical(out, list(value = list()))
  expect_identical(
    requested,
    paste0(
      "https://example.sharepoint.com/sites/test/_api/web/lists(guid'abc')/",
      "fields?$filter=Hidden%20eq%20false&$select=InternalName"
    )
  )

  # A query string already in `path` is extended with `&`
  sp_web_rest_request(
    NULL,
    web_url = web_url,
    path = "web/RecycleBin?$top=1",
    query = list(`$orderby` = "DeletedDate desc")
  )
  expect_match(requested, "?$top=1&$orderby=DeletedDate%20desc", fixed = TRUE)
})
