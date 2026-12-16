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

"""Tables

This module provides a form to manage tables archive

"""

# standard library
from enum import IntEnum
import logging

# PySide6
from PySide6.QtCore import Qt
from PySide6.QtGui import QAction
from PySide6.QtGui import QFont
from PySide6.QtWidgets import QWidget
from PySide6.QtWidgets import QMessageBox
from PySide6.QtWidgets import QColorDialog
from PySide6.QtWidgets import QButtonGroup
from PySide6.QtWidgets import QSizePolicy

# application modules
from App import session
from App.Database.SeatMap import table_delete
from App.Database.SeatMap import seat_map_export
from App.Database.Models import SeatMapModel
from App.Database.Settings import Settings
from App.Common.L10n import _tr
from App.Common.ExceptionHandler import gui_exception_context
from App.Common.Xlsx import XlsxFile
from App.Common.Xlsx import ct
from App.Common.Xlsx import xlsxFileName
from App.Common.Xlsx import xlsxDone
from App.Common.Scripting import scriptInit
from App.Common.Scripting import scriptMethod
from App.Ui.SeatMapWidget import Ui_SeatMapWidget
from App.Widget.Form import  FormManager
from App.Widget.Control import ButtonSeat
from App.Widget.Control import ButtonColor
from App.Widget.Delegate import GenericDelegate
from App.Widget.Delegate import ColorDelegate
from App.Widget.Dialog import PrintDialog


# logger
logger = logging.getLogger(__name__)


class sm(IntEnum):
    ID          = 0
    TABLE_CODE  = 1
    ROW         = 2
    COLUMN      = 3
    TXT_COLOR   = 4
    BKG_COLOR   = 5
    UNAVAILABLE = 6
    OBSOLETE    = 7
    USER_INS    = 8
    DATE_INS    = 9
    USER_UPD    = 10
    DATE_UPD    = 11

class vw(IntEnum):
    EDIT        = 0
    PREVIEW     = 1


def seatMap(action: QAction, checked: bool = False) -> None:
    "Manage seat map"
    logger.info('Starting seat map Form')
    mw = session['mainwin']
    title = action.text()
    auth = action.data()
    if not auth[0]: # no read permission
        QMessageBox.warning(mw,
                            _tr('MessageDialog', "Warning"),
                            _tr('SeatMap', 'No access right to this archive'))
        return
    tw = SeatMapForm(mw, title, auth)
    tw.applySortFilter()   # applies the default sort/filter, then reloads
    mw.addTab(title, tw)
    logger.info('Tables Form added to main window')


