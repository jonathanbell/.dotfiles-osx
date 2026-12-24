# List available aliases
lsaliases() {
	echo
	echo 'Available aliases:'
	echo '=================='
	echo
	alias | awk -F'=' '{print $1}' | grep "alias" | awk '{gsub("alias ", ""); print}'
	echo
}

# List available functions
lsfunctions() {
	echo
	echo 'Available functions:'
	echo '===================='
	typeset -f | awk '/ \(\) $/ && !/^main / {print $1}' | awk '{gsub("command_not_found_handle", ""); print}'
	echo
}

# Create a symlink for a source and destination
# Params: $1 {source}, $2 {destination}
link() {
	if [ $# -ne 2 ]; then
		echo 'Oops. Please give me a source and a destination.'
		echo 'Usage: link <source> <destination>'
		return 1
	fi

	# A plain `rm -f` fails when the destination is a real directory, and `ln -s`
	# then quietly nests the link *inside* it. Clear symlinks, files and
	# directories separately so the destination is always gone before linking.
	if [ -L "$2" ] || [ -f "$2" ]; then
		rm -f "$2"
	elif [ -d "$2" ]; then
		rm -rf "$2"
	fi

	if ln -s "$1" "$2"; then
		echo "Symlinked $1 to $2"
	else
		echo "Failed to symlink $1 to $2" >&2
		return 1
	fi
}

# Make a directory and `cd` into it.
mkcd() {
	mkdir -p -- "$1" && cd -- "$1"
}

# Download a whole site, I think..
download_website() {
	if [ $# -eq 0 ]; then
		echo 'Oops. Please give me a URL.'
		echo 'Usage: download_website <url>'
		return 1
	fi
	wget --mirror --convert-links --adjust-extension --page-requisites --no-parent "$1"
}

backup() {
	local dryrun=""

	if [[ ${1:-} = "--dry-run" ]]; then
		dryrun="n"
	fi

	local everythingdrive="/Volumes/Everything"
	local photodrive="/Volumes/THICCC"

	if [ -z "${JONATHAN_HOME:-}" ]; then
		echo '🙈 JONATHAN_HOME is not set. Add it to bash/env.sh. Exiting...'
		return 1
	fi

	# Junk that should never make it onto a backup drive
	local excludes=(
		--exclude=.wd_tv
		--exclude=.fseventsd
		--exclude=.dropbox
		--exclude=.dropbox.cache
		--exclude=**/node_modules
		--exclude=.TemporaryItems
		--exclude=**/.ssh
		--exclude=.DS_Store
		--exclude=.Spotlight-V100
		--exclude=.Trashes
		--exclude=.VolumeIcon.icns
		--exclude=.DocumentRevisions-V100
	)

	if ! mount | grep -q "$everythingdrive" && ! mount | grep -q "$photodrive"; then
		echo '🙈 Either the Everything drive or the Photos drive must be mounted in order to continue. Exiting...'
		return 1
	fi

	if mount | grep -q "$photodrive"; then
		echo "Starting photo backup to $photodrive"

		rsync -rv$dryrun --delete --delete-after --size-only \
			"${excludes[@]}" \
			"$JONATHAN_HOME/Photos/" "$photodrive/"

		echo "📷 Completed rsync photo backup with exit code: $?"
	fi

	if mount | grep -q "$everythingdrive"; then
		echo "Starting to backup everything to $everythingdrive"

		rsync -rv$dryrun --delete --delete-after --size-only \
			"${excludes[@]}" \
			"$JONATHAN_HOME/" "$everythingdrive/"

		echo "Rsync backed up everything and completed with exit code: $?"
	fi
}

# Copy the latest iPhone backup to Dropbox, in a folder named after its date.
# Safe to re-run: rsync picks up where an interrupted copy left off.
backup_iphone() {
	if [ -z "${JONATHAN_HOME:-}" ] || [ -z "${IPHONE_BACKUP_DIRECTORY:-}" ]; then
		echo '🙈 JONATHAN_HOME and IPHONE_BACKUP_DIRECTORY must both be set. Exiting...'
		return 1
	fi

	local info
	info=$(command ls -t "$IPHONE_BACKUP_DIRECTORY"/*/Info.plist 2>/dev/null | head -n 1)

	if [ -z "$info" ]; then
		echo "❌ No backup found in $IPHONE_BACKUP_DIRECTORY (does your terminal have Full Disk Access?)"
		return 1
	fi

	local source="${info%/*}"

	if [ "$(plutil -extract SnapshotState raw "$source/Status.plist" 2>/dev/null)" != 'finished' ]; then
		echo '❌ The latest backup is unfinished. Try again once Finder is done.'
		return 1
	fi

	local destination
	destination="$JONATHAN_HOME/Backups/iPhone/$(date -r "$info" +%F)"

	echo "Copying iPhone backup to $destination"

	if ! mkdir -p "$destination" || ! rsync -a "$source" "$destination/"; then
		echo '❌ Copy failed. Run backup_iphone again to resume.'
		return 1
	fi

	echo '📱 Done. Dropbox still needs time to upload it.'
}

keep_awake() (
	lid=0
	if [ "$1" = "--lid" ]; then
		lid=1
		shift
	fi

	if [ "$lid" = 1 ]; then
		sudo pmset -a disablesleep 1 || exit 1
	fi

	caffeinate -ims & # background, so Ctrl-C inside other programs can't kill it.
	cpid=$!

	trap 'kill "$cpid" 2>/dev/null
        if [ "$lid" = 1 ]; then sudo pmset -a disablesleep 0; echo && echo "Sleep re-enabled."; fi' EXIT
	trap 'exit 130' INT TERM HUP

	if [ $# -gt 0 ]; then
		"$@"
	else
		echo "Keeping awake$([ "$lid" = 1 ] && echo ' (lid closed OK - RIP battery)'). Ctrl-C to stop."
		wait "$cpid"
	fi
)

# Stop any caffeinate and turn lid-close sleep back on.
restore_sleep() {
	if pgrep -x caffeinate >/dev/null; then
		pkill -x caffeinate && echo "Stopped caffeinate."
	else
		echo "caffeinate wasn't running."
	fi

	if pmset -g | grep -q 'SleepDisabled[[:space:]]*1'; then
		sudo pmset -a disablesleep 0 && echo "Lid-close sleep re-enabled."
	else
		echo "disablesleep was already 0."
	fi

	# Confirm
	pgrep -x caffeinate >/dev/null && echo "WARNING: caffeinate still running (owned by another user/app?)"
	pmset -g | grep SleepDisabled
}

# What is listening on a certain port?
# https://stackoverflow.com/a/30029855/1171790
# Optional param: $1 {A port number}
listening() {
	if [ $# -eq 0 ]; then
		sudo lsof -iTCP -sTCP:LISTEN -n -P
	elif [ $# -eq 1 ]; then
		sudo lsof -iTCP -sTCP:LISTEN -n -P | grep -i --color "$1"
	else
		echo 'Usage: listening [port]'
	fi
}

# Get a known wifi password
wifi_password() {
	if [ $# -eq 0 ]; then
		echo 'Oops. Please tell me a wifi network name.'
		echo 'Usage: wifi_password <wifi network name>'
	else
		security find-generic-password -ga "$1" | grep password:
	fi
}

# Just a quick function to reduce an image's size by percentage
# Note: `sips` has no percentage mode. `-Z` takes a pixel count, so read the
# current dimensions and work out the target long edge here.
shrink_image() {
	if [ $# -eq 0 ]; then
		echo 'Oops. Please give me a filename.'
		echo 'Usage: shrink_image <filename> [percentage]'
		return 1
	fi

	local percentage="${2:-50}"

	if ! [[ $percentage =~ ^[0-9]+$ ]]; then
		echo "❌ Error: the percentage must be a whole number, got: $percentage"
		return 1
	fi

	local width height long_edge target
	width=$(sips -g pixelWidth "$1" 2>/dev/null | awk '/pixelWidth:/ {print $2}')
	height=$(sips -g pixelHeight "$1" 2>/dev/null | awk '/pixelHeight:/ {print $2}')

	if [ -z "$width" ] || [ -z "$height" ]; then
		echo "❌ Error: could not read the dimensions of: $1"
		return 1
	fi

	if [ "$width" -ge "$height" ]; then
		long_edge=$width
	else
		long_edge=$height
	fi

	target=$((long_edge * percentage / 100))

	if [ "$target" -lt 1 ]; then
		echo "❌ Error: ${percentage}% of ${long_edge}px rounds down to nothing."
		return 1
	fi

	echo "Shrinking $1 to ${percentage}% (long edge ${long_edge}px -> ${target}px)"
	sips -Z "$target" "$1" --out "$1"
}

# Quickly resize an image to a given width
# Note: `-z` takes its arguments as <height> <width>, so use `--resampleWidth`
# to constrain the width and let sips work out the height.
resize_image_width() {
	if [ $# -ne 2 ]; then
		echo 'Oops. Please give me a filename and desired width.'
		echo 'Usage: resize_image_width <filename> <width in pixels>'
	else
		sips --resampleWidth "$2" "$1" --out "$1"
	fi
}

# Prep high-res images for upload to blog-like things
blogimages() {
	shopt -s nullglob
	local images=(*.jpg)
	shopt -u nullglob

	if [ ${#images[@]} -eq 0 ]; then
		echo 'No jpg files were found in this directory.'
		return 1
	fi

	echo 'Converting images to lo-res (900px wide)...'
	for i in "${images[@]}"; do
		printf 'Resizing %s\n' "$i"
		sips --resampleWidth 900 "$i" --out "$i"
	done
	echo 'Done.'
}

# Rotates iPhone (and presumably iPad, etc) images based on their EXIF
# `Orientation` data. Removes whacky EXIF values after rotating the image.
#
# Usage: bake_exif_rotation_to_jpegs /path/to/directory
#        bake_exif_rotation_to_jpegs .
#
# Use recursively:
#   find /path/to/folder -type d -print0 | while IFS= read -r -d '' dir; do bake_exif_rotation_to_jpegs "$dir"; done
#
# Parameters: $1 - Directory path containing image files to rotate
bake_exif_rotation_to_jpegs() {
	if [[ $# -ne 1 ]]; then
		echo 'Usage: bake_exif_rotation_to_jpegs <directory>'
		return 1
	fi

	local dir="$1"

	if [[ ! -d "$dir" ]]; then
		echo "❌ Error: '$dir' is not a directory"
		return 1
	fi

	echo "📂 Processing JPEGs in: $dir"
	echo

	# Find all JPEGs (case-insensitive)
	find "$dir" -type f \( -iname "*.jpg" -o -iname "*.jpeg" \) | while read -r file; do
		filename=$(basename "$file")

		# Get orientation value (numeric)
		# Note: You can see human readable values by removing the -n and -s3 flags:
		# `exiftool <file>` - exiftool seems pretty neat!
		orientation=$(exiftool -n -s3 -Orientation "$file" 2>/dev/null || echo "1")

		orientation="${orientation:-1}"

		case "$orientation" in
		1)
			echo "🙄 Skipping (orientation seems to be standard): $filename"
			;;
		3)
			echo "🔄 Rotating 180°: $filename"
			sips --rotate 180 "$file" >/dev/null
			exiftool -overwrite_original -Orientation=1 -n "$file" >/dev/null
			;;
		6)
			echo "↩️ Rotating 90° CW: $filename"
			sips --rotate 90 "$file" >/dev/null
			exiftool -overwrite_original -Orientation=1 -n "$file" >/dev/null
			;;
		8)
			echo "↪️ Rotating 270° CW: $filename"
			sips --rotate 270 "$file" >/dev/null
			exiftool -overwrite_original -Orientation=1 -n "$file" >/dev/null
			;;
		*)
			echo "❓ Unknown orientation ($orientation), skipping: $filename"
			;;
		esac
	done

	echo
	echo "Done rotating images"
	echo
}

# Converts various image formats:
# HEIC, DNG, 3G2, 3GP, PSD, TIFF, TIF, BMP, PDF, DV, MPEG to JPEG.
# Automatically resizes images if their long edge exceeds IMAGE_LONG_EDGE_SIZE.
# Deletes original files after successful conversion.
#
# Usage:
#   convert_images_to_jpg /path/to/directory
#   convert_images_to_jpg .
#
# Parameters:
#   $1 - Directory path containing image files to convert
#
# Environment Variables:
#   IMAGE_LONG_EDGE_SIZE - Maximum size for the long edge in pixels
#
# Quality Settings:
#   - Images requiring resize: 87
#   - Images without resize: 83
#
# Returns:
#   0 on success, 1 on error
convert_images_to_jpg() {
	if [ $# -eq 0 ]; then
		echo "❌ Error: No directory path provided"
		return 1
	fi

	if [ ! -d "$1" ]; then
		echo "❌ Error: Not a directory: $1"
		return 1
	fi

	local dir="$1"

	# Keep this local so the caller's environment variable survives the call
	local long_edge_max="${IMAGE_LONG_EDGE_SIZE:-3600}"

	local files=()
	while IFS= read -r -d '' file; do
		files+=("$file")
	done < <(find "$dir" -type f \( \
		-iname "*.heic" -o \
		-iname "*.dng" -o \
		-iname "*.3g2" -o \
		-iname "*.3gp" -o \
		-iname "*.psd" -o \
		-iname "*.tiff" -o \
		-iname "*.tif" -o \
		-iname "*.bmp" -o \
		-iname "*.pdf" -o \
		-iname "*.dv" -o \
		-iname "*.mpeg" -o \
		-iname "*.mpg" \
		\) -print0)

	if [ ${#files[@]} -eq 0 ]; then
		echo "⚠️  Warning: No supported image files found in: $dir"
		return 0
	fi

	echo "📁 Found ${#files[@]} file(s) to process"

	for file in "${files[@]}"; do
		# Get the directory and filename without extension
		local file_dir=$(dirname "$file")
		local filename=$(basename "$file")
		local name="${filename%.*}"

		local output="$file_dir/$name.jpg"

		# Get image dimensions
		local width=$(sips -g pixelWidth "$file" 2>/dev/null | awk '/pixelWidth:/ {print $2}')
		local height=$(sips -g pixelHeight "$file" 2>/dev/null | awk '/pixelHeight:/ {print $2}')

		# Check if sips could read the file
		if [ -z "$width" ] || [ -z "$height" ]; then
			echo "⚠️  Warning: Could not read dimensions, skipping: $file"
			continue
		fi

		# Determine the long edge
		if [ "$width" -ge "$height" ]; then
			local long_edge=$width
		else
			local long_edge=$height
		fi

		# Convert to JPEG with quality and resize if needed
		local sips_exit
		if [ "$long_edge" -gt "$long_edge_max" ]; then
			echo "🔄 Converting and resizing: $file -> $output"
			sips -s format jpeg -s formatOptions 87 --resampleHeightWidthMax "$long_edge_max" "$file" --out "$output" >/dev/null 2>&1
			sips_exit=$?
		else
			echo "🔄 Converting (no resize needed): $file -> $output"
			sips -s format jpeg -s formatOptions 83 "$file" --out "$output" >/dev/null 2>&1
			sips_exit=$?
		fi

		if [ $sips_exit -eq 0 ]; then
			echo "✅ Successfully created: $output"
			if rm "$file"; then
				echo "🗑️  Deleted original: $file"
			else
				echo "⚠️  Warning: Failed to delete original file: $file"
			fi
		else
			echo "❌ Error converting: $file"
		fi
	done
}

download_video() {
	local url="${1:-}"
	local output_dir="$HOME/Desktop"

	if ! command -v yt-dlp &>/dev/null; then
		echo 'Error: yt-dlp is not installed. Re-run new-computer.sh, or install it with:'
		echo '  curl -L https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos -o ~/.local/bin/yt-dlp'
		echo '  chmod a+rx ~/.local/bin/yt-dlp'
		return 1
	fi

	if [[ -z "$url" ]]; then
		echo "Error: YouTube URL is required"
		echo "Usage: download_video <youtube_url> [yt-dlp options]"
		echo "Example: download_video 'https://www.youtube.com/watch?v=8MUNWKQ9_9c'"
		return 1
	fi

	mkdir -p "$output_dir"

	echo "🔍 Analyzing video: $url"
	echo "📁 Download location: $output_dir"
	echo "🎯 Target: Max 1080p, optimized for size and compatibility"
	echo ""

	# Show available formats (first 15 lines to avoid clutter)
	echo "Available formats:"
	yt-dlp -F "$url" "${@:2}" 2>/dev/null | head -15
	echo ""

	echo "🎬 Starting download..."
	echo ""

	# Download with optimized settings
	yt-dlp \
		--format-sort "res:1080,+size,+br,codec:h264:aac" \
		--format "bv*[height<=1080][ext=mp4]+ba[ext=m4a]/b[height<=1080][ext=mp4]/bv*[height<=720][ext=mp4]+ba[ext=m4a]/b[height<=720][ext=mp4]/bv*+ba/b" \
		--merge-output-format mp4 \
		--embed-thumbnail \
		--embed-metadata \
		--output "$output_dir/%(title)s [%(id)s].%(ext)s" \
		--restrict-filenames \
		--no-overwrites \
		--continue \
		--ignore-errors \
		"${@:2}" \
		"$url"

	local exit_code=$?

	if [[ $exit_code -eq 0 ]]; then
		echo ""
		echo "✅ Download completed successfully!"
		echo "📁 Video saved to: $output_dir"
		echo ""

		# Show downloaded files with sizes
		echo "📊 Downloaded files:"
		local video_id
		video_id=$(yt-dlp --print id "$url" 2>/dev/null)
		if [[ -n "$video_id" ]]; then
			find "$output_dir" -name "*${video_id}*" -type f 2>/dev/null | while read -r file; do
				if [[ -f "$file" ]]; then
					local size
					size=$(du -h "$file" 2>/dev/null | cut -f1)
					echo "   📄 $(basename "$file") - $size"
				fi
			done
		else
			# Fallback: show recent files in Desktop
			echo "   Check your Desktop for the downloaded video files"
		fi

		echo
		echo "🎉 Done! The video is optimized for maximum compatibility."

	else
		echo
		echo "❌ Download failed with exit code: $exit_code"
		echo "💡 Try checking the URL or your internet connection"
		return $exit_code
	fi
}

# Convert all mov video files in a directory into mp4's
movtomp4() {
	shopt -s nullglob
	local movies=(*.mov)
	shopt -u nullglob

	if [ ${#movies[@]} -eq 0 ]; then
		echo 'No mov files were found in this directory.'
		echo 'movtomp4 Usage: "cd" to the directory where the mov video files are located and run "movtomp4" (then go grab a coffee).'
		return 1
	fi

	local filename
	for filename in "${movies[@]}"; do
		# Only delete the mov once ffmpeg says the conversion actually worked
		if ffmpeg -i "$filename" -vcodec h264 -acodec aac -strict -2 "${filename%.mov}.mp4"; then
			echo "Converted: $filename to ${filename%.mov}.mp4"
			rm "$filename"
		else
			echo "❌ ffmpeg failed on $filename. Keeping the original."
		fi
	done
}
