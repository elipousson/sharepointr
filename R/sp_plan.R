#' Get a SharePoint plan or list SharePoint plans
#'
#' [get_sp_plan()] returns a single `ms_plan` object using the `get_plan`
#' method. [list_sp_plans()] returns a data frame with plan properties or a list
#' of `ms_plan` objects.
#'
#' @name sp_plan
#' @inheritParams get_sp_group
#' @param as_data_frame If `TRUE` (default for [list_sp_plans()]), return a data
#'   frame with the plan title, id, creation date/time, and owner ID with a list
#'   column named "ms_plan" containing `ms_plan` objects. If `FALSE` (default
#'   [get_sp_plan()]), return a `ms_plan` object or list of `ms_plan` objects.
#' @seealso [Microsoft365R::ms_plan]
#' @keywords plans
NULL

#' @rdname sp_plan
#' @name get_sp_plan
#' @param plan_title,plan_id Planner title or ID. Exactly one of the two
#'   arguments must be supplied. Either can also be a Planner URL (e.g.
#'   `"https://planner.cloud.microsoft/ui/web/plan/{plan id}/view/board"`),
#'   which is used for the plan ID. A Planner URL doesn't include the site, so
#'   `site` or `site_url` is still required.
#' @inheritParams Microsoft365R::ms_plan
#' @returns For [get_sp_plan()], a `ms_plan` class object or a 1 row data frame
#'   with a "ms_plan" column.
#' @export
get_sp_plan <- function(
  plan_title = NULL,
  plan_id = NULL,
  ...,
  site = NULL,
  site_url = NULL,
  as_data_frame = FALSE
) {
  # Exported functions don't have a `call` argument: errors are reported from
  # this function's frame. `call` is passed to helpers (also inside lambdas,
  # where `caller_env()` would be the lambda).
  call <- current_env()
  plan_id <- sp_plan_id_from_url(plan_title, plan_id, call = call)
  if (is_url(plan_title)) {
    plan_title <- NULL
  }

  grp <- get_sp_group(
    site = site,
    site_url = site_url,
    ...
  )

  check_exclusive_strings(plan_title, plan_id, call = call)

  plan <- grp$get_plan(
    plan_title = plan_title,
    plan_id = plan_id
  )

  if (!as_data_frame) {
    return(plan)
  }

  ms_obj_list_as_data_frame(
    plan,
    obj_col = "ms_plan",
    .error_call = call
  )
}


#' @rdname sp_plan
#' @name list_sp_plans
#' @param ... Additional arguments passed to [get_sp_group()].
#' @inheritParams ms_graph_arg_terms
#' @returns For [list_sp_plans()], A list of `ms_plan` class objects or a data
#'   frame with a list column named "ms_plan".
#' @export
list_sp_plans <- function(
  ...,
  filter = NULL,
  n = NULL,
  site = NULL,
  as_data_frame = TRUE
) {
  call <- current_env()
  grp <- get_sp_group(
    ...,
    site = site
  )

  check_ms_obj(grp, "az_group", call = call)

  plan_list <- grp$list_plans(
    filter = filter,
    n = n %||% Inf
  )

  if (!as_data_frame) {
    return(plan_list)
  }

  ms_obj_list_as_data_frame(
    plan_list,
    obj_col = "ms_plan",
    .error_call = call
  )
}

#' Get a plan id from a Planner URL
#'
#' @returns The plan id parsed from `plan_title` or `plan_id` if either is a
#'   Planner URL, and otherwise `plan_id`. Errors if a URL isn't a Planner URL
#'   or both arguments are supplied.
#' @noRd
sp_plan_id_from_url <- function(plan_title, plan_id, call = caller_env()) {
  url <- c(plan_title, plan_id)[is_url(c(plan_title, plan_id))]

  if (length(url) == 0) {
    return(plan_id)
  }

  check_exclusive_strings(plan_title, plan_id, call = call)

  if (!is_planner_url(url)) {
    cli_abort(
      c(
        "{.url {url}} isn't a Planner URL.",
        "i" = "Use {.arg site_url} for a SharePoint site URL."
      ),
      call = call
    )
  }

  sp_planner_url_parse(url, call = call)[["plan_id"]]
}
