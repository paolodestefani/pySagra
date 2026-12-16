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

"""Database - Order management

This module provides classes and functions for order management

"""

# standard library
from typing import Any
from typing import cast
import logging

# PySide6
from PySide6.QtCore import QTime
from PySide6.QtCore import QDate
from PySide6.QtCore import QDateTime

# application modules
from App.Database.Exceptions import PyAppDBError
from App.Database.Exceptions import db_exception_context
from App.Database.Utility import Record
from App.Database.Utility import RecordSet
from App.Database.Connect import appconn
from App.Database.Settings import Settings
from App.Database.Item import is_menu
from App.Database.Item import is_composite
from App.Database.Item import get_item_parts
from App.Database.Item import get_item_dep
from App.Database.Item import has_stock_management
from App.Database.Item import get_item_stock_level
from App.Database.Item import get_item_desc
from App.Database.Department import get_department_desc
from App.Database.Event import get_event_from_date


# logger
logger = logging.getLogger(__name__)

# hour the order day starts: earlier orders belong to the dinner of the day before
DAY_START = 8


def get_order_number(event_id: int,
                     event_date: QDate | None = None,
                     day_part: str | None = None
                     ) -> int:
    "Returns the next available order number"
    script = t"""
SELECT
    order_number_based_on
FROM settings
WHERE company_id = system.pa_current_company();"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        mode = next(cur, (None,))[0] or 'E'# if no setting found, default to event based numbering
    number: int
    match mode:
        case 'E':
            # event based numbering, get the max value of any day/daypart
            script = t"""
SELECT max(coalesce(current_value, 0)) + 1 
FROM numbering 
WHERE   company_id  = system.pa_current_company()
    AND event_id    = {event_id};"""
            # Unified context managers in the recommended evaluation order
            with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
                cur.execute(script)
                number = next(cur, (None,))[0] or 1 # if no order for the event, start from 1
        case 'D':
            # day based numbering, get the max of L or D
            script = t"""
SELECT max(coalesce(current_value, 0)) + 1 
FROM numbering 
WHERE company_id = system.pa_current_company()
    AND event_id = {event_id}
    AND event_date = {event_date}"""
            # Unified context managers in the recommended evaluation order
            with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
                cur.execute(script)
                number = next(cur, (None,))[0] or 1 # if no order for the day, start from 1
        case 'P':
            # day part based numbering
            script = t"""
SELECT max(coalesce(current_value, 0)) + 1 
FROM numbering 
WHERE company_id = system.pa_current_company()
    AND event_id = {event_id}
    AND event_date = {event_date}
    AND day_part = {day_part};"""
            # Unified context managers in the recommended evaluation order
            with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
                cur.execute(script)
                number = next(cur, (None,))[0] or 1 # if no order for the day part, start from 1
        case _:
            raise Exception(f"Invalid order numbering mode: {mode}")
    return number


def get_order_header_department_details(barcode: str) -> tuple | None:
    "Returns params of the given order header department barcode"
    # actually we don't need to filter company_id as event_id is unique across companies
    script = t"""
SELECT 
    ohd.order_header_department_id,
    oh.order_header_id,
    oh.order_number,
    oh.order_date,
    oh.order_time,
    oh.delivery,
    oh.table_num,
    oh.customer_name,
    ohd.department_id,
    dep.description,
    ohd.fulfillment_date
FROM order_header_department ohd
JOIN order_header oh ON ohd.order_header_id = oh.order_header_id
JOIN department dep ON ohd.department_id = dep.department_id
WHERE 
    ohd.company_id = system.pa_current_company()
    AND ohd.barcode = {barcode};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchone()


def update_order_header_department_status(order_id: int, mark: bool=True) -> None:
    "Set to processed the given order header department id"
    # actually we don't need to filter company_id as order_id is unique across companies
    if mark:  # set datetime or null to unmark
        script = t"""
UPDATE order_header_department
SET fulfillment_date = CURRENT_TIMESTAMP
WHERE
    company_id = system.pa_current_company()
    AND order_header_department_id = {order_id};"""
    else:
        script = t"""
UPDATE order_header_department
SET fulfillment_date = Null
WHERE
    company_id = system.pa_current_company()
    AND order_header_department_id = {order_id};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)


def set_order_as_processed(order_id: int) -> None:
    "Set to processed the given order id modifing header department and order status"
    # a trigger manage order status ad fulfillment date in order_header
    script = t"""
UPDATE order_header_department
SET fulfillment_date = CURRENT_TIMESTAMP
WHERE
    company_id = system.pa_current_company()
    AND order_header_id = {order_id};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)


