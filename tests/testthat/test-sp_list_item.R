test_that(".sp_dttm_to_graph() formats POSIXct as UTC strings and Date as dates", {
  x <- as.POSIXct(1659276319, origin = "1970-01-01", tz = "UTC")

  withr::with_envvar(
    c(TZ = "America/New_York"),
    {
      expect_identical(.sp_dttm_to_graph(x), "2022-07-31T14:05:19Z")
      expect_identical(
        .sp_dttm_to_graph(as.Date("2026-08-05")),
        "2026-08-05"
      )
    }
  )

  withr::with_envvar(
    c(TZ = "UTC"),
    {
      expect_identical(.sp_dttm_to_graph(x), "2022-07-31T14:05:19Z")
      expect_identical(
        .sp_dttm_to_graph(as.Date("2026-08-05")),
        "2026-08-05"
      )
    }
  )

  # Non-date values are returned unmodified
  expect_identical(.sp_dttm_to_graph("Choice 1"), "Choice 1")
  expect_identical(.sp_dttm_to_graph(42), 42)
})

test_that("append_field_odata_types() annotates multi-value fields from list-column rows", {
  data <- tibble::tibble(
    id = c("1", "2", "3"),
    Title = c("A", "B", "C"),
    Choices = list(c("Choice 1", "Choice 2"), "Choice 3", character(0))
  )

  # Build the request body the same way as update_sp_list_item() and
  # AzureGraph::call_graph_url()
  as_body_json <- function(i, multi_fields = NULL) {
    fields <- as.list(vctrs::vec_slice(data, i))
    fields[["id"]] <- NULL
    fields <- unwrap_list_fields(fields)
    fields <- append_field_odata_types(fields, multi_fields = multi_fields)
    as.character(jsonlite::toJSON(list(fields = fields), auto_unbox = TRUE))
  }

  # List-column values are unwrapped so they aren't sent as nested arrays
  expect_identical(
    as_body_json(1),
    '{"fields":{"Title":"A","Choices":["Choice 1","Choice 2"],"Choices@odata.type":"Collection(Edm.String)"}}'
  )

  # Single values are only sent as a Collection for known multi-value fields
  expect_identical(
    as_body_json(2),
    '{"fields":{"Title":"B","Choices":"Choice 3"}}'
  )
  expect_identical(
    as_body_json(2, multi_fields = "Choices"),
    '{"fields":{"Title":"B","Choices":["Choice 3"],"Choices@odata.type":"Collection(Edm.String)"}}'
  )

  # Empty selections are sent as an empty Collection
  expect_identical(
    as_body_json(3, multi_fields = "Choices"),
    '{"fields":{"Title":"C","Choices":[],"Choices@odata.type":"Collection(Edm.String)"}}'
  )

  # NA values for a multi-value field are replaced with an empty Collection
  expect_identical(
    append_field_odata_types(list(Choices = NA), multi_fields = "Choices"),
    list(Choices = list(), `Choices@odata.type` = "Collection(Edm.String)")
  )

  # Fields without multiple values are returned unmodified
  expect_identical(
    append_field_odata_types(list(Title = "A", Number = 1)),
    list(Title = "A", Number = 1)
  )

  # Multi-value lookup ID fields use Int32 Collections even if the ID values
  # are strings
  expect_identical(
    append_field_odata_types(list(LookupLookupId = c(1, 2))),
    list(
      LookupLookupId = list(1L, 2L),
      `LookupLookupId@odata.type` = "Collection(Edm.Int32)"
    )
  )
  expect_identical(
    append_field_odata_types(
      list(PersonLookupId = "7"),
      multi_fields = "PersonLookupId"
    ),
    list(
      PersonLookupId = list(7L),
      `PersonLookupId@odata.type` = "Collection(Edm.Int32)"
    )
  )
  expect_identical(
    append_field_odata_types(
      list(PersonLookupId = NA),
      multi_fields = "PersonLookupId"
    ),
    list(
      PersonLookupId = list(),
      `PersonLookupId@odata.type` = "Collection(Edm.Int32)"
    )
  )
  expect_error(
    append_field_odata_types(list(PersonLookupId = c("7", "a@example.com"))),
    "must be whole numbers"
  )
})

test_that("unwrap_list_fields() and coerce = 'geometry' prepare list item fields", {
  expect_identical(
    unwrap_list_fields(list(Title = "A", Choices = list(c("B", "C")))),
    list(Title = "A", Choices = c("B", "C"))
  )

  skip_if_not_installed("sf")

  data <- sf::st_sf(
    id = "1",
    Choices = I(list(c("B", "C"))),
    geometry = sf::st_sfc(sf::st_point(c(1, 2)))
  )

  # Geometry is an error unless coerce = "geometry"
  expect_error(coerce_sp_list_values(data), "geometry")

  # sf data frames have the geometry column converted to WKT
  wkt_data <- coerce_sp_list_values(data, coerce = "geometry")
  expect_false(inherits(wkt_data, "sf"))
  expect_identical(wkt_data[["geometry"]], "POINT (1 2)")

  # sfc list elements are converted to WKT instead of being unwrapped
  fields <- as.list(sf::st_drop_geometry(data))
  fields[["geometry"]] <- data[["geometry"]]
  fields <- unwrap_list_fields(
    coerce_sp_list_values(fields, coerce = "geometry")
  )

  expect_identical(fields[["geometry"]], "POINT (1 2)")
  expect_identical(fields[["Choices"]], c("B", "C"))
})

test_that("prep_sp_list_item_na_fields() drops NA and empty fields", {
  expect_identical(
    prep_sp_list_item_na_fields(
      list(
        id = "1",
        Title = NA,
        Empty = character(0),
        AllNA = c(NA, NA),
        Null = NULL,
        Choices = c("A", NA)
      )
    ),
    list(id = "1", Choices = c("A", NA))
  )

  # Items with no fields left after dropping NA and empty values aren't updated
  expect_message(
    update_sp_list_item(
      .data = tibble::tibble(id = "1", Choices = list(character(0))),
      list_name = "unused"
    ),
    "empty after dropping"
  )
})

test_that("is_list_of_records() and as_sp_item_ids() handle list of records inputs", {
  records <- list(
    list(id = "1", Title = "A"),
    list(id = "2", Choices = c("B", "C"))
  )

  expect_true(is_list_of_records(records))
  expect_false(is_list_of_records(list(id = "1", Title = "A")))
  expect_false(is_list_of_records(set_names(records, c("1", "2"))))
  expect_false(is_list_of_records(data.frame(id = "1")))
  expect_false(is_list_of_records(list(list("1", "A"))))

  expect_identical(as_sp_item_ids(records), c("1", "2"))
  expect_error(
    as_sp_item_ids(list(list(id = "1"), list(Title = "B"), list(id = NA))),
    "Items with a missing or invalid .*id.* value: 2 and 3"
  )
})

test_that("as_list_of_records() wraps a single record or unnames a list of records", {
  record <- list(id = "1", Title = "A", Choices = c("B", "C"))
  records <- list(list(id = "1"), list(id = "2", Title = "B"))

  expect_identical(as_list_of_records(record), list(record))
  expect_identical(as_list_of_records(set_names(records, c("a", "b"))), records)
  expect_identical(as_list_of_records(records), records)
  expect_identical(
    as_list_of_records(list(item_id = "1"), .id = "item_id"),
    list(list(item_id = "1"))
  )

  # Other named lists are returned unmodified
  columns <- list(id = c("1", "2"), Title = c("A", "B"))
  expect_identical(as_list_of_records(columns), columns)
  expect_identical(as_list_of_records(list(Title = "A")), list(Title = "A"))
  expect_identical(as_list_of_records(c("1", "2")), c("1", "2"))
})

