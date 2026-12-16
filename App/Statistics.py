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

"""Statistics

This module provide a print statistic launcher


"""

# standard library
import logging
import os

# pandas
#import pandas as pd

# PySide6
from PySide6.QtCore import QSettings
from PySide6.QtGui import QAction
from PySide6.QtWidgets import QDialog
from PySide6.QtWidgets import QMessageBox
from PySide6.QtWidgets import QDialogButtonBox

# application modules
from App import session
#from App.Database.AbstractModels.TableModel import PandasModel
from App.Database.Lookup import event_lookup
#from App.Database.Models import OrderHeaderPandasModel
#from App.Database.Models import OrderLinePandasModel
from App.Ui.AnalysisWidget import Ui_AnalysisWidget
from App.Ui.StatisticsExportDialog import Ui_StatisticsExportDialog
from App.Widget.Dialog import PrintDialog
#from App.Widget.Delegate import PandasDelegate
from App.Database.Statistics import load_statistic_bi_data
from App.Common.L10n import _tr
from App.Common.ExceptionHandler import gui_exception_context
from App.Common.Xlsx import XlsxFile
from App.Common.Xlsx import ct
from App.Common.Xlsx import xlsxFileName
from App.Common.Xlsx import xlsxDone
from App.System.Help import addHelpAction


# logger
logger = logging.getLogger(__name__)


def header_columns() -> list[tuple[str, ct]]:
    "Columns of the bi_order_header view"
    return [
        (_tr('Statistics Export', 'Company ID'), ct.INT),
        (_tr('Statistics Export', 'Event ID'), ct.INT),
        (_tr('Statistics Export', 'Event description'), ct.TEXT),
        (_tr('Statistics Export', 'Order number'), ct.INT),
        (_tr('Statistics Export', 'Order date'), ct.DATE),
        (_tr('Statistics Export', 'Order time'), ct.TIME),
        (_tr('Statistics Export', 'Order date time'), ct.DATETIME),
        (_tr('Statistics Export', 'Fulfillment date'), ct.DATETIME),
        (_tr('Statistics Export', 'Stat order date'), ct.DATE),
        (_tr('Statistics Export', 'Stat L/D'), ct.TEXT),
        (_tr('Statistics Export', 'Cash desk'), ct.TEXT),
        (_tr('Statistics Export', 'Delivery'), ct.TEXT),
        (_tr('Statistics Export', 'Payment'), ct.TEXT),
        (_tr('Statistics Export', 'WO'), ct.BOOL),
        (_tr('Statistics Export', 'Table number'), ct.TEXT),
        (_tr('Statistics Export', 'Customer name'), ct.TEXT),
        (_tr('Statistics Export', 'Customer contact'), ct.TEXT),
        (_tr('Statistics Export', 'Covers'), ct.INT),
        (_tr('Statistics Export', 'Total Amount'), ct.AMOUNT),
        (_tr('Statistics Export', 'Discount'), ct.AMOUNT),
        (_tr('Statistics Export', 'Cash'), ct.AMOUNT)]


def line_columns() -> list[tuple[str, ct]]:
    "Columns of the bi_order_line view"
    return [
        (_tr('Statistics Export', 'Company ID'), ct.INT),
        (_tr('Statistics Export', 'Event ID'), ct.INT),
        (_tr('Statistics Export', 'Event description'), ct.TEXT),
        (_tr('Statistics Export', 'Order number'), ct.INT),
        (_tr('Statistics Export', 'Order date'), ct.DATE),
        (_tr('Statistics Export', 'Order time'), ct.TIME),
        (_tr('Statistics Export', 'Stat order date'), ct.DATE),
        (_tr('Statistics Export', 'Stat L/D'), ct.TEXT),
        (_tr('Statistics Export', 'Delivery'), ct.TEXT),
        (_tr('Statistics Export', 'Payment'), ct.TEXT),
        (_tr('Statistics Export', 'Table number'), ct.TEXT),
        (_tr('Statistics Export', 'Customer name'), ct.TEXT),
        (_tr('Statistics Export', 'Department'), ct.TEXT),
        (_tr('Statistics Export', 'I/T'), ct.TEXT),
        (_tr('Statistics Export', 'Item'), ct.TEXT),
        (_tr('Statistics Export', 'Variants'), ct.TEXT),
        (_tr('Statistics Export', 'Item with variants'), ct.TEXT),
        (_tr('Statistics Export', 'Quantity'), ct.QUANTITY),
        (_tr('Statistics Export', 'Price'), ct.PRICE),
        (_tr('Statistics Export', 'Amount'), ct.AMOUNT)]