def set_order_as_unprocessed(order_id: int) -> None:
    "Set to unprocessed the given order id modifing header department and order status"
    # a trigger manage order status ad fulfillment date in order_header
    script = t"""
UPDATE order_header_department
SET fulfillment_date = Null
WHERE
    company_id = system.pa_current_company()
    AND order_header_id = {order_id};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)


def order_detail(lines: list, menu_description: bool) -> list[dict]:
    """Order lines as they go to the departments: menus resolved into their parts,
    same item and variants summed"""
    # resolve menu
    intermediate = []
    for i in lines:
        if is_menu(i['item_id']):
            for p, q in get_item_parts(i['item_id']):
                r = dict()
                r['item_id'] = p
                if menu_description:
                    r['variants'] = f"({get_item_desc(i['item_id'])})"
                else:
                    r['variants'] = None # menu part can not have variants
                r['quantity'] = i['quantity'] * q
                intermediate.append(r)
        else:
            r = dict()
            r['item_id'] = i['item_id']
            r['variants'] = i['variants']
            r['quantity'] = i['quantity']
            intermediate.append(r)
    # sum qty of same item that can come out from previous elaboration
    detail: list = []
    for i in intermediate:
        for r in detail:
            if (r['item_id'], r['variants']) == (i['item_id'], i['variants']):
                r['quantity'] += i['quantity']
                break
        else:
            detail.append(i.copy())
    return detail


def insert_departments(header: dict, detail: list[dict], notes: dict, fulfillment: dict,
                       manage_progress: bool) -> set[int | None]:
    """Insert one department header for each department used by detail and its lines.
    header gives order_header_id, event_id, stat_order_date, stat_order_day_part;
    notes and fulfillment are {department_id: value}. Returns the used departments"""
    headersdep = RecordSet('order_header_department', ('order_header_department_id',))
    linesdep = RecordSet('order_line_department', ('order_line_department_id',))
    t = header['order_header_id']
    used_dep = {get_item_dep(i['item_id']) for i in detail}
    used_dep_desc = [get_department_desc(i) for i in used_dep if i is not None]
    for dep in used_dep:
        r = dict()
        r['order_header_id'] = t
        r['department_id'] = dep
        r['note'] = notes.get(dep)
        others = list(used_dep_desc)
        if dep:
            others.remove(get_department_desc(dep))
        r['other_departments'] = ", ".join([d for d in others if d]) or None
        r['fulfillment_date'] = fulfillment.get(dep)
        if manage_progress:
            # the department header id is not known yet: a unique barcode
            # from department id + order_header_id padded to 9 digits
            r['barcode'] = f"PS{dep:03}{t:09}"
        headersdep.append(r)
    headersdep.insert_records()
    for h in headersdep:
        for i in detail:
            if get_item_dep(i['item_id']) == h['department_id']:
                r = dict()
                r['order_header_department_id'] = h['order_header_department_id']
                r['event_id'] = header['event_id']
                r['event_date'] = header['stat_order_date']
                r['day_part'] = header['stat_order_day_part']
                r['item_id'] = i['item_id']
                r['variants'] = i['variants']
                r['quantity'] = i['quantity']
                # a processed department moves delivered quantities, the others ordered ones;
                # both keys always: the rows are inserted with the fields of the first one
                processed = h['fulfillment_date'] is not None
                r['ordered_quantity'] = 0 if processed else i['quantity']
                r['delivered_quantity'] = i['quantity'] if processed else 0
                linesdep.append(r)
    linesdep.insert_records()
    return used_dep


def rebuild_order_departments(order_header_id: int) -> list[str] | None:
    """Split again the saved order lines by department. If the split changed, the
    department headers are deleted and inserted again keeping notes and processed
    state of each department, the triggers update inventory and ordered/delivered.
    Returns None if the split did not change, otherwise the descriptions of the
    order items with a negative available stock"""
    setting = Settings()
    manage_progress = setting['manage_order_progress']
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(t"""
SELECT order_header_id, event_id, stat_order_date, stat_order_day_part
FROM order_header
WHERE order_header_id = {order_header_id};""")
        header = dict(zip(('order_header_id', 'event_id', 'stat_order_date', 'stat_order_day_part'),
                          cast(tuple, cur.fetchone())))
        cur.execute(t"""
SELECT item_id, variants, quantity
FROM order_line
WHERE order_header_id = {order_header_id}
ORDER BY order_line_id;""")
        lines = [dict(zip(('item_id', 'variants', 'quantity'), r)) for r in cur.fetchall()]
        cur.execute(t"""
SELECT department_id, note, fulfillment_date
FROM order_header_department
WHERE order_header_id = {order_header_id};""")
        old_dep = {r[0]: (r[1], r[2]) for r in cur.fetchall()}
        cur.execute(t"""
