#!/usr/bin/env python
# -*- encoding: utf-8 -*-

# Author: Paolo De Stefani
# Contact: paolo <at> paolodestefani <dot> it
# Copyright (C) 2026 Paolo De Stefani
# License: GPL v3

# This file is part of pySagra.
#
# pySagra is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# pySagra is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with pySagra.  If not, see <http://www.gnu.org/licenses/>.

"""Database - Adaptation management

The adaptations (item views, sort/filters and report customizations) are rows of
system.ui_customization, with all their settings in the jsonb column data:

    item_view    {"columns": [[column, visual index, visible, size], ...]}
    sort_filter  {"filters": [[row, field, negate, operator, value], ...],
                  "sorting": [[row, field, order], ...],
                  "limit": rows or null}
    report       {"parameters": [[row, parameter, value], ...],
                  "filters": [[row, field, negate, operator, value], ...]}
                 with the report in the column report_id

The default of a user is a row of kind '<kind>_user' whose default_id is the
chosen adaptation: deleting the adaptation deletes the user defaults too.

The functions keep the adaptation types of the user interface: I(tem view),
S(ort/filter) and R(eport).
"""

# standard library
import json
import logging
from contextlib import contextmanager
from typing import Any, Iterator

# psycopg
from psycopg import Cursor
from psycopg.types.json import Jsonb

# application modules
from App.Database.Exceptions import PyAppDBError
from App.Database.Exceptions import db_exception_context
from App.Database.Connect import appconn


# logger
logger = logging.getLogger(__name__)

# the client of the customizations of this application
CLIENT = 'qt'
# adaptation type -> ui_customization kind
KINDS = {'I': 'item_view', 'S': 'sort_filter', 'R': 'report'}
# version of the export file
FILE_VERSION = 1
# columns of a customization in the export file
FIELDS = ('kind', 'class_name', 'description', 'is_default', 'sorting', 'system', 'data')


class AdaptationFileError(Exception):
    "The file to import is not an adaptation file"


@contextmanager
def _cursor() -> Iterator[Cursor]:
    "A cursor in a transaction, with the database errors raised as PyAppDBError"
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        yield cur


def _kind(adapt_type: str) -> str:
    "The ui_customization kind of an adaptation type"
    return KINDS[adapt_type]


def _get_data(cur: Cursor, adapt_id: int) -> dict[str, Any]:
    "The settings of an adaptation, empty if it does not exist"
    row = cur.execute(t"SELECT data FROM system.ui_customization WHERE id = {adapt_id};").fetchone()
    return dict(row[0]) if row else {}


def _set_data(cur: Cursor, adapt_id: int, data: dict[str, Any]) -> None:
    "Replace the settings of an adaptation"
    cur.execute(t"UPDATE system.ui_customization SET data = {Jsonb(data)} WHERE id = {adapt_id};")


# ---------------------------------------------------------------------------
# adaptations

def create_adaptation(adapt_type: str,
                      adapt_class: str,
                      description: str,
                      report_id: int | None = None,
                      system: bool = False) -> int:
    """Create a new adaptation returning the generated id"""
    kind = _kind(adapt_type)
    script = t"""
INSERT INTO system.ui_customization (client, kind, class_name, description, report_id, system)
VALUES ({CLIENT}, {kind}, {adapt_class}, {description}, {report_id}, {system})
RETURNING id;"""
    with _cursor() as cur:
        result = cur.execute(script).fetchone()
        if result is None:
            raise PyAppDBError('00000', 'Failed to create adaptation')
        return result[0]


def update_adaptation(adapt_id: int, report_id: int | None = None) -> None:
    """Update the report of an existing adaptation"""
    with _cursor() as cur:
        cur.execute(t"UPDATE system.ui_customization SET report_id = {report_id} WHERE id = {adapt_id};")


def is_system_object(adapt_id: int) -> bool:
    """Check if the adaptation id is a system object"""
    with _cursor() as cur:
        cur.execute(t"SELECT 1 FROM system.ui_customization WHERE id = {adapt_id} AND system;")
        return cur.fetchone() is not None


def delete_adaptation(adapt_id: int) -> None:
    """Delete the adaptation of the given id, with its user defaults; system ones are kept"""
    with _cursor() as cur:
        cur.execute(t"DELETE FROM system.ui_customization WHERE id = {adapt_id} AND NOT system;")