test_that(".sp_extract_list_values() keeps items after an empty first page", {
  # Simplified pages of list items: an id column and a fields data frame column
  item_page <- function(ids) {
    page <- data.frame(id = ids)
    page$fields <- data.frame(ProgramVersion = rep("v2", length(ids)))
    page
  }

  pages <- list(
    page2 = list(value = list(), `@odata.nextLink` = "page3"),
    page3 = list(value = item_page(c("1", "2")), `@odata.nextLink` = "page4"),
    page4 = list(value = item_page("3"))
  )

  local_mocked_bindings(
    call_graph_url = function(token, url, ..., simplify = FALSE) {
      pages[[url]]
    },
    .package = "AzureGraph"
  )

  # Filtered queries on a large list can return empty pages first, which
  # AzureGraph parses as list() instead of a data frame
  new_pager <- function() {
    AzureGraph::ms_graph_pager$new(
      token = NULL,
      first_page = list(value = list(), `@odata.nextLink` = "page2")
    )
  }

  values <- .sp_extract_list_values(new_pager(), n = Inf)
  expect_s3_class(values, "data.frame")
  expect_identical(values$id, c("1", "2", "3"))
  expect_identical(values$fields$ProgramVersion, rep("v2", 3))

  expect_identical(.sp_extract_list_values(new_pager(), n = 2)$id, c("1", "2"))

  pages$page3 <- list(value = list())
  expect_null(.sp_extract_list_values(new_pager(), n = Inf))
})

test_that("update_sp_list_items() updates items from a data frame or a list of records", {
  col_metadata <- list(
    list(name = "Title", text = list(allowMultipleLines = FALSE)),
    list(name = "Choices", choice = list(displayAs = "checkBoxes")),
    list(name = "Modified", readOnly = TRUE, dateTime = list())
  )

  n_metadata_calls <- 0

  local_mocked_bindings(
    !!!mock_sp_fn(get_sp_list_metadata = function(..., as_data_frame = TRUE) {
      n_metadata_calls <<- n_metadata_calls + 1
      col_metadata
    })
  )

  # Minimal stand-in for a Microsoft365R::ms_list that records update calls
  updates <- new.env()
  updates$calls <- list()
  sp_list <- new_fake_ms_list(properties = NULL)
  sp_list$do_operation <- function(op, body, encode, http_verb) {
    expect_identical(http_verb, "PATCH")
    updates$calls[[sub("^items/", "", op)]] <- body[["fields"]]
  }
  local_batch_with_do_operation(sp_list)

  records <- list(
    list(id = "1", Title = "A", Other = "dropped", Modified = "dropped"),
    list(id = "2", Choices = c("B", "C")),
    list(id = "3", Choices = "D")
  )

  expect_message(
    update_sp_list_items(records, sp_list = sp_list, .progress = FALSE),
    "Other"
  )

  # List metadata is only requested once (for both validation and multi-value
  # fields), not for each item
  expect_identical(n_metadata_calls, 1)

  # Fields missing from a record are not sent
  expect_identical(updates$calls[["1"]], list(Title = "A"))
  expect_identical(
    updates$calls[["2"]],
    list(
      Choices = list("B", "C"),
      `Choices@odata.type` = "Collection(Edm.String)"
    )
  )
  expect_identical(
    updates$calls[["3"]],
    list(
      Choices = list("D"),
      `Choices@odata.type` = "Collection(Edm.String)"
    )
  )

  updates$calls <- list()

  data <- tibble::tibble(
    id = c("1", "2"),
    Title = c("A", NA),
    Choices = list(character(0), c("B", "C"))
  )

  update_sp_list_items(data, sp_list = sp_list, .progress = FALSE)

  # NA and empty values are dropped with the default `na_fields = "drop"`
  expect_identical(updates$calls[["1"]], list(Title = "A"))
  expect_identical(
    updates$calls[["2"]],
    list(
      Choices = list("B", "C"),
      `Choices@odata.type` = "Collection(Edm.String)"
    )
  )

  updates$calls <- list()

  # A single named list record updates one item with all of its fields
  record <- list(id = "1", Title = "A", Choices = "B")
  expect_identical(
    update_sp_list_items(record, sp_list = sp_list, .progress = FALSE),
    record
  )
  expect_identical(
    updates$calls[["1"]],
    list(
      Title = "A",
      Choices = list("B"),
      `Choices@odata.type` = "Collection(Edm.String)"
    )
  )

  updates$calls <- list()

  update_sp_list_items(
    list(a = list(id = "1", Title = "A"), b = list(id = "2", Title = "B")),
    sp_list = sp_list,
    .progress = FALSE
  )
  expect_identical(names(updates$calls), c("1", "2"))

  expect_error(
    update_sp_list_items(list(Title = "A"), sp_list = sp_list),
    "must be a data frame, a named list for a single item"
  )
  expect_error(
    update_sp_list_items(
      list(id = c("1", "2"), Title = c("A", "B")),
      sp_list = sp_list
    ),
    "must be a data frame, a named list for a single item"
  )
  expect_error(
    update_sp_list_items(data.frame(Title = "A"), sp_list = sp_list),
    "must have a column named"
  )
})

test_that("create_sp_list_items() creates items with multi-value fields", {
  col_metadata <- list(
    list(name = "Title", text = list(allowMultipleLines = FALSE)),
    list(name = "Choices", choice = list(displayAs = "checkBoxes")),
    list(name = "Modified", readOnly = TRUE, dateTime = list())
  )

  n_metadata_calls <- 0

  local_mocked_bindings(
    !!!mock_sp_fn(get_sp_list_metadata = function(..., as_data_frame = TRUE) {
      n_metadata_calls <<- n_metadata_calls + 1
      col_metadata
    })
  )

  # Minimal stand-in for a Microsoft365R::ms_list that records create calls
  creates <- new.env()
  creates$bodies <- list()
  sp_list <- new_fake_ms_list(properties = NULL)
  sp_list$do_operation <- function(op, body, http_verb) {
    creates$bodies <- c(creates$bodies, list(body))
  }
  local_batch_with_do_operation(sp_list)

  data <- tibble::tibble(
    Title = c("A", "B"),
    Choices = list(c("C", "D"), "E"),
    Modified = c("dropped", "dropped")
  )

  expect_message(
    create_sp_list_items(data, sp_list = sp_list, .progress = FALSE),
    "Modified"
  )

  # List metadata is only requested once (for both validation and multi-value
  # fields)
  expect_identical(n_metadata_calls, 1)

  expect_identical(
    creates$bodies,
    list(
      list(
        fields = list(
          Title = "A",
          Choices = list("C", "D"),
          `Choices@odata.type` = "Collection(Edm.String)"
        )
      ),
      list(
        fields = list(
          Title = "B",
          Choices = list("E"),
          `Choices@odata.type` = "Collection(Edm.String)"
        )
      )
    )
  )
})

test_that("delete_sp_list_items() accepts ids, a data frame, or a list of records", {
  # Minimal stand-in for a Microsoft365R::ms_list that records delete calls
  deletes <- new.env()
  deletes$ops <- character(0)
  sp_list <- new_fake_ms_list(properties = NULL)
  sp_list$do_operation <- function(op, http_verb) {
    deletes$ops <- c(deletes$ops, paste(http_verb, op))
  }
  local_batch_with_do_operation(sp_list)

  expected_ops <- c("DELETE items/1", "DELETE items/2")

  delete_ids <- function(item_id) {
    deletes$ops <- character(0)
    delete_sp_list_items(
      item_id,
      sp_list = sp_list,
      confirm = FALSE,
      .progress = FALSE
    )
    deletes$ops
  }

  expect_identical(delete_ids(c("1", "2")), expected_ops)
  expect_identical(
    delete_ids(data.frame(id = c("1", "2"), Title = c("A", "B"))),
    expected_ops
  )
  expect_identical(
    delete_ids(list(list(id = "1", Title = "A"), list(id = "2"))),
    expected_ops
  )

  expect_identical(
    delete_ids(list(a = list(id = "1"), b = list(id = "2"))),
    expected_ops
  )
  expect_identical(delete_ids(list("1", "2")), expected_ops)

  # A single record deletes one item (not one item per element)
  expect_identical(
    delete_ids(list(id = "1", Title = "A")),
    "DELETE items/1"
  )

  expect_error(
    delete_ids(list(list(id = "1"), list(Title = "B"))),
    "Item with a missing or invalid .*id.* value: 2"
  )
  expect_error(
    delete_ids(list(Title = "A", Status = "B")),
    "a named list for a single item"
  )
  expect_error(
    delete_ids(list(id = c("1", "2"))),
    "a named list for a single item"
  )

  # Alternate id column or element names are supported with `.id`
  delete_item_ids <- function(item_id) {
    deletes$ops <- character(0)
    delete_sp_list_items(
      item_id,
      .id = "item_id",
      sp_list = sp_list,
      confirm = FALSE,
      .progress = FALSE
    )
    deletes$ops
  }

  expect_identical(
    delete_item_ids(data.frame(item_id = c("1", "2"))),
    expected_ops
  )
  expect_identical(
    delete_item_ids(list(list(item_id = "1"), list(item_id = "2"))),
    expected_ops
  )
  expect_error(
    delete_item_ids(data.frame(id = c("1", "2"))),
    "must have a column named"
  )
})

