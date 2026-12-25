#!/usr/bin/python

import json
import os
import sqlite3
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
    start = int(params.get('start', params.get('offset', 0)))
    limit = int(params.get('limit', 5))

    con = sqlite3.connect('/var/packages/simpleextjsapp/home/api.db')
    total = con.execute('SELECT COUNT(*) FROM magazines').fetchone()[0]
    rows = con.execute('SELECT identifier, title, description FROM magazines '
                       'ORDER BY CAST(identifier AS INTEGER) LIMIT ? OFFSET ?',
                       (limit, start)).fetchall()
    con.close()

    print(json.dumps({'success': True,
                      'total': total,
                      'result': [{'identifier': i, 'title': t, 'description': d}
                                 for i, t, d in rows]}))
else:
    print(json.dumps({'success': False}))
