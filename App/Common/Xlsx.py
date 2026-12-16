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

"""Excel file export

This module writes the specific exports of the archives as xlsx files: one sheet for
each list of rows, with typed cells (numbers, dates and check boxes) so that the file
reads the same whatever the language of the program that opens it

"""

# standard library
import datetime
from enum import StrEnum
import os
from typing import Any, Iterable

# PySide6
from PySide6.QtCore import QDate
from PySide6.QtCore import QDateTime
from PySide6.QtCore import QSettings
from PySide6.QtCore import QTime
from PySide6.QtCore import QUrl
from PySide6.QtGui import QDesktopServices
from PySide6.QtWidgets import QFileDialog
from PySide6.QtWidgets import QMessageBox
from PySide6.QtWidgets import QWidget

# XlsxWriter
import xlsxwriter
from xlsxwriter.format import Format
from xlsxwriter.worksheet import Worksheet

# application modules
from App.Common.L10n import _tr
from App.Database.Settings import Settings


# column types
class ct(StrEnum):
    TEXT        = 'T'
    INT         = 'I'
    QUANTITY    = 'Q'   # decimals of the settings
    PRICE       = 'P'   # decimals of the settings
    AMOUNT      = 'A'   # decimals of the settings
    DATE        = 'D'
    TIME        = 'H'
    DATETIME    = 'S'
    BOOL        = 'B'   # check box
    COLOR       = 'C'   # '#RRGGBB' shown on its own color


# column widths in characters, the text ones follow their content
WIDTH: dict[str, int] = {ct.INT: 8, ct.QUANTITY: 10, ct.PRICE: 10, ct.AMOUNT: 12, ct.DATE: 11,
         ct.TIME: 8, ct.DATETIME: 17, ct.BOOL: 6, ct.COLOR: 10}
MAX_TEXT_WIDTH = 60


class XlsxFile:
    "An xlsx file with a sheet for each list of rows"

    def __init__(self, file_name: str) -> None:
        self.book = xlsxwriter.Workbook(file_name)
        setting = Settings()

        def decimals(places: int) -> str:
            return '#,##0' + ('.' + '0' * places if places > 0 else '')
        # the built-in date and time formats (14, 20, 22) are shown in the language of the reader
        self.formats: dict[ct, Format | None] = {
            ct.TEXT: None,
            ct.INT: None,
            ct.QUANTITY: self.book.add_format({'num_format': decimals(setting['quantity_decimal_places'])}),
            ct.PRICE: self.book.add_format({'num_format': decimals(setting['price_decimal_places'])}),
            ct.AMOUNT: self.book.add_format({'num_format': decimals(setting['amount_decimal_places'])}),
            ct.DATE: self.book.add_format({'num_format': 14, 'align': 'left'}),
            ct.TIME: self.book.add_format({'num_format': 20, 'align': 'left'}),
            ct.DATETIME: self.book.add_format({'num_format': 22, 'align': 'left'}),
            ct.BOOL: None,
            ct.COLOR: None}
        self.header = self.book.add_format({'bold': True, 'bottom': 1})
        self._colors: dict[tuple[str, str], Format] = {}

    def color(self, background: str, text: str | None = None) -> Format:
        "A cell format with the given background, and the given text color or a readable one"
        if text is None:   # black or white, the one that reads better on the background
            r, g, b = (int(background[i:i + 2], 16) for i in (1, 3, 5))
            text = '#000000' if r * 299 + g * 587 + b * 114 > 128_000 else '#FFFFFF'
        key = (background, text)
        if key not in self._colors:
            self._colors[key] = self.book.add_format({'bg_color': background, 'font_color': text,
                                                      'align': 'center', 'valign': 'vcenter'})
        return self._colors[key]

    def table(self, name: str, columns: list[tuple[str, ct]], rows: Iterable[tuple]) -> Worksheet:
        """A sheet with the header and the rows: columns are (header, column type), the rows
        values in the same order; the first row stays visible and has the autofilter"""
        sheet = self.book.add_worksheet(name[:31])   # longer sheet names are not allowed
        widths = [len(h) + 2 for h, _ in columns]
        for c, (header, _) in enumerate(columns):
            sheet.write_string(0, c, header, self.header)
        n = 0
        for n, row in enumerate(rows, 1):
            for c, ((_, kind), value) in enumerate(zip(columns, row)):
                self.write(sheet, n, c, kind, value)
                if kind == ct.TEXT and value is not None:
                    widths[c] = max(widths[c], min(len(str(value)) + 1, MAX_TEXT_WIDTH))
        for c, (_, kind) in enumerate(columns):
            sheet.set_column(c, c, max(widths[c], WIDTH.get(kind, 0)))
        sheet.freeze_panes(1, 0)
        sheet.autofilter(0, 0, n, len(columns) - 1)
        return sheet

    def write(self, sheet: Worksheet, row: int, col: int, kind: ct, value: Any) -> None:
        "Write a value as a cell of its type, None as an empty cell"
        if value is None:
            return
        match kind:
            case ct.BOOL:
                sheet.insert_checkbox(row, col, bool(value))
            case ct.COLOR:
                sheet.write_string(row, col, value, self.color(value))
            case ct.DATE | ct.TIME | ct.DATETIME:
                if isinstance(value, (QDate, QTime, QDateTime)):   # as the database adapters return them
                    value = value.toPython()
                if isinstance(value, datetime.datetime) and value.tzinfo is not None:
                    value = value.astimezone().replace(tzinfo=None)   # local time, Excel has no time zones
                if isinstance(value, datetime.time):
                    value = value.replace(tzinfo=None)
                sheet.write_datetime(row, col, value, self.formats[kind])
            case ct.TEXT:
                sheet.write_string(row, col, str(value))
            case _:
                sheet.write_number(row, col, float(value), self.formats[kind])

    def close(self) -> None:
        self.book.close()


def xlsxFileName(parent: QWidget, name: str) -> str:
    "Ask the file name of an export, empty if the user cancels"
    st = QSettings()
    folder = str(st.value("EnhancedTableView/ExportPath", os.getcwd()))
    file_name, _ = QFileDialog.getSaveFileName(parent,
                                               _tr("View", "Select file name and path"),
                                               os.path.join(folder, name + '.xlsx'),
                                               _tr("Xlsx", "Excel workbook (*.xlsx);;All files (*.*)"))
    return file_name


def xlsxDone(parent: QWidget, file_name: str) -> None:
    "Keep the folder for the next export and offer to open the file"
    QSettings().setValue("EnhancedTableView/ExportPath", os.path.dirname(file_name))
    if QMessageBox.question(parent,
                            _tr('MessageDialog', "Question"),
                            _tr('View', "Export data completed.\nOpen the generated file?"),
                            QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
                            ) == QMessageBox.StandardButton.Yes:
        QDesktopServices.openUrl(QUrl.fromLocalFile(file_name))
