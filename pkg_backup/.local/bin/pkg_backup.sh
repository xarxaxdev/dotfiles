#!/bin/bash

# Define output directory
BACKUP_DIR="$HOME/.local/share/pkg_backup"
mkdir -p "$BACKUP_DIR"

# Get current date
DATE=$(date '+%Y-%m-%d_%H-%M-%S')

# Backup explicit native packages (official repos)
pacman -Qqen > "$BACKUP_DIR/explicit-native-$DATE.txt"

# Backup explicit foreign packages (AUR/manual)
pacman -Qqem > "$BACKUP_DIR/explicit-foreign-$DATE.txt"

# Optional: Backup full list of all installed packages and versions
pacman -Qeq > "$BACKUP_DIR/explicit-all-$DATE.txt"
pacman -Q > "$BACKUP_DIR/full-list-$DATE.txt"

# Optional: Keep only the 7 most recent backups
cd "$BACKUP_DIR"
ls -1t | tail -n +29 | xargs -r rm --