# def statisticsAnalysis(action: QAction, checked: bool = False) -> None:
#     "Statistical analysis"
#     logger.info('Starting Statistical Analysis')
#     mw = session['mainwin']
#     title = action.text()
#     auth = action.data()
#     if not auth[2]: # no execute permission
#         QMessageBox.warning(mw,
#                             _tr('MessageDialog', "Warning"),
#                             _tr('Statistics', 'No access right to this function'))
#         return
#     af = AnalysisForm(mw, title, auth)
#     mw.addTab(title, af)
#     logger.info('Statistical Analysis added to main window')


def statisticsPrint(action: QAction, checked: bool = False) -> None:
    "Print statistic reports"
    logger.info('Starting statistics consumption dialog')
    mw = session['mainwin']
    auth = action.data()
    if not auth[2]: # no execute permission
        QMessageBox.warning(mw,
                            _tr('MessageDialog', "Warning"),
                            _tr('Statistics', 'No access right to this function'))
        return
    dialog = PrintDialog(mw, 'STATISTICS')
    dialog.helpLink = "help/statistics_print_dialog.html" # type: ignore[attr-defined]
    dialog.show()
    logger.info('Statistics consumption dialog shown')


def statisticsExport(action: QAction, checked: bool = False) -> None:
    "Statistics export"
    logger.info('Starting statistics export dialog')
    mw = session['mainwin']
    title = action.text()
    auth = action.data()
    icon = action.icon()
    if not auth[2]: # no execute permission
        QMessageBox.warning(mw,
                            _tr('MessageDialog', "Warning"),
                            _tr('Statistics', 'No access right to this function'))
        return
    dlg = StatisticsExportDialog(mw, title, icon, auth)
    dlg.exec()
    logger.info('Statistics  export dialog shown')


