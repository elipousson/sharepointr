test_that("check_sp_drive_folders normalizes folder paths", {
  expect_identical(
    check_sp_drive_folders(c("/A/", "A/B", "C D/E")),
    c("A", "A/B", "C D/E")
  )
  expect_identical(check_sp_drive_folders(list("A", "B")), c("A", "B"))
  expect_snapshot(error = TRUE, {
    check_sp_drive_folders(1)
    check_sp_drive_folders(c("A", "/A"))
    check_sp_drive_folders(c("", "A|B"))
  })
})

test_that("create_sp_drive errors for a template or a list definition", {
  expect_snapshot(error = TRUE, {
    create_sp_drive("Test", template = "genericList")
    create_sp_drive(
      definition = list(
        displayName = "Test",
        list = list(template = "genericList"),
        columns = list()
      )
    )
    create_sp_drive("Test", folders = "A:B")
  })
})

test_that("update_sp_drive and delete_sp_drive check their inputs", {
  onedrive <- structure(
    list(properties = list(driveType = "business")),
    class = c("ms_drive", "ms_object")
  )

  expect_snapshot(error = TRUE, {
    update_sp_drive(drive = onedrive)
    update_sp_drive(drive = onedrive, display_name = "New")
    delete_sp_drive(drive = onedrive)
    delete_sp_drive(drive = "Documents")
  })
})

test_that("create_sp_list errors for folders in a list definition", {
  definition <- as_sp_list_definition(list(
    displayName = "Test",
    list = list(template = "documentLibrary"),
    columns = list(),
    folders = "A"
  ))

  expect_snapshot(
    error = TRUE,
    create_sp_list(definition = definition, template = "genericList")
  )
})

test_that("create_sp_drive creates a library with columns, views, and folders", {
  skip_if_not_installed("yaml12")
  test_site_url <- "https://bmore.sharepoint.com/sites/DOP-CIP/"
  skip_if_no_ms_site(test_site_url)

  definition <- as_sp_list_definition(list(
    displayName = sp_test_marker("drive"),
    description = "Temporary library created by sharepointr tests",
    list = list(template = "documentLibrary"),
    columns = list(
      list(name = "Title", displayName = "Document Title", text = list()),
      list(name = "Status", choice = list(choices = c("Draft", "Final")))
    ),
    views = list(
      list(
        Title = "All Documents",
        ViewFields = c("DocIcon", "LinkFilename", "Status")
      ),
      list(Title = "Drafts", ViewFields = c("LinkFilename", "Status"))
    ),
    folders = c("Contracts", "Reports/2026")
  ))

  drive <- suppressMessages(
    create_sp_drive(definition = definition, site_url = test_site_url)
  )

  sp_list <- sp_drive_list(drive)

  withr::defer(
    try(
      suppressMessages(delete_sp_list(sp_list = sp_list, confirm = FALSE)),
      silent = TRUE
    )
  )

  expect_s3_class(drive, "ms_drive")
  expect_identical(drive[["properties"]][["name"]], definition[["displayName"]])
  expect_identical(drive[["properties"]][["driveType"]], "documentLibrary")
  expect_setequal(drive$list_files()[["name"]], c("Contracts", "Reports"))

  title <- get_sp_list_column(sp_list = sp_list, column_name = "Title")
  expect_identical(title[["displayName"]], "Document Title")

  views <- list_sp_list_views(sp_list)
  expect_setequal(views[["Title"]], c("All Documents", "Drafts"))

  # The definition from the new library matches without library columns
  live <- suppressMessages(
    get_sp_list_definition(sp_list, include_folders = TRUE)
  )
  expect_identical(
    purrr::map_chr(live[["columns"]], "name"),
    c("Title", "Status")
  )
  expect_identical(live[["folders"]], c("Contracts", "Reports/2026"))

  expect_identical(nrow(compare_sp_list(definition, sp_list = sp_list)), 0L)

  # A new folder is added by sync_sp_list
  updated <- definition
  updated[["folders"]] <- c(updated[["folders"]], "Data")

  changes <- compare_sp_list(updated, sp_list = sp_list)
  expect_identical(changes[["object"]], "folder")
  expect_identical(changes[["name"]], "Data")

  applied <- suppressMessages(
    sync_sp_list(updated, sp_list = sp_list, dry_run = FALSE)
  )
  expect_identical(applied[["status"]], "applied")
  expect_identical(nrow(compare_sp_list(updated, sp_list = sp_list)), 0L)

  # Renaming a library changes the drive name but not the URL
  web_url <- drive[["properties"]][["webUrl"]]
  renamed <- suppressMessages(
    update_sp_drive(
      drive = drive,
      display_name = paste0(definition[["displayName"]], "-renamed"),
      description = "Updated by sharepointr tests"
    )
  )
  expect_s3_class(renamed, "ms_drive")
  expect_identical(
    renamed[["properties"]][["name"]],
    paste0(definition[["displayName"]], "-renamed")
  )
  expect_identical(
    renamed[["properties"]][["description"]],
    "Updated by sharepointr tests"
  )
  expect_identical(renamed[["properties"]][["webUrl"]], web_url)

  suppressMessages(delete_sp_drive(drive = drive, confirm = FALSE))
  expect_error(
    suppressMessages(get_sp_drive(
      drive_id = drive[["properties"]][["id"]],
      site_url = test_site_url
    ))
  )
})

test_that("delete_sp_drive won't delete the default library", {
  test_site_url <- "https://bmore.sharepoint.com/sites/DOP-CIP/"
  skip_if_no_ms_site(test_site_url)

  drive <- suppressMessages(get_sp_drive(
    drive_name = "Documents",
    site_url = test_site_url
  ))

  expect_error(
    delete_sp_drive(drive = drive, confirm = FALSE),
    "default document library"
  )
})

test_that(".get_sp_drive() uses the default document library without a drive name or id", {
  requested <- list()
  site <- structure(new.env(), class = c("ms_site", "ms_object"))
  site$get_drive <- function(drive_name = NULL, drive_id = NULL) {
    requested[[length(requested) + 1]] <<- list(
      drive_name = drive_name,
      drive_id = drive_id
    )
    "drive"
  }
  local_mocked_bindings(check_ms_site = function(...) invisible(NULL))

  expect_identical(.get_sp_drive(site = site), "drive")
  expect_identical(requested[[1]], list(drive_name = NULL, drive_id = NULL))

  .get_sp_drive(drive_name = "Shared Documents", site = site)
  expect_identical(requested[[2]][["drive_name"]], "Shared Documents")

  expect_error(
    .get_sp_drive(drive_name = "A", drive_id = "b", site = site),
    "drive_name"
  )
})
