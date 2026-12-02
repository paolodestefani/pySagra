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

"""Database - Settings database management

This module provides classes and functions for databse settings management

"""

# standard library
import logging

# application modules
from App import session
from App.Database.Utility import Record


# logger
logger = logging.getLogger(__name__)


class Settings(Record):
    "A Record (dict) subclass for load/seve settings from database"

    def __init__(self) -> None:
        super().__init__('company.settings', ('company_id',))
        self['company_id'] = session['current_company']
        self.reload()

    def reload(self) -> None:
        self.select_record()

    def save(self) -> None:
        self.update_record()
        self.commit()

