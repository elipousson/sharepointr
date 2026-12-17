# The live Planner tests need SHAREPOINTR_TEST_PLAN_ID: a plan in the group
# connected to the test site
test_that("get_sp_plan works", {
  test_site_url <- skip_if_no_test_site()
  plan_id <- skip_if_no_test_setting("SHAREPOINTR_TEST_PLAN_ID")

  expect_r6_class(
    get_sp_plan(
      plan_id = plan_id,
      site_url = test_site_url
    ),
    "ms_plan"
  )
})

test_that("list_sp_plans works", {
  test_site_url <- skip_if_no_test_site()
  skip_if_no_test_setting("SHAREPOINTR_TEST_PLAN_ID")

  expect_s3_class(
    list_sp_plans(
      site_url = test_site_url
    ),
    "data.frame"
  )
})

test_that("get_sp_plan() and get_sp_task() use ids from Planner URLs", {
  plan_id <- "AbCdEfGh_IjKlMn-OpQrStUvWx01"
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

  site_url <- "https://contoso.sharepoint.com/sites/test"
  board_url <- paste0(
    "https://planner.cloud.microsoft/ui/web/plan/",
    plan_id,
    "/view/board?tid=11111111-2222-4333-8444-555555555555"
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
    "/view/board/task/TaSk1234_abcdEFGH-ijklMNOP56"
  )
  requested <- list()
  expect_identical(get_sp_task(task_id = task_url, site_url = site_url), "task")
  expect_identical(requested$plan_id, plan_id)
  expect_identical(requested$task_id, "TaSk1234_abcdEFGH-ijklMNOP56")

  expect_error(
    get_sp_plan(site_url, site_url = site_url),
    "isn't a Planner URL"
  )
  expect_error(
    get_sp_task(task_id = board_url, site_url = site_url),
    "Can't find a task id"
  )
})
