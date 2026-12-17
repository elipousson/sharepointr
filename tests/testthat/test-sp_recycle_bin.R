bin_value <- list(
  list(
    Id = "id-1",
    LeafName = "a.txt",
    DirName = "sites/test/Shared Documents/sub",
    ItemType = 1L,
    Size = "10",
    DeletedByName = "Test User",
    DeletedDate = "2026-12-07T17:52:36Z"
  ),
  list(
    Id = "id-2",
    LeafName = "folder",
    DirName = "sites/test/Shared Documents",
    ItemType = 5L,
    Size = "0",
    DeletedByName = "Test User",
    DeletedDate = "2026-12-07T17:50:00Z"
  )
)

mock_drive <- function() {
  structure(
    list(
      token = NULL,
      properties = list(
        id = "drive-1",
        webUrl = "https://contoso.sharepoint.com/sites/test/Shared%20Documents"
      )
    ),
    class = c("ms_drive", "ms_object", "R6")
  )
}

test_that("sp_server_path() decodes the URL path", {
  expect_identical(
    sp_server_path(
      "https://contoso.sharepoint.com/sites/test/Shared%20Documents"
    ),
    "sites/test/Shared Documents"
  )
})

test_that("sp_recycle_bin_as_data_frame() parses recycle bin items", {
  out <- sp_recycle_bin_as_data_frame(bin_value, "sites/test/Shared Documents")
  expect_identical(out$id, c("id-1", "id-2"))
  expect_identical(out$dir, c("sub", ""))
  expect_identical(out$type, c("file", "folder"))
  expect_identical(out$size, c(10, 0))
  expect_s3_class(out$deleted_date, "POSIXct")

  empty <- sp_recycle_bin_as_data_frame(list(), "sites/test/Shared Documents")
  expect_identical(nrow(empty), 0L)
})

test_that("list_sp_recycle_bin() filters on the drive path", {
  requested <- NULL
  local_mocked_bindings(
    sp_drive_site_url = function(...) {
      "https://contoso.sharepoint.com/sites/test"
    },
    sp_web_rest_request = function(ms_obj, web_url, path, query, ...) {
      requested <<- query
      list(value = bin_value)
    }
  )

  out <- list_sp_recycle_bin("sub", drive = mock_drive())
  expect_identical(nrow(out), 2L)
  expect_match(
    requested[["$filter"]],
    "startswith(DirName,'sites/test/Shared Documents/sub/')",
    fixed = TRUE
  )
  expect_match(
    requested[["$filter"]],
    "DirName eq 'sites/test/Shared Documents/sub'",
    fixed = TRUE
  )
  expect_identical(requested[["$orderby"]], "DeletedDate desc")

  list_sp_recycle_bin(recurse = FALSE, drive = mock_drive())
  expect_no_match(requested[["$filter"]], "startswith")
})

test_that("list_sp_recycle_bin() uses filter and n", {
  requested <- NULL
  local_mocked_bindings(
    sp_drive_site_url = function(...) {
      "https://contoso.sharepoint.com/sites/test"
    },
    sp_web_rest_request = function(ms_obj, web_url, path, query, ...) {
      requested <<- query
      list(value = bin_value)
    }
  )

  list_sp_recycle_bin(filter = "ItemType eq 1", n = 10, drive = mock_drive())
  expect_equal(requested[["$top"]], 10)
  expect_match(requested[["$filter"]], "and (ItemType eq 1)", fixed = TRUE)

  list_sp_recycle_bin(drive = mock_drive())
  expect_equal(requested[["$top"]], 5000)

  expect_error(list_sp_recycle_bin(n = 0, drive = mock_drive()))
  expect_error(list_sp_recycle_bin(filter = 1, drive = mock_drive()))
})

test_that("restore and delete send the item IDs", {
  calls <- list()
  local_mocked_bindings(
    sp_drive_site_url = function(...) {
      "https://contoso.sharepoint.com/sites/test"
    },
    sp_web_rest_request = function(ms_obj, web_url, path, method, body, ...) {
      calls[[length(calls) + 1]] <<- list(path = path, body = body)
      NULL
    }
  )

  ids <- paste0("id-", 1:150)
  restore_sp_recycle_bin_items(ids = ids, drive = mock_drive())
  expect_length(calls, 2)
  expect_identical(calls[[1]]$path, "web/RecycleBin/RestoreByIds")
  expect_length(calls[[1]]$body$ids, 100)
  expect_length(calls[[2]]$body$ids, 50)

  calls <- list()
  delete_sp_recycle_bin_items(
    ids = "id-1",
    confirm = FALSE,
    drive = mock_drive()
  )
  expect_identical(calls[[1]]$path, "web/RecycleBin/DeleteByIds")
  expect_identical(calls[[1]]$body, list(ids = list("id-1")))
})

