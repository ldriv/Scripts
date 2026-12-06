#!/usr/bin/env bash
# Nagios check for an expected, nonempty file on a TLS-enabled FTP server.
# Usage: nagios_check_expected_file.sh PREFIX [YYMMDD]
# Configure NAGIOS_FTP_BASE_URL and a private NAGIOS_FTP_NETRC file.
base_url=${NAGIOS_FTP_BASE_URL:-ftps://ftp.example.invalid/incoming}
netrc=${NAGIOS_FTP_NETRC:-}
prefix=${1:-}
file_date=${2:-$(date -d tomorrow +%y%m%d)}

if [[ ! "$prefix" =~ ^[A-Za-z0-9_-]+$ || ! "$file_date" =~ ^[0-9]{6}$ ||
      ! "$base_url" =~ ^ftps?:// || ! -f "$netrc" || ! -r "$netrc" ]]; then
    printf '%s\n' 'UNKNOWN - Supply a file prefix, a valid date, an FTP URL, and a readable netrc file'
    exit 3
fi

filename="$prefix$file_date.TXT"
if headers=$(curl --silent --fail --ssl-reqd --max-time 10 --head \
    --netrc-file "$netrc" -- "${base_url%/}/$filename"); then
    size=$(awk 'tolower($1) == "content-length:" { sub(/\r$/, "", $2); print $2; exit }' <<< "$headers")
    case "$size" in
        0) printf 'CRITICAL - %s is empty\n' "$filename"; exit 2 ;;
        ''|*[!0-9]*) printf 'UNKNOWN - No valid size reported for %s\n' "$filename"; exit 3 ;;
        *) printf 'OK - %s exists (%s bytes)\n' "$filename" "$size"; exit 0 ;;
    esac
else
    status=$?
    if [[ "$status" == 78 ]]; then
        printf 'CRITICAL - %s was not found\n' "$filename"
        exit 2
    fi
    printf 'UNKNOWN - Unable to check %s (curl exit %s)\n' "$filename" "$status"
    exit 3
fi
