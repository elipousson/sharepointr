#' Upload an image for a list image or picture column
#'
#' [upload_sp_list_image()] uploads an image file to the folder SharePoint uses
#' for images in a list (`SiteAssets/Lists/{list id}`) and returns the value
#' to write to an image (thumbnail) column or a picture (hyperlinkOrPicture)
#' column with [create_sp_list_items()] or [update_sp_list_items()].
#'
#' - For an image column, the value is a JSON string that refers to the
#'   uploaded file (the format SharePoint uses). The Graph API doesn't accept
#'   an image URL for an image column.
#' - For a picture or hyperlink column, the value is a list with the `Url` of
#'   the uploaded file and a `Description`.
#'
#' The site must have a Site Assets library (most team and communication sites
#' do).
#'
#' @inheritParams create_sp_list_column
#' @param file Path to the image file to upload.
#' @param column_name Name of the image or picture column (the internal name
#'   or the display name).
#' @param file_name File name to use for the uploaded file. Defaults to the
#'   base name of `file`.
#' @param description Description for a picture column value. Defaults to
#'   `file_name`. Ignored for an image column.
#' @param overwrite If `FALSE` (default), error if a file named `file_name`
#'   was already uploaded for the list.
#' @returns For an image column, a JSON string. For a picture or hyperlink
#'   column, a list with `Url` and `Description` elements.
#' @examples
#' \dontrun{
#' logo <- upload_sp_list_image(
#'   "logo.png",
#'   column_name = "Logo",
#'   list_name = "Projects",
#'   site_url = "https://example.sharepoint.com/sites/team"
#' )
#'
#' create_sp_list_items(
#'   list(list(Title = "Project A", Logo = logo)),
#'   list_name = "Projects",
#'   site_url = "https://example.sharepoint.com/sites/team"
#' )
#' }
#' @export
upload_sp_list_image <- function(
  file,
  column_name,
  sp_list = NULL,
  ...,
  file_name = basename(file),
  description = file_name,
  overwrite = FALSE,
  list_name = NULL,
  site_url = NULL,
  site = NULL
) {
  call <- current_env()
  check_string(file, call = call)
  check_string(column_name, call = call)
  check_string(file_name, call = call)

  if (!file.exists(file)) {
    cli_abort("{.arg file} {.file {file}} doesn't exist.", call = call)
  }

  sp_list <- sp_list %||%
    .get_sp_list(
      list_name = list_name,
      site_url = site_url,
      site = site,
      as_data_frame = FALSE,
      ...,
      call = call
    )

  check_ms_obj(sp_list, "ms_list", call = call)

  column <- sp_list_image_column(sp_list, column_name, call = call)
  drive <- sp_site_assets_drive(sp_list, call = call)
  dest <- paste0("Lists/", sp_list[["properties"]][["id"]], "/", file_name)

  if (!overwrite) {
    existing <- tryCatch(drive$get_item(dest), error = function(cnd) NULL)

    if (!is.null(existing)) {
      cli_abort(
        c(
          "An image named {.file {file_name}} was already uploaded for this
          list.",
          "i" = "Use {.arg file_name} for a different name or
          {.code overwrite = TRUE} to replace it."
        ),
        call = call
      )
    }
  }

  drive$upload_file(file, dest)
  properties <- drive$get_item(dest)[["properties"]]
  web_url <- properties[["webUrl"]]

  if (identical(column[["type"]], "hyperlinkOrPicture")) {
    return(list(Url = web_url, Description = description))
  }

  sp_thumbnail_value(
    web_url = web_url,
    e_tag = properties[["eTag"]],
    file_name = file_name,
    column_name = column[["name"]],
    column_id = column[["id"]],
    call = call
  )
}

#' Get the name, id, and type of an image or picture column
#'
#' The Graph API doesn't return the type of thumbnail and hyperlinkOrPicture
#' columns so the type is filled in with `fill_sp_list_column_types()`.
#' @returns A list with `name`, `id`, and `type`. Errors if the column isn't
#'   in the list or isn't an image, picture, or hyperlink column.
#' @noRd
sp_list_image_column <- function(sp_list, column_name, call = caller_env()) {
  col_metadata <- .get_sp_list_metadata(
    sp_list = sp_list,
    as_data_frame = FALSE,
    call = call
  )

  col_names <- purrr::map_chr(col_metadata, \(x) x[["name"]] %||% NA)
  display_names <- purrr::map_chr(col_metadata, \(x) x[["displayName"]] %||% NA)
  i <- match(column_name, col_names)
  i <- if (is.na(i)) match(column_name, display_names) else i

  if (is.na(i)) {
    cli_abort(
      "Column {.field {column_name}} isn't in the list.",
      call = call
    )
  }

  col_metadata <- fill_sp_list_column_types(
    col_metadata,
    sp_list,
    names = col_names[[i]],
    call = call
  )
  column <- col_metadata[[i]]
  type <- column_type_key(column)

  if (!type %in% c("thumbnail", "hyperlinkOrPicture")) {
    cli_abort(
      c(
        "Column {.field {column_name}} isn't an image or picture column.",
        "i" = "The column type is {.val {type %||% 'unknown'}}."
      ),
      call = call
    )
  }

  list(name = column[["name"]], id = column[["id"]], type = type)
}

#' Get the drive for the Site Assets library of a list's site
#' @noRd
sp_site_assets_drive <- function(sp_list, call = caller_env()) {
  site <- sp_list_site(sp_list)
  lists <- site$do_operation(
    "lists",
    options = list(select = "id,name,system")
  )[["value"]]

  assets <- purrr::keep(lists, \(x) identical(x[["name"]], "SiteAssets"))

  if (length(assets) == 0) {
    cli_abort(
      "The site doesn't have a Site Assets library for list images.",
      call = call
    )
  }

  properties <- site$do_operation(
    paste0("lists/", assets[[1]][["id"]], "/drive")
  )

  Microsoft365R::ms_drive$new(
    sp_list[["token"]],
    sp_list[["tenant"]],
    properties
  )
}

#' Create the value for an image (thumbnail) column
#'
#' The value is a JSON string with the uploaded file's unique id (from the
#' `eTag`, e.g. `"{9A6A2E55-...},1"`), location, and the column name and id.
#' @noRd
sp_thumbnail_value <- function(
  web_url,
  e_tag,
  file_name,
  column_name,
  column_id,
  call = caller_env()
) {
  id <- tolower(sub("^\"?\\{([0-9A-Fa-f-]+)\\}.*$", "\\1", e_tag %||% ""))

  if (!grepl("^[0-9a-f-]{36}$", id)) {
    cli_abort(
      "Can't get the id of the uploaded file from its eTag {.val {e_tag}}.",
      call = call
    )
  }

  server_url <- sub("^(https://[^/]+).*$", "\\1", web_url)

  as.character(jsonlite::toJSON(
    list(
      type = "thumbnail",
      fileName = file_name,
      nativeFile = set_names(list(), character(0)),
      fieldName = column_name,
      serverUrl = server_url,
      fieldId = column_id,
      serverRelativeUrl = utils::URLdecode(substring(
        web_url,
        nchar(server_url) + 1
      )),
      id = id
    ),
    auto_unbox = TRUE
  ))
}
