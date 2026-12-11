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

"""Database - Utilities

This module provides a set of utility functions to interact with the archive
database

"""

# standard library
import logging

# application modules
from App.Database.Exceptions import db_exception_context
from App.Database.Connect import appconn


# logger
logger = logging.getLogger(__name__)


def delete_event_order(event_id: int) -> None:
    "Delete all orders of the given event"
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(t'SELECT delete_event_order({event_id});')


def inventory_rebuild(event_id: int) -> None:
    "Inventory rebuild for the given event"
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(t'SELECT inventory_rebuild({event_id});')

    
def ordered_delivered_rebuild(event_id: int) -> None:
    "Ordered delivered rebuild for the given event"
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(t'SELECT ordered_delivered_rebuild({event_id});')


def numbering_rebuild(event_id: int) -> None:
    "Numbering rebuild for the given event"
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(t'SELECT numbering_rebuild({event_id});')


def set_order_as_processed(event_id: int) -> None:
    "Set all unprocessed orders as processed ad order date"
    # order headers are updated by the trigger
    # no need to filter by company id as event_id is unique per company
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(t'SELECT set_order_as_processed({event_id});')
 
 
# delete functions, used to delete data from the current company
    
def delete_all_orders() -> None:
    "Delete ALL orders for current company, update identity sequences"
    script1 = """
DELETE FROM order_header
WHERE company_id = system.pa_current_company();
"""
    script2 = """
DELETE FROM numbering
WHERE company_id = system.pa_current_company();
"""
    script3 = """
SELECT setval(
    pg_get_serial_sequence('order_header', 'order_header_id'),
    COALESCE((SELECT max(order_header_id) FROM order_header), 1),
    (SELECT max(order_header_id) IS NOT NULL FROM order_header)
);"""
    script4 = """
SELECT setval(
    pg_get_serial_sequence('order_header_department', 'order_header_department_id'),
    COALESCE((SELECT max(order_header_department_id) FROM order_header_department), 1),
    (SELECT max(order_header_department_id) IS NOT NULL FROM order_header_department)
);"""
    script5 = """
SELECT setval(
    pg_get_serial_sequence('order_line', 'order_line_id'),
    COALESCE((SELECT max(order_line_id) FROM order_line), 1),
    (SELECT max(order_line_id) IS NOT NULL FROM order_line)
);"""
    script6 = """
SELECT setval(
    pg_get_serial_sequence('order_line_department', 'order_line_department_id'),
    COALESCE((SELECT max(order_line_department_id) FROM order_line_department), 1),
    (SELECT max(order_line_department_id) IS NOT NULL FROM order_line_department)
);"""
    # linked tables (oreder_header_department, order_detail, etc.
    # are automatically deleted from db cascade constraints
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        for statement in (script1, script2, script3, script4, script5, script6):
            cur.execute(statement)

    
def delete_all_inventory() -> None:
    "Delete ALL stock inventory records for current company"
    script = """
DELETE FROM inventory
WHERE company_id = system.pa_current_company();"""
    # linked table web_order_detail is automatically deleted from db cascade constraints
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)

    
def delete_all_events() -> None:
    "Delete ALL events for current company"
    script = """
DELETE FROM event
WHERE company_id = system.pa_current_company();"""
    # linked tables (all about orders) are automatically deleted from db cascade constraints
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)

    
def delete_all_price_lists() -> None:
    "Delete ALL price lists for current company"
    script = """
DELETE FROM price_list
WHERE company_id = system.pa_current_company();"""
    # linked table (price_list_detail) is automatically deleted from db cascade constraints
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
 
    
def delete_all_items() -> None:
    "Delete ALL items for current company"
    script = """
DELETE FROM item
WHERE company_id = system.pa_current_company();"""
    # linked table (item_part, item_variant) are automatically deleted from db cascade constraints
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)

    
def delete_all_departments() -> None:
    "Delete ALL departments for current company"
    script = """
DELETE FROM department
WHERE company_id = system.pa_current_company();"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)

    
def delete_all_tables() -> None:
    "Delete ALL tables for current company"
    script = """
DELETE FROM seat_map
WHERE company_id = system.pa_current_company();"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)

    
def delete_all_cash_desks() -> None:
    "Delete ALL cash desks for current company"
    script = """
DELETE FROM cash_desk
WHERE company_id = system.pa_current_company();"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)


# copy functions, used to copy data from another company to the current one
    
def copy_cash_desk(from_company_id: int) -> None:
    "Copy ALL the cash desks from another company to current company"
    script = t"""
