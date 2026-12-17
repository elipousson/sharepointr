#' List the permissions on a SharePoint list or list item
#'
#' [list_sp_permissions()] returns who has access to a list, or to one item in
#' a list, with the Microsoft Graph API (`GET lists/{id}/permissions` or
#' `GET lists/{id}/items/{id}/permissions`). The result includes SharePoint
#' groups, users, Microsoft Entra groups, applications, and sharing links.
#'
#' Notes:
#'
#' - Graph reports coarse roles (`"read"`, `"write"`, `"owner"`), not the
#'   SharePoint permission level names (e.g. `"Contribute"` or `"Edit"`).
#' - Graph returns permissions for users who can't list role assignments with
#'   the SharePoint REST API (which needs the Enumerate Permissions right, held
#'   by site owners).
#' - `principal_id` is the SharePoint principal id (the site user or site
#'   group id), the id used to add or remove a role assignment with the
#'   SharePoint REST API. It is `NA` for sharing links and applications.
#'
#' @inheritParams list_sp_list_views
#' @param item_id Optional list item id. If supplied, list the permissions on
#'   that item instead of the list.
#' @returns A data frame with one row per permission and role and the
#'   columns:
#'   - `id`: Graph permission id.
#'   - `principal_type`: `"sharepoint_group"`, `"user"`, `"group"` (a Microsoft
#'     Entra or Microsoft 365 group), `"application"`, or `"link"` (a sharing
#'     link).
#'   - `principal_name`: Display name.
#'   - `principal_id`: SharePoint principal id (integer).
#'   - `entra_id`: Microsoft Entra object id for a user, group, or
#'     application.
#'   - `email`, `login_name`: Email and SharePoint login (claims) name.
#'   - `role`: `"read"`, `"write"`, `"owner"`, or another role Graph reports.
#'   - `inherited`: `TRUE` if the permission is inherited from the parent (the
#'     site for a list, the list or folder for an item).
#'   - `link_type`, `link_scope`, `link_url`: For sharing links, the link type
#'     (e.g. `"view"` or `"edit"`), scope (e.g. `"organization"` or
#'     `"users"`), and URL.
#'
#'   The data frame always has these columns, even if there are no
#'   permissions. Missing values are `NA`.
#' @keywords lists
#' @examples
#' \dontrun{
#' list_sp_permissions(list_name = "Projects", site_url = "<SharePoint site url>")
#'
#' list_sp_permissions(
#'   list_name = "Projects",
#'   item_id = 12,
#'   site_url = "<SharePoint site url>"
#' )
#' }
#' @export
list_sp_permissions <- function(
  sp_list = NULL,
  ...,
  item_id = NULL,
  list_name = NULL,
  site_url = NULL,
  site = NULL
) {
  call <- current_env()
  check_sp_item_id(item_id, call = call)

  sp_list <- get_view_sp_list(
    sp_list,
    ...,
    list_name = list_name,
    site_url = site_url,
    site = site,
    call = call
  )

  op <- if (is.null(item_id)) {
    "permissions"
  } else {
    paste0("items/", item_id, "/permissions")
  }

  permissions <- sp_graph_get_all(sp_list, op)

  sp_permissions_as_table(permissions)
}

#' Check an optional single list item id
#' @noRd
check_sp_item_id <- function(
  item_id,
  arg = caller_arg(item_id),
  call = caller_env()
) {
  if (is.null(item_id)) {
    return(invisible(NULL))
  }

  is_valid <- length(item_id) == 1 &&
    !is.na(item_id) &&
    (is_integerish(item_id) || (is.character(item_id) && nzchar(item_id)))

  if (!is_valid) {
    cli_abort(
      "{.arg {arg}} must be a single list item id, not {.obj_type_friendly {item_id}}.",
      call = call
    )
  }

  invisible(NULL)
}

