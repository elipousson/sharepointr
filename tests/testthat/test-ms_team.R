# Needs SHAREPOINTR_TEST_TEAM: a team name the login can read. Getting a team
# can start a new interactive login (which hangs in a non-interactive session
# such as `Rscript`), so this test only runs interactively.
test_that("get_ms_team_channels works", {
  skip_if_not(interactive(), "The Teams test only runs interactively")
  skip_if_no_test_site()
  test_team_name <- skip_if_no_test_setting("SHAREPOINTR_TEST_TEAM")

  skip_if_no_ms_team(team_name = test_team_name)

  channels_df <- get_ms_team_channels(
    team_name = test_team_name
  )

  expect_s3_class(channels_df, "data.frame")

  expect_true(
    all(c("displayName", "ms_team") %in% names(channels_df))
  )

  channels_list <- get_ms_team_channels(
    team_name = test_team_name,
    as_data_frame = FALSE
  )

  expect_type(channels_list, "list")

  expect_identical(nrow(channels_df), length(channels_list))

  channels_n <- get_ms_team_channels(
    team_name = test_team_name,
    n = 1
  )

  expect_identical(nrow(channels_n), 1L)
})
