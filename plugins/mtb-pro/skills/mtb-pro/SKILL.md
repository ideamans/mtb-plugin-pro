---
name: mtb-pro
description: Do with the mtb CLI what Movable Type's Data API leaves to the admin screen, and review an audit log of every Data API call — post an entry or page in someone else's name, install a theme from a directory, set the static folders for theme export, create and edit block editor custom blocks, issue a Web Services Password so a new user can sign in, allow the Data API on a site, replace an asset's file while keeping its ID and URL, and upload .js or .html files to a site. Use when an MT task stops at "only possible in the admin screen", when a user created through the API cannot sign in, or when someone asks to change an MT entry's author, upload an MT theme, or overwrite an MT asset, or asks who changed what on an MT site through the Data API.
license: Proprietary
compatibility: Requires the `mtb` CLI with the mtb-pro extension (`mtb extensions list`) and the MtbPro plugin on the Movable Type server. Theme and site file uploads also need `MtbProAllowFileUpload 1` in the server's mt-config.cgi. Changes a live CMS and writes files on the server.
allowed-tools: Bash(mtb:*) Bash(export:*) Read
---

# mtb-pro

The `mtb-pro` extension adds commands for operations the standard Data API
does not have, plus an audit log of every Data API call. Each needs the MtbPro
plugin on the MT server.

**Before a task that writes to MT, set a work description** so every request is
tagged in the audit log and can be found later:

```bash
export MTB_AUDIT_NOTE="<what this task is, who asked, date>"
```

## 1. Confirm both halves, and say which server

```bash
mtb extensions list                 # mtb-pro must be "loaded"
mtb extensions check mtb-pro       # MT must have the MtbPro endpoints
mtb profile show                    # name the server before you write to it
mtb llm | sed -n '/^# 拡張: mtb-pro/,/^# コマンドカタログ/p'   # the full chapter
```

- Extension missing → `mtb extensions install <path to mtb-plugin-pro>`
- `check` reports missing endpoints → MtbPro is not on that MT. Installing it means
  copying files to the server and restarting MT: ask the user, do not do it yourself.

## 2. Pick the command

| Goal | Command |
| --- | --- |
| Entry/page in someone else's name | `mtb sites entries author update <site> <entry> --author-name <name>` (pages: `sites pages author update`) |
| Install a theme | `mtb themes files upload <theme-id> --dir <dir with theme.yaml>` then `mtb sites themes apply` |
| Theme export includes static files | `mtb sites theme-export-settings update <site> --static-directories '["css","js"]'` — **after** applying any theme (applying clears it) |
| Custom blocks | `mtb sites block-editor blocks list/get/create/update/delete <site>` — site 0 = global |
| New user can sign in to the Data API | `mtb users api-password issue <user> --extract apiPassword` and `mtb sites data-api update <site> --enabled true` (plus `sign_in_data_api` via `mtb users update`) |
| Overwrite an asset, keep ID and URL | `mtb sites assets replace <site> <asset> --file <same extension>` |
| Put .js/.html on a site | `mtb sites files upload <site> --dir <dir> --path /js` |
| Review what was done through the Data API | `mtb audit-logs list --since <date> [--user-name …] [--endpoint …] [--failed true] [--note …]` |

`--dry-run` shows any request without sending it.

## 3. Rules that are easy to get wrong

- **File uploads are off by default.** `themes files upload` and `sites files
  upload/delete` return 403 `File upload is disabled` until the server's
  mt-config.cgi has `MtbProAllowFileUpload 1`. That is the user's decision about
  their server — report it, never try to change it. Only system administrators can
  use them.
- Executable types (.php, .cgi, .sh, …) and dotfiles (.htaccess) are always refused.
  Site files are limited to the allow-list in `MtbProFileExtensions`.
- **Issuing a Web Services Password invalidates the old one.** The value is returned
  once and cannot be read back. Hand it to the user; do not paste it into notes or logs.
  Do not reissue a password for a user who is already using one without asking.
- **A bare "403 Forbidden" (no message) on a site usually means the Data API is off
  for that site**, not a missing role. System administrators pass anyway, so it only
  shows up for ordinary users. Check with `mtb sites data-api get <site>`.
- Prefer `--author-name` over `--author-id` across servers; IDs differ.
- Custom block bodies use MT's own export format (snake_case: `class_name`,
  `wrap_root_block`, …). Unknown field names are refused with 400.
- `sites assets replace` stores the bytes as sent; MT's upload-time image processing
  is not applied. The extension must stay the same.
- `sites block-editor blocks delete` and `sites files delete` are deletions: confirm
  with the user, then pass `--yes`.
- Audit log times are UTC. A `--since` without an offset is UTC; add `+09:00` for
  Japan time. `status: 0` means the call never completed. The log cannot be deleted
  through the API, and it is for system administrators only.

## 4. When it fails

| Error | Do |
| --- | --- |
| 404 on a correct path | `mtb extensions check mtb-pro` — the MT plugin is missing |
| 403 `File upload is disabled` | Ask the user to add `MtbProAllowFileUpload 1` to mt-config.cgi |
| 403 `Only a system administrator` | Use a system administrator's profile |
| 403 `Forbidden` (no message) | `mtb sites data-api get <site>`; ask before enabling it |
| 400 `cannot be the author` | Grant the new author a role on the site first (confirm with the user) |
| 409 `already exists` | `--overwrite false` was given, or a block identifier is taken |
