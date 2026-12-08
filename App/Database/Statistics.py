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

"""Database - Statistics management

This module provides classes and functions for statistics management

"""

# standard library
from typing import Any

# pandas
#import pandas as pd

# application modules
from App.Database.Exceptions import db_exception_context
from App.Database.Connect import appconn


# def load_pandas_dataframe():
#     script = """
# SELECT * 
# FROM company.bi_order_header
# WHERE company = system.pa_current_company();"""
#     try:
#         with appconn.cursor() as cur:
#             cur.execute(script)
#             df = pd.DataFrame(cur.fetchall(), columns=[desc[0] for desc in cur.description])
#             #print(df.head())
#             return df
#     except psycopg.Error as er:
#         raise PyAppDBError(er.diag.sqlstate, er.diag.message_primary, str(er))   


def load_statistic_bi_data(view: str,
                           from_event: int,
                           to_event: int
                           ) -> list[tuple[Any, ...]]:
    "Load a statistic data"
    script = f"""SELECT * FROM {view} WHERE event_id BETWEEN %s AND %s AND company_id = system.pa_current_company();"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script, (from_event, to_event))
        if cur.rowcount:
            return cur.fetchall()
        else:
            return []



def load_sales_analysis_data(events: list[int]) -> list[tuple[Any, ...]]:
    """Sales of the given events, or of all events if the list is empty, grouped by event, statistical day,
    day part, department and item, in the natural order of each of them:
    (event_id, event, date, day_part, department_id, department, department sorting,
    item_id, item, item sorting, quantity, amount, item has inventory control)"""
    script = t"""
SELECT
    e.event_id,
    e.description,
    oh.stat_order_date,
    oh.stat_order_day_part,
    d.department_id,
    d.description,
    d.sorting,
    i.item_id,
    i.description,
    i.sorting,
    sum(ol.quantity),
    sum(ol.amount),
    i.has_inventory_control
FROM order_line ol
JOIN order_header oh ON oh.order_header_id = ol.order_header_id
JOIN event e ON e.event_id = oh.event_id
JOIN item i ON i.item_id = ol.item_id
JOIN department d ON d.department_id = i.department_id
WHERE oh.company_id = system.pa_current_company()
    AND (cardinality({events}::bigint[]) = 0 OR oh.event_id = ANY({events}::bigint[]))
GROUP BY e.event_id, e.description, e.start_date, oh.stat_order_date, oh.stat_order_day_part,
    d.department_id, d.description, d.sorting, i.item_id, i.description, i.sorting, i.has_inventory_control
ORDER BY e.start_date, e.event_id, oh.stat_order_date, oh.stat_order_day_part DESC,
    d.sorting, d.description, i.sorting, i.description;"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchall()


def load_consumption_analysis_data(events: list[int]) -> list[tuple[Any, ...]]:
    """Delivered quantities of the department orders of the given events, or of all events if the list
    is empty, with the kits exploded in their parts (the menus are already exploded in the department
    orders), in the same columns and order of load_sales_analysis_data; the amount is always zero"""
    script = t"""
SELECT
    e.event_id,
    e.description,
    l.event_date,
    l.day_part,
    d.department_id,
    d.description,
    d.sorting,
    i.item_id,
    i.description,
    i.sorting,
    sum(l.delivered_quantity * coalesce(k.quantity, 1.0)),
    0::numeric,
    i.has_inventory_control
FROM order_line_department l
JOIN order_header_department ohd ON ohd.order_header_department_id = l.order_header_department_id
JOIN event e ON e.event_id = l.event_id
JOIN department d ON d.department_id = ohd.department_id
LEFT JOIN item_part k ON k.item_id = l.item_id
JOIN item i ON i.item_id = coalesce(k.part_id, l.item_id)
WHERE l.company_id = system.pa_current_company()
    AND (cardinality({events}::bigint[]) = 0 OR l.event_id = ANY({events}::bigint[]))
GROUP BY e.event_id, e.description, e.start_date, l.event_date, l.day_part,
    d.department_id, d.description, d.sorting, i.item_id, i.description, i.sorting, i.has_inventory_control
HAVING sum(l.delivered_quantity * coalesce(k.quantity, 1.0)) <> 0
ORDER BY e.start_date, e.event_id, l.event_date, l.day_part DESC,
    d.sorting, d.description, i.sorting, i.description;"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchall()
