#!/usr/bin/env bash
# Nagios check for a JBoss XML status endpoint and recent SQL errors.
# Usage: nagios_check_jboss.sh /path/to/server.log
status_url=${JBOSS_STATUS_URL:-http://127.0.0.1:8080/status?XML=true}
log_file=${1:-}
log_lines=${JBOSS_LOG_LINES:-200}

if [[ ! -f "$log_file" || ! -r "$log_file" || ! "$log_lines" =~ ^[1-9][0-9]*$ ]]; then
    printf '%s\n' 'UNKNOWN - Supply a readable log and a positive JBOSS_LOG_LINES value'
    exit 3
fi

if ! recent_log=$(tail -n "$log_lines" -- "$log_file"); then
    printf '%s\n' 'UNKNOWN - Unable to read the application log'
    exit 3
fi

sql_errors=$(grep -cF 'SQL exception' <<< "$recent_log")
if ! status=$(curl --fail --silent --max-time 5 -- "$status_url") ||
   ! grep -qiE 'currentthreadcount="[0-9]+"' <<< "$status"; then
    printf 'CRITICAL - Invalid or unavailable JBoss status; %s SQL errors in the last %s log lines\n' "$sql_errors" "$log_lines"
    exit 2
fi

if (( sql_errors > 0 )); then
    printf 'CRITICAL - %s SQL errors in the last %s log lines\n' "$sql_errors" "$log_lines"
    exit 2
fi

printf 'OK - JBoss status responded; no SQL errors in the last %s log lines\n' "$log_lines"
