#!/bin/bash

INTERVAL=60

s_time=""
next_arg=0
interval_set=0

declare -a members=()

HELP="""Usage: $0 [-i/--interval <POLLING_INTERVAL>] <HH:MM:SS> <file-path> ...

2026 (c) noxie64

Rotate wallpapers by time.

Positional args:
    <HH:MM:SS>      Time to set the wallpaper. Atleast one must be specified.
    <file>          Path to the wallpaper
    ...             Set as much as you want

Flags:
    -i, --interval  Set polling-interval in seconds.
"""
error() {
    printf "%s\nFor usage see --help\n" "$1" >&2
    exit 1
}

valid_date() {
    [[ "$1" =~ ^[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]] || return 1
    date -d "1970-01-01 $1" >/dev/null 2>&1
}

for arg in "$@";
do
    if [ "$arg" == "--help" ]; then
        echo "$HELP"
        exit 0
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
        # if ! [ -f "$arg" ]; then
        #     error "$arg is not a valid file!"
        # fi

        members+=("$(jq -nc --arg "time" "$s_time" --arg "file" "$arg" '{time: $time, file: $file}')")
        s_time=""
    fi
done

if [ "$interval_set" -gt 2 ]; then
        error "Invalid use of interval!"
fi

if [ "$((${#@} - interval_set))" -lt 1 ]; then
    error "Atleast one date and wallpaper must be specified"
fi

if [ "$(bc <<< "scale=2; ${#members[@]} != (${#@} - $interval_set) / 2")" -eq 1 ]; then
    error "Invalid number of inputs!"
fi

# sort arrays by time
readarray members < <(echo "${members[@]}" | jq -sc 'sort_by(
    .time
      | split(":")
      | map(tonumber)
      | (.[0] * 3600 + .[1] * 60 + .[2])
)[]')

echo "${members[@]}"

# start wallpaper-loop
while sleep "$INTERVAL"; do
    for swap in "${members[@]}"; do
        echo "$swap"
    done
done