class StatisticsExportDialog(QDialog):

    def __init__(self, parent, title, icon, auth) -> None:
        super().__init__(parent)
        self.ui = Ui_StatisticsExportDialog()
        self.ui.setupUi(self)
        addHelpAction(self, "help/statistics_export_dialog.html")
        self.setWindowTitle(title)
        self.ui.labelIcon.setPixmap(icon.pixmap(128))
        self.ui.buttonBox.button(QDialogButtonBox.StandardButton.Cancel).setDefault(True)

        for i, d in event_lookup():
            self.ui.comboBoxFromEvent.addItem(d, i)
            self.ui.comboBoxToEvent.addItem(d, i)
        # restore settings
        st = QSettings()
        if st.value("StatisticsExport/Geometry"):
            self.restoreGeometry(st.value("StatisticsExport/Geometry"))
        self.ui.lineEditFileName.setText(str(st.value("StatisticsExport/FileName", "")))
        # the file chosen with the save dialog, that already asked to replace it
        self.confirmedFile = ''
        self.ui.checkBoxIncludeAll.setChecked(st.value("StatisticsExport/IncludeAll", 'false') == 'true')
        self.ui.comboBoxFromEvent.setCurrentIndex(int(str(st.value("StatisticsExport/FromEvent", '0')))) # int(str(obj)) for mypy
        self.ui.comboBoxToEvent.setCurrentIndex(int(str(st.value("StatisticsExport/ToEvent", '0')))) # int(str(obj)) for mypy
        # signal slot connections
        self.ui.checkBoxIncludeAll.toggled.connect(self.includeAllEvents)
        self.ui.pushButtonSelect.clicked.connect(self.selectClicked)

    def includeAllEvents(self, checked) -> None:
        if checked:
            self.ui.comboBoxFromEvent.setCurrentIndex(-1)
            self.ui.groupBoxFromEvent.setDisabled(True)
            self.ui.comboBoxToEvent.setCurrentIndex(-1)
            self.ui.groupBoxToEvent.setDisabled(True)
        else:
            self.ui.groupBoxFromEvent.setEnabled(True)
            self.ui.groupBoxToEvent.setEnabled(True)

    def selectClicked(self) -> None:
        "Choose the file, headers and lines are two sheets of it"
        fname = xlsxFileName(self, self.ui.lineEditFileName.text().strip() or self.windowTitle())
        if not fname: # clicked cancel
            return
        self.ui.lineEditFileName.setText(fname)
        self.confirmedFile = fname
        QSettings().setValue("StatisticsExport/FileName", fname)

    def accept(self) -> None:
        "Proceed on export data"
        if self.ui.checkBoxIncludeAll.isChecked():
            fromEvent = 1
            toEvent = 999999
        else:
            if self.ui.comboBoxFromEvent.currentData() is None or self.ui.comboBoxToEvent.currentData() is None:
                QMessageBox.warning(self,
                                    _tr('MessageDialog', 'Warning'),
                                    _tr('Statistics', 'Select the events to export'))
                return
            fromEvent = int(self.ui.comboBoxFromEvent.currentData())
            toEvent = int(self.ui.comboBoxToEvent.currentData())
        fname = self.ui.lineEditFileName.text().strip()
        if not fname:
            QMessageBox.warning(self,
                                _tr('MessageDialog', 'Warning'),
                                _tr('Statistics', 'Select the file name'))
            return
        # a file remembered from a previous export or written by hand is replaced only if the user says so
        if os.path.exists(fname) and fname != self.confirmedFile and QMessageBox.question(
                self,
                _tr('MessageDialog', "Question"),
                _tr('Statistics', "The file {} already exists: replace it?").format(fname),
                QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No,
                QMessageBox.StandardButton.No) == QMessageBox.StandardButton.No:
            return
        # database and file errors: the dialog stays open, the user can fix and retry
        with gui_exception_context(self, _tr('Statistics', 'Statistics export')) as outcome:
            book = XlsxFile(fname)
            book.table(_tr('Xlsx', 'Orders'), header_columns(),
                       load_statistic_bi_data('bi_order_header', fromEvent, toEvent))
            book.table(_tr('Xlsx', 'Order lines'), line_columns(),
                       load_statistic_bi_data('bi_order_line', fromEvent, toEvent))
            book.close()
        if not outcome.ok:
            return
        # save settings
        st = QSettings()
        st.setValue("StatisticsExport/FileName", fname)
        st.setValue("StatisticsExport/IncludeAll", self.ui.checkBoxIncludeAll.isChecked())
        st.setValue("StatisticsExport/FromEvent", self.ui.comboBoxFromEvent.currentIndex())
        st.setValue("StatisticsExport/ToEvent", self.ui.comboBoxToEvent.currentIndex())
        # export completed: the user can open the file
        xlsxDone(self, fname)
        super().accept()


# class AnalysisForm(QWidget):

#     def __init__(self, parent: QWidget, title: str, auth: str) -> None:
#         super().__init__(parent)
#         self.model: PandasModel|None = None
#         self.tabName = title
#         self.helpLink = None
#         # available edit status
#         # NEW, SAVE, DELETE, RELOAD, FIRST, PREVIOUS, NEXT, LAST
#         # FILTER, CHANGE, REPORT, EXPORT
#         self.availableStatus = (False, False, False, False, False, False, False, False,
#                                 False, False, False, False)
#         self.ui = Ui_AnalysisWidget()
#         self.ui.setupUi(self)
#         self.ui.tableView.setItemDelegate(QStyledItemDelegate(self))
#         # select Analysis
#         self.ui.comboBoxAnalysis.addItems(['',
#                                            _tr("Statistics", "Order header analysis"),
#                                            _tr("Statistics", "Order lines analysis")])
#         # signal slot connections
#         self.ui.comboBoxAnalysis.currentIndexChanged.connect(self.changeAnalysis)
#         self.ui.pushButtonShowApply.clicked.connect(self.showApplyOptions)
#         # fill comboboxes for functions and sorting, not depending on dataframe
#         for f in (self.ui.comboBoxFunction1,
#                   self.ui.comboBoxFunction2):
#             for i, j in [('', ''),
#                          (_tr('Statistics', 'Sum'), 'sum'),
#                          (_tr('Statistics', 'Count'), 'count'),
#                          (_tr('Statistics', 'Average'), 'mean'),
#                          (_tr('Statistics', 'Median'), 'median'),
#                          (_tr('Statistics', 'Min'), 'min'),
#                          (_tr('Statistics', 'Max'), 'max'),
#                          (_tr('Statistics', 'Standard Deviation'), 'std'),
#                          (_tr('Statistics', 'Variance'), 'var')]:
#                 f.addItem(i, j)
#         for c in (self.ui.comboBoxSort1, self.ui.comboBoxSort2):
#             for i, j in [('', ''), # type: ignore
#                          (_tr('Statistics', 'Ascending'), True),
#                          (_tr('Statistics', 'Descending'), False)]:
#                 c.addItem(i, j)
                
