---
name: mtb-pro
description: Do with the mtb CLI what Movable Type's Data API leaves to the admin screen, and review an audit log of every Data API call — post an entry or page in someone else's name, install a theme from a directory, set the static folders for theme export, create and edit block editor custom blocks, issue a Web Services Password so a new user can sign in, allow the Data API on a site, replace an asset's file while keeping its ID and URL, and upload .js or .html files to a site. Use when an MT task stops at "only possible in the admin screen", when a user created through the API cannot sign in, or when someone asks to change an MT entry's author, upload an MT theme, or overwrite an MT asset, or asks who changed what on an MT site through the Data API.
license: Proprietary
compatibility: Requires the `mtb` CLI with the mtb-pro extension (`mtb extensions list`) and the MtbPro plugin on the Movable Type server. Theme, site and asset file writes and migration writes need their switch on in MtbPro (mt-config.cgi, or the plugin settings when mt-config.cgi does not set it).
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

- **A license is required** (US$10 a month per user — per email address; the number of sites, MTs and machines is not counted; 7-day trial; MtbPro and mtb-pro themselves are free to download). `mtb pro status` must show mtb-pro as active or trial.
  Without one every command exits 9 and sends nothing (`--dry-run` still works). Ask the user to run
  `mtb pro activate` (it signs in in the browser, where they start a trial or buy; `--no-browser` over SSH).
  Never activate or buy on their behalf. In CI a CI token goes in `MTB_LICENSE`
- Extension missing → `mtb extensions install mtb-pro`
- `check` reports missing endpoints → MtbPro is not on that MT. Installing it means
  copying files to the server and restarting MT: ask the user, do not do it yourself.

## 2. Pick the command

| Goal | Command |
| --- | --- |
| Entry/page in someone else's name | `mtb sites entries author update <site> <entry> --author-name <name>` (pages: `sites pages author update`) |
| Install a theme | `mtb themes files upload <theme-id> --dir <dir with theme.yaml>` then `mtb sites themes apply` (re-uploading changes nothing on a site until you apply again) |
| Theme export includes static files | `mtb sites theme-export-settings update <site> --static-directories '["css","js"]'` — **after** applying any theme (applying clears it) |
| Custom blocks | `mtb sites block-editor blocks list/get/create/update/delete <site>` — site 0 = global |
| New user can sign in to the Data API | `mtb users api-password issue <user> --extract apiPassword` (off by default, see below) and `mtb sites data-api update <site> --enabled true` (plus `sign_in_data_api` via `mtb users update`) |
| Overwrite an asset, keep ID and URL | `mtb sites assets replace <site> <asset> --file <same extension>` |
| Put .js/.html on a site | `mtb sites files upload <site> --dir <dir> --path /js` (remove stale files one by one with `sites files delete`) |
| Review what was done through the Data API | `mtb audit-logs list --since <date> [--user-name …] [--endpoint …] [--failed true] [--note …]` |
| Users in bulk (Movable Type Advanced) | `mtb users bulk import --users @rows.json --validate-only true`, then without it; `mtb users bulk export --output csv --extract csv --out users.csv` |
| What I can use right now (installed? version, and per endpoint whether it is usable and why not) | `mtb endpoint-policy get` (any signed-in user). Judge by `items[].usable`, not `allowed`; `blockedBy` lists every reason (`setting`, `user`, `superuser`, `switch:file_upload`, `switch:object_sync`, `enterprise`, `ldap`, `env:MTBPRO_ENABLE_API_PASSWORD_ISSUE`) |
| Migrate edits from another MT keeping IDs and dates | `mtb objects sync --objects @objs.json --since <copied at>` (preview), then `--commit true`; files with `mtb sites assets restore-file <site> <asset> --file … --sha256 …` |
| LDAP (Movable Type Advanced) | `mtb directory get [--test true]` first, then `mtb directory synchronize` and read what changed |

`--dry-run` shows any request without sending it.

## 3. Rules that are easy to get wrong

- **File uploads are off by default.** `themes files upload` and `sites files
  upload/delete` return 403 `File upload is disabled` until the server's
  file writing is switched on. Switches have two tiers: the server administrator can
  fix them in mt-config.cgi or the environment (`MtbProAllowFileUpload`, cannot be
  changed in the admin screen then); otherwise a system administrator turns them on in
  System > Plugins > MtbPro > Settings. The error says which. Either way it is the
  user's decision — report it, never try to change it. Only system administrators can
  use them.