#' Get every value of a paged Graph collection for a Microsoft365R object
#'
#' Follows `@odata.nextLink` until there are no more pages. Meant for short
#' collections (e.g. permissions) where a pager isn't worth it.
#' @returns A list of the `value` elements of every page.
#' @noRd
sp_graph_get_all <- function(ms_obj, op, options = list()) {
  resp <- ms_obj$do_operation(op, options = options)
  values <- resp[["value"]]
  next_link <- resp[["@odata.nextLink"]]

  while (!is.null(next_link)) {
    resp <- AzureGraph::call_graph_url(ms_obj[["token"]], next_link)
    values <- c(values, resp[["value"]])
    next_link <- resp[["@odata.nextLink"]]
  }

  values
}

#' Prototype for a data frame of permissions
#' @noRd
sp_permissions_ptype <- function() {
  vctrs::data_frame(
    id = character(),
    principal_type = character(),
    principal_name = character(),
    principal_id = integer(),
    entra_id = character(),
    email = character(),
    login_name = character(),
    role = character(),
    inherited = logical(),
    link_type = character(),
    link_scope = character(),
    link_url = character()
  )
}

#' Convert Graph permission resources to a data frame
#'
#' One row per permission and role (a permission can have more than one role).
#' @noRd
sp_permissions_as_table <- function(permissions) {
  ptype <- sp_permissions_ptype()

  if (length(permissions) == 0) {
    return(ptype)
  }

  rows <- purrr::map(permissions, sp_permission_as_row)
  vctrs::vec_rbind(ptype, !!!rows)
}

#' Convert one Graph permission resource to data frame rows
#' @noRd
sp_permission_as_row <- function(permission) {
  principal <- sp_permission_principal(permission)
  link <- permission[["link"]]
  roles <- as.character(unlist(permission[["roles"]]))

  if (length(roles) == 0) {
    roles <- NA_character_
  }

  vctrs::data_frame(
    id = permission[["id"]] %||% NA_character_,
    principal_type = principal[["type"]],
    principal_name = principal[["name"]] %||% NA_character_,
    principal_id = as.integer(principal[["principal_id"]] %||% NA),
    entra_id = principal[["entra_id"]] %||% NA_character_,
    email = principal[["email"]] %||% NA_character_,
    login_name = principal[["login_name"]] %||% NA_character_,
    role = roles,
    # Graph only includes `inheritedFrom` on inherited permissions (it may be
    # an empty object)
    inherited = "inheritedFrom" %in% names(permission),
    link_type = link[["type"]] %||% NA_character_,
    link_scope = link[["scope"]] %||% NA_character_,
    link_url = link[["webUrl"]] %||% NA_character_
  )
}

#' Get the principal of a Graph permission resource
#'
#' `grantedToV2` holds a `siteGroup` (SharePoint group), a `user` or `group`
#' (Microsoft Entra) with a matching `siteUser`, or an `application`. Sharing
#' links have a `link` instead (and list the users who used the link in
#' `grantedToIdentitiesV2`).
#' @noRd
sp_permission_principal <- function(permission) {
  granted <- permission[["grantedToV2"]] %||% list()
  site_user <- granted[["siteUser"]]

  if (!is.null(permission[["link"]])) {
    return(list(type = "link"))
  }

  if (!is.null(granted[["siteGroup"]])) {
    group <- granted[["siteGroup"]]
    return(list(
      type = "sharepoint_group",
      name = group[["displayName"]],
      principal_id = group[["id"]],
      login_name = group[["loginName"]]
    ))
  }

  if (!is.null(granted[["application"]])) {
    app <- granted[["application"]]
    return(list(
      type = "application",
      name = app[["displayName"]],
      entra_id = app[["id"]]
    ))
  }

  type <- if (!is.null(granted[["group"]])) "group" else "user"
  identity <- granted[[type]] %||% list()

  list(
    type = type,
    name = identity[["displayName"]] %||% site_user[["displayName"]],
    principal_id = site_user[["id"]],
    entra_id = identity[["id"]],
    email = identity[["email"]] %||% site_user[["email"]],
    login_name = site_user[["loginName"]]
  )
}
