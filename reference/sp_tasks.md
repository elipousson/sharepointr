# Get a SharePoint task or list tasks from a planner

`get_sp_task()` gets an individual planner task using the `get_task`
method. `list_sp_tasks()` lists the tasks for a specified plan using the
`list_tasks` method.

## Usage

``` r
get_sp_task(
  task_title = NULL,
  task_id = NULL,
  ...,
  plan_title = NULL,
  plan_id = NULL,
  plan = NULL,
  as_data_frame = FALSE
)

list_sp_tasks(
  plan_title = NULL,
  plan_id = NULL,
  ...,
  filter = NULL,
  n = NULL,
  plan = NULL,
  as_data_frame = TRUE
)
```

## Arguments

- task_title, task_id:

  Planner task title and id. Exactly one of `task_title` and `task_id`
  must be supplied. `task_id` can also be a Planner task URL (e.g.
  `"https://planner.cloud.microsoft/ui/web/v1/plan/{plan id}/view/board/task/{task id}"`),
  which is also used for the plan ID if `plan`, `plan_title`, and
  `plan_id` aren't supplied.

- ...:

  Additional arguments passed to
  [`get_sp_group()`](https://elipousson.github.io/sharepointr/reference/get_sp_group.md).

- plan_title, plan_id:

  Planner title or ID. Exactly one of the two arguments must be
  supplied. Either can also be a Planner URL (e.g.
  `"https://planner.cloud.microsoft/ui/web/plan/{plan id}/view/board"`),
  which is used for the plan ID. A Planner URL doesn't include the site,
  so `site` or `site_url` is still required.

- plan:

  A `ms_plan` object. If `plan` is supplied, `plan_title`, `plan_id`,
  and any additional parameters passed to `...` are ignored.

- as_data_frame:

  If `TRUE` (default for `list_sp_tasks()`), return a data frame of
  object properties with with a list column named "ms_plan_task"
  containing `ms_plan_task` objects. If `FALSE` (default
  `get_sp_task()`), return a `ms_plan_task` object or list of
  `ms_plan_task` objects.

- filter:

  A string with [an OData
  expression](https://learn.microsoft.com/en-us/graph/query-parameters?tabs=http#filter-parameter)
  apply as a filter to the results. Learn more in the [Microsoft Graph
  API
  documentation](https://learn.microsoft.com/en-us/graph/filter-query-parameter)
  on using filter query parameters.

- n:

  Maximum number of lists, plans, tasks, or other items to return.
  Defaults to `NULL` which sets n to `Inf`.

## Value

For `list_sp_tasks()`, a list of `ms_plan_task` class objects or a data
frame with a list column named "ms_plan_task".

## See also

[Microsoft365R::ms_plan_task](https://rdrr.io/pkg/Microsoft365R/man/ms_plan_task.html)