- **MtbPro starts closed (0.6+).** Nothing works right after installation except the
  audit log and `endpoint-policy get`. It is opened by `MtbProAllowAll 1` (mt-config.cgi
  or `MT_CONFIG_MTBPROALLOWALL=1`; meant for AI testing — mt-launcher instances start
  with it), by individual switches, or in the admin screen. `endpoint-policy get` shows
  `allowAll`. **Use may also be limited to listed users**: a 403 `MtbPro is limited to
  the users listed` means this profile's user is not on the list — never switch to another
  profile to get around it; tell the user.
- **Endpoints can be closed for operation.** A system administrator chooses in the
  admin screen (System > Plugins > MtbPro > Settings) which MtbPro endpoints stay open;
  a closed one answers 403 `turned off in the MtbPro plugin settings`. It is not a
  permission problem — switching profiles or roles will not help. There is
  deliberately no way to open it through the Data API: report which endpoint is closed
  and let the user decide. Check `mtb endpoint-policy get` before a long job.
- **Read the catalog first (0.7+).** `mtb endpoint-policy get` tells, for the signed-in
  user, which MtbPro endpoints are `usable` (settings, user list, system administrator,
  switches, Enterprise.pack and LDAP all considered) and `blockedBy` why not; `version`
  is the installed MtbPro (a 404 means MtbPro is not installed). Do not probe with real
  calls. `sitePermission` in `requires` is checked per site at call time, so a usable
  endpoint can still be refused on a site where the user lacks the permission.
- Executable types (.php, .cgi, .sh, …) and dotfiles (.htaccess) are always refused,
  in any position of the name from MtbPro 0.8.1 (`x.php.txt` is refused too; so are `web.config` and `*.ini`).
  Site files are limited to the allow-list in `MtbProFileExtensions`.
- From MtbPro 0.8.1, a 500 `The audit log could not be written, so this endpoint … is refused`
  means the audit table cannot be written and a dangerous endpoint (files, access, migration) was refused.
  Do not retry around it; tell the user so the server administrator can check the database.
- **Issuing a Web Services Password is off by default.** `users api-password issue`
  returns 403 `Issuing Web Services Passwords is disabled` unless the server
  administrator starts MT with the environment variable
  `MTBPRO_ENABLE_API_PASSWORD_ISSUE=1`. The admin screen, mt-config.cgi and
  `MtbProAllowAll` do not turn it on, and nothing in the Data API does. `endpoint-policy
  get` shows `apiPasswordIssue` and `blockedBy: env:MTBPRO_ENABLE_API_PASSWORD_ISSUE`.
  If it is off, ask the user to issue the password in the admin screen. Even when on,
  only a system administrator can issue one for a system administrator or a disabled
  user (403 `Only a system administrator can issue ...`).
- **Issuing a Web Services Password invalidates the old one.** The value is returned
  once and cannot be read back. Hand it to the user; do not paste it into notes or logs.
  Do not reissue a password for a user who is already using one without asking.
- **Every new site starts with the Data API off** — the installer's first site and
  sites made with `mtb sites create` alike. System administrators pass anyway, so it
  only shows up as a bare "403 Forbidden" (no message) for ordinary users, which
  looks like a missing role but is not. After creating a site that ordinary users
  will work in, run `mtb sites data-api update <site> --enabled true` (confirm first).
- **Re-applying a theme recreates its templates with new IDs** (templates not in the
  theme are removed). Look templates up again afterwards, by `templateType` or ID —
  never by name: names are localized (Main Index → メインページ).
- Prefer `--author-name` over `--author-id` across servers; IDs differ.
- Custom block bodies use MT's own export format (snake_case: `class_name`,
  `wrap_root_block`, …). Unknown field names are refused with 400.
- **A custom block's `html` is block markup, not raw HTML**: the initial content as
  blocks, e.g. `<!-- mt-beb --><p>Text</p><!-- /mt-beb -->`. The wrapper element comes
  from `class_name` + `wrap_root_block`. Raw HTML saves and publishes without error but
  becomes uneditable in the admin editor. In an entry (`format: block_editor`) the type
  is `custom-<identifier>` with the inner blocks nested:
  `<!-- mt-beb t="custom-note" --><div class="note"><!-- mt-beb --><p>Text</p><!-- /mt-beb --></div><!-- /mt-beb -->`
- Block identifiers: letters, digits and `_` only (no hyphens); a label is required.
- `sites assets replace` stores the bytes as sent; MT's upload-time image processing
  is not applied. The extension must stay the same. The URL stays the same too, so
  caches may keep serving the old file for a while.
- `sites files` refuses files that belong to an asset (409, names the asset to use
  instead) and directories. There is no command to list the site's files; find what
  was uploaded before with `mtb audit-logs list --endpoint upload_site_file --site-id <site> --status 200 --all`.
- `sites block-editor blocks delete` and `sites files delete` are deletions: confirm
  with the user, then pass `--yes`.