def list_adaptation(adapt_type: str, adapt_class: str) -> list[tuple[Any, ...]]:
    """Get id, description and class default of the adaptations for the given type and class"""
    kind = _kind(adapt_type)
    script = t"""
SELECT id, description, is_default
FROM system.ui_customization
WHERE client = {CLIENT}
    AND kind = {kind}
    AND class_name = {adapt_class}
    AND app_user_code IS NULL
ORDER BY sorting, description;"""
    with _cursor() as cur:
        return cur.execute(script).fetchall()


def get_adapt_sorting(adapt_id: int) -> int:
    """Returns adaptation sorting index or 0 if not found"""
    with _cursor() as cur:
        row = cur.execute(t"SELECT sorting FROM system.ui_customization WHERE id = {adapt_id};").fetchone()
        return row[0] if row else 0


def set_adapt_sorting(adapt_id: int, sorting: int) -> None:
    "Set adaptation sorting index"
    with _cursor() as cur:
        cur.execute(t"UPDATE system.ui_customization SET sorting = {sorting} WHERE id = {adapt_id};")


# ---------------------------------------------------------------------------
# settings

def get_adapt_limit(adapt_id: int) -> int | None:
    """Get row count limit for the given adaptation_id"""
    with _cursor() as cur:
        return _get_data(cur, adapt_id).get('limit')


def set_adapt_limit(adapt_id: int, limit: int | None) -> None:
    """Set row count limit for the given adaptation_id"""
    with _cursor() as cur:
        data = _get_data(cur, adapt_id)
        data['limit'] = limit
        _set_data(cur, adapt_id, data)


def get_adapt_setting(adapt_id: int) -> tuple[list[tuple[Any, ...]], list[tuple[Any, ...]], list[tuple[Any, ...]]]:
    """Get the parameters, filters and sorting of a sort/filter or report adaptation

    Every row is (type, row, field, negate, operator, value), type P, F or S"""
    with _cursor() as cur:
        data = _get_data(cur, adapt_id)
    p = [('P', row, name, None, None, value) for row, name, value in data.get('parameters', [])]
    f = [('F', row, field, negate, operator, value)
         for row, field, negate, operator, value in data.get('filters', [])]
    s = [('S', row, field, None, order, None) for row, field, order in data.get('sorting', [])]
    return p, f, s


def set_adapt_setting(adapt_id: int, columns: list[tuple[Any, ...]]) -> None:
    """Replace the settings of an adaptation

    Every row is (id, column, visual index, visible, size, type, row, field, negate,
    operator, value): type None for the columns of an item view, else P(arameter),
    F(ilter) or S(orting). The keys not given, as the limit, are kept."""
    new: dict[str, list[list[Any]]] = {}
    for _, column, visual, visible, size, kind, row, field, negate, operator, value in columns:
        if kind is None:
            new.setdefault('columns', []).append([column, visual, visible, size])
        elif kind == 'P':
            new.setdefault('parameters', []).append([row, field, value])
        elif kind == 'F':
            new.setdefault('filters', []).append([row, field, negate, operator, value])
        elif kind == 'S':
            new.setdefault('sorting', []).append([row, field, operator])
    with _cursor() as cur:
        data = _get_data(cur, adapt_id)
        # a sort/filter or report adaptation always rewrites all its lists
        if 'columns' not in new:
            for key in ('parameters', 'filters', 'sorting'):
                data.pop(key, None)
        data.update(new)
        _set_data(cur, adapt_id, data)


def get_view_columns(adapt_id: int) -> list[tuple[Any, ...]]:
    """Returns the (column, visual index, visible, size) of an item view, by visual index"""
    with _cursor() as cur:
        columns = _get_data(cur, adapt_id).get('columns', [])
    return sorted((tuple(c) for c in columns), key=lambda c: (c[1] is None, c[1] or 0))


# ---------------------------------------------------------------------------
# defaults

