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

"""Database - Item

This module provide functions for item database management

"""

# standard library
import logging

# application modules
from App.Database.Connect import appconn
from App.Database.Exceptions import db_exception_context


# logger
logger = logging.getLogger(__name__)


def get_variants(item_id: int | None) -> list[tuple]:
    "Get a list of variants from item_id"
    # actually we don't need to filter company_id as item_id is unique across companies
    script = t"""
SELECT 
    variant_description,
    price_delta
FROM item_variant
WHERE   company_id  = system.pa_current_company() 
    AND item_id     = {item_id}
ORDER BY sorting;"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchall()


def item_list(event_id: int, department_id: int) -> list[tuple]:
    "Get item list for supplied event and department"
    # actually we don't need to filter company_id as event_id and department_id are unique across companies
    script = t"""
SELECT 
    is_salable,
    item_type,
    item_id,
    item_description,
    price,
    pos_row,
    pos_column,
    has_inventory_control,
    has_delivered_control,
    normal_text_color,
    normal_background_color,
    has_variants,
    available
FROM vw_item_availability
WHERE 
        company_id      = system.pa_current_company() 
    AND event_id        = {event_id} 
    AND department_id   = {department_id};"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchall()
        
    
def item_web_list(event_id: int, department_id: int) -> list[tuple]:
    "Get item list for supplied event for web order"
    # actually we don't need to filter company_id as event_id and department_id are unique across companies
    script = t"""
SELECT 
    item_id,
    item_customer_description,
    price,
    is_available,
    has_variants
FROM vw_item_availability
WHERE 
        company_id      = system.pa_current_company() 
    AND is_salable      IS true 
    AND is_web_available IS true 
    AND event_id        = {event_id} 
    AND department_id   = {department_id}
ORDER BY web_sorting;"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchall()


def is_menu(item_id: int) -> bool:
    "Return True if item is a menu type item"
    # actually we don't need to filter company_id as item_id is unique across companies
    script = t"""
SELECT item_id 
FROM item 
WHERE 
        company_id  = system.pa_current_company() 
    AND item_id     = {item_id} 
    AND item_type   = 'M';"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchone() is not None


def is_kit(item_id: int) -> bool:
    "Return True if item is a kit type item"
    # actually we don't need to filter company_id as item_id is unique across companies
    script = t"""
SELECT item_id 
FROM item 
WHERE
        company_id  = system.pa_current_company()
    AND item_id     = {item_id} 
    AND item_type   = 'K';"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchone() is not None
    
    
def is_composite(item_id: int) -> bool:
    "Return True if item is a kit or a menu"
    # actually we don't need to filter company_id as item_id is unique across companies
    script = t"""
SELECT item_id 
FROM item 
WHERE
        company_id  = system.pa_current_company()
    AND item_id     = {item_id} 
    AND item_type   IN ('K', 'M');"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchone() is not None


def is_for_takeaway(item_id: int) -> bool:
    "Return True if item is available for takeaway, based on department's flag"
    # actually we don't need to filter company_id as item_id is unique across companies
    script = t"""
SELECT i.item_id
FROM item i
JOIN department d on i.department_id = d.department_id
WHERE 
        i.company_id    = system.pa_current_company()
    AND i.item_id       = {item_id} 
    AND d.is_for_takeaway IS True;"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchone() is not None


def has_stock_management(item_id: int) -> bool:
    "Return True if item's require stock management"
    # actually we don't need to filter company_id as item_id is unique across companies
    script = t"""
SELECT 
    item_id 
FROM item 
WHERE
        company_id  = system.pa_current_company()
    AND item_id     = {item_id}
    AND has_inventory_control IS true;"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchone() is not None


def get_item_parts(item_id: int) -> list[tuple]:
    "Return menu or kit components"
    # actually we don't need to filter company_id as item_id is unique across companies
    script = t"""
SELECT 
    part_id,
    quantity
FROM item_part
WHERE
        company_id  = system.pa_current_company()
    AND item_id     = {item_id};"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchall()


def get_item_dep(item_id: int) -> int | None:
    "Return department id for item"
    # actually we don't need to filter company_id as item_id is unique across companies
    script = t"""
