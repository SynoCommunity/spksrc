#!/bin/bash

echo -e "Content-type: application/json\n\n"

USER=$(/usr/syno/synoman/webman/modules/authenticate.cgi)

if [ "${USER}" = "" ]; then
  echo '{"success": false}'
  exit 0
fi

# Parameters sent by the grid, in the URL (GET) or in the body (POST)
PARAMS="${QUERY_STRING}"
if [ "${REQUEST_METHOD}" = "POST" ]; then
  read -r -n "${CONTENT_LENGTH:-0}" BODY
  PARAMS="${PARAMS}&${BODY}"
fi

# Numeric value of a parameter, empty if absent
param() {
  echo "${PARAMS}" | tr '&' '\n' | sed -n "s/^$1=\([0-9]\{1,6\}\)$/\1/p" | tail -n 1
}

START=$(param start)
[ -z "${START}" ] && START=$(param offset)
LIMIT=$(param limit)

# Free demo key, replace it with your own
API_KEY="TqJmBqGId4ua1XmnUbOaB5Osfu5CwML8eVAD1Mul"

curl -sS "https://api.freecurrencyapi.com/v1/latest?apikey=${API_KEY}" |
  jq -c --argjson start "${START:-0}" --argjson limit "${LIMIT:-5}" '
    (.data // {} | to_entries) as $rows
    | {success: ($rows | length > 0),
       total: ($rows | length),
       result: $rows[$start:($start + $limit)]}'