- Audit log `createdAt` is UTC. `--since` / `--until` without an offset are read in
  MT's `DefaultTimezone`, and a date-only `--until` includes that whole day; the
  response's `range` shows the UTC range used. `status: 0` means the call never completed. The log cannot be deleted
  through the API, and it is for system administrators only.

- **`objects sync` is a migration tool, off by default** (its switch: `MtbProAllowObjectSync` or the plugin settings;
  `restore-file` also needs the file-writing switch). It saves objects directly:
  **nothing is republished and no revision is kept** — tell the user to republish
  afterwards. Without `--commit true` it only previews; always show the preview counts
  (state/action) to the user before committing, and on a production server get an
  explicit yes for that run. It never deletes. `targetChanged` / `bothChanged` /
  `unknown` are kept unless the user chooses `--prefer source` or `--force type:id`;
  `idCollision` is never written — report it. Send categories (parents first) and
  assets before the entries that point at them, and do not send entries that point at
  collided ones (they would attach to a different object).
- **Bulk users and LDAP need Movable Type Advanced** (Enterprise.pack); elsewhere they
  answer 409. `mtb directory get` tells which applies (`enterprise`, `bulkImportExport`,
  `externalUserManagement`) — call it before anything else in this area.
- **`users bulk import` with `delete` rows removes users and mtb does not ask** (it is a
  POST). Show the rows to the user and get a yes; run `--validate-only true` first and
  read `results`. Never put real passwords in files you keep; initial passwords are
  not stored in the audit log or returned.
- `status: failed` from `users bulk import` or `directory synchronize` means some rows
  or steps failed while others may have succeeded — read `results` / `logs`, do not
  just retry the whole batch.
- LDAP settings (`checks` with `ok: false` in `directory get`) live in mt-config.cgi:
  report them to the user, never try to change them. Synchronization only updates
  users who already exist in MT; LDAP users appear in MT after their first sign-in.
- Prefer these over the core `users import/export/synchronize`: the core export is
  Shift_JIS, the core import needs exactly 13 columns per register row, and the core
  synchronization answers success even when it changed nothing or failed.

## 4. When it fails

| Error | Do |
| --- | --- |
| Exit code 9 (no license, trial ended, expired offline, device removed, mtb too old) | Nothing was sent. Do what the message names, and only that: `mtb upgrade` when mtb does not know id.mtbcli.com's current key (activating again will not help); otherwise ask the user to run `mtb pro activate`, or to reconnect if it could not renew offline |
| 404 `Unknown endpoint` | `mtb extensions check mtb-pro` — the MT plugin is missing |
| 404 with another message (`File not found`, `Block not found`) | The target does not exist; check IDs, path and site |
| 403 `File upload is disabled` | Report it: "admin screen" in the message → a system administrator switches it on in the plugin settings; "mt-config.cgi … turns it off" → the server administrator's decision |
| 500 `Table '…mt_mtbpro_audit' doesn't exist` on audit logs | MtbPro was copied but MT's upgrade has not run. Ask a system administrator to open the admin screen and run the upgrade it shows. Writes made before that are not in the audit log |
| 403 `Only a system administrator` | Use a system administrator's profile |
| 403 `MtbPro is limited to the users listed` | This user is not allowed to use MtbPro. Tell the user; do not switch profiles to get around it |
| 403 `Object sync is disabled` | Ask the user to switch migration writing on for the migration (plugin settings, or mt-config.cgi), and off after |
| `objects sync` item `error` `does not exist on the target` | Send what it points at first, or it collided; do not work around |
| 403 `turned off in the MtbPro plugin settings` | Closed for operation. Tell the user which endpoint; they open it in the admin screen. Do not look for a workaround |
| 403 `Forbidden` (no message) | `mtb sites data-api get <site>`; ask before enabling it |
| 400 `cannot be the author` | Grant the new author a role on the site first (confirm with the user) |
| 409 `already exists` | `--overwrite false` was given, or a block identifier is taken |
| 409 `belongs to asset ID` | Use `mtb sites assets replace` / `delete` for that asset |
| 400 `Invalid "identifier"` | Use the suggested identifier (letters, digits, `_`) |
| 409 `needs Enterprise.pack` | This MT is not Movable Type Advanced; the feature does not exist here |
| 409 `not a permission problem` (directory synchronize) | LDAP / external user management is off in mt-config.cgi; tell the user |
| 409 `no active system administrator was found in LDAP` | Administrators are not linked to LDAP entries (`directory get` → `administrators_linked`); tell the user |
| 409 `Bulk import cannot be used under external user management` | Users come from LDAP; use `directory synchronize` |
