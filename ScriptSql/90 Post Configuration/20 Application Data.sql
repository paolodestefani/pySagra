--
-- **************************
-- ** APPLICATION DATABASE **
-- **************************
--

-- Paolo De Stefani 01.2025

-- This script MUST be executed by postgres user or a postgres like user
-- Connected to a database ("postgres" database is OK)

---------------------------------
-- APPLICATION DB ARCHITECTURE --
---------------------------------

-- * one database {pyAppPgDataBase}
-- * one role that own the database {pyAppPgOwnerRole} without login privilege
-- * one login role {pyAppPgLoginRole} that inherit {pyAppPgOwnerRole} privileges

-- Every database has 4 schemas:
-- * system     for system objects
-- * common     for common objects that are shared with all companies
-- * company    for objects associated with a company
-- * temp       for temporary tables

-- This set of variables will be be resolved before executing the scripts:
-- {pyAppPgOwnerRole}           = PostgresSQL Role that own all db objects without login privilege
-- {pyAppPgDataBase}            = Postgres database name
-- {pyAppPgLoginRole}           = PostgresSQL Role used for standard login users
-- {pyAppPgLoginPassword}       = Password for pyAppPgLoginRole
-- {pyAppName}                  = Python application name
-- {pyAppDescription}           = Python application description
-- {pyAppVersionMajor}          = Application version major number
-- {pyAppVersionMinor}          = Application version minor number
-- {pyAppVersionPatch}          = Application version patch number
-- {pyAppVersionTag}            = Application version tag
-- {pyAppVersionDescription}    = Application version description
-- {pyAppPgDataBaseTS}          = Database table space (MUST be created before script execution)
-- {pyAppPgTablesTS}            = Tables table space (MUST be created before script execution)
-- {pyAppPgIndexesTS}           = Indexes table space (MUST be created before script execution)


---------------------------
-- SYSTEM SCHEMA OBJECTS --
---------------------------

SET search_path = system;


-- APPLICATION PROFILE ACTIONS

INSERT INTO profile_action (profile_code, action_code, read, write, execute) 
VALUES
-- full
('full', 'app_file_cash_desk', true, true, true),
('full', 'app_file_escpos_printer', true, true, true),
('full', 'app_file_department', true, true, true),
('full', 'app_file_order_print_settings', true, true, true),
('full', 'app_file_seat_map', true, true, true),
('full', 'app_file_item', true, true, true),
('full', 'app_file_price_list', true, true, true),
('full', 'app_file_event', true, true, true),
('full', 'app_file_update_wo_server', true, true, true),
('full', 'app_file_order', true, true, true),
('full', 'app_file_order_number', true, true, true),
('full', 'app_file_settings', true, true, true),
('full', 'app_activity_order_entry', true, true, true),
('full', 'app_activity_inventory', true, true, true),
('full', 'app_activity_order_progress', true, true, true),
('full', 'app_activity_ordered_delivered', true, true, true),
('full', 'app_activity_sales_summary', true, true, true),
('full', 'app_statistics_analysis', true, true, true),
('full', 'app_statistics_print', true, true, true),
('full', 'app_statistics_export', true, true, true),
('full', 'app_tools_event_based', true, true, true),
('full', 'app_tools_delete', true, true, true),
('full', 'app_tools_copy', true, true, true),
-- default
('default', 'app_file_cash_desk', true, false, false),
('default', 'app_file_escpos_printer', true, false, false),
('default', 'app_file_department', true, false, false),
('default', 'app_file_order_print_settings', true, false, false),
('default', 'app_file_seat_map', true, false, false),
('default', 'app_file_item', true, false, false),
('default', 'app_file_price_list', true, false, false),
('default', 'app_file_event', true, false, false),
('default', 'app_file_update_wo_server', false, false, true),
('default', 'app_file_order', false, false, true),
('default', 'app_file_order_number', true, false, false),
('default', 'app_file_settings', true, false, false),
('default', 'app_activity_order_entry', false, false, true),
('default', 'app_activity_inventory', false, false, true),
('default', 'app_activity_order_progress', false, false, true),
('default', 'app_activity_ordered_delivered', false, false, true),
('default', 'app_activity_sales_summary', false, false, true),
('default', 'app_statistics_analysis', true, false, false),
('default', 'app_statistics_print', false, false, true),
('default', 'app_statistics_export', false, false, true),
('default', 'app_tools_event_based', false, false, true),
('default', 'app_tools_delete', false, false, true),
('default', 'app_tools_copy', false, false, true);