def set_adapt_class_default(adapt_id: int) -> None:
    """Set the adaptation as the default of its type and class"""
    script = t"""
UPDATE system.ui_customization c
SET is_default = (c.id = {adapt_id})
FROM system.ui_customization a
WHERE a.id = {adapt_id}
    AND c.client = a.client
    AND c.kind = a.kind
    AND c.class_name = a.class_name
    AND c.app_user_code IS NULL
    AND c.is_default IS DISTINCT FROM (c.id = {adapt_id});"""
    with _cursor() as cur:
        cur.execute(script)


def get_adapt_default(adapt_type: str, adapt_class: str, user: str) -> int | None:
    """Get the default adaptation of the user, or else the default of the class"""
    user_kind = _kind(adapt_type) + '_user'
    kind = _kind(adapt_type)
    script1 = t"""
SELECT default_id
FROM system.ui_customization
WHERE client = {CLIENT}
    AND kind = {user_kind}
    AND class_name = {adapt_class}
    AND app_user_code = {user};"""
    script2 = t"""
SELECT id
FROM system.ui_customization
WHERE client = {CLIENT}
    AND kind = {kind}
    AND class_name = {adapt_class}
    AND app_user_code IS NULL
    AND is_default
ORDER BY sorting
LIMIT 1;"""
    with _cursor() as cur:
        for script in (script1, script2):
            row = cur.execute(script).fetchone()
            if row is not None:
                return row[0]
        return None


def set_adapt_user_default(adapt_type: str, adapt_class: str, user: str, adapt_id: int) -> None:
    """Set the given adaptation as the default of the user"""
    user_kind = _kind(adapt_type) + '_user'
    script = t"""
INSERT INTO system.ui_customization (client, kind, class_name, description, app_user_code, default_id)
VALUES ({CLIENT}, {user_kind}, {adapt_class}, 'default', {user}, {adapt_id})
ON CONFLICT (client, kind, class_name, description, coalesce(app_user_code, ''))
DO UPDATE SET default_id = EXCLUDED.default_id;"""
    with _cursor() as cur:
        cur.execute(script)


# ---------------------------------------------------------------------------
# export, import and clear

def _kinds(adapt_types: list[str]) -> list[str]:
    "The ui_customization kinds of the adaptation types"
    return [_kind(t) for t in adapt_types]


def export_adaptations(adapt_types: list[str]) -> str:
    """The shared adaptations of the given types as the text of a JSON file

    The defaults of the users are not exported. A report is named by print method,
    code and localization, since its id changes from a database to another."""
    kinds = _kinds(adapt_types)
    script = t"""
SELECT c.kind, c.class_name, c.description, c.is_default, c.sorting, c.system, c.data,
    r.print_method, r.report_code, r.l10n
FROM system.ui_customization c
LEFT JOIN system.report r ON r.report_id = c.report_id
WHERE c.client = {CLIENT}
    AND c.kind = ANY({kinds})
    AND c.app_user_code IS NULL
ORDER BY c.kind, c.class_name, c.sorting, c.description;"""
    with _cursor() as cur:
        rows = cur.execute(script).fetchall()
    customizations = []
    for row in rows:
        item = dict(zip(FIELDS, row[:len(FIELDS)]))
        if item['kind'] == 'report':
            item['report'] = {'print_method': row[7], 'report_code': row[8], 'l10n': row[9]}
        customizations.append(item)
    return json.dumps({'application': 'pySagra', 'client': CLIENT, 'version': FILE_VERSION,
                       'customizations': customizations}, indent=4, ensure_ascii=False)


def _legacy(adaptations: list[dict[str, Any]]) -> list[dict[str, Any]]:
    "The adaptations of an old .psa file as customizations of the export file"
    kinds = {'I': 'item_view', 'S': 'sort_filter', 'R': 'report'}
    customizations = []
    for a in adaptations:
        settings = a.get('settings', [])
        def of(t: str) -> list[dict[str, Any]]:
            return sorted((s for s in settings if s.get('element_type') == t),
                          key=lambda s: s.get('layout_row') or 0)
        kind = kinds[a['type']]
        if kind == 'item_view':
            data: dict[str, Any] = {'columns': [
                [s['column_number'], s['sorting'], s['is_visible'], s['size']]
                for s in sorted(settings, key=lambda s: s.get('column_number') or 0)
                if s.get('element_type') is None]}
        else:
            data = {'filters': [[s['layout_row'], s['field_name'], s['negate_state'],
                                 s['operator_sql'], s['widget_value']] for s in of('F')]}
            if kind == 'sort_filter':
                data['sorting'] = [[s['layout_row'], s['field_name'], s['operator_sql']] for s in of('S')]
                data['limit'] = a.get('row_count_limit')
            else:
                data['parameters'] = [[s['layout_row'], s['field_name'], s['widget_value']] for s in of('P')]
        item = {'kind': kind, 'class_name': a['class'], 'description': a['description'],
                'is_default': bool(a.get('is_default_for_class')),
                'sorting': a.get('class_sorting') or 0,
                'system': bool(a.get('is_system_object')), 'data': data}
        if kind == 'report':
            item['report_id'] = a.get('report_id')
        customizations.append(item)
    return customizations