test_that("delete_sp_list_item() gets the item id from a data frame first", {
  local_mocked_bindings(
    get_sp_list_item = function(id, ...) {
      # Minimal stand-in for a Microsoft365R::ms_list_item
      sp_list_item <- structure(
        new.env(),
        class = c("ms_list_item", "ms_object")
      )
      sp_list_item$id <- id
      sp_list_item$do_operation <- function(http_verb) {
        paste(http_verb, sp_list_item$id)
      }
      sp_list_item
    }
  )

  expect_identical(
    delete_sp_list_item(
      data.frame(id = "1", Title = "A"),
      sp_list = "unused",
      confirm = FALSE
    ),
    "DELETE 1"
  )

  # Alternate id column names are supported with `.id`
  expect_identical(
    delete_sp_list_item(
      data.frame(item_id = "2", Title = "B"),
      .id = "item_id",
      sp_list = "unused",
      confirm = FALSE
    ),
    "DELETE 2"
  )
  expect_error(
    delete_sp_list_item(
      data.frame(Title = "B"),
      sp_list = "unused",
      confirm = FALSE
    ),
    "must have a column named"
  )
})

# Minimal stand-in for a Microsoft365R::ms_list that records item requests
local_fake_item_list <- function(env = parent.frame()) {
  requests <- new.env()
  requests$updates <- list()
  requests$creates <- list()
  requests$deletes <- character(0)
  requests$n_get_list <- 0
  requests$n_metadata <- 0
  requests$prefer <- character(0)
  requests$col_metadata <- list(
    list(name = "Title", text = list()),
    list(name = "Choices", choice = list(displayAs = "checkBoxes"))
  )

  sp_list <- new_fake_ms_list(properties = NULL)
  sp_list$do_operation <- function(
    op,
    ...,
    body = NULL,
    encode = NULL,
    http_verb = "GET"
  ) {
    if (http_verb != "DELETE") {
      requests$prefer <- c(requests$prefer, fake_prefer_header(...))
    }

    if (http_verb == "DELETE") {
      requests$deletes <- c(requests$deletes, op)
    } else if (http_verb == "PATCH") {
      requests$updates <- c(
        requests$updates,
        list(list(id = sub("^items/", "", op), fields = body[["fields"]]))
      )
    } else {
      requests$creates <- c(requests$creates, list(body[["fields"]]))
    }
  }

  local_mocked_bindings(
    !!!mock_sp_fn(get_sp_list = function(...) {
      requests$n_get_list <- requests$n_get_list + 1
      sp_list
    }),
    !!!mock_sp_fn(get_sp_list_metadata = function(...) {
      requests$n_metadata <- requests$n_metadata + 1
      requests$col_metadata
    }),
    .env = env
  )

  local_batch_with_do_operation(sp_list, env = env)

  requests$sp_list <- sp_list
  requests
}

test_that("as_sp_item_ids() validates and returns character item ids", {
  expect_identical(as_sp_item_ids(c(1, 2)), c("1", "2"))
  expect_identical(as_sp_item_ids(1e6), "1000000")
  expect_identical(as_sp_item_ids(data.frame(id = 3:4)), c("3", "4"))
  expect_identical(as_sp_item_ids(list(id = "5", Title = "A")), "5")
  expect_identical(as_sp_item_ids(list("6", 7L)), c("6", "7"))

  expect_error(as_sp_item_ids(c("1", NA)), "Item with a missing or invalid")
  expect_error(as_sp_item_ids(data.frame(id = c(1, NA))), "value: 2")
  expect_error(as_sp_item_ids(c(1.5, 2)), "value: 1")
  expect_error(as_sp_item_ids(""), "value: 1")
  expect_error(
    as_sp_item_ids(list(list(id = TRUE), list(id = c("1", "2")))),
    "value: 1 and 2"
  )
})

test_that("update_sp_list_items() checks item ids before updating any items", {
  requests <- local_fake_item_list()

  expect_error(
    update_sp_list_items(
      data.frame(id = c("1", NA), Title = c("A", "B")),
      sp_list = requests$sp_list,
      .progress = FALSE
    ),
    "value: 2"
  )
  expect_error(
    update_sp_list_items(
      list(list(id = 1.5, Title = "A")),
      sp_list = requests$sp_list,
      .progress = FALSE
    ),
    "value: 1"
  )

  expect_length(requests$updates, 0)
  expect_identical(requests$n_metadata, 0)

  # Numeric ids are sent as strings
  update_sp_list_items(
    data.frame(id = c(1, 2), Title = c("A", "B")),
    sp_list = requests$sp_list,
    .progress = FALSE
  )
  expect_identical(purrr::map_chr(requests$updates, "id"), c("1", "2"))
})

test_that("update_sp_list_items() and create_sp_list_items() return the input invisibly", {
  requests <- local_fake_item_list()
  data <- data.frame(id = "1", Title = "A", Other = "dropped")

  expect_invisible(
    out <- suppressMessages(
      update_sp_list_items(data, sp_list = requests$sp_list, .progress = FALSE)
    )
  )
  expect_identical(out, data)

  expect_invisible(
    out <- suppressMessages(
      create_sp_list_items(
        data[-1],
        sp_list = requests$sp_list,
        .progress = FALSE
      )
    )
  )
  expect_identical(out, data[-1])

  # Empty input is also returned invisibly
  empty <- data[0, ]
  expect_invisible(
    out <- suppressMessages(update_sp_list_items(
      empty,
      sp_list = requests$sp_list
    ))
  )
  expect_identical(out, empty)
  expect_invisible(
    out <- suppressMessages(create_sp_list_items(
      empty,
      sp_list = requests$sp_list
    ))
  )
  expect_identical(out, empty)
})

test_that("create_sp_list_items() creates items from a list of records", {
  requests <- local_fake_item_list()

  records <- list(
    list(Title = "A", Choices = c("C", "D"), Other = "dropped"),
    list(Title = "B")
  )

  expect_message(
    out <- create_sp_list_items(
      records,
      sp_list = requests$sp_list,
      .progress = FALSE
    ),
    "Other"
  )
  expect_identical(out, records)
  expect_identical(
    requests$creates,
    list(
      list(
        Title = "A",
        Choices = list("C", "D"),
        `Choices@odata.type` = "Collection(Edm.String)"
      ),
      list(Title = "B")
    )
  )

  # Invalid input errors before any API calls
  expect_error(
    create_sp_list_items(list(Title = "A"), list_name = "Test"),
    "Use `list\\(record\\)` for a single item"
  )
  expect_error(
    create_sp_list_items(records, list_name = "Test", create_list = TRUE),
    "must be a data frame when `create_list = TRUE`"
  )
  expect_identical(requests$n_get_list, 0)
})

test_that("update_sp_list_item() uses `.id` to check for empty data", {
  requests <- local_fake_item_list()

  expect_message(
    update_sp_list_item(
      .data = list(ID = "5", Title = NA),
      .id = "ID",
      sp_list = requests$sp_list,
      unmatched_fields = "keep"
    ),
    "empty after dropping"
  )

  # No fields at all
  expect_message(
    update_sp_list_item(item_id = "5", sp_list = requests$sp_list),
    "empty after dropping"
  )

  expect_length(requests$updates, 0)
})

test_that("delete_sp_list_item() and delete_sp_list_items() check arguments", {
  requests <- local_fake_item_list()

  expect_error(
    delete_sp_list_item(
      item_id = "1",
      sp_list = requests$sp_list,
      cofirm = FALSE
    ),
    "must be empty"
  )
  expect_error(
    delete_sp_list_item(
      data.frame(id = c("1", "2")),
      sp_list = requests$sp_list,
      confirm = FALSE
    ),
    "must be a single item id, not 2"
  )
  expect_error(
    delete_sp_list_items(
      "1",
      sp_list = requests$sp_list,
      filter = "fields/Title eq 'A'",
      confirm = FALSE
    ),
    "not both"
  )
  expect_error(
    delete_sp_list_items(
      c("1", NA),
      sp_list = requests$sp_list,
      confirm = FALSE,
      .progress = FALSE
    ),
    "value: 2"
  )

  expect_length(requests$deletes, 0)
})

