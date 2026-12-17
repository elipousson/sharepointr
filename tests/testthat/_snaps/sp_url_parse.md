# sp_url_parse errors if a URL has no site name

    Code
      sp_url_parse(
        "https://contoso.sharepoint.com/sites/Planning/Shared%20Documents/file.csv")
    Condition
      Error in `sp_url_parse()`:
      ! Can't find a SharePoint site in <https://contoso.sharepoint.com/sites/Planning/Shared%20Documents/file.csv>.
      i Use a site URL, a link from "Copy link" in SharePoint, or a list or document library URL.
    Code
      sp_url_parse("https://contoso.sharepoint.us/sites/Team/Lists/Tasks")
    Condition
      Error in `sp_url_parse()`:
      ! Can't find a SharePoint site in <https://contoso.sharepoint.us/sites/Team/Lists/Tasks>.
      i Use a site URL, a link from "Copy link" in SharePoint, or a list or document library URL.

