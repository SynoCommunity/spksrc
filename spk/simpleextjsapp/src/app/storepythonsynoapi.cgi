#!/usr/bin/python

import json
import os
import subprocess
import sys

try:
    from urllib.parse import parse_qs
except ImportError:
    from urlparse import parse_qs

sys.stdout.write("Content-type: application/json\n\n")

user = os.popen('/usr/syno/synoman/webman/modules/authenticate.cgi', 'r').read()


def read_params():
    raw = os.environ.get('QUERY_STRING', '')
    if os.environ.get('REQUEST_METHOD') == 'POST':
        length = int(os.environ.get('CONTENT_LENGTH') or 0)
        raw += '&' + sys.stdin.read(length)
    return dict((k, v[-1]) for k, v in parse_qs(raw).items())


if user:
    params = read_params()
    output = subprocess.check_output(['/usr/syno/bin/synopkg', 'list']).decode('utf-8', 'replace')

    rows = []
    for line in output.splitlines():
        name, sep, desc = line.partition(':')
        if sep:
            rows.append({'identifier': len(rows) + 1,
                         'pkg_name': name.strip(),
                         'pkg_desc': desc.strip()})

    # Filter sent by SYNO.ux.TextFilter
    query = params.get('query', '').lower()
    if query:
        rows = [r for r in rows
                if query in r['pkg_name'].lower() or query in r['pkg_desc'].lower()]

    # Paging sent by SYNO.ux.PagingToolbar
    start = int(params.get('start', params.get('offset', 0)))
    limit = int(params.get('limit', 5))

    print(json.dumps({'success': True,
                      'total': len(rows),
                      'result': rows[start:start + limit]}))
else:
    print(json.dumps({'success': False}))
