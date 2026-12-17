# List the permissions on a SharePoint list or list item

`list_sp_permissions()` returns who has access to a list, or to one item
in a list, with the Microsoft Graph API (`GET lists/{id}/permissions` or
`GET lists/{id}/items/{id}/permissions`). The result includes SharePoint
groups, users, Microsoft Entra groups, applications, and sharing links.

## Usage

``` r
list_sp_permissions(
  sp_list = NULL,
  ...,
  item_id = NULL,
  list_name = NULL,
  site_url = NULL,
  site = NULL
)
```

## Arguments

- sp_list:

  A `ms_list` object. If `NULL`, the list is retrieved with
  [`get_sp_list()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  using `list_name` and any additional arguments passed to `...`.

- ...:

  Additional arguments passed to
  [`get_sp_list()`](https://elipousson.github.io/sharepointr/reference/sp_list.md)
  if `sp_list` is `NULL`.

- item_id:

  Optional list item id. If supplied, list the permissions on that item
  instead of the list.

- list_name:

  List name or URL. Used to get the list if `sp_list` is `NULL`.

- site_url:

  A SharePoint site URL in the format "https://\[tenant
  name\].sharepoint.com/sites/\[site name\]". Any SharePoint item or
  document URL can also be parsed to build a site URL using the tenant
  and site name included in the URL.

- site:

  A `ms_site` object. If `site` is supplied, `site_url`, `site_name`,
  and `site_id` are ignored.

## Value

A data frame with one row per permission and role and the columns:

- `id`: Graph permission id.

- `principal_type`: `"sharepoint_group"`, `"user"`, `"group"` (a
  Microsoft Entra or Microsoft 365 group), `"application"`, or `"link"`
  (a sharing link).

- `principal_name`: Display name.

- `principal_id`: SharePoint principal id (integer).

- `entra_id`: Microsoft Entra object id for a user, group, or
  application.

- `email`, `login_name`: Email and SharePoint login (claims) name.

- `role`: `"read"`, `"write"`, `"owner"`, or another role Graph reports.

- `inherited`: `TRUE` if the permission is inherited from the parent
  (the site for a list, the list or folder for an item).

- `link_type`, `link_scope`, `link_url`: For sharing links, the link
  type (e.g. `"view"` or `"edit"`), scope (e.g. `"organization"` or
  `"users"`), and URL.

The data frame always has these columns, even if there are no
permissions. Missing values are `NA`.

## Details

Notes:

- Graph reports coarse roles (`"read"`, `"write"`, `"owner"`), not the
  SharePoint permission level names (e.g. `"Contribute"` or `"Edit"`).

- Graph returns permissions for users who can't list role assignments
  with the SharePoint REST API (which needs the Enumerate Permissions
  right, held by site owners).

- `principal_id` is the SharePoint principal id (the site user or site
  group id), the id used to add or remove a role assignment with the
  SharePoint REST API. It is `NA` for sharing links and applications.

## Examples

``` r
if (FALSE) { # \dontrun{
list_sp_permissions(list_name = "Projects", site_url = "<SharePoint site url>")

list_sp_permissions(
  list_name = "Projects",
  item_id = 12,
  site_url = "<SharePoint site url>"
)
} # }
```