test_that("match_sp_list_field_names() matches names to list fields", {
  values <- c("Title", "Status", "ContentType")

  expect_identical(
    match_sp_list_field_names(c("Title", "ProjectLookupId"), values),
    c(TRUE, TRUE)
  )
  expect_identical(match_sp_list_field_names(character(0), values), logical(0))

  expect_snapshot({
    match_sp_list_field_names(c("Title", "Other", "ContentType"), values)
    match_sp_list_field_names(c("Title", "Other"), values, what = "field")
  })
  expect_snapshot(
    match_sp_list_field_names("Other", values, what = "field"),
    error = TRUE
  )
  expect_snapshot(
    match_sp_list_field_names(c("Title", "Other"), values, strict = TRUE),
    error = TRUE
  )
})

test_that("update_sp_list_items() supports strict field matching", {
  requests <- local_fake_item_list()

  expect_error(
    update_sp_list_items(
      list(list(id = "1", Title = "A", Other = "B")),
      sp_list = requests$sp_list,
      unmatched_fields = "error",
      .progress = FALSE
    ),
    "All field names in `data` must match"
  )
  expect_error(
    update_sp_list_items(
      data.frame(id = "1", Title = "A", Other = "B"),
      sp_list = requests$sp_list,
      unmatched_fields = "error",
      .progress = FALSE
    ),
    "All column names in `data` must match"
  )

  expect_length(requests$updates, 0)
})

test_that("pull_sp_list_multi_cols() finds multi-value columns", {
  col_metadata <- list(
    list(name = "Title", text = list(allowMultipleLines = FALSE)),
    list(name = "Choice", choice = list(displayAs = "dropDownMenu")),
    list(name = "MultiChoice", choice = list(displayAs = "checkBoxes")),
    list(name = "Lookup", lookup = list(allowMultipleValues = TRUE)),
    list(name = "Person", personOrGroup = list(allowMultipleSelection = FALSE))
  )

  expect_identical(
    pull_sp_list_multi_cols(col_metadata = col_metadata),
    c("MultiChoice", "LookupLookupId")
  )

  expect_identical(
    pull_sp_list_multi_cols(col_metadata = col_metadata[1:2]),
    character(0)
  )
})

test_that("create_sp_list_item, update_sp_list_item, and delete_sp_list_item work", {
  sp_list <- local_test_list()

  marker <- sp_test_marker("single")

  create_sp_list_item(
    .sp_list = sp_list,
    Title = marker,
    Text = marker,
    Number = 42,
    SingleChoice = "Choice 1",
    MultipleChoice = c("Choice 1", "Choice 2"),
    Date = as.Date("2026-08-05")
  )

  created <- list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("fields/Text eq '", marker, "'")
  )

  expect_s3_class(created, "data.frame")
  expect_identical(nrow(created), 1L)

  item_id <- created[["id"]]

  expect_identical(created[["Number"]], 42)
  expect_identical(created[["SingleChoice"]], "Choice 1")
  expect_setequal(
    unlist(created[["MultipleChoice"]]),
    c("Choice 1", "Choice 2")
  )
  # SharePoint stores a date as midnight in the site's time zone, so Graph
  # returns a UTC time up to 14 hours from midnight UTC
  date <- as.POSIXct(created[["Date"]], format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  expect_lte(
    abs(difftime(date, as.POSIXct("2026-08-05", tz = "UTC"), units = "hours")),
    14
  )

  update_sp_list_item(
    item_id = item_id,
    .data = list(
      Number = 99,
      SingleChoice = "Choice 2"
    ),
    sp_list = sp_list
  )

  updated_item <- get_sp_list_item(item_id, sp_list = sp_list)

  expect_s3_class(updated_item, "ms_list_item")
  expect_identical(updated_item$properties$fields$Number, 99)
  expect_identical(updated_item$properties$fields$SingleChoice, "Choice 2")

  delete_sp_list_item(
    item_id = item_id,
    sp_list = sp_list,
    confirm = FALSE
  )

  expect_error(
    get_sp_list_item(item_id, sp_list = sp_list)
  )
})

test_that("create_sp_list_items and delete_sp_list_items work with multiple items", {
  sp_list <- local_test_list()

  marker <- sp_test_marker("multi")
  markers <- paste0(marker, "-", 1:2)

  data <- data.frame(
    Title = markers,
    Text = markers,
    Number = c(1, 2),
    SingleChoice = c("Choice 1", "Choice 2"),
    Date = c("2026-08-05T00:00:00Z", "2026-08-06T00:00:00Z")
  )

  create_sp_list_items(
    data = data,
    sp_list = sp_list,
    .progress = FALSE
  )

  created <- list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("startswith(fields/Text,'", marker, "')")
  )

  expect_s3_class(created, "data.frame")
  expect_identical(nrow(created), 2L)

  item_ids <- created[["id"]]

  expect_setequal(created[["Number"]], c(1, 2))

  delete_sp_list_items(
    item_id = item_ids,
    sp_list = sp_list,
    confirm = FALSE,
    .progress = FALSE
  )

  # TODO: This test fails because no results is returned as NULL instead of 0
  # rows
  # remaining <- list_sp_list_items(
  #   sp_list = sp_list,
  #   filter = paste0("startswith(fields/Text,'", marker, "')")
  # )

  # expect_identical(nrow(remaining), 0)
})

test_that("update_sp_list_items updates multiple items from a data frame", {
  sp_list <- local_test_list()

  marker <- sp_test_marker("update-multi")
  markers <- paste0(marker, "-", 1:2)

  data <- data.frame(
    Title = markers,
    Text = markers,
    Number = c(10, 20)
  )

  create_sp_list_items(
    data = data,
    sp_list = sp_list,
    .progress = FALSE
  )

  created <- list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("startswith(fields/Text,'", marker, "')")
  )

  expect_identical(nrow(created), 2L)

  item_ids <- created[["id"]]

  update_data <- data.frame(
    id = item_ids,
    Number = c(100, 200)
  )

  update_sp_list_items(
    data = update_data,
    sp_list = sp_list,
    .progress = FALSE
  )

  updated <- list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("startswith(fields/Text,'", marker, "')")
  )

  expect_setequal(updated[["Number"]], c(100, 200))

  delete_sp_list_items(
    item_id = item_ids,
    sp_list = sp_list,
    confirm = FALSE,
    .progress = FALSE
  )
})

test_that("sp_list_as_ptype_data_frame() builds a ptype for every list column", {
  col_metadata <- list(
    list(name = "ID", number = list()),
    list(name = "Title", text = list()),
    list(name = "Amount", currency = list()),
    list(name = "Done", boolean = list()),
    list(name = "Status", choice = list(choices = list("A", "B"))),
    list(
      name = "Tags",
      choice = list(choices = list("A", "B"), displayAs = "checkBoxes")
    ),
    list(name = "Due", dateTime = list(format = "dateOnly")),
    list(name = "Person", personOrGroup = list(allowMultipleSelection = FALSE)),
    list(name = "Related", lookup = list(allowMultipleValues = TRUE)),
    list(name = "Link", hyperlinkOrPicture = list()),
    list(name = "ItemChildCount", lookup = list())
  )

  ptype <- sp_list_as_ptype_data_frame(col_metadata = col_metadata)

  expect_identical(nrow(ptype), 0L)
  expect_named(
    ptype,
    c(
      "id",
      "Title",
      "Amount",
      "Done",
      "Status",
      "Tags",
      "Due",
      "PersonLookupId",
      "RelatedLookupId",
      "Link",
      "ItemChildCount"
    )
  )
  expect_identical(ptype[["Title"]], character())
  expect_identical(ptype[["Amount"]], double())
  expect_identical(ptype[["Done"]], logical())
  expect_identical(ptype[["Due"]], character())
  expect_identical(ptype[["PersonLookupId"]], character())
  expect_identical(ptype[["Tags"]], list())
  expect_identical(ptype[["RelatedLookupId"]], list())
  expect_s3_class(ptype[["id"]], "vctrs_unspecified")
  expect_s3_class(ptype[["Link"]], "vctrs_unspecified")
  expect_s3_class(ptype[["ItemChildCount"]], "vctrs_unspecified")

  # Blank columns are filled in list order and multi-value columns keep the
  # same type whether or not they have values
  fields <- data.frame(id = "1", Amount = 2L)
  fields[["Tags"]] <- list(c("A", "B"))
  fields[["Extra"]] <- "x"

  items <- vctrs::vec_rbind(ptype, fields)

  expect_named(items, c(names(ptype), "Extra"))
  expect_identical(items[["Amount"]], 2)
  expect_identical(items[["Title"]], NA_character_)
  expect_identical(items[["Tags"]], list(c("A", "B")))
  expect_identical(vctrs::vec_rbind(ptype, NULL)[["Tags"]], list())
})

