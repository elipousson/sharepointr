test_that("read_sharepoint works", {
  skip_if_not_installed("officer")
  test_doc_url <- local_test_file(
    system.file("doc_examples", "example.docx", package = "officer"),
    type = "w"
  )[["url"]]

  rdocx_out <- suppressWarnings(
    read_sharepoint(test_doc_url)
  )

  expect_s3_class(
    rdocx_out,
    "rdocx"
  )
})

test_that("read_sharepoint reads a list", {
  sp_list <- local_test_list()
  marker <- sp_test_marker("read-sharepoint")
  create_sp_list_item(.sp_list = sp_list, Title = marker, Text = marker)

  list_df_out <- read_sharepoint(sp_list[["properties"]][["webUrl"]])

  expect_s3_class(list_df_out, "data.frame")
  expect_contains(list_df_out[["Text"]], marker)
})
