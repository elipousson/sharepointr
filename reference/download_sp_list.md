# Download a SharePoint List

`download_sp_list()` downloads a SharePoint list to a CSV or XLSX file.
Since these files can't hold nested values, columns with more than one
value per item are simplified: the parts of a hyperlink or location
value become separate columns (e.g. `Link_Url` and `Link_Description`),
and multiple values (e.g. for a multiple choice, person, or lookup
column) are combined into one string separated by `"; "`, using the
display value (`LookupValue`) for person and lookup columns.
`keep_list_cols` is intended to allow the preservation of list columns
but it is not yet supported.

## Usage

``` r
download_sp_list(
  ...,
  new_path = "",
  sp_list = NULL,
  fileext = "csv",
  keep_list_cols = c("createdBy", "lastModifiedBy")
)
```

## Arguments

- ...:

  Arguments passed on to
  [`get_sp_list`](https://elipousson.github.io/sharepointr/reference/sp_list.md)

  `list_name,list_id`

  :   SharePoint List name or ID string.

  `as_data_frame`

  :   If `TRUE`, return a data frame with a "ms_list" column.
      [`get_sp_list()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
      returns a 1 row data frame and
      [`list_sp_lists()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
      returns a data frame with n rows or all lists available for the
      SharePoint site or drive. Defaults to `FALSE`. Ignored is
      `metadata = TRUE` as list metadata is always returned as a data
      frame.

  `metadata`

  :   **\[deprecated\]** If `TRUE`,
      [`get_sp_list()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
      applies the `get_column_info` method to the returned SharePoint
      list and returns a data frame with column metadata for the list.
      Use
      [`get_sp_list_metadata()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
      with `keep = "visible"` instead.

  `keep`

  :   One of "visible" (default), "all", "editable", or "external"
      (non-internal fields). Argument determines if the returned list
      metadata includes read only columns or hidden columns. Only "all"
      requests hidden columns, which the Graph API omits by default, so
      "visible", "editable", and "external" never include hidden
      columns.

  `select`

  :   Optional character vector of columnDefinition properties to
      return, e.g. `c("name", "displayName")`, to reduce the size of the
      response. Must be one of the columnDefinition properties
      documented by the Graph API, including the column type properties
      such as "text" or "lookup". Properties required by `keep` are
      added: "hidden" for "all", "readOnly" for "editable", and "name"
      for "external". If `NULL` (default), the Graph API default
      properties are returned, except that `keep = "all"` requests every
      known columnDefinition property (and "hidden") because the API
      only returns hidden columns when a selection is made. A property
      that the package does not list is not returned by `keep = "all"`.

  `drive_name,drive_id`

  :   SharePoint Drive name or ID passed to `get_drive` method for
      SharePoint site object.

  `drive`

  :   A `ms_drive` object. If `drive` is supplied, `drive_name` and
      `drive_id` are ignored.

  `site_url`

  :   A SharePoint site URL in the format "https://\[tenant
      name\].sharepoint.com/sites/\[site name\]". Any SharePoint item or
      document URL can also be parsed to build a site URL using the
      tenant and site name included in the URL.

  `site`

  :   A `ms_site` object. If `site` is supplied, `site_url`,
      `site_name`, and `site_id` are ignored.

  `filter`

  :   A string with [an OData
      expression](https://learn.microsoft.com/en-us/graph/query-parameters?tabs=http#filter-parameter)
      apply as a filter to the results. Learn more in the [Microsoft
      Graph API
      documentation](https://learn.microsoft.com/en-us/graph/filter-query-parameter)
      on using filter query parameters.

  `n`

  :   Maximum number of lists, plans, tasks, or other items to return.
      Defaults to `NULL` which sets n to `Inf`.

- new_path:

  Optional path to new file. If not `new_path` provided, the file name
  is pulled from the name of the SharePoint list using the provided
  `fileext`. If `new_path` is provided, `fileext` is ignored.

- sp_list:

  SharePoint list object. If supplied, all parameters supplied to `...`
  are ignored.

- fileext:

  File extension to use for output file. Must be `"csv"` or `"xlsx"`.

- keep_list_cols:

  Column names for those columns to maintain in a list format instead of
  attempting to convert to a character vector.

## Value

Invisibly returns the path to the downloaded file.