INSERT INTO cash_desk (
    company_id,
    hostname,
    cash_desk_description,
    note)
SELECT
    system.pa_current_company(),
    hostname,
    cash_desk_description,
    note
FROM cash_desk
WHERE company_id = {from_company_id};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)


def copy_table(from_company_id: int) -> None:
    "Copy ALL the tables from another company to current company"
    script = t"""
INSERT INTO seat_map (
    company_id,
    table_code,
    pos_row,
    pos_column,
    text_color,
    background_color,
    is_obsolete)
SELECT
    system.pa_current_company(),
    table_code,
    pos_row,
    pos_column,
    text_color,
    background_color,
    is_obsolete
FROM seat_map
WHERE company_id = {from_company_id};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)


def copy_department(from_company_id: int) -> None:
    "Copy ALL the departments from another company to current company"
    script = t"""
INSERT INTO department (
    company_id,
    description,
    sorting,
    is_obsolete,
    is_menu_container,
    is_for_takeaway)
SELECT
    system.pa_current_company(),
    description,
    sorting,
    is_obsolete,
    is_menu_container,
    is_for_takeaway
FROM department
WHERE company_id = {from_company_id};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)

    
def copy_item(from_company_id: int) -> None:
    "Copy all items with their variants and parts from selected company to current company, departments must be copied first"
    script = t"""
INSERT INTO item (
	item_type,
	description,
	customer_description,
	department_id,
	sorting,
	pos_row,
	pos_column,
	normal_background_color,
	normal_text_color,
	has_variants,
	has_inventory_control,
	has_delivered_control,
	is_kit_part,
	is_menu_part,
	is_salable,
	is_web_available,
	web_sorting,
	is_obsolete
)
SELECT
	i.item_type,
	i.description,
	i.customer_description,
	d.department_id,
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
-- the new department is the one with the same description in the current company
JOIN department s ON s.department_id = i.department_id
JOIN department d ON d.description = s.description
    AND d.company_id = system.pa_current_company()
WHERE i.company_id = {from_company_id};
"""
    script_variant = t"""
INSERT INTO item_variant (
    company_id,
    item_id,
    variant_description,
    sorting,
    price_delta)
SELECT
    system.pa_current_company(),
    di.item_id,
    v.variant_description,
    v.sorting,
    v.price_delta
FROM item_variant v
-- the new item is the one with the same description in the current company
JOIN item si ON si.item_id = v.item_id
JOIN item di ON di.description = si.description
    AND di.company_id = system.pa_current_company()
WHERE v.company_id = {from_company_id};"""
    script_part = t"""
INSERT INTO item_part (
    company_id,
    item_type,
    item_id,
    part_id,
    quantity)
SELECT
    system.pa_current_company(),
    k.item_type,
    di.item_id,
    dp.item_id,
    k.quantity
FROM item_part k
-- the new kit or menu and its new part are the ones with the same description in the current company
JOIN item si ON si.item_id = k.item_id
JOIN item di ON di.description = si.description
    AND di.company_id = system.pa_current_company()
JOIN item sp ON sp.item_id = k.part_id
JOIN item dp ON dp.description = sp.description
    AND dp.company_id = system.pa_current_company()
WHERE k.company_id = {from_company_id};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        cur.execute(script_variant)
        cur.execute(script_part)
        

def copy_price_list(from_company_id: int) -> None:
    "Copy all price lists with their prices from selected company to current company, items must be copied first"
    script_price_list = t"""
INSERT INTO price_list (
    company_id,
    description)
SELECT
    system.pa_current_company(),
    description
FROM price_list
WHERE company_id = {from_company_id};"""
    script_price = t"""
INSERT INTO price_list_item (
    company_id,
    price_list_id,
    item_id,
    price)
SELECT
    system.pa_current_company(),
    dl.price_list_id,
    di.item_id,
    p.price
FROM price_list_item p
-- the new price list and item are the ones with the same description in the current company
JOIN price_list sl ON sl.price_list_id = p.price_list_id
JOIN price_list dl ON dl.description = sl.description
    AND dl.company_id = system.pa_current_company()
JOIN item si ON si.item_id = p.item_id
JOIN item di ON di.description = si.description
    AND di.company_id = system.pa_current_company()
WHERE p.company_id = {from_company_id};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script_price_list)
        cur.execute(script_price)


