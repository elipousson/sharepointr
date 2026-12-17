# sp_list_settings() ------------------------------------------------------------

test_that("sp_list_settings() checks and stores item-level settings", {
  settings <- sp_list_settings(item_read = "own", item_write = "none")

  expect_s3_class(settings, "sp_list_settings")
  expect_identical(settings$item_read, "own")
  expect_identical(settings$item_write, "none")

  empty <- sp_list_settings()
  expect_null(empty$item_read)
  expect_null(empty$item_write)
})

test_that("sp_list_settings() errors for invalid options", {
  expect_snapshot(error = TRUE, {
    sp_list_settings(item_write = "read")
    sp_list_settings(item_read = "none")
    sp_list_settings("members")
  })
})

test_that("sp_list_settings() prints the settings", {
  expect_snapshot({
    print(sp_list_settings(item_write = "none"))
    print(sp_list_settings())
  })
})

# Applying settings -----------------------------------------------------------

local_mock_list_rest <- function(env = parent.frame()) {
  requests <- new.env()
  requests$calls <- list()

  local_mocked_bindings(
    sp_list_rest_request = function(sp_list, path = NULL, query = NULL,
                                    method = "GET", body = NULL,
                                    merge = FALSE, call = caller_env()) {
      requests$calls[[length(requests$calls) + 1]] <- list(
        path = path, method = method, body = body, merge = merge
      )
      NULL
    },
    .env = env
  )

  requests
}

test_that("update_sp_list() sets item-level permissions in one MERGE request", {
  requests <- local_mock_list_rest()
  updated <- FALSE
  sp_list <- new_fake_ms_list(update = function(...) {
    updated <<- TRUE
  })

  out <- suppressMessages(update_sp_list(
    sp_list = sp_list,
    settings = sp_list_settings(item_read = "own", item_write = "none")
  ))

  expect_identical(out, sp_list)
  expect_false(updated)
  expect_length(requests$calls, 1)
  expect_identical(
    requests$calls[[1]],
    list(
      path = NULL,
      method = "POST",
      body = list(ReadSecurity = 2L, WriteSecurity = 4L),
      merge = TRUE
    )
  )
})

test_that("update_sp_list() updates the display name before settings", {
  requests <- local_mock_list_rest()
  steps <- character()
  sp_list <- new_fake_ms_list()
  sp_list$update <- function(...) {
    steps <<- c(steps, "update")
    expect_identical(list(...), list(displayName = "DNU - Projects"))
    sp_list
  }

  suppressMessages(update_sp_list(
    sp_list = sp_list,
    display_name = "DNU - Projects",
    settings = sp_list_settings(item_write = "all")
  ))

  expect_identical(steps, "update")
  expect_identical(requests$calls[[1]]$body, list(WriteSecurity = 1L))
})

test_that("update_sp_list() makes no request for empty settings", {
  requests <- local_mock_list_rest()

  update_sp_list(sp_list = new_fake_ms_list(), settings = sp_list_settings())

  expect_length(requests$calls, 0)
})

test_that("update_sp_list() checks settings", {
  requests <- local_mock_list_rest()
  library <- new_fake_ms_list(
    properties = list(id = "lib-1", list = list(template = "documentLibrary"))
  )

  expect_snapshot(error = TRUE, {
    update_sp_list(sp_list = new_fake_ms_list(), settings = "read only")
    update_sp_list(
      sp_list = library,
      settings = sp_list_settings(item_write = "none")
    )
  })
  expect_length(requests$calls, 0)
})