SELECT 
    department_id
FROM item
WHERE 
        company_id  = system.pa_current_company()
    AND item_id     = {item_id};"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return next(cur, (None,))[0] 


def get_item_desc(item_id: int) -> str:
    "Return description of item item"
    # actually we don't need to filter company_id as item_id is unique across companies
    script = t"""
SELECT 
    description 
FROM item 
WHERE 
        company_id  = system.pa_current_company()
    AND item_id     = {item_id};"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return next(cur, ("",))[0]


def get_item_stock_level(event_id: int, item_id: int) -> int:
    "Return item stock level for given event of type 'A'"
    # actually we don't need to filter company_id as event_id and item_id are unique across companies
    script = t"""
SELECT 
    available 
FROM vw_item_availability 
WHERE
        company_id  = system.pa_current_company()
    AND event_id    = {event_id} 
    AND item_id     = {item_id};"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return next(cur, (0,))[0]  # if no row returned available is considered 0
    

def kit_availability(event_id: int) -> list[tuple]:
    # actually we don't need to filter company_id as event_id is unique across companies
    script = t"""
SELECT 
    item_id,
    item_description,
    available
FROM vw_item_availability
WHERE
        company_id  = system.pa_current_company()
    AND item_type   = 'K' 
    AND event_id    = {event_id};"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchall()


def menu_availability(event_id: int) -> list[tuple]:
    script = t"""
SELECT 
    item_id,
    available
FROM vw_item_availability
WHERE
        company_id  = system.pa_current_company()
    AND item_type   = 'M' 
    AND event_id    = {event_id};"""
    # Unified context managers ensuring proper evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchall()


def item_export(ids: list[int]) -> tuple[list[tuple], ...]:
    """The given items for the export, by department and sorting: items, variants, kit parts,
    menu parts, price lists of the company and prices (item_id, price_list_id, price)"""
    script_item = t"""
SELECT
    i.item_id,
    i.item_type,
    i.description,
    i.customer_description,
    d.description,
    i.sorting,
    i.pos_row,
    i.pos_column,
    i.normal_background_color,
    i.normal_text_color,
    i.has_variants,
    i.has_inventory_control,
    i.has_delivered_control,
    i.is_kit_part,
    i.is_menu_part,
    i.is_salable,
    i.is_web_available,
    i.web_sorting,
    i.is_obsolete
FROM item i
JOIN department d ON d.department_id = i.department_id
WHERE i.item_id = ANY({ids}::bigint[])
ORDER BY d.sorting, d.description, i.sorting, i.description;"""
    script_variant = t"""
SELECT
    i.description,
    v.variant_description,
    v.sorting,
    v.price_delta
FROM item_variant v
JOIN item i ON i.item_id = v.item_id
WHERE v.item_id = ANY({ids}::bigint[])
ORDER BY i.description, v.sorting, v.variant_description;"""
    script_part = t"""
SELECT
    k.item_type,
    i.description,
    p.description,
    k.quantity
FROM item_part k
JOIN item i ON i.item_id = k.item_id
JOIN item p ON p.item_id = k.part_id
WHERE k.item_id = ANY({ids}::bigint[])
ORDER BY i.description, p.description;"""
    script_price_list = t"""
SELECT
    price_list_id,
    description
FROM price_list
WHERE company_id = system.pa_current_company()
ORDER BY description;"""
    script_price = t"""
SELECT
    item_id,
    price_list_id,
    price
FROM price_list_item
WHERE item_id = ANY({ids}::bigint[]);"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        result = []
        for script in (script_item, script_variant, script_part, script_price_list, script_price):
            cur.execute(script)
            result.append(cur.fetchall())
        return tuple(result)
