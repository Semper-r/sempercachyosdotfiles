# Restore on a fresh CachyOS install
1. Install CachyOS with no desktop, log in on a TTY, connect to the network.
2. Get the repo:
       git clone https://github.com/Semper-r/sempercachyosdotfiles.git /tmp/dots
   (offline alternative, from a bundle file: git clone /path/to/dotfiles.bundle /tmp/dots)
3. Copy it into place:
       cp -a /tmp/dots/. ~/.config/
4. Run the script (it asks before building AUR packages):
       bash ~/.config/post-install.sh
5. Reboot. To rebuild newer AUR packages later:
       bash ~/.config/post-install.sh --update-aur
