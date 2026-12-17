test_that("get_sp_plan works", {
  test_site_url <- "https://bmore.sharepoint.com/sites/DOP-CIP/SitePages/CollabHome.aspx"

  skip_if_no_ms_site(test_site_url)

  expect_r6_class(
    get_sp_plan(
      plan_id = "eCf2Z3GuE0K_03VJn9iRMoIAC45e",
      site_url = test_site_url
    ),
    "ms_plan"
  )
})

test_that("list_sp_plans works", {
  test_site_url <- "https://bmore.sharepoint.com/sites/DOP-CIP/SitePages/CollabHome.aspx"

  skip_if_no_ms_site(test_site_url)

  expect_s3_class(
    list_sp_plans(
      site_url = test_site_url
    ),
    "data.frame"
  )
})

test_that("get_sp_plan() and get_sp_task() use ids from Planner URLs", {
  plan_id <- "eCf2Z3GuE0K_03VJn9iRMoIAC45e"
  requested <- list()

  fake_plan <- structure(new.env(), class = c("ms_plan", "ms_object"))
  fake_plan$get_task <- function(task_title = NULL, task_id = NULL) {
    requested$task_id <<- task_id
    "task"
  }

  local_mocked_bindings(
    get_sp_group = function(site = NULL, site_url = NULL, ...) {
      requested$site_url <<- site_url
      list(
        get_plan = function(plan_title = NULL, plan_id = NULL) {
          requested$plan_title <<- plan_title
          requested$plan_id <<- plan_id
          fake_plan
        }
      )
    }
  )

  site_url <- "https://example.sharepoint.com/sites/test"
  board_url <- paste0(
    "https://planner.cloud.microsoft/ui/web/plan/",
    plan_id,
    "/view/board?tid=312cb126-c6ae-4fc2-800d-318e679ce6c7"
  )

  # A URL as plan_title or plan_id is used for the plan id (not the site)
  get_sp_plan(board_url, site_url = site_url)
  expect_identical(requested$plan_id, plan_id)
  expect_null(requested$plan_title)
  expect_identical(requested$site_url, site_url)

  get_sp_plan(plan_id = board_url, site_url = site_url)
  expect_identical(requested$plan_id, plan_id)

  # A task URL gives the task and plan ids
  task_url <- paste0(
    "https://planner.cloud.microsoft/ui/web/v1/plan/",
    plan_id,
    "/view/board/task/jFyT1trEXEONkyrrnMX464IAEoC8"
  )
  requested <- list()
  expect_identical(get_sp_task(task_id = task_url, site_url = site_url), "task")
  expect_identical(requested$plan_id, plan_id)
  expect_identical(requested$task_id, "jFyT1trEXEONkyrrnMX464IAEoC8")

  expect_error(
    get_sp_plan(site_url, site_url = site_url),
    "isn't a Planner URL"
  )
  expect_error(
    get_sp_task(task_id = board_url, site_url = site_url),
    "Can't find a task id"
  )
})
