# Probe the Graph listItemVersion endpoints on a temporary list
#
# Creates a scratch list with a few column types, edits one item several times,
# then records the shape of `items/{id}/versions` responses (list, get, $top,
# paging, field value shapes, `fields` expansion) before deleting the list.
pkgload::load_all(quiet = TRUE)
site_url <- "https://bmore.sharepoint.com/sites/DOP-CIP/"

sp_list <- suppressMessages(create_sp_list(
  paste0("sharepointr-test-item-versions-", as.integer(Sys.time())),
  description = "Temporary list for sharepointr list item version tests",
  site_url = site_url
))

# An empty `list()` serializes to `[]`, which Graph rejects
empty_obj <- structure(list(), names = character())

probe <- function(label, expr) {
  cat("\n---", label, "---\n")
  tryCatch(
    expr,
    error = \(e) cat("ERROR:", gsub("\\s+", " ", conditionMessage(e)), "\n")
  )
}

tryCatch(
  {
    cat("api version:", getOption("azure_graph_api_version"), "\n")

    probe("add columns", {
      sp_list$do_operation(
        "columns",
        body = list(name = "Status", choice = list(choices = list("A", "B", "C"))),
        encode = "json",
        http_verb = "POST"
      )
      sp_list$do_operation(
        "columns",
        body = list(name = "Notes", text = list(allowMultipleLines = TRUE)),
        encode = "json",
        http_verb = "POST"
      )
      sp_list$do_operation(
        "columns",
        body = list(name = "Amount", number = empty_obj),
        encode = "json",
        http_verb = "POST"
      )
      sp_list$do_operation(
        "columns",
        body = list(name = "Owner", personOrGroup = empty_obj),
        encode = "json",
        http_verb = "POST"
      )
      cat("ok\n")
    })

    item <- sp_list$create_item(
      Title = "v1", Status = "A", Notes = "first", Amount = 1
    )
    id <- item$properties$id
    cat("item id:", id, "\n")

    edits <- list(
      list(Title = "v2", Status = "B"),
      list(Notes = "second edit", Amount = 2),
      list(Status = "C", Amount = 3.5),
      list(Title = "v5")
    )
    for (fields in edits) {
      Sys.sleep(1)
      item$do_operation(
        body = list(fields = fields),
        encode = "json",
        http_verb = "PATCH"
      )
    }

    path <- paste0("items/", id, "/versions")

    probe("list versions (default)", {
      r <- sp_list$do_operation(path)
      cat("names:", names(r), "\n")
      cat("n:", length(r$value), "\n")
      str(r$value[[1]], max.level = 4)
      cat("ids:", vapply(r$value, `[[`, "", "id"), "\n")
      cat(
        "times:",
        vapply(r$value, `[[`, "", "lastModifiedDateTime"),
        "\n"
      )
    })

    probe("list versions with $expand=fields", {
      r <- sp_list$do_operation(path, options = list(`$expand` = "fields"))
      str(r$value[[1]], max.level = 4)
      cat("fields in oldest:\n")
      str(r$value[[length(r$value)]]$fields)
    })

    probe("list versions with $top=2", {
      r <- sp_list$do_operation(path, options = list(`$top` = 2))
      cat("n:", length(r$value), "nextLink:", !is.null(r$`@odata.nextLink`), "\n")
    })

    probe("get version 1.0", {
      r <- sp_list$do_operation(paste0(path, "/1.0"))
      str(r, max.level = 4)
    })

    probe("get version 1.0 fields (no expand)", {
      r <- sp_list$do_operation(paste0(path, "/1.0/fields"))
      str(r)
    })

    probe("get current version", {
      r <- sp_list$do_operation(paste0(path, "/current"))
      str(r, max.level = 3)
    })

    probe("item$do_operation('versions') on ms_list_item", {
      r <- item$do_operation("versions")
      cat("n:", length(r$value), "\n")
    })

    probe("v1.0 endpoint", {
      old <- options(azure_graph_api_version = "v1.0")
      on.exit(options(old))
      r <- sp_list$do_operation(path, options = list(`$expand` = "fields"))
      cat("n:", length(r$value), "\n")
      str(r$value[[1]], max.level = 3)
    })

    probe("select columns with $expand=fields($select=Title,Status)", {
      r <- sp_list$do_operation(
        path,
        options = list(`$expand` = "fields($select=Title,Status)")
      )
      str(r$value[[1]]$fields)
    })

    probe("person field version shape", {
      me <- sp_list$do_operation("columns")$value |>
        purrr::keep(\(x) x$displayName == "Owner")
      cat("Owner column internal name:", me[[1]]$name, "\n")
    })
  },
  finally = {
    cat("\nDeleting scratch list\n")
    try(sp_list$delete(confirm = FALSE))
  }
)