def import_adaptations(text: str, adapt_types: list[str]) -> int:
    """Import the adaptations of the given types from the text of an export file

    An adaptation with the same class and description is replaced. Also the
    old .psa files are accepted. Everything is imported in one transaction:
    a report not found stops the import. Returns the adaptations imported."""
    try:
        content = json.loads(text)
    except ValueError as er:
        raise AdaptationFileError(str(er)) from er
    if isinstance(content, list):  # old .psa file
        try:
            customizations = _legacy(content)
        except (KeyError, TypeError) as er:
            raise AdaptationFileError(f'Invalid adaptation: {er}') from er
    elif (isinstance(content, dict) and content.get('client') == CLIENT
          and isinstance(content.get('customizations'), list)):
        if content.get('version', 0) > FILE_VERSION:
            raise AdaptationFileError(f"File version {content.get('version')} not supported")
        customizations = content['customizations']
    else:
        raise AdaptationFileError('Not an adaptation file of this application')
    kinds = _kinds(adapt_types)
    count = 0
    with _cursor() as cur:
        for item in customizations:
            if not isinstance(item, dict) or any(f not in item for f in FIELDS):
                raise AdaptationFileError(f'Invalid adaptation: {item}')
            if item['kind'] not in kinds:
                continue
            report_id = None
            if item['kind'] == 'report':
                if 'report' in item:
                    r = item['report']
                    row = cur.execute(t"""
SELECT report_id FROM system.report
WHERE print_method = {r['print_method']} AND report_code = {r['report_code']} AND l10n = {r['l10n']};""").fetchone()
                    name = f"{r['print_method']} {r['report_code']} {r['l10n']}"
                else:  # old file: the id of the database it came from
                    row = cur.execute(t"SELECT report_id FROM system.report WHERE report_id = {item.get('report_id')};").fetchone()
                    name = str(item.get('report_id'))
                if row is None:
                    raise AdaptationFileError(f"Report {name} of '{item['description']}' not found")
                report_id = row[0]
            cid = cur.execute(t"""
INSERT INTO system.ui_customization
    (client, kind, class_name, description, is_default, sorting, system, data, report_id)
VALUES ({CLIENT}, {item['kind']}, {item['class_name']}, {item['description']},
    {bool(item['is_default'])}, {int(item['sorting'] or 0)}, {bool(item['system'])},
    {Jsonb(item['data'])}, {report_id})
ON CONFLICT (client, kind, class_name, description, coalesce(app_user_code, ''))
DO UPDATE SET is_default = EXCLUDED.is_default, sorting = EXCLUDED.sorting,
    system = EXCLUDED.system, data = EXCLUDED.data, report_id = EXCLUDED.report_id
RETURNING id;""").fetchone()[0]
            if item['is_default']:  # only one default for each class
                cur.execute(t"""
UPDATE system.ui_customization SET is_default = false
WHERE client = {CLIENT} AND kind = {item['kind']} AND class_name = {item['class_name']}
    AND app_user_code IS NULL AND id <> {cid} AND is_default;""")
            count += 1
    return count


def clear_adaptations(adapt_types: list[str]) -> None:
    """Delete the adaptations of the given types but the system ones; their user defaults go with them"""
    kinds = _kinds(adapt_types)
    with _cursor() as cur:
        cur.execute(t"""
DELETE FROM system.ui_customization
WHERE client = {CLIENT}
    AND kind = ANY({kinds})
    AND NOT system;""")
