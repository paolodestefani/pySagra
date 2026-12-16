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

"""Database - Users management

This module provides classes and functions for users management

"""

# standard library
import logging

# application modules
from App.Database.Exceptions import PyAppDBError
from App.Database.Exceptions import db_exception_context
from App.Database.Connect import appconn


# logger
logger = logging.getLogger(__name__)


def change_password(user: str, new_password: str) -> None:
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(t'SELECT system.pa_password_change({user}, {new_password});')


def encrypt_password(password: str) -> str:
    script = t"SELECT system.crypt({password}, system.gen_salt('bf'));"
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        result = next(cur, None)
        if result:
            return result[0]
        raise PyAppDBError("00000", "Password encryption failed")


def force_password_change(user: str) -> None:
    "The user must change the password at the next login"
    script = t"""
UPDATE system.app_user
SET new_password_required = true
WHERE user_code = {user};"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)


def user_company_export(codes: list[str]) -> list[tuple]:
    "The companies of the given users for the export: user, company, profile, menu and toolbar"
    script = t"""
SELECT
    uc.app_user_code,
    c.description,
    uc.profile_code,
    uc.menu_code,
    uc.toolbar_code
FROM system.app_user_company uc
JOIN system.company c ON c.company_id = uc.company_id
WHERE uc.app_user_code = ANY({codes}::text[])
ORDER BY uc.app_user_code, c.description;"""
    # Unified context managers in the recommended evaluation order
    with db_exception_context(logger), appconn.transaction(), appconn.cursor() as cur:
        cur.execute(script)
        return cur.fetchall()
