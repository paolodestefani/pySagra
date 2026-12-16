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
import itertools
from enum import StrEnum
import os
from typing import Any, Iterable

# PySide6
from PySide6.QtCore import QDate
from PySide6.QtCore import QDateTime
from PySide6.QtCore import QModelIndex
from PySide6.QtCore import Qt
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
from App.Database.AbstractModels.TableModel import BaseQueryModel
from App.Database.AbstractModels.TableModel import cla
from App.Database.Settings import Settings


# column types
class ct(StrEnum):
    TEXT        = 'T'
    INT         = 'I'
    QUANTITY    = 'Q'   # decimals of the settings
    PRICE       = 'P'   # decimals of the settings
    AMOUNT      = 'A'   # decimals of the settings
    PERCENT     = '%'   # 0-100 with one decimal, as the views show it
    DATE        = 'D'
    TIME        = 'H'
    DATETIME    = 'S'
    BOOL        = 'B'   # check box
    COLOR       = 'C'   # '#RRGGBB' shown on its own color


# column widths in characters, the text ones follow their content
WIDTH: dict[str, int] = {ct.INT: 8, ct.QUANTITY: 10, ct.PRICE: 10, ct.AMOUNT: 12, ct.PERCENT: 8, ct.DATE: 11,
         ct.TIME: 8, ct.DATETIME: 17, ct.BOOL: 6, ct.COLOR: 10}
MAX_TEXT_WIDTH = 60
# the rows of a sheet, header included: the rows past them go on another sheet
MAX_ROWS = 1_048_576
# column types of the models, columns without type (images) are left out
MODEL_TYPES = {'str': ct.TEXT, 'int': ct.INT, 'decimal': ct.AMOUNT, 'bool': ct.BOOL,
               'date': ct.DATE, 'time': ct.TIME, 'datetime': ct.DATETIME}


class XlsxFile:
    "An xlsx file with a sheet for each list of rows"

    def __init__(self, file_name: str) -> None:
        # rows written to disk one by one: the statistics can hold years of orders
        self.book = xlsxwriter.Workbook(file_name, {'constant_memory': True})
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
            ct.PERCENT: self.book.add_format({'num_format': decimals(1)}),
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

    def table(self, name: str, columns: list[tuple[str, ct]], rows: Iterable[tuple]) -> None:
        """Sheets with the header and the rows: columns are (header, column type), the rows
        values in the same order; the first row stays visible and has the autofilter.
        The rows past the limit of a sheet go on other sheets, named with a number"""
        rows = iter(rows)
        part = 1
        while True:
            # longer sheet names are not allowed
            title = name if part == 1 else f'{name[:27]} ({part})'
            sheet = self.book.add_worksheet(title[:31])
            widths = [len(h) + 2 for h, _ in columns]
            for c, (header, _) in enumerate(columns):
                sheet.write_string(0, c, header, self.header)
            n = 0
            for row in rows:
                n += 1
                for c, ((_, kind), value) in enumerate(zip(columns, row)):
                    self.write(sheet, n, c, kind, value)
                    if kind == ct.TEXT and value is not None:
                        widths[c] = max(widths[c], min(len(str(value)) + 1, MAX_TEXT_WIDTH))
                if n == MAX_ROWS - 1:
                    break
            for c, (_, kind) in enumerate(columns):
                sheet.set_column(c, c, max(widths[c], WIDTH.get(kind, 0)))
            sheet.freeze_panes(1, 0)
            sheet.autofilter(0, 0, n, len(columns) - 1)
            # a full sheet: another one only for the rows still there
            following = next(rows, None) if n == MAX_ROWS - 1 else None
            if following is None:
                return
            rows = itertools.chain((following,), rows)
            part += 1

    def model(self, name: str, model: BaseQueryModel) -> None:
        "A sheet with every row of a model, the columns with their description and type"
        columns = [(c, column[cla.DESCRIPTION], MODEL_TYPES[column[cla.TYPE]])
                   for c, column in enumerate(model.columns) if column[cla.TYPE] in MODEL_TYPES]
        self.table(name,
                   [(header, kind) for _, header, kind in columns],
                   (tuple(model.data(model.index(r, c, QModelIndex()), Qt.ItemDataRole.EditRole)
                          for c, _, _ in columns)
                    for r in range(model.rowCount())))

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
                elif isinstance(value, str):   # ISO text, as the statistics views return them
                    match kind:
                        case ct.DATE:
                            value = datetime.date.fromisoformat(value)
                        case ct.TIME:
                            value = datetime.time.fromisoformat(value)
                        case _:
                            value = datetime.datetime.fromisoformat(value)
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


def xlsxFileName(parent: QWidget, default: str) -> str:
    """Ask the file name of an export, empty if the user cancels: default is a file name,
    in the folder of the last export, or a whole path. The .xlsx suffix is added to a name
    without it before the dialog checks it, so the dialog asks to replace the real file"""
    if not os.path.isabs(default):
        folder = str(QSettings().value("EnhancedTableView/ExportPath", os.getcwd()))
        default = os.path.join(folder, default if default.lower().endswith('.xlsx') else default + '.xlsx')
    dialog = QFileDialog(parent, _tr("View", "Select file name and path"), default,
                         _tr("Xlsx", "Excel workbook (*.xlsx);;All files (*.*)"))
    dialog.setAcceptMode(QFileDialog.AcceptMode.AcceptSave)
    dialog.setDefaultSuffix('xlsx')
    if not dialog.exec():
        return ''
    return dialog.selectedFiles()[0]


def xlsxDone(parent: QWidget, file_name: str) -> None:
    "Keep the folder for the next export and offer to open the file"
    QSettings().setValue("EnhancedTableView/ExportPath", os.path.dirname(file_name))
    if QMessageBox.question(parent,
                            _tr('MessageDialog', "Question"),
                            _tr('View', "Export data completed.\nOpen the generated file?"),
                            QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No
                            ) == QMessageBox.StandardButton.Yes:
        QDesktopServices.openUrl(QUrl.fromLocalFile(file_name))
