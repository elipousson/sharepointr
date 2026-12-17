test_that("get_sp_item and get_sp_item_properties works", {
  skip_if_not_installed("readxl")
  test_file <- local_test_file(
    system.file("extdata", "datasets.xlsx", package = "readxl"),
    type = "x"
  )
  test_item_url <- test_file[["url"]]

  sp_item <- get_sp_item(test_item_url)

  expect_s3_class(
    sp_item,
    "ms_drive_item"
  )
  expect_identical(sp_item[["properties"]][["name"]], "datasets 100%.xlsx")

  sp_item_properties <- get_sp_item_properties(test_item_url)

  expect_type(
    sp_item_properties,
    "list"
  )

  withr::with_tempdir(
    {
      download_sp_item(
        item = sp_item,
        new_path = "datasets.xlsx"
      )

      expect_true(
        fs::file_exists("datasets.xlsx")
      )
    }
  )
})

test_that("sp_share_id() encodes a URL as a sharing token", {
  url <- "https://contoso.sharepoint.com/:w:/r/sites/Team/Shared%20Documents/A%20file.docx?d=wabc&csf=1"
  share_id <- sp_share_id(url)

  expect_match(share_id, "^u!")
  expect_no_match(share_id, "[=+/\n]")

  encoded <- chartr("-_", "+/", sub("^u!", "", share_id))
  encoded <- paste0(encoded, strrep("=", (4 - nchar(encoded) %% 4) %% 4))
  expect_identical(rawToChar(jsonlite::base64_dec(encoded)), url)
})

test_that("is_sp_shares_url() excludes site, site page, and list URLs", {
  urls <- c(
    "https://contoso.sharepoint.com/:w:/r/sites/Team/Shared%20Documents/A.docx",
    "https://contoso.sharepoint.com/sites/Team/Shared%20Documents/A.png",
    "https://contoso.sharepoint.com/sites/Team/_layouts/15/Doc.aspx?sourcedoc=%7Babc%7D",
    "https://contoso.sharepoint.com/sites/Team/Shared%20Documents/Forms/AllItems.aspx",
    "https://contoso.sharepoint.com/sites/Team",
    "https://contoso.sharepoint.com/sites/Team/SitePages/Home.aspx",
    "https://contoso.sharepoint.com/:l:/r/sites/Team/Lists/Tasks",
    "https://contoso.sharepoint.com/sites/Team/Lists/Tasks/AllItems.aspx",
    "https://example.com/file.docx"
  )

  expect_identical(
    vapply(urls, is_sp_shares_url, logical(1), USE.NAMES = FALSE),
    c(TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE)
  )
  expect_false(is_sp_shares_url(NULL))
})

test_that("sp_url_site_url() gets the site URL from a URL path", {
  expect_identical(
    sp_url_site_url(
      "https://contoso.sharepoint.com/:w:/r/sites/Team_1/Shared%20Documents/A.docx"
    ),
    "https://contoso.sharepoint.com/sites/Team_1"
  )
  expect_identical(
    sp_url_site_url(
      "https://contoso.sharepoint.com/sites/Team/_layouts/15/Doc.aspx?sourcedoc=x"
    ),
    "https://contoso.sharepoint.com/sites/Team"
  )
  expect_null(sp_url_site_url(
    "https://contoso-my.sharepoint.com/personal/a_b_com/Documents/A.docx"
  ))
})

test_that("get_sp_item() uses the shares API for item URLs", {
  item <- list(properties = list(name = "A.png", id = "1"))
  shares_url <- NULL

  local_mocked_bindings(
    sp_shares_get_item = function(url, ...) {
      shares_url <<- url
      item
    },
    !!!mock_sp_fn(get_sp_drive = function(...) {
      stop("get_sp_drive() shouldn't be called")
    })
  )

  url <- "https://contoso.sharepoint.com/sites/Team/Shared%20Documents/A.png"

  expect_identical(get_sp_item(url), item)
  expect_identical(shares_url, url)
  expect_identical(get_sp_item_properties(item_url = url), item$properties)
})