test_that("restore and delete check their inputs", {
  expect_error(restore_sp_recycle_bin_items(drive = mock_drive()), "items")
  expect_error(
    restore_sp_recycle_bin_items(
      data.frame(id = "x"),
      ids = "x",
      drive = mock_drive()
    ),
    "not both"
  )
  expect_error(
    delete_sp_recycle_bin_items(ids = "x", drive = mock_drive()),
    "interactive"
  )
})

test_that("sp_item_server_path() builds the path from the parent and name", {
  local_mocked_bindings(
    sp_drive_id_info = function(...) {
      list(
        site_url = "https://contoso.sharepoint.com/sites/test",
        server_path = "sites/test/Shared Documents"
      )
    }
  )

  item <- list(
    token = NULL,
    properties = list(
      name = "file.csv",
      parentReference = list(
        driveId = "drive-1",
        path = "/drives/drive-1/root:/General/My%20Folder"
      )
    )
  )
  expect_identical(
    sp_item_server_path(item),
    "sites/test/Shared Documents/General/My Folder/file.csv"
  )

  item$properties$parentReference$path <- "/drives/drive-1/root:"
  expect_identical(
    sp_item_server_path(item),
    "sites/test/Shared Documents/file.csv"
  )
})

test_that("sp_find_recycle_bin_id() returns NULL if there is no match", {
  local_mocked_bindings(
    sp_web_rest_request = function(...) list(value = list())
  )
  expect_null(sp_find_recycle_bin_id(
    NULL,
    "https://contoso.sharepoint.com",
    "a/b.txt"
  ))
})

test_that("recycle bin functions list, restore, and delete live items", {
  folder <- local_test_folder("recycle-bin")
  drive <- folder[["drive"]]
  root <- folder[["path"]]
  withr::defer(sp_test_delete(root, drive))

  local_dir <- withr::local_tempdir()
  upload <- function(name, dest = root) {
    path <- fs::path(local_dir, name)
    writeLines(name, path)
    suppressMessages(upload_sp_item(file = path, dest = dest, drive = drive))
  }

  sp_dir_create(paste0(root, "/sub"), drive = drive)
  for (name in c("a.txt", "b.txt")) {
    upload(name)
  }
  upload("c.txt", paste0(root, "/sub"))

  for (path in paste0(root, c("/a.txt", "/b.txt", "/sub/c.txt"))) {
    suppressMessages(delete_sp_item(path, drive = drive, confirm = FALSE))
  }

  bin <- list_sp_recycle_bin(root, drive = drive)
  expect_setequal(bin[["name"]], c("a.txt", "b.txt", "c.txt"))
  expect_setequal(
    list_sp_recycle_bin(root, recurse = FALSE, drive = drive)[["name"]],
    c("a.txt", "b.txt")
  )
  expect_identical(
    list_sp_recycle_bin(paste0(root, "/sub"), drive = drive)[["name"]],
    "c.txt"
  )

  # Restore one item and permanently delete another
  restore_sp_recycle_bin_items(bin[bin[["name"]] == "a.txt", ])
  expect_identical(sp_dir_ls(root, drive = drive, type = "file"), "a.txt")

  delete_sp_recycle_bin_items(
    bin[bin[["name"]] == "b.txt", ],
    confirm = FALSE
  )
  expect_identical(list_sp_recycle_bin(root, drive = drive)[["name"]], "c.txt")

  # delete_sp_item(permanent = TRUE) skips the recycle bin
  upload("d.txt")
  suppressMessages(delete_sp_item(
    paste0(root, "/d.txt"),
    drive = drive,
    confirm = FALSE,
    permanent = TRUE
  ))
  expect_identical(list_sp_recycle_bin(root, drive = drive)[["name"]], "c.txt")
})
