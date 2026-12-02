#!/usr/bin/env bash
# Put the Luminex icons on the Pi desktop: "Luminex Glasses" runs scripts/launch_glasses.sh,
# "Luminex Arducam Calibrate" runs it with --arducam-calibrate (stylus-free plane alignment)
# and "Luminex Stylus View Calibrate" with --stylus-view-calibrate (stylus model and ray).
# The .desktop files need absolute paths, so they are generated here rather than committed.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$(realpath "$0")")/.." && pwd)"
DESKTOP_DIR="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"

# Writes one launcher: <file name> <title> <description> <launch_glasses.sh arguments>
install_launcher() {
	local desktop_file="$DESKTOP_DIR/$1.desktop"
	cat > "$desktop_file" <<EOF
[Desktop Entry]
Type=Application
Name=$2
Comment=$3
Exec=$REPO_DIR/scripts/launch_glasses.sh $4
Icon=$REPO_DIR/LuminexOS/GodotDev/icon.svg
Terminal=false
Categories=Graphics;
EOF
	chmod +x "$desktop_file"
	# Marks the launcher as trusted so the file manager runs it instead of asking.
	gio set "$desktop_file" metadata::trusted true 2>/dev/null || true
	echo "Installed $desktop_file"
}

mkdir -p "$DESKTOP_DIR"
install_launcher luminex-glasses "Luminex Glasses" "Launch the GlassesAR app on the XREAL glasses" ""
install_launcher luminex-arducam-calibrate "Luminex Arducam Calibrate" "Align planes with the real world (no stylus needed)" "--arducam-calibrate"
install_launcher luminex-stylus-view-calibrate "Luminex Stylus View Calibrate" "Size and position the stylus model and ray" "--stylus-view-calibrate"
# Replaced by the two calibration icons above.
rm -f "$DESKTOP_DIR/luminex-calibrate.desktop"
