# Upload an image for a list image or picture column

`upload_sp_list_image()` uploads an image file to the folder SharePoint
uses for images in a list (`SiteAssets/Lists/{list id}`) and returns the
value to write to an image (thumbnail) column or a picture
(hyperlinkOrPicture) column with
[`create_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md)
or
[`update_sp_list_items()`](https://elipousson.github.io/sharepointr/reference/create_sp_list_items.md).

## Usage

``` r
upload_sp_list_image(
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
)
```

## Arguments

- file:

  Path to the image file to upload.

- column_name:

  Name of the image or picture column (the internal name or the display
  name).

- sp_list:

  A `ms_list` object. If supplied, `list_name`, `list_id`, `site_url`,
  `site`, `drive_name`, `drive_id`, `drive`, and any additional
  parameters passed to `...` are all ignored.

- ...:

  Additional parameters passed to
  [`get_sp_site()`](https://elipousson.github.io/sharepointr/reference/sp_site.md)
  or
  [`Microsoft365R::get_sharepoint_site()`](https://rdrr.io/pkg/Microsoft365R/man/client.html).

- file_name:

  File name to use for the uploaded file. Defaults to the base name of
  `file`.

- description:

  Description for a picture column value. Defaults to `file_name`.
  Ignored for an image column.

- overwrite:

  If `FALSE` (default), error if a file named `file_name` was already
  uploaded for the list.

- list_name:

  List name. Required if `sp_list` is `NULL`.

- site_url:

  A SharePoint site URL in the format "https://\[tenant
  name\].sharepoint.com/sites/\[site name\]". Any SharePoint item or
  document URL can also be parsed to build a site URL using the tenant
  and site name included in the URL.

- site:

  A `ms_site` object. If `site` is supplied, `site_url`, `site_name`,
  and `site_id` are ignored.

## Value

For an image column, a JSON string. For a picture or hyperlink column, a
list with `Url` and `Description` elements.

## Details

- For an image column, the value is a JSON string that refers to the
  uploaded file (the format SharePoint uses). The Graph API doesn't
  accept an image URL for an image column.

- For a picture or hyperlink column, the value is a list with the `Url`
  of the uploaded file and a `Description`.

The site must have a Site Assets library (most team and communication
sites do).

## Examples

``` r
if (FALSE) { # \dontrun{
logo <- upload_sp_list_image(
  "logo.png",
  column_name = "Logo",
  list_name = "Projects",
  site_url = "https://example.sharepoint.com/sites/team"
)

create_sp_list_items(
  list(list(Title = "Project A", Logo = logo)),
  list_name = "Projects",
  site_url = "https://example.sharepoint.com/sites/team"
)
} # }
```
