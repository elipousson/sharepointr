test_that("AzureR_config_delete() saves a backup copy before deleting", {
  dir <- withr::local_tempdir()
  writeLines("{}", file.path(dir, "graph_logins.json"))

  expect_message(
    deleted <- AzureR_config_delete(path = dir),
    "backup copy"
  )

  expect_false(file.exists(file.path(dir, "graph_logins.json")))

  backup <- attr(deleted, "backup")
  expect_true(file.exists(backup))
  expect_match(basename(backup), "^graph_logins\\.json\\.[0-9]{8}-[0-9]{6}\\.bak$")
  expect_identical(readLines(backup), "{}")
})

test_that("AzureR_config_delete() can skip the backup", {
  dir <- withr::local_tempdir()
  writeLines("{}", file.path(dir, "graph_logins.json"))

  expect_no_message(deleted <- AzureR_config_delete(path = dir, backup = FALSE))

  expect_null(attr(deleted, "backup"))
  expect_length(list.files(dir), 0)
})

test_that("AzureR_config_delete() errors for a missing file", {
  dir <- withr::local_tempdir()

  expect_error(AzureR_config_delete(path = dir), "Can't find")
  expect_length(list.files(dir), 0)
})

test_that("AzureR_set_path() finds the directory AzureAuth uses", {
  withr::local_envvar(R_AZURE_DATA_DIR = NA)
  expect_identical(AzureR_set_path(), AzureAuth::AzureR_dir())

  withr::local_envvar(R_AZURE_DATA_DIR = "/some/dir")
  expect_identical(AzureR_set_path(), "/some/dir")
  expect_identical(AzureR_set_path(), AzureAuth::AzureR_dir())
  expect_identical(AzureR_set_path("other"), "other")
})

test_that("AzureR_config_ls() lists the fake login's files", {
  login <- local_fake_graph_login()

  expect_identical(
    basename(AzureR_config_ls()),
    "graph_logins.json"
  )
})