def copy_settings(from_company_id: int) -> None:
    "Copy the settings of selected company over the ones of current company"
    script = t"""
UPDATE settings SET (
    normal_background_color, normal_text_color, dinner_start_time, order_number_based_on,
    menu_description_on_menu_items, order_entry_ui, warning_background_color, warning_text_color,
    warning_stock_level, critical_background_color, critical_text_color, critical_stock_level,
    disabled_background_color, disabled_text_color, default_delivery_type, default_payment_type,
    order_list_tab_position, order_list_rows, order_list_columns, order_list_spacing,
    order_list_font_family, order_list_font_size, max_covers, automatic_show_variants,
    always_show_stock_inventory, mandatory_table_number, mandatory_name_for_takeaway, use_table_list,
    table_list_rows, table_list_columns, table_list_spacing, table_list_font_family,
    table_list_font_size, check_inactivity, inactivity_time, print_customer_copy,
    print_department_copy, print_cover_copy, manage_order_progress, ordered_delivered_automatic_update,
    ordered_delivered_update_interval, inventory_warning_stock_level, inventory_critical_stock_level,
    quantity_decimal_places, price_decimal_places, amount_decimal_places, currency_symbol
) = (
SELECT
    normal_background_color, normal_text_color, dinner_start_time, order_number_based_on,
    menu_description_on_menu_items, order_entry_ui, warning_background_color, warning_text_color,
    warning_stock_level, critical_background_color, critical_text_color, critical_stock_level,
    disabled_background_color, disabled_text_color, default_delivery_type, default_payment_type,
    order_list_tab_position, order_list_rows, order_list_columns, order_list_spacing,
    order_list_font_family, order_list_font_size, max_covers, automatic_show_variants,
    always_show_stock_inventory, mandatory_table_number, mandatory_name_for_takeaway, use_table_list,
    table_list_rows, table_list_columns, table_list_spacing, table_list_font_family,
    table_list_font_size, check_inactivity, inactivity_time, print_customer_copy,
    print_department_copy, print_cover_copy, manage_order_progress, ordered_delivered_automatic_update,
    ordered_delivered_update_interval, inventory_warning_stock_level, inventory_critical_stock_level,
    quantity_decimal_places, price_decimal_places, amount_decimal_places, currency_symbol
FROM settings
WHERE company_id = {from_company_id})
WHERE company_id = system.pa_current_company();"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)


def copy_escpos_printer(from_company_id: int) -> None:
    "Copy ALL the ESC/POS printers from another company to current company"
    script = t"""
INSERT INTO escpos_printer (
    company_id,
    hostname,
    name,
    type,
    host,
    port,
    connection_timeout,
    id_vendor,
    id_product,
    usb_timeout,
    in_endpoint,
    out_endpoint,
    note)
SELECT
    system.pa_current_company(),
    hostname,
    name,
    type,
    host,
    port,
    connection_timeout,
    id_vendor,
    id_product,
    usb_timeout,
    in_endpoint,
    out_endpoint,
    note
FROM escpos_printer
WHERE company_id = {from_company_id};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)


def copy_print_settings(from_company_id: int) -> None:
    """Copy ALL the order print settings from another company to current company, departments and
    ESC/POS printers must be copied first; a setting whose printer is not in the current company
    stays without printer, as when the printer is deleted"""
    script = t"""
INSERT INTO order_print_settings (
    company_id,
    hostname,
    print_type,
    department_id,
    print_copy,
    print_method,
    number_of_copies,
    driver_report,
    driver_printer,
    escpos_report,
    escpos_printer)
SELECT
    system.pa_current_company(),
    o.hostname,
    o.print_type,
    dd.department_id,
    o.print_copy,
    o.print_method,
    o.number_of_copies,
    o.driver_report,
    o.driver_printer,
    o.escpos_report,
    dp.escpos_printer_id
FROM order_print_settings o
-- the new department is the one with the same description in the current company
LEFT JOIN department sd ON sd.department_id = o.department_id
LEFT JOIN department dd ON dd.description = sd.description
    AND dd.company_id = system.pa_current_company()
-- the new printer is the one of the same computer with the same name in the current company
LEFT JOIN escpos_printer sp ON sp.escpos_printer_id = o.escpos_printer
LEFT JOIN escpos_printer dp ON dp.hostname IS NOT DISTINCT FROM sp.hostname
    AND dp.name = sp.name
    AND dp.company_id = system.pa_current_company()
WHERE o.company_id = {from_company_id}
    -- the department copies of a department not in the current company are left out
    AND (o.department_id IS NULL OR dd.department_id IS NOT NULL);"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
