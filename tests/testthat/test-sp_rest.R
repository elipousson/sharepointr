test_that("sp_list_web_url() caches the site web URL by site ID", {
  n_calls <- 0

  local_mocked_bindings(
    call_graph_endpoint = function(token, operation, ...) {
      n_calls <<- n_calls + 1
      list(webUrl = "https://contoso.sharepoint.com/sites/test")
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
    "https://contoso.sharepoint.com/sites/test"
  )
  expect_identical(
    sp_list_web_url(sp_list),
    "https://contoso.sharepoint.com/sites/test"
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

  web_url <- "https://contoso.sharepoint.com/sites/test/"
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
      "https://contoso.sharepoint.com/sites/test/_api/web/lists(guid'abc')/",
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

test_that("sp_rest_field_type_facet() maps SharePoint field types", {
  expect_identical(
    sp_rest_field_type_facet(list(TypeAsString = "URL", DisplayFormat = 0L)),
    list(hyperlinkOrPicture = list(isPicture = FALSE))
  )
  expect_identical(
    sp_rest_field_type_facet(list(TypeAsString = "URL", DisplayFormat = 1L)),
    list(hyperlinkOrPicture = list(isPicture = TRUE))
  )
  expect_identical(
    names(sp_rest_field_type_facet(list(TypeAsString = "Thumbnail"))),
    "thumbnail"
  )
  expect_identical(
    sp_rest_field_type_facet(list(TypeAsString = "TaxonomyFieldTypeMulti")),
    list(term = list(allowMultipleValues = TRUE))
  )
  expect_null(sp_rest_field_type_facet(list(TypeAsString = "AllDayEvent")))
})

# Column metadata with typed, hyperlink, thumbnail, and calendar columns
untyped_meta <- list(
  list(id = "id-notes", name = "Notes", text = list()),
  list(id = "id-link", name = "Link"),
  list(id = "id-logo", name = "SiteLogo"),
  list(id = "id-allday", name = "fAllDayEvent")
)

rest_fields <- list(
  value = list(
    list(InternalName = "Notes", TypeAsString = "Text"),
    list(InternalName = "Link", TypeAsString = "URL", DisplayFormat = 1L),
    list(InternalName = "SiteLogo", TypeAsString = "Thumbnail"),
    list(InternalName = "fAllDayEvent", TypeAsString = "AllDayEvent")
  )
)

test_that("fill_sp_list_column_types() fills types with one REST request", {
  requests <- list()
  local_mocked_bindings(
    sp_list_rest_request = function(sp_list, path, query = NULL, ...) {
      requests[[length(requests) + 1]] <<- list(path = path, query = query)
      rest_fields
    }
  )
  sp_list <- new_fake_ms_list("fill-types")

  meta <- fill_sp_list_column_types(untyped_meta, sp_list)

  expect_length(requests, 1)
  expect_identical(requests[[1]]$path, "fields")
  expect_match(requests[[1]]$query[["$select"]], "TypeAsString")
  expect_identical(meta[[1]], untyped_meta[[1]])
  expect_identical(meta[[2]]$hyperlinkOrPicture, list(isPicture = TRUE))
  expect_true(has_name(meta[[3]], "thumbnail"))
  expect_null(column_type_key(meta[[4]]))
  expect_identical(meta[[4]]$sp_field_type, "AllDayEvent")

  # No request without untyped columns, with `rest_types = FALSE`, for column
  # metadata without a list, or if no untyped column is in `names`
  fill_sp_list_column_types(untyped_meta[1], sp_list)
  fill_sp_list_column_types(untyped_meta, sp_list, rest_types = FALSE)
  fill_sp_list_column_types(untyped_meta, list())
  fill_sp_list_column_types(untyped_meta, sp_list, names = "Notes")
  expect_length(requests, 1)
})

test_that("fill_sp_list_column_types() warns once per site if REST fails", {
  local_mocked_bindings(
    sp_list_rest_request = function(...) cli::cli_abort("No REST token.")
  )
  sp_list <- new_fake_ms_list("fill-types-fails")

  expect_warning(
    meta <- fill_sp_list_column_types(untyped_meta, sp_list),
    "Can't get the column type of 3 columns"
  )
  expect_identical(meta, untyped_meta)

  expect_no_warning(fill_sp_list_column_types(untyped_meta, sp_list))
  expect_warning(
    fill_sp_list_column_types(untyped_meta, new_fake_ms_list("other-site")),
    "rest_types = FALSE"
  )
})

test_that("fill_sp_list_column_types() reads types from Graph with the header", {
  rest_requests <- 0
  local_mocked_bindings(
    sp_list_rest_request = function(...) {
      rest_requests <<- rest_requests + 1
      rest_fields
    }
  )

  graph_args <- NULL
  graph_cols <- list(
    value = list(
      list(name = "Notes", text = list()),
      list(name = "Link", hyperlinkOrPicture = list(isPicture = FALSE)),
      list(name = "SiteLogo", thumbnail = list())
    )
  )
  sp_list <- new_fake_ms_list(
    "fill-types-graph",
    do_operation = function(op, ...) {
      graph_args <<- list(op = op, ...)
      graph_cols
    }
  )

  meta <- fill_sp_list_column_types(untyped_meta[1:3], sp_list)

  # The Graph request sends the Prefer header
  expect_identical(graph_args$op, "columns")
  expect_identical(
    graph_args[[2]]$headers[["Prefer"]],
    "apiversion=2.1"
  )
  expect_identical(meta[[2]]$hyperlinkOrPicture, list(isPicture = FALSE))
  expect_null(meta[[2]]$sp_type_source)
  expect_true(has_name(meta[[3]], "thumbnail"))
  expect_identical(rest_requests, 0)

  # The REST API is used for columns Graph doesn't type
  meta <- fill_sp_list_column_types(untyped_meta, sp_list)
  expect_identical(rest_requests, 1)
  expect_identical(meta[[4]]$sp_field_type, "AllDayEvent")

  # ...unless rest_types = FALSE
  fill_sp_list_column_types(untyped_meta, sp_list, rest_types = FALSE)
  expect_identical(rest_requests, 1)

  # A failed Graph request falls back to the REST API without a warning
  sp_list$do_operation <- function(...) cli::cli_abort("Bad request.")
  expect_no_warning(meta <- fill_sp_list_column_types(untyped_meta, sp_list))
  expect_identical(rest_requests, 2)
  expect_identical(meta[[2]]$sp_type_source, "rest")
})

test_that("sp_rest_token() caches tokens by login", {
  withr::defer(rm(list = ls(sp_rest_tokens), envir = sp_rest_tokens))
  rm(list = ls(sp_rest_tokens), envir = sp_rest_tokens)

  n_requests <- 0
  local_mocked_bindings(
    req_perform = function(req, ...) {
      n_requests <<- n_requests + 1
      httr2::response(
        status_code = 200,
        headers = list(`Content-Type` = "application/json"),
        body = charToRaw(sprintf(
          "{\"access_token\": \"access-%s\", \"expires_in\": 3600}",
          n_requests
        ))
      )
    },
    .package = "httr2"
  )

  login <- function(refresh_token) {
    list(
      token = list(
        version = 2L,
        tenant = "tenant",
        client = list(client_id = "app"),
        credentials = list(refresh_token = refresh_token)
      )
    )
  }
  host <- "https://contoso.sharepoint.com"

  expect_identical(sp_rest_token(login("user-a"), host), "access-1")
  expect_identical(sp_rest_token(login("user-a"), host), "access-1")
  expect_identical(sp_rest_token(login("user-b"), host), "access-2")
  expect_identical(n_requests, 2)

  # A login without a refresh token (e.g. app credentials) doesn't reuse a
  # cached token
  expect_error(
    sp_rest_token(login(NULL), host),
    "delegated"
  )
})
