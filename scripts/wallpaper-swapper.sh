#!/bin/bash


INTERVAL=60
RED="\033[48;5;9m"
GREY="\033[38;5;240m\033[48;5;247m"
CLEAR="\033[0m"

LOG_NAME="\033[38;5;241m\033[48;5;154m$0:$CLEAR"

use_awww=0
max_time=
least_time=
current_wallpaper=
s_time=""
next_arg=0
interval_set=0

declare -a members=()

HELP="""Usage: $0 [-i/--interval <POLLING_INTERVAL>] <HH:MM:SS> <file-path> ...

2026 (c) noxie64

Rotate wallpapers by time.

Positional args:
    <HH:MM:SS>            Time to set the wallpaper. Atleast one must be specified.
    <file>                Path to the wallpaper
    ...                   Set as much as you want!

Flags:
    -i, --interval <int>  Set polling-interval in seconds.
    -a, --awww            Use awww for smooth wallpaper-transitions.
    -h, --help            Print this help-text.
"""
error() {
    printf "$LOG_NAME $RED[error]$CLEAR %s\nFor usage see --help\n" "$1" >&2
    exit 1
}

info() {
    printf "$LOG_NAME $GREY[info]$CLEAR %s\n" "$1"
}

valid_date() {
    [[ "$1" =~ ^[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]] || return 1
    date -d "1970-01-01 $1" >/dev/null 2>&1
}

format_time() {
    echo "$1" | date +'%s' -f -
}

# get time from json-val
get_time() {
    echo "$1" | jq -rc '.time'
}

get_file() {
    echo "$1" | jq -rc '.file'
}

set_wallpaper() {
    wallpaper_time="$2"
    wallpaper="$1"
    if [ -n "$current_wallpaper" ] && [ "$current_wallpaper" == "$wallpaper_time" ]; then
        return 0
    fi

    stale_swaybg="$(pgrep swaybg)"
    if [ "$use_awww" -eq 1 ]; then
        info "Transition to wallpaper $wallpaper"
        awww img "$wallpaper" --transition-type fade
    else
        info "Setting wallpaper $wallpaper"
        swaybg -i "$wallpaper" &
        if [ -n "$stale_swaybg" ]; then
            sleep 2
            echo "-> killing $stale_swaybg"
            kill $stale_swaybg
        fi
    fi
    current_wallpaper="$wallpaper_time"
}

contains() {
    subj=$1
    shift # shift all arguments to the left
    for val in "$@"; do
        if [ "$(get_time "$val")" -eq "$subj" ]; then
            return 0
        fi
    done

    return 1
}

for arg in "$@";
do
    if [ "$arg" == "--help" ] || [ "$arg" == "-h" ]; then
        echo "$HELP"
        exit 0
    fi

    if [ "$arg" == "--awww" ] || [ "$arg" == "-a" ]; then
        info "Using aww for switching wallpapers"
        use_awww=1
        shift
        continue
    fi

    if [ "$next_arg" -eq 1 ]; then
        if ! [[ "$arg" =~ ^[0-9]*$ ]]; then
            error "Invalid input for '-i'/--interval'"
        fi
        INTERVAL="$arg"
        interval_set=2
        next_arg=0
        continue
    fi

    if [ "$arg" == "--interval" ] || [ "$arg" == "-i" ] && [ "$interval_set" -eq 0 ]; then
        next_arg=1
        continue
    fi

    if [ -z "$s_time" ]; then
        if ! valid_date "$arg"; then
            error "Invalid date! Enter in format HH:MM:SS"
        fi
        s_time="$arg"
    else
        # current arg must be a file now
        if ! [ -f "$arg" ]; then
            error "$arg is not a valid file!"
        fi
        fmt_time="$(format_time "$s_time")"

        if contains "$fmt_time" "${members[@]}"; then
            error "The time specified must be unique"
        fi

        members+=("$(jq -nc --arg "time" "$fmt_time" --arg "file" "$arg" '{time: $time, file: $file}')")
        if [ -z "$max_time" ] || [ "$fmt_time" -gt "$max_time" ]; then
            max_time="$fmt_time"
        fi

        if [ -z "$least_time" ] || [ "$fmt_time" -lt "$least_time" ]; then
            least_time="$fmt_time"
        fi
        s_time=""
    fi
done

if [ "$interval_set" -gt 2 ]; then
        error "Invalid use of interval!"
fi

if [ "$use_awww" -eq 1 ]; then
    info "Startin awww deamon."
    awww-daemon &
fi

if [ "$((${#@} - interval_set))" -lt 1 ]; then
    error "Atleast one date and wallpaper must be specified"
fi

if [ "$(bc <<< "scale=2; ${#members[@]} != (${#@} - $interval_set) / 2")" -eq 1 ]; then
    error "Invalid number of inputs!"
fi

# sort arrays by time
readarray members < <(echo "${members[@]}" | jq -sc 'sort_by(.time)[]')

if [ "${#members[@]}" -eq 1 ]; then
    info "Only one wallpaper set"
    set_wallpaper "$(get_file "${members[0]}")"
    exit 0
fi

#### Theory ####
# start wallpaper-loop
# count = 1
# [8] 12 15 18
# count = 14
# 8 12 [15] 18
# count = 19
# 8 12 15 [18]

# clean old swaybg instances

if [ "$use_awww" -eq 0 ]; then
    pkill swaybg
fi

while true; do
    now="$(date +'%s')"
    for (( i=0; i< ${#members[@]}; i++ )); do
        val=${members[$i]}
        s_time=$(get_time "$val")
        wallpaper=$(get_file "$val")
        if [ "$now" -lt "$least_time" ] && [ "$s_time" -eq "$least_time" ]; then
            set_wallpaper "$wallpaper" "$s_time"
            continue
        fi

        if [ "$now" -gt "$max_time" ] && [ "$s_time" -eq "$max_time" ]; then
            set_wallpaper "$wallpaper" "$s_time"
            continue
        fi

        if [ "$i" -ne $((${#members[0]} - 1)) ] && [ "$s_time" -gt "$now" ] && [ "$(get_time "${members[i - 1]}")" -lt "$now" ]; then
            set_wallpaper "$wallpaper" "$s_time"
            continue
        fi
    done
    sleep "$INTERVAL"
done
