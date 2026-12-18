#!/bin/zsh --no-rcs

####################################################################################################
#
# Delete Browser Data
#
####################################################################################################
#
# Description
#
#   Allows users to delete cache, history, and cookies for installed browsers
#   using Swift Dialog.
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Jamf Parameters
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# No Jamf parameters used in this script

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Variable Types
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

typeset browser_choice
typeset dialog_pid

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logged_in_user=$( /usr/bin/stat -f %Su /dev/console )
user_home=$( /usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}' )
first_name=$( /usr/bin/dscl . -read "/Users/${logged_in_user}" RealName | /usr/bin/awk 'NR==2 { print $1 }' )

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Script Info
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

script_title="Delete Browser Data"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

log_dir="$user_home/Library/Logs/ORG"
log_name="$script_title $( /bin/date "+%Y-%m-%d %H.%M.%S" ).log"
logfile="$log_dir/$log_name"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Dialog
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

dialog="/usr/local/bin/dialog"
dialog_title="Delete Browser Data"
banner_color="colour=#000080"
macos_ver=$( sw_vers -productVersion | xargs )

json_opts=$( mktemp /var/tmp/DeleteBrowserData.XXXXX )
cmd_file=$( mktemp /var/tmp/DeleteBrowserDataCmd.XXXXX )
/bin/chmod 644 "${cmd_file}"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Browser Cache Paths
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

chrome_cache="${user_home}/Library/Application Support/Google/Chrome/Default"
firefox_cache="${user_home}/Library/Application Support/Firefox/Profiles"
safari_cache="${user_home}/Library/Safari"
edge_cache="${user_home}/Library/Application Support/Microsoft Edge/Default"

