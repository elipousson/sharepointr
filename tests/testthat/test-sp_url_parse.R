test_that("sp_url_parse works", {
  test_file_url <- "https://contoso.sharepoint.com/:u:/r/sites/Planning/Shared%20Documents/Trails%20Network/Network%20Addendum/Data/waterfront_promenade.geojson?csf=1&web=1&e=AbC123"
  test_dir_url <- "https://contoso.sharepoint.com/:f:/r/sites/Planning/Shared%20Documents/Trails%20Network/Network%20Addendum/Data?csf=1&web=1&e=XyZ789"
  test_list_url <- "https://contoso.sharepoint.com/sites/Data-Governance/Lists/Project%20Progress%20Tracker/AllItems.aspx?env=WebViewList"
  test_drive_url <- "https://contoso.sharepoint.com/sites/Planning/Shared%20Documents/Forms/AllItems.aspx"

  expect_true(
    is_sp_type_url(test_file_url, "u")
  )

  expect_false(
    is_sp_url(character(0))
  )

  parsed_file_url <- sp_url_parse(test_file_url)

  expect_identical(parsed_file_url[["tenant"]], "contoso")

  expect_identical(parsed_file_url[["site_name"]], "Planning")

  expect_identical(
    parsed_file_url[["file"]],
    "waterfront_promenade.geojson"
  )

  expect_identical(
    parsed_file_url[["file_path"]],
    "Trails Network/Network Addendum/Data/waterfront_promenade.geojson"
  )

  expect_true(
    is_sp_folder_url(test_dir_url)
  )

  parsed_dir_url <- sp_url_parse(test_dir_url)

  expect_identical(parsed_dir_url[["url_type"]], "f")

  expect_null(parsed_dir_url[["file"]])

  expect_true(
    is_sp_webview_list_url(test_list_url)
  )

  parsed_list_url <- sp_url_parse(test_list_url)

  expect_identical(
    parsed_list_url[["list_name"]],
    "Project Progress Tracker"
  )

  expect_identical(
    parsed_list_url[["site_name"]],
    "Data-Governance"
  )

  expect_true(
    is_sp_drive_url(test_drive_url)
  )

  parsed_drive_url <- sp_url_parse(test_drive_url)

  expect_identical(parsed_drive_url[["drive_name"]], "Documents")

  expect_identical(parsed_drive_url[["file_path"]], "/")
})

test_that("sp_url_parse works with list URLs with no view", {
  urls <- c(
    "https://contoso.sharepoint.com/sites/Team/Lists/Meeting%20Rooms",
    "https://contoso.sharepoint.com/sites/Team/Lists/Meeting%20Rooms/",
    "https://contoso.sharepoint.com/sites/Team/Lists/Meeting%20Rooms?e=abc",
    "https://contoso.sharepoint.com/sites/Team/Lists/Meeting%20Rooms/Custom%20View.aspx"
  )

  expect_identical(is_sp_webview_list_url(urls), rep(TRUE, 4))

  for (url in urls) {
    parsed <- sp_url_parse(url)
    expect_identical(parsed[["list_name"]], "Meeting Rooms")
    expect_identical(
      parsed[["site_url"]],
      "https://contoso.sharepoint.com/sites/Team"
    )
  }

  expect_false(is_sp_webview_list_url(
    "https://contoso.sharepoint.com/sites/Team/Lists/Meeting%20Rooms/Folder/Item"
  ))
})

test_that("sp_url_parse_path works with regex metacharacters in drive_name", {
  test_path <- "/:f:/r/sites/Planning/Shared Documents (1)/Data/file.csv"

  parsed_path <- sp_url_parse_path(test_path)

  expect_identical(parsed_path[["drive_name"]], "Documents (1)")

  expect_identical(parsed_path[["file_path"]], "Data/file.csv")
})

test_that("sp_url_parse decodes URL paths once", {
  parsed <- sp_url_parse(
    "https://contoso.sharepoint.com/:x:/r/sites/Planning/Shared%20Documents/C%23%20Notes%20100%25.xlsx?d=wabc"
  )
  expect_identical(parsed[["file"]], "C# Notes 100%.xlsx")
  expect_identical(parsed[["file_path"]], "/C# Notes 100%.xlsx")

  parsed <- sp_url_parse(
    "https://contoso.sharepoint.com/sites/Team/Lists/Rooms%20%2525%20Done/AllItems.aspx"
  )
  expect_identical(parsed[["list_name"]], "Rooms %25 Done")

  parsed <- sp_url_parse(
    "https://contoso.sharepoint.com/sites/Planning/Shared%20Documents%20%2525/Forms/AllItems.aspx"
  )
  expect_identical(parsed[["drive_name"]], "Documents %25")
})

test_that("sp_url_parse errors if a URL has no site name", {
  expect_snapshot(error = TRUE, {
    sp_url_parse(
      "https://contoso.sharepoint.com/sites/Planning/Shared%20Documents/file.csv"
    )
    sp_url_parse("https://contoso.sharepoint.us/sites/Team/Lists/Tasks")
  })
})

test_that("sp_url_parse() parses Planner URLs", {
  plan_id <- "AbCdEfGh_IjKlMn-OpQrStUvWx01"
  tid <- "11111111-2222-4333-8444-555555555555"

  board <- sp_url_parse(paste0(
    "https://planner.cloud.microsoft/ui/web/plan/",
    plan_id,
    "/view/board?tid=",
    tid
  ))
  expect_identical(board$plan_id, plan_id)
  expect_identical(board$tenant_id, tid)
  expect_null(board$task_id)

  task <- sp_url_parse(paste0(
    "https://planner.cloud.microsoft/ui/web/v1/plan/",
    plan_id,
    "/view/board/task/TaSk1234_abcdEFGH-ijklMNOP56?tid=",
    tid
  ))
  expect_identical(task$plan_id, plan_id)
  expect_identical(task$task_id, "TaSk1234_abcdEFGH-ijklMNOP56")

  share <- sp_url_parse(paste0(
    "https://planner.cloud.microsoft/ui/web/v1/plan/",
    "PlAn5678_efghIJKL-mnopQRST90?tid=",
    tid
  ))
  expect_identical(share$plan_id, "PlAn5678_efghIJKL-mnopQRST90")

  # Guest access URLs have the organization domain before the path
  guest <- sp_url_parse(paste0(
    "https://planner.cloud.microsoft/contoso.com/ui/web/plan/",
    plan_id,
    "/view/board"
  ))
  expect_identical(guest$plan_id, plan_id)
  expect_null(guest$tenant_id)

  # Former tasks.office.com URLs have the ids after the `#`
  former <- sp_url_parse(paste0(
    "https://tasks.office.com/contoso.onmicrosoft.com/en-US/Home/Planner/#/",
    "plantaskboard?groupId=0f8e4a3c-1b2d-4e5f-8a9b-0c1d2e3f4a5b&planId=",
    plan_id
  ))
  expect_identical(former$plan_id, plan_id)
  expect_identical(former$group_id, "0f8e4a3c-1b2d-4e5f-8a9b-0c1d2e3f4a5b")

  expect_error(
    sp_url_parse("https://planner.cloud.microsoft/ui/web/hub"),
    "Can't find a plan id"
  )
})