class SeatMapForm(FormManager[Ui_SeatMapWidget]):

    def __init__(self, parent: QWidget, title: str, auth: tuple) -> None:
        super().__init__(parent, auth)
        model = SeatMapModel(self)
        self.setModel(model)
        self.tabName = title
        self.helpLink = "help/seat_map.html"
        self.reloadConfirmation = False
        # available edit status
        # NEW, SAVE, DELETE, RELOAD, FIRST, PREVIOUS, NEXT, LAST
        # FILTER, CHANGE, REPORT, EXPORT
        self.availableStatus = (True, True, True, True, True, True, True, True,
                                True, False, True, True)
        self.ui = Ui_SeatMapWidget()
        self.ui.setupUi(self)
        self.view = self.ui.tableView  # required for formviewmanager
        self.ui.tableView.setModel(model)
        self.ui.tableView.setLayoutName('SeatMap')
        self.ui.tableView.activateWindow()
        self.ui.tableView.setSortingEnabled(True)
        self.ui.tableView.horizontalHeader().setSectionsMovable(True)
        self.ui.tableView.setItemDelegate(GenericDelegate(self))
        # custom delegates
        self.ui.tableView.setItemDelegateForColumn(sm.TXT_COLOR, ColorDelegate(self))
        self.ui.tableView.setItemDelegateForColumn(sm.BKG_COLOR, ColorDelegate(self))
        # map view to mapper and mapper to view
        self.ui.tableView.selectionModel().currentRowChanged.connect(self.mapper.setCurrentModelIndex)
        self.mapper.currentIndexChanged.connect(self.ui.tableView.selectRow)
        self.setting = Settings()
        # messages for the user on save errors, by constraint name
        self.errorMessages = {
            'seat_map_unique': _tr('SeatMap', 'A table with this code already exists'),
            'seat_map_grid_position_unique': _tr('SeatMap', 'Another table is already in this row and column')}
        # generate tables
        self.bgcolor = '#007f00' # default background color for generated tables
        self.txcolor = '#FFFFFF' # default text color for generated tables
        # bg colors buttons
        self.bgbc = QButtonGroup(self)
        for i, c in ((self.ui.pushButtonBGC1, '#00007f'),
                     (self.ui.pushButtonBGC2, '#005500'),
                     (self.ui.pushButtonBGC3, '#0055ff'),
                     (self.ui.pushButtonBGC4, '#55aaff'),
                     (self.ui.pushButtonBGC5, '#55007f'),
                     (self.ui.pushButtonBGC6, '#9d9d00'),
                     (self.ui.pushButtonBGC7, '#d10000'),
                     (self.ui.pushButtonBGC8, '#478f6a'),
                     (self.ui.pushButtonBGC9, '#a33651'),
                     (self.ui.pushButtonBGC10, '#FF0000')):
            i.setBackgroundColor(c)
            self.bgbc.addButton(i)
        self.ui.spinBoxRows.setValue(self.setting['table_list_rows'])
        self.ui.spinBoxColumns.setValue(self.setting['table_list_columns'])
        self.ui.spinBoxSpacing.setValue(self.setting['table_list_spacing'])
        # signal/slot
        self.bgbc.buttonClicked.connect(self.backgroundColorButtonClicked)
        self.ui.pushButtonChooseBackground.clicked.connect(self.chooseBackground)
        self.ui.pushButtonChooseText.clicked.connect(self.chooseText)
        self.ui.pushButtonGenerateTables.clicked.connect(self.generateTableNumbers)
        self.ui.pushButtonDeleteAll.clicked.connect(self.deleteAll)
        self.ui.pushButtonEditPreview.clicked.connect(self.toggleEditPreview)
        # scripting init
        self.script = scriptInit(self)
        #self.updateExample()

    @scriptMethod
    def new(self) -> None:
        super().new()

    @scriptMethod
    def save(self) -> None:
        super().save()

    @scriptMethod
    def delete(self) -> None:
        "Delete and update current table"
        if not self.canDelete():   # no question for a delete that can not happen
            return
        table = self.model.data(self.model.index(self.mapper.currentIndex(), sm.TABLE_CODE))
        if QMessageBox.question(self,
                                _tr('MessageDialog', "Question"),
                                _tr('SeatMap', "Are you sure you want to delete table {}?").format(table),
                                QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No,  # butons
                                QMessageBox.StandardButton.No  # default botton
                                ) == QMessageBox.StandardButton.No:
            return
        super().delete()

    @scriptMethod
    def deleteAll(self, checked: bool = False) -> None:
        "Delete all tables"
        if not self.write_perm:
            return
        if QMessageBox.question(self,
                                _tr("MessageDialog", "Question"),
                                _tr("SeatMap", "Are you sure you want to delete ALL tables?"),
                                QMessageBox.StandardButton.Yes | QMessageBox.StandardButton.No,
                                QMessageBox.StandardButton.No
                                ) == QMessageBox.StandardButton.Yes:
            with gui_exception_context(self, _tr("SeatMap", "Delete all tables")):
                table_delete()
                self.ui.tableView.model().select()
                self.mapper.toFirst()

    @scriptMethod
    def reload(self) -> None:
        super().reload()
    
    def toggleEditPreview(self, checked: bool = False) -> None:
        "Switch between editing the tables and their preview"
        if self.ui.stackedWidget.currentIndex() == vw.PREVIEW:
            self.ui.stackedWidget.setCurrentIndex(vw.EDIT)
            self.ui.pushButtonEditPreview.setText(_tr('SeatMap', 'Preview'))
            return
        self.ui.stackedWidget.setCurrentIndex(vw.PREVIEW)
        self.ui.pushButtonEditPreview.setText(_tr('SeatMap', 'Edit'))
        # save geometry: settings read again, they may have changed since the form opened
        if self.write_perm:
            with gui_exception_context(self, _tr("SeatMap", "Save settings")):
                self.setting.reload()
                self.setting['table_list_rows'] = self.ui.spinBoxRows.value()
                self.setting['table_list_columns'] = self.ui.spinBoxColumns.value()
                self.setting['table_list_spacing'] = self.ui.spinBoxSpacing.value()
                self.setting.save()
        # create preview buttons for tables
        # clean first
        while self.ui.gridLayoutPreview.count():
            w = self.ui.gridLayoutPreview.takeAt(0).widget()
            if w is not None:
                w.setParent(None)
                w.deleteLater()
        # new widets from model, don't need to save before preview
        for r in range(self.model.rowCount()):
            cod = self.model.index(r, sm.TABLE_CODE).data()
            row = self.model.index(r, sm.ROW).data()
            col = self.model.index(r, sm.COLUMN).data()
            tc = self.model.index(r, sm.TXT_COLOR).data()
            bc = self.model.index(r, sm.BKG_COLOR).data()
            un = True if self.model.index(r, sm.UNAVAILABLE).data(Qt.ItemDataRole.CheckStateRole) == Qt.CheckState.Checked else False
            ob = True if self.model.index(r, sm.OBSOLETE).data(Qt.ItemDataRole.CheckStateRole) == Qt.CheckState.Checked else False
            # show only not obsolete tables with a position: a button made and not
            # placed would stay a hidden child of the form, never deleted
            if row is None or col is None or ob is True:
                continue
            b = ButtonSeat(self, 
                           cod, 
                           QFont(self.setting['table_list_font_family'] or "Arial",
                                 int(self.setting['table_list_font_size'] or 7),
                                 QFont.Weight.Bold if not un else QFont.Weight.Normal),
                           tc, 
                           bc,
                           un)
            # the minimum size is the one of every cell: a row or a column full of
            # tables would otherwise keep the smaller size of the table buttons
            b.setMinimumWidth(self.ui.spinBoxMinWidth.value())
            b.setMinimumHeight(self.ui.spinBoxMinHeight.value())
            self.ui.gridLayoutPreview.addWidget(b, row, col)
        # fill the remaining cells of gl with an empty widget
        for r in range(1, int(self.setting['table_list_rows'] or 0) + 1):
            for c in range(1, int(self.setting['table_list_columns'] or 0) + 1):
                if self.ui.gridLayoutPreview.itemAtPosition(r, c) is None:
                    w = QWidget(self)
                    w.setMinimumWidth(self.ui.spinBoxMinWidth.value())
                    w.setMinimumHeight(self.ui.spinBoxMinHeight.value())
                    w.setSizePolicy(QSizePolicy.Policy.Expanding, QSizePolicy.Policy.Expanding)
                    self.ui.gridLayoutPreview.addWidget(w, r, c)
        
    @scriptMethod
    def print(self) -> None:
        "Tables report"
        dialog = PrintDialog(self, 'TABLE')
        dialog.show()

    @scriptMethod
    def export(self) -> None:
        "The tables shown in an xlsx file: their list and the map drawn as in the order entry"
        file_name = xlsxFileName(self, self.tabName)
        if not file_name:
            return
        ids = [i for r in range(self.model.rowCount())
               if (i := self.model.data(self.model.index(r, sm.ID), Qt.ItemDataRole.EditRole)) is not None]
        with gui_exception_context(self, _tr('Xlsx', 'Export')) as outcome:
            rows = seat_map_export(ids)
            book = XlsxFile(file_name)
            book.table(_tr('Xlsx', 'Tables'),
                       [(_tr('Models', 'Table code'), ct.TEXT),
                        (_tr('Models', 'Row'), ct.INT),
                        (_tr('Models', 'Column'), ct.INT),
                        (_tr('Models', 'Text color'), ct.COLOR),
                        (_tr('Models', 'Background color'), ct.COLOR),
                        (_tr('Models', 'Unavailable'), ct.BOOL),
                        (_tr('Models', 'Obsolete'), ct.BOOL)],
                       rows)
            # the map: every table in its cell with its colors, the obsolete ones left out
            sheet = book.book.add_worksheet(_tr('Xlsx', 'Map')[:31])
            sheet.set_column(0, max((r[2] for r in rows), default=1), 8)
            for code, row, column, text, background, unavailable, obsolete in rows:
                if not obsolete:
                    sheet.write_string(row - 1, column - 1, code, book.color(background, text))
            sheet.set_landscape()
            sheet.fit_to_pages(1, 0)
            book.close()
        if outcome.ok:
            xlsxDone(self, file_name)

    def backgroundColorButtonClicked(self, button: ButtonColor) -> None:
        "Choose the button's background color for example buttons"
        color = QColorDialog.getColor(Qt.GlobalColor.white, self)
        if not color.isValid():
            return
        button.setBackgroundColor(color.name())

    def chooseBackground(self) -> None:
        "Choose the background color"
        color = QColorDialog.getColor(Qt.GlobalColor.white, self)
        if not color.isValid():
            return
        self.bgcolor = color.name()
        self.ui.pushButtonExample.setBackgroundColor(self.bgcolor)

    def chooseText(self) -> None:
        "Choose the text color"
        color = QColorDialog.getColor(Qt.GlobalColor.black, self)
        if not color.isValid():
            return
        self.txcolor = color.name()
        self.ui.pushButtonExample.setTextColor(self.txcolor)

    @scriptMethod
    def generateTableNumbers(self) -> None:
        "Generate tables code and position and add to table list"
        if not self.write_perm:
            return
        startRow = self.ui.spinBoxStartRow.value()
        rows = self.ui.spinBoxNumRows.value()
        columns = self.ui.spinBoxNumColumns.value()
        prefix = self.ui.lineEditPrefix.text()
        suffix = self.ui.lineEditSuffix.text()
        rowPadding = self.ui.spinBoxRowPadding.value()
        columnPadding = self.ui.spinBoxColumnPadding.value()
        textColor = self.txcolor
        backgroundColor = self.bgcolor
        colors = [i.backgroundColor.name() for i in (self.ui.pushButtonBGC1, self.ui.pushButtonBGC2,
                                              self.ui.pushButtonBGC3, self.ui.pushButtonBGC4,
                                              self.ui.pushButtonBGC5, self.ui.pushButtonBGC6,
                                              self.ui.pushButtonBGC7, self.ui.pushButtonBGC8,
                                              self.ui.pushButtonBGC9, self.ui.pushButtonBGC10)]
        colorIndex = 0
        if self.ui.radioButtonRowColumn.isChecked():
            for r in range(startRow, startRow + rows):
                if self.ui.checkBoxChangeBackgroundColor.isChecked():
                    backgroundColor = colors[colorIndex]
                    colorIndex += 1
                    if colorIndex == 10:
                        colorIndex = 0
                for c in range(1, columns + 1):
                    code = prefix + str(r).zfill(rowPadding) + str(c).zfill(columnPadding) + suffix
                    modelRow = self.model.rowCount()
                    if not self.model.insertRow(modelRow):
                        return
                    self.model.setData(self.model.index(modelRow, sm.TABLE_CODE), code)
                    self.model.setData(self.model.index(modelRow, sm.ROW), r)
                    self.model.setData(self.model.index(modelRow, sm.COLUMN), c)
                    self.model.setData(self.model.index(modelRow, sm.TXT_COLOR), textColor)
                    self.model.setData(self.model.index(modelRow, sm.BKG_COLOR), backgroundColor)
                    self.model.setData(self.model.index(modelRow, sm.UNAVAILABLE), False)
                    self.model.setData(self.model.index(modelRow, sm.OBSOLETE), False)

        else:
            for c in range(1, columns + 1):
                if self.ui.checkBoxChangeBackgroundColor.isChecked():
                    backgroundColor = colors[colorIndex]
                    colorIndex += 1
                    if colorIndex == 10:
                        colorIndex = 0
                for r in range(startRow, startRow + rows):
                    code = prefix + str(c).zfill(columnPadding) + str(r).zfill(rowPadding) + suffix
                    modelRow = self.model.rowCount()
                    if not self.model.insertRow(modelRow):
                        return
                    self.model.setData(self.model.index(modelRow, sm.TABLE_CODE), code)
                    self.model.setData(self.model.index(modelRow, sm.ROW), r)
                    self.model.setData(self.model.index(modelRow, sm.COLUMN), c)
                    self.model.setData(self.model.index(modelRow, sm.TXT_COLOR), textColor)
                    self.model.setData(self.model.index(modelRow, sm.BKG_COLOR), backgroundColor)
                    self.model.setData(self.model.index(modelRow, sm.UNAVAILABLE), False)
                    self.model.setData(self.model.index(modelRow, sm.OBSOLETE), False)
