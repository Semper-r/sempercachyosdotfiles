#!/usr/bin/env bash
# post-install.sh - idempotent setup for CachyOS (no DE) + niri + Dux Shell.
# Lives in ~/.config (the dotfiles repo). Safe to re-run: every step checks first.
#
# Fresh install:
#   1. Install CachyOS (no desktop), log in on a TTY, get online.
#   2. Restore the dotfiles repo into ~/.config, e.g.
#        git clone <your-repo-or-bundle> /tmp/dots && cp -a /tmp/dots/. ~/.config/
#   3. bash ~/.config/post-install.sh            (add --update-aur to rebuild newer AUR pkgs)
#
# GPU note: drivers come from the CachyOS installer (chwd). NVIDIA machines also get nvidia-prime.
# PRIME offload (prime-run %command%). Nothing NVIDIA-specific is configured here.
set -euo pipefail

CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
AUR_DIR="$HOME/aur"
UPDATE_AUR=0
[[ "${1:-}" == "--update-aur" ]] && UPDATE_AUR=1

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
skip() { printf '    \033[2mok: %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
list() { sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1"; }   # strip comments/blanks/whitespace

[[ $EUID -ne 0 ]] || die "run as your normal user, not root"
command -v pacman >/dev/null || die "pacman not found"
[[ -f "$CFG/packages.txt" ]] || die "$CFG/packages.txt missing - restore the dotfiles repo first"
sudo -v

# ---------------------------------------------------------------- wallpapers
# Before removals, so cachyos-wallpapers can go afterwards.
log "Wallpapers"
WALLS=(Abstract.png BlueFeathers.png)
WSRC=/usr/share/wallpapers/cachyos-wallpapers
mkdir -p "$HOME/Pictures/Wallpapers"
for w in "${WALLS[@]}"; do
  if [[ -f "$HOME/Pictures/Wallpapers/$w" ]]; then skip "$w"
  elif [[ -f "$WSRC/$w" ]]; then cp "$WSRC/$w" "$HOME/Pictures/Wallpapers/" && echo "    copied $w"
  else echo "    $w not found in $WSRC (skipped)"
  fi
done

# ------------------------------------------------------------------ packages
log "Packages (packages.txt)"
mapfile -t want < <(list "$CFG/packages.txt")
mapfile -t missing < <(pacman -T "${want[@]}")
if ((${#missing[@]})); then sudo pacman -S --needed "${missing[@]}"; else skip "all present"; fi

log "Removals (packages-remove.txt)"
if [[ -f "$CFG/packages-remove.txt" ]]; then
  mapfile -t unwanted < <(list "$CFG/packages-remove.txt")
  present=()
  for p in "${unwanted[@]}"; do
    if pacman -Qq "$p" >/dev/null 2>&1; then present+=("$p"); fi
  done
  if ((${#present[@]})); then sudo pacman -Rns "${present[@]}"; else skip "nothing to remove"; fi
fi

# ----------------------------------------------------------------------- AUR
# Version comes from .SRCINFO (plain text), so no PKGBUILD code runs before you review it.
srcinfo_ver() {
  awk -F' = ' '/^\tepoch/{e=$2} /^\tpkgver/{v=$2} /^\tpkgrel/{r=$2}
               END{printf "%s%s-%s", (e!="" ? e ":" : ""), v, r}' "$1/.SRCINFO"
}

log "AUR packages (aur-packages.txt)"
mkdir -p "$AUR_DIR"
if [[ -f "$CFG/aur-packages.txt" ]]; then
  # The package list is read on fd 3 so the prompts below can still read your keyboard.
  while read -r -u 3 pkg; do
    dir="$AUR_DIR/$pkg"
    if [[ -d "$dir/.git" ]]; then
      if ((UPDATE_AUR)); then git -C "$dir" pull --ff-only --quiet; fi
    else
      git clone --quiet "https://aur.archlinux.org/$pkg.git" "$dir"
    fi
    [[ -f "$dir/.SRCINFO" ]] || { echo "    $pkg: no .SRCINFO, skipping"; continue; }
    new="$(srcinfo_ver "$dir")"
    cur="$(pacman -Q "$pkg" 2>/dev/null | awk '{print $2}')" || cur=""
    if [[ -z "$cur" ]] || (( $(vercmp "$new" "$cur") > 0 )); then
      log "$pkg: ${cur:-not installed} -> $new"
      # no keyboard attached (non-interactive run) -> skip
      if ! read -r -p "    [Enter] build, [v] view PKGBUILD first, [s] skip: " ans; then ans="s"; fi
      if [[ "$ans" == "s" ]]; then continue; fi
      if [[ "$ans" == "v" ]]; then
        "${PAGER:-less}" "$dir/PKGBUILD"
        if ! read -r -p "    build now? [Y/n] " ans2; then ans2="n"; fi
        if [[ "${ans2,,}" == "n" ]]; then continue; fi
      fi
      (cd "$dir" && makepkg -si --needed)
    else
      skip "$pkg $cur"
    fi
  done 3< <(list "$CFG/aur-packages.txt")
fi

# ------------------------------------------------------------------ GPU extras
# Drivers come from the CachyOS installer (chwd). Only add helpers a GPU needs.
log "GPU extras"
if grep -qi nvidia < <(lspci 2>/dev/null); then
  if pacman -T nvidia-prime >/dev/null; then skip "nvidia-prime"; else sudo pacman -S --needed nvidia-prime; fi
else
  skip "no NVIDIA GPU, nothing to add"
fi

# ------------------------------------------------------------ niri / DMS files
log "niri / DMS config"
if [[ ! -f "$CFG/niri/dms/binds.kdl" ]]; then
  command -v dms >/dev/null || die "dms not installed (dux-shell)"
  echo "    generating DMS-managed niri files with 'dms setup' (it may ask questions; pick ghostty)"
  dms setup
  # dms setup rewrites files we track; put our versions back.
  git -C "$CFG" checkout -- niri/config.kdl ghostty/config 2>/dev/null || true
  rm -f "$CFG"/niri/config.kdl.backup.*
else
  skip "DMS-managed niri files present"
fi
if command -v niri >/dev/null; then
  if niri validate >/dev/null 2>&1; then skip "niri config valid"; else echo "    WARNING: niri validate failed"; fi
fi

# --------------------------------------------- local overrides outside ~/.config
log "Local overrides"
APPS="$HOME/.local/share/applications"
mkdir -p "$APPS"
if [[ -f "$APPS/org.gnome.Nautilus.desktop" ]]; then skip "Nautilus launcher hidden"
else
  printf '[Desktop Entry]\nType=Application\nName=Files (Nautilus)\nHidden=true\n' > "$APPS/org.gnome.Nautilus.desktop"
  echo "    hid Nautilus launcher"
fi

SVC=/usr/share/dbus-1/services/dev.duxlabs.files.FileManager1.service
DST="$HOME/.local/share/dbus-1/services/org.freedesktop.FileManager1.service"
if [[ -f "$SVC" ]]; then
  if cmp -s "$SVC" "$DST"; then skip "FileManager1 -> Dux Files"
  else install -Dm644 "$SVC" "$DST" && echo "    FileManager1 now owned by Dux Files"
  fi
fi

for d in Desktop Public Templates; do rmdir "$HOME/$d" 2>/dev/null || true; done

# ------------------------------------------------------------------- services
enable_now()  { if systemctl is-enabled --quiet "$1" 2>/dev/null; then skip "$1 enabled"; else sudo systemctl enable --now "$1"; fi; }
disable_now() { if systemctl is-enabled --quiet "$1" 2>/dev/null; then sudo systemctl disable --now "$1"; else skip "$1 off"; fi; }

log "System services"
enable_now paccache.timer
enable_now ufw.service
if [[ "$(sudo ufw status | head -1)" == "Status: active" ]]; then skip "ufw active"
else
  sudo ufw default deny incoming
  sudo ufw default allow outgoing
  sudo ufw --force enable
fi
disable_now avahi-daemon.socket          # systemd-resolved already does mDNS
disable_now avahi-daemon.service
disable_now NetworkManager-wait-online.service

log "User services"
for u in dms.service dsearch.service dcal.service; do
  if ! systemctl --user cat "$u" >/dev/null 2>&1; then echo "    $u not installed (skipped)"
  elif systemctl --user is-enabled --quiet "$u"; then skip "$u enabled"
  else systemctl --user enable "$u"
  fi
done

# -------------------------------------------------------------------- greeter
log "Greeter (greetd + DMS)"
if command -v dms-greeter >/dev/null; then
  gstatus="$(dms-greeter status 2>&1 || true)"
  if systemctl is-enabled --quiet greetd 2>/dev/null && [[ "$gstatus" == *"All checks passed"* ]]; then
    skip "greeter configured (re-sync after theme changes: dms-greeter sync)"
  else
    DMS_PRIVESC=sudo dms-greeter enable
    DMS_PRIVESC=sudo dms-greeter sync
    echo "    log out/in once so the new 'greeter' group membership applies"
  fi
else
  echo "    dms-greeter missing - add dux-greeter-bin to aur-packages.txt"
fi

# --------------------------------------------------------------------- checks
log "Checks"
fails="$(systemctl --failed --no-legend --no-pager | wc -l)"
if [[ "$fails" -eq 0 ]]; then skip "no failed system units"; else echo "    WARNING: $fails failed unit(s): systemctl --failed"; fi
if command -v dms >/dev/null; then dms doctor 2>&1 | tail -3 || true; fi
echo
echo "Done. Reboot (or log out/in) to apply session, group and D-Bus changes."
