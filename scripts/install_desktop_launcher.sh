#!/usr/bin/env bash
# Put the Luminex icons on the Pi desktop: "Luminex Glasses" runs scripts/launch_glasses.sh,
# the camera calibration app runs it with --camera-calibrate (stylus-free plane alignment,
# named after the branch's camera, e.g. "Luminex RealSense Calibrate") and "Luminex Stylus
# View Calibrate" with --stylus-view-calibrate (stylus model and ray). Re-run it after
# switching to a branch with a different camera.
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

# The camera this branch uses (shared/cameras.json), for the calibration app's name.
CAMERA="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1])).get("depth_camera", "arducam"))' "$REPO_DIR/shared/cameras.json")"
case "$CAMERA" in
	r200) CAMERA_NAME="RealSense" ;;
	*) CAMERA_NAME="Arducam" ;;
esac

mkdir -p "$DESKTOP_DIR"
install_launcher luminex-glasses "Luminex Glasses" "Launch the GlassesAR app on the XREAL glasses" ""
install_launcher luminex-camera-calibrate "Luminex $CAMERA_NAME Calibrate" "Align planes with the real world (no stylus needed)" "--camera-calibrate"
install_launcher luminex-stylus-view-calibrate "Luminex Stylus View Calibrate" "Size and position the stylus model and ray" "--stylus-view-calibrate"
# Earlier names of the camera calibration icon.
rm -f "$DESKTOP_DIR/luminex-calibrate.desktop" "$DESKTOP_DIR/luminex-arducam-calibrate.desktop"