chrome_tmp=$( mktemp -d /var/tmp/DeleteBrowserDataChrome.XXXXX )
edge_tmp=$( mktemp -d /var/tmp/DeleteBrowserDataEdge.XXXXX )

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging & Exit
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal and log file; pass "banner" as $2 to skip timestamp
logMe() {
	local msg="$1"
	local notimestamp="$2"

	if [[ -z "$msg" || -n "$notimestamp" ]]; then
		echo "$msg"
		[[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
		return
	fi

	local ts
	ts=$( /bin/date "+%b %e %T" )

	echo "$ts $msg"
	[[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
	logMe "✅ $1"
}

# Logs a warning message
logWarn() {
	logMe "⚠️ $1"
}

# Logs an error message
logError() {
	logMe "❌ $1"
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ ${script_title} Complete" "banner"
	else
		logMe " ❌ ${script_title} Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"
	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Cleanup
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Removes temp files before exiting
cleanupAndExit() {
	[[ -f "${json_opts}" ]] && /bin/rm -f "${json_opts}"
	[[ -f "${cmd_file}" ]] && /bin/rm -f "${cmd_file}"
	[[ -d "${chrome_tmp}" ]] && /bin/rm -rf "${chrome_tmp}"
	[[ -d "${edge_tmp}" ]] && /bin/rm -rf "${edge_tmp}"
	exitScript 0
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Dialog
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Writes the JSON checkboxes file for Swift Dialog
buildJsonOpts() {

	local app_safari="/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app"
	local app_firefox="/Applications/Firefox.app"
	local app_chrome="/Applications/Google Chrome.app"
	local app_edge="/Applications/Microsoft Edge.app"

	echo '{"checkboxstyle" : {
        "style" : "switch",
        "size"  : "regular" },' > "${json_opts}"

	echo ' "checkbox" : [' >> "${json_opts}"
	echo '{ "label" : "Safari",        "checked" : false, "icon" : "'"${app_safari}"'" },' >> "${json_opts}"
	[[ -e "${app_firefox}" ]] && echo '{ "label" : "Firefox",       "checked" : false, "icon" : "'"${app_firefox}"'" },' >> "${json_opts}"
	[[ -e "${app_chrome}" ]]  && echo '{ "label" : "Google Chrome", "checked" : false, "icon" : "'"${app_chrome}"'" },'  >> "${json_opts}"
	[[ -e "${app_edge}" ]]    && echo '{ "label" : "Microsoft Edge","checked" : false, "icon" : "'"${app_edge}"'" },'    >> "${json_opts}"
	echo ']}' >> "${json_opts}"
	chmod 644 "${json_opts}"
}

# Presents the browser picker dialog and captures the user's selection
showBrowserPicker() {

	local btn
	local msg="Hello, ${first_name}.<br><br>"
	msg+="Delete cache, history, and cookies for the selected browsers installed on your Mac.<br><br>"
	msg+="**Warning:** Each browser will be quit during this process. Open tabs will not be preserved."

	browser_choice=$( "${dialog}" \
		--message "${msg}" \
		--messageposition top \
		--icon "SF=globe,color=blue" \
		--overlayicon computer \
		--moveable \
		--bannerimage "${banner_color}" \
		--bannertitle "${dialog_title}" \
		--subtitle "macOS ${macos_ver}" \
		--width 920 \
		--height 600 \
		--buttonstyle center \
		--jsonfile "${json_opts}" \
		--quitkey 0 \
		--button1text "Delete" \
		--button2text "Cancel" \
		--json 2>/dev/null )
	btn=$?

	[[ ${btn} -eq 2 || ${btn} -eq 10 ]] && cleanupAndExit
}

# Opens a progress bar dialog as the logged-in user via a command file
showProgressDialog() {

	/usr/bin/sudo -u "${logged_in_user}" "${dialog}" \
		--title "${dialog_title}" \
		--message "Please wait while browser data is being deleted…" \
		--icon "SF=globe,color=blue" \
		--overlayicon computer \
		--bannerimage "${banner_color}" \
		--bannertitle "${dialog_title}" \
		--progress \
		--progresstext "Starting…" \
		--width 620 \
		--height 300 \
		--commandfile "${cmd_file}" \
		--quitkey 0 \
		--button1text "Please Wait" \
		--button1disabled 2>/dev/null &
	dialog_pid=$!
}

# Sends a command to the progress dialog via the command file
updateProgress() {
	echo "${1}" >> "${cmd_file}"
}

# Closes the progress dialog and shows a completion message as the logged-in user
showDoneDialog() {

	updateProgress "quit:"
	sleep 0.5

	/usr/bin/sudo -u "${logged_in_user}" "${dialog}" \
		--message "Browser data has been deleted." \
		--icon "SF=globe,color=blue" \
		--overlayicon "SF=checkmark.circle.fill,color=green" \
		--bannerimage "${banner_color}" \
		--bannertitle "${dialog_title}" \
		--width 620 \
		--height 300 \
		--buttonstyle center \
		--button1text "OK" \
		--quitkey 0 2>/dev/null
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Browser Cache Clearing
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Quits Safari and removes its cache, history, and cookie files
clearSafari() {

	logMe "Clearing Safari cache..."

	/usr/bin/pgrep -f "Safari" &>/dev/null && osascript -e 'quit app "Safari"' && sleep 0.5

	local files=(
		"${safari_cache}/History.db"
		"${safari_cache}/History.db-shm"
		"${safari_cache}/History.db-wal"
		"${safari_cache}/CloudTabs.db"
		"${safari_cache}/CloudTabs.db-shm"
		"${safari_cache}/CloudTabs.db-wal"
		"${safari_cache}/PerSitePreferences.db"
		"${safari_cache}/Downloads.plist"
		"${safari_cache}/SearchDescriptions.plist"
		"${safari_cache}/RecentlyClosedTabs.plist"
		"${safari_cache}/LocalStorage"
		"${safari_cache}/Favicon Cache"
		"${safari_cache}/Touch Icons Cache"
		"${user_home}/Library/Cookies"
	)

	for item in "${files[@]}"; do
		if [[ -e "${item}" ]]; then
			/bin/rm -rf "${item}"
			logSuccess "Removed: ${item}"
		fi
	done

	local saved_state="${user_home}/Library/Saved Application State/com.apple.Safari.savedState"
	if [[ -e "${saved_state}" ]]; then
		/bin/launchctl asuser $( /usr/bin/id -u "${logged_in_user}" ) /bin/rm -rf "${saved_state}"
		logSuccess "Removed: ${saved_state}"
	fi
}

# Quits Firefox and removes its cache, history, and cookie files across all profiles
clearFirefox() {

	logMe "Clearing Firefox cache..."

	/usr/bin/pgrep -f "Firefox" &>/dev/null && osascript -e 'quit app "Firefox"' && sleep 0.5

	local delete_files=(
		places.sqlite places.sqlite-shm places.sqlite-wal
		downloads.sqlite formhistory.sqlite
		cookies.sqlite cookies.sqlite-shm cookies.sqlite-wal
		sessionstore.bak sessionstore.js search.sqlite
	)
	local delete_dirs=( Cache OfflineCache datareporting )

	local IFS=$'\n'
	for dir in $( ls "${firefox_cache}/" ); do
		[[ ! -d "${firefox_cache}/${dir}" ]] && continue
		for item in "${delete_files[@]}"; do
			if [[ -e "${firefox_cache}/${dir}/${item}" ]]; then
				/bin/rm "${firefox_cache}/${dir}/${item}"
				logSuccess "Removed: ${firefox_cache}/${dir}/${item}"
			fi
		done
		for item in "${delete_dirs[@]}"; do
			if [[ -e "${firefox_cache}/${dir}/${item}" ]]; then
				/bin/rm -r "${firefox_cache}/${dir}/${item}"
				logSuccess "Removed: ${firefox_cache}/${dir}/${item}"
			fi
		done
	done
}

# Quits Chrome, preserves bookmarks and extensions, wipes the profile, then restores saved files
clearChrome() {

	logMe "Clearing Google Chrome cache..."

	local keep_files=( Preferences Bookmarks Bookmarks.bak Favicons )
	local keep_dirs=( Extensions )

	for item in "${keep_files[@]}"; do
		[[ -e "${chrome_cache}/${item}" ]] && mv "${chrome_cache}/${item}" "${chrome_tmp}/"
	done
	for dir in "${keep_dirs[@]}"; do
		mkdir -p "${chrome_tmp}/${dir}"
		cp -r "${chrome_cache}/${dir}/." "${chrome_tmp}/${dir}/"
	done

	/usr/bin/pgrep -f "Google Chrome" &>/dev/null && osascript -e 'quit app "Chrome"' && sleep 0.5

	/bin/rm -rf "${chrome_cache}"
	mkdir -p "${chrome_cache}"
	cp -r "${chrome_tmp}/." "${chrome_cache}/"
	/usr/sbin/chown -R "${logged_in_user}" "${chrome_cache}"
	logSuccess "Google Chrome cache cleared and files restored."
}

# Quits Edge and Teams, preserves bookmarks and extensions, wipes the profile, then restores saved files
clearEdge() {

	logMe "Clearing Microsoft Edge cache..."

	local keep_files=( Preferences Bookmarks Bookmarks.bak Favicons )
	local keep_dirs=( Extensions "Managed Extension Settings" "Local Extension Settings" )

	for item in "${keep_files[@]}"; do
		[[ -e "${edge_cache}/${item}" ]] && mv "${edge_cache}/${item}" "${edge_tmp}/"
	done
	for dir in "${keep_dirs[@]}"; do
		mkdir -p "${edge_tmp}/${dir}"
		cp -r "${edge_cache}/${dir}/." "${edge_tmp}/${dir}/"
	done

	/usr/bin/pgrep -f "Microsoft Edge" &>/dev/null && osascript -e 'quit app "Microsoft Edge"' && sleep 0.5
	/usr/bin/pgrep -f "Microsoft Teams" &>/dev/null && osascript -e 'quit app "Microsoft Teams"' && sleep 0.5

	/bin/rm -rf "${edge_cache}"
	mkdir -p "${edge_cache}"
	cp -r "${edge_tmp}/." "${edge_cache}/"
	/usr/sbin/chown -R "${logged_in_user}" "${edge_cache}"
	logSuccess "Microsoft Edge cache cleared and files restored."
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
/usr/sbin/chown -R "$logged_in_user" "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " ${script_title}" "banner"
logMe "================================================================" "banner"
logMe ""

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Show Dialog and Process Selections
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Browser Selection" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

buildJsonOpts
showBrowserPicker

[[ $( echo "${browser_choice}" | /usr/bin/grep "Safari"  | /usr/bin/awk -F " : " '{print $NF}' | /usr/bin/tr -d ',' ) == "true" ]] && logMe "Selected: Safari"
[[ $( echo "${browser_choice}" | /usr/bin/grep "Firefox" | /usr/bin/awk -F " : " '{print $NF}' | /usr/bin/tr -d ',' ) == "true" ]] && logMe "Selected: Firefox"
[[ $( echo "${browser_choice}" | /usr/bin/grep "Chrome"  | /usr/bin/awk -F " : " '{print $NF}' | /usr/bin/tr -d ',' ) == "true" ]] && logMe "Selected: Google Chrome"
[[ $( echo "${browser_choice}" | /usr/bin/grep "Edge"    | /usr/bin/awk -F " : " '{print $NF}' | /usr/bin/tr -d ',' ) == "true" ]] && logMe "Selected: Microsoft Edge"

logMe ""
logMe "----------------------------------------------------------------" "banner"
logMe " Clearing Selected Browsers" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

showProgressDialog
sleep 1

if [[ $( echo "${browser_choice}" | /usr/bin/grep "Safari"  | /usr/bin/awk -F " : " '{print $NF}' | /usr/bin/tr -d ',' ) == "true" ]]; then
	updateProgress "progresstext: Clearing Safari…"
	clearSafari
	sleep 1
fi

if [[ $( echo "${browser_choice}" | /usr/bin/grep "Firefox" | /usr/bin/awk -F " : " '{print $NF}' | /usr/bin/tr -d ',' ) == "true" ]]; then
	updateProgress "progresstext: Clearing Firefox…"
	clearFirefox
	sleep 1
fi

if [[ $( echo "${browser_choice}" | /usr/bin/grep "Chrome"  | /usr/bin/awk -F " : " '{print $NF}' | /usr/bin/tr -d ',' ) == "true" ]]; then
	updateProgress "progresstext: Clearing Google Chrome…"
	clearChrome
	sleep 1
fi

if [[ $( echo "${browser_choice}" | /usr/bin/grep "Edge"    | /usr/bin/awk -F " : " '{print $NF}' | /usr/bin/tr -d ',' ) == "true" ]]; then
	updateProgress "progresstext: Clearing Microsoft Edge…"
	clearEdge
	sleep 1
fi

showDoneDialog

####################################################################################################
#
# Exit
#
####################################################################################################

cleanupAndExit