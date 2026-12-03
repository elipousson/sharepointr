# Probe how Person, MultiChoice, DateTime, Boolean and Lookup-id field values
# look in listItemVersion `fields`, and what happens when a field is cleared.
pkgload::load_all(quiet = TRUE)
empty_obj <- structure(list(), names = character())
sp_list <- suppressMessages(create_sp_list(
  paste0("sharepointr-test-item-versions2-", as.integer(Sys.time())),
  description = "Temporary list for sharepointr list item version tests",
  site_url = "https://bmore.sharepoint.com/sites/DOP-CIP/"
))
add_col <- function(...) {
  sp_list$do_operation("columns", body = list(...), encode = "json", http_verb = "POST")
}
tryCatch(
  {
    add_col(name = "Tags", choice = list(choices = list("x", "y", "z"), displayAs = "checkBoxes", allowTextEntry = FALSE))
    add_col(name = "Owner", personOrGroup = empty_obj)
    add_col(name = "Due", dateTime = list(format = "dateOnly"))
    add_col(name = "Done", boolean = empty_obj)
    me <- sp_list$do_operation("items", body = list(fields = list(Title = "x")), encode = "json", http_verb = "POST")
    id <- me$id
    patch <- function(fields) {
      Sys.sleep(1)
      sp_list$do_operation(paste0("items/", id), body = list(fields = fields), encode = "json", http_verb = "PATCH")
    }
    uid <- AzureGraph::get_graph_login()$token # force login
    editor <- sp_list$do_operation(paste0("items/", id))$createdBy$user
    str(editor)
    lookup_id <- sp_list$do_operation(paste0("items/", id, "/fields"))$AuthorLookupId
    patch(list(
      Tags = list("x", "y"), `Tags@odata.type` = "Collection(Edm.String)",
      OwnerLookupId = lookup_id, Due = "2026-12-25T00:00:00Z", Done = TRUE
    ))
    patch(list(Tags = list("z"), `Tags@odata.type` = "Collection(Edm.String)", Done = FALSE))
    patch(list(OwnerLookupId = NULL, Due = NULL))
    r <- sp_list$do_operation(paste0("items/", id, "/versions"))
    for (v in r$value) {
      cat("\n== version", v$id, "\n")
      str(v$fields[setdiff(names(v$fields), c("Edit", "ItemChildCount", "FolderChildCount", grep("^_Compliance|^App|Attach", names(v$fields), value = TRUE)))])
    }
  },
  finally = try(sp_list$delete(confirm = FALSE))
)
