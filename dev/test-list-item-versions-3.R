# Live check of list_sp_list_item_versions() / get_sp_list_item_version()
pkgload::load_all(quiet = TRUE)
empty_obj <- structure(list(), names = character())
sp_list <- suppressMessages(create_sp_list(
  paste0("sharepointr-test-item-versions3-", as.integer(Sys.time())),
  site_url = "https://bmore.sharepoint.com/sites/DOP-CIP/"
))
add_col <- function(...) sp_list$do_operation("columns", body = list(...), encode = "json", http_verb = "POST")
tryCatch(
  {
    add_col(name = "ProjectStatus", displayName = "Project Status", choice = list(choices = list("A", "B")))
    add_col(name = "Tags", choice = list(choices = list("x", "y", "z"), displayAs = "checkBoxes"))
    add_col(name = "Owner", personOrGroup = empty_obj)
    item <- sp_list$do_operation("items", body = list(fields = list(Title = "a", ProjectStatus = "A")), encode = "json", http_verb = "POST")
    id <- item$id
    patch <- function(f) { Sys.sleep(1); sp_list$do_operation(paste0("items/", id), body = list(fields = f), encode = "json", http_verb = "PATCH") }
    patch(list(Title = "b", Tags = list("x", "y"), `Tags@odata.type` = "Collection(Edm.String)"))
    patch(list(ProjectStatus = "B", OwnerLookupId = sp_list$do_operation(paste0("items/", id, "/fields"))$AuthorLookupId))
    options(width = 200)
    print(tibble::as_tibble(list_sp_list_item_versions(id, sp_list = sp_list)))
    print(tibble::as_tibble(list_sp_list_item_versions(id, sp_list = sp_list, display_names = TRUE, item_cols = "summary")))
    print(tibble::as_tibble(list_sp_list_item_versions(id, sp_list = sp_list, fields = c("Title", "Tags"), n = 2, item_cols = "none")))
    print(tibble::as_tibble(get_sp_list_item_version("1.0", id, sp_list = sp_list, system_fields = TRUE)))
    print(tibble::as_tibble(list_sp_list_item_versions(id, sp_list = sp_list, modified_between = c(Sys.Date(), NA), fields = FALSE)))
  },
  finally = try(sp_list$delete(confirm = FALSE))
)