test_that("sp_list_as_ptype_data_frame() matches select by raw or LookupId name", {
  col_metadata <- list(
    list(name = "ID", number = list()),
    list(name = "Title", text = list()),
    list(name = "Person", personOrGroup = list()),
    list(name = "Related", lookup = list())
  )

  # Raw names (as used by select_type = "editable") and LookupId names both
  # match; unknown names are left for the Graph API to handle
  ptype <- sp_list_as_ptype_data_frame(
    col_metadata = col_metadata,
    select = c("id", "Person", "RelatedLookupId", "Unknown")
  )

  expect_named(ptype, c("id", "PersonLookupId", "RelatedLookupId"))
})

test_that("list_sp_list_items() fetches column metadata once for select, formatting, and display names", {
  col_metadata <- list(
    list(name = "ID", displayName = "ID", readOnly = TRUE, number = list()),
    list(name = "Title", displayName = "Item Title", text = list()),
    list(
      name = "Due",
      displayName = "Due Date",
      dateTime = list(format = "dateOnly")
    ),
    list(
      name = "Modified",
      displayName = "Modified",
      readOnly = TRUE,
      dateTime = list(format = "dateTime")
    )
  )

  n_metadata_calls <- 0
  graph_expand <- NULL

  local_mocked_bindings(
    !!!mock_sp_fn(get_sp_list_metadata = function(..., as_data_frame = TRUE) {
      n_metadata_calls <<- n_metadata_calls + 1
      col_metadata
    }),
    .sp_extract_list_values = function(pager, ...) {
      fields <- data.frame(
        `@odata.etag` = "1",
        id = "1",
        Due = "2026-08-05T04:00:00Z",
        check.names = FALSE
      )
      values <- data.frame(id = "1")
      values[["fields"]] <- fields
      values
    }
  )

  sp_list <- structure(
    list(
      properties = list(id = "list", parentReference = list(siteId = "site")),
      do_operation = function(op, options, ...) {
        graph_expand <<- options[["expand"]]
        NULL
      },
      get_list_pager = function(...) NULL
    ),
    class = c("ms_list", "ms_object")
  )

  items <- list_sp_list_items(
    sp_list = sp_list,
    select_type = "editable",
    col_formatting = "date",
    display_nm = "label",
    tz = "America/New_York"
  )

  expect_identical(n_metadata_calls, 1)
  expect_identical(graph_expand, "fields(select=ID,Title,Due)")
  expect_named(items, c("id", "Title", "Due"))
  expect_equal(items[["Due"]], as.Date("2026-08-05"), ignore_attr = "label")
  expect_identical(attr(items[["Due"]], "label"), "Due Date")
  expect_identical(attr(items[["Title"]], "label"), "Item Title")
})

test_that("format_sp_list_date_cols() formats date and dateTime columns", {
  col_metadata <- list(
    list(name = "Title", text = list()),
    list(name = "Due", dateTime = list(format = "dateOnly")),
    list(name = "Start", dateTime = list(format = "dateTime")),
    list(name = "Missing", dateTime = list(format = "dateOnly"))
  )
  items <- data.frame(
    Title = "A",
    Due = "2026-08-05T04:00:00Z",
    Start = "2026-08-05T14:30:00Z"
  )

  formatted <- format_sp_list_date_cols(items, col_metadata, tz = "UTC")

  expect_identical(formatted[["Title"]], "A")
  expect_identical(formatted[["Due"]], as.Date("2026-08-05"))
  expect_identical(
    formatted[["Start"]],
    as.POSIXct("2026-08-05 14:30:00", tz = "UTC")
  )
  expect_named(formatted, names(items))
})

test_that("update_sp_list_item() sends one PATCH and gets column metadata once", {
  requests <- local_fake_item_list()

  update_sp_list_item(
    .data = list(id = "1", Title = "A", Other = "dropped", Choices = "B"),
    sp_list = requests$sp_list
  )

  # Used for both validating fields and finding multi-value fields
  expect_identical(requests$n_metadata, 1)
  expect_identical(
    requests$updates,
    list(list(
      id = "1",
      fields = list(
        Title = "A",
        Choices = list("B"),
        `Choices@odata.type` = "Collection(Edm.String)"
      )
    ))
  )

  # No metadata is needed if fields aren't checked or coerced and multi-value
  # fields are supplied
  update_sp_list_item(
    .data = list(id = "2", Title = "C"),
    sp_list = requests$sp_list,
    unmatched_fields = "keep",
    coerce = "asis",
    .multi_fields = character(0)
  )
  expect_identical(requests$n_metadata, 1)

  # A list item object is updated with a single PATCH (without getting the
  # item again)
  sp_list_item <- structure(new.env(), class = c("ms_list_item", "ms_object"))
  sp_list_item$properties <- list(id = "3")
  sp_list_item$do_operation <- function(
    op = "",
    ...,
    body = NULL,
    encode = NULL,
    http_verb = "GET"
  ) {
    requests$item_ops <- c(requests$item_ops, list(list(op, http_verb, body)))
  }

  expect_error(
    update_sp_list_item(
      .data = list(Title = "D"),
      sp_list = requests$sp_list,
      sp_list_item = sp_list_item
    ),
    "Exactly one of `sp_list` or `sp_list_item`"
  )

  local_mocked_bindings(sp_list_item_list = function(sp_list_item) {
    requests$sp_list
  })

  n_metadata <- requests$n_metadata
  update_sp_list_item(
    .data = list(Title = "D"),
    sp_list_item = sp_list_item,
    unmatched_fields = "keep",
    coerce = "asis",
    .multi_fields = character(0)
  )
  expect_identical(
    requests$item_ops,
    list(list("", "PATCH", list(fields = list(Title = "D"))))
  )
  # No metadata is requested if it isn't needed
  expect_identical(requests$n_metadata, n_metadata)

  # Otherwise the column definitions for the item's list are used to check
  # fields and coerce values
  requests$item_ops <- NULL
  update_sp_list_item(
    .data = list(Title = 4, Other = "dropped", Choices = "B"),
    sp_list_item = sp_list_item,
    .quiet = TRUE
  )
  expect_identical(requests$n_metadata, n_metadata + 1)
  expect_identical(
    requests$item_ops,
    list(list(
      "",
      "PATCH",
      list(
        fields = list(
          Title = "4",
          Choices = list("B"),
          `Choices@odata.type` = "Collection(Edm.String)"
        )
      )
    ))
  )
})

test_that("delete_sp_list_items() finds items with a filter without getting list metadata", {
  requests <- local_fake_item_list()
  sp_list <- requests$sp_list
  sp_list$properties <- list(
    id = "list",
    parentReference = list(siteId = "site")
  )
  sp_list$get_list_pager <- function(...) NULL

  # Accept the arguments used to list items (in addition to deletes)
  do_item_operation <- sp_list$do_operation
  sp_list$do_operation <- function(op, ..., http_verb = "GET") {
    if (http_verb == "DELETE") do_item_operation(op, http_verb = http_verb)
  }

  local_mocked_bindings(
    .sp_extract_list_values = function(pager, ...) {
      values <- data.frame(id = c("4", "5"))
      values[["fields"]] <- data.frame(
        `@odata.etag` = "1",
        id = c("4", "5"),
        check.names = FALSE
      )
      values
    }
  )

  delete_sp_list_items(
    sp_list = sp_list,
    filter = "fields/Title eq 'A'",
    confirm = FALSE,
    .progress = FALSE
  )

  expect_identical(requests$n_metadata, 0)
  expect_identical(requests$deletes, c("items/4", "items/5"))
})

