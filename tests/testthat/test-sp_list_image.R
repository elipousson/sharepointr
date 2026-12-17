test_that("sp_thumbnail_value() builds an image column value", {
  value <- sp_thumbnail_value(
    web_url = "https://contoso.sharepoint.com/sites/team/SiteAssets/Lists/list-1/my%20logo.png",
    e_tag = "\"{9A6A2E55-A1A0-42A1-8533-48C36F495175},1\"",
    file_name = "my logo.png",
    column_name = "Logo",
    column_id = "col-1"
  )

  expect_type(value, "character")
  expect_identical(
    jsonlite::fromJSON(value, simplifyVector = FALSE),
    list(
      type = "thumbnail",
      fileName = "my logo.png",
      nativeFile = set_names(list(), character(0)),
      fieldName = "Logo",
      serverUrl = "https://contoso.sharepoint.com",
      fieldId = "col-1",
      serverRelativeUrl = "/sites/team/SiteAssets/Lists/list-1/my logo.png",
      id = "9a6a2e55-a1a0-42a1-8533-48c36f495175"
    )
  )
  # A value is a single string, so it isn't sent with the Prefer header
  expect_false(sp_item_fields_need_prefer(list(Logo = value)))

  expect_error(
    sp_thumbnail_value("https://x.com/a.png", "1", "a.png", "Logo", "id"),
    "Can't get the id"
  )
})

test_that("upload_sp_list_image() uploads to the list folder and returns a value", {
  file <- withr::local_tempfile(fileext = ".png")
  writeBin(as.raw(1:10), file)
  uploads <- character(0)
  existing <- character(0)

  drive <- new.env()
  drive$get_item <- function(path) {
    if (!path %in% c(existing, uploads)) {
      stop("Not found")
    }
    list(
      properties = list(
        webUrl = paste0(
          "https://contoso.sharepoint.com/sites/team/SiteAssets/",
          path
        ),
        eTag = "\"{9A6A2E55-A1A0-42A1-8533-48C36F495175},1\""
      )
    )
  }
  drive$upload_file <- function(src, dest) uploads <<- c(uploads, dest)

  local_mocked_bindings(
    sp_site_assets_drive = function(...) drive,
    sp_list_image_column = function(sp_list, column_name, call) {
      list(
        name = column_name,
        id = "col-1",
        type = if (column_name == "Photo") "hyperlinkOrPicture" else "thumbnail"
      )
    }
  )
  sp_list <- new_fake_ms_list()

  value <- upload_sp_list_image(
    file,
    "Logo",
    sp_list = sp_list,
    file_name = "a.png"
  )
  expect_identical(uploads, "Lists/list-1/a.png")
  expect_identical(jsonlite::fromJSON(value)[["fieldName"]], "Logo")

  photo <- upload_sp_list_image(
    file,
    "Photo",
    sp_list = sp_list,
    file_name = "b.png"
  )
  expect_identical(
    photo,
    list(
      Url = "https://contoso.sharepoint.com/sites/team/SiteAssets/Lists/list-1/b.png",
      Description = "b.png"
    )
  )

  # An existing file isn't replaced unless overwrite = TRUE
  expect_error(
    upload_sp_list_image(file, "Logo", sp_list = sp_list, file_name = "a.png"),
    "already uploaded"
  )
  upload_sp_list_image(
    file,
    "Logo",
    sp_list = sp_list,
    file_name = "a.png",
    overwrite = TRUE
  )
  expect_identical(
    uploads,
    c("Lists/list-1/a.png", "Lists/list-1/b.png", "Lists/list-1/a.png")
  )

  expect_error(
    upload_sp_list_image("missing.png", "Logo", sp_list = sp_list),
    "doesn't exist"
  )
})

test_that("sp_list_image_column() checks the column type", {
  local_mocked_bindings(
    !!!mock_sp_fn(get_sp_list_metadata = function(...) {
      list(
        list(name = "Title", displayName = "Title", id = "t", text = list()),
        list(name = "Logo", displayName = "Site Logo", id = "l")
      )
    }),
    fill_sp_list_column_types = function(meta, sp_list, names, ...) {
      meta[[2]][["thumbnail"]] <- set_names(list(), character(0))
      meta
    }
  )
  sp_list <- new_fake_ms_list()

  expect_identical(
    sp_list_image_column(sp_list, "Site Logo"),
    list(name = "Logo", id = "l", type = "thumbnail")
  )
  expect_error(sp_list_image_column(sp_list, "Title"), "isn't an image")
  expect_error(sp_list_image_column(sp_list, "Other"), "isn't in the list")
})

test_that("upload_sp_list_image() uploads an image for a live picture column", {
  sp_list <- local_test_list()
  logo <- file.path(R.home("doc"), "html", "logo.jpg")
  skip_if_not(file.exists(logo), "R's logo isn't installed")

  file_name <- paste0(sp_test_marker("image"), ".jpg")
  value <- suppressMessages(upload_sp_list_image(
    logo,
    "Picture",
    sp_list = sp_list,
    file_name = file_name
  ))

  expect_named(value, c("Url", "Description"))
  expect_match(value[["Url"]], file_name, fixed = TRUE)

  # The same name can't be uploaded again without overwrite = TRUE
  expect_error(
    upload_sp_list_image(logo, "Picture", sp_list = sp_list, file_name = file_name),
    "already uploaded"
  )
  expect_error(
    upload_sp_list_image(logo, "Notes", sp_list = sp_list),
    "isn't an image"
  )

  marker <- sp_test_marker("picture")
  suppressMessages(create_sp_list_items(
    list(list(Title = "picture", Text = marker, Picture = value)),
    sp_list = sp_list
  ))
  item <- suppressMessages(list_sp_list_items(
    sp_list = sp_list,
    filter = paste0("fields/Text eq '", marker, "'")
  ))
  expect_identical(item[["Picture"]][["Url"]], value[["Url"]])
})