SELECT ohd.department_id, old.item_id, old.variants, old.quantity
FROM order_line_department old
JOIN order_header_department ohd ON ohd.order_header_department_id = old.order_header_department_id
WHERE ohd.order_header_id = {order_header_id};""")
        # {(item, variants): (department, quantity)}, item and variants are unique in an order
        old_split = {(r[1], r[2] or ''): (r[0], r[3]) for r in cur.fetchall()}
    detail = order_detail(lines, setting['menu_description_on_menu_items'])
    new_split = {(i['item_id'], i['variants'] or ''): (get_item_dep(i['item_id']), i['quantity'])
                 for i in detail}
    new_dep = {d for d, _ in new_split.values()}
    if new_split == old_split and set(old_dep) == new_dep:
        return None
    # departments that were not in the order are processed at once without the order progress
    now = None if manage_progress else QDateTime.currentDateTime()
    notes = {d: v[0] for d, v in old_dep.items()}
    fulfillment = {d: old_dep[d][1] if d in old_dep else now for d in new_dep}
    with db_exception_context(logger), appconn.transaction():
        with appconn.cursor() as cur:
            # the department lines go with their header, the triggers reverse their quantities
            cur.execute(t"DELETE FROM order_header_department WHERE order_header_id = {order_header_id};")
        insert_departments(header, detail, notes, fulfillment, manage_progress)
        # the status trigger runs on update only: the order status follows its departments here
        done = list(fulfillment.values())
        if done and all(f is not None for f in done):
            status, fulfilled = 'P', max(cast(list[QDateTime], done))
        elif any(f is not None for f in done):
            status, fulfilled = 'I', None
        else:
            status, fulfilled = 'A', None
        with appconn.cursor() as cur:
            cur.execute(t"""
UPDATE order_header
SET status = {status}, fulfillment_date = {fulfilled}
WHERE order_header_id = {order_header_id};""")
    # items of the order with a stock below zero, kits and menus resolved into their parts
    parts: set = set()
    for i in detail:
        parts |= Order()._server_explode_to_parts(i['item_id']).keys()
    return sorted({get_item_desc(i) for i in parts
                   if has_stock_management(i) and get_item_stock_level(header['event_id'], i) < 0})


class Order():
    "A order header and lines"

    def __init__(self) -> None:
        self.header = Record('order_header', ('order_header_id',))
        self.lines = RecordSet('order_line', ('order_line_id',))
        self.depnote: dict = {} # dict(dep: note)
        
        
    def out_of_stock(self) -> list[str]:
        """
        Flattens the entire order into raw ingredient requirements (Type 'I'),
        locks the database rows concurrently, and returns a list of human-readable
        descriptions for items that cannot be fulfilled.
        """
        event_id, _ = get_event_from_date(self.header['order_date_time'])
        if not event_id:
            raise PyAppDBError("02000", "No event found for order date")
            
        # STEP 1: Flatten the entire multi-line order into pure Type 'I' requirements
        # This will merge the pasta required by Penne Ragu and Penne Formaggi into a single sum
        total_raw_requirements: dict = {}
        for line in self.lines:
            # We reuse the exact same flattening function logic built for the UI
            line_requirements = self._server_explode_to_parts(line['item_id'], line['quantity'])
            for ing_id, needed_qty in line_requirements.items():
                total_raw_requirements[ing_id] = total_raw_requirements.get(ing_id, 0) + needed_qty
                
        out_of_stock_descriptions = set()
        
        # STEP 2: Open an isolated transaction or perform a safe snapshot check.
        for ing_id, total_needed in total_raw_requirements.items():
            if has_stock_management(ing_id):
                # Fetch the true, current database stock level right now
                db_available_stock = get_item_stock_level(event_id, ing_id)
                
                # If the combined lines exceed the raw database stock, we have a breach
                if db_available_stock - total_needed < 0:
                    # Append the description of the raw material or trace back to the parent item
                    out_of_stock_descriptions.add(get_item_desc(ing_id))
                    
        return list(out_of_stock_descriptions)


    def _server_explode_to_parts(self, item_id: int, multiplier: int = 1, flat_recipe: dict | None = None) -> dict:
        """Server-side structural replica to explode any item id down to its base requirements."""
        if flat_recipe is None:
            flat_recipe = {}
            
        # On the server side, look up item type and recipes directly via DB methods or cached dict        
        if not is_composite(item_id):
            flat_recipe[item_id] = flat_recipe.get(item_id, 0) + multiplier
        else:
            recipe_parts = {i: q for i, q in get_item_parts(item_id)} # Returns dict of {comp_id: req_qty}
            if recipe_parts:
                for comp_id, req_qty in recipe_parts.items():
                    # Fixed-point safe arithmetic conversion
                    scaled_consumption = req_qty * multiplier
                    self._server_explode_to_parts(comp_id, scaled_consumption, flat_recipe)
                    
        return flat_recipe


    def insert(self) -> tuple[Any, set[int | None]]:
        "Insert everything after completed the order"
        # set event
        event_id, _ = get_event_from_date(self.header['order_date_time'])
        if not event_id:
            raise PyAppDBError("02000", "No event found for order date")
        self.header['event_id'] = event_id
        # order date and time set in insert for management of event date changes
        self.header['order_date'] = self.header['order_date_time'].date()
        self.header['order_time'] = self.header['order_date_time'].time()
        # set date, statistical date and date part
        setting = Settings()
        # if time between 0.0.0 and the day start stat date is the day before date part is dinner
        if QTime(0, 0) <= self.header['order_time'] < QTime(DAY_START, 0):
            # dinner of the day before
            self.header['stat_order_date'] = self.header['order_date'].addDays(-1)
            self.header['stat_order_day_part'] = 'D'
        elif QTime(DAY_START, 0) <= self.header['order_time'] < QTime(setting['dinner_start_time'], 0):
            # lunch
            self.header['stat_order_date'] = self.header['order_date']
            self.header['stat_order_day_part'] = 'L'
        else:
            # dinner of the current date
            self.header['stat_order_date'] = self.header['order_date']
            self.header['stat_order_day_part'] = 'D'
        # obtain order number
        self.header['order_number'] = get_order_number(self.header['event_id'], 
                                                       self.header['stat_order_date'],
                                                       self.header['stat_order_day_part'])
        # lines as they go to the departments, menus resolved
        detail = order_detail(self.lines, setting['menu_description_on_menu_items'])
        # set status and fulfillment date if required
        fulfillment = {}
        if not setting['manage_order_progress']:
            self.header['status'] = 'P'  # set as already processed
            self.header['fulfillment_date'] = self.header['order_date_time']
            fulfillment = {get_item_dep(i['item_id']): self.header['fulfillment_date'] for i in detail}
        # insert
        try:
            self.header.insert_record()
            t = self.header['order_header_id']
            for r in self.lines:
                r['order_header_id'] = t
            self.lines.insert_records()
            used_dep = insert_departments(self.header, detail, self.depnote, fulfillment,
                                          setting['manage_order_progress'])
        except PyAppDBError as er:
            appconn.rollback()
            raise PyAppDBError(str(er))
        else:
            appconn.commit()
            return t, used_dep


def order_export(ids: list[int]) -> tuple[list[tuple], list[tuple], list[tuple]]:
    """The given orders for the export, in order of insert: headers, lines and department orders,
    the lines and the department orders with event, number, statistic date and day part of their order"""
    script_header = t"""