test_that("bulk item functions send a request per item with `.batch = FALSE`", {
  requests <- local_fake_item_list()
  local_mocked_bindings(
    sp_graph_batch_requests = function(...) {
      stop("$batch requests shouldn't be used.")
    }
  )

  create_sp_list_items(
    list(list(Title = "A"), list(Title = "B")),
    sp_list = requests$sp_list,
    .batch = FALSE,
    .progress = FALSE
  )
  expect_identical(requests$creates, list(list(Title = "A"), list(Title = "B")))

  # The default can be set with an option
  withr::local_options(sharepointr.batch = FALSE)

  suppressMessages(update_sp_list_items(
    data.frame(id = c("1", "2"), Title = c("C", "D")),
    sp_list = requests$sp_list,
    .progress = FALSE
  ))
  expect_identical(purrr::map_chr(requests$updates, "id"), c("1", "2"))

  delete_sp_list_items(
    c("1", "2"),
    sp_list = requests$sp_list,
    confirm = FALSE,
    .progress = FALSE
  )
  expect_identical(requests$deletes, c("items/1", "items/2"))

  expect_error(
    create_sp_list_items(
      list(list(Title = "A")),
      sp_list = requests$sp_list,
      .batch = "yes"
    ),
    "must be `TRUE` or `FALSE`"
  )
})

test_that("update_sp_list_items() skips items without values with `.batch = TRUE`", {
  requests <- local_fake_item_list()

  expect_message(
    update_sp_list_items(
      data.frame(id = c("1", "2"), Title = c("A", NA)),
      sp_list = requests$sp_list,
      unmatched_fields = "keep",
      .progress = FALSE
    ),
    "1 item is empty after dropping"
  )
  expect_identical(
    requests$updates,
    list(list(id = "1", fields = list(Title = "A")))
  )
})

test_that("delete_sp_list_items() returns a status for each item with `.batch = TRUE`", {
  requests <- local_fake_item_list()

  resp <- delete_sp_list_items(
    c("1", "2"),
    sp_list = requests$sp_list,
    confirm = FALSE,
    .progress = FALSE
  )

  expect_identical(
    resp,
    list(structure(list(), status = 200L), structure(list(), status = 200L))
  )
})

coerce_test_metadata <- list(
  list(name = "Title", text = list(maxLength = 5), required = TRUE),
  list(
    name = "Status",
    choice = list(choices = c("A", "B"), allowTextEntry = FALSE)
  ),
  list(name = "Count", number = list(minimum = 0, maximum = 10)),
  list(name = "Cost", currency = list()),
  list(name = "Owner", personOrGroup = list()),
  list(name = "Done", boolean = list()),
  list(name = "Notes", text = list(), required = TRUE, defaultValue = list()),
  list(name = "Free", choice = list(choices = "A", allowTextEntry = TRUE)),
  list(name = "Locked", text = list(), required = TRUE, readOnly = TRUE)
)

test_that("sp_list_col_specs() describes list columns", {
  specs <- sp_list_col_specs(coerce_test_metadata)

  expect_identical(
    purrr::map_chr(specs, "kind"),
    c(
      Title = "character",
      Status = "character",
      Count = "double",
      Cost = "double",
      OwnerLookupId = "integer",
      Done = NA_character_,
      Notes = "character",
      Free = "character",
      Locked = "character"
    )
  )
  expect_identical(
    purrr::map_lgl(specs, "required"),
    c(
      Title = TRUE,
      Status = FALSE,
      Count = FALSE,
      Cost = FALSE,
      OwnerLookupId = FALSE,
      Done = FALSE,
      Notes = FALSE,
      Free = FALSE,
      Locked = FALSE
    )
  )
  expect_identical(specs[["Title"]][["max_length"]], 5)
  expect_identical(specs[["Count"]][["max"]], 10)
  expect_identical(specs[["Status"]][["choices"]], c("A", "B"))
  expect_null(specs[["Free"]][["choices"]])

  # SharePoint limits single line text to 255 characters
  specs <- sp_list_col_specs(list(
    list(name = "Short", text = list(maxLength = 5)),
    list(name = "Long", text = list(allowMultipleLines = TRUE)),
    list(name = "Pick", choice = list(choices = "A"))
  ))

  expect_identical(specs$Short$text_limit, 255L)
  expect_null(specs$Long$text_limit)
  expect_null(specs$Pick$text_limit)
})

test_that("coerce_sp_list_values() converts data frames and records", {
  specs <- sp_list_col_specs(coerce_test_metadata)

  data <- data.frame(
    Title = c(1162, 100000.5, NA),
    Status = factor(c("A", "B", "A")),
    Count = c("1", "2.5", NA),
    OwnerLookupId = c("3", "4", NA),
    Done = c(TRUE, FALSE, NA)
  )

  out <- coerce_sp_list_values(data, specs = specs)
  expect_identical(out[["Title"]], c("1162", "100000.5", NA))
  expect_identical(out[["Status"]], c("A", "B", "A"))
  expect_identical(out[["Count"]], c(1, 2.5, NA))
  expect_identical(out[["OwnerLookupId"]], c(3L, 4L, NA))
  expect_identical(out[["Done"]], data[["Done"]])

  # Records (named lists) use the same code
  record <- coerce_sp_list_values(
    list(Title = 7, Count = "8", Other = 9),
    specs = specs
  )
  expect_identical(record, list(Title = "7", Count = 8, Other = 9))

  # Values are unchanged with `coerce = "asis"`
  expect_identical(
    coerce_sp_list_values(data, specs = specs, coerce = "asis"),
    data
  )

  # Values that can't be converted are kept with a warning
  expect_warning(
    out <- coerce_sp_list_values(
      list(Count = c("1", "twelve"), OwnerLookupId = 1.5, Title = 1),
      specs = specs
    ),
    "Count"
  )
  expect_identical(
    out,
    list(Count = c("1", "twelve"), OwnerLookupId = 1.5, Title = "1")
  )

  # Multi-select values in a list-column are converted element by element
  data <- data.frame(Id = 1:3)
  data[["Status"]] <- list(c(1, 2), character(0), NA)
  out <- coerce_sp_list_values(data, specs = specs)
  expect_identical(out[["Status"]], list(c("1", "2"), character(0), NA))

  # NULL values aren't conversion failures
  expect_no_warning(
    out <- coerce_sp_list_values(
      list(Title = NULL, Status = list(NULL)),
      specs = specs
    )
  )
  expect_identical(out, list(Title = NULL, Status = list(NULL)))
})

test_that("check_fields and strict are soft deprecated for unmatched_fields", {
  requests <- local_fake_item_list()

  # A deprecated argument can't be combined with `unmatched_fields`
  expect_error(
    suppressWarnings(update_sp_list_items(
      data.frame(id = "1", Title = "A"),
      sp_list = requests$sp_list,
      unmatched_fields = "drop",
      check_fields = TRUE
    )),
    "Can't supply `unmatched_fields`"
  )
  expect_error(
    update_sp_list_items(
      data.frame(id = "1", Title = "A"),
      sp_list = requests$sp_list,
      unmatched_fields = "asis"
    ),
    "unmatched_fields"
  )

  # Deprecated arguments still work
  lifecycle::expect_deprecated(
    expect_error(
      update_sp_list_items(
        data.frame(id = "1", Title = "A", Other = "B"),
        sp_list = requests$sp_list,
        strict = TRUE,
        .progress = FALSE
      ),
      "All column names in `data` must match"
    ),
    "strict"
  )
  lifecycle::expect_deprecated(
    update_sp_list_item(
      .data = list(id = "5", Title = "A"),
      sp_list = requests$sp_list,
      check_fields = FALSE,
      coerce = "asis",
      .multi_fields = character(0),
      .quiet = TRUE
    ),
    "check_fields"
  )
})

test_that("check_sp_list_values() reports values that don't match the list", {
  specs <- sp_list_col_specs(coerce_test_metadata)
  data <- data.frame(
    Title = c("ok", "too long", NA),
    Status = c("A", "C", "B"),
    Count = c(1, 2, 11)
  )

  expect_identical(
    check_sp_list_values(data, specs, validate = "none"),
    data
  )

  expect_warning(
    check_sp_list_values(data, specs, validate = "warn"),
    "4 values in `data` don't match"
  )
  # SharePoint accepts these values, so they are a warning even with
  # validate = "error"
  expect_snapshot(check_sp_list_values(data, specs, validate = "error"))

  # Records and a single record use the same checks
  records <- list(
    list(Title = "ok", Status = "A"),
    list(Title = "toolong", Status = c("A", "C"))
  )
  expect_warning(
    check_sp_list_values(records, specs, "error", labels = c("a", "b")),
    "b, Title"
  )
  expect_warning(
    check_sp_list_values(list(Title = "ok", Count = -1), specs, "error"),
    "-1 is outside 0 to 10"
  )

  # A value over the 255 character limit is reported once (not also as over maxLength)
  expect_warning(
    check_sp_list_values(list(Title = strrep("x", 300)), specs, "warn"),
    "1 value in `data` doesn't match"
  )

  # Free text, read-only, and defaulted columns aren't checked
  expect_no_error(
    check_sp_list_values(
      list(Title = "ok", Free = "Z", Notes = NA, Locked = NA),
      specs,
      "error"
    )
  )
})

