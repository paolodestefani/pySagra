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


-- system.settings parameters list
SELECT
pa_setting_set('app_name', '{pyAppName}'),
pa_setting_set('app_description', '{pyAppDescription}'),
pa_setting_set('app_system_user', 'system'),
pa_setting_set('password_expire_days', '180'),
pa_setting_set('strong_password_required', 'false');

-- create default profiles
INSERT INTO profile (profile_code, description, is_system_object) 
VALUES
('default', 'Default profile', true),
('full', 'Full privileges profile', true);

-- system.profile_actions
INSERT INTO profile_action (profile_code, action_code, read, write, execute) 
VALUES
-- full profile
('full', 'sys_change_company', false, false, true),
('full', 'sys_change_password', false, false, true),
('full', 'sys_preferences', false, false, true),
('full', 'sys_quit', false, false, true),
('full', 'sys_company', true, true, true),
('full', 'sys_connection', true, true, true),
('full', 'sys_connection_history', true, true, true),
('full', 'sys_user', true, true, true),
('full', 'sys_profile', true, true, true),
('full', 'sys_menu', true, true, true),
('full', 'sys_toolbar', true, true, true),
('full', 'sys_report', true, true, true),
('full', 'sys_scripting', true, true, true),
('full', 'sys_customization', false, false, true),
('full', 'edit_new', false, false, true),
('full', 'edit_save', false, false, true),
('full', 'edit_delete', false, false, true),
('full', 'edit_reload', false, false, true),
('full', 'edit_first', false, false, true),
('full', 'edit_previous', false, false, true),
('full', 'edit_counter', false, false, true),
('full', 'edit_next', false, false, true),
('full', 'edit_last', false, false, true),
('full', 'edit_filter', false, false, true),
('full', 'edit_change_view', false, false, true),
('full', 'edit_print', false, false, true),
('full', 'edit_export', false, false, true),
('full', 'help_index', false, false, true),
('full', 'help_faq', false, false, true),
('full', 'about_program', false, false, true),
('full', 'about_qt', false, false, true),
('full', 'about_system_info', false, false, true),
-- default profile
('default', 'sys_change_company', false, false, true),
('default', 'sys_change_password', false, false, true),
('default', 'sys_preferences', false, false, true),
('default', 'sys_quit', false, false, true),
('default', 'edit_new', false, false, true),
('default', 'edit_save', false, false, true),
('default', 'edit_delete', false, false, true),
('default', 'edit_reload', false, false, true),
('default', 'edit_first', false, false, true),
('default', 'edit_previous', false, false, true),
('default', 'edit_counter', false, false, true),
('default', 'edit_next', false, false, true),
('default', 'edit_last', false, false, true),
('default', 'edit_filter', false, false, true),
('default', 'edit_change_view', false, false, true),
('default', 'edit_print', false, false, true),
('default', 'edit_export', false, false, true),
('default', 'help_index', false, false, true),
('default', 'help_faq', false, false, true),
('default', 'about_program', false, false, true),
('default', 'about_qt', false, false, true),
('default', 'about_system_info', false, false, true);

-- MENU
INSERT INTO menu_toolbar (type, code, description, is_system_object) 
VALUES
-- EN menu
('M', 'm_full_en', 'Full menu', true),
('M', 'm_default_en', 'Default menu', true),
-- IT menu
('M', 'm_full_it', 'Menu completo', true),
('M', 'm_default_it', 'Menu predefinito', true),
-- TH menu
('M', 'm_full_th', 'เมนูเต็ม', true),
('M', 'm_default_th', 'เมนูเริ่มต้น', true);

-- MENU ITEMS
INSERT INTO menu_toolbar_item (parent, child, description, sorting, node_type, action_code) 
VALUES
-- full system menu
('m_full_en', 'fs', 'System', 1, 'M', Null),
('m_full_en', 'ae', 'Edit', 15, 'M', Null),
('m_full_en', 'fh', 'Help', 99, 'M', Null),

('m_full_it', 'fs', 'Sistema', 1, 'M', Null),
('m_full_it', 'ae', 'Modifica', 15, 'M', Null),
('m_full_it', 'fh', 'Aiuto', 99, 'M', Null),

('m_full_th', 'fs', 'ระบบ', 1, 'M', Null),
('m_full_th', 'ae', 'แก้ไข', 15, 'M', Null),
('m_full_th', 'fh', 'ช่วยเหลือ', 99, 'M', Null),

