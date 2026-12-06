#!/usr/bin/env bash

set -e

pr() { echo -e "\033[0;32m[+] ${1}\033[0m"; }
ask() {
	local y
	for ((n = 0; n < 3; n++)); do
		pr "$1 [y/n]"
		if read -r y; then
			if [ "$y" = y ]; then
				return 0
			elif [ "$y" = n ]; then
				return 1
			fi
		fi
		pr "Asking again..."
	done
	return 1
}

pr "Ask for storage permission"
until
	yes | termux-setup-storage >/dev/null 2>&1
	ls /sdcard >/dev/null 2>&1
do sleep 1; done
if [ ! -f ~/.rvmm_"$(date '+%Y%m')" ]; then
	pr "Setting up environment..."
	yes "" | pkg update -y && pkg upgrade -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" && pkg install -y git curl jq openjdk-21 zip
	: >~/.rvmm_"$(date '+%Y%m')"
fi
mkdir -p /sdcard/Download/revanced-spotify-module/

if [ -d revanced-spotify-module ] || [ -f config.toml ]; then
	if [ -d revanced-spotify-module ]; then cd revanced-spotify-module; fi
	pr "Checking for revanced-spotify-module updates"
	git fetch
	if git status | grep -q 'is behind\|fatal'; then
		pr "revanced-spotify-module is not synced with upstream."
		pr "Cloning revanced-spotify-module. config.toml will be preserved."
		cd ..
		cp -f revanced-spotify-module/config.toml .
		rm -rf revanced-spotify-module
		git clone https://github.com/FobyCool/revanced-spotify-module --recurse --depth 1
		mv -f config.toml revanced-spotify-module/config.toml
		cd revanced-spotify-module
	fi
else
	pr "Cloning revanced-spotify-module."
	git clone https://github.com/FobyCool/revanced-spotify-module --depth 1
	cd revanced-spotify-module
	sed -i '/^enabled.*/d; /^\[.*\]/a enabled = false' config.toml
	grep -q 'revanced-spotify-module' ~/.gitconfig 2>/dev/null ||
		git config --global --add safe.directory ~/revanced-spotify-module
fi

[ -f ~/storage/downloads/revanced-spotify-module/config.toml ] ||
	cp config.toml ~/storage/downloads/revanced-spotify-module/config.toml

if ask "Open rvmm-config-gen to generate a config?"; then
	am start -a android.intent.action.VIEW -d https://j-hc.github.io/rvmm-config-gen/
fi
printf "\n"
until
	if ask "Open 'config.toml' to configure builds?\nAll are disabled by default, you will need to enable at first time building"; then
		am start -a android.intent.action.VIEW -d file:///sdcard/Download/revanced-spotify-module/config.toml -t text/plain
	fi
	ask "Setup is done. Do you want to start building?"
do :; done
cp -f ~/storage/downloads/revanced-spotify-module/config.toml config.toml

SPOTIFY_APK_PATH=""
if grep -qiE '^[[:space:]]*\[.*spotify.*\]' config.toml; then
	for candidate in \
		./spotify.apk \
		~/storage/downloads/revanced-spotify-module/spotify.apk \
		~/storage/downloads/spotify.apk \
		~/storage/downloads/Spotify*.apk; do
		if [ -f "$candidate" ]; then
			SPOTIFY_APK_PATH="$candidate"
			break
		fi
	done

	if ask "Provide a local Spotify APK (recommended to avoid APKMirror 403)?"; then
		while true; do
			pr "Enter path to Spotify APK (or drag/paste file path, or leave empty to skip):"
			read -r user_apk || user_apk=""
			user_apk="${user_apk/#\~/$HOME}"
			user_apk="${user_apk//\"/}"
			if [ -z "$user_apk" ]; then
				SPOTIFY_APK_PATH=""
				break
			elif [ -f "$user_apk" ] && unzip -tq "$user_apk" >/dev/null 2>&1; then
				cp -f "$user_apk" ./spotify.apk
				SPOTIFY_APK_PATH="$PWD/spotify.apk"
				break
			else
				pr "Invalid path or corrupt APK. Try again or press Enter to skip."
			fi
		done
	elif [ -n "$SPOTIFY_APK_PATH" ] && unzip -tq "$SPOTIFY_APK_PATH" >/dev/null 2>&1; then
		cp -f "$SPOTIFY_APK_PATH" ./spotify.apk
		SPOTIFY_APK_PATH="$PWD/spotify.apk"
	else
		SPOTIFY_APK_PATH=""
	fi
fi

if [ -n "$SPOTIFY_APK_PATH" ]; then
	export SPOTIFY_APK="$SPOTIFY_APK_PATH"
	pr "Using Spotify APK: $SPOTIFY_APK"


./build.sh

cd build
PWD=$(pwd)
for op in *; do
	[ "$op" = "*" ] && {
		pr "glob fail"
		exit 1
	}
	mv -f "${PWD}/${op}" ~/storage/downloads/revanced-spotify-module/"${op}"
done

pr "Outputs are available in /sdcard/Download/revanced-magisk-module folder"
am start -a android.intent.action.VIEW -d file:///sdcard/Download/revanced-magisk-module -t resource/folder
sleep 2
am start -a android.intent.action.VIEW -d file:///sdcard/Download/revanced-magisk-module -t resource/folder