test_that("check_sp_list_values() checks required values for create and update", {
  specs <- sp_list_col_specs(coerce_test_metadata)

  # A required column that is absent or `NA` is always a warning for new items
  expect_warning(
    check_sp_list_values(list(Status = "A"), specs, "error"),
    "Title.*a value is required"
  )
  expect_warning(
    check_sp_list_values(list(Title = NA), specs, "error"),
    "a value is required"
  )

  # Values SharePoint rejects are still an error (after the warnings)
  expect_snapshot(
    check_sp_list_values(
      list(Status = "C", Notes = strrep("x", 300)),
      specs,
      "error"
    ),
    error = TRUE
  )

  # Updates leave absent fields unchanged and drop `NA` values by default
  expect_no_error(
    check_sp_list_values(
      list(Status = "A"),
      specs,
      "error",
      action = "update"
    )
  )
  expect_no_error(
    check_sp_list_values(
      list(Title = NA),
      specs,
      "error",
      action = "update"
    )
  )
  expect_warning(
    check_sp_list_values(
      list(Title = NA),
      specs,
      "error",
      action = "update",
      na_fields = "replace"
    ),
    "a value is required"
  )
})

test_that("as_graph_item_fields() converts hyperlink and geolocation values", {
  link <- list(Url = "https://example.com/", Description = NA)

  fields <- as_graph_item_fields(list(
    Title = "A",
    Link = link,
    Place = list(latitude = 39.2908, longitude = -76.6108),
    OwnerLookupId = 12L,
    `TeamLookupId` = c(1L, 2L)
  ))

  # A hyperlink value is sent as an object (not a Collection) and missing
  # elements are dropped
  expect_identical(fields[["Link"]], list(Url = "https://example.com/"))
  expect_false(has_name(fields, "Link@odata.type"))
  # The Graph API only accepts a geolocation value as well-known text
  expect_identical(fields[["Place"]], "POINT (-76.6108 39.2908)")
  # With the Prefer header, a single lookup ID is a string but multiple
  # lookup IDs are still integers
  expect_identical(fields[["OwnerLookupId"]], "12")
  expect_identical(fields[["TeamLookupId"]], list(1L, 2L))
  expect_true(sp_item_fields_need_prefer(fields))

  # Lookup IDs aren't changed if the header isn't needed
  plain <- as_graph_item_fields(list(Title = "A", OwnerLookupId = 12L))
  expect_identical(plain[["OwnerLookupId"]], 12L)
  expect_false(sp_item_fields_need_prefer(plain))

  # Values read with list_sp_list_items() are single row data frames
  read_back <- as_graph_item_fields(list(
    Link = data.frame(Description = "Example", Url = "https://example.com/"),
    Place = data.frame(latitude = 39.2908, longitude = -76.6108)
  ))
  expect_identical(
    read_back[["Link"]],
    list(Description = "Example", Url = "https://example.com/")
  )
  expect_identical(read_back[["Place"]], "POINT (-76.6108 39.2908)")

  # Well-known text points (e.g. from coerce = "geometry") need the header
  expect_true(sp_item_fields_need_prefer(list(Place = "POINT (1 2)")))
  expect_false(sp_item_fields_need_prefer(list(Notes = "A point (1 2)")))
})

test_that("list item functions send the Prefer header only for hyperlink and geolocation values", {
  requests <- local_fake_item_list()
  records <- list(
    list(Title = "A"),
    list(Title = "B", Link = list(Url = "https://example.com/"))
  )

  for (batch in c(TRUE, FALSE)) {
    requests$prefer <- character(0)
    create_sp_list_items(
      data = records,
      sp_list = requests$sp_list,
      unmatched_fields = "keep",
      .batch = batch
    )
    expect_identical(requests$prefer, c(NA, "apiversion=2.1"))

    requests$prefer <- character(0)
    update_sp_list_items(
      data = list(
        list(id = "1", Title = "A"),
        list(id = "2", Place = "POINT (-76.6 39.3)")
      ),
      sp_list = requests$sp_list,
      unmatched_fields = "keep",
      .batch = batch
    )
    expect_identical(requests$prefer, c(NA, "apiversion=2.1"))
  }

  expect_identical(
    requests$creates[[length(requests$creates)]][["Link"]],
    list(Url = "https://example.com/")
  )
})

test_that("sp_list_select_field_names() selects IDs for single value lookup columns", {
  col_metadata <- list(
    Title = list(name = "Title", text = list()),
    Owner = list(name = "Owner", personOrGroup = list()),
    Owners = list(
      name = "Owners",
      personOrGroup = list(allowMultipleSelection = TRUE)
    ),
    Ref = list(name = "Ref", lookup = list(listId = "l")),
    Refs = list(name = "Refs", lookup = list(allowMultipleValues = TRUE)),
    ItemChildCount = list(name = "ItemChildCount", lookup = list())
  )

  expect_identical(
    sp_list_select_field_names(col_metadata),
    c(
      "Title",
      "OwnerLookupId",
      "Owners",
      "RefLookupId",
      "Refs",
      "ItemChildCount"
    )
  )
})

test_that("fill_multi_lookup_ids() fills IDs from multiple value lookup records", {
  items <- data.frame(Title = c("A", "B", "C"))
  # Records as data frames (simplified) and as lists
  items$Owners <- list(
    data.frame(LookupId = 280L, LookupValue = "Person", Email = "p@x.com"),
    NULL,
    list(
      list(LookupId = 1L, LookupValue = "X"),
      list(LookupId = 2L, LookupValue = "Y")
    )
  )
  items$OwnersLookupId <- list(NULL, NULL, NULL)
  items$Tags <- list(c("a", "b"), NULL, "c")
  items$Refs <- list(NULL, data.frame(LookupId = 5L, LookupValue = "E"), NULL)

  filled <- fill_multi_lookup_ids(items)

  expect_identical(filled$OwnersLookupId, list(280L, NULL, c(1L, 2L)))
  # A missing ID column is added
  expect_identical(filled$RefsLookupId, list(NULL, 5L, NULL))
  # Other list-columns aren't changed
  expect_false(has_name(filled, "TagsLookupId"))
  expect_identical(filled$Tags, items$Tags)

  # Existing IDs aren't replaced
  items$OwnersLookupId <- list(9L, NULL, NULL)
  expect_identical(
    fill_multi_lookup_ids(items)$OwnersLookupId,
    list(9L, NULL, NULL)
  )
})

test_that("sp_text_length() counts UTF-16 code units", {
  expect_identical(
    sp_text_length(c("abc", "\u00e9\u00e9", "\U0001F600", NA, "")),
    c(3L, 2L, 2L, NA, 0L)
  )
})

test_that("coerce_sp_list_values() writes lookup and person columns as IDs", {
  specs <- sp_list_col_specs(coerce_test_metadata)
  rlang::reset_message_verbosity("sharepointr-lookup-rename-Owner")

  expect_message(
    coerced <- coerce_sp_list_values(
      data.frame(Title = "A", Owner = "12"),
      specs = specs
    ),
    "Using `OwnerLookupId` for `Owner`"
  )
  expect_identical(names(coerced), c("Title", "OwnerLookupId"))
  expect_identical(coerced$OwnerLookupId, 12L)

  # A single record, without a second message in the same session
  expect_no_message(
    record <- coerce_sp_list_values(list(Owner = 5), specs = specs)
  )
  expect_identical(record, list(OwnerLookupId = 5L))

  # Nothing is renamed if the LookupId field is supplied or coerce = "asis"
  both <- list(Owner = "Name", OwnerLookupId = 5L)
  expect_named(coerce_sp_list_values(both, specs = specs), names(both))
  expect_identical(
    coerce_sp_list_values(list(Owner = 5), specs = specs, coerce = "asis"),
    list(Owner = 5)
  )
})