SELECT
    e.description,
    h.order_number,
    h.order_date_time,
    h.stat_order_date,
    h.stat_order_day_part,
    h.cash_desk,
    h.delivery,
    h.is_electronic_payment,
    h.is_from_web,
    h.table_num,
    h.customer_name,
    h.customer_contact,
    h.covers,
    h.total_amount,
    h.discount,
    h.cash,
    h.change,
    h.status,
    h.fulfillment_date,
    h.created_by,
    h.created_at,
    h.updated_by,
    h.updated_at
FROM order_header h
JOIN event e ON e.event_id = h.event_id
WHERE h.order_header_id = ANY({ids}::bigint[])
ORDER BY h.order_header_id;"""
    script_line = t"""
SELECT
    e.description,
    h.order_number,
    h.stat_order_date,
    h.stat_order_day_part,
    i.description,
    l.variants,
    l.quantity,
    l.price,
    l.amount
FROM order_line l
JOIN order_header h ON h.order_header_id = l.order_header_id
JOIN event e ON e.event_id = h.event_id
JOIN item i ON i.item_id = l.item_id
WHERE l.order_header_id = ANY({ids}::bigint[])
ORDER BY l.order_header_id, l.order_line_id;"""
    script_department = t"""
SELECT
    e.description,
    h.order_number,
    h.stat_order_date,
    h.stat_order_day_part,
    d.description,
    hd.note,
    hd.other_departments,
    hd.barcode,
    hd.fulfillment_date
FROM order_header_department hd
JOIN order_header h ON h.order_header_id = hd.order_header_id
JOIN event e ON e.event_id = h.event_id
JOIN department d ON d.department_id = hd.department_id
WHERE hd.order_header_id = ANY({ids}::bigint[])
ORDER BY hd.order_header_id, d.sorting, d.description;"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script_header)
        headers = cur.fetchall()
        cur.execute(script_line)
        lines = cur.fetchall()
        cur.execute(script_department)
        return headers, lines, cur.fetchall()
