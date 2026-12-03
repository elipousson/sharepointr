list_version_record <- function(id, modified, fields, name = "Ann") {
  list(
    id = id,
    lastModifiedDateTime = modified,
    lastModifiedBy = list(
      user = list(
        email = paste0(tolower(name), "@example.com"),
        id = paste0("id-", name),
        displayName = name
      )
    ),
    `fields@odata.context` = "https://graph.microsoft.com/beta/$metadata",
    fields = c(
      list(
        `@odata.etag` = "\"abc,5\"",
        id = "7",
        Modified = modified,
        Created = "2026-12-01T09:00:00Z",
        AuthorLookupId = "12",
        EditorLookupId = "12",
        `_UIVersionString` = id,
        Attachments = FALSE,
        Edit = "",
        ItemChildCount = "0",
        FolderChildCount = "0",
        `_ComplianceFlags` = "",
        AppAuthorLookupId = "13",
        AppEditorLookupId = "13"
      ),
      fields
    )
  )
}

test_list_versions <- list(
  list_version_record(
    "3.0",
    "2026-12-03T10:00:00Z",
    list(Title = "c", Status = "B", Tags = list("z"), OwnerLookupId = "5"),
    "Ann"
  ),
  list_version_record(
    "2.0",
    "2026-12-02T10:00:00Z",
    list(Title = "b", Status = "A", Tags = list("x", "y")),
    "Bo"
  ),
  list_version_record(
    "1.0",
    "2026-12-01T10:00:00Z",
    list(Title = "a", size = 1),
    "Ann"
  )
)

# A stand-in for a `ms_list_item` with a `do_operation()` method that records
# requests and returns canned responses
fake_sp_list_item <- function(versions = test_list_versions) {
  requests <- new.env()
  requests$ops <- list()

  structure(
    list(
      properties = list(
        id = "7",
        webUrl = "https://example.com/Lists/L/DispForm.aspx?ID=7"
      ),
      token = "fake-token",
      site_id = "SITE1",
      list_id = "LIST1",
      requests = requests,
      do_operation = function(op, ..., options = list()) {
        requests$ops[[length(requests$ops) + 1]] <- list(
          op = op,
          options = options
        )

        if (op == "versions") {
          top <- options[["$top"]]
          value <- if (is.null(top)) versions else utils::head(versions, top)
          return(list(value = value))
        }

        id <- sub("^versions/", "", op)
        purrr::detect(versions, \(x) identical(x[["id"]], id))
      }
    ),
    class = c("ms_list_item", "ms_object", "R6")
  )
}

# list_sp_list_item_versions() -------------------------------------------------

test_that("list_sp_list_item_versions() returns versions with fields", {
  out <- list_sp_list_item_versions(sp_list_item = fake_sp_list_item())

  expect_equal(nrow(out), 3L)
  expect_equal(
    names(out),
    c(
      "item_id",
      "list_id",
      "site_id",
      "version_id",
      "version",
      "last_modified",
      "last_modified_by",
      "last_modified_by_email",
      "last_modified_by_id",
      "Title",
      "Status",
      "Tags",
      "OwnerLookupId",
      "size"
    )
  )
  expect_equal(out$version_id, c("3.0", "2.0", "1.0"))
  expect_equal(out$version, c(3, 2, 1))
  expect_s3_class(out$last_modified, "POSIXct")
  expect_equal(out$Title, c("c", "b", "a"))
  expect_equal(out$item_id, rep("7", 3))
  expect_equal(out$list_id, rep("LIST1", 3))
})

test_that("list_sp_list_item_versions() fills fields missing from a version", {
  out <- list_sp_list_item_versions(sp_list_item = fake_sp_list_item())

  expect_equal(out$OwnerLookupId, c("5", NA, NA))
  expect_equal(out$Status, c("B", "A", NA))
})

test_that("list_sp_list_item_versions() returns multiple values as a list column", {
  out <- list_sp_list_item_versions(sp_list_item = fake_sp_list_item())

  expect_type(out$Tags, "list")
  expect_equal(out$Tags[[2]], list("x", "y"))
})

test_that("list_sp_list_item_versions() prefixes field names that collide", {
  out <- list_sp_list_item_versions(
    sp_list_item = fake_sp_list_item(),
    version_cols = "all"
  )

  expect_true("size" %in% names(out))

  versions <- list(
    list_version_record("1.0", "2026-12-01T10:00:00Z", list(version = "x"))
  )
  out <- list_sp_list_item_versions(
    sp_list_item = fake_sp_list_item(versions)
  )

  expect_equal(out$version, 1)
  expect_equal(out$field_version, "x")
})

test_that("list_sp_list_item_versions() controls system fields", {
  out <- list_sp_list_item_versions(
    sp_list_item = fake_sp_list_item(),
    system_fields = TRUE
  )

  expect_true(all(
    c("Modified", "Created", "AuthorLookupId", "Attachments", "id") %in%
      names(out)
  ))
  expect_false("@odata.etag" %in% names(out))

  out <- list_sp_list_item_versions(sp_list_item = fake_sp_list_item())
  expect_false(any(c("Modified", "Created", "Attachments") %in% names(out)))
})

