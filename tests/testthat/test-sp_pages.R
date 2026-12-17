test_that("list_sp_pages works", {
  test_site_url <- skip_if_no_test_site()

  sp_site_pages <- list_sp_pages(
    site_url = test_site_url
  )

  expect_s3_class(
    sp_site_pages,
    "data.frame"
  )
})

test_that("list_sp_pages combines pages with different lastModifiedBy fields", {
  site <- structure(new.env(), class = c("ms_site", "ms_object"))
  site$do_operation <- function(op, ...) {
    list(
      value = list(
        list(
          id = "1",
          name = "a.aspx",
          createdBy = list(user = list(displayName = "A")),
          lastModifiedBy = list(user = list(displayName = "A", email = "a@x"))
        ),
        list(
          id = "2",
          name = "b.aspx",
          createdBy = list(user = list(displayName = "B")),
          lastModifiedBy = list(user = list(displayName = "B"))
        )
      )
    )
  }

  pages <- list_sp_pages(site = site)

  expect_identical(pages[["name"]], c("a.aspx", "b.aspx"))
  expect_type(pages[["lastModifiedBy"]], "list")
})
