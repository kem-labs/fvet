"""sarif_relative.py SARIF OUT WORKSPACE [CATEGORY]: fvet's SARIF report
made ready for GitHub code scanning (tools/action/run.sh).

URIs: fvet writes them relative to its root folder, with the base id
%SRCROOT% that originalUriBaseIds gives as the root folder's file URI.
GitHub reads a relative URI as relative to the repository's root and
ignores the base id: when the root folder is a subfolder of WORKSPACE, each
%SRCROOT% URI gets the subfolder's path in front, and %SRCROOT% becomes
WORKSPACE's URI. A run whose root is WORKSPACE, or outside it, keeps its
URIs.

Categories: run's report has a run per command, each with the category
(automationDetails.id) fvet/<command>/, which the upload keeps instead of
its own. With CATEGORY, each becomes CATEGORY/<command>/, so that reports of
several folders or jobs do not replace each other's alerts.
"""
import json
import os
import sys
import urllib.parse

src, out, workspace = sys.argv[1:4]
category = sys.argv[4].strip('/') if len(sys.argv) > 4 else ''
with open(src, encoding='utf-8') as f:
    log = json.load(f)
workspace = os.path.realpath(workspace)
for run in log.get('runs', []):
    details = run.get('automationDetails') or {}
    if category and details.get('id', '').startswith('fvet/'):
        details['id'] = category + '/' + details['id'][len('fvet/'):]
    bases = run.get('originalUriBaseIds') or {}
    base = (bases.get('%SRCROOT%') or {}).get('uri', '')
    if not base.startswith('file://'):
        continue
    root = os.path.realpath(urllib.parse.unquote(urllib.parse.urlparse(base).path))
    rel = os.path.relpath(root, workspace)
    if rel == '.' or rel == '..' or rel.startswith('..' + os.sep):
        continue
    prefix = urllib.parse.quote(rel.replace(os.sep, '/')) + '/'
    for result in run.get('results', []):
        for loc in result.get('locations', []) + result.get('relatedLocations', []):
            a = loc.get('physicalLocation', {}).get('artifactLocation', {})
            if a.get('uriBaseId') == '%SRCROOT%':
                a['uri'] = prefix + a['uri']
    bases['%SRCROOT%']['uri'] = 'file://' + urllib.parse.quote(workspace.rstrip('/') + '/')
with open(out, 'w', encoding='utf-8') as f:
    json.dump(log, f, ensure_ascii=False, indent=2)
    f.write('\n')