test_that("list_sp_list_item_versions() `fields` limits fields", {
  item <- fake_sp_list_item()

  out <- list_sp_list_item_versions(sp_list_item = item, fields = "Title")
  expect_equal(names(out)[-(1:9)], "Title")
  expect_equal(
    item$requests$ops[[1]]$options[["$expand"]],
    "fields($select=Title)"
  )

  out <- list_sp_list_item_versions(sp_list_item = item, fields = FALSE)
  expect_equal(names(out)[-(1:3)], names(sp_list_item_versions_ptype))
})

test_that("list_sp_list_item_versions() `item_cols` controls item columns", {
  item <- fake_sp_list_item()

  out <- list_sp_list_item_versions(
    sp_list_item = item,
    item_cols = "none",
    fields = FALSE
  )
  expect_equal(names(out), names(sp_list_item_versions_ptype))

  out <- list_sp_list_item_versions(
    sp_list_item = item,
    item_cols = "summary",
    fields = FALSE
  )
  expect_equal(
    names(out)[1:4],
    c("item_id", "list_id", "site_id", "item_web_url")
  )
})

test_that("list_sp_list_item_versions() applies `n` and `modified_between`", {
  item <- fake_sp_list_item()

  out <- list_sp_list_item_versions(sp_list_item = item, n = 2)
  expect_equal(out$version_id, c("3.0", "2.0"))
  expect_equal(item$requests$ops[[1]]$options[["$top"]], 2)

  out <- list_sp_list_item_versions(
    sp_list_item = item,
    modified_between = c("2026-12-02", "2026-12-02")
  )
  expect_equal(out$version_id, "2.0")

  # `n` is not sent to the API when filtering by date
  out <- list_sp_list_item_versions(
    sp_list_item = item,
    n = 1,
    modified_between = c("2026-12-01", NA)
  )
  expect_equal(out$version_id, "3.0")
  expect_null(item$requests$ops[[3]]$options[["$top"]])
})

test_that("list_sp_list_item_versions() returns the response as a list", {
  out <- list_sp_list_item_versions(
    sp_list_item = fake_sp_list_item(),
    n = 1,
    as_data_frame = FALSE
  )

  expect_type(out, "list")
  expect_length(out$value, 1L)
})

test_that("list_sp_list_item_versions() handles no versions", {
  out <- list_sp_list_item_versions(sp_list_item = fake_sp_list_item(list()))

  expect_equal(nrow(out), 0L)
  expect_true("version_id" %in% names(out))
})

test_that("list_sp_list_item_versions() checks arguments", {
  expect_error(list_sp_list_item_versions(), "Must supply")
  expect_error(
    list_sp_list_item_versions(sp_list_item = list()),
    "ms_list_item"
  )
  item <- fake_sp_list_item()
  expect_error(list_sp_list_item_versions(sp_list_item = item, n = 0))
  expect_error(list_sp_list_item_versions(sp_list_item = item, fields = NA))
  expect_error(
    list_sp_list_item_versions(sp_list_item = item, fields = character()),
    "field names"
  )
  expect_error(list_sp_list_item_versions(sp_list_item = item, item_cols = "x"))
})

test_that("list_sp_list_item_versions() passes `sp_list` to get_sp_list_item()", {
  item <- fake_sp_list_item()
  args <- NULL

  local_mocked_bindings(
    get_sp_list_item = function(id, ...) {
      args <<- list(id = id, ...)
      item
    }
  )

  out <- list_sp_list_item_versions(7, sp_list = "list", list_name = "Projects")

  expect_equal(args, list(id = 7, sp_list = "list", list_name = "Projects"))
  expect_equal(nrow(out), 3L)
})

# get_sp_list_item_version() ---------------------------------------------------

test_that("get_sp_list_item_version() returns one version", {
  out <- get_sp_list_item_version("2.0", sp_list_item = fake_sp_list_item())

  expect_equal(nrow(out), 1L)
  expect_equal(out$version_id, "2.0")
  expect_equal(out$last_modified_by, "Bo")
  expect_equal(out$Title, "b")
})

test_that("get_sp_list_item_version() limits fields", {
  out <- get_sp_list_item_version(
    "2.0",
    sp_list_item = fake_sp_list_item(),
    fields = c("Title", "Missing"),
    item_cols = "none"
  )

  expect_equal(names(out), c(names(sp_list_item_versions_ptype), "Title"))
})

test_that("get_sp_list_item_version() returns a list", {
  out <- get_sp_list_item_version(
    "2.0",
    sp_list_item = fake_sp_list_item(),
    as_data_frame = FALSE
  )

  expect_equal(out$id, "2.0")
})

test_that("get_sp_list_item_version() checks `version_id`", {
  expect_error(
    get_sp_list_item_version(1, sp_list_item = fake_sp_list_item()),
    "version_id"
  )
})

# helpers ----------------------------------------------------------------------

test_that("sp_field_display_names() uses display names", {
  map <- c(Title = "Title", field_3 = "Project Name", Owner = "Owner")

  expect_equal(
    sp_field_display_names(
      c("Title", "field_3", "OwnerLookupId", "Other", "OtherLookupId"),
      map
    ),
    c("Title", "Project Name", "Owner LookupId", "Other", "OtherLookupId")
  )
})
