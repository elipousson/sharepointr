# List SharePoint planner buckets

`list_sp_plan_buckets()` lists the buckets for a specified plan using
the `list_buckets` method.

## Usage

``` r
list_sp_plan_buckets(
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

- plan_title, plan_id:

  Planner title or ID. Exactly one of the two arguments must be
  supplied. Either can also be a Planner URL (e.g.
  `"https://planner.cloud.microsoft/ui/web/plan/{plan id}/view/board"`),
  which is used for the plan ID. A Planner URL doesn't include the site,
  so `site` or `site_url` is still required.

- ...:

  Additional arguments passed to
  [`get_sp_group()`](https://elipousson.github.io/sharepointr/reference/get_sp_group.md).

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

- plan:

  A `ms_plan` object. If `plan` is supplied, `plan_title`, `plan_id`,
  and any additional parameters passed to `...` are ignored.

- as_data_frame:

  If `TRUE` (default for `list_sp_plan_buckets()`), return a data frame
  of object properties with with a list column named "ms_plan_bucket"
  containing `ms_plan_task` objects. If `FALSE`, return a
  `ms_plan_bucket` object or list of `ms_plan_bucket` objects.

## Value

For `list_sp_plan_buckets()`, a list of `ms_plan_bucket` class objects
or a data frame with a list column named "ms_plan_task".

## See also

[Microsoft365R::ms_plan_task](https://rdrr.io/pkg/Microsoft365R/man/ms_plan_task.html)
