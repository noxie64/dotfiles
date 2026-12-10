#!/bin/bash

s_time=""
declare -a members=()

error() {
    echo "$1" >&2
    exit 1
}

valid_date() {
    [[ "$1" =~ ^[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]] || return 1
    date -d "1970-01-01 $1" >/dev/null 2>&1
}

for arg in "$@";
do
    if [ -z "$s_time" ]; then
        if ! valid_date "$arg"; then
            error "Invalid date! Enter in format HH:MM:SS"
        fi
        s_time="$arg"
    else
        # current arg must be a file now
        members+=("$(jq -nc --arg "time" "$s_time" --arg "file" "$arg" '{time: $time, file: $file}')")
        s_time=""
    fi
    echo "$arg"
done
echo "echo $()"

if [ "$(bc <<< "scale=2; ${#members[@]} != ${#@} / 2")" -eq 1 ]; then
    error "Invalid number of inputs!"
fi

readarray members < <(echo "${members[@]}" | jq -sc 'sort_by(
    .time
      | split(":")
      | map(tonumber)
      | (.[0] * 3600 + .[1] * 60 + .[2])
)[]')

echo "${members[@]}"
