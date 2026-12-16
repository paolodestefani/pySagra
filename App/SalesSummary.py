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

"""Sales summary

This module contains a custom view to display event Sales summary


"""

# standard library
from enum import IntEnum
import logging
from typing import cast
from typing import Any

# PySide6
from PySide6.QtCore import Qt
from PySide6.QtGui import QAction
from PySide6.QtWidgets import QWidget
from PySide6.QtWidgets import QMessageBox

# application modules
from App import session
from App.Database.Models import SalesSummaryModel
from App.Ui.SalesSummaryWidget import Ui_SalesSummaryWidget
from App.Common.L10n import _tr
from App.Common.Xlsx import XlsxFile
from App.Common.Xlsx import ct
from App.Common.Xlsx import xlsxFileName
from App.Common.Xlsx import xlsxDone
from App.Common.ExceptionHandler import gui_exception_context
from App.Database.AbstractModels.TableModel import cla
from App.Widget.Delegate import GenericDelegate
from App.Widget.Form import FormViewManager
from App.Widget.Dialog import PrintDialog
from App.Widget.Dialog import EventFilterDialog


# logger
logger = logging.getLogger(__name__)


class ss(IntEnum):
    EVENT       = 0
    EVENT_DESC  = 1
    DATE        = 2
    ORDERS_L    = 3
    ORDERS_D    = 4
    ORDERS      = 5
    COVERS_L    = 6
    COVERS_D    = 7
    COVERS      = 8
    TAKEAWAY_L  = 9
    TAKEAWAY_D  = 10
    TAKEAWAY    = 11
    TABLE_L     = 12
    TABLE_D     = 13
    TABLE       = 14
    AMOUNT_L    = 15
    AMOUNT_D    = 16
    AMOUNT      = 17
    DISCOUNT_L  = 18
    DISCOUNT_D  = 19
    DISCOUNT    = 20
    ELECT_L     = 21
    ELECT_D     = 22
    ELECT       = 23
    CASH_L      = 24
    CASH_D      = 25
    CASH        = 26
    TOTAL_L     = 27
    TOTAL_D     = 28
    TOTAL       = 29


def salesSummary(action: QAction, checked: bool = False):
    "Sales summary"
    logger.info('Starting Sales summary Form')
    mw = session['mainwin']
    title = action.text()
    auth = action.data()
    if not auth[2]: # no execute permission
        QMessageBox.warning(mw,
                            _tr('MessageDialog', "Warning"),
                            _tr('SalesSummary', 'No access right to this feature'))
        return
    cw = SalesSummaryForm(mw, title, auth)
    mw.addTab(title, cw)
    logger.info('Sales summary Form added to main window')


class SalesSummaryForm(FormViewManager[Ui_SalesSummaryWidget]):

    def __init__(self, parent: QWidget, title: str, auth: tuple) -> None:
        super().__init__(parent, auth)
        model = SalesSummaryModel(self)
        model.setParameter('event_id', session['event_id'])
        self.setModel(cast(Any, model))
        self.tabName = title
        self.helpLink = "help/sales_summary.html"
        # overwrite standard sortfilterdialog with event filter dialog
        self.sortFilterDialog = EventFilterDialog(self, show_date = False, show_daypart = False)
        # available edit status
        # NEW, SAVE, DELETE, RELOAD, FIRST, PREVIOUS, NEXT, LAST
        # FILTER, CHANGE, REPORT, EXPORT
        self.availableStatus = (False, False, False, True, False, False, False, False,
                                True, False, True, True)
        self.ui = Ui_SalesSummaryWidget()
        self.ui.setupUi(self)
        self.setView(self.ui.tableView)  # required for formviewmanager
        self.ui.tableView.setLayoutName('SalesSummary')
        self.ui.tableView.horizontalHeader().setSectionsMovable(True)
        self.ui.tableView.setItemDelegate(GenericDelegate(self))
        # daily details
        self.ui.checkBoxDetail.checkStateChanged.connect(self.showDetails)
        self.showDetails(Qt.CheckState.Unchecked)
        # initial filter conditions to current event
        if session['event_id']:
            self.updateFilterConditions(session['event_id'])
        else:
            self.sortFilterDialog.show()
        
    def updateFilterConditions(self, event, eventDate=None, dayPart=None) -> None:
        "Update model for new event id"
        if hasattr(self.model, 'setParameter'):
            self.model.setParameter('event_id', event)
            self.model.select()

    def showDetails(self, state) -> None:
        "Show or hide the lunch and dinner columns"
        hidden = state == Qt.CheckState.Unchecked
        for column in ss:
            if column.name.endswith(('_L', '_D')):
                self.ui.tableView.setColumnHidden(column, hidden)

    def print(self) -> None:
        "Sales summary report"
        event = self.model.parameter.get('event_id') if hasattr(self.model, 'parameter') else None
        if not event:
            QMessageBox.warning(self,
                                _tr("MessageDialog", "Warning"),
                                _tr("SalesSummary", "Select an event first"))
            return
        dialog = PrintDialog(self, 'SALES_SUMMARY')
        if not dialog.ui.layoutFilters.itemAtPosition(0, 0):
            QMessageBox.warning(self,
                                _tr("MessageDialog", "Warning"),
                                _tr("SalesSummary", "A report customization for Sales summary is required"))
            return
        # set current daily detail setting
        dialog.ui.layoutParameters.itemAtPosition(0, 1).widget().setChecked(self.ui.checkBoxDetail.isChecked())
        # filter on current selected event
        dialog.ui.layoutFilters.itemAtPosition(0, 0).widget().setCurrentIndex(1)
        dialog.ui.layoutFilters.itemAtPosition(0, 2).widget().setCurrentIndex(1)
        dialog.ui.layoutFilters.itemAtPosition(0, 3).widget().setValue(event)
        dialog.show()

    def export(self) -> None:
        """The days of the event in an xlsx file, with the lunch and dinner columns when
        the details are shown, and the total row at the bottom as in the grid"""
        file_name = xlsxFileName(self, self.tabName)
        if not file_name:
            return
        columns = [c for c in ss if c != ss.EVENT and not self.ui.tableView.isColumnHidden(c)]
        rows = [tuple(r[c] for c in columns) for r in self.model.dataSet]
        # the total row: the sums of the numbers, as the last row of the grid
        total = tuple(_tr('Models', 'TOTAL') if c == ss.EVENT_DESC else
                      None if c == ss.DATE else sum(r[c] or 0 for r in self.model.dataSet)
                      for c in columns)
        with gui_exception_context(self, _tr('Xlsx', 'Export')) as outcome:
            book = XlsxFile(file_name)
            book.table(self.tabName,
                       [(self.model.columns[c][cla.DESCRIPTION],
                         {'str': ct.TEXT, 'date': ct.DATE, 'int': ct.INT}.get(self.model.columns[c][cla.TYPE], ct.AMOUNT))
                        for c in columns],
                       rows + [total])
            book.close()
        if outcome.ok:
            xlsxDone(self, file_name)