#     def changeAnalysis(self, index: int) -> None:
#         "Change analysis type"
#         # cursor wait
#         QGuiApplication.setOverrideCursor(QCursor(Qt.CursorShape.WaitCursor))
#         match index:
#             case 1:
#                 self.model = OrderHeaderPandasModel()
#                 self.model.select()
#             case 2:
#                 self.model = OrderLinePandasModel()
#                 self.model.select()
#             case _:
#                 self.model = None
#                 logging.info("No analysis selected")
#         # cursor restore
#         QGuiApplication.restoreOverrideCursor()
#         # events filter
#         self.ui.comboBoxEvent.clear()
#         if self.model and hasattr(self.model, 'getEvents'):
#             self.ui.comboBoxEvent.addItems([''] + self.model.getEvents())
#         # assign columns to comboboxes
#         for c in (self.ui.comboBoxColumn1,
#                   self.ui.comboBoxColumn2,
#                   self.ui.comboBoxColumn3,
#                   self.ui.comboBoxRow1,
#                   self.ui.comboBoxRow2,
#                   self.ui.comboBoxRow3,
#                   self.ui.comboBoxRow4,
#                   self.ui.comboBoxRow5,
#                   self.ui.comboBoxRow6,
#                   self.ui.comboBoxRow7):
#             c.clear()
#             if self.model and hasattr(self.model, 'columns'):
#                 c.addItems([''] + [i[0] for i in self.model.columns.values() if i[2]])
#         # values comboboxes
#         for v in (self.ui.comboBoxValue1,
#                   self.ui.comboBoxValue2):
#             v.clear()
#             if self.model and hasattr(self.model, 'columns'):
#                 v.addItems([''] + [i[0] for i in self.model.columns.values() if i[1]])
        
#     def showApplyOptions(self):
#         if self.ui.groupBoxValues.isVisible():
#             self.ui.groupBoxValues.setVisible(False)
#             self.ui.groupBoxRow.setVisible(False)
#             self.ui.groupBoxColumn.setVisible(False)
#             self.ui.pushButtonShowApply.setText(_tr("Statistics", "Show options"))
#             # filter by event first
#             if self.ui.comboBoxEvent.currentText() != '':
#                 self.model.filterEvent(self.ui.comboBoxEvent.currentText())
#             # filter by index
#             for c, l in ((self.ui.comboBoxRow1, self.ui.lineEditRow1),
#                          (self.ui.comboBoxRow2, self.ui.lineEditRow2),
#                          (self.ui.comboBoxRow3, self.ui.lineEditRow3),
#                          (self.ui.comboBoxRow4, self.ui.lineEditRow4),
#                          (self.ui.comboBoxRow5, self.ui.lineEditRow5),
#                          (self.ui.comboBoxRow6, self.ui.lineEditRow6),
#                          (self.ui.comboBoxRow7, self.ui.lineEditRow7)):
#                 if c.currentText() != '':
#                     self.model.filterLike(c.currentText(), l.text())
#             # filter by columns
#             for c, l in ((self.ui.comboBoxColumn1, self.ui.lineEditColumn1),
#                          (self.ui.comboBoxColumn2, self.ui.lineEditColumn2),
#                          (self.ui.comboBoxColumn3, self.ui.lineEditColumn3)):
#                 if c.currentText() != '':
#                     self.model.filterLike(c.currentText(), l.text())
#             # get selected values and aggregations
#             values = []
#             aggfunc = {}
#             if self.ui.comboBoxValue1.currentText() != '':
#                 values.append(self.ui.comboBoxValue1.currentText())
#                 if self.ui.comboBoxFunction1.currentData() != '':
#                     aggfunc[self.ui.comboBoxValue1.currentText()] = self.ui.comboBoxFunction1.currentData()
#             if self.ui.comboBoxValue2.currentText() != '':
#                 values.append(self.ui.comboBoxValue2.currentText())
#                 if self.ui.comboBoxFunction2.currentData() != '':
#                     aggfunc[self.ui.comboBoxValue2.currentText()] = self.ui.comboBoxFunction2.currentData()