('fs', 'fscc', Null, 1, 'A', 'sys_change_company'),
('fs', 'fss1', Null, 2, 'S', Null),
('fs', 'fscp', Null, 3, 'A', 'sys_change_password'),
('fs', 'fss2', Null, 4, 'S', Null),
('fs', 'fspr', Null, 5, 'A', 'sys_preferences'),
('fs', 'fss3', Null, 6, 'S', Null),
('fs', 'fscn', Null, 9, 'A', 'sys_connection'),
('fs', 'fscnh', Null, 10, 'A', 'sys_connection_history'),
('fs', 'fss5', Null, 11, 'S', Null),
('fs', 'fsmc', Null, 12, 'A', 'sys_company'),
('fs', 'fsmp', Null, 13, 'A', 'sys_profile'),
('fs', 'fsmu', Null, 14, 'A', 'sys_user'),
('fs', 'fss6', Null, 16, 'S', Null),
('fs', 'fsmtm', Null, 18, 'A', 'sys_menu'),
('fs', 'fsmtt', Null, 19, 'A', 'sys_toolbar'),
('fs', 'fsmts', Null, 20, 'A', 'sys_shortcut'),
('fs', 'fss7', Null, 21, 'S', Null),
('fs', 'fsrp', Null, 22, 'A', 'sys_report'),
('fs', 'fssc', Null, 23, 'A', 'sys_scripting'),
('fs', 'fscu', Null, 25, 'A', 'sys_customization'),
('fs', 'fss8', Null, 26, 'S', Null),
('fs', 'fsq', Null, 27, 'A', 'sys_quit'),
-- menu edit for all
('ae', 'aenw', Null, 1, 'A', 'edit_new'),
('ae', 'aesa', Null, 2, 'A', 'edit_save'),
('ae', 'aede', Null, 3, 'A', 'edit_delete'),
('ae', 'aerl', Null, 4, 'A', 'edit_reload'),
('ae', 'aes1', Null, 5, 'S', Null),
('ae', 'aefr', Null, 6, 'A', 'edit_first'),
('ae', 'aepr', Null, 7, 'A', 'edit_previous'),
('ae', 'aene', Null, 8, 'A', 'edit_next'),
('ae', 'aela', Null, 9, 'A', 'edit_last'),
('ae', 'aes2', Null, 10, 'S', Null),
('ae', 'aefl', Null, 11, 'A', 'edit_filter'),
('ae', 'aecv', Null, 12, 'A', 'edit_change_view'),
('ae', 'aes3', Null, 13, 'S', Null),
('ae', 'aept', Null, 14, 'A', 'edit_print'),
('ae', 'aeex', Null, 15, 'A', 'edit_export'),
-- full help menu
('fh', 'fhi', Null, 1, 'A', 'help_index'),
('fh', 'fhf', Null, 2, 'A', 'help_faq'),
('fh', 'fhs1', Null, 3, 'S', Null),
('fh', 'fhs', Null, 4, 'A', 'about_system_info'),
('fh', 'fhs2', Null, 5, 'S', Null),
('fh', 'fha', Null, 6, 'A', 'about_program'),
('fh', 'fhqt', Null, 7, 'A', 'about_qt'),
-- menu default
('m_default_en', 'ds', 'System', 1, 'M', Null),
('m_default_en', 'ae', 'Edit', 15, 'M', Null),
('m_default_en', 'dh', 'Help', 99, 'M', Null),

('m_default_it', 'ds', 'Sistema', 1, 'M', Null),
('m_default_it', 'ae', 'Modifica', 15, 'M', Null),
('m_default_it', 'dh', 'Aiuto', 99, 'M', Null),

('m_default_th', 'ds', 'ระบบ', 1, 'M', Null),
('m_default_th', 'ae', 'แก้ไข', 15, 'M', Null),
('m_default_th', 'dh', 'ช่วยเหลือ', 99, 'M', Null),

