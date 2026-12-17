# Graph permission resources shaped like live responses (see
# dev/test-permissions-read.R), with a fictional tenant

graph_site_group_permission <- function(name, id, role, inherited = FALSE) {
  permission <- list(
    id = paste0("sg-", id),
    roles = list(role),
    shareId = paste0("sg-", id),
    grantedToV2 = list(
      siteGroup = list(displayName = name, id = as.character(id), loginName = name),
      sharePointGroup = list(
        id = paste0("spg-", id),
        title = name,
        principalId = as.character(id)
      )
    ),
    grantedTo = list(user = list(displayName = name))
  )

  if (inherited) {
    permission$inheritedFrom <- rlang::set_names(list(), character(0))
  }

  permission
}

graph_user_permission <- function(type = c("user", "group"), role = "owner") {
  type <- match.arg(type)
  identity <- list(
    `@odata.type` = "#microsoft.graph.sharePointIdentity",
    displayName = if (type == "user") "Ann Analyst" else "Team Owners",
    email = if (type == "user") "ann@contoso.com" else "team@contoso.com",
    id = if (type == "user") "entra-user-1" else "entra-group-1"
  )
  login <- if (type == "user") {
    "i:0#.f|membership|ann@contoso.com"
  } else {
    "c:0o.c|federateddirectoryclaimprovider|entra-group-1_o"
  }

  list(
    id = paste0("perm-", type),
    roles = list(role),
    shareId = paste0("perm-", type),
    grantedToV2 = rlang::set_names(
      list(
        identity,
        list(
          displayName = identity$displayName,
          email = identity$email,
          id = if (type == "user") "287" else "8",
          loginName = login
        )
      ),
      c(type, "siteUser")
    ),
    grantedTo = list(user = list(displayName = identity$displayName))
  )
}

graph_link_permission <- list(
  id = "link-1",
  roles = list("read"),
  shareId = "u!abc",
  hasPassword = FALSE,
  grantedToIdentitiesV2 = list(
    list(user = list(displayName = "Ann Analyst", id = "entra-user-1"))
  ),
  link = list(
    scope = "organization",
    type = "view",
    webUrl = "https://contoso.sharepoint.com/:l:/s/Team/abc",
    preventsDownload = FALSE
  )
)

graph_app_permission <- list(
  id = "app-1",
  roles = list("write", "read"),
  grantedToV2 = list(
    application = list(id = "entra-app-1", displayName = "Time Manager App")
  )
)

# A fake `ms_list` whose `do_operation()` records the operation and returns
# `pages` one at a time (later pages through a mocked `call_graph_url()`)
local_fake_permissions_list <- function(pages, env = parent.frame()) {
  requests <- new.env()
  requests$ops <- character()
  requests$urls <- character()

  page <- function(i) {
    resp <- list(value = pages[[i]])
    if (i < length(pages)) {
      resp[["@odata.nextLink"]] <- paste0("https://graph/next/", i + 1)
    }
    resp
  }

  sp_list <- new_fake_ms_list(
    token = "fake-token",
    do_operation = function(op, ..., options = list()) {
      requests$ops <- c(requests$ops, op)
      page(1)
    }
  )

  local_mocked_bindings(
    call_graph_url = function(token, url, ...) {
      requests$urls <- c(requests$urls, url)
      page(as.integer(sub(".*/", "", url)))
    },
    .package = "AzureGraph",
    .env = env
  )

  list(sp_list = sp_list, requests = requests)
}

test_that("list_sp_permissions() returns one row per permission and role", {
  fake <- local_fake_permissions_list(list(list(
    graph_link_permission,
    graph_site_group_permission("Team Owners", 3, "owner"),
    graph_site_group_permission("Team Visitors", 4, "read"),
    graph_user_permission("group"),
    graph_user_permission("user", role = "write"),
    graph_app_permission
  )))

  out <- list_sp_permissions(fake$sp_list)

  expect_identical(fake$requests$ops, "permissions")
  expect_identical(names(out), names(sharepointr:::sp_permissions_ptype()))
  expect_identical(
    out$principal_type,
    c(
      "link", "sharepoint_group", "sharepoint_group", "group", "user",
      "application", "application"
    )
  )
  expect_identical(
    out$principal_id,
    c(NA, 3L, 4L, 8L, 287L, NA, NA)
  )
  expect_identical(
    out$role,
    c("read", "owner", "read", "owner", "write", "write", "read")
  )
  expect_identical(out$inherited, rep(FALSE, 7))

  user <- out[out$principal_type == "user", ]
  expect_identical(user$principal_name, "Ann Analyst")
  expect_identical(user$entra_id, "entra-user-1")
  expect_identical(user$email, "ann@contoso.com")
  expect_identical(user$login_name, "i:0#.f|membership|ann@contoso.com")

  link <- out[out$principal_type == "link", ]
  expect_identical(link$link_type, "view")
  expect_identical(link$link_scope, "organization")
  expect_identical(link$link_url, "https://contoso.sharepoint.com/:l:/s/Team/abc")
  expect_true(is.na(link$principal_name))

  group <- out[out$principal_type == "sharepoint_group", ][1, ]
  expect_identical(group$login_name, "Team Owners")
  expect_true(is.na(group$link_type))
})

test_that("list_sp_permissions() requests item permissions and marks inherited", {
  fake <- local_fake_permissions_list(list(list(
    graph_site_group_permission("Team Members", 5, "write", inherited = TRUE)
  )))

  out <- list_sp_permissions(fake$sp_list, item_id = 12)

  expect_identical(fake$requests$ops, "items/12/permissions")
  expect_identical(out$inherited, TRUE)
  expect_identical(out$principal_name, "Team Members")
})

test_that("list_sp_permissions() follows next links", {
  fake <- local_fake_permissions_list(list(
    list(graph_site_group_permission("Team Owners", 3, "owner")),
    list(graph_site_group_permission("Team Visitors", 4, "read"))
  ))

  out <- list_sp_permissions(fake$sp_list)

  expect_identical(fake$requests$urls, "https://graph/next/2")
  expect_identical(out$principal_id, c(3L, 4L))
})

test_that("list_sp_permissions() returns an empty table with every column", {
  fake <- local_fake_permissions_list(list(list()))

  out <- list_sp_permissions(fake$sp_list)

  expect_identical(out, sharepointr:::sp_permissions_ptype())
})

test_that("list_sp_permissions() checks item_id", {
  sp_list <- new_fake_ms_list()

  expect_snapshot(error = TRUE, {
    list_sp_permissions(sp_list, item_id = c(1, 2))
    list_sp_permissions(sp_list, item_id = NA)
    list_sp_permissions(sp_list, item_id = TRUE)
  })
})