#             if not values or not aggfunc or len(values) != len(aggfunc):
#                 QMessageBox.warning(self,
#                                     _tr("Statistics", "Warning"),
#                                     _tr("Statistics", "At least one value must be selected"))
#                 return
#             # get selected rows
#             rows = []
#             for r in (self.ui.comboBoxRow1,
#                       self.ui.comboBoxRow2,
#                       self.ui.comboBoxRow3,
#                       self.ui.comboBoxRow4,
#                       self.ui.comboBoxRow5,
#                       self.ui.comboBoxRow6,
#                       self.ui.comboBoxRow7):
#                 if r.currentText() != '':
#                     rows.append(r.currentText())
#             if not rows:
#                 QMessageBox.warning(self,
#                                     _tr("Statistics", "Warning"),
#                                     _tr("Statistics", "At least one row must be selected"))
#                 return
#             # get selected columns
#             columns = []
#             for c in (self.ui.comboBoxColumn1,
#                       self.ui.comboBoxColumn2,
#                       self.ui.comboBoxColumn3):
#                 if c.currentText() != '':
#                     columns.append(c.currentText())
#             # totals
#             t = self.ui.checkBoxTotal.isChecked()
#             # create pivot table
#             self.model.createPivot(rows, columns, values, aggfunc, t)
#             # pivot = pd.pivot_table(df,
#             #                         index=rows,
#             #                         columns=columns,
#             #                         values=values,
#             #                         aggfunc=aggfunc,
#             #                         fill_value=0.0,
#             #                         margins=False,
#             #                         margins_name='Totale Generale')
#             #logging.info(f"Pivot table created with {len(pivot)} rows and {len(pivot.columns)} columns")
#             # sorting
#             # if self.ui.comboBoxValue1.currentText() != '':
#             #     if self.ui.comboBoxSort1.currentData() != '':
#             #         pivot = pivot.sort_values(by=[self.ui.comboBoxValue1.currentText()], ascending=self.ui.comboBoxSort1.currentData())
#             # if self.ui.comboBoxValue2.currentText() != '':
#             #     if self.ui.comboBoxSort2.currentData() != '':
#             #         pivot = pivot.sort_values(by=[self.ui.comboBoxValue2.currentText()], ascending=self.ui.comboBoxSort2.currentData())
#             # display pivot table
#             #print('Index:', pivot.index.names, 'Columns:', pivot.columns)
#             #model = PandasModel(pivot)
#             self.ui.tableView.setModel(self.model)   
#             # set span for aggregated rows
#             agg = len(rows)
#             rc = self.model.rowCount()
#             # set span
#             #self.ui.tableView.clearSpans()
#             # for c in range(agg): # for each aggregated column
#             #     rowStart, rowCount = 0, 1
#             #     for i in range(rc):
#             #         if self.model.index(i, c).data() == self.model.index(i + 1, c).data():
#             #             rowCount += 1
#             #         else:
#             #             if rowCount > 1: # set span only if more than one row
#             #                 self.ui.tableView.setSpan(rowStart, c, rowCount, 1)
#             #             rowStart = i + 1
#             #             rowCount = 1
            
#             logging.info("Pivot table displayed in analysis widget")
#         else:
#             self.ui.groupBoxValues.setVisible(True)
#             self.ui.groupBoxRow.setVisible(True)
#             self.ui.groupBoxColumn.setVisible(True)
#             self.ui.pushButtonShowApply.setText(_tr("Statistics", "Apply/Refresh"))