-- APPLICATION MENU

-- FULL MENU
INSERT INTO menu_toolbar_item (parent, child, description, sorting, node_type, action_code) 
VALUES
('m_full_en', 'ffi', 'File', 10, 'M', Null), -- System is 1, Edit is 15, Help is 99
('m_full_en', 'fac', 'Activity', 20, 'M', Null),
('m_full_en', 'fst', 'Statistics', 30, 'M', Null),
('m_full_en', 'ftl', 'Tools', 40, 'M', Null),

('m_full_it', 'ffi', 'Archivi', 10, 'M', Null), -- System is 1, Edit is 15, Help is 99
('m_full_it', 'fac', 'Attività', 20, 'M', Null),
('m_full_it', 'fst', 'Statistiche', 30, 'M', Null),
('m_full_it', 'ftl', 'Strumenti', 40, 'M', Null),

('m_full_th', 'ffi', 'ข้อมูลหลัก', 10, 'M', Null), -- System is 1, Edit is 15, Help is 99
('m_full_th', 'fac', 'กิจกรรม', 20, 'M', Null),
('m_full_th', 'fst', 'สถิติ', 30, 'M', Null),
('m_full_th', 'ftl', 'เครื่องมือ', 40, 'M', Null),

-- file menu
('ffi', 'fficdk', Null, 1, 'A', 'app_file_cash_desk'),
('ffi', 'ffiesp', Null, 2, 'A', 'app_file_escpos_printer'),
('ffi', 'ffidep', Null, 3, 'A', 'app_file_department'),
('ffi', 'ffiprn', Null, 4, 'A', 'app_file_order_print_settings'),
('ffi', 'ffisem', Null, 5, 'A', 'app_file_seat_map'),
('ffi', 'ffiite', Null, 6, 'A', 'app_file_item'),
('ffi', 'ffiprl', Null, 7, 'A', 'app_file_price_list'),
('ffi', 'ffieve', Null, 8, 'A', 'app_file_event'),
('ffi', 'ffiuwo', Null, 9, 'A', 'app_file_update_wo_server'),
('ffi', 'ffisp1', Null, 10, 'S', Null),
('ffi', 'ffiord', Null, 11, 'A', 'app_file_order'),
('ffi', 'ffionm', Null, 12, 'A', 'app_file_order_number'),
('ffi', 'ffisp2', Null, 13, 'S', Null),
('ffi', 'ffiset', Null, 14, 'A', 'app_file_settings'),
-- activities menu
('fac', 'facord', Null, 1, 'A', 'app_activity_order_entry'),
('fac', 'facsp1', Null, 2, 'S', Null),
('fac', 'facsti', Null, 3, 'A', 'app_activity_inventory'),
('fac', 'faccun', Null, 4, 'A', 'app_activity_ordered_delivered'),
('fac', 'facopr', Null, 5, 'A', 'app_activity_order_progress'),
('fac', 'facsp2', Null, 6, 'S', Null),
('fac', 'facins', Null, 7, 'A', 'app_activity_sales_summary'),
-- statistics menu
('fst', 'fstana', Null, 1, 'A', 'app_statistics_analysis'),
('fst', 'fstpnt', Null, 2, 'A', 'app_statistics_print'),
('fst', 'fstsp1', Null, 3, 'S', Null),
('fst', 'fstexp', Null, 4, 'A', 'app_statistics_export'),
-- tools menu
('ftl', 'ftlebt', Null, 1, 'A', 'app_tools_event_based'),
('ftl', 'ftldel', Null, 2, 'A', 'app_tools_delete'),
('ftl', 'ftlcpy', Null, 3, 'A', 'app_tools_copy'),