('ds', 'dscc', Null, 1, 'A', 'sys_change_company'),
('ds', 'dss1', Null, 2, 'S', Null),
('ds', 'dscp', Null, 3, 'A', 'sys_change_password'),
('ds', 'dss2', Null, 4, 'S', Null),
('ds', 'dspr', Null, 5, 'A', 'sys_preferences'),
('ds', 'dss3', Null, 6, 'S', Null),
('ds', 'dsq', Null, 7, 'A', 'sys_quit'),
('dh', 'dhi', Null, 1, 'A', 'help_index'),
('dh', 'dhf', Null, 2, 'A', 'help_faq'),
('dh', 'dhs1', Null, 3, 'S', Null),
('dh', 'dhs', Null, 4, 'A', 'about_system_info'),
('dh', 'dhs2', Null, 5, 'S', Null),
('dh', 'dha', Null, 6, 'A', 'about_program'),
('dh', 'dhqt', Null, 7, 'A', 'about_qt');

-- TOOLBAR
INSERT INTO menu_toolbar (type, code, description, is_system_object) 
VALUES
-- EN
('T', 't_full_en', 'Full', True),
('T', 't_default_en', 'Default', True),
-- IT
('T', 't_full_it', 'Completa', True),
('T', 't_default_it', 'Predefinita', True),
-- TH
('T', 't_full_th', 'เต็ม', True),
('T', 't_default_th', 'เริ่มต้น', True);

-- TOOLBAR ITEMS
INSERT INTO menu_toolbar_item (parent, child, description, sorting, node_type, action_code) 
VALUES
-- full toolbars
('t_full_en', 'tae', 'Edit', 2, 'T', Null),
('t_full_en', 'tfqa', 'Quick access', 4, 'T', Null),

('t_full_it', 'tae', 'Modifica', 2, 'T', Null),
('t_full_it', 'tfqa', 'Accesso rapido', 4, 'T', Null),

('t_full_th', 'tae', 'แก้ไข', 2, 'T', Null),
('t_full_th', 'tfqa', 'เข้าถึงด่วน', 4, 'T', Null),

('tae', 'taene', Null, 1, 'A', 'edit_new'),
('tae', 'taesa', Null, 2, 'A', 'edit_save'),
('tae', 'taede', Null, 3, 'A', 'edit_delete'),
('tae', 'taerl', Null, 4, 'A', 'edit_reload'),
('tae', 'taes1', Null, 5, 'S', Null),
('tae', 'taefr', Null, 6, 'A', 'edit_first'),
('tae', 'taepr', Null, 7, 'A', 'edit_previous'),
('tae', 'taect', Null, 8, 'W', 'edit_counter'),
('tae', 'taenx', Null, 9, 'A', 'edit_next'),
('tae', 'taels', Null, 10, 'A', 'edit_last'),
('tae', 'taes2', Null, 11, 'S', Null),
('tae', 'taefl', Null, 12, 'A', 'edit_filter'),
('tae', 'taecv', Null, 13, 'A', 'edit_change_view'),
('tae', 'taes3', Null, 14, 'S', Null),
('tae', 'taept', Null, 15, 'A', 'edit_print'),
('tae', 'taeex', Null, 16, 'A', 'edit_export'),

-- default toolbars
('t_default_en', 'tae', 'Edit', 2, 'T', Null),
('t_default_en', 'tdqa', 'Quick access', 4, 'T', Null),
('t_default_it', 'tae', 'Modifica', 2, 'T', Null),
('t_default_it', 'tdqa', 'Accesso rapido', 4, 'T', Null),

('t_default_th', 'tae', 'แก้ไข', 2, 'T', Null),
('t_default_th', 'tdqa', 'เข้าถึงด่วน', 4, 'T', Null);


-- DEFAULT USERS
-- app users
INSERT INTO app_user (user_code, description, user_password, is_admin, is_system_object, can_edit_views, can_edit_sortfilters, can_edit_reports, l10n, icon_theme) 
VALUES 
('system', '{pyAppName} system administrator', system.crypt('system', system.gen_salt('bf')), True, True, True, True, True, 'en_US', 'oxygen'),
('sistema', 'Amministratore del sistema {pyAppName}', system.crypt('sistema', system.gen_salt('bf')), True, True, True, True, True, 'it_IT', 'flatwoken'),
('user', 'Default user', system.crypt('user', system.gen_salt('bf')), False, False, False, False, False, 'en_US', 'oxygen'),
('utente', 'Utente predefinito', system.crypt('utente', system.gen_salt('bf')), False, False, False, False, False, 'it_IT', 'flatwoken'),
('pySagraWeb', '{pyAppName} web system user', system.crypt('pySagraWeb', system.gen_salt('bf')), False, True, False, False, False, 'en_US', Null);

