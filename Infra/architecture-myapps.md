# MyApps & Selkies Desktop

### 5. MyApps: Selkies Self-Service Desktop & App Store
- Replaces raw single-purpose browser instances with a full-fledged Linux desktop workspace powered by **Selkies 2.2.1** and `labwc` compositor.
- **Subdomain**: `https://myapps.rohan.run.place/` (with automatic 301 redirection from legacy `browser.rohan.run.place`).
- **Self-Service Application Management**: Users can launch the built-in "Manage Apps" / Apps panel to install and run any Linux tools, IDEs, utilities, and software packages on-demand (`proot-apps` container isolation).
- **Access Control**: Governed by the dedicated LLDAP group `myapps`, with users `admin`, `rohan`, and `sadik` assigned.
- **SSO Portal Tile**: Modern multi-gradient app grid icon (`myapps.svg`) placed prominently in the SSO portal.
- **App catalog path**: the apps panel fetches `api/apps/metadata.yml` from the MyApps origin. `authelia-nginx` serves it from the read-only mount `browser/proot-repo/metadata -> /usr/share/nginx/html/myapps-apps`, so every user sees the same catalog and no per-session state is involved.
- **Installs**: `selkies-proot` runs `proot-apps` against the upstream registry (`ghcr.io/linuxserver/proot-apps`). Do **not** set `apps_repo_folder` / `PA_REPO_FOLDER` unless that folder also holds the application images; a metadata-only local repo makes every install fail with "No manifest available".
- **Pitfall**: patching `settings.py`, nginx, or creating symlinks inside a running `ff-*` container only changes that container's writable layer. It is lost on the next recreate and never applies to other users. Put changes in the image, the host nginx, or the gateway instead.

#### Streaming performance (no GPU)
- The A1 host has no GPU, so Selkies encodes in **software (x264)**. Full-resolution 60 fps streams overwhelm a 1-thread encoder and cause frame loss, backpressure, and apparent freezes.
- Resolution is **client-driven**: `SELKIES_MANUAL_RESOLUTION` is deliberately **not** set. Selkies sizes the desktop to the browser window, so text is rendered at real pixel size instead of being upscaled from 720p. Users can pick a preset, a custom width/height, or "Reset to Window Size" live in the sidebar's **Resolution** tab (`SELKIES_UI_SIDEBAR_SHOW_SCREEN_SETTINGS=true`, `SELKIES_ENABLE_RESIZE=true`).
- Do **not** set `SELKIES_MANUAL_RESOLUTION=true` (or `SELKIES_MANUAL_WIDTH/HEIGHT`): the server then forces manual mode and ignores every client resize request, which is exactly what produced the old blurry 720p picture. The logs showed `Client tried to change locked setting 'manual_resolution' ... Request ignored` and `Server override: Applying manual resolution 1280x720`.
- Stream defaults: **30 fps**, CRF **30** with an adjustable 22-34 range (`SELKIES_VIDEO_CRF=30,22-34`), h264, CPU encode threading on. Higher resolutions cost more software-encode CPU; users can lower the resolution or raise CRF if a session stutters.
- Container env and limits are immutable. `container_is_stale()` detects sessions created with older settings and `recreate_container()` rebuilds them while keeping the `ff-<user>-config` volume and IP. A stopped stale session is recreated on start/connect, and **Restart** always recreates (about 9 s, Firefox profile and tabs survive in the volume).
- Session limits are **5 GiB RAM / 1.5 CPU** (`mem_limit`, `nano_cpus`); `container_is_stale()` recreates sessions built with older limits. At 1.5 GiB the kernel previously OOM-killed `antigravity-ide`.
- Host tuning: 4 GiB additional swap (`/swapfile2`) and `vm.swappiness=10` to absorb spikes without thrashing.
- Permanent capacity fix: resize the instance to **4 OCPU / 24 GB** (Always Free A1 allowance) and raise per-session limits to ~4 GiB / 2 CPU.

#### Mail inside a session (Thunderbird / IMAP / SMTP)
- `mail.rohan.run.place` is a **protocol** name, not a web name. The gateway's in-house DNS and each session's `/etc/hosts` previously mapped every `*.rohan.run.place` host to nginx (`172.30.0.2`), which only listens on 80/443, so Thunderbird could not reach IMAP 993 or SMTP 465/587.
- `MAIL_IP` (default `172.30.0.1`, the docker bridge gateway) now overrides `mail`, `webmail`, `mail.rohan.run.place`, and `webmail.rohan.run.place`. Published ports 993/465/587 on the host forward to `mailserver`, and the Let's Encrypt cert SAN already includes `mail.rohan.run.place`, so TLS validates without an exception.
- Webmail over HTTPS still works because `172.30.0.1:443` reaches nginx.
- Sessions reach the mail server only through the host's published ports; they are not attached to `authelia_default` (`172.18.0.0/16`) and cannot route there directly.
- Thunderbird autoconfig is served at `https://autoconfig.rohan.run.place/mail/config-v1.1.xml` and advertises IMAP 993 SSL + SMTP 465 SSL / 587 STARTTLS, username `%EMAILADDRESS%`.
- Authentication is LDAP-backed: the username is the LLDAP email (`user@rohan.run.place`) and the password is the **LLDAP password**. LLDAP exposes its `email` column as the LDAP `mail` attribute; there is no separate `mail` attribute.
- Outbound mail to external domains is still blocked by Oracle's tenancy-wide TCP 25 egress block; internal delivery works.

