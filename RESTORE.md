# Restore on a fresh CachyOS install

This rebuilds the whole setup (CachyOS with no desktop, plus niri and Dux Shell) from this repo.
Everything is automatic apart from the prompts mentioned below.

## Before you start

- Install CachyOS with the **No Desktop** option and the default filesystem (btrfs) and bootloader (Limine). The snapshots depend on them. In the package selection, tick Firefox. The script handles everything else.
- Reboot into the installed system and log in on the text console (TTY) with your user. You won't see a desktop yet, and that's expected.
- You need internet. Ethernet works by itself. For Wi-Fi, run `nmtui`, choose "Activate a connection" and pick your network.

## Step 1 - Get the repo

Installs git if it's missing and downloads this repo into a temporary folder. The repo is public, so no login is needed.

Offline alternative, from the bundle file: plug in the USB stick, find its partition with `lsblk`, mount it with `sudo mount /dev/<that partition> /mnt`, then use `git clone /mnt/dotfiles.bundle /tmp/dots` instead of the GitHub address.

## Step 2 - Copy it into place

Copies everything into `~/.config`. The dot after `/tmp/dots/` matters: it includes hidden files such as `.git` and `.gitignore`, which turns `~/.config` back into this repo.

## Step 3 - Run the script

What it does:

- Installs the packages in `packages.txt` and removes the unwanted ones in `packages-remove.txt`.
- Builds the Dux add-ons from the AUR. For each one it asks first: Enter builds, `v` shows the PKGBUILD, `s` skips.
- Sets up the login screen (greeter), firewall and services.

It asks for your sudo password and for pacman confirmations (answer Y). If `dms setup` asks which terminal to use, choose Ghostty. It is safe to run again at any time.

## Step 4 - Reboot

You'll land on the Dux login screen. Sign in and niri starts.

## After the first login (optional)

- Wallpaper: Settings -> Wallpaper & colors, pick one from `~/Pictures/Wallpapers`, theme Auto. Then run `DMS_PRIVESC=sudo dms-greeter sync` so the login screen matches.
- NVIDIA: `chwd --list-installed` should list an nvidia profile. If it doesn't, run `sudo chwd -a` and reboot. The desktop runs on the Intel GPU on purpose. For games, put `prime-run %command%` in Steam's launch options.
- Health check: `dms doctor`
- Rebuild newer AUR packages later: `bash ~/.config/post-install.sh --update-aur`

## All the commands in one block

Run these in order from the TTY:

    nmtui                                    # only if you need Wi-Fi
    sudo pacman -S --needed git
    git clone https://github.com/Semper-r/sempercachyosdotfiles.git /tmp/dots
    cp -a /tmp/dots/. ~/.config/
    bash ~/.config/post-install.sh
    reboot

## Notes

- Type `/tmp/dots`, not `/temp/dots`. A wrong path plus `sudo` leaves root-owned files behind. If that happens: `sudo chown -R "$USER": ~/.config`.
- Run the script with `bash`, without `sudo`. It asks for your password itself when it needs it.
- Run it from a text console (Ctrl+Alt+F2), not inside niri, so a crash of the session can't cut a build short.
- NVIDIA machines also get `nvidia-prime`. Other machines skip it.