test_that("get_sp_item() falls back to the parsed URL if the shares API fails", {
  drive_args <- NULL

  local_mocked_bindings(
    sp_shares_get_item = function(...) cli::cli_abort("Forbidden (HTTP 403)."),
    !!!mock_sp_fn(get_sp_drive = function(
      drive_name = NULL,
      ...,
      site_url = NULL
    ) {
      drive_args <<- list(drive_name = drive_name, site_url = site_url)
      list(get_item = function(path = NULL, itemid = NULL) list(path = path))
    }),
    check_ms_drive = function(...) invisible(NULL)
  )

  item <- get_sp_item(
    "https://contoso.sharepoint.com/:x:/r/sites/Team/Shared%20Documents/Data/A.xlsx?d=wabc"
  )

  expect_identical(item, list(path = "Data/A.xlsx"))
  expect_identical(
    drive_args,
    list(
      drive_name = "Documents",
      site_url = "https://contoso.sharepoint.com/sites/Team"
    )
  )

  # The shares API error is the parent if the URL also can't be parsed
  expect_snapshot(error = TRUE, {
    get_sp_item(
      "https://contoso.sharepoint.com/sites/Team/Shared%20Documents/A.png"
    )
  })
})

test_that("batch_download_sp_item() gets the drive once and downloads each item", {
  drive_calls <- 0
  downloads <- list()

  # The mocks can't record calls from parallel workers
  local_mocked_bindings(
    sp_use_parallel = function() FALSE,
    !!!mock_sp_fn(get_sp_drive = function(...) {
      drive_calls <<- drive_calls + 1
      "drive"
    }),
    download_sp_item = function(
      ...,
      item_id = NULL,
      path = NULL,
      item = NULL,
      dest = NULL
    ) {
      downloads <<- c(
        downloads,
        list(list2(item_id = item_id, path = path, dest = dest, ...))
      )
      dest %||% item[["properties"]][["name"]]
    }
  )

  dest <- batch_download_sp_item(
    item_id = c("1", "2"),
    dest = c("a.csv", "b.csv"),
    drive_name = "Documents",
    overwrite = TRUE
  )

  expect_identical(dest, c("a.csv", "b.csv"))
  expect_identical(drive_calls, 1)
  expect_identical(purrr::map_chr(downloads, "item_id"), c("1", "2"))
  expect_identical(downloads[[1]][["drive"]], "drive")
  expect_true(downloads[[1]][["overwrite"]])

  # The drive isn't looked up for URLs (which may refer to different drives)
  drive_calls <- 0
  downloads <- list()

  batch_download_sp_item(
    path = c(
      "https://contoso.sharepoint.com/a",
      "https://contoso.sharepoint.com/b"
    ),
    new_path = "files"
  )

  expect_identical(drive_calls, 0)
  expect_identical(purrr::map_chr(downloads, "dest"), c("files", "files"))

  # A list of items with no dest uses the item names
  items <- list(
    list(properties = list(name = "c.csv")),
    list(properties = list(name = "d.csv"))
  )

  expect_identical(batch_download_sp_item(item = items), c("c.csv", "d.csv"))
  expect_identical(drive_calls, 0)
})

test_that("flatten_list_item_cols() simplifies values for a CSV file", {
  data <- data.frame(id = c("1", "2"))
  data[["Link"]] <- data.frame(
    Url = c("https://example.com/", NA),
    Description = c("Example", NA)
  )
  data[["Choices"]] <- list(c("A", "B"), character(0))
  data[["People"]] <- list(
    data.frame(LookupId = c(1L, 2L), LookupValue = c("X", "Y")),
    list(list(LookupId = 3L, LookupValue = "Z"))
  )
  data[["PeopleLookupId"]] <- list(c(1L, 2L), NULL)

  flat <- flatten_list_item_cols(data)

  expect_named(
    flat,
    c("id", "Link_Url", "Link_Description", "Choices", "People", "PeopleLookupId")
  )
  expect_identical(flat[["Link_Url"]], c("https://example.com/", NA))
  expect_identical(flat[["Choices"]], c("A; B", NA))
  expect_identical(flat[["People"]], c("X; Y", "Z"))
  expect_identical(flat[["PeopleLookupId"]], c("1; 2", NA))

  path <- withr::local_tempfile(fileext = ".csv")
  skip_if_not_installed("readr")
  expect_no_error(readr::write_csv(flat, path))
})