test_that("validate = 'error' stops the list item functions before sending", {
  requests <- local_fake_item_list()
  too_long <- strrep("x", 300)

  for (batch in c(TRUE, FALSE)) {
    # A data frame and a list of records
    expect_error(
      create_sp_list_items(
        data.frame(Title = c("ok", too_long)),
        sp_list = requests$sp_list,
        validate = "error",
        .batch = batch
      ),
      "Row 2, Title: 300 characters"
    )
    expect_error(
      create_sp_list_items(
        list(list(Title = "ok"), list(Title = too_long)),
        sp_list = requests$sp_list,
        validate = "error",
        .batch = batch
      ),
      "Row 2, Title"
    )
    expect_error(
      update_sp_list_items(
        list(list(id = "1", Title = "ok"), list(id = "2", Title = too_long)),
        sp_list = requests$sp_list,
        validate = "error",
        .batch = batch
      ),
      "Item 2, Title"
    )
  }

  expect_error(
    update_sp_list_item(
      .data = list(id = "1", Title = too_long),
      sp_list = requests$sp_list,
      validate = "error"
    ),
    "SharePoint rejects more than 255"
  )
  expect_error(
    create_sp_list_item(
      .sp_list = requests$sp_list,
      .fields = list(Title = too_long),
      .validate = "error"
    ),
    "SharePoint rejects more than 255"
  )

  expect_error(
    update_sp_list_items(
      data.frame(id = "1", Title = "A"),
      sp_list = requests$sp_list,
      validate = "maybe"
    ),
    "validate"
  )

  expect_identical(requests$creates, list())
  expect_identical(requests$updates, list())

  # Values SharePoint accepts are sent with a warning
  requests$col_metadata[[2]]$choice$choices <- list("A", "B")
  expect_warning(
    create_sp_list_items(
      list(list(Title = "ok", Choices = "Not a choice")),
      sp_list = requests$sp_list,
      validate = "error"
    ),
    "is not a choice"
  )
  expect_length(requests$creates, 1)
})

# ---- Live: column values on the shared test list ----

# Get the lookup id of the signed in user (the author of a new item)
sp_test_user_lookup_id <- function(sp_list) {
  marker <- sp_test_marker("user")
  suppressMessages(create_sp_list_item(.sp_list = sp_list, Title = marker, Text = marker))
  items <- suppressMessages(list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("fields/Text eq '", marker, "'")
  ))
  as.integer(items[["AuthorLookupId"]][[1]])
}

test_that("list item functions write and read values for each column type", {
  sp_list <- local_test_list()
  me <- sp_test_user_lookup_id(sp_list)
  marker <- sp_test_marker("types")

  record <- function(label) {
    list(
      Title = label,
      Text = paste0(marker, "-", label),
      Number = 4,
      Amount = 12.5,
      MultipleChoice = c("Choice 1", "Choice 3"),
      Date = as.Date("2026-12-16"),
      Flag = TRUE,
      PersonLookupId = me,
      PeopleLookupId = c(me),
      Link = list(Url = "https://example.com/", Description = "Example"),
      Location = list(latitude = 39.2908, longitude = -76.6108)
    )
  }

  for (batch in c(TRUE, FALSE)) {
    suppressMessages(create_sp_list_items(
      list(record(paste0("batch-", batch))),
      sp_list = sp_list,
      .batch = batch
    ))
  }

  items <- suppressMessages(list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("startswith(fields/Text,'", marker, "')")
  ))

  expect_identical(nrow(items), 2L)
  expect_identical(items[["Number"]], c(4, 4))
  expect_identical(items[["Amount"]], c(12.5, 12.5))
  expect_true(all(items[["Flag"]]))
  expect_setequal(unlist(items[["MultipleChoice"]][[1]]), c("Choice 1", "Choice 3"))
  expect_identical(as.integer(items[["PersonLookupId"]]), c(me, me))
  expect_identical(lapply(items[["PeopleLookupId"]], as.integer), list(me, me))
  expect_identical(items[["Link"]][["Url"]], rep("https://example.com/", 2))
  expect_identical(items[["Link"]][["Description"]], rep("Example", 2))
  expect_equal(items[["Location"]][["latitude"]], rep(39.2908, 2))

  # Values read back can be written again, and a lookup can refer to an item
  # in the same list
  update <- data.frame(id = items[["id"]], Number = 9)
  update[["Link"]] <- items[["Link"]]
  update[["Location"]] <- items[["Location"]]
  update[["LookupLookupId"]] <- as.integer(items[["id"]][[1]])
  suppressMessages(update_sp_list_items(update, sp_list = sp_list))

  updated <- suppressMessages(list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("startswith(fields/Text,'", marker, "')")
  ))
  expect_identical(updated[["Number"]], c(9, 9))
  expect_identical(updated[["Link"]][["Url"]], rep("https://example.com/", 2))
  expect_identical(
    as.integer(updated[["LookupLookupId"]]),
    rep(as.integer(items[["id"]][[1]]), 2)
  )

  # A geometry column is written as a location with coerce = "geometry"
  skip_if_not_installed("sf")
  points <- sf::st_sf(
    Title = "sf",
    Text = paste0(marker, "-sf"),
    Location = sf::st_sfc(sf::st_point(c(-76.61, 39.29)), crs = 4326)
  )
  suppressMessages(create_sp_list_items(
    points,
    sp_list = sp_list,
    coerce = "geometry"
  ))
  sf_item <- suppressMessages(list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("fields/Text eq '", marker, "-sf'")
  ))
  expect_equal(sf_item[["Location"]][["longitude"]], -76.61)
})

test_that("coerce and validate work with SharePoint", {
  sp_list <- local_test_list()
  me <- sp_test_user_lookup_id(sp_list)
  marker <- sp_test_marker("coerce")

  # coerce = "basic" converts numbers to text, text to numbers, and factors to
  # text, and a person column supplied without the LookupId suffix is renamed
  data <- data.frame(
    Title = 1,
    Text = marker,
    Notes = 123,
    Number = "4",
    SingleChoice = factor("Choice 2"),
    Person = me
  )
  expect_no_error(suppressMessages(
    create_sp_list_items(data, sp_list = sp_list, validate = "error")
  ))

  items <- suppressMessages(list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("fields/Text eq '", marker, "'")
  ))
  expect_identical(items[["Title"]], "1")
  expect_identical(items[["Notes"]], "123")
  expect_identical(items[["Number"]], 4)
  expect_identical(items[["SingleChoice"]], "Choice 2")
  expect_identical(as.integer(items[["PersonLookupId"]]), me)

  # SharePoint accepts a value that isn't a choice, so it's a warning
  expect_warning(
    suppressMessages(create_sp_list_items(
      data.frame(Title = "choice", Text = paste0(marker, "-choice"), SingleChoice = "Other"),
      sp_list = sp_list,
      validate = "error"
    )),
    "is not a choice"
  )

  # SharePoint rejects single line text over 255 characters: validate stops
  # the request, and without it SharePoint returns an error
  too_long <- data.frame(Title = strrep("x", 300), Text = paste0(marker, "-long"))
  expect_error(
    create_sp_list_items(too_long, sp_list = sp_list, validate = "error"),
    "SharePoint rejects more than 255"
  )
  expect_error(suppressMessages(
    create_sp_list_items(too_long, sp_list = sp_list, validate = "none")
  ))

  # Column validation formulas are enforced by SharePoint
  expect_error(suppressMessages(create_sp_list_items(
    data.frame(Title = "code", Text = paste0(marker, "-code"), Code = "far too long"),
    sp_list = sp_list
  )))
})

test_that("update_sp_list_person_items() matches a live user by email", {
  sp_list <- local_test_list()
  me <- sp_test_user_lookup_id(sp_list)

  user_info <- suppressMessages(
    list_sp_site_user_info(sp_site = test_sp_site())
  )
  email <- user_info[["EMail"]][as.integer(user_info[["id"]]) %in% me]
  skip_if(length(email) != 1 || is.na(email) || !nzchar(email), "The signed in user has no email")

  marker <- sp_test_marker("person")
  suppressMessages(create_sp_list_item(.sp_list = sp_list, Title = "person", Text = marker))
  item <- suppressMessages(list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("fields/Text eq '", marker, "'")
  ))

  # Emails are matched without regard to case
  suppressMessages(update_sp_list_person_items(
    data = data.frame(id = item[["id"]], Person = toupper(email)),
    sp_list = sp_list,
    column_name = "Person",
    .progress = FALSE
  ))

  updated <- suppressMessages(list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("fields/Text eq '", marker, "'")
  ))
  expect_identical(as.integer(updated[["PersonLookupId"]]), me)
})
