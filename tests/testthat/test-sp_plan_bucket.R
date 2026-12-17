test_that("list_sp_plan_buckets works", {
  test_site_url <- skip_if_no_test_site()
  plan_id <- skip_if_no_test_setting("SHAREPOINTR_TEST_PLAN_ID")

  expect_s3_class(
    list_sp_plan_buckets(
      plan_id = plan_id,
      site_url = test_site_url
    ),
    "data.frame"
  )
})