-- DEFAULT MENU
('m_default_en', 'dfi', 'File', 10, 'M', Null), -- System is 1, Edit is 15, Help is 99
('m_default_en', 'dac', 'Activity', 20, 'M', Null),
('m_default_en', 'dst', 'Statistics', 30, 'M', Null),
('m_default_en', 'dtl', 'Tools', 40, 'M', Null),

('m_default_it', 'dfi', 'Archivi', 10, 'M', Null), -- System is 1, Edit is 15, Help is 99
('m_default_it', 'dac', 'Attività', 20, 'M', Null),
('m_default_it', 'dst', 'Statistiche', 30, 'M', Null),
('m_default_it', 'dtl', 'Strumenti', 40, 'M', Null),

('m_default_th', 'dfi', 'ข้อมูลหลัก', 10, 'M', Null), -- System is 1, Edit is 15, Help is 99
('m_default_th', 'dac', 'กิจกรรม', 20, 'M', Null),
('m_default_th', 'dst', 'สถิติ', 30, 'M', Null),
('m_default_th', 'dtl', 'เครื่องมือ', 40, 'M', Null),

-- file menu
('dfi', 'dficdk', Null, 1, 'A', 'app_file_cash_desk'),
('dfi', 'dfiesp', Null, 1, 'A', 'app_file_escpos_printer'),
('dfi', 'dfidep', Null, 2, 'A', 'app_file_department'),
('dfi', 'dfiprn', Null, 3, 'A', 'app_file_order_print_settings'),
('dfi', 'dfisem', Null, 4, 'A', 'app_file_seat_map'),
('dfi', 'dfiite', Null, 5, 'A', 'app_file_item'),
('dfi', 'dfiprl', Null, 6, 'A', 'app_file_price_list'),
('dfi', 'dfieve', Null, 7, 'A', 'app_file_event'),
('dfi', 'dfiuwo', Null, 8, 'A', 'app_file_update_wo_server'),
('dfi', 'dfisp1', Null, 9, 'S', Null),
('dfi', 'dfiord', Null, 10, 'A', 'app_file_order'),
('dfi', 'dfionm', Null, 11, 'A', 'app_file_order_number'),
('dfi', 'dfisp2', Null, 12, 'S', Null),
('dfi', 'dfiset', Null, 13, 'A', 'app_file_settings'),
-- activities menu
('dac', 'dacord', Null, 1, 'A', 'app_activity_order_entry'),
('dac', 'dacsp1', Null, 2, 'S', Null),
('dac', 'dacsti', Null, 3, 'A', 'app_activity_inventory'),
('dac', 'daccsa', Null, 4, 'A', 'app_activity_ordered_delivered'),
('dac', 'dacopr', Null, 5, 'A', 'app_activity_order_progress'),
('dac', 'dacsp2', Null, 6, 'S', Null),
('dac', 'dacins', Null, 7, 'A', 'app_activity_sales_summary'),
-- statistics menu
('dst', 'dstana', Null, 1, 'A', 'app_statistics_analysis'),
('dst', 'dstpnt', Null, 2, 'A', 'app_statistics_print'),
('dst', 'dstsp1', Null, 3, 'S', Null),
('dst', 'dstexp', Null, 4, 'A', 'app_statistics_export'),
-- utilities menu
('dtl', 'dtlebt', Null, 1, 'A', 'app_tools_event_based'),
('dtl', 'dtldel', Null, 2, 'A', 'app_tools_delete'),
('dtl', 'dtlcpy', Null, 3, 'A', 'app_tools_copy');

-- TOOLBAR ITEMS
INSERT INTO menu_toolbar_item (parent, child, description, sorting, node_type, action_code) 
VALUES
-- full toolbars
('tfqa', 'tfqaord', Null, 1, 'A', 'app_activity_order_entry'),
-- default toolbars
('tdqa', 'tdqaord', Null, 1, 'A', 'app_activity_order_entry');